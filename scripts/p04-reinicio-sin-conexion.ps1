# P04 - Cerrar completamente la app y volver a iniciarla SIN conexion.
# Precondicion: P03 hecha (modo avion activo) y haber iniciado sesion antes con conexion.
# Uso: .\scripts\p04-reinicio-sin-conexion.ps1
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P04_$stamp.txt"
$paquete = 'ec.upse.campuslab'
"P04 - $(Get-Date -Format s)" | Out-File $log -Encoding utf8

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Host 'Sin adb: cierra la app desde "recientes", abrela de nuevo en modo avion y toma la captura.' -ForegroundColor Yellow
    exit 0
}

$avion = (adb shell settings get global airplane_mode_on 2>&1 | Out-String).Trim()
"airplane_mode_on = $avion" | Tee-Object -FilePath $log -Append
if ($avion -ne '1') { Write-Host 'El modo avion NO esta activo. Ejecuta antes p03.' -ForegroundColor Red; exit 1 }

adb logcat -c 2>&1 | Out-Null
adb shell am force-stop $paquete 2>&1 | Out-Null
Start-Sleep -Seconds 2
$antes = (adb shell pidof $paquete 2>&1 | Out-String).Trim()
"Proceso tras force-stop: '$antes' (vacio = cerrada por completo)" | Tee-Object -FilePath $log -Append

$inicio = Get-Date
adb shell monkey -p $paquete -c android.intent.category.LAUNCHER 1 2>&1 | Out-Null
Start-Sleep -Seconds 5
$despues = (adb shell pidof $paquete 2>&1 | Out-String).Trim()
"Proceso tras abrir sin red: '$despues'" | Tee-Object -FilePath $log -Append

adb shell screencap -p /sdcard/p04.png
adb pull /sdcard/p04.png "evidencias\P04_$stamp.png" 2>&1 | Out-Null
adb shell rm /sdcard/p04.png
adb logcat -d -s flutter 2>&1 | Out-File "evidencias\P04_${stamp}_logcat.txt" -Encoding utf8
"Lineas de arranque (logcat):" | Tee-Object -FilePath $log -Append
Get-Content "evidencias\P04_${stamp}_logcat.txt" | Select-String -Pattern 'AUTH|DB|NET' | Select-Object -First 15 | Out-String | Tee-Object -FilePath $log -Append
"Tiempo hasta la captura: $([int]((Get-Date) - $inicio).TotalSeconds) s" | Tee-Object -FilePath $log -Append
Write-Host 'Esperado: la app abre directamente en el Catalogo con datos y banner "Sin conexion" (sin pantalla en blanco).' -ForegroundColor Cyan
Write-Host "P04 completada. Evidencia: $log" -ForegroundColor Green
