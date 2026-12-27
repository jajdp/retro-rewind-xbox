# Notice

*(Español: [NOTICE.es.md](NOTICE.es.md))*

## Not affiliated

This is an unofficial, noncommercial fan project. It is **not affiliated with, endorsed by or
connected to Nintendo or Microsoft**, nor to the Retro Rewind team, nor to the author of
Wiicompiled, nor to the author of [Aurora](https://github.com/encounter/aurora). *Mario Kart Wii*,
*Xbox* and all related names and marks are the property of their respective owners, and are used
here only to say what this works with.

Nothing here is for sale, and nothing here is monetized.

## What this repository does not distribute

No disc image. No game or mod data — no `Code.pul`, no tracks, no menus, no `.szs`. No built
executable. No `.msix`. No save data. No package tiles (`package/Assets/` is empty, and
[`docs/ASSETS.md`](docs/ASSETS.md) asks you to supply your own).

**And none of the UWP libraries**: Dawn, SDL3, `nod`, `libuwp`, `dxcompiler`, libpng and zlib are other
people's binaries. The guide says where they come from.

**There are no screenshots here.** A screenshot of this running would be mostly Nintendo's artwork.

## What it does contain of other people's work, and under what permission

`tools/parchar_uwp.py` quotes the lines it changes. This was counted before publishing: **37 patches over 17
files.**

| Tree | Patches | Its license | Why that is allowed |
|---|---|---|---|
| Wiicompiled's `runtime/` | **26**, over 10 files | **GPL-3.0** | The GPL grants the right to modify and redistribute, provided the derivative carries the same license. This repository is **GPL-3.0** |
| Crypto++, inside that same `runtime/` | **2**, over 1 file | **Boost Software License 1.0**, and public domain file by file | It permits modified versions, and is compatible with the GPL-3.0 |
| [Aurora](https://github.com/encounter/aurora) | **9**, over 6 files | **MIT**, © 2022 Luke Street | MIT permits modified versions, and is compatible with the GPL-3.0. Its copyright notice is below |

`src/uwp_main.cpp` follows the outline of the UWP entry point of Dusklight, by SternXD. The tooling in `tools/`
and the seed in `src/semilla.cpp` are first-party.

### Aurora's license

> MIT License
>
> Copyright (c) 2022 Luke Street
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
> documentation files (the "Software"), to deal in the Software without restriction, including without limitation
> the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and
> to permit persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of
> the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
> THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF
> CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS
> IN THE SOFTWARE.

## Corrections to what was published before

Up to version 1.0.2 this repository made two mistakes about other people's work:

- **It said that Wiicompiled had no license.** It is GPL-3.0, and it already was. That is why its changes were
  only described; now they are here, under that same license, and this repository goes from MIT to GPL-3.0.
- **It published `patches/aurora-uwp.patch` without saying whose it was.** It is the work of **SternXD**, with
  **Daniel Worley**: the «UWP: Add UWP support» commit of
  [XboxEmulationHub/aurora](https://github.com/XboxEmulationHub/aurora), under the MIT license. The game never
  carried it, and it did not even apply to the Aurora inside Wiicompiled 0.2.31. It has been removed.

## Takedown and contact

If you hold rights in this material and want something here removed or changed, write to
**jajdpmail@gmail.com**, saying what you object to and in what capacity you are writing.

Requests from rights holders are honoured: the disputed part is removed, or the repository is taken
down, without argument, and you will get a reply confirming it. No notice or legal process beyond
that email is needed to reach the person who maintains this.
