# Mario Kart Wii: Retro Rewind on Xbox — the UWP port

How to take what **Wiicompiled** produces from your own *Mario Kart Wii* disc — a native executable, not an
emulator — and run it **on an Xbox Series X or Series S in Developer Mode**, as a UWP package you build and
sign yourself. With [Retro Rewind](https://mkwiiki.org/wiki/Retro_Rewind), the fan distribution of tracks and
characters, or without it: both games come out of the same build.

*(Español: [README.es.md](README.es.md))*

It is not a theory. Both games boot, draw, play their sound, read the controller and keep their saves.

## Which consoles this was tested on

**An Xbox Series X** and **an Xbox Series S**, both in Developer Mode and at 1080p. That is the only
hardware any claim here covers.

| | Series X | Series S |
|---|---|---|
| Frame rate in twelve-kart races, both games | 59.9 to 60 | 59.9 to 60.1 |
| Memory, Retro Rewind in a race | 2.5 GB | 2.3 to 2.9 GB |
| Screenshots one after another, and it never stopped | 179, during races | 60, in the introduction and demonstration races |
| Played with a controller, this version | Not yet | Both games, taking screenshots with its button |

The frame rate and the memory were read in races driven from the PC. Nobody has verified the whole game, from
beginning to end: every track, every character and every mode. **There is no online play**: UWP does not have the encryption library that part uses.

The Xbox controller works as a GameCube one: **A**, **B**, **X** and **Y** as they are, the right trigger is
**L**, the right bumper is **R**, the left bumper is *up* on the D-pad, **View** is **Z** and **Menu** is
**Start**. The buttons can be changed in `package/Config.toml`.

## What this repository is

**The whole UWP recipe**: the patches, the UWP entry point, and the tools that compile, link, package and
deploy. Wiicompiled builds for the desktop; this is everything that has to change so the result lives inside
an Xbox App Container.

| Piece | What it is |
|---|---|
| `tools/parchar_uwp.py` | **37 patches over 17 files** — 28 in Wiicompiled's runtime (GPL-3.0) and 9 in [Aurora](https://github.com/encounter/aurora) (MIT). This is the port |
| `src/uwp_main.cpp` | The UWP entry point: `SDL_RunApp` → the runtime's `RuntimeMain` |
| `tools/compilar.ps1` | Everything on the PC side, in order: copy, patch, compile, link and package |
| `tools/compile_check.py` | The compile pass, inside Visual Studio's **store** environment |
| `tools/enlazar_uwp.py` | The link, with `ld.lld`. Here is what tells one game from the other |
| `tools/empaquetar_uwp.py` | Package layout, `makeappx` and `signtool` |
| `tools/paquete.ps1` | Works out the package's identity from your certificate, so there is nothing to edit by hand |
| `tools/semilla.ps1` + `src/semilla.cpp` | The **seed package**, for when the first install of a package family will not fit |
| `tools/desplegar.ps1` | Everything on the console side: install, settings, disc, mod and launch |
| `tools/subir_carpeta.ps1` + `auditar_carpeta.ps1` | Push a folder to `LocalState`, in batches — **and check afterwards that it all arrived** |
| `tools/xbox-portal.ps1` | A Device Portal client: install, upload, download, list, launch, screenshot |
| `package/` | The manifest, with `CHANGE-ME` where the scripts put your identity, and the runtime's `Config.toml` |

## What it is not

There is no **disc, no mod, no executable, no `.msix`, no tiles and none of the UWP libraries** (Dawn, SDL3,
`nod`, `libuwp`) here — those are either yours or other people's. `package/Assets/` is empty on purpose and
[`docs/ASSETS.md`](docs/ASSETS.md) tells you what to put in it.

## What you need first

| | |
|---|---|
| **Your own disc** | *Mario Kart Wii* PAL, `RMCP01` |
| **[Wiicompiled](https://github.com/patchzyy/Wiicompiled) 0.2.31** | It compiles your disc to native code. It has to be this version: the patches look for its exact text |
| **Retro Rewind 6.12.8** | The version that was played here. No other has been tried on the console |
| **Visual Studio 2022** | The free Community edition will do, with two workloads: **Desktop development with C++** and **WinUI application development** (older versions call it *Universal Windows Platform development*). They bring the `store` environment, `makeappx` and `signtool` |
| **The UWP libraries** | [`XboxEmulationHub/uwp-dep`](https://github.com/XboxEmulationHub/uwp-dep), branch **`dusklight`**: Dawn, SDL3, `nod`, `dxcompiler` and `libuwp` already built for UWP x64 |
| **Python 3**, **PowerShell 7** and **Git** | The scripts. The compiler comes with Wiicompiled |
| **An Xbox in Developer Mode** | With **5 GB** free out of the 30 GB that apps in that mode share |
| **Space and time on the PC** | **25 GB** free. Compiling the disc took under 5 minutes on a 12-core PC, and this port, two and a half |

## How it goes

1. Compile your disc on the PC with Wiicompiled and Retro Rewind.
2. Download the UWP libraries and make a signing certificate of your own.
3. One command copies the tree, patches it, compiles it and leaves a signed package.
4. Another one installs it on the console, pushes the disc and the mod, and starts it.

Every command, and where to type it, is in **[`docs/INSTALL.md`](docs/INSTALL.md)**.

## What it had to solve

The detail is in **[`docs/HOW-IT-WORKS.md`](docs/HOW-IT-WORKS.md)**.

| | Symptom | Fix |
|---|---|---|
| 1 | The disc indexes as **0 files** and the game closes on its first screen | `std::filesystem::relative()` does not work inside an App Container. `lexically_relative()` instead |
| 2 | Fibers, exception handlers, pipes, `MessageBox`, `DbgHelp`… do not exist in the APP family, or are not declared | Each one walled off, replaced by its `Ex` variant or declared by hand |
| 3 | There is no console, so nothing can be seen | `stdout` and `stderr` go to a file in `LocalState`. Without that, every other failure looks like «it opens and closes» |
| 4 | It opens, shows the splash screen and closes **without writing a single line** | The build leaves two games' objects in one folder, and each one carries its own `indirect_dispatch`. Keeping both is not a link error |
| 5 | Starting it answers `0x8027025B` and says nothing else | `lld` writes subsystem version 6.0 in the executable's header, and an App Container requires 6.2 or above: `/subsystem:windows,10.0` |
| 6 | The first install fails with «not enough space» although the console is empty | The first package of a family goes to `D:\DevelopmentFiles`, 5 GB. Install a tiny **seed** first and the real one as an update |
| 7 | The portal rejects big ZIPs, and extracting one twice leaves two copies of everything | Batches of 100 MB, only what is missing is sent, and everything is checked at the end |
| 8 | Taking a **screenshot during a race** could freeze the game for good | Two threads waiting for each other, one inside Aurora and one inside Dawn. `AllowProcessEvents` instead of `AllowSpontaneous`: 239 screenshots later, it has not stopped again |

**Not solved:** coming back from Home, the game starts over; and the original *Mario Kart Wii* may close by
itself the first time it is opened. Both are in section 10 of that document.

## Credits

**Almost none of what makes this work is ours.** This repository is a recipe that glues together
other people's work; without any one of these pieces there would be no port at all.

| What it does | Who made it | License |
|---|---|---|
| **[Wiicompiled](https://github.com/patchzyy/Wiicompiled)** — the engine that turns the disc's PowerPC into native C++, and the runtime around it | **patchzyy** | GPL-3.0 |
| **[Retro Rewind](https://github.com/Retro-Rewind-Team)** — the distribution of tracks and characters this runs | the **Retro Rewind** team | its own terms |
| **[Aurora](https://github.com/encounter/aurora)** — stands in for the Wii's GX, the window and input | **Luke Street** ([encounter](https://github.com/encounter)) | MIT, © 2022 |
| **[Aurora for UWP](https://github.com/XboxEmulationHub/aurora)** and the UWP port of Dusklight — `src/uwp_main.cpp` follows the outline of its entry point | **SternXD** | MIT |
| **[uwp-dep](https://github.com/worleydl/uwp-dep)** and **libuwp** — Dawn, SDL3, nod and dxcompiler **built for UWP**, which is the single reason this runs on an Xbox at all | **Daniel Worley** ([worleydl](https://github.com/worleydl)); the branch used here is **[XboxEmulationHub](https://github.com/XboxEmulationHub/uwp-dep)**'s | libuwp: zlib, © 2025 |
| **[Dawn](https://dawn.googlesource.com/dawn)** — the WebGPU implementation Aurora draws through | **The Dawn & Tint Authors** (Google) | BSD-3-Clause |
| **[SDL](https://github.com/libsdl-org/SDL)** — window, input and audio | **Sam Lantinga** and the SDL contributors | zlib |
| **[nod](https://github.com/encounter/nod)** — reads the disc image | **Luke Street** | MIT or Apache-2.0 |
| **[Dolphin](https://github.com/dolphin-emu/dolphin)** — the free sound and start-up data the runtime reads, and part of how it applies the mod | the **Dolphin** team | GPL-2.0-or-later |
| **[Dear ImGui](https://github.com/ocornut/imgui)** — the in-game options overlay | **Omar Cornut** | MIT |
| **[Crypto++](https://github.com/weidai11/cryptopp)** | **Wei Dai** and contributors | Boost 1.0 |
| **[pugixml](https://github.com/zeux/pugixml)**, **[toml11](https://github.com/ToruNiina/toml11)**, **[fmt](https://github.com/fmtlib/fmt)** | **Arseny Kapoulkine**; **Toru Niina**; **Victor Zverovich** | MIT |
| **DirectX Shader Compiler** (`dxcompiler`, `dxil`) | **Microsoft** | NCSA; `dxil`, its own terms |
| **The patches, the tooling and this documentation** | **Recompilaciones** | GPL-3.0 |

*Mario Kart Wii* is © Nintendo.

## License

**[GPL-3.0](LICENSE)** — the same license as Wiicompiled, which is what 28 of the 37 patches modify. The other
9 patch Aurora (MIT), which is compatible with it. Up to version 1.0.2 this repository was released under the
MIT license; the detail is in [`NOTICE.md`](NOTICE.md).

This project is not affiliated with any of the people or companies above, nor with Microsoft, and
distributes nothing that belongs to them. Rights holders can write to **jajdpmail@gmail.com**.
