# Convierte a UTF-8 los .txt de evidencias que quedaron mezclados (UTF-8 + UTF-16).
# Causa: en Windows PowerShell 5.1, Out-File -Encoding utf8 escribe UTF-8, pero
# Tee-Object -Append agrega en UTF-16; GitHub muestra esos archivos como binarios.
# Uso (desde la raiz del repo): .\scripts\normalizar-evidencias.ps1
param([string]$Carpeta = 'evidencias')
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
$utf8 = New-Object System.Text.UTF8Encoding $false
$u16 = [System.Text.Encoding]::Unicode
$cambiados = 0
foreach ($f in Get-ChildItem -Path $Carpeta -Filter '*.txt' -File) {
    $b = [System.IO.File]::ReadAllBytes($f.FullName)
    $n = $b.Length
    $tieneCero = [Array]::IndexOf($b, [byte]0) -ge 0
    $bom16 = ($n -ge 2 -and $b[0] -eq 0xFF -and $b[1] -eq 0xFE)
    if (-not $tieneCero -and -not $bom16) { continue }
    $sb = New-Object System.Text.StringBuilder
    $i = 0
    while ($i -lt $n) {
        if ($i + 2 -lt $n -and $b[$i] -eq 0xEF -and $b[$i + 1] -eq 0xBB -and $b[$i + 2] -eq 0xBF) { $i += 3; continue }
        if ($i + 1 -lt $n -and $b[$i] -eq 0xFF -and $b[$i + 1] -eq 0xFE) { $i += 2; continue }
        if ($i + 1 -lt $n -and $b[$i + 1] -eq 0) {
            # Linea en UTF-16: avanzar de 2 en 2 hasta el salto de linea (0A 00)
            $j = $i
            while ($j + 1 -lt $n -and -not ($b[$j] -eq 10 -and $b[$j + 1] -eq 0)) { $j += 2 }
            $j = [Math]::Min($j + 2, $n)
            [void]$sb.Append($u16.GetString($b, $i, $j - $i))
        } else {
            # Linea en UTF-8: hasta el siguiente salto de linea (0A)
            $j = [Array]::IndexOf($b, [byte]10, $i)
            if ($j -lt 0) { $j = $n } else { $j += 1 }
            [void]$sb.Append($utf8.GetString($b, $i, $j - $i))
        }
        $i = $j
    }
    [System.IO.File]::WriteAllText($f.FullName, $sb.ToString(), $utf8)
    Write-Host "Convertido a UTF-8: $($f.Name)"
    $cambiados++
}
Write-Host "Archivos convertidos: $cambiados" -ForegroundColor Green
