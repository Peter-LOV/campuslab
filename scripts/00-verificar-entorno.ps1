# Verifica que el PC tenga lo necesario: Git, Docker Desktop (Compose v2), .env y opcionalmente adb.
# Uso: .\scripts\00-verificar-entorno.ps1
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
$ok = $true

Write-Host '== Git ==' -ForegroundColor Cyan
if (Get-Command git -ErrorAction SilentlyContinue) { git --version; git config user.name; git config user.email } else { Write-Host 'FALTA Git' -ForegroundColor Red; $ok = $false }

Write-Host '== Docker ==' -ForegroundColor Cyan
if (Get-Command docker -ErrorAction SilentlyContinue) {
    docker --version
    docker compose version
    docker info --format '{{.ServerVersion}}' 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Host 'Docker Desktop no esta iniciado' -ForegroundColor Red; $ok = $false } else { Write-Host 'Docker Desktop en ejecucion' -ForegroundColor Green }
} else { Write-Host 'FALTA Docker Desktop' -ForegroundColor Red; $ok = $false }

Write-Host '== Archivo .env ==' -ForegroundColor Cyan
if (Test-Path '.env') {
    $contenido = Get-Content '.env' -Raw
    if ($contenido -match 'cambia_') { Write-Host '.env existe pero conserva valores de ejemplo (cambia_...). Edita las claves.' -ForegroundColor Yellow } else { Write-Host '.env listo' -ForegroundColor Green }
} else { Write-Host 'No existe .env: ejecuta  Copy-Item .env.example .env  y edita los valores' -ForegroundColor Yellow }

Write-Host '== adb (solo para pruebas en el telefono) ==' -ForegroundColor Cyan
if (Get-Command adb -ErrorAction SilentlyContinue) { adb version | Select-Object -First 1; adb devices } else { Write-Host 'adb no encontrado (opcional hasta el dia 3). Ver README, seccion Requisitos.' -ForegroundColor Yellow }

if ($ok) { Write-Host 'Entorno OK' -ForegroundColor Green } else { Write-Host 'Corrige lo marcado en rojo' -ForegroundColor Red; exit 1 }
