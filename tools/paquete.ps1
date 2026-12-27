<#
.SYNOPSIS
  Dice cómo se llama el paquete que se está haciendo: versión, familia y nombre completo.

.DESCRIPTION
  Todo sale de dos sitios, para que no haya números ni nombres repetidos por los guiones:

    - la versión, de package\Package.appxmanifest;
    - el editor (Publisher), del certificado de MKW_CERT_THUMBPRINT. Windows exige que los dos
      sean idénticos, así que el manifiesto que viaja en el paquete se escribe con ese nombre y no
      hay que editarlo a mano.

  El final del nombre de la familia (13 letras) lo calcula Windows a partir del editor: SHA-256 de
  su texto en UTF-16, los 8 primeros bytes, en base 32 de Crockford. Aquí se calcula igual.

  Del mismo árbol salen dos juegos, y cada uno es un paquete distinto, con su propia carpeta de datos
  en la consola: Retro Rewind, que es lo normal, y el Mario Kart Wii original, si MKW_PRODUCTO vale
  «base». El manifiesto es el mismo: aquí se le cambian los nombres.

  Lo usan los demás guiones. Suelto sirve para ver los datos:

.EXAMPLE
  tools\paquete.ps1
  tools\paquete.ps1 -Version 0.1.0.0 -Manifiesto D:\mkw\uwp\AppxManifest.xml
#>
[CmdletBinding()]
param(
    # Otra versión que la del manifiesto (la semilla usa la 0.1.0.0).
    [string]$Version,
    # Si se da, escribe ahí el manifiesto definitivo, con el editor y la versión puestos.
    [string]$Manifiesto,
    # Para llamarlo desde Python.
    [switch]$Json
)
$ErrorActionPreference = 'Stop'

$plantilla = Join-Path (Split-Path $PSScriptRoot -Parent) 'package\Package.appxmanifest'
$texto = [IO.File]::ReadAllText($plantilla)
$producto = if ($env:MKW_PRODUCTO) { $env:MKW_PRODUCTO } else { 'retro' }
if ($producto -notin 'retro', 'base') { throw "MKW_PRODUCTO tiene que valer «retro» o «base», y vale «$producto»" }
if ($producto -eq 'base') {
    $texto = $texto.Replace('WiiCompiled-RetroRewind', 'WiiCompiled-MarioKartWii').
        Replace('Mario Kart Wii Retro Rewind', 'Mario Kart Wii').
        Replace('a128a7f4-4516-48af-9d82-f6cead10555d', '3f6c2a1e-7b4d-4c58-9e21-0d5a8f1b6c33')
}
$identidad = [regex]::Match($texto, '<Identity\b[^>]*>').Value
$nombre = [regex]::Match($identidad, '\bName="([^"]+)"').Groups[1].Value
if (-not $Version) { $Version = [regex]::Match($identidad, '\bVersion="([^"]+)"').Groups[1].Value }

$huella = ($env:MKW_CERT_THUMBPRINT -replace '\s', '')
if (-not $huella) { throw 'falta MKW_CERT_THUMBPRINT: la huella SHA-1 de tu certificado de firma (docs\INSTALL.md, §4)' }
$certificado = Get-Item -LiteralPath "Cert:\CurrentUser\My\$huella" -ErrorAction SilentlyContinue
if (-not $certificado) { throw "no hay ningún certificado con la huella $huella en Cert:\CurrentUser\My" }
$editor = $certificado.Subject

$bytes = [Security.Cryptography.SHA256]::HashData([Text.Encoding]::Unicode.GetBytes($editor))
$bits = (-join ($bytes[0..7] | ForEach-Object { [Convert]::ToString($_, 2).PadLeft(8, '0') })) + '0'
$sufijo = -join (0..12 | ForEach-Object { '0123456789abcdefghjkmnpqrstvwxyz'[[Convert]::ToInt32($bits.Substring($_ * 5, 5), 2)] })

if ($Manifiesto) {
    $seguro = [Security.SecurityElement]::Escape($editor)
    $visible = [Security.SecurityElement]::Escape(($editor -replace '^CN=([^,]+).*$', '$1'))
    $nueva = $identidad -replace '\bPublisher="[^"]*"', "Publisher=`"$seguro`"" -replace '\bVersion="[^"]*"', "Version=`"$Version`""
    $final = $texto.Replace($identidad, $nueva) -replace '<PublisherDisplayName>[^<]*<', "<PublisherDisplayName>$visible<"
    New-Item -ItemType Directory -Force -Path (Split-Path $Manifiesto -Parent) | Out-Null
    [IO.File]::WriteAllText($Manifiesto, $final)
}

$datos = [pscustomobject]@{
    Producto = $producto
    Nombre   = $nombre
    Version  = $Version
    Editor   = $editor
    Familia  = "${nombre}_$sufijo"
    Pfn      = "${nombre}_${Version}_x64__$sufijo"
    AppId    = "${nombre}_$sufijo!App"
}
if ($Json) { $datos | ConvertTo-Json -Compress } else { $datos }
