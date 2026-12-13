# P02 - Autenticarse y consultar informacion remota.
# Uso: .\scripts\p02-autenticacion-y-datos.ps1   (opcional: -Base http://IP:8000 -Usuario estudiante1)
param([string]$Base = 'http://localhost:8000', [string]$Usuario = 'estudiante1')
# 'Continue': en PS 5.1 la salida de error de docker/adb no debe abortar el script
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P02_$stamp.txt"

# Lee SEED_PASSWORD del .env (no se escribe en la evidencia)
$clave = ''
foreach ($linea in Get-Content '.env') { if ($linea -match '^\s*SEED_PASSWORD\s*=\s*(.+)\s*$') { $clave = $Matches[1].Trim() } }
if ($clave -eq '') { Write-Host 'No se encontro SEED_PASSWORD en .env' -ForegroundColor Red; exit 1 }

"P02 - $(Get-Date -Format s) - Base: $Base - Usuario: $Usuario" | Out-File $log -Encoding utf8

$salud = Invoke-RestMethod -Uri "$Base/health" -TimeoutSec 8 -ErrorAction Stop
"health: status=$($salud.status) version=$($salud.version) hora=$($salud.hora)" | Tee-Object -FilePath $log -Append

$cuerpo = @{ username = $Usuario; password = $clave } | ConvertTo-Json
$tokens = Invoke-RestMethod -Method Post -Uri "$Base/auth/login" -Body $cuerpo -ContentType 'application/json' -TimeoutSec 8 -ErrorAction Stop
"login OK: usuario=$($tokens.usuario.username) nombre=$($tokens.usuario.nombre) expires_in=$($tokens.expires_in)s (tokens omitidos)" | Tee-Object -FilePath $log -Append

$h = @{ Authorization = "Bearer $($tokens.access_token)" }
$equipos = Invoke-RestMethod -Uri "$Base/equipos" -Headers $h -TimeoutSec 8 -ErrorAction Stop
"equipos recibidos: $($equipos.Count)" | Tee-Object -FilePath $log -Append
$equipos | Select-Object id, codigo, nombre, stock_disponible, actualizado_en | Format-Table -AutoSize | Out-String | Tee-Object -FilePath $log -Append

$sols = Invoke-RestMethod -Uri "$Base/solicitudes" -Headers $h -TimeoutSec 8 -ErrorAction Stop
"solicitudes del usuario: $(@($sols).Count)" | Tee-Object -FilePath $log -Append

# Captura del telefono (opcional, requiere adb y depuracion USB)
if (Get-Command adb -ErrorAction SilentlyContinue) {
    Read-Host 'En el telefono: inicia sesion y abre el Catalogo. Pulsa Enter para capturar la pantalla'
    adb shell screencap -p /sdcard/p02.png
    adb pull /sdcard/p02.png "evidencias\P02_$stamp.png" | Out-Null
    adb shell rm /sdcard/p02.png
    "captura: evidencias\P02_$stamp.png" | Tee-Object -FilePath $log -Append
} else {
    'adb no encontrado: toma la captura del telefono manualmente.' | Tee-Object -FilePath $log -Append
}
Write-Host "P02 completada. Evidencia: $log" -ForegroundColor Green
