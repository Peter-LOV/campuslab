# P10 - Restablecer el backend y comprobar que la app se recupera sin reinstalar.
# Uso: .\scripts\p10-backend-restablecido.ps1
param([string]$Base = 'http://localhost:8000')
# 'Continue': en PS 5.1 la salida de error de docker/adb no debe abortar el script
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P10_$stamp.txt"
"P10 - $(Get-Date -Format s)" | Out-File $log -Encoding utf8

docker compose start api 2>&1 | Tee-Object -FilePath $log -Append
$listo = $false
for ($i = 1; $i -le 30; $i++) {
    try {
        $s = Invoke-RestMethod -Uri "$Base/health" -TimeoutSec 3 -ErrorAction Stop
        if ($s.status -eq 'ok') { $listo = $true; break }
    } catch { Start-Sleep -Seconds 2 }
}
if (-not $listo) { 'Backend NO volvio en 60 s' | Tee-Object -FilePath $log -Append; exit 1 }
"Backend disponible: $($s.servicio) $($s.version) $($s.hora)" | Tee-Object -FilePath $log -Append

Write-Host ''
Write-Host 'En el telefono (sin reinstalar ni reiniciar la app):' -ForegroundColor Cyan
Write-Host ' 1) En maximo 15 s el banner desaparece (o pulsa "Sincronizar ahora" en Estado).' -ForegroundColor Cyan
Write-Host ' 2) La solicitud EN COLA de P09 pasa a REGISTRADA.' -ForegroundColor Cyan
Write-Host ' 3) "Ultima actualizacion" muestra la hora actual.' -ForegroundColor Cyan
if (Get-Command adb -ErrorAction SilentlyContinue) {
    Read-Host 'Pulsa Enter cuando se vea la recuperacion para capturar'
    adb shell screencap -p /sdcard/p10.png
    adb pull /sdcard/p10.png "evidencias\P10_$stamp.png" | Out-Null
    adb shell rm /sdcard/p10.png
    adb logcat -d -t 300 -s flutter 2>&1 | Out-File "evidencias\P10_${stamp}_logcat.txt" -Encoding utf8
    "capturas: evidencias\P10_$stamp.png, logcat: evidencias\P10_${stamp}_logcat.txt" | Tee-Object -FilePath $log -Append
}
docker compose logs --tail 30 api 2>&1 | Out-File "evidencias\P10_${stamp}_api.txt" -Encoding utf8
Write-Host "P10 completada. Evidencia: $log" -ForegroundColor Green
