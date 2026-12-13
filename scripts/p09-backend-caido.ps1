# P09 - Detener el backend manteniendo Internet activo.
# Uso: .\scripts\p09-backend-caido.ps1   (despues ejecutar p10 para restablecer)
param([string]$Base = 'http://localhost:8000')
# 'Continue': en PS 5.1 la salida de error de docker/adb no debe abortar el script
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P09_$stamp.txt"
"P09 - $(Get-Date -Format s)" | Out-File $log -Encoding utf8

docker compose stop api 2>&1 | Tee-Object -FilePath $log -Append
docker compose ps 2>&1 | Out-String | Tee-Object -FilePath $log -Append

try {
    $r = Invoke-WebRequest -Uri 'https://www.google.com' -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop
    "Internet: DISPONIBLE (google.com HTTP $($r.StatusCode))" | Tee-Object -FilePath $log -Append
} catch {
    "Internet: NO disponible ($($_.Exception.Message)) - esta prueba requiere Internet activo" | Tee-Object -FilePath $log -Append
}
try {
    Invoke-WebRequest -Uri "$Base/health" -UseBasicParsing -TimeoutSec 4 -ErrorAction Stop | Out-Null
    'Backend: RESPONDE (no se detuvo correctamente)' | Tee-Object -FilePath $log -Append
} catch {
    "Backend: NO disponible (esperado) -> $($_.Exception.Message)" | Tee-Object -FilePath $log -Append
}

Write-Host ''
Write-Host 'En el telefono (Wi-Fi ACTIVO, sin modo avion):' -ForegroundColor Cyan
Write-Host ' 1) Espera hasta 15 s o desliza para actualizar: banner "Servidor no disponible".' -ForegroundColor Cyan
Write-Host ' 2) Navega Catalogo/Detalle/Mis solicitudes: los datos locales siguen visibles.' -ForegroundColor Cyan
Write-Host ' 3) Crea una solicitud: debe quedar EN COLA (no confirmada).' -ForegroundColor Cyan
if (Get-Command adb -ErrorAction SilentlyContinue) {
    Read-Host 'Pulsa Enter con el banner visible para capturar'
    adb shell screencap -p /sdcard/p09.png
    adb pull /sdcard/p09.png "evidencias\P09_$stamp.png" | Out-Null
    adb shell rm /sdcard/p09.png
    adb logcat -d -t 300 -s flutter 2>&1 | Out-File "evidencias\P09_${stamp}_logcat.txt" -Encoding utf8
    "capturas: evidencias\P09_$stamp.png, logcat: evidencias\P09_${stamp}_logcat.txt" | Tee-Object -FilePath $log -Append
}
Write-Host "P09 lista. Evidencia: $log. Siguiente: .\scripts\p10-backend-restablecido.ps1" -ForegroundColor Green
