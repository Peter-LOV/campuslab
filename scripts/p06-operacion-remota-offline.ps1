# P06 - Intentar una operacion que requiere confirmacion remota estando sin conexion.
# Precondicion: modo avion activo y al menos una solicitud REGISTRADA creada antes con conexion.
# Uso: .\scripts\p06-operacion-remota-offline.ps1
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P06_$stamp.txt"
"P06 - $(Get-Date -Format s)" | Out-File $log -Encoding utf8

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Host 'Sin adb: sigue los pasos y toma las capturas manualmente.' -ForegroundColor Yellow
    exit 0
}
adb logcat -c 2>&1 | Out-Null

Write-Host 'Caso A - Cancelar (solo en linea):' -ForegroundColor Cyan
Read-Host 'En MIS SOLICITUDES pulsa "Cancelar" en una REGISTRADA. Debe aparecer el aviso "Requiere conexion" y NO cambiar el estado. Enter para capturar'
adb shell screencap -p /sdcard/p06.png
adb pull /sdcard/p06.png "evidencias\P06_${stamp}_A_cancelar.png" 2>&1 | Out-Null

Write-Host 'Caso B - Crear solicitud (se encola, no se confirma):' -ForegroundColor Cyan
Read-Host 'Abre un equipo -> "Solicitar prestamo" -> Enviar. Debe decir "EN COLA, NO confirmada". Enter para capturar'
adb shell screencap -p /sdcard/p06.png
adb pull /sdcard/p06.png "evidencias\P06_${stamp}_B_crear.png" 2>&1 | Out-Null

Read-Host 'Abre MIS SOLICITUDES: la nueva aparece como "EN COLA - no confirmada". Enter para capturar'
adb shell screencap -p /sdcard/p06.png
adb pull /sdcard/p06.png "evidencias\P06_${stamp}_C_lista.png" 2>&1 | Out-Null
adb shell rm /sdcard/p06.png

adb logcat -d -s flutter 2>&1 | Out-File "evidencias\P06_${stamp}_logcat.txt" -Encoding utf8
Get-Content "evidencias\P06_${stamp}_logcat.txt" | Select-String -Pattern 'SYNC|UI' | Out-String | Tee-Object -FilePath $log -Append
Write-Host "P06 completada. Evidencia: $log" -ForegroundColor Green
