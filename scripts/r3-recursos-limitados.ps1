# R3 - PC servidor con pocos recursos: se limita CPU y memoria del contenedor de la API
# (simulando un computador antiguo) y se mide tiempo de respuesta, errores y memoria.
# Situacion ADVERSA en el ultimo nivel: puede quedarse sin memoria.
# No requiere telefono. Uso: .\scripts\r3-recursos-limitados.ps1   (opcional: -Peticiones 100)
param([string]$Base = 'http://localhost:8000', [int]$Peticiones = 100)
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\R3_recursos_$stamp.txt"
$csv = "evidencias\R3_recursos_$stamp.csv"

$clave = ''
foreach ($linea in Get-Content '.env') { if ($linea -match '^\s*SEED_PASSWORD\s*=\s*(.+)\s*$') { $clave = $Matches[1].Trim() } }
"R3 - Recursos limitados - $(Get-Date -Format s) - $Peticiones peticiones GET /equipos por nivel" | Out-File $log -Encoding utf8
"Equipo de pruebas: $((Get-CimInstance Win32_Processor | Select-Object -First 1).Name), RAM $([math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)) GB" | Tee-Object -FilePath $log -Append

$id = (docker compose ps -q api | Out-String).Trim()
if ($id -eq '') { Write-Host 'La API no esta levantada: docker compose up -d' -ForegroundColor Red; exit 1 }

$niveles = @(
    [pscustomobject]@{ Nivel = 'Sin limite (PC actual)'; Cpus = ''; Mem = '' },
    [pscustomobject]@{ Nivel = '1 CPU / 512 MB'; Cpus = '1'; Mem = '512m' },
    [pscustomobject]@{ Nivel = '0.25 CPU / 128 MB'; Cpus = '0.25'; Mem = '128m' },
    [pscustomobject]@{ Nivel = '0.1 CPU / 64 MB'; Cpus = '0.1'; Mem = '64m' }
)
$resultados = @()

foreach ($n in $niveles) {
    "--- Nivel: $($n.Nivel) ---" | Tee-Object -FilePath $log -Append
    if ($n.Cpus -ne '') {
        docker update --cpus $n.Cpus --memory $n.Mem --memory-swap $n.Mem $id 2>&1 | Out-String | Tee-Object -FilePath $log -Append
        Start-Sleep -Seconds 5
    }
    $token = ''
    try {
        $cuerpoLogin = @{ username = 'estudiante1'; password = $clave } | ConvertTo-Json
        $token = (Invoke-RestMethod -Method Post -Uri "$Base/auth/login" -Body $cuerpoLogin -ContentType 'application/json' -TimeoutSec 15 -ErrorAction Stop).access_token
    } catch {
        "Login fallo en este nivel: $($_.Exception.Message)" | Tee-Object -FilePath $log -Append
    }
    $tiempos = @()
    $errores = 0
    for ($i = 1; $i -le $Peticiones; $i++) {
        $reloj = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            Invoke-RestMethod -Uri "$Base/equipos" -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 8 -ErrorAction Stop | Out-Null
            $reloj.Stop()
            $tiempos += $reloj.Elapsed.TotalMilliseconds
        } catch {
            $errores++
        }
    }
    $estadisticas = docker stats --no-stream --format "CPU={{.CPUPerc}} MEM={{.MemUsage}}" $id 2>&1 | Out-String
    $estado = docker inspect -f "estado={{.State.Status}} OOMKilled={{.State.OOMKilled}} reinicios={{.RestartCount}}" $id 2>&1 | Out-String
    $promedio = 0; $p95 = 0
    if ($tiempos.Count -gt 0) {
        $ordenados = $tiempos | Sort-Object
        $promedio = [math]::Round(($tiempos | Measure-Object -Average).Average, 1)
        $p95 = [math]::Round($ordenados[[int][math]::Ceiling(0.95 * $ordenados.Count) - 1], 1)
    }
    $fila = [pscustomobject]@{
        Nivel = $n.Nivel
        OK = $tiempos.Count
        Errores = $errores
        'Promedio ms' = $promedio
        'P95 ms' = $p95
        Docker = $estadisticas.Trim()
        Estado = $estado.Trim()
    }
    $fila | Format-List | Out-String | Tee-Object -FilePath $log -Append
    $resultados += $fila
}

'--- Resumen ---' | Tee-Object -FilePath $log -Append
$resultados | Format-Table Nivel, OK, Errores, 'Promedio ms', 'P95 ms' -AutoSize | Out-String | Tee-Object -FilePath $log -Append
$resultados | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8

# Restaurar la API sin limites
'--- Restaurando la API sin limites ---' | Tee-Object -FilePath $log -Append
docker compose up -d --force-recreate api 2>&1 | Out-String | Tee-Object -FilePath $log -Append
$listo = $false
for ($i = 1; $i -le 30; $i++) {
    try { if ((Invoke-RestMethod -Uri "$Base/health" -TimeoutSec 3 -ErrorAction Stop).status -eq 'ok') { $listo = $true; break } } catch { Start-Sleep -Seconds 2 }
}
"API restaurada: $listo" | Tee-Object -FilePath $log -Append
Write-Host "R3 completada. Evidencias: $log y $csv" -ForegroundColor Green
