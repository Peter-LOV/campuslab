# Ejecuta las pruebas automaticas del backend dentro del contenedor (SQLite temporal).
# Uso: .\scripts\test-backend.ps1
# 'Continue': en PS 5.1 la salida de error de docker/adb no debe abortar el script
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$salida = "evidencias\BACKEND_pytest_$stamp.txt"
$tests = (Resolve-Path 'backend\tests').Path

docker compose build api
docker compose run --rm --no-deps -e DATABASE_URL=sqlite:////tmp/t.db -v "${tests}:/srv/tests" api sh -c "pip install -q --user pytest==9.2.0 httpx==0.29.0 && python -m pytest -q tests" 2>&1 | Tee-Object -FilePath $salida
if ($LASTEXITCODE -ne 0) { Write-Host "FALLARON pruebas del backend. Ver $salida" -ForegroundColor Red; exit 1 }
Write-Host "OK pruebas del backend. Evidencia: $salida" -ForegroundColor Green
