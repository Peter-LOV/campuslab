# P05 - Navegar y consultar informacion almacenada sin Internet.
# Precondicion: modo avion activo (P03/P04). Guia paso a paso con capturas.
# Uso: .\scripts\p05-consulta-offline.ps1
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P05_$stamp.txt"
"P05 - $(Get-Date -Format s)" | Out-File $log -Encoding utf8

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Host 'Sin adb: toma manualmente las 4 capturas (Catalogo, Detalle, Mis solicitudes, Estado).' -ForegroundColor Yellow
    exit 0
}
$avion = (adb shell settings get global airplane_mode_on 2>&1 | Out-String).Trim()
"airplane_mode_on = $avion" | Tee-Object -FilePath $log -Append

Read-Host '1/4 Abre el CATALOGO (lista + "Ultima actualizacion"). Enter para capturar'
adb shell screencap -p /sdcard/p05.png
adb pull /sdcard/p05.png "evidencias\P05_${stamp}_1_catalogo.png" 2>&1 | Out-Null

Read-Host '2/4 Toca un equipo para ver su DETALLE. Enter para capturar'
adb shell screencap -p /sdcard/p05.png
adb pull /sdcard/p05.png "evidencias\P05_${stamp}_2_detalle.png" 2>&1 | Out-Null

Read-Host '3/4 Abre MIS SOLICITUDES. Enter para capturar'
adb shell screencap -p /sdcard/p05.png
adb pull /sdcard/p05.png "evidencias\P05_${stamp}_3_solicitudes.png" 2>&1 | Out-Null

Read-Host '4/4 Abre ESTADO (ultimas sincronizaciones y registros). Enter para capturar'
adb shell screencap -p /sdcard/p05.png
adb pull /sdcard/p05.png "evidencias\P05_${stamp}_4_estado.png" 2>&1 | Out-Null
adb shell rm /sdcard/p05.png

adb logcat -d -t 300 -s flutter 2>&1 | Out-File "evidencias\P05_${stamp}_logcat.txt" -Encoding utf8
$consultas = (Get-Content "evidencias\P05_${stamp}_logcat.txt" | Select-String -Pattern '\[DB\] consulta local').Count
"Consultas locales registradas en logcat: $consultas" | Tee-Object -FilePath $log -Append
"capturas: evidencias\P05_${stamp}_*.png" | Tee-Object -FilePath $log -Append
Write-Host "P05 completada. Evidencia: $log" -ForegroundColor Green
