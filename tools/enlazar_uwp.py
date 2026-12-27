"""Enlaza los objetos que deja compile_check.py en un solo ejecutable para UWP/Xbox (AppContainer), con el
lld de llvm-mingw en modo link.

Uso:  python enlazar_uwp.py <carpeta_obj> <salida.exe> [--producto=retro|base]
Hay que lanzarlo con el entorno «store» de Visual Studio (LIB apuntando a las bibliotecas de la tienda):
ver enlazar.cmd.

⚠ `--producto` no es un adorno. La compilación deja en la misma carpeta los objetos de DOS juegos,
Retro Rewind y el Mario Kart Wii original: comparten el motor, Aurora y casi todo el código traducido, y
se diferencian en unos pocos grupos. Cada ejecutable aparta los del otro. Si se cuela el reparto de
llamadas del otro juego (`indirect_dispatch`), el enlazado sale limpio, pero el juego enseña la pantalla
de carga y se cierra sin decir nada; por eso aquí se comprueba que solo quede uno.

Los nombres de los grupos salen de la orden de enlazado real de la compilación de PC, en `build.ninja`.
"""
import os
import subprocess
import sys
import time
from pathlib import Path

# Con la salida a un archivo, Windows usa su página de códigos y un simple aviso con «⚠» corta el guion.
for _salida in (sys.stdout, sys.stderr):
    _salida.reconfigure(encoding="utf-8", errors="replace")


def _ruta(variable: str, para_que: str) -> Path:
    valor = os.environ.get(variable)
    if not valor:
        raise SystemExit(
            f"Falta la variable de entorno {variable} ({para_que}): docs/INSTALL.md, §5.\n"
            f"  PowerShell:  $env:{variable} = 'D:\\ruta\\que\\sea'")
    return Path(valor)


TOOLKIT = _ruta("MKW_INSTALL", "la carpeta Install de Wiicompiled") / "Toolkit" / "llvm-mingw" / "bin"
LLD = TOOLKIT / "ld.lld.exe"
AR = TOOLKIT / "llvm-ar.exe"
UWP_DEP = _ruta("MKW_UWP_DEP", "XboxEmulationHub/uwp-dep, rama dusklight") / "x64"

# Objetos que no van a ningún ejecutable: las pruebas, el main() de Aurora (el runtime trae el suyo) y
# sus ejemplos.
EXCLUIR = ("runtime_tests_", "aurora-main_lib_main.cpp", "aurora-main_examples_")

# Lo que cada juego aparta: los grupos del otro.
APARTAR = {
    "retro": ("shards_base_portable_sensitive_", "shards_base_registration_", "shards_base_dispatch_",
              "_product_base_product.cpp"),
    "base": ("shards_retro_mod_", "shards_retro_portable_sensitive_", "shards_retro_rewind_registration_",
             "shards_retro_rewind_dispatch_", "_product_retro_rewind_product.cpp", "_mod_data_patches"),
}

LIBS_UWP_DEP = ["SDL3.lib", "webgpu_dawn.lib", "nod.lib", "libuwp.lib", "libpng16.lib", "z.lib", "dxcompiler.lib"]
LIBS_SISTEMA = ["WindowsApp.lib", "OneCore.lib", "ntdll.lib", "dxgi.lib", "ws2_32.lib",
                "msvcrt.lib", "msvcprt.lib", "vcruntime.lib", "ucrt.lib"]


def main() -> int:
    rutas = [a for a in sys.argv[1:] if not a.startswith("--")]
    producto = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--producto=")), "retro")
    if len(rutas) != 2 or producto not in APARTAR:
        print(__doc__)
        return 2
    carpeta, salida = Path(rutas[0]), Path(rutas[1])
    excluir = EXCLUIR + APARTAR[producto]
    salida.parent.mkdir(parents=True, exist_ok=True)
    todos = sorted(carpeta.glob("*.obj"))
    objetos = [o for o in todos if not any(x in o.name for x in excluir)]
    if not objetos:
        print(f"no hay objetos en {carpeta}: falta el paso compilar")
        return 2

    reparto = [o.name for o in objetos if "indirect_dispatch" in o.name]
    if len(reparto) != 1:
        print(f"tenía que quedar un solo indirect_dispatch y hay {len(reparto)}:")
        for n in reparto:
            print("   " + n)
        if not reparto and producto == "retro":
            print("Este Wiicompiled se instaló sin Retro Rewind: repite su instalación con --retro-dir.")
        return 2

    # Aurora y las dependencias van en archivos estáticos, como en la compilación de PC: así el enlazador
    # toma solo lo que el runtime usa (los módulos dvd y gd de Aurora, por ejemplo, reclaman símbolos que
    # en PC no se enlazan nunca).
    en_aurora = [o for o in objetos if "_port_aurora-main_" in o.name]
    en_deps = [o for o in objetos if o.name.startswith(("Dependencies_", "native-build_"))]
    aparte = set(en_aurora) | set(en_deps)
    directos = [o for o in objetos if o not in aparte]
    libs_propias = []
    for nombre, miembros in (("aurora_uwp.lib", en_aurora), ("deps_uwp.lib", en_deps)):
        lib = salida.parent / nombre
        if lib.exists():
            lib.unlink()
        rsp_ar = salida.parent / (nombre + ".rsp")
        rsp_ar.write_text("\n".join(f'"{m}"' for m in miembros), encoding="utf-8")
        p = subprocess.run([str(AR), "rcs", str(lib), f"@{rsp_ar}"], capture_output=True, text=True, errors="replace")
        if p.returncode != 0:
            print("llvm-ar falló:", p.stderr[-500:])
            return 3
        libs_propias.append(lib)
    print(f"{producto}: {len(directos)} objetos directos, {len(en_aurora)} de Aurora, {len(en_deps)} de "
          f"dependencias, {len(todos) - len(objetos)} apartados")

    rsp = salida.with_suffix(".rsp")
    lineas = [f'"{x}"' for x in directos + libs_propias]
    lineas += [f'"{UWP_DEP / "lib" / x}"' for x in LIBS_UWP_DEP]
    lineas += LIBS_SISTEMA
    rsp.write_text("\n".join(lineas), encoding="utf-8")
    # /subsystem:windows,10.0: un AppContainer exige una versión de subsistema de 6.2 o más en la cabecera
    # PE; lld pone 6.0 por defecto y el activador de UWP responde 0x8027025B sin más explicación.
    cmd = [str(LLD), "-flavor", "link", "/nologo", "/machine:x64", "/subsystem:windows,10.0", "/appcontainer",
           "/dynamicbase", "/nxcompat", "/largeaddressaware", "/opt:ref", "/opt:icf",
           "/nodefaultlib:libcmt", "/nodefaultlib:libcpmt", "/nodefaultlib:libvcruntime", "/nodefaultlib:libucrt",
           f"/libpath:{UWP_DEP / 'lib'}", f"/out:{salida}", f"@{rsp}"]
    t0 = time.time()
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    err = p.stderr + p.stdout
    (salida.parent / "enlace.log").write_text(err, encoding="utf-8")
    faltan = sorted({x.split("undefined symbol:", 1)[-1].strip() for x in err.splitlines() if "undefined symbol:" in x})
    print(f"lld terminó con {p.returncode} en {time.time() - t0:.1f} s; símbolos sin resolver: {len(faltan)}")
    for s in faltan[:60]:
        print("  ", s[:160])
    if p.returncode == 0 and salida.exists():
        print(f"OK: {salida} ({salida.stat().st_size:,} bytes)")
    return p.returncode


if __name__ == "__main__":
    sys.exit(main())
