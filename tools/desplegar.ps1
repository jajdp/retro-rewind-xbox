<#
.SYNOPSIS
  Instala el port en una Xbox en modo desarrollador, sube lo que necesita y lo abre.

.DESCRIPTION
  Pasos:

    instalar   sube el .msix y lo instala por el Device Portal
    config     copia package\Config.toml a \LocalState\WiiCompiled (sustituye al que haya)
    disco      sube el disco extraído a \LocalState\GameAssets\DATA y comprueba que llegó entero
    mod        sube Retro Rewind a \LocalState\RetroRewind6 y comprueba que llegó entero
    lanzar     abre el juego y deja una captura en <Build>\capturas
    todo       los cinco, en ese orden; si la consola ya tiene un Config.toml, lo respeta

  El disco y el mod salen de la instalación de Wiicompiled, la de MKW_INSTALL: los mismos con los que se
  compiló el juego. Con MKW_PRODUCTO = 'base' no hay mod que subir.

  ⚠ CUATRO cosas que cuestan caro y están resueltas aquí:

  1. **La PRIMERA instalación en una consola** va a D:\DevelopmentFiles (5 GB casi llenos) y falla con
     «There is not enough space on the disk». Con -Semilla se instala antes un paquete mínimo
     (tools\semilla.ps1) y el completo entra encima, como actualización.

  2. **El espacio de desarrollo son 30 GB FIJOS** para todos los paquetes juntos, y no tiene nada que ver
     con el almacenamiento de juegos. El disco y el mod son 4,8 GB: hay que tener sitio ANTES.

  3. **Abrir el juego por el portal falla a veces** con -2147023880 y al segundo intento va. Se reintenta.

  4. **Recién instalado, el juego puede no tener todavía su carpeta de datos** (LocalState): la consola la
     crea al abrirlo por primera vez. Hasta entonces el portal contesta OK al crear carpetas, no crea
     ninguna, y toda subida falla con «The system cannot find the path specified». Antes de subir nada se
     comprueba y, si hace falta, se abre el juego unos segundos.

.EXAMPLE
  tools\desplegar.ps1 -Paso todo -Host_ 192.168.0.10 -Build D:\mkw\uwp -Semilla
  tools\desplegar.ps1 -Paso lanzar -Host_ 192.168.0.10 -Build D:\mkw\uwp
#>
[CmdletBinding()]
param(
    [ValidateSet('instalar', 'config', 'disco', 'mod', 'lanzar', 'todo')]
    [string]$Paso = 'todo',
    # La IP de la consola, sin puerto.
    [Parameter(Mandatory = $true)][string]$Host_,
    # Carpeta de trabajo del port, la misma que se le dio a compilar.ps1: de ahí sale el .msix.
    [Parameter(Mandatory = $true)][string]$Build,
    # El disco extraído. Por defecto, el que dejó el instalador de Wiicompiled.
    [string]$Disco,
    # La carpeta RetroRewind6. Por defecto, la que se le dio al instalador de Wiicompiled.
    [string]$Mod,
    # Solo en la primera instalación en esa consola.
    [switch]$Semilla,
    # La biblioteca de C++ que exige el manifiesto. Viene con Visual Studio.
    [string]$VCLibs = "${env:ProgramFiles(x86)}\Microsoft SDKs\Windows Kits\10\ExtensionSDKs\Microsoft.VCLibs\14.0\Appx\Retail\x64\Microsoft.VCLibs.x64.14.00.appx"
)
$ErrorActionPreference = 'Stop'

$paquete = & (Join-Path $PSScriptRoot 'paquete.ps1')
$msix = Join-Path $Build "build\$($paquete.Nombre)_$($paquete.Version)_x64.msix"
$portal = Join-Path $PSScriptRoot 'xbox-portal.ps1'
$base = $paquete.Producto -eq 'base'
if ($Paso -in 'disco', 'todo' -and -not $Disco) {
    if (-not $env:MKW_INSTALL) { throw 'falta la variable de entorno MKW_INSTALL (docs\INSTALL.md, §5)' }
    $Disco = Join-Path $env:MKW_INSTALL 'GameAssets\DATA'
}
if ($Paso -eq 'mod' -and $base) { throw "con MKW_PRODUCTO = 'base' no hay mod: es solo de Retro Rewind" }
if ($Paso -in 'mod', 'todo' -and -not $base -and -not $Mod) {
    if (-not $env:MKW_INSTALL) { throw 'falta la variable de entorno MKW_INSTALL (docs\INSTALL.md, §5)' }
    $Mod = (Get-Content -LiteralPath (Join-Path $env:MKW_INSTALL 'install-state.json') -Raw | ConvertFrom-Json).RetroRewindRoot
}

function Portal { pwsh -NoProfile -File $portal @args }

function Instalar-Paquete([string]$ruta) {
    if (-not (Test-Path -LiteralPath $ruta)) { throw "no existe $ruta" }
    $dependencias = @()
    if (Test-Path -LiteralPath $VCLibs) { $dependencias = '-Dependencias', $VCLibs }
    else { Write-Warning "no encuentro ${VCLibs}: si la consola no tiene ya esa biblioteca, la instalación fallará" }
    $r = Portal instalar -Host_ $Host_ -Paquete $ruta @dependencias
    $r | Select-Object -Last 1
    # El portal informa del resultado DENTRO de la respuesta: hay que leerlo, no fiarse del POST.
    if (($r -join ' ') -notmatch '"Success"\s*:\s*true') { throw 'la instalación no terminó bien' }
}

function Paso-Instalar {
    if ($Semilla) {
        '== semilla (primera instalación en esta consola)'
        & (Join-Path $PSScriptRoot 'semilla.ps1') -Build $Build
        Instalar-Paquete (Join-Path $Build "semilla\$($paquete.Nombre)_0.1.0.0_x64-semilla.msix")
    }
    "== instalar $($paquete.Nombre) $($paquete.Version)"
    Instalar-Paquete $msix
}

# Crea una carpeta dentro de LocalState y MIRA que esté: si la consola aún no ha creado LocalState, el
# portal contesta OK igual. En ese caso se abre el juego un momento, que es lo que hace que la cree.
function Asegurar-Carpeta([string]$nombre) {
    foreach ($i in 1..3) {
        Portal carpeta -Host_ $Host_ -Pfn $paquete.Pfn -Ruta '\LocalState' -Nombre $nombre | Out-Null
        if ((Portal listar -Host_ $Host_ -Pfn $paquete.Pfn -Ruta '\LocalState') -match "\b$nombre\b") { return }
        if ($i -eq 3) { throw 'la consola no crea la carpeta de datos del juego: ábrelo una vez con el mando y repite este paso' }
        '   la consola todavía no ha creado la carpeta de datos del juego: se abre un momento y se cierra'
        Portal lanzar -Host_ $Host_ -Pfn $paquete.Pfn -AppId $paquete.AppId | Out-Null
        Start-Sleep -Seconds 10
        Portal parar -Host_ $Host_ -Pfn $paquete.Pfn -AppId $paquete.AppId | Out-Null
        Start-Sleep -Seconds 3
    }
}

function Paso-Config([switch]$Respetar) {
    '== Config.toml a \LocalState\WiiCompiled'
    Asegurar-Carpeta 'WiiCompiled'
    $hay = (Portal listar -Host_ $Host_ -Pfn $paquete.Pfn -Ruta '\LocalState\WiiCompiled') -match '\bConfig\.toml\b'
    if ($hay -and $Respetar) { '   ya hay uno en la consola: se queda como está'; return }
    # Se quita antes el que haya: así el que queda es el nuevo, seguro.
    if ($hay) { Portal borrar -Host_ $Host_ -Pfn $paquete.Pfn -Ruta '\LocalState\WiiCompiled' -Nombre 'Config.toml' | Out-Null }
    $r = Portal subir -Host_ $Host_ -Pfn $paquete.Pfn -Ruta '\LocalState\WiiCompiled' `
        -Archivo (Join-Path (Split-Path $PSScriptRoot -Parent) 'package\Config.toml')
    if (($r -join ' ') -notmatch '->\s*OK') { throw "el portal no aceptó el Config.toml: $r" }
    '   listo'
}

function Subir([string]$origen, [string]$destino) {
    # Nivel a nivel, para que exista toda la ruta antes de extraer nada dentro.
    $partes = $destino.TrimStart('\') -split '\\'
    Asegurar-Carpeta $partes[1]
    for ($i = 2; $i -lt $partes.Count; $i++) {
        Portal carpeta -Host_ $Host_ -Pfn $paquete.Pfn -Ruta ('\' + ($partes[0..($i - 1)] -join '\')) -Nombre $partes[$i] | Out-Null
    }
    pwsh -NoProfile -File (Join-Path $PSScriptRoot 'subir_carpeta.ps1') -Host_ $Host_ -Pfn $paquete.Pfn -Origen $origen -Destino $destino
    if ($LASTEXITCODE) { throw "$destino no quedó completo: mira arriba qué falta" }
}

function Paso-Disco {
    if (-not (Test-Path -LiteralPath (Join-Path $Disco 'sys\main.dol'))) { throw "no parece un disco extraído (falta sys\main.dol): $Disco" }
    "== disco: $Disco -> \LocalState\GameAssets\DATA"
    Subir $Disco '\LocalState\GameAssets\DATA'
}

function Paso-Mod {
    if (-not $Mod -or -not (Test-Path -LiteralPath (Join-Path $Mod 'Binaries\Code.pul'))) { throw "no parece Retro Rewind (falta Binaries\Code.pul): $Mod" }
    "== Retro Rewind: $Mod -> \LocalState\RetroRewind6"
    Subir $Mod '\LocalState\RetroRewind6'
}

function Paso-Lanzar {
    '== lanzar'
    foreach ($i in 1..3) {
        $r = (Portal lanzar -Host_ $Host_ -Pfn $paquete.Pfn -AppId $paquete.AppId) -join ' '
        if ($r -match '->\s*OK') { "   abierto (intento $i)"; break }
        if ($i -eq 3) { throw "no se pudo abrir: $r" }
        "   intento $i rechazado, se reintenta"
        Start-Sleep -Seconds 2
    }
    $capturas = Join-Path $Build 'capturas'
    New-Item -ItemType Directory -Force -Path $capturas | Out-Null
    '   esperando 40 s para la captura'
    Start-Sleep -Seconds 40
    $salida = Join-Path $capturas ('despliegue-{0}.png' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    # La captura vuelve vacía mientras la pantalla está en transición: se reintenta.
    foreach ($i in 1..3) {
        Portal captura -Host_ $Host_ -Salida $salida | Select-Object -Last 1
        if ((Test-Path -LiteralPath $salida) -and (Get-Item -LiteralPath $salida).Length) { return }
        "   captura vacía (intento $i)"
        Start-Sleep -Seconds 5
    }
}

switch ($Paso) {
    'instalar' { Paso-Instalar }
    'config' { Paso-Config }
    'disco' { Paso-Disco }
    'mod' { Paso-Mod }
    'lanzar' { Paso-Lanzar }
    'todo' {
        Paso-Instalar; Paso-Config -Respetar; Paso-Disco
        if (-not $base) { Paso-Mod }
        Paso-Lanzar
    }
}
