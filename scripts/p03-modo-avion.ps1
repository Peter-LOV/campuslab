# P03 - Activar modo avion (Wi-Fi y datos desactivados) y verificar que la app lo detecta.
# Usar cable USB (con adb por Wi-Fi se perderia la conexion al activar modo avion).
# Uso: .\scripts\p03-modo-avion.ps1
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P03_$stamp.txt"
"P03 - $(Get-Date -Format s)" | Out-File $log -Encoding utf8

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Host 'Sin adb: activa modo avion a mano, verifica Wi-Fi y datos apagados y toma la captura.' -ForegroundColor Yellow
    exit 0
}

adb shell cmd connectivity airplane-mode enable 2>&1 | Out-String | Tee-Object -FilePath $log -Append
Start-Sleep -Seconds 3
$avion = (adb shell settings get global airplane_mode_on 2>&1 | Out-String).Trim()
if ($avion -ne '1') {
    Write-Host 'Este telefono no permite activar modo avion por adb. Activalo manualmente desde el panel rapido.' -ForegroundColor Yellow
    Read-Host 'Pulsa Enter cuando el modo avion este activo'
    $avion = (adb shell settings get global airplane_mode_on 2>&1 | Out-String).Trim()
}
"airplane_mode_on = $avion (1 = activo)" | Tee-Object -FilePath $log -Append
$wifi = (adb shell settings get global wifi_on 2>&1 | Out-String).Trim()
$datos = (adb shell settings get global mobile_data 2>&1 | Out-String).Trim()
"wifi_on = $wifi | mobile_data = $datos  (si el Wi-Fi sigue en 1, apagalo en el panel rapido)" | Tee-Object -FilePath $log -Append

Write-Host 'Esperado en la app: banner "Sin conexion a Internet" en menos de 15 s y datos locales visibles.' -ForegroundColor Cyan
Read-Host 'Pulsa Enter con el banner visible para capturar'
adb shell screencap -p /sdcard/p03.png
adb pull /sdcard/p03.png "evidencias\P03_$stamp.png" 2>&1 | Out-Null
adb shell rm /sdcard/p03.png
adb logcat -d -t 200 -s flutter 2>&1 | Out-File "evidencias\P03_${stamp}_logcat.txt" -Encoding utf8
"captura: evidencias\P03_$stamp.png ; logcat: evidencias\P03_${stamp}_logcat.txt" | Tee-Object -FilePath $log -Append
Write-Host "P03 completada. NO desactives el modo avion: sigue con p04. Evidencia: $log" -ForegroundColor Green
