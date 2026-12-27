# How the port works, and what it had to solve

*(Español: [HOW-IT-WORKS.es.md](HOW-IT-WORKS.es.md))*

Wiicompiled recompiles the PowerPC code of your *Mario Kart Wii* disc into native C++. Retro Rewind enters
that recompilation through one single file, its `Binaries\Code.pul`; its tracks, characters, menus and
translations are read from its folder every time the game starts. The product is a desktop Windows program.

An Xbox in Developer Mode will not run that: it runs **UWP packages inside an App Container**, a sandbox
where a good part of Win32 simply is not there. So the port is not a rewrite. It is **37 patches over 17
files**, a UWP entry point, and a build that uses clang against the MSVC ABI instead of the normal desktop
toolchain.

## The shape of it

| | |
|---|---|
| Compiler | clang from Wiicompiled's llvm-mingw, `--target=x86_64-pc-windows-msvc`, with `-DWINAPI_FAMILY=WINAPI_FAMILY_APP`, inside `vcvarsall x64 store` |
| Linker | `ld.lld -flavor link /appcontainer /subsystem:windows,10.0` |
| Graphics | Aurora over Dawn (WebGPU) on Direct3D 12, from `XboxEmulationHub/uwp-dep`, branch `dusklight` |
| Entry point | `src/uwp_main.cpp`: `SDL_RunApp` → the runtime's `RuntimeMain` |
| Result | 773 files compiled, and one `.exe` with the game inside it: 90 MB for Retro Rewind, 81 MB for the original |

Everything in the runtime sits behind `MKW_UWP` and everything in Aurora behind `AURORA_WINDOWS_STORE`, so the
patched tree still builds for the PC. The exception is the fix in section 8, which is just as good there.

The patches are in `tools/parchar_uwp.py`, as pairs of old text and new text. Each one says how many times it
expects to find the old one, and if that does not match it stops: with another version of Wiicompiled, that is
what will happen.

## 1. The disc indexes as zero files

The runtime walks the disc's folder and builds its index with `std::filesystem::relative()`. That function
asks the file system for the real name of both paths, and the console's App Container refuses to give it: it
returned an error **for every single file**, so the index came out empty and the game closed on its first
screen. The patch, in `hle/storage/dvd.cpp`, works the relative path out from the text alone, without
touching the disc:

```cpp
#if defined(MKW_UWP)
        const fs::path relative = entry.path().lexically_relative(root);
        if (relative.empty()) {
            return;
        }
#else
```

To find it, the entry point writes `LocalState\WiiCompiled\uwp-sonda.txt` every time it starts: whether the
disc's folder exists, what is inside and how many entries it has. If the game closes on the splash screen, it is
the first thing to read.

## 2. Win32 that does not exist in the APP family

| Where | What happens, and what is done |
|---|---|
| `runtime_config.h`, `platform/host_platform.cpp` | `SHGetKnownFolderPath` does not exist. The only folder that can be written to, and that the Device Portal shows, is the package's `LocalState`: `SDL_GetPrefPath` gives it |
| `host_context.cpp` | The game's threads are fibers. `CreateFiber` and `ConvertThreadToFiber` do not exist, but their `Ex` variants do |
| `guest_flat_memory.cpp`, `main.cpp` | The SDK **does not declare** the vectored exception handlers for this family, but `kernel32` exports them and the App Container allows them: they are declared by hand. Without them there is no way to catch the game's accesses to its own memory |
| `main.cpp`, `host_cpu_baseline.cpp`, Aurora's `logging.cpp` | `MessageBoxA`: out. What it would say goes to the log |
| `main.cpp`, `memory.cpp` | `DbgHelp`, `CaptureStackBackTrace`, `timeBeginPeriod` and `SetErrorMode`: out |
| `hle/net/network_ssl.cpp` | Schannel does not exist. The runtime already had stubs for systems without it, and those are used. **This is why there is no online play** |
| `discord_presence.cpp` | It talks over a named pipe, and there are none in an App Container |
| `third_party/cryptopp/zdeflate.cpp` | It asks for a function of MSVC's library that Visual Studio 2022 no longer has |
| Aurora's `BackendBinding.cpp` | The window is a `CoreWindow`, not an `HWND`. Dawn takes it as it is |
| Aurora's `window.cpp`, `input.cpp` | No window procedure to hook, and SDL starts without haptics, which this build of it does not have |

## 3. First of all: being able to see anything

There is no console in UWP, and that is where the runtime writes its errors. Until that was fixed, every
failure looked the same: «it opens and closes». `stdout` and `stderr` go now to
`LocalState\WiiCompiled\Logs\uwp-console.txt`, which can be downloaded from the PC. What happens before that
file exists goes to `mkw-uwp-traza.txt`, in the package's temporary folder.

## 4. One build, two games

Wiicompiled builds the original game and Retro Rewind at once and leaves the objects of both **in the same
folder**. They share the runtime, Aurora, the libraries and most of the translated code, and each one has a few
groups of its own:

| Only in Retro Rewind | Only in the original |
|---|---|
| `shards_retro_mod_` | — |
| `shards_retro_portable_sensitive_` | `shards_base_portable_sensitive_` |
| `shards_retro_rewind_registration_` | `shards_base_registration_` |
| `shards_retro_rewind_dispatch_` | `shards_base_dispatch_` |
| `_product_retro_rewind_product.cpp` | `_product_base_product.cpp` |
| `_mod_data_patches` | — |

Each executable has to leave the other's out, and **the linker does not notice if it does not**. With both
`dispatch`, the game opens, shows the splash screen and closes without writing a single line. With
`_mod_data_patches` in the original, it closes with `InvokeIndirectCpu: target 0x81805334 not translated`. That
is why `enlazar_uwp.py` checks that exactly one `indirect_dispatch` is left. The names come from the real link
command of the PC build, in `build.ninja`.

Aurora and the libraries go into static archives, as in the PC build, instead of object by object: that way the
linker takes only what the runtime uses. Some of Aurora's modules ask for symbols that nobody has.

## 5. `0x8027025B`, and not one word more

That is what the console answers when an app does not start. Here there were two causes:

1. **The executable's header says it is for Windows 6.0.** That is what `lld` writes by default, and an App
   Container requires 6.2 or above. It is fixed with `/subsystem:windows,10.0` when linking.
2. **The C++ library is missing.** The manifest asks for Microsoft's VCLibs, and putting its DLLs inside the
   package does not replace it. `desplegar.ps1` sends it together with the game.

## 6. The first install does not fit

The first package of a **family** is placed in `D:\DevelopmentFiles`, about 5 GB and usually full,
and the portal answers «There is not enough space on the disk» even when the console looks empty.

The way around it is the **seed**: a minimal package with the same identity at version 0.1.0.0
(`src/semilla.cpp` is a program that does nothing). Install that first; the real package then goes
in **as an update**, which is placed elsewhere. `tools/semilla.ps1` builds and signs it.

## 7. The portal: big ZIPs, and files that are already there

`subir_carpeta.ps1` sends the files as ZIPs that the console extracts. Past a certain size it stops doing so: it
answers `InternalServerError`, with no explanation, and leaves nothing on the console. That size is not fixed: a
150 MB one failed one day, and others of up to 360 MB went in on another. Batches are capped at 100 MB, and any
single file above that is uploaded without extraction.

**When it extracts a ZIP, it does not overwrite.** If a file was already there, the portal keeps both: `main.dol`
and `main_0.dol`. (One uploaded on its own does replace the old one.) That is why the script looks at what the
console already has, sends only what is missing and removes the repeated copies.

And it says `OK` to each batch, but it cannot say what was never sent: if the storage fills up halfway, the game
starts all the same and fails later, on the track that is not there. `auditar_carpeta.ps1` reads the
destination back and compares it with the source, name and size, file by file. **An upload is done when that says
`COMPLETO`.**

And a limit that is easy to confuse with those: the storage for apps in Developer Mode is a **fixed partition of
about 30 GB** for all of them together, and has nothing to do with the games'.

## 8. The freeze: two threads waiting for each other

Up to package 0.1.0.0, taking a screenshot during a race could stop the game for good: the picture stayed still
and the only way out was to close it from the console. The screenshot was not at fault. It only made likely
something that was already there.

| Thread | What it holds | What it waits for |
|---|---|---|
| The one that **shows** the picture: `Queue::Submit` | Dawn's lock | The other one, to finish delivering answers |
| The one that **draws**: `ProcessEvents` → … → `Unmap` | The delivery of answers, halfway through | Dawn's lock |

An «answer» is Dawn saying that a copy of the screen, or of its depth, that the game wants in its own memory is
ready. Aurora was asking for it with `CallbackMode::AllowSpontaneous`, «call me whenever you like», and Dawn does
so from inside its own count of finished work — which is also what `Submit` waits for, with the lock already
taken. If the two coincide, neither moves again. A screenshot stops the graphics for an instant; when they
resume, both threads set off at the same time and meet at that exact point.

**The fix is one word in two places**, `efb_ram_copy.cpp` and `depth_peek.cpp`: `AllowProcessEvents` instead of
`AllowSpontaneous`. The answer is now collected by the thread that draws, when it asks for it and with none of
Dawn's locks taken.

With one screenshot after another, during a race on a Series X:

| | Without the fix | With it |
|---|---|---|
| The original game | It stopped at the 3rd | 70 in 38 seconds and 48 in 30, it never stopped |
| Retro Rewind | It was not seen to stop, but it has the same code | 61 in 34 seconds, it never stopped |

On a Series S, with the fix: 60 in 49 seconds in the original game, between the introduction and the
demonstration races, and it never stopped.

## 9. The shaders

The Wii has no shaders: it has a fixed circuit that is set up with registers. Aurora translates each
combination the game uses, and Dawn compiles it for the console's GPU. The package carries
`initial_pipeline_cache.db`, the list of combinations that Wiicompiled ships for this game, and the first time
the console prepares them all in the background: 1,199, in 70 to 80 seconds on a Series S. Meanwhile the frame
rate drops, and if one that is not ready yet is needed, that drawing is skipped instead of stopping the picture.

What it has prepared stays in `LocalState\WiiCompiled\Cache`, and the following times it only has to load it.

## 10. What is not solved

- **Coming back from Home, the game starts over.** In Developer Mode the console closes the app soon after
  you leave it. Avoiding it would mean saving and restoring the whole state of the game. Your save is not
  lost: only the race you were in.
- **The original game may close the first time it is opened**, while it prepares its shaders: the log ends with
  `E_OUTOFMEMORY`. It happened on both consoles, though not every time, and from the second time on it did not. Retro
  Rewind has the same code and was not seen to do it.
- **There is no online play** (section 2).
