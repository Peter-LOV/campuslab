# R2 - Conexion inestable: la misma solicitud llega varias veces (reintentos y envios simultaneos).
# Comprueba que la Idempotency-Key evita duplicados y que el stock se descuenta una sola vez.
# No requiere telefono. Uso: .\scripts\r2-reintentos-idempotencia.ps1  (opcional: -Reintentos 10 -Paralelos 5)
param([string]$Codigo = 'LAB-002', [string]$Base = 'http://localhost:8000', [int]$Reintentos = 10, [int]$Paralelos = 5)
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\R2_idempotencia_$stamp.txt"

$clave = ''
foreach ($linea in Get-Content '.env') { if ($linea -match '^\s*SEED_PASSWORD\s*=\s*(.+)\s*$') { $clave = $Matches[1].Trim() } }
"R2 - Reintentos e idempotencia - $(Get-Date -Format s) - Equipo: $Codigo" | Out-File $log -Encoding utf8

$cuerpoLogin = @{ username = 'estudiante2'; password = $clave } | ConvertTo-Json
$tokens = Invoke-RestMethod -Method Post -Uri "$Base/auth/login" -Body $cuerpoLogin -ContentType 'application/json' -TimeoutSec 8 -ErrorAction Stop
$token = $tokens.access_token
$auth = @{ Authorization = "Bearer $token" }
$lista = Invoke-RestMethod -Uri "$Base/equipos" -Headers $auth -TimeoutSec 8 -ErrorAction Stop
$equipo = $lista | Where-Object { $_.codigo -eq $Codigo }
$stockAntes = $equipo.stock_disponible
"Stock disponible antes: $stockAntes" | Tee-Object -FilePath $log -Append
$cuerpo = @{ equipo_id = $equipo.id; cantidad = 1; motivo = 'R2: prueba de reintentos' } | ConvertTo-Json

# --- A: reintentos secuenciales con la MISMA clave (simula timeouts y reenvios) ---
"--- A: $Reintentos envios secuenciales con la misma Idempotency-Key ---" | Tee-Object -FilePath $log -Append
$claveA = [guid]::NewGuid().ToString()
$resA = @()
for ($i = 1; $i -le $Reintentos; $i++) {
    try {
        $r = Invoke-WebRequest -Method Post -Uri "$Base/solicitudes" -Headers @{ Authorization = "Bearer $token"; 'Idempotency-Key' = $claveA } -Body $cuerpo -ContentType 'application/json' -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop
        $resA += [pscustomobject]@{ Envio = $i; HTTP = [int]$r.StatusCode; Id = ($r.Content | ConvertFrom-Json).id }
    } catch {
        $resA += [pscustomobject]@{ Envio = $i; HTTP = [int]$_.Exception.Response.StatusCode; Id = '' }
    }
}
$resA | Format-Table -AutoSize | Out-String | Tee-Object -FilePath $log -Append
$idsA = @($resA | Where-Object { $_.Id -ne '' } | Select-Object -ExpandProperty Id -Unique)
"Resultado A: 201 = $(@($resA | Where-Object { $_.HTTP -eq 201 }).Count), 200 = $(@($resA | Where-Object { $_.HTTP -eq 200 }).Count), ids distintos = $($idsA.Count) (esperado: 1, $($Reintentos - 1), 1)" | Tee-Object -FilePath $log -Append

# --- B: envios SIMULTANEOS con otra clave (procesos paralelos) ---
"--- B: $Paralelos envios en paralelo con la misma Idempotency-Key ---" | Tee-Object -FilePath $log -Append
$claveB = [guid]::NewGuid().ToString()
$trabajos = @()
for ($i = 1; $i -le $Paralelos; $i++) {
    $trabajos += Start-Job -ArgumentList "$Base/solicitudes", $token, $claveB, $cuerpo -ScriptBlock {
        param($url, $tk, $k, $b)
        try {
            $r = Invoke-WebRequest -Method Post -Uri $url -Headers @{ Authorization = "Bearer $tk"; 'Idempotency-Key' = $k } -Body $b -ContentType 'application/json' -UseBasicParsing -TimeoutSec 15 -ErrorAction Stop
            '{0};{1}' -f [int]$r.StatusCode, ($r.Content | ConvertFrom-Json).id
        } catch {
            '{0};' -f [int]$_.Exception.Response.StatusCode
        }
    }
}
$salidaB = $trabajos | Wait-Job | Receive-Job
$trabajos | Remove-Job
$salidaB | Out-String | Tee-Object -FilePath $log -Append
$idsB = @($salidaB | ForEach-Object { ($_ -split ';')[1] } | Where-Object { $_ -ne '' } | Select-Object -Unique)
"Resultado B: respuestas = $(@($salidaB).Count), ids distintos = $($idsB.Count) (esperado: 1)" | Tee-Object -FilePath $log -Append

# --- C: sin Idempotency-Key el servidor rechaza (no se arriesga a duplicar) ---
'--- C: envio SIN Idempotency-Key ---' | Tee-Object -FilePath $log -Append
try {
    Invoke-WebRequest -Method Post -Uri "$Base/solicitudes" -Headers $auth -Body $cuerpo -ContentType 'application/json' -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop | Out-Null
    'Resultado C: el servidor ACEPTO sin clave (inesperado)' | Tee-Object -FilePath $log -Append
} catch {
    "Resultado C: HTTP $([int]$_.Exception.Response.StatusCode) (esperado: 400 IDEMPOTENCY_KEY_REQUERIDA)" | Tee-Object -FilePath $log -Append
}

# --- D: el stock se desconto exactamente 2 veces (una por clave) ---
$despues = (Invoke-RestMethod -Uri "$Base/equipos" -Headers $auth -TimeoutSec 8 -ErrorAction Stop | Where-Object { $_.codigo -eq $Codigo }).stock_disponible
"Resultado D: stock antes = $stockAntes, despues = $despues, descontado = $($stockAntes - $despues) (esperado: 2 aunque hubo $($Reintentos + $Paralelos) envios)" | Tee-Object -FilePath $log -Append

# --- Limpieza: cancelar lo creado para devolver el stock ---
foreach ($id in ($idsA + $idsB)) {
    Invoke-RestMethod -Method Patch -Uri "$Base/solicitudes/$id/cancelar" -Headers $auth -TimeoutSec 8 -ErrorAction SilentlyContinue | Out-Null
}
$final = (Invoke-RestMethod -Uri "$Base/equipos" -Headers $auth -TimeoutSec 8 -ErrorAction Stop | Where-Object { $_.codigo -eq $Codigo }).stock_disponible
"Limpieza: solicitudes de prueba canceladas, stock final = $final" | Tee-Object -FilePath $log -Append
Write-Host "R2 completada. Evidencia: $log" -ForegroundColor Green
