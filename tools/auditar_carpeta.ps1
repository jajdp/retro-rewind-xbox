<#
.SYNOPSIS
  Compara una carpeta del PC con lo que hay DE VERDAD en el LocalState de la Xbox.

.DESCRIPTION
  Por qué existe: una subida que se queda a medias no da la cara. Si el almacenamiento de desarrollo se
  llena, faltan archivos y el juego abre igual; el fallo aparece después, en la pista que los usa.

  Recorre las dos partes y dice, carpeta por carpeta, cuántos archivos y cuántos MB faltan. Repetir la
  subida manda solo eso.

  Usa el API JSON del portal (`/api/filesystem/apps/files`), no el listado en tabla: leer la tabla de texto
  da falsos positivos con los nombres largos.

  ⚠ **Al extraer un ZIP, el portal no sobrescribe.** Si trae un archivo que ya existe, crea `nombre_0.ext`,
  `nombre_1.ext`… Aquí se cuentan como copias repetidas, que solo ocupan sitio.

.PARAMETER Informe
  Archivo de texto donde escribir la lista de rutas que faltan, una por línea. Lo usa subir_carpeta.ps1.

.PARAMETER Reparar
  Borra de la consola las copias repetidas y los archivos que tengan otro tamaño, para que
  subir_carpeta.ps1 pueda poner los buenos. No toca nada más.

.EXAMPLE
  tools\auditar_carpeta.ps1 -Host_ 192.168.0.10 -Origen D:\mkw\RetroRewind6 -Destino '\LocalState\RetroRewind6'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Host_,
    [int]$Puerto = 11443,
    # La carpeta del PC.
    [Parameter(Mandatory = $true)][string]$Origen,
    # La de la consola.
    [Parameter(Mandatory = $true)][string]$Destino,
    # El nombre completo del paquete instalado. Por defecto, el del manifiesto (tools\paquete.ps1).
    [string]$Pfn,
    [string]$Informe,
    [switch]$Reparar
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http

if (-not $Pfn) { $Pfn = (& (Join-Path $PSScriptRoot 'paquete.ps1')).Pfn }
$Origen = (Resolve-Path -LiteralPath $Origen).Path.TrimEnd('\')
$Destino = $Destino.TrimEnd('\')
$credenciales = "$env:LOCALAPPDATA\xbox-devportal\credenciales.txt"
if (-not (Test-Path -LiteralPath $credenciales)) { throw "falta $credenciales, con una línea «usuario:contraseña» (docs\INSTALL.md, §3)" }
$base = "https://${Host_}:$Puerto"
$auth = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(
    (Get-Content -LiteralPath $credenciales -Raw).Trim()))
$h = [System.Net.Http.HttpClientHandler]::new()
$h.ServerCertificateCustomValidationCallback = [System.Net.Http.HttpClientHandler]::DangerousAcceptAnyServerCertificateValidator
$h.UseCookies = $false
$cliente = [System.Net.Http.HttpClient]::new($h)
$cliente.Timeout = [TimeSpan]::FromMinutes(10)
$cliente.DefaultRequestHeaders.Add('Authorization', $auth)
# Para borrar, el portal pide el token que él mismo entrega en cualquier respuesta.
$r = $cliente.GetAsync("$base/api/app/packagemanager/packages").Result
if (-not $r) { throw "la consola $Host_ no contesta" }
$token = [regex]::Match(($r.Headers.GetValues('Set-Cookie') -join ','), 'CSRF-Token=([^;,\s]+)').Groups[1].Value
$cliente.DefaultRequestHeaders.Add('X-CSRF-Token', $token)
$cliente.DefaultRequestHeaders.Add('Cookie', "CSRF-Token=$token")

function Contenido([string]$ruta) {
    $url = "$base/api/filesystem/apps/files?knownfolderid=LocalAppData" +
           "&packagefullname=$Pfn&path=$([Uri]::EscapeDataString($ruta))"
    $r = $cliente.GetAsync($url).Result
    # Sin respuesta no se sabe qué hay: tomarlo por «vacío» haría subirlo todo otra vez.
    if (-not $r) { throw "la consola $Host_ dejó de contestar" }
    if (-not $r.IsSuccessStatusCode) { return @() }     # la carpeta no existe todavía
    return @(($r.Content.ReadAsStringAsync().Result | ConvertFrom-Json).Items)
}

function Borrar([string]$ruta, [string]$nombre) {
    $url = "$base/api/filesystem/apps/file?knownfolderid=LocalAppData&packagefullname=$Pfn" +
           "&path=$([Uri]::EscapeDataString($ruta))&filename=$([Uri]::EscapeDataString($nombre))"
    $r = $cliente.SendAsync([System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Delete, $url)).Result
    return [bool]($r -and $r.IsSuccessStatusCode)
}

$carpetas = @('') + (Get-ChildItem -LiteralPath $Origen -Recurse -Directory -Force |
    ForEach-Object { $_.FullName.Substring($Origen.Length + 1) })
"{0} carpetas que revisar en {1}" -f $carpetas.Count, $Origen

$total = 0
$faltan = [System.Collections.Generic.List[object]]::new()
$resumen = [System.Collections.Generic.List[object]]::new()
$repetidos = [System.Collections.Generic.List[object]]::new()
$cambiados = [System.Collections.Generic.List[object]]::new()

foreach ($rel in $carpetas) {
    $local = if ($rel) { Join-Path $Origen $rel } else { $Origen }
    $aqui = @(Get-ChildItem -LiteralPath $local -File -Force)
    if ($aqui.Count -eq 0) { continue }
    $total += $aqui.Count

    $remoto = if ($rel) { $Destino + '\' + $rel } else { $Destino }
    $alla = @{}
    foreach ($i in (Contenido $remoto)) {
        if ($i.Type -eq 32) { $alla[$i.Name] = [long]$i.FileSize }
    }

    $suyos = @{}
    foreach ($f in $aqui) { $suyos[$f.Name] = $f.Length }
    foreach ($nombre in $alla.Keys) {
        $dato = [pscustomobject]@{ Ruta = $remoto; Nombre = $nombre; Tam = $alla[$nombre] }
        if ($suyos.ContainsKey($nombre)) {
            if ($suyos[$nombre] -ne $alla[$nombre]) { $cambiados.Add($dato) }
        } elseif ($nombre -match '^(.+)_\d+(\.[^.]*)?$' -and $suyos.ContainsKey($Matches[1] + $Matches[2])) {
            $repetidos.Add($dato)
        }
    }

    # Falta si no está, o si está con otro tamaño (subida cortada a medias).
    $perdidos = @($aqui | Where-Object { -not $alla.ContainsKey($_.Name) -or $alla[$_.Name] -ne $_.Length })
    if ($perdidos.Count) {
        $resumen.Add([pscustomobject]@{
            Carpeta = if ($rel) { $rel } else { '(raíz)' }
            Hay     = $aqui.Count - $perdidos.Count
            Faltan  = $perdidos.Count
            MB      = [math]::Round((($perdidos | Measure-Object -Property Length -Sum).Sum / 1MB), 1)
        })
        foreach ($p in $perdidos) { $faltan.Add($p.FullName) }
    }
}

$mbRepetidos = ($repetidos | Measure-Object -Property Tam -Sum).Sum / 1MB
if ($Reparar) {
    $fallos = 0
    foreach ($x in @($repetidos) + @($cambiados)) { if (-not (Borrar $x.Ruta $x.Nombre)) { $fallos++ } }
    if ($repetidos.Count) { "quitadas {0:N0} copias repetidas, {1:N1} MB" -f $repetidos.Count, $mbRepetidos }
    if ($cambiados.Count) { "quitados {0:N0} archivos que tenían otro tamaño" -f $cambiados.Count }
    if ($fallos) { throw "$fallos archivos no se pudieron borrar" }
} elseif ($repetidos.Count) {
    "`nSOBRAN {0:N0} copias repetidas, {1:N1} MB. Se quitan repitiendo esta orden con -Reparar." -f $repetidos.Count, $mbRepetidos
    if ($resumen.Count -eq 0) { exit 1 }
}

if ($resumen.Count -eq 0) {
    "`nCOMPLETO: los {0:N0} archivos están en {1}" -f $total, $Destino
    exit 0
}

"`n=== carpetas incompletas ==="
$resumen | Sort-Object MB -Descending | Format-Table -AutoSize | Out-String -Width 160
"FALTAN {0:N0} archivos, {1:N1} MB" -f $faltan.Count, ($resumen | Measure-Object -Property MB -Sum).Sum
if ($Informe) { Set-Content -LiteralPath $Informe -Value $faltan -Encoding UTF8 }
exit 1
