# Compila la APK release dentro de Docker y la deja en dist\campuslab.apk
# Uso: .\scripts\build-apk.ps1                      (usa API_BASE_URL del .env)
#      .\scripts\build-apk.ps1 -ApiBaseUrl http://192.168.1.50:8000
# La primera vez tarda 10-20 min (descarga imagen ~2-3 GB y dependencias de Gradle).
param([string]$ApiBaseUrl = '')
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'dist', 'evidencias' | Out-Null

if ($ApiBaseUrl -eq '' -and (Test-Path '.env')) {
    foreach ($linea in Get-Content '.env') { if ($linea -match '^\s*API_BASE_URL\s*=\s*(.+)\s*$') { $ApiBaseUrl = $Matches[1].Trim() } }
}
if ($ApiBaseUrl -eq '') { $ApiBaseUrl = 'http://10.0.2.2:8000' }
Write-Host "URL por defecto compilada en la APK: $ApiBaseUrl" -ForegroundColor Cyan

$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\BUILD_apk_$stamp.txt"
docker build -f docker/apk/Dockerfile --target apk --build-arg "API_BASE_URL=$ApiBaseUrl" -t campuslab-apk:local . 2>&1 | Tee-Object -FilePath $log
if ($LASTEXITCODE -ne 0) { Write-Host "Fallo la compilacion. Revisa $log" -ForegroundColor Red; exit 1 }

$id = (docker create campuslab-apk:local).Trim()
docker cp "${id}:/app/campuslab.apk" 'dist\campuslab.apk'
docker rm $id | Out-Null
if (-not (Test-Path 'dist\campuslab.apk')) { Write-Host 'No se pudo extraer la APK' -ForegroundColor Red; exit 1 }

$hash = Get-FileHash 'dist\campuslab.apk' -Algorithm SHA256
$tam = [math]::Round((Get-Item 'dist\campuslab.apk').Length / 1MB, 1)
"APK: dist\campuslab.apk ($tam MB) SHA256=$($hash.Hash) URL=$ApiBaseUrl" | Tee-Object -FilePath $log -Append
Write-Host 'Listo: dist\campuslab.apk' -ForegroundColor Green
