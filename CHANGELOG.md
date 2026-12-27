# Changelog

All notable changes to this repository. Dates are `YYYY-MM-DD`.

The versions here are **the repository's**, not the package's. The package version lives in
`package/Package.appxmanifest` and has to go up on every package you install, because the console
will not replace a package with one of the same version.

## [1.1.0] — 2026-12-27

### Fixed

- **Taking a screenshot during a race could freeze the game for good.** Two threads ended up waiting for
  each other, one inside Aurora and one inside Dawn. Two lines, in `efb_ram_copy.cpp` and `depth_peek.cpp`.
  Without the fix the original game stopped at the third screenshot; with it, 179 in races on a Series X and
  60 more on a Series S, and it never stopped. The whole story is in section 8 of `docs/HOW-IT-WORKS.md`.

- **The guide could not be followed by anyone else.** What was in the way:
  - its first step failed: `patches/aurora-uwp.patch` is for another Aurora, and does not apply to the one
    inside Wiicompiled 0.2.31. The game never carried it;
  - the UWP entry point, `uwp_main.cpp`, was not here;
  - the changes to Wiicompiled's runtime were only described, and the one without which the game sees an empty
    disc was not even mentioned;
  - it did not say where to get the UWP libraries, nor which version of Retro Rewind;
  - it did not say that the settings have to be uploaded, and without them the game closes on its splash
    screen; the `Config.toml` here did not have the mod's folder either;
  - it asked for four tiles, and the package needs thirteen.

- **It said that Wiicompiled has no license.** It is GPL-3.0, and it already was. Its changes are now here,
  as patches, and this repository goes from MIT to **GPL-3.0**.

- **`aurora-uwp.patch` was published without saying whose it was.** It is the work of SternXD, with Daniel
  Worley, under the MIT license. It has been removed, and they are credited in the README and in `NOTICE.md`.

- **The frame rate is 60, not 58.** Between 59.9 and 60.1, in twelve-kart races on both consoles.

- **The link to the Retro Rewind team led nowhere.** It is `Retro-Rewind-Team`, with two hyphens.

### Added

- **Tested on an Xbox Series S** as well. Both games were played there with a controller, taking screenshots with
  its button.
- `tools/parchar_uwp.py`: the 37 patches, over 17 files. It can be run twice on the same tree, and it stops if
  a patch does not match.
- `tools/compilar.ps1` and `tools/desplegar.ps1`: one command for everything on the PC, and another one for
  everything on the console.
- `tools/subir_carpeta.ps1` and `tools/auditar_carpeta.ps1`: they upload the disc and the mod, send only what is
  missing and check, file by file, that everything arrived.
- `tools/semilla.ps1`: the seed package, for the first install on each console.
- `tools/paquete.ps1` works out the package's name, family and publisher from your certificate, so the
  manifest does not have to be edited by hand. With `MKW_PRODUCTO = 'base'`, the same build makes the original
  *Mario Kart Wii*.
- `tools/xbox-portal.ps1`, a Device Portal client.

### Changed

- One compile pass instead of two: 773 files.
- The scripts read three environment variables instead of five.
- A single folder of libraries: `XboxEmulationHub/uwp-dep`, branch `dusklight`, already has SDL3 for UWP.
- The guide says, before every block of commands, which program to type it in, how to open it and from which
  folder.

### Known

- Coming back from Home, the game starts over.
- The original *Mario Kart Wii* may close by itself the first time it is opened. From the second time on it has
  not happened.

## [1.0.2] — 2026-10-20

### Changed

- **The README now says which console this was tested on, and which one it was not.** Everything here
  was built and measured on an **Xbox Series X** in Developer Mode; a **Series S has never been tried**,
  so nothing here says anything about one. The wording used to say "Xbox Series", which reads as if it
  covered both, and it does not.

## [1.0.1] — 2026-10-13

### Fixed

- **`tools/compile-check.py` no longer carries the author's own disk path.** `BUILDWORKSPACE` was a
  constant holding the full path to Wiicompiled's `Install\BuildWorkspace` **on the machine this
  was built on** — which was both a leak of nothing useful and, more to the point, a path that
  could never match yours: with `--overlay=` the script would have looked for the UWP entry point
  somewhere that does not exist on your disk. It is now worked out from the paths inside the
  `compile_commands.json` you pass in, and `MKW_BUILDWORKSPACE` overrides it if that ever fails.
  The install guide used to claim that "the scripts carry no machine's paths inside them"; now it
  is true.

Found by an audit of all eleven published repositories, over their whole history, looking for
secrets and personal data. It was the only live finding.

## [1.0.0] — 2026-10-13

First publication. The UWP side of the Wiicompiled port that runs Mario Kart Wii and Retro Rewind
on an Xbox Series X at 58 FPS.

### Added

- **`patches/aurora-uwp.patch`** — 22 files of [Aurora](https://github.com/encounter/aurora) (MIT):
  the CMake side, the Dawn provider, the SDL3 provider, the GX layer and the card paths, so that
  Aurora builds and runs inside an App Container.
- **`tools/parche-aurora.py`** — the seven Aurora changes that came later, while making the game
  actually boot on the console: the CoreWindow surface for Dawn, input, logging without a console.
  As a script rather than a diff, because each change checks its anchor before writing.
- **`tools/compilar.cmd` and `tools/compile-check.py`** — the compile pass, inside Visual Studio's
  **store** environment. It has to run twice; the second pass (`--solo=deps`) brings ImGui, and
  without it the link leaves 20 ImGui symbols unresolved.
- **`tools/enlazar.cmd` and `tools/enlazar-uwp.py`** — the link, with `ld.lld` in `link` flavour.
  This is where the port's two sharpest traps live: `/subsystem:windows,10.0` (lld defaults to 6.0
  and the UWP activator then answers `0x8027025B` with no explanation) and the fact that the build
  produces **two products at once** — the base game and Retro Rewind — whose objects share
  everything but three groups, so each executable has to leave the other's out.
- **`tools/empaquetar-uwp.py`** — lays out the package, runs `makeappx` and signs with `signtool`.
- **`package/`** — the manifest, with `CHANGE-ME` where your publisher goes, and the runtime
  `Config.toml`.
- **Documentation in both languages**, including the twelve changes Wiicompiled's own runtime needs,
  described one by one — see below for why they are described and not shipped.

### Not included, and why

- **No patch for Wiicompiled's runtime.** (This was a mistake, corrected in 1.1.0: Wiicompiled is
  GPL-3.0.) Wiicompiled ships no license of its own (only those of
  the third-party code it bundles), so this repository carries **no line of it** — the same rule
  applied in the other ports of this catalogue to projects that grant no permission. The twelve
  changes it needs are described in `docs/HOW-IT-WORKS.md`, file by file and reason by reason;
  that is information, not code.
- No disc, no mod payload, no executable, no `.msix`, no tiles, and none of the UWP dependency
  bundles (Dawn, SDL3, `libuwp`), which are other people's binaries.
