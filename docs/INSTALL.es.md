# Compilarlo e instalarlo, paso a paso

*(English: [INSTALL.md](INSTALL.md))*

Esta guía parte de tu propio disco y termina con Retro Rewind funcionando en la consola. Todo va en una
sola carpeta, `D:\mkw`; si usas otra, cámbiala en todas las órdenes.

El port funciona en **una Xbox Series X** y en **una Xbox Series S**, las dos en modo desarrollador; lo
que se midió en cada una está en el [README](../README.es.md).

## 0. Dónde se escriben las órdenes

> **Dónde se escribe:** en **PowerShell 7** —pulsa la tecla **Windows**, escribe `pwsh` y pulsa
> **Enter**—, en una ventana **normal**: no hace falta «ejecutar como administrador», desde la carpeta
> de este repositorio.

Ese aviso se repite delante de cada bloque de órdenes, para que cada uno se entienda solo. Tres cosas que
conviene saber antes del primero:

- **Tiene que ser PowerShell 7**, que no viene con Windows. Si al escribir `pwsh` no aparece nada,
  instálalo con `winget install Microsoft.PowerShell` y vuelve a abrirlo. En el PowerShell que sí trae
  Windows (el del fondo azul) estos guiones fallan.
- **No uses una ventana de administrador.** Nada de esto la necesita, y **estropea** un paso: el
  certificado se crea para quien ejecuta la orden, así que desde una ventana de administrador acaba en
  otra cuenta y la firma falla sin decir por qué.
- **Para abrir la ventana ya en la carpeta que toca**, ve a esa carpeta en el Explorador de archivos,
  haz clic en la barra de direcciones, escribe `pwsh` y pulsa Enter.

Para saber si una orden funcionó, escribe `$?` justo después: `True` quiere decir que sí.

## 1. Qué hace falta

| | |
|---|---|
| **Tu propio disco** | *Mario Kart Wii* PAL (`RMCP01`), en una imagen: `.iso`, `.gcm`, `.gcz`, `.ciso`, `.wbfs`, `.wia` o `.rvz` |
| **Una Xbox Series X o Series S en modo desarrollador** | Con **5 GB** libres de los 30 GB que comparten las aplicaciones de ese modo |
| **Un PC con Windows 10 u 11 de 64 bits** | Con **25 GB** libres. Al terminar, todo ocupa unos 10, sin contar tu disco ni Visual Studio |
| **PowerShell 7** | `winget install Microsoft.PowerShell` |
| **Git** | `winget install Git.Git` |
| **Python 3** | `winget install Python.Python.3.13` |
| **Visual Studio 2022** | Vale la edición Community, que es gratis: `winget install Microsoft.VisualStudio.2022.Community`. Después, en el **Visual Studio Installer**, marca dos cargas de trabajo: **Desarrollo para el escritorio con C++** y **Desarrollo de aplicaciones WinUI** (en versiones anteriores, *Desarrollo de la plataforma universal de Windows*) |

Y baja este repositorio:

> **Dónde se escribe:** en **PowerShell 7** —pulsa la tecla **Windows**, escribe `pwsh` y pulsa
> **Enter**—, en una ventana **normal**: no hace falta «ejecutar como administrador», desde cualquier
> carpeta.

```powershell
New-Item -ItemType Directory -Force D:\mkw | Out-Null
git clone https://github.com/jajdp/retro-rewind-xbox.git D:\mkw\retro-rewind-xbox
```

## 2. El juego en tu PC

[Wiicompiled](https://github.com/patchzyy/Wiicompiled) convierte tu disco en un programa de Windows. Este
port parte de lo que deja, así que va primero. Bájalo, junto con
[Retro Rewind](https://mkwiiki.org/wiki/Retro_Rewind):

> **Dónde se escribe:** en **PowerShell 7** —pulsa la tecla **Windows**, escribe `pwsh` y pulsa
> **Enter**—, en una ventana **normal**: no hace falta «ejecutar como administrador», desde cualquier
> carpeta.

```powershell
curl.exe -L -C - -o D:\mkw\WiiCompiled-Setup.exe https://github.com/patchzyy/Wiicompiled/releases/download/v0.2.31/WiiCompiled-Setup.exe
curl.exe -L -C - -o D:\mkw\6.12.8-full.zip https://cdn.update.rwfc.net/RetroRewind/zip/6.12.8-full.zip
```

Son 0,4 y 1,9 GB, y el segundo puede ir despacio: aquí bajó a menos de 1 MB por segundo. Si se corta, da
otra vez la misma orden y sigue por donde iba.

⚠ **Tienen que ser esas dos versiones**, la 0.2.31 y la 6.12.8. Hay más nuevas de las dos, pero los parches
buscan el texto exacto de Wiicompiled 0.2.31 y se detienen si no lo encuentran, y ninguna otra versión de
Retro Rewind se ha probado en la consola. Esto comprueba que lo que bajaste es lo que se usó aquí; tiene que
decir `True` dos veces:

> **Dónde se escribe:** en la misma ventana de **PowerShell 7** que el bloque anterior.

```powershell
(Get-FileHash D:\mkw\WiiCompiled-Setup.exe).Hash -eq 'FC910CACE1F40CC0FEFB62BF6F2918326CFDD045B2EAD2A7E329032C213404D9'
(Get-FileHash D:\mkw\6.12.8-full.zip).Hash -eq '9DC9F689B2D1BC03F7B9F49E9013F31D2AB31E9B800AA2DA1F6BADBD2ECF21DC'
```

Ahora, descomprime el mod y compila tu disco. En la tercera línea, pon la ruta de la imagen de tu disco:

> **Dónde se escribe:** en la misma ventana de **PowerShell 7** que el bloque anterior.

```powershell
tar -xf D:\mkw\6.12.8-full.zip -C D:\mkw RetroRewind6
$antes = $env:PSModulePath; $env:PSModulePath = [Environment]::GetEnvironmentVariable('PSModulePath', 'Machine')
D:\mkw\WiiCompiled-Setup.exe --silent --portable --game 'D:\mkw\tu-disco.iso' --install-dir D:\mkw\pc\Install --retro-dir D:\mkw --skip-retro-wfc-payload
"terminó con el código $LASTEXITCODE"
$env:PSModulePath = $antes
```

Tiene que terminar con el `código 0`. En un PC de 12 núcleos llevó menos de 5 minutos, y necesita 20 GB
libres mientras trabaja. La segunda línea está porque Wiicompiled usa el PowerShell que trae Windows: si se
lanza desde PowerShell 7 sin ella, se detiene al final del todo con «Get-FileHash is not recognized».

- `--portable` lo deja todo dentro de `D:\mkw\pc`. Aun así, crea un acceso directo en el escritorio y otro en
  el menú Inicio, los dos con el nombre *wiicompiled (base) (beta)*. Si ya tenías Wiicompiled, a partir de
  ahora abren esta copia.
- `--retro-dir` es la carpeta que **contiene** `RetroRewind6`, no la propia `RetroRewind6`.
- Si falla, el motivo está al final de `%TEMP%\WiiCompiled-setup.log`.

Los juegos para el PC son `D:\mkw\pc\Install\RetroRewind\RetroRewind.exe` y
`D:\mkw\pc\Install\Base\WiiCompiled.exe`. Si Retro Rewind no funciona en tu PC, tampoco lo hará en la
consola. **No borres `D:\mkw\pc`**: los pasos siguientes leen de ahí.

## 3. Las credenciales del Device Portal

Los guiones hablan con la consola por su Device Portal, que pide un usuario y una contraseña. Se ponen en
la consola, en **Dev Home**: en la pestaña *Home*, dentro de *Remote Access*, abre **Remote Access
Settings**, marca **Enable Xbox Device Portal** y, en *Authentication*, elige **Set username and
password**. De vuelta en la pestaña *Home*, *Remote Access* enseña una dirección como
`https://192.168.0.10:11443`: lo del medio es la **dirección IP** de tu consola, que hará falta después.

Los guiones las leen de un archivo que está **fuera de este repositorio**, con una sola línea,
`usuario:contraseña`:

> **Dónde se escribe:** en **PowerShell 7** —pulsa la tecla **Windows**, escribe `pwsh` y pulsa
> **Enter**—, en una ventana **normal**: no hace falta «ejecutar como administrador», desde cualquier
> carpeta.

```powershell
New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\xbox-devportal" | Out-Null
Set-Content "$env:LOCALAPPDATA\xbox-devportal\credenciales.txt" 'tuusuario:tucontraseña' -NoNewline
```

⚠ **No las pongas nunca en un guion, ni en un commit, ni en una issue.** Son la llave de tu consola
desde tu red.

## 4. Tu certificado de firma

Un paquete tiene que ir firmado. El certificado es tuyo, se hace una vez y vale cinco años:

> **Dónde se escribe:** en **PowerShell 7** —pulsa la tecla **Windows**, escribe `pwsh` y pulsa
> **Enter**—, en una ventana **normal**: no hace falta «ejecutar como administrador», desde cualquier
> carpeta.

```powershell
$c = New-SelfSignedCertificate -Type Custom -Subject 'CN=TuNombre' -KeyUsage DigitalSignature `
  -CertStoreLocation 'Cert:\CurrentUser\My' -NotAfter (Get-Date).AddYears(5) `
  -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
$c.Thumbprint
```

(La comilla invertida al final de una línea quiere decir que la orden sigue en la siguiente.)

Enseña **la huella**, cuarenta letras y números. Apúntala: va en el paso siguiente. No hay que tocar el
manifiesto: los guiones ponen tu nombre en él, que es lo que exige Windows para aceptar la firma. Tampoco
hay que instalar el certificado en la consola: en modo desarrollador no lo pide.

⚠ **Firma siempre con el mismo.** La consola distingue una aplicación de otra por el nombre del paquete
y por quién lo firma: con otro certificado sería una aplicación distinta, sin tus partidas.

## 5. Las bibliotecas y las carpetas

La consola necesita sus propias versiones de las bibliotecas de gráficos y de mando. Ya están hechas, en
[`XboxEmulationHub/uwp-dep`](https://github.com/XboxEmulationHub/uwp-dep), rama **`dusklight`**, commit
`ae39aa0`:

> **Dónde se escribe:** en **PowerShell 7** —pulsa la tecla **Windows**, escribe `pwsh` y pulsa
> **Enter**—, en una ventana **normal**: no hace falta «ejecutar como administrador», desde cualquier
> carpeta.

```powershell
git clone --filter=blob:none --no-checkout --branch dusklight https://github.com/XboxEmulationHub/uwp-dep.git D:\mkw\uwp-dep
git -C D:\mkw\uwp-dep checkout ae39aa0
```

(La segunda enseña un aviso largo sobre un «detached HEAD». Es normal.)

Y los guiones tienen que saber dónde está cada cosa. La última línea es la huella de tu certificado:

> **Dónde se escribe:** en **PowerShell 7** —pulsa la tecla **Windows**, escribe `pwsh` y pulsa
> **Enter**—, en una ventana **normal**: no hace falta «ejecutar como administrador», desde la carpeta
> de este repositorio, `D:\mkw\retro-rewind-xbox`.

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
$env:MKW_INSTALL         = 'D:\mkw\pc\Install'   # lo que dejó el paso 2
$env:MKW_UWP_DEP         = 'D:\mkw\uwp-dep'      # las bibliotecas que acabas de bajar
$env:MKW_CERT_THUMBPRINT = 'la huella de tu certificado'
```

⚠ **Esto dura lo que dure abierta la ventana.** Haz el resto en la misma; si la cierras, repite este
bloque en la nueva. La primera línea deja que esa ventana, y solo esa, ejecute los guiones.

Para comprobarlo, esto dice cómo se va a llamar tu paquete:

> **Dónde se escribe:** en la misma ventana de **PowerShell 7** que el bloque anterior, en la carpeta de
> este repositorio.

```powershell
tools\paquete.ps1
```

## 6. Los mosaicos

El paquete no se arma sin sus trece imágenes, y aquí no están: las de verdad se hicieron con arte del
juego, que es de Nintendo. Pon las tuyas en `package\Assets\`: los nombres, las medidas y un guion que saca
las trece de cuatro, en [`ASSETS.es.md`](ASSETS.es.md).

## 7. Compilar

> **Dónde se escribe:** en la misma ventana de **PowerShell 7** del paso 5, en la carpeta de este
> repositorio.

```powershell
tools\compilar.ps1 todo -Build D:\mkw\uwp
```

Copia el árbol, lo parchea, compila 773 archivos, los enlaza y deja el paquete firmado en
`D:\mkw\uwp\build\`. En un PC de 12 núcleos llevó dos minutos y medio y gastó 4 GB de memoria como mucho; si
el tuyo se queda corto, `-Jobs 8` compila de ocho en ocho. Lo que dejó el paso 2 no se modifica.

Si algo falla a medias, no hay que empezar de cero. Cada paso se puede repetir solo, poniendo su nombre en
vez de `todo`:

| Paso | Qué hace |
|---|---|
| `overlay` | Copia `runtime\`, `aurora-main\` y `projects\` a `D:\mkw\uwp\port` |
| `parchar` | Aplica los parches a esa copia. Se puede pasar dos veces: lo que ya está no lo toca |
| `compdb` | Saca la lista de órdenes del compilador de la compilación de PC |
| `compilar` | Compila, contra las bibliotecas *store* de Windows |
| `enlazar` | Enlaza un único `RetroRewind.exe` de unos 90 MB |
| `empaquetar` | Arma y firma el `.msix`, de unos 50 MB |

Si un archivo no compila, el motivo está en `D:\mkw\uwp\obj\informe.json`.

## 8. Llevarlo a la consola

La consola tiene que estar **encendida, con tu perfil iniciado** y sin ningún juego abierto.

> **Dónde se escribe:** en la misma ventana de **PowerShell 7** del paso 5, en la carpeta de este
> repositorio.

```powershell
tools\desplegar.ps1 -Paso todo -Host_ 192.168.0.10 -Build D:\mkw\uwp -Semilla
```

`192.168.0.10` es la dirección IP de tu consola, la del paso 3. Esa sola orden hace cinco cosas:

| Paso | Qué hace |
|---|---|
| `instalar` | Instala el paquete |
| `config` | Sube los ajustes, `package\Config.toml`. ⚠ Sin ellos, el juego se cierra en la pantalla de carga |
| `disco` | Sube tu disco, 2,7 GB |
| `mod` | Sube Retro Rewind, 2,1 GB |
| `lanzar` | Abre el juego y deja una captura en `D:\mkw\uwp\capturas\` |

La primera vez puede que el juego se abra en la consola unos segundos y se cierre antes de las subidas: es
lo que hace que la consola cree su carpeta de datos.

**El disco y el mod se comprueban al terminar**, archivo por archivo, y cada uno tiene que acabar con
`COMPLETO`. Si la subida se corta, da otra vez la misma orden, con el nombre del paso en vez de `todo`: solo
manda lo que no está.

**`-Semilla` es solo para la primera vez en cada consola.** El primer paquete de una aplicación nueva va a
una zona de 5 GB que suele estar llena, y la consola contesta «There is not enough space on the disk»
aunque parezca vacía. La semilla es un paquete diminuto con el mismo nombre: entra primero, y el bueno
entra después **como actualización**, que se guarda en otro sitio.

**Para instalar una versión nueva**, sube el `Version` de `package\Package.appxmanifest`, vuelve a armarla
(`empaquetar`) e instálala con `-Paso instalar`, sin `-Semilla`: la consola rechaza un paquete distinto con
el mismo número. Tus partidas, el disco y el mod se conservan.

## 9. Jugar

A partir de ahí el juego se abre desde la consola, en **Mis juegos y aplicaciones**, como cualquier otro. **La
primera vez va lento un rato**: está preparando unos 1.200 shaders, y el contador de arriba a la izquierda dice
cuántos faltan. En una Series S tardó 80 segundos, a unos 25 cuadros por segundo; después subió a 60.

Para cambiar los botones, la resolución, el volumen o el contador de FPS, edita `package\Config.toml` y
súbelo: el menú de opciones del propio juego se abre con la tecla F10, y en la consola no hay teclado.

> **Dónde se escribe:** en la misma ventana de **PowerShell 7** del paso 5, en la carpeta de este
> repositorio.

```powershell
tools\desplegar.ps1 -Paso config -Host_ 192.168.0.10 -Build D:\mkw\uwp
```

⚠ **Si pulsas Home y abres otra cosa, al volver el juego empieza de nuevo.** Tu partida guardada se
conserva: lo que se pierde es la carrera que estabas jugando.

## 10. El Mario Kart Wii original

De la misma compilación sale también. Es otra aplicación, con sus propias partidas y su propia copia del
disco, así que necesita otros 3 GB en la consola. Di qué juego quieres y repite los dos últimos pasos de la
compilación:

> **Dónde se escribe:** en la misma ventana de **PowerShell 7** del paso 5, en la carpeta de este
> repositorio.

```powershell
$env:MKW_PRODUCTO = 'base'
tools\compilar.ps1 enlazar -Build D:\mkw\uwp
tools\compilar.ps1 empaquetar -Build D:\mkw\uwp
tools\desplegar.ps1 -Paso todo -Host_ 192.168.0.10 -Build D:\mkw\uwp -Semilla
```

Para volver a Retro Rewind, `$env:MKW_PRODUCTO = 'retro'`.

⚠ **La primera vez que lo abras puede cerrarse solo** mientras prepara sus shaders: se queda sin memoria.
Ábrelo otra vez; desde la segunda no ha pasado. Cada vez que se cierra así deja hasta 160 MB en
`\LocalState\WiiCompiled\Logs`. Puedes borrarlos desde la página del portal, que se abre escribiendo su dirección en
el navegador: están en **File explorer**, dentro de *LocalAppData* y del nombre del paquete.

## 11. Si algo falla

| Qué se ve | Qué es |
|---|---|
| `esperado 1, hay 0` al parchar | No es Wiicompiled 0.2.31 |
| `falta la variable de entorno…` | Una ventana nueva: repite el último bloque del paso 5 |
| `tenía que quedar un solo indirect_dispatch` | Wiicompiled se instaló sin Retro Rewind: repite el paso 2 |
| «There is not enough space on the disk» | La primera instalación en esa consola, sin `-Semilla`. O esos 30 GB están llenos de verdad: en **Dev Home** puedes quitar lo que ya no uses |
| La pantalla de carga, y se cierra | Faltan los ajustes (`-Paso config`) o el disco no está completo (`-Paso disco`) |
| Se instala, pero no se abre | No hay ningún perfil iniciado en la consola |

Y esto baja el registro del juego, `uwp-console.txt`, a la carpeta en la que estás. Dice hasta dónde llegó el juego, y
al volver a abrirlo se borra de la consola:

> **Dónde se escribe:** en la misma ventana de **PowerShell 7** del paso 5, en la carpeta de este
> repositorio.

```powershell
$p = tools\paquete.ps1
tools\xbox-portal.ps1 descargar -Host_ 192.168.0.10 -Pfn $p.Pfn -Ruta '\LocalState\WiiCompiled\Logs' -Nombre uwp-console.txt
```

## 12. Quitarlo

En la consola, desinstálalo desde **Mis juegos y aplicaciones** o desde **Dev Home**, como cualquier otro.
⚠ Con él se van el disco, el mod **y tus partidas**. En el PC, borra `D:\mkw`, los dos accesos directos del
paso 2 y, si no vas a firmar nada más con él, el certificado del paso 4.
