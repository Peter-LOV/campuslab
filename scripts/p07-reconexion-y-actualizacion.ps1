# P07 - Restablecer la conexion y actualizar la informacion.
# Uso: .\scripts\p07-reconexion-y-actualizacion.ps1
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P07_$stamp.txt"
"P07 - $(Get-Date -Format s)" | Out-File $log -Encoding utf8

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Host 'Sin adb: desactiva modo avion a mano, espera el banner verde y toma la captura.' -ForegroundColor Yellow
    exit 0
}
adb logcat -c 2>&1 | Out-Null
adb shell cmd connectivity airplane-mode disable 2>&1 | Out-String | Tee-Object -FilePath $log -Append
Start-Sleep -Seconds 3
$avion = (adb shell settings get global airplane_mode_on 2>&1 | Out-String).Trim()
if ($avion -ne '0') { Read-Host 'Desactiva el modo avion manualmente y pulsa Enter' }
"airplane_mode_on = $((adb shell settings get global airplane_mode_on 2>&1 | Out-String).Trim())" | Tee-Object -FilePath $log -Append

Write-Host 'Esperado: en <= 15 s desaparece el banner, se envian las solicitudes EN COLA y cambia "Ultima actualizacion".' -ForegroundColor Cyan
Read-Host 'Si no se actualiza solo, desliza hacia abajo en el Catalogo. Enter para capturar'
adb shell screencap -p /sdcard/p07.png
adb pull /sdcard/p07.png "evidencias\P07_${stamp}_catalogo.png" 2>&1 | Out-Null
Read-Host 'Abre MIS SOLICITUDES (la de P06 debe estar REGISTRADA). Enter para capturar'
adb shell screencap -p /sdcard/p07.png
adb pull /sdcard/p07.png "evidencias\P07_${stamp}_solicitudes.png" 2>&1 | Out-Null
adb shell rm /sdcard/p07.png

adb logcat -d -s flutter 2>&1 | Out-File "evidencias\P07_${stamp}_logcat.txt" -Encoding utf8
Get-Content "evidencias\P07_${stamp}_logcat.txt" | Select-String -Pattern 'SYNC|NET' | Select-Object -First 25 | Out-String | Tee-Object -FilePath $log -Append
Write-Host "P07 completada. Evidencia: $log" -ForegroundColor Green
