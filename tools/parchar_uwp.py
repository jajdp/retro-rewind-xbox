"""Aplica los parches UWP sobre la copia de trabajo de Wiicompiled 0.2.31 (runtime y aurora-main), la
carpeta port\\ que hace el paso overlay. Cada parche exige que el texto viejo aparezca exactamente n
veces; si no, lo dice y no lo aplica. Con otra versión de Wiicompiled es lo que va a pasar.

Casi todo queda bajo MKW_UWP (runtime) o AURORA_WINDOWS_STORE (aurora), así que el mismo árbol sigue
compilando para PC. La excepción es el modo de respuesta de MapAsync (el arreglo del congelamiento),
que vale igual en PC.

Se puede pasar dos veces: si el texto nuevo ya está, no toca."""
import sys
from pathlib import Path

# Con la salida a un archivo, Windows usa su página de códigos y un simple aviso con «⚠» corta el guion.
for _salida in (sys.stdout, sys.stderr):
    _salida.reconfigure(encoding="utf-8", errors="replace")

if len(sys.argv) < 2:
    raise SystemExit("uso: parchar_uwp.py <carpeta a parchear>\n"
                     "  la copia de runtime/ y aurora-main/ que hace el paso overlay;\n"
                     "  NUNCA el árbol original.")
PORT = Path(sys.argv[1])

P = []  # (archivo relativo, viejo, nuevo, veces)

# ---------------- runtime ----------------
P.append(("runtime/include/runtime_config.h",
r'''#ifdef _WIN32
    PWSTR rawPath = nullptr;
    if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_LocalAppData, KF_FLAG_CREATE, nullptr, &rawPath)) && rawPath) {
        const std::filesystem::path directory = std::filesystem::path(rawPath) / kApplicationDirectoryName;''',
r'''#if defined(MKW_UWP)
    // UWP: no hay SHGetKnownFolderPath; los datos del usuario van a LocalState del paquete
    // (RuntimePlatform::ApplicationDataDirectory, host_platform.cpp).
    return RuntimePlatform::ApplicationDataDirectory(kApplicationDirectoryName);
#elif defined(_WIN32)
    PWSTR rawPath = nullptr;
    if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_LocalAppData, KF_FLAG_CREATE, nullptr, &rawPath)) && rawPath) {
        const std::filesystem::path directory = std::filesystem::path(rawPath) / kApplicationDirectoryName;''', 1))

P.append(("runtime/src/platform/host_platform.cpp",
r'''#include <windows.h>
#include <shlobj.h>''',
r'''#include <windows.h>
#include <shlobj.h>
#if defined(MKW_UWP)
#include <SDL3/SDL_filesystem.h>
#include <SDL3/SDL_stdinc.h>
#endif''', 1))

P.append(("runtime/src/platform/host_platform.cpp",
r'''std::filesystem::path ApplicationDataDirectory(std::string_view applicationName) {
#if defined(_WIN32)
    PWSTR rawPath = nullptr;''',
r'''std::filesystem::path ApplicationDataDirectory(std::string_view applicationName) {
#if defined(MKW_UWP)
    // AppContainer: la única carpeta de datos escribible y visible por el Device Portal es
    // LocalState. SDL3-uwp devuelve <LocalState>\<applicationName>\ (y la crea).
    if (char* pref = SDL_GetPrefPath(nullptr, std::string(applicationName).c_str())) {
        std::filesystem::path directory(pref);
        SDL_free(pref);
        return directory.lexically_normal();
    }
#elif defined(_WIN32)
    PWSTR rawPath = nullptr;''', 1))

P.append(("runtime/src/host_cpu_baseline.cpp",
r'''#if defined(_WIN32)
    ::MessageBoxA(nullptr, message.data, "WiiCompiled - Unsupported Processor",''',
r'''#if defined(_WIN32) && !defined(MKW_UWP)
    ::MessageBoxA(nullptr, message.data, "WiiCompiled - Unsupported Processor",''', 1))

P.append(("runtime/src/main.cpp",
r'''    ::SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX | SEM_NOOPENFILEERRORBOX);''',
r'''#if !defined(MKW_UWP)
    ::SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX | SEM_NOOPENFILEERRORBOX);
#endif''', 1))

P.append(("runtime/src/main.cpp",
r'''        const MMRESULT result = ::timeBeginPeriod(1);
        if (result == TIMERR_NOERROR) {
            armed_ = true;
        } else {
            RT_LOG(RT_TAG_RUNTIME) << "timeBeginPeriod(1) failed: " << result << std::endl;
        }''',
r'''#if !defined(MKW_UWP)
        const MMRESULT result = ::timeBeginPeriod(1);
        if (result == TIMERR_NOERROR) {
            armed_ = true;
        } else {
            RT_LOG(RT_TAG_RUNTIME) << "timeBeginPeriod(1) failed: " << result << std::endl;
        }
#endif''', 1))

P.append(("runtime/src/main.cpp",
r'''        if (armed_) {
            ::timeEndPeriod(1);
        }''',
r'''#if !defined(MKW_UWP)
        if (armed_) {
            ::timeEndPeriod(1);
        }
#endif''', 1))

P.append(("runtime/src/main.cpp",
r'''#if defined(_WIN32)
    int pipeFds[2]{-1, -1};
    if (_pipe(pipeFds, 8192, _O_BINARY) != 0) {
        return false;
    }''',
r'''#if defined(MKW_UWP)
    // UWP: la CRT no expone _pipe(). stdout/stderr ya apuntan a un archivo de LocalState
    // (AttachParentConsoleForDiagnostics), así que la transcripción por tubería sobra.
    int pipeFds[2]{-1, -1};
    (void)targetFd;
    return false;
#elif defined(_WIN32)
    int pipeFds[2]{-1, -1};
    if (_pipe(pipeFds, 8192, _O_BINARY) != 0) {
        return false;
    }''', 1))

P.append(("runtime/src/main.cpp",
r'''    const bool attached =
        ::GetConsoleWindow() != nullptr || ::AttachConsole(ATTACH_PARENT_PROCESS) != 0;
    const char* const sink = attached ? "CONOUT$" : "NUL";''',
r'''#if defined(MKW_UWP)
#define MKW_SINK_MODE "a"
    // UWP: no hay consola. stdout y stderr van a LocalState\WiiCompiled\Logs\uwp-console.txt,
    // que se puede leer por el Device Portal de la consola.
    std::error_code ec;
    const std::filesystem::path logDir = RuntimeConfigFile::ApplicationDataDirectory() / "Logs";
    std::filesystem::create_directories(logDir, ec);
    std::filesystem::remove(logDir / "uwp-console.txt", ec);
    const std::string sinkPath = (logDir / "uwp-console.txt").string();
    const char* const sink = sinkPath.c_str();
#else
#define MKW_SINK_MODE "w"
    const bool attached =
        ::GetConsoleWindow() != nullptr || ::AttachConsole(ATTACH_PARENT_PROCESS) != 0;
    const char* const sink = attached ? "CONOUT$" : "NUL";
#endif''', 1))

P.append(("runtime/src/main.cpp",
r'''        (void)std::freopen(sink, "w", stdout);''',
r'''        (void)std::freopen(sink, MKW_SINK_MODE, stdout);''', 1))

P.append(("runtime/src/main.cpp",
r'''        (void)std::freopen(sink, "w", stderr);''',
r'''        (void)std::freopen(sink, MKW_SINK_MODE, stderr);''', 1))

P.append(("runtime/src/main.cpp",
r'''std::string FormatHostStackTrace(unsigned framesToSkip) {
#if defined(_WIN32)
    static std::atomic_bool s_symbolsReady{false};''',
r'''std::string FormatHostStackTrace(unsigned framesToSkip) {
#if defined(MKW_UWP)
    (void)framesToSkip;
    return "[runtime] host stack trace unavailable on UWP (no DbgHelp)\n";
#elif defined(_WIN32)
    static std::atomic_bool s_symbolsReady{false};''', 1))

P.append(("runtime/src/main.cpp",
r'''#if defined(_WIN32)
        ::MessageBoxA(nullptr, message.c_str(), "WiiCompiled - Fatal Error",''',
r'''#if defined(_WIN32) && !defined(MKW_UWP)
        ::MessageBoxA(nullptr, message.c_str(), "WiiCompiled - Fatal Error",''', 1))

P.append(("runtime/src/main.cpp",
r'''int main(int argc, char** argv) {
    return RuntimeMain(argc, argv);
}''',
r'''#if !defined(MKW_UWP)
int main(int argc, char** argv) {
    return RuntimeMain(argc, argv);
}
#endif''', 1))

P.append(("runtime/src/memory.cpp",
r'''#if defined(_WIN32)
    void* frames[32]{};
    const USHORT captured = CaptureStackBackTrace(0, static_cast<DWORD>(std::size(frames)), frames, nullptr);''',
r'''#if defined(_WIN32) && !defined(MKW_UWP)
    void* frames[32]{};
    const USHORT captured = CaptureStackBackTrace(0, static_cast<DWORD>(std::size(frames)), frames, nullptr);''', 1))

P.append(("runtime/src/host_context.cpp",
r'''    void* context = ConvertThreadToFiber(nullptr);''',
r'''    void* context = ConvertThreadToFiberEx(nullptr, 0);  // la variante Ex existe en la familia UWP''', 1))

P.append(("runtime/src/host_context.cpp",
r'''    return CreateFiber(stackSize, entry, argument);''',
r'''    return CreateFiberEx(0, stackSize, 0, entry, argument);  // idem''', 1))

P.append(("runtime/src/guest_flat_memory.cpp",
r'''#endif
#include <windows.h>''',
r'''#endif
#include <windows.h>
#if defined(MKW_UWP)
// El SDK no declara los manejadores vectoriales para WINAPI_FAMILY_APP, pero kernel32 los
// exporta y AppContainer los permite: se declaran a mano.
extern "C" {
__declspec(dllimport) PVOID WINAPI AddVectoredExceptionHandler(ULONG First, PVECTORED_EXCEPTION_HANDLER Handler);
__declspec(dllimport) ULONG WINAPI RemoveVectoredExceptionHandler(PVOID Handle);
}
#endif''', 1))

P.append(("runtime/src/discord_presence.cpp",
r'''            handle_ = ::CreateFileA(name.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);''',
r'''#if defined(MKW_UWP)
            handle_ = INVALID_HANDLE_VALUE;  // sin tuberías con nombre dentro de AppContainer
            (void)name;
#else
            handle_ = ::CreateFileA(name.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
#endif''', 1))

P.append(("runtime/src/hle/net/network_ssl.cpp",
r'''#ifdef _WIN32''',
r'''#if defined(_WIN32) && !defined(MKW_UWP)  /* UWP: sin Schannel, usa los stubs de abajo */''', 3))

# El índice del disco. Sin este cambio, el juego ve 0 archivos y se cierra en la primera pantalla.
P.append(("runtime/src/hle/storage/dvd.cpp",
r'''        const fs::path relative = fs::relative(entry.path(), root, entryEc);
        if (entryEc) {
            return;
        }
''',
r'''#if defined(MKW_UWP)
        // fs::relative() canonicaliza ambas rutas contra el sistema de archivos
        // (weakly_canonical -> GetFinalPathNameByHandle), y el AppContainer de la
        // consola rechaza esa canonicalización: devolvía error para CADA archivo,
        // así que el índice quedaba en 0 y el juego moría en la pantalla del strap.
        // La ruta ya viene bajo `root` (el iterador arranca ahí), así que la parte
        // relativa se calcula de forma puramente léxica, sin tocar el disco.
        const fs::path relative = entry.path().lexically_relative(root);
        if (relative.empty()) {
            return;
        }
#else
        const fs::path relative = fs::relative(entry.path(), root, entryEc);
        if (entryEc) {
            return;
        }
#endif
''', 1))

# cryptopp: con clang en ABI MSVC el STL define _STDEXT_BEGIN pero cryptopp no define
# CRYPTOPP_MSC_VERSION, y cae en stdext::unchecked_mismatch, que el STL de VS 2022 ya no trae.
P.append(("runtime/third_party/cryptopp/zdeflate.cpp",
"#if defined(_STDEXT_BEGIN) && !(defined(CRYPTOPP_MSC_VERSION)",
"#if defined(_STDEXT_BEGIN) && !defined(__clang__) && !(defined(CRYPTOPP_MSC_VERSION)", 1))

P.append(("runtime/third_party/cryptopp/zdeflate.cpp",
"#if CRYPTOPP_MSC_VERSION >= 1600\n\t\t\t\t(stdext::make_unchecked_array_iterator(scan)+3",
"#if CRYPTOPP_MSC_VERSION >= 1600 && !defined(__clang__)\n\t\t\t\t(stdext::make_unchecked_array_iterator(scan)+3", 1))

# main.cpp también instala un manejador vectorial (el reporte de fallos): misma declaración
P.append(("runtime/src/main.cpp",
r'''#include <windows.h>
#include <mmsystem.h>
#include <dbghelp.h>''',
r'''#include <windows.h>
#include <mmsystem.h>
#include <dbghelp.h>
#if defined(MKW_UWP)
extern "C" {
__declspec(dllimport) PVOID WINAPI AddVectoredExceptionHandler(ULONG First, PVECTORED_EXCEPTION_HANDLER Handler);
__declspec(dllimport) ULONG WINAPI RemoveVectoredExceptionHandler(PVOID Handle);
}
#endif''', 1))

# Trazas de arranque en UWP (van a \AC\Temp\mkw-uwp-traza.txt, ver uwp_main.cpp)
P.append(("runtime/src/host_cpu_baseline.cpp",
r'''    WriteStdErrEarly("[runtime] ");
    WriteStdErrEarly(message.data);
    WriteStdErrEarly("\n");''',
r'''    WriteStdErrEarly("[runtime] ");
    WriteStdErrEarly(message.data);
    WriteStdErrEarly("\n");
#if defined(MKW_UWP)
    MkwUwpTrace(message.data);
#endif''', 1))

P.append(("runtime/src/main.cpp",
r'''        RT_LOGF(RT_TAG_RUNTIME, "fatal dialog: %s\n", message.c_str());''',
r'''        RT_LOGF(RT_TAG_RUNTIME, "fatal dialog: %s\n", message.c_str());
#if defined(MKW_UWP)
        MkwUwpTrace(message.c_str());
#endif''', 1))

# La declaración de MkwUwpTrace, a ámbito de archivo: un extern "C" no puede ir dentro de una función.
P.append(("runtime/src/host_cpu_baseline.cpp",
r'''[[noreturn]] void ReportUnsupportedCpu(const char* missing) {''',
r'''#if defined(MKW_UWP)
extern "C" void MkwUwpTrace(const char*);  // uwp_main.cpp
#endif
[[noreturn]] void ReportUnsupportedCpu(const char* missing) {''', 1))

P.append(("runtime/src/main.cpp",
r'''#include "abi_bridge.h"''',
r'''#if defined(MKW_UWP)
extern "C" void MkwUwpTrace(const char*);  // uwp_main.cpp
#endif
#include "abi_bridge.h"''', 1))

# ---------------- aurora-main ----------------
P.append(("aurora-main/lib/logging.cpp",
r'''#if defined(_WIN32)
    ::MessageBoxA(nullptr, body.c_str(), "Aurora fatal error",''',
r'''#if defined(_WIN32) && !defined(AURORA_WINDOWS_STORE)
    ::MessageBoxA(nullptr, body.c_str(), "Aurora fatal error",''', 1))

P.append(("aurora-main/lib/window.cpp",
r'''#if defined(_WIN32)
WNDPROC g_prevWindowProc = nullptr;''',
r'''#if defined(_WIN32) && !defined(AURORA_WINDOWS_STORE)
WNDPROC g_prevWindowProc = nullptr;''', 1))

P.append(("aurora-main/lib/window.cpp",
r'''#if defined(_WIN32)
  const uint64_t cached = g_nativeClientSize.load(std::memory_order_acquire);''',
r'''#if defined(_WIN32) && !defined(AURORA_WINDOWS_STORE)
  const uint64_t cached = g_nativeClientSize.load(std::memory_order_acquire);''', 1))

P.append(("aurora-main/lib/window.cpp",
r'''#if defined(_WIN32)
  install_window_proc_hook();''',
r'''#if defined(_WIN32) && !defined(AURORA_WINDOWS_STORE)
  install_window_proc_hook();''', 1))

P.append(("aurora-main/lib/window.cpp",
r'''#if defined(_WIN32)
  uninstall_window_proc_hook();''',
r'''#if defined(_WIN32) && !defined(AURORA_WINDOWS_STORE)
  uninstall_window_proc_hook();''', 1))

P.append(("aurora-main/lib/dawn/BackendBinding.cpp",
r'''#elif defined(SDL_PLATFORM_WIN32)
  std::shared_ptr<wgpu::SurfaceSourceWindowsHWND> desc = std::make_shared<wgpu::SurfaceSourceWindowsHWND>();''',
r'''#elif defined(SDL_PLATFORM_WINRT)
  // UWP/Xbox: la ventana de SDL3-uwp es una CoreWindow; Dawn (D3D12) la acepta directamente.
  std::shared_ptr<wgpu::SurfaceDescriptorFromWindowsCoreWindow> desc =
      std::make_shared<wgpu::SurfaceDescriptorFromWindowsCoreWindow>();
  desc->coreWindow = SDL_GetPointerProperty(props, SDL_PROP_WINDOW_WINRT_WINDOW_POINTER, nullptr);
  return std::move(desc);
#elif defined(SDL_PLATFORM_WIN32)
  std::shared_ptr<wgpu::SurfaceSourceWindowsHWND> desc = std::make_shared<wgpu::SurfaceSourceWindowsHWND>();''', 1))

P.append(("aurora-main/lib/input.cpp",
r'''  ASSERT(SDL_Init(SDL_INIT_HAPTIC | SDL_INIT_JOYSTICK | SDL_INIT_GAMEPAD), "Failed to initialize SDL subsystems: {}",
         SDL_GetError());''',
r'''#if defined(AURORA_WINDOWS_STORE)
  ASSERT(SDL_Init(SDL_INIT_JOYSTICK | SDL_INIT_GAMEPAD), "Failed to initialize SDL subsystems: {}", SDL_GetError());
#else
  ASSERT(SDL_Init(SDL_INIT_HAPTIC | SDL_INIT_JOYSTICK | SDL_INIT_GAMEPAD), "Failed to initialize SDL subsystems: {}",
         SDL_GetError());
#endif''', 1))


# ---------------- El congelamiento al capturar la pantalla (2026-12-26) ----------------

# Dos hilos que se esperan el uno al otro, el que dibuja y el que muestra (docs/HOW-IT-WORKS.md, §8).
# Con AllowSpontaneous, Dawn ejecuta la respuesta de MapAsync dentro de su propio recuento de trabajos
# terminados; esa respuesta llama a Unmap(), que pide el cerrojo del dispositivo, y Queue::Submit lo tiene
# cogido mientras espera a que acabe ese recuento. Con AllowProcessEvents la respuesta la ejecuta el hilo
# que dibuja, sin ningún cerrojo de Dawn. Estos dos van sin #if: en PC con D3D12 el defecto es el mismo y
# el cambio vale igual.
P.append(("aurora-main/lib/gfx/efb_ram_copy.cpp",
r"""  for (const auto& pending : pendingMaps) {
    pending.buffer.MapAsync(wgpu::MapMode::Read, 0, pending.bufferSize, wgpu::CallbackMode::AllowSpontaneous,""",
r"""  // AllowProcessEvents, never AllowSpontaneous: this callback unmaps its buffer, which takes Dawn's device lock.
  // Dawn (D3D12) runs a spontaneous callback from inside its own completion bookkeeping, and Queue::Submit waits
  // for that bookkeeping while holding the device lock, so a Submit on the presenter at that moment stops both
  // threads for good. A ProcessEvents callback runs with none of Dawn's locks held.
  for (const auto& pending : pendingMaps) {
    pending.buffer.MapAsync(wgpu::MapMode::Read, 0, pending.bufferSize, wgpu::CallbackMode::AllowProcessEvents,""", 1))

P.append(("aurora-main/lib/gfx/depth_peek.cpp",
r"""  for (const auto& pending : pendingMaps) {
    pending.readbackBuffer.MapAsync(
        wgpu::MapMode::Read, 0, pending.byteSize, wgpu::CallbackMode::AllowSpontaneous,""",
r"""  // AllowProcessEvents, never AllowSpontaneous: the callback unmaps its buffer (see efb_ram::after_submit).
  for (const auto& pending : pendingMaps) {
    pending.readbackBuffer.MapAsync(
        wgpu::MapMode::Read, 0, pending.byteSize, wgpu::CallbackMode::AllowProcessEvents,""", 1))


def main() -> int:
    fallos = 0
    tocados = set()
    for rel, viejo, nuevo, n in P:
        p = PORT / rel
        texto = p.read_text(encoding="utf-8")
        # Idempotencia: si el texto nuevo ya está, el parche se aplicó (aunque el viejo siga
        # apareciendo dentro del nuevo, como pasa con los que solo envuelven una línea en #if).
        if nuevo in texto:
            print(f"[ya]  {rel}: {viejo.splitlines()[0][:60]!r}")
            continue
        c = texto.count(viejo)
        if c != n:
            print(f"[MAL] {rel}: esperado {n}, hay {c}: {viejo.splitlines()[0][:70]!r}")
            fallos += 1
            continue
        p.write_text(texto.replace(viejo, nuevo), encoding="utf-8", newline="\n")
        tocados.add(rel)
        print(f"[ok]  {rel}: {viejo.splitlines()[0][:60]!r} x{n}")
    print(f"archivos tocados: {len(tocados)}  fallos: {fallos}")
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
