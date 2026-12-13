# Muestra la IP del PC en la red local y abre el puerto de la API en el firewall de Windows.
# Ejecutar en PowerShell COMO ADMINISTRADOR: .\scripts\00-red-y-firewall.ps1
param([int]$Puerto = 8000)
$ErrorActionPreference = 'Stop'

$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) { Write-Host 'Abre PowerShell como Administrador para crear la regla del firewall.' -ForegroundColor Yellow; exit 1 }

$regla = Get-NetFirewallRule -DisplayName 'CampusLab API' -ErrorAction SilentlyContinue
if ($null -eq $regla) {
    New-NetFirewallRule -DisplayName 'CampusLab API' -Direction Inbound -Protocol TCP -LocalPort $Puerto -Action Allow -Profile Private,Domain | Out-Null
    Write-Host "Regla de firewall creada para TCP $Puerto (perfiles Privado y Dominio)." -ForegroundColor Green
} else {
    Write-Host 'La regla CampusLab API ya existe.' -ForegroundColor Green
}

Write-Host ''
Write-Host 'IPs IPv4 de este PC (usa la de tu Wi-Fi en API_BASE_URL y en la app):' -ForegroundColor Cyan
Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -notmatch 'vEthernet|WSL|Loopback' } |
    Select-Object InterfaceAlias, IPAddress | Format-Table -AutoSize
Write-Host "Ejemplo: http://IP_DE_TU_WIFI:$Puerto  (la red Wi-Fi debe ser 'Privada' en Windows)"
