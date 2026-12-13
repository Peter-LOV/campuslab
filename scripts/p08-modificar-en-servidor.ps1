# P08 - Modificar un dato en el servidor y actualizar desde la app.
# Cambia el nombre y la descripcion del equipo LAB-001 directamente en PostgreSQL.
# Uso: .\scripts\p08-modificar-en-servidor.ps1   (opcional: -Codigo LAB-002)
param([string]$Codigo = 'LAB-001', [string]$Base = 'http://localhost:8000')
# 'Continue': en PS 5.1 la salida de error de docker/adb no debe abortar el script
$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$log = "evidencias\P08_$stamp.txt"

$dbUser = ''; $dbName = ''; $clave = ''
foreach ($linea in Get-Content '.env') {
    if ($linea -match '^\s*POSTGRES_USER\s*=\s*(.+)\s*$') { $dbUser = $Matches[1].Trim() }
    if ($linea -match '^\s*POSTGRES_DB\s*=\s*(.+)\s*$') { $dbName = $Matches[1].Trim() }
    if ($linea -match '^\s*SEED_PASSWORD\s*=\s*(.+)\s*$') { $clave = $Matches[1].Trim() }
}
if ($Codigo -notmatch '^[A-Z]{3}-[0-9]{3}$') { Write-Host 'Codigo invalido (formato LAB-001)' -ForegroundColor Red; exit 1 }

"P08 - $(Get-Date -Format s) - Equipo: $Codigo" | Out-File $log -Encoding utf8
$marca = Get-Date -Format 'HH:mm:ss'

$sql = "UPDATE equipos SET nombre = regexp_replace(nombre, ' \(P08 .*\)`$', '') || ' (P08 $marca)', descripcion = 'Modificado en el servidor durante la prueba P08 a las $marca', actualizado_en = now() WHERE codigo = '$Codigo';`nSELECT codigo, nombre, actualizado_en FROM equipos WHERE codigo = '$Codigo';"
"SQL ejecutado:`n$sql" | Out-File $log -Append -Encoding utf8
$sql | docker compose exec -T db psql -U $dbUser -d $dbName 2>&1 | Tee-Object -FilePath $log -Append

# Confirma via API lo que vera la app
$cuerpo = @{ username = 'estudiante1'; password = $clave } | ConvertTo-Json
$tokens = Invoke-RestMethod -Method Post -Uri "$Base/auth/login" -Body $cuerpo -ContentType 'application/json' -TimeoutSec 8 -ErrorAction Stop
$lista = Invoke-RestMethod -Uri "$Base/equipos" -Headers @{ Authorization = "Bearer $($tokens.access_token)" } -TimeoutSec 8 -ErrorAction Stop
# En PS 5.1 el arreglo JSON llega como un solo objeto: se filtra desde la variable
$equipo = $lista | Where-Object { $_.codigo -eq $Codigo }
"API ahora devuelve: nombre='$($equipo.nombre)' actualizado_en=$($equipo.actualizado_en)" | Tee-Object -FilePath $log -Append

Write-Host ''
Write-Host "Ahora en el telefono: Catalogo -> desliza hacia abajo (o boton actualizar)." -ForegroundColor Cyan
Write-Host "Esperado: '$Codigo' muestra '(P08 $marca)' y cambia la hora de 'Ultima actualizacion'." -ForegroundColor Cyan
if (Get-Command adb -ErrorAction SilentlyContinue) {
    Read-Host 'Pulsa Enter cuando la app muestre el cambio para capturar la pantalla'
    adb shell screencap -p /sdcard/p08.png
    adb pull /sdcard/p08.png "evidencias\P08_$stamp.png" | Out-Null
    adb shell rm /sdcard/p08.png
    Read-Host 'Cierra la app, activa modo avion, vuelve a abrirla (dato persistido). Enter para capturar'
    adb shell screencap -p /sdcard/p08b.png
    adb pull /sdcard/p08b.png "evidencias\P08_${stamp}_persistido.png" | Out-Null
    adb shell rm /sdcard/p08b.png
    "capturas: evidencias\P08_$stamp.png y evidencias\P08_${stamp}_persistido.png" | Tee-Object -FilePath $log -Append
}
Write-Host "P08 lista. Evidencia: $log" -ForegroundColor Green
