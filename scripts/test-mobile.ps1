# Analisis estatico (flutter analyze) + pruebas unitarias (flutter test) dentro de Docker.
# Uso: .\scripts\test-mobile.ps1
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\MOBILE_tests_$stamp.txt"
docker build --progress=plain --no-cache-filter test -f docker/apk/Dockerfile --target test . 2>&1 | Tee-Object -FilePath $log
if ($LASTEXITCODE -ne 0) { Write-Host "FALLARON analisis o pruebas. Ver $log" -ForegroundColor Red; exit 1 }
Write-Host "OK analisis y pruebas de la app. Evidencia: $log" -ForegroundColor Green
