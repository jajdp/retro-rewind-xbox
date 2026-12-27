"""Arma el paquete .msix del port UWP y lo firma.

Uso:  python empaquetar_uwp.py <ejecutable enlazado> <salida.msix> [carpeta_package]

`carpeta_package` (por defecto `package\\`) aporta el `Package.appxmanifest` y los trece mosaicos de
`Assets\\` (docs\\ASSETS.md).

Dentro van el ejecutable —siempre con el nombre WiiCompiled.exe, que es el que dice el manifiesto—, las
bibliotecas de uwp-dep y tres cosas que el runtime lee junto a él y que deja la instalación de Wiicompiled:

  - dsp_coef.bin y wii_bootstrap\\, datos libres de Dolphin para el sonido y para la memoria de la Wii;
  - initial_pipeline_cache.db, los sombreadores que el juego prepara en el primer arranque.

Lo que NO va dentro: el disco y Retro Rewind. Se suben una sola vez a LocalState por el Device Portal
(tools\\desplegar.ps1) y siguen ahí al actualizar el paquete.

Necesita makeappx.exe y signtool.exe, que vienen con el SDK de Windows (se usa el más nuevo que haya), y un
certificado de firma propio en Cert:\\CurrentUser\\My, con su huella en la variable MKW_CERT_THUMBPRINT. El
editor (Publisher) del manifiesto tiene que ser idéntico al sujeto de ese certificado: lo escribe
`paquete.ps1`, así que no hay que tocar nada a mano.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

from generar_assets import TILES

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


REPO = Path(__file__).resolve().parent.parent
INSTALL = _ruta("MKW_INSTALL", "la carpeta Install de Wiicompiled")
UWP_DEP_BIN = _ruta("MKW_UWP_DEP", "XboxEmulationHub/uwp-dep, rama dusklight") / "x64" / "bin"

DLLS = ["SDL3.dll", "webgpu_dawn.dll", "nod.dll", "dxcompiler.dll", "dxil.dll", "libpng16.dll", "z.dll", "libuwp.dll"]

# Lo que el runtime lee junto al ejecutable. Wiicompiled lo deja, igual, al lado de cada uno de sus juegos.
RECURSOS = ["dsp_coef.bin", "initial_pipeline_cache.db", "wii_bootstrap"]
DONDE_RECURSOS = [INSTALL / "Base", INSTALL / "RetroRewind"]


def herramienta_sdk(nombre: str) -> Path:
    """La del SDK de Windows más nuevo que esté instalado."""
    kits = Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Windows Kits" / "10" / "bin"
    halladas = sorted(kits.glob(f"10.*/x64/{nombre}"),
                      key=lambda p: [int(n) for n in p.parent.parent.name.split(".")])
    if not halladas:
        raise SystemExit(f"no encuentro {nombre} en {kits}: falta el SDK de Windows")
    return halladas[-1]


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    exe = Path(sys.argv[1])
    salida = Path(sys.argv[2])
    paquete = Path(sys.argv[3]) if len(sys.argv) > 3 else (REPO / "package")
    huella = os.environ.get("MKW_CERT_THUMBPRINT", "").replace(" ", "")
    makeappx, signtool = herramienta_sdk("makeappx.exe"), herramienta_sdk("signtool.exe")

    if not exe.is_file():
        print(f"no existe el ejecutable enlazado: {exe}")
        return 2
    faltan = [n for n in TILES if not (paquete / "Assets" / n).is_file()]
    if faltan:
        print(f"faltan mosaicos en {paquete / 'Assets'} (docs\\ASSETS.md dice cómo hacerlos):")
        for n in faltan:
            print("   " + n)
        return 2

    raiz = salida.parent / "contenido"
    if raiz.exists():
        shutil.rmtree(raiz)  # carpeta de trabajo propia, regenerable
    (raiz / "Assets").mkdir(parents=True)

    shutil.copy2(exe, raiz / "WiiCompiled.exe")
    for d in DLLS:
        origen = UWP_DEP_BIN / d
        if not origen.is_file():
            print(f"falta en uwp-dep: {origen}")
            return 2
        shutil.copy2(origen, raiz / d)
    for r in RECURSOS:
        origen = next((c / r for c in DONDE_RECURSOS if (c / r).exists()), None)
        if origen is None:
            print(f"no encuentro {r} en: " + ", ".join(str(c) for c in DONDE_RECURSOS))
            return 2
        if origen.is_dir():
            shutil.copytree(origen, raiz / r)
        else:
            shutil.copy2(origen, raiz / r)
    for n in TILES:
        shutil.copy2(paquete / "Assets" / n, raiz / "Assets" / n)

    p = subprocess.run(["pwsh", "-NoProfile", "-File", str(REPO / "tools" / "paquete.ps1"),
                        "-Manifiesto", str(raiz / "AppxManifest.xml"), "-Json"],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    if p.returncode != 0:
        print(p.stdout, p.stderr)
        return p.returncode
    archivos = [p for p in raiz.rglob("*") if p.is_file()]
    total = sum(p.stat().st_size for p in archivos)
    print(f"contenido: {len(archivos)} archivos, {total / 1048576:.1f} MB")

    if salida.exists():
        salida.unlink()
    p = subprocess.run([str(makeappx), "pack", "/o", "/d", str(raiz), "/p", str(salida)],
                       capture_output=True, text=True, errors="replace")
    if p.returncode != 0:
        print("makeappx falló:", p.stdout[-1500:], p.stderr[-1500:])
        return p.returncode
    p = subprocess.run([str(signtool), "sign", "/fd", "SHA256", "/sha1", huella, "/s", "My", str(salida)],
                       capture_output=True, text=True, errors="replace")
    if p.returncode != 0:
        print("signtool falló:", p.stdout[-800:], p.stderr[-800:])
        return p.returncode
    print(f"OK: {salida} ({salida.stat().st_size:,} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
