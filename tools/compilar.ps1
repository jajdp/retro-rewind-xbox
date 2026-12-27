<#
.SYNOPSIS
  Construye el port UWP, de la instalación de PC de Wiicompiled al .msix firmado.

.DESCRIPTION
  Pasos, en orden:

    overlay     copia runtime\, aurora-main\ y projects\ de Wiicompiled a <Build>\port
    parchar     aplica los parches de tools\parchar_uwp.py sobre esa copia
    compdb      saca la lista de órdenes de compilación (compile_commands.json) con ninja
    compilar    compila todo con clang y el ABI de MSVC (tools\lanzar.cmd)
    enlazar     enlaza el ejecutable con lld (tools\enlazar.cmd)
    empaquetar  arma y firma el .msix
    todo        los seis, en ese orden

  Y aparte, porque solo hace falta la PRIMERA vez que se instala en una consola (lo llama solo
  `desplegar.ps1 -Semilla`):

    semilla     arma el paquete mínimo 0.1.0.0

  La instalación de Wiicompiled no se toca nunca: todo se hace en <Build>.

  De la misma compilación salen dos juegos. Por defecto, Retro Rewind; con MKW_PRODUCTO = 'base', el Mario
  Kart Wii original: basta con repetir enlazar y empaquetar.

.EXAMPLE
  tools\compilar.ps1 todo -Build D:\mkw\uwp
  tools\compilar.ps1 enlazar -Build D:\mkw\uwp
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('overlay', 'parchar', 'compdb', 'compilar', 'enlazar', 'semilla', 'empaquetar', 'todo')]
    [string]$Paso,
    # Carpeta de trabajo del port: ahí van la copia parcheada, los objetos y el .msix.
    [Parameter(Mandatory = $true)][string]$Build,
    # Compilaciones a la vez.
    [int]$Jobs = [Environment]::ProcessorCount
)
$ErrorActionPreference = 'Stop'

foreach ($v in 'MKW_INSTALL', 'MKW_UWP_DEP') {
    $valor = [Environment]::GetEnvironmentVariable($v)
    if (-not $valor) { throw "falta la variable de entorno $v (docs\INSTALL.md, §5)" }
    if (-not (Test-Path -LiteralPath $valor)) { throw "$v apunta a una carpeta que no existe: $valor" }
}
$arbol = Join-Path (Resolve-Path -LiteralPath $env:MKW_INSTALL).Path 'BuildWorkspace'
if (-not (Test-Path -LiteralPath (Join-Path $arbol 'native-build\build.ninja'))) {
    throw "MKW_INSTALL tiene que ser la carpeta Install que dejó el instalador de Wiicompiled, con BuildWorkspace\native-build dentro: $env:MKW_INSTALL"
}
New-Item -ItemType Directory -Force -Path $Build | Out-Null
$uwp = (Resolve-Path -LiteralPath $Build).Path
$overlay = Join-Path $uwp 'port'
$obj = Join-Path $uwp 'obj'
$salida = Join-Path $uwp 'build'
$compdb = Join-Path $uwp 'compile_commands.json'
$paquete = & (Join-Path $PSScriptRoot 'paquete.ps1')
$exe = Join-Path $salida $(if ($paquete.Producto -eq 'base') { 'MarioKartWii.exe' } else { 'RetroRewind.exe' })
$msix = Join-Path $salida "$($paquete.Nombre)_$($paquete.Version)_x64.msix"

function Paso-Overlay {
    "== overlay: copiando el árbol limpio a $overlay"
    New-Item -ItemType Directory -Force -Path $overlay | Out-Null
    foreach ($sub in 'runtime', 'aurora-main', 'projects') {
        # /IS /IT copia también lo que parece igual: así un archivo ya parcheado vuelve a estar limpio.
        robocopy "$arbol\$sub" "$overlay\$sub" /E /IS /IT /NFL /NDL /NJH /NJS /NP /R:1 /W:1 | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy no pudo copiar $sub (código $LASTEXITCODE)" }
    }
    # Varios archivos del runtime incluyen este por su ruta relativa. Lo demás de generated\ se compila donde está.
    New-Item -ItemType Directory -Force -Path (Join-Path $overlay 'generated') | Out-Null
    Copy-Item -LiteralPath (Join-Path $arbol 'generated\RuntimeConfig.h') -Destination (Join-Path $overlay 'generated') -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\src\uwp_main.cpp') -Destination (Join-Path $overlay 'runtime\src') -Force
    '   listo'
}

function Paso-Parchar {
    '== parchar'
    py -3 -X utf8 (Join-Path $PSScriptRoot 'parchar_uwp.py') $overlay
    if ($LASTEXITCODE) { throw 'algún parche no se aplicó: mira arriba cuál' }
}

function Paso-Compdb {
    '== compdb: la lista de órdenes de compilación'
    $ninja = Join-Path $env:MKW_INSTALL 'Toolkit\Ninja\ninja.exe'
    Push-Location (Join-Path $arbol 'native-build')
    try { & $ninja -t compdb | Set-Content -LiteralPath $compdb -Encoding utf8 }
    finally { Pop-Location }
    if ($LASTEXITCODE) { throw 'ninja no pudo sacar la lista' }
    '   {0:N1} MB' -f ((Get-Item -LiteralPath $compdb).Length / 1MB)
}

function Paso-Compilar {
    "== compilar: clang con el ABI de MSVC, $Jobs a la vez"
    New-Item -ItemType Directory -Force -Path $obj | Out-Null
    & (Join-Path $PSScriptRoot 'lanzar.cmd') $compdb $obj --jobs $Jobs `
        '--solo=runtime,aurora,generated,third_party,deps' "--overlay=$($overlay -replace '\\', '/')"
    if ($LASTEXITCODE) { throw "hay archivos que no compilaron: mira $obj\informe.json" }
}

function Paso-Enlazar {
    "== enlazar: $([IO.Path]::GetFileName($exe))"
    New-Item -ItemType Directory -Force -Path $salida | Out-Null
    & (Join-Path $PSScriptRoot 'enlazar.cmd') $obj $exe "--producto=$($paquete.Producto)"
    if ($LASTEXITCODE) { throw "no se enlazó el ejecutable: mira $salida\enlace.log" }
}

function Paso-Empaquetar {
    "== empaquetar: $($paquete.Nombre) $($paquete.Version), firmado por $($paquete.Editor)"
    py -3 -X utf8 (Join-Path $PSScriptRoot 'empaquetar_uwp.py') $exe $msix
    if ($LASTEXITCODE) { throw 'no se pudo hacer el paquete' }
}

switch ($Paso) {
    'overlay' { Paso-Overlay }
    'parchar' { Paso-Parchar }
    'compdb' { Paso-Compdb }
    'compilar' { Paso-Compilar }
    'enlazar' { Paso-Enlazar }
    'semilla' { & (Join-Path $PSScriptRoot 'semilla.ps1') -Build $uwp }
    'empaquetar' { Paso-Empaquetar }
    'todo' { Paso-Overlay; Paso-Parchar; Paso-Compdb; Paso-Compilar; Paso-Enlazar; Paso-Empaquetar }
}
