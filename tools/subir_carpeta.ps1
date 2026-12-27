<#
.SYNOPSIS
  Sube una carpeta entera —el disco extraído o Retro Rewind— al LocalState de la Xbox, en ZIP y por lotes.

.DESCRIPTION
  Son 2,5 GB en 2.043 archivos (el disco) y 1,9 GB en 3.643 (el mod): de uno en uno sería una petición por
  archivo. El portal acepta un ZIP y lo extrae en la consola (extract=true), así que se agrupa.

  ⚠⚠ **El portal no extrae los ZIP grandes**: contesta InternalServerError, sin explicación, y no deja nada
  en la consola. El tamaño a partir del cual falla CAMBIA de un día a otro: han entrado de 360 MB y han
  fallado de 150. Por eso aquí los lotes se cortan por tamaño (-LoteMB, 100 por defecto) y al final se
  comprueba, archivo por archivo, lo que hay de verdad en la consola.

  **Se puede repetir.** Antes de enviar mira qué hay ya en la consola y solo manda lo que falta: si la
  subida se corta, basta con dar otra vez la misma orden.

  Los ZIP se hacen SIN comprimir: los datos del juego ya vienen comprimidos, así que comprimir no baja el
  tamaño y sí cuesta tiempo.

  Lo normal es no llamarlo a mano: lo hacen `desplegar.ps1 -Paso disco` y `desplegar.ps1 -Paso mod`.

.EXAMPLE
  tools\subir_carpeta.ps1 -Host_ 192.168.0.10 -Origen D:\mkw\RetroRewind6 -Destino '\LocalState\RetroRewind6'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Host_,
    # La carpeta del PC: se sube todo lo que hay dentro.
    [Parameter(Mandatory = $true)][string]$Origen,
    # Dónde queda en la consola. La carpeta tiene que existir ya: la crea desplegar.ps1.
    [Parameter(Mandatory = $true)][string]$Destino,
    # El nombre completo del paquete. Lleva la VERSIÓN dentro: con una que no esté instalada, el portal
    # responde InternalServerError a todo. Por defecto, el del manifiesto (tools\paquete.ps1).
    [string]$Pfn,
    [string]$Trabajo = (Join-Path $env:TEMP 'mkw-subida'),
    [int]$LoteMB = 100
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

if (-not $Pfn) { $Pfn = (& (Join-Path $PSScriptRoot 'paquete.ps1')).Pfn }
$Origen = (Resolve-Path -LiteralPath $Origen).Path.TrimEnd('\')
$Destino = $Destino.TrimEnd('\')
$portal = Join-Path $PSScriptRoot 'xbox-portal.ps1'
$auditor = Join-Path $PSScriptRoot 'auditar_carpeta.ps1'
$limite = $LoteMB * 1MB
New-Item -ItemType Directory -Force -Path $Trabajo | Out-Null

# ⚠ Al extraer un ZIP, el portal NO sobrescribe: si el archivo ya está, deja al lado `nombre_0.ext`. (Los que
# se suben sueltos sí los sustituye.) Así que primero se mira qué hay y solo va lo que falta.
$todos = @(Get-ChildItem -LiteralPath $Origen -Recurse -File -Force)
$pendientes = Join-Path $Trabajo ('pendientes-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$previo = pwsh -NoProfile -File $auditor -Host_ $Host_ -Pfn $Pfn -Origen $Origen -Destino $Destino -Reparar -Informe $pendientes
if ($LASTEXITCODE -and -not (Test-Path -LiteralPath $pendientes)) { throw "no se pudo mirar qué hay en la consola: $previo" }
$previo | Where-Object { $_ -like 'quitad*' }
$faltan = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
if (Test-Path -LiteralPath $pendientes) { Get-Content -LiteralPath $pendientes | ForEach-Object { [void]$faltan.Add($_) } }
$archivos = @($todos | Where-Object { $faltan.Contains($_.FullName) })
if ($archivos.Count -lt $todos.Count) { "{0:N0} archivos ya están en la consola y no se vuelven a subir" -f ($todos.Count - $archivos.Count) }
"{0:N0} archivos, {1:N2} GB, lotes de hasta {2} MB" -f $archivos.Count,
    (($archivos | Measure-Object -Property Length -Sum).Sum / 1GB), $LoteMB

$lote = [System.Collections.Generic.List[object]]::new()
$peso = 0L
$n = 0
$subidos = 0

function Enviar-Lote($items, $indice) {
    if ($items.Count -eq 0) { return 0 }
    $zip = Join-Path $Trabajo ("lote{0:d3}.zip" -f $indice)
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
    $a = [System.IO.Compression.ZipFile]::Open($zip, 'Create')
    try {
        foreach ($f in $items) {
            $entrada = $f.FullName.Substring($Origen.Length + 1).Replace('\', '/')
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $a, $f.FullName, $entrada, [System.IO.Compression.CompressionLevel]::NoCompression)
        }
    } finally { $a.Dispose() }
    $mb = (Get-Item -LiteralPath $zip).Length / 1MB
    $t = Get-Date
    # ⚠ La respuesta del portal se MIRA: con el almacenamiento lleno, cada lote contesta
    # «InternalServerError … There is not enough space on the disk», y sin mirarla el fallo solo aparece
    # después, con el juego cerrándose al pedir un archivo que no está.
    $respuesta = pwsh -NoProfile -File $portal subir -Host_ $Host_ -Pfn $Pfn -Ruta $Destino -Archivo $zip -Extraer 2>&1
    if ($respuesta -notmatch '->\s*OK') {
        Write-Host ("lote {0:d3}  FALLO: {1}" -f $indice, (($respuesta | Select-Object -Last 1) -replace '\s+', ' '))
        Remove-Item -LiteralPath $zip -Force
        throw "el portal rechazó el lote $indice; se para aquí para no dejar la carpeta a medias"
    }
    # Write-Host y no la salida normal: lo que una función escribe a la salida se DEVUELVE, y entonces el
    # contador de arriba recibe una lista en vez de un número.
    Write-Host ("lote {0:d3}  {1,5:N0} archivos  {2,7:N1} MB  {3,5:N1} s" -f $indice, $items.Count, $mb, ((Get-Date) - $t).TotalSeconds)
    Remove-Item -LiteralPath $zip -Force
    return $items.Count
}

# Un archivo que ya pase del lote no cabe en ningún ZIP: se sube TAL CUAL, sin -Extraer, a su carpeta. El
# tope del portal es de la extracción, no de la subida.
$grandes = @($archivos | Where-Object { $_.Length -gt $limite })
$archivos = @($archivos | Where-Object { $_.Length -le $limite })
if ($grandes.Count) { "{0} archivo(s) pasan del lote y van sueltos, sin extraer" -f $grandes.Count }

foreach ($f in $archivos) {
    if ($peso + $f.Length -gt $limite -and $lote.Count -gt 0) {
        $subidos += Enviar-Lote $lote (++$n)
        $lote.Clear(); $peso = 0
    }
    $lote.Add($f); $peso += $f.Length
}
if ($lote.Count) { $subidos += Enviar-Lote $lote (++$n) }

# ⚠ Al extraer un lote, la consola crea sus carpetas; al subir un archivo suelto, NO: si la suya no existe
# todavía, el portal contesta «cannot find the path specified». Se crean antes, nivel a nivel.
$creadas = @{ '\LocalState' = $true }
function Crear-Carpeta([string]$ruta) {
    if ($creadas[$ruta]) { return }
    $padre = Split-Path $ruta -Parent
    Crear-Carpeta $padre
    pwsh -NoProfile -File $portal carpeta -Host_ $Host_ -Pfn $Pfn -Ruta $padre -Nombre (Split-Path $ruta -Leaf) 2>&1 | Out-Null
    $creadas[$ruta] = $true
}

foreach ($f in $grandes) {
    $rel = $f.FullName.Substring($Origen.Length + 1)
    $carpeta = ($Destino + '\' + (Split-Path $rel -Parent)).TrimEnd('\')
    Crear-Carpeta $carpeta
    $t = Get-Date
    $r = pwsh -NoProfile -File $portal subir -Host_ $Host_ -Pfn $Pfn -Ruta $carpeta -Archivo $f.FullName 2>&1
    if ($r -notmatch '->\s*OK') {
        Write-Host ("suelto   {0,-24} FALLO: {1}" -f $f.Name, (($r | Select-Object -Last 1) -replace '\s+', ' '))
        throw "el portal rechazó $($f.Name)"
    }
    Write-Host ("suelto   {0,-24} {1,7:N1} MB  {2,5:N1} s" -f $f.Name, ($f.Length / 1MB), ((Get-Date) - $t).TotalSeconds)
    $subidos++
}

"TOTAL enviado: $subidos archivos en $n lotes"

# ⚠ ESTO NO ES ADORNO. El portal responde OK a lo que entra, y el guion no puede saber lo que no envió: si
# el almacenamiento se llena a medias, el juego abre igual y falla más tarde. La única prueba es mirar.
"`n== comprobando contra el origen"
pwsh -NoProfile -File $auditor -Host_ $Host_ -Pfn $Pfn -Origen $Origen -Destino $Destino
if ($LASTEXITCODE -ne 0) {
    Write-Warning 'No quedó completa. Si fue por espacio, libera sitio y repite la misma orden: solo sube lo que falte.'
    exit 1
}
