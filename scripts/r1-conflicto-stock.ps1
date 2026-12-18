# R1 - Situacion ADVERSA: dos usuarios compiten por la ULTIMA unidad de un equipo
# y uno de ellos estaba sin conexion (su solicitud quedo EN COLA en el telefono).
# Comprueba la regla "gana el servidor": el stock nunca queda negativo y el usuario
# offline recibe RECHAZADA al reconectar (limitacion del enfoque offline-first).
# Uso: .\scripts\r1-conflicto-stock.ps1   (opcional: -Codigo LAB-005 -Base http://localhost:8000)
param([string]$Codigo = 'LAB-005', [string]$Base = 'http://localhost:8000')
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\R1_conflicto_$stamp.txt"

$dbUser = ''; $dbName = ''; $clave = ''
foreach ($linea in Get-Content '.env') {
    if ($linea -match '^\s*POSTGRES_USER\s*=\s*(.+)\s*$') { $dbUser = $Matches[1].Trim() }
    if ($linea -match '^\s*POSTGRES_DB\s*=\s*(.+)\s*$') { $dbName = $Matches[1].Trim() }
    if ($linea -match '^\s*SEED_PASSWORD\s*=\s*(.+)\s*$') { $clave = $Matches[1].Trim() }
}
if ($Codigo -notmatch '^[A-Z]{3}-[0-9]{3}$') { Write-Host 'Codigo invalido (formato LAB-005)' -ForegroundColor Red; exit 1 }
"R1 - Conflicto por la ultima unidad - $(Get-Date -Format s) - Equipo: $Codigo" | Out-File $log -Encoding utf8

# --- Paso 1: dejar UNA unidad disponible ---
$sql = "UPDATE equipos SET stock_disponible = 1, actualizado_en = now() WHERE codigo = '$Codigo';`nSELECT codigo, nombre, stock_disponible, stock_total FROM equipos WHERE codigo = '$Codigo';"
'--- Paso 1: se deja 1 unidad disponible ---' | Tee-Object -FilePath $log -Append
$sql | docker compose exec -T db psql -U $dbUser -d $dbName 2>&1 | Tee-Object -FilePath $log -Append

Write-Host ''
Write-Host 'En el telefono (usuario estudiante1):' -ForegroundColor Cyan
Write-Host " 1) CON conexion: Catalogo -> desliza hacia abajo. $Codigo debe mostrar 1/total." -ForegroundColor Cyan
Write-Host ' 2) Activa MODO AVION (Wi-Fi y datos apagados).' -ForegroundColor Cyan
Write-Host " 3) Abre $Codigo -> Solicitar prestamo -> cantidad 1 -> Enviar. Debe quedar EN COLA." -ForegroundColor Cyan
Read-Host 'Pulsa Enter cuando la solicitud este EN COLA'
if (Get-Command adb -ErrorAction SilentlyContinue) {
    adb shell screencap -p /sdcard/r1.png
    adb pull /sdcard/r1.png "evidencias\R1_${stamp}_1_en_cola.png" 2>&1 | Out-Null
}

# --- Paso 2: OTRO usuario (otro dispositivo, con conexion) toma la ultima unidad ---
'--- Paso 2: estudiante2 (otro dispositivo) solicita la misma unidad ---' | Tee-Object -FilePath $log -Append
$cuerpoLogin = @{ username = 'estudiante2'; password = $clave } | ConvertTo-Json
$t2 = Invoke-RestMethod -Method Post -Uri "$Base/auth/login" -Body $cuerpoLogin -ContentType 'application/json' -TimeoutSec 8 -ErrorAction Stop
$lista = Invoke-RestMethod -Uri "$Base/equipos" -Headers @{ Authorization = "Bearer $($t2.access_token)" } -TimeoutSec 8 -ErrorAction Stop
$equipo = $lista | Where-Object { $_.codigo -eq $Codigo }
$cabeceras = @{ Authorization = "Bearer $($t2.access_token)"; 'Idempotency-Key' = [guid]::NewGuid().ToString() }
$cuerpo = @{ equipo_id = $equipo.id; cantidad = 1; motivo = 'R1: otro dispositivo' } | ConvertTo-Json
$idOtro = $null
try {
    $r = Invoke-WebRequest -Method Post -Uri "$Base/solicitudes" -Headers $cabeceras -Body $cuerpo -ContentType 'application/json' -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop
    $creada = $r.Content | ConvertFrom-Json
    $idOtro = $creada.id
    "estudiante2: HTTP $($r.StatusCode) -> solicitud #$($creada.id) $($creada.estado) (se llevo la ultima unidad)" | Tee-Object -FilePath $log -Append
} catch {
    "estudiante2: fallo -> $($_.Exception.Message)" | Tee-Object -FilePath $log -Append
}

Write-Host ''
Write-Host 'Ahora en el telefono: quita el MODO AVION (enciende Wi-Fi si no vuelve solo).' -ForegroundColor Cyan
Write-Host 'Esperado en <= 15 s: la solicitud EN COLA pasa a RECHAZADA con "Solo hay 0 unidad(es) disponibles".' -ForegroundColor Cyan
Read-Host 'Pulsa Enter cuando se vea RECHAZADA en Mis solicitudes'
if (Get-Command adb -ErrorAction SilentlyContinue) {
    adb shell screencap -p /sdcard/r1.png
    adb pull /sdcard/r1.png "evidencias\R1_${stamp}_2_rechazada.png" 2>&1 | Out-Null
    adb shell rm /sdcard/r1.png
    adb logcat -d -t 400 -s flutter 2>&1 | Out-File "evidencias\R1_${stamp}_logcat.txt" -Encoding utf8
    '--- Registro de la app (SYNC) ---' | Tee-Object -FilePath $log -Append
    Get-Content "evidencias\R1_${stamp}_logcat.txt" | Select-String -Pattern 'SYNC' | Select-Object -Last 10 | Out-String | Tee-Object -FilePath $log -Append
}

# --- Paso 3: integridad en el servidor ---
'--- Paso 3: estado final en PostgreSQL (stock_disponible nunca negativo) ---' | Tee-Object -FilePath $log -Append
$sql2 = "SELECT e.codigo, e.stock_disponible, e.stock_total, (SELECT count(*) FROM solicitudes s WHERE s.equipo_id = e.id AND s.estado = 'REGISTRADA') AS registradas FROM equipos e WHERE e.codigo = '$Codigo';"
$sql2 | docker compose exec -T db psql -U $dbUser -d $dbName 2>&1 | Tee-Object -FilePath $log -Append

# --- Paso 4: limpieza (cancela la del otro usuario y recalcula el stock real) ---
if ($null -ne $idOtro) {
    Invoke-RestMethod -Method Patch -Uri "$Base/solicitudes/$idOtro/cancelar" -Headers @{ Authorization = "Bearer $($t2.access_token)" } -TimeoutSec 8 -ErrorAction SilentlyContinue | Out-Null
}
$sql3 = "UPDATE equipos e SET stock_disponible = GREATEST(e.stock_total - COALESCE((SELECT sum(s.cantidad) FROM solicitudes s WHERE s.equipo_id = e.id AND s.estado = 'REGISTRADA'), 0), 0), actualizado_en = now() WHERE e.codigo = '$Codigo';`nSELECT codigo, stock_disponible, stock_total FROM equipos WHERE codigo = '$Codigo';"
'--- Paso 4: stock restaurado ---' | Tee-Object -FilePath $log -Append
$sql3 | docker compose exec -T db psql -U $dbUser -d $dbName 2>&1 | Tee-Object -FilePath $log -Append
Write-Host "R1 completada. Evidencia: $log (en la app: Descartar la RECHAZADA y deslizar para actualizar)" -ForegroundColor Green
