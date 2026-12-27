# Building and installing it, step by step

*(Español: [INSTALL.es.md](INSTALL.es.md))*

This guide starts from your own disc and ends with Retro Rewind running on the console. Everything goes in
one folder, `D:\mkw`; if you use another one, change it in every command.

The port runs on **an Xbox Series X** and on **an Xbox Series S**, both in Developer Mode; what was
measured on each one is in the [README](../README.md).

## 0. Where the commands go

> **Where to type this:** in **PowerShell 7** — press the **Windows** key, type `pwsh` and press
> **Enter** — in an **ordinary** window: you do not need "run as administrator", from this
> repository's folder.

That note is repeated before every block of commands, so each one stands on its own. Three things
worth knowing before the first one:

- **It has to be PowerShell 7**, which does not come with Windows. If typing `pwsh` finds nothing,
  install it with `winget install Microsoft.PowerShell` and open it again. In the PowerShell that
  Windows does ship (the one with the blue background), these scripts fail.
- **Do not use an administrator window.** Nothing here needs it, and it *breaks* one step: the
  certificate is created for whoever runs the command, so from an administrator window it ends up in
  another account and signing fails without saying why.
- **To open the window already in the right folder**, go to that folder in File Explorer, click on the
  address bar, type `pwsh` and press Enter.

To know whether a command worked, type `$?` right after it: `True` means it did.

## 1. What you need

| | |
|---|---|
| **Your own disc** | *Mario Kart Wii* PAL (`RMCP01`), as an image: `.iso`, `.gcm`, `.gcz`, `.ciso`, `.wbfs`, `.wia` or `.rvz` |
| **An Xbox Series X or Series S in Developer Mode** | With **5 GB** free out of the 30 GB that apps in that mode share |
| **A PC with 64-bit Windows 10 or 11** | With **25 GB** free. In the end it all takes about 10, not counting your disc or Visual Studio |
| **PowerShell 7** | `winget install Microsoft.PowerShell` |
| **Git** | `winget install Git.Git` |
| **Python 3** | `winget install Python.Python.3.13` |
| **Visual Studio 2022** | The free Community edition will do: `winget install Microsoft.VisualStudio.2022.Community`. Then, in the **Visual Studio Installer**, tick two workloads: **Desktop development with C++** and **WinUI application development** (older versions call it *Universal Windows Platform development*) |

Then get this repository:

> **Where to type this:** in **PowerShell 7** — press the **Windows** key, type `pwsh` and press
> **Enter** — in an **ordinary** window: you do not need "run as administrator", from any folder.

```powershell
New-Item -ItemType Directory -Force D:\mkw | Out-Null
git clone https://github.com/jajdp/retro-rewind-xbox.git D:\mkw\retro-rewind-xbox
```

## 2. The game on your PC

[Wiicompiled](https://github.com/patchzyy/Wiicompiled) turns your disc into a Windows program. This port
starts from what it leaves behind, so this comes first. Download it, together with
[Retro Rewind](https://mkwiiki.org/wiki/Retro_Rewind):

> **Where to type this:** in **PowerShell 7** — press the **Windows** key, type `pwsh` and press
> **Enter** — in an **ordinary** window: you do not need "run as administrator", from any folder.

```powershell
curl.exe -L -C - -o D:\mkw\WiiCompiled-Setup.exe https://github.com/patchzyy/Wiicompiled/releases/download/v0.2.31/WiiCompiled-Setup.exe
curl.exe -L -C - -o D:\mkw\6.12.8-full.zip https://cdn.update.rwfc.net/RetroRewind/zip/6.12.8-full.zip
```

They are 0.4 and 1.9 GB, and the second one can be slow: here it came down at less than 1 MB per second. If
it is cut short, give the same command again and it goes on from where it was.

⚠ **It has to be these two versions**, 0.2.31 and 6.12.8. There are newer ones of both, but the patches look
for the exact text of Wiicompiled 0.2.31 and stop if they do not find it, and no other version of Retro
Rewind has been tried on the console. This checks that what you downloaded is what was used here; it has to
say `True` twice:

> **Where to type this:** in the same **PowerShell 7** window as the previous block.

```powershell
(Get-FileHash D:\mkw\WiiCompiled-Setup.exe).Hash -eq 'FC910CACE1F40CC0FEFB62BF6F2918326CFDD045B2EAD2A7E329032C213404D9'
(Get-FileHash D:\mkw\6.12.8-full.zip).Hash -eq '9DC9F689B2D1BC03F7B9F49E9013F31D2AB31E9B800AA2DA1F6BADBD2ECF21DC'
```

Now unpack the mod and compile your disc. In the third line, put the path of your disc image:

> **Where to type this:** in the same **PowerShell 7** window as the previous block.

```powershell
tar -xf D:\mkw\6.12.8-full.zip -C D:\mkw RetroRewind6
$antes = $env:PSModulePath; $env:PSModulePath = [Environment]::GetEnvironmentVariable('PSModulePath', 'Machine')
D:\mkw\WiiCompiled-Setup.exe --silent --portable --game 'D:\mkw\your-disc.iso' --install-dir D:\mkw\pc\Install --retro-dir D:\mkw --skip-retro-wfc-payload
"ended with code $LASTEXITCODE"
$env:PSModulePath = $antes
```

It has to end with `code 0`. On a 12-core PC it took under 5 minutes, and it needs 20 GB free while it
works. The second line is there because Wiicompiled uses the PowerShell that comes with Windows: launched
from PowerShell 7 without it, it stops at the very end with «Get-FileHash is not recognized».

- `--portable` keeps everything inside `D:\mkw\pc`. Even so, it leaves a shortcut on the desktop and
  another one in the Start menu, both called *wiicompiled (base) (beta)*. If you already had Wiicompiled,
  they now open this copy.
- `--retro-dir` is the folder that **contains** `RetroRewind6`, not `RetroRewind6` itself.
- If it fails, the reason is at the end of `%TEMP%\WiiCompiled-setup.log`.

The games for the PC are `D:\mkw\pc\Install\RetroRewind\RetroRewind.exe` and
`D:\mkw\pc\Install\Base\WiiCompiled.exe`. If Retro Rewind does not run on your PC, it will not run on the
console. **Do not delete `D:\mkw\pc`**: the next steps read from it.

## 3. The Device Portal credentials

The scripts talk to the console through its Device Portal, which asks for a user and a password. They
are set on the console, in **Dev Home**: on the *Home* tab, under *Remote Access*, open **Remote Access
Settings**, tick **Enable Xbox Device Portal** and, under *Authentication*, choose **Set username and
password**. Back on the *Home* tab, *Remote Access* shows an address such as `https://192.168.0.10:11443`:
the middle part is your console's **IP address**, which you will need later.

The scripts read them from a file **outside this repository**, with a single line, `user:password`:

> **Where to type this:** in **PowerShell 7** — press the **Windows** key, type `pwsh` and press
> **Enter** — in an **ordinary** window: you do not need "run as administrator", from any folder.

```powershell
New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\xbox-devportal" | Out-Null
Set-Content "$env:LOCALAPPDATA\xbox-devportal\credenciales.txt" 'youruser:yourpassword' -NoNewline
```

⚠ **Never put them in a script, a commit or an issue.** They are the keys to your console over your
network.

## 4. Your signing certificate

A package has to be signed. The certificate is yours, you make it once and it is good for five years:

> **Where to type this:** in **PowerShell 7** — press the **Windows** key, type `pwsh` and press
> **Enter** — in an **ordinary** window: you do not need "run as administrator", from any folder.

```powershell
$c = New-SelfSignedCertificate -Type Custom -Subject 'CN=YourName' -KeyUsage DigitalSignature `
  -CertStoreLocation 'Cert:\CurrentUser\My' -NotAfter (Get-Date).AddYears(5) `
  -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
$c.Thumbprint
```

(The backtick at the end of a line means that the command goes on in the next one.)

It prints **the thumbprint**, forty letters and numbers. Write it down: it goes in the next step. You
do not have to touch the manifest: the scripts put your name in it, which is what Windows requires to
accept the signature. Nor do you have to install the certificate on the console: in Developer Mode it
does not ask for it.

⚠ **Always sign with the same one.** The console tells one app from another by the package name and by
who signs it: with another certificate it would be a different app, without your saves.

## 5. The libraries and the folders

The console needs its own builds of the graphics and input libraries. They are already built, in
[`XboxEmulationHub/uwp-dep`](https://github.com/XboxEmulationHub/uwp-dep), branch **`dusklight`**, at commit
`ae39aa0`:

> **Where to type this:** in **PowerShell 7** — press the **Windows** key, type `pwsh` and press
> **Enter** — in an **ordinary** window: you do not need "run as administrator", from any folder.

```powershell
git clone --filter=blob:none --no-checkout --branch dusklight https://github.com/XboxEmulationHub/uwp-dep.git D:\mkw\uwp-dep
git -C D:\mkw\uwp-dep checkout ae39aa0
```

(The second one prints a long note about a «detached HEAD». It is normal.)

And the scripts need to know where everything is. The last line is your certificate's thumbprint:

> **Where to type this:** in **PowerShell 7** — press the **Windows** key, type `pwsh` and press
> **Enter** — in an **ordinary** window: you do not need "run as administrator", from this
> repository's folder, `D:\mkw\retro-rewind-xbox`.

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
$env:MKW_INSTALL         = 'D:\mkw\pc\Install'   # what step 2 left
$env:MKW_UWP_DEP         = 'D:\mkw\uwp-dep'      # the libraries you just downloaded
$env:MKW_CERT_THUMBPRINT = 'your certificate thumbprint'
```

⚠ **This lasts as long as the window is open.** Do the rest in the same one; if you close it, repeat
this block in the new one. The first line lets that window, and only that one, run the scripts.

To check it, this says what your package is going to be called:

> **Where to type this:** in the same **PowerShell 7** window as the previous block, in this
> repository's folder.

```powershell
tools\paquete.ps1
```

## 6. The tiles

The package does not build without its thirteen images, and they are not here: the real ones were made
with artwork from the game, which is Nintendo's. Put your own in `package\Assets\`: names and sizes, and
a script that makes the thirteen out of four, in [`ASSETS.md`](ASSETS.md).

## 7. Build

> **Where to type this:** in the same **PowerShell 7** window as step 5, in this repository's folder.

```powershell
tools\compilar.ps1 todo -Build D:\mkw\uwp
```

It copies the tree, patches it, compiles 773 files, links them and leaves the signed package in
`D:\mkw\uwp\build\`. On a 12-core PC it took two and a half minutes and used 4 GB of memory at most; if
yours runs short, `-Jobs 8` compiles eight files at a time. What step 2 left is not modified.

If something fails halfway you do not have to start over. Each step can be repeated on its own by
putting its name instead of `todo`:

| Step | What it does |
|---|---|
| `overlay` | Copies `runtime\`, `aurora-main\` and `projects\` to `D:\mkw\uwp\port` |
| `parchar` | Applies the patches to that copy. It can be run twice: what is already there is left alone |
| `compdb` | Takes the list of compiler commands from the PC build |
| `compilar` | Compiles, against Windows' *store* libraries |
| `enlazar` | Links a single `RetroRewind.exe` of about 90 MB |
| `empaquetar` | Makes and signs the `.msix`, of about 50 MB |

If a file does not compile, the reason is in `D:\mkw\uwp\obj\informe.json`.

## 8. Put it on the console

The console has to be **on, with your profile signed in** and with no game open.

> **Where to type this:** in the same **PowerShell 7** window as step 5, in this repository's folder.

```powershell
tools\desplegar.ps1 -Paso todo -Host_ 192.168.0.10 -Build D:\mkw\uwp -Semilla
```

`192.168.0.10` is your console's IP address, the one from step 3. That one command does five things:

| Step | What it does |
|---|---|
| `instalar` | Installs the package |
| `config` | Uploads the settings, `package\Config.toml`. ⚠ Without them the game closes on its splash screen |
| `disco` | Uploads your disc, 2.7 GB |
| `mod` | Uploads Retro Rewind, 2.1 GB |
| `lanzar` | Starts the game and leaves a screenshot in `D:\mkw\uwp\capturas\` |

The first time, the game may open on the console for a few seconds and close before the uploads: that is what
makes the console create its data folder.

**The disc and the mod are checked when they finish**, file by file, and each one has to end with `COMPLETO`
(«complete»). If the upload is cut short, give the same command again, with the name of the step instead of
`todo`: it only sends what is not there yet.

**`-Semilla` is only for the first time on each console.** The first package of a new app goes to a 5 GB
area that tends to be full, and the console answers «There is not enough space on the disk» even when it
looks empty. The seed is a tiny package with the same name: it goes in first, and the real one enters
**as an update**, which is stored elsewhere.

**To install a new version**, raise `Version` in `package\Package.appxmanifest`, build it (`empaquetar`) and
install it with `-Paso instalar`, without `-Semilla`: the console rejects a different package with the same
number. Your saves, the disc and the mod stay.

## 9. Playing

From then on the game opens from the console, in **My games & apps**, like any other. **The first time it runs
slowly for a while**: it is preparing about 1,200 shaders, and the counter at the top left says how many are
left. On a Series S it took 80 seconds, at about 25 frames per second; then it went up to 60.

To change the buttons, the resolution, the volume or the frame rate counter, edit
`package\Config.toml` and upload it: the game's own options menu opens with the F10 key, and the console
has no keyboard.

> **Where to type this:** in the same **PowerShell 7** window as step 5, in this repository's folder.

```powershell
tools\desplegar.ps1 -Paso config -Host_ 192.168.0.10 -Build D:\mkw\uwp
```

⚠ **If you press Home and open something else, the game starts over when you come back.** Your save stays:
what is lost is the race you were in.

## 10. The original Mario Kart Wii

The same build has it too. It is another app, with its own saves and its own copy of the disc, so it needs
another 3 GB on the console. Say which game you want and repeat the last two steps of the build:

> **Where to type this:** in the same **PowerShell 7** window as step 5, in this repository's folder.

```powershell
$env:MKW_PRODUCTO = 'base'
tools\compilar.ps1 enlazar -Build D:\mkw\uwp
tools\compilar.ps1 empaquetar -Build D:\mkw\uwp
tools\desplegar.ps1 -Paso todo -Host_ 192.168.0.10 -Build D:\mkw\uwp -Semilla
```

To go back to Retro Rewind, `$env:MKW_PRODUCTO = 'retro'`.

⚠ **The first time you open it, it may close by itself** while it prepares its shaders: it runs out of memory.
Open it again; from the second time on it has not happened. Each time it closes that way it leaves up to 160 MB in
`\LocalState\WiiCompiled\Logs`. You can delete them from the portal's page, which you open by typing its address in
your browser: they are in **File explorer**, inside *LocalAppData* and the name of the package.

## 11. If something goes wrong

| What you see | What it is |
|---|---|
| `esperado 1, hay 0` while patching | It is not Wiicompiled 0.2.31 |
| `falta la variable de entorno…` | A new window: repeat the last block of step 5 |
| `tenía que quedar un solo indirect_dispatch` | Wiicompiled was installed without Retro Rewind: repeat step 2 |
| «There is not enough space on the disk» | The first install on that console, without `-Semilla`. Or those 30 GB really are full: in **Dev Home** you can remove what you no longer use |
| The splash screen, and it closes | The settings are missing (`-Paso config`), or the disc is not complete (`-Paso disco`) |
| It installs, but it does not open | No profile is signed in on the console |

And this downloads the game's log, `uwp-console.txt`, to the folder you are in. It says how far the game got, and
opening the game again erases it from the console:

> **Where to type this:** in the same **PowerShell 7** window as step 5, in this repository's folder.

```powershell
$p = tools\paquete.ps1
tools\xbox-portal.ps1 descargar -Host_ 192.168.0.10 -Pfn $p.Pfn -Ruta '\LocalState\WiiCompiled\Logs' -Nombre uwp-console.txt
```

## 12. Removing it

On the console, uninstall it from **My games & apps** or from **Dev Home**, like any other. ⚠ The disc, the
mod **and your saves** go with it. On the PC, delete `D:\mkw`, the two shortcuts from step 2 and, if you are
not going to sign anything else with it, the certificate from step 4.
