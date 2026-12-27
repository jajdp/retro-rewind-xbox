# Mario Kart Wii: Retro Rewind en Xbox — el port UWP

Cómo tomar lo que **Wiicompiled** produce a partir de tu propio disco de *Mario Kart Wii* —un ejecutable
nativo, no un emulador— y hacerlo funcionar **en una Xbox Series X o Series S en modo desarrollador**, como un
paquete UWP que compilas y firmas tú. Con [Retro Rewind](https://mkwiiki.org/wiki/Retro_Rewind), la distribución
de pistas y personajes hecha por aficionados, o sin él: los dos juegos salen de la misma compilación.

*(English: [README.md](README.md))*

No es una teoría. Los dos juegos arrancan, dibujan, suenan, leen el mando y guardan sus partidas.

## En qué consolas se probó

**Una Xbox Series X** y **una Xbox Series S**, las dos en modo desarrollador y a 1080p. Es el único
hardware que cubre lo que se afirma aquí.

| | Series X | Series S |
|---|---|---|
| FPS en carreras de doce, los dos juegos | De 59,9 a 60 | De 59,9 a 60,1 |
| Memoria, Retro Rewind en carrera | 2,5 GB | De 2,3 a 2,9 GB |
| Capturas una detrás de otra, sin pararse nunca | 179, en carrera | 60, en la introducción y en carreras de demostración |
| Jugado con mando, esta versión | Todavía no | Los dos juegos, con capturas hechas con su botón |

Los FPS y la memoria se leyeron en carreras manejadas desde el PC. Nadie ha comprobado el juego entero, de
principio a fin: todas las pistas, todos los personajes y todos los modos. **No hay juego en línea**: UWP no
tiene la biblioteca de cifrado que usa esa parte.

El mando de Xbox hace de mando de GameCube: **A**, **B**, **X** e **Y** tal cual, el gatillo derecho es **L**,
el botón superior derecho (RB) es **R**, el izquierdo (LB) es *arriba* en la cruceta, **Ver** es **Z** y
**Menú** es **Start**. Los botones se cambian en `package/Config.toml`.

## Qué es este repositorio

**La receta UWP entera**: los parches, la entrada UWP y las herramientas que compilan, enlazan, empaquetan e
instalan. Wiicompiled compila para el escritorio; esto es todo lo que tiene que cambiar para que el resultado
viva dentro del App Container de una Xbox.

| Pieza | Qué es |
|---|---|
| `tools/parchar_uwp.py` | **37 parches en 17 archivos**: 28 en el runtime de Wiicompiled (GPL-3.0) y 9 en [Aurora](https://github.com/encounter/aurora) (MIT). Esto es el port |
| `src/uwp_main.cpp` | La entrada UWP: `SDL_RunApp` → el `RuntimeMain` del runtime |
| `tools/compilar.ps1` | Todo lo del PC, en orden: copiar, parchar, compilar, enlazar y empaquetar |
| `tools/compile_check.py` | La compilación, dentro del entorno **store** de Visual Studio |
| `tools/enlazar_uwp.py` | El enlazado, con `ld.lld`. Aquí está lo que distingue un juego del otro |
| `tools/empaquetar_uwp.py` | El contenido del paquete, `makeappx` y `signtool` |
| `tools/paquete.ps1` | Saca la identidad del paquete de tu certificado: no hay nada que editar a mano |
| `tools/semilla.ps1` + `src/semilla.cpp` | El **paquete semilla**, para cuando la primera instalación de una familia no cabe |
| `tools/desplegar.ps1` | Todo lo de la consola: instalar, ajustes, disco, mod y abrirlo |
| `tools/subir_carpeta.ps1` + `auditar_carpeta.ps1` | Suben una carpeta a `LocalState`, por lotes, **y comprueban después que llegó entera** |
| `tools/xbox-portal.ps1` | Un cliente del Device Portal: instalar, subir, bajar, listar, abrir, capturar |
| `package/` | El manifiesto, con `CHANGE-ME` donde los guiones ponen tu identidad, y el `Config.toml` del runtime |

## Qué no es

Aquí no hay **ni disco, ni mod, ni ejecutable, ni `.msix`, ni mosaicos, ni ninguna de las bibliotecas UWP**
(Dawn, SDL3, `nod`, `libuwp`): o son tuyos o son de otros. `package/Assets/` está vacía a propósito, y
[`docs/ASSETS.es.md`](docs/ASSETS.es.md) dice qué poner en ella.

## Qué necesitas antes

| | |
|---|---|
| **Tu propio disco** | *Mario Kart Wii* PAL, `RMCP01` |
| **[Wiicompiled](https://github.com/patchzyy/Wiicompiled) 0.2.31** | Compila tu disco a código nativo. Tiene que ser esta versión: los parches buscan su texto exacto |
| **Retro Rewind 6.12.8** | La versión que se jugó aquí. Ninguna otra se ha probado en la consola |
| **Visual Studio 2022** | Vale la edición Community, que es gratis, con dos cargas de trabajo: **Desarrollo para el escritorio con C++** y **Desarrollo de aplicaciones WinUI** (en versiones anteriores, *Desarrollo de la plataforma universal de Windows*). Traen el entorno `store`, `makeappx` y `signtool` |
| **Las bibliotecas UWP** | [`XboxEmulationHub/uwp-dep`](https://github.com/XboxEmulationHub/uwp-dep), rama **`dusklight`**: Dawn, SDL3, `nod`, `dxcompiler` y `libuwp` ya compilados para UWP x64 |
| **Python 3**, **PowerShell 7** y **Git** | Los guiones. El compilador viene con Wiicompiled |
| **Una Xbox en modo desarrollador** | Con **5 GB** libres de los 30 GB que comparten las aplicaciones de ese modo |
| **Sitio y tiempo en el PC** | **25 GB** libres. Compilar el disco llevó menos de 5 minutos en un PC de 12 núcleos, y este port, dos y medio |

## Cómo va

1. Compila tu disco en el PC con Wiicompiled y Retro Rewind.
2. Baja las bibliotecas UWP y haz tu propio certificado de firma.
3. Una orden copia el árbol, lo parchea, lo compila y deja un paquete firmado.
4. Otra lo instala en la consola, sube el disco y el mod, y lo abre.

Todas las órdenes, y dónde se escribe cada una, están en **[`docs/INSTALL.es.md`](docs/INSTALL.es.md)**.

## Qué hubo que resolver

El detalle está en **[`docs/HOW-IT-WORKS.es.md`](docs/HOW-IT-WORKS.es.md)**.

| | Síntoma | Arreglo |
|---|---|---|
| 1 | El disco se indexa con **0 archivos** y el juego se cierra en la primera pantalla | `std::filesystem::relative()` no funciona dentro de un App Container. En su lugar, `lexically_relative()` |
| 2 | Fibras, manejadores de excepciones, tuberías, `MessageBox`, `DbgHelp`… no existen en la familia APP, o no están declarados | Cada uno, apartado, cambiado por su variante `Ex` o declarado a mano |
| 3 | No hay consola de texto, así que no se ve nada | `stdout` y `stderr` van a un archivo de `LocalState`. Sin eso, cualquier otro fallo parece «se abre y se cierra» |
| 4 | Se abre, enseña la pantalla de carga y se cierra **sin escribir ni una línea** | La compilación deja en una carpeta los objetos de dos juegos, y cada uno trae su propio `indirect_dispatch`. Dejar los dos no da error al enlazar |
| 5 | Al abrirlo contesta `0x8027025B` y nada más | `lld` escribe la versión 6.0 del subsistema en la cabecera del ejecutable, y un App Container exige 6.2 o más: `/subsystem:windows,10.0` |
| 6 | La primera instalación falla por falta de espacio aunque la consola esté vacía | El primer paquete de una familia va a `D:\DevelopmentFiles`, de 5 GB. Se instala antes una **semilla** diminuta, y el bueno entra como actualización |
| 7 | El portal rechaza los ZIP grandes, y extraer uno dos veces deja dos copias de todo | Lotes de 100 MB, se manda solo lo que falta y al final se comprueba todo |
| 8 | Hacer una **captura en plena carrera** podía congelar el juego del todo | Dos hilos que se esperaban el uno al otro, uno en Aurora y otro en Dawn. `AllowProcessEvents` en vez de `AllowSpontaneous`: 239 capturas después, no ha vuelto a pararse |

**Sin resolver:** al volver de Home, el juego empieza de nuevo; y el *Mario Kart Wii* original puede cerrarse
solo la primera vez que se abre. Las dos cosas están en la sección 10 de ese documento.

## Créditos

**Casi nada de lo que hace que esto funcione es nuestro.** Este repositorio es una receta que une el trabajo
de otros; sin cualquiera de estas piezas no habría port.

| Qué hace | De quién es | Licencia |
|---|---|---|
| **[Wiicompiled](https://github.com/patchzyy/Wiicompiled)** — el motor que convierte el PowerPC del disco en C++ nativo, y el runtime que lo rodea | **patchzyy** | GPL-3.0 |
| **[Retro Rewind](https://github.com/Retro-Rewind-Team)** — la distribución de pistas y personajes que se juega aquí | el equipo de **Retro Rewind** | sus propios términos |
| **[Aurora](https://github.com/encounter/aurora)** — hace de GX de la Wii, de ventana y de mando | **Luke Street** ([encounter](https://github.com/encounter)) | MIT, © 2022 |
| **[Aurora para UWP](https://github.com/XboxEmulationHub/aurora)** y el port UWP de Dusklight — `src/uwp_main.cpp` sigue el esquema de su entrada | **SternXD** | MIT |
| **[uwp-dep](https://github.com/worleydl/uwp-dep)** y **libuwp** — Dawn, SDL3, nod y dxcompiler **compilados para UWP**, que es la razón de que esto funcione en una Xbox | **Daniel Worley** ([worleydl](https://github.com/worleydl)); la rama que se usa aquí es de **[XboxEmulationHub](https://github.com/XboxEmulationHub/uwp-dep)** | libuwp: zlib, © 2025 |
| **[Dawn](https://dawn.googlesource.com/dawn)** — la implementación de WebGPU con la que dibuja Aurora | **The Dawn & Tint Authors** (Google) | BSD-3-Clause |
| **[SDL](https://github.com/libsdl-org/SDL)** — ventana, mando y sonido | **Sam Lantinga** y los colaboradores de SDL | zlib |
| **[nod](https://github.com/encounter/nod)** — lee la imagen del disco | **Luke Street** | MIT o Apache-2.0 |
| **[Dolphin](https://github.com/dolphin-emu/dolphin)** — los datos libres de sonido y de arranque que lee el runtime, y parte de cómo aplica el mod | el equipo de **Dolphin** | GPL-2.0 o posterior |
| **[Dear ImGui](https://github.com/ocornut/imgui)** — el menú de opciones dentro del juego | **Omar Cornut** | MIT |
| **[Crypto++](https://github.com/weidai11/cryptopp)** | **Wei Dai** y colaboradores | Boost 1.0 |
| **[pugixml](https://github.com/zeux/pugixml)**, **[toml11](https://github.com/ToruNiina/toml11)**, **[fmt](https://github.com/fmtlib/fmt)** | **Arseny Kapoulkine**; **Toru Niina**; **Victor Zverovich** | MIT |
| **DirectX Shader Compiler** (`dxcompiler`, `dxil`) | **Microsoft** | NCSA; `dxil`, sus propios términos |
| **Los parches, las herramientas y esta documentación** | **Recompilaciones** | GPL-3.0 |

*Mario Kart Wii* es © Nintendo.

## Licencia

**[GPL-3.0](LICENSE)**, la misma de Wiicompiled, que es lo que modifican 28 de los 37 parches. Los otros 9
modifican Aurora (MIT), que es compatible. Hasta la versión 1.0.2 este repositorio se publicaba con la licencia
MIT; el detalle está en [`NOTICE.es.md`](NOTICE.es.md).

Este proyecto no está afiliado con ninguna de las personas o empresas de arriba, ni con Microsoft, y no
distribuye nada que les pertenezca. Quien tenga derechos puede escribir a **jajdpmail@gmail.com**.
