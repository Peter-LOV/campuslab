# P01 - Instalar la APK en un dispositivo Android y ejecutarla.
# Requisitos: adb (Android platform-tools en el PATH), depuracion USB activa, telefono por cable USB.
# Uso: .\scripts\p01-instalar-apk.ps1   (opcional: -Apk ruta\a\campuslab.apk)
param([string]$Apk = 'dist\campuslab.apk')
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P01_$stamp.txt"
$paquete = 'ec.upse.campuslab'

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Host 'adb no esta en el PATH. Descarga "SDK Platform-Tools for Windows", descomprime en C:\platform-tools y ejecuta:' -ForegroundColor Red
    Write-Host '  $env:Path += ";C:\platform-tools"' -ForegroundColor Yellow
    exit 1
}
if (-not (Test-Path $Apk)) { Write-Host "No existe $Apk. Ejecuta antes .\scripts\build-apk.ps1" -ForegroundColor Red; exit 1 }

"P01 - $(Get-Date -Format s)" | Out-File $log -Encoding utf8
$hash = Get-FileHash $Apk -Algorithm SHA256
"APK: $Apk SHA256=$($hash.Hash)" | Tee-Object -FilePath $log -Append
adb devices -l 2>&1 | Out-String | Tee-Object -FilePath $log -Append
$modelo = (adb shell getprop ro.product.model 2>&1 | Out-String).Trim()
$android = (adb shell getprop ro.build.version.release 2>&1 | Out-String).Trim()
"Dispositivo: $modelo - Android $android" | Tee-Object -FilePath $log -Append

adb install -r $Apk 2>&1 | Out-String | Tee-Object -FilePath $log -Append
adb shell dumpsys package $paquete 2>&1 | Select-String -Pattern 'versionName|firstInstallTime|lastUpdateTime' | Out-String | Tee-Object -FilePath $log -Append

adb shell monkey -p $paquete -c android.intent.category.LAUNCHER 1 2>&1 | Out-Null
Start-Sleep -Seconds 4
$procesoId = (adb shell pidof $paquete 2>&1 | Out-String).Trim()
if ($procesoId -ne '') { "App en ejecucion (pid $procesoId)" | Tee-Object -FilePath $log -Append } else { 'La app NO esta en ejecucion' | Tee-Object -FilePath $log -Append }

adb shell screencap -p /sdcard/p01.png
adb pull /sdcard/p01.png "evidencias\P01_$stamp.png" 2>&1 | Out-Null
adb shell rm /sdcard/p01.png
"captura: evidencias\P01_$stamp.png" | Tee-Object -FilePath $log -Append
Write-Host "P01 completada. Evidencia: $log" -ForegroundColor Green
