# Cómo funciona el port, y qué hubo que resolver

*(English: [HOW-IT-WORKS.md](HOW-IT-WORKS.md))*

Wiicompiled recompila el código PowerPC de tu disco de *Mario Kart Wii* a C++ nativo. Retro Rewind entra en
esa recompilación por un solo archivo, su `Binaries\Code.pul`; sus pistas, personajes, menús y traducciones se
leen de su carpeta cada vez que el juego arranca. Lo que sale es un programa de escritorio de Windows.

Una Xbox en modo desarrollador no ejecuta eso: ejecuta **paquetes UWP dentro de un App Container**, un espacio
cerrado donde buena parte de Win32 no existe. Así que el port no es una reescritura. Son **37 parches en 17
archivos**, una entrada UWP y una compilación que usa clang con el ABI de MSVC en vez de las herramientas
normales de escritorio.

## Su forma

| | |
|---|---|
| Compilador | El clang de llvm-mingw que trae Wiicompiled, `--target=x86_64-pc-windows-msvc`, con `-DWINAPI_FAMILY=WINAPI_FAMILY_APP`, dentro de `vcvarsall x64 store` |
| Enlazador | `ld.lld -flavor link /appcontainer /subsystem:windows,10.0` |
| Gráficos | Aurora sobre Dawn (WebGPU) y Direct3D 12, de `XboxEmulationHub/uwp-dep`, rama `dusklight` |
| Entrada | `src/uwp_main.cpp`: `SDL_RunApp` → el `RuntimeMain` del runtime |
| Resultado | 773 archivos compilados, y un solo `.exe` con el juego dentro: 90 MB en Retro Rewind y 81 MB en el original |

Todo lo del runtime queda bajo `MKW_UWP` y todo lo de Aurora bajo `AURORA_WINDOWS_STORE`, así que el árbol
parcheado sigue compilando para el PC. La excepción es el arreglo de la sección 8, que allí vale igual.

Los parches están en `tools/parchar_uwp.py`, por parejas de texto viejo y texto nuevo. Cada uno dice cuántas
veces espera encontrar el viejo, y si no cuadra se detiene: con otra versión de Wiicompiled es lo que va a pasar.

## 1. El disco se indexa con cero archivos

El runtime recorre la carpeta del disco y hace su índice con `std::filesystem::relative()`. Esa función le pide
al sistema de archivos el nombre real de las dos rutas, y el App Container de la consola se niega a darlo:
devolvía un error **con cada archivo**, así que el índice quedaba vacío y el juego se cerraba en la primera
pantalla. El parche, en `hle/storage/dvd.cpp`, saca la ruta relativa solo del texto, sin tocar el disco:

```cpp
#if defined(MKW_UWP)
        const fs::path relative = entry.path().lexically_relative(root);
        if (relative.empty()) {
            return;
        }
#else
```

Para encontrarlo, la entrada escribe `LocalState\WiiCompiled\uwp-sonda.txt` cada vez que arranca: si la carpeta
del disco existe, qué tiene dentro y cuántas entradas son. Si el juego se cierra en la pantalla de carga, es lo
primero que hay que leer.

## 2. Win32 que no existe en la familia APP

| Dónde | Qué pasa, y qué se hace |
|---|---|
| `runtime_config.h`, `platform/host_platform.cpp` | `SHGetKnownFolderPath` no existe. La única carpeta donde se puede escribir, y que enseña el Device Portal, es el `LocalState` del paquete: la da `SDL_GetPrefPath` |
| `host_context.cpp` | Los hilos del juego son fibras. `CreateFiber` y `ConvertThreadToFiber` no existen, pero sus variantes `Ex` sí |
| `guest_flat_memory.cpp`, `main.cpp` | El SDK **no declara** los manejadores vectoriales de excepciones para esta familia, pero `kernel32` los exporta y el App Container los permite: se declaran a mano. Sin ellos no hay forma de atrapar los accesos del juego a su propia memoria |
| `main.cpp`, `host_cpu_baseline.cpp`, el `logging.cpp` de Aurora | `MessageBoxA`: fuera. Lo que diría va al registro |
| `main.cpp`, `memory.cpp` | `DbgHelp`, `CaptureStackBackTrace`, `timeBeginPeriod` y `SetErrorMode`: fuera |
| `hle/net/network_ssl.cpp` | Schannel no existe. El runtime ya traía unas funciones vacías para los sistemas que no lo tienen, y se usan esas. **Por eso no hay juego en línea** |
| `discord_presence.cpp` | Habla por una tubería con nombre, y en un App Container no hay |
| `third_party/cryptopp/zdeflate.cpp` | Pide una función de la biblioteca de MSVC que Visual Studio 2022 ya no trae |
| `BackendBinding.cpp`, de Aurora | La ventana es una `CoreWindow`, no un `HWND`. Dawn la acepta tal cual |
| `window.cpp` e `input.cpp`, de Aurora | No hay procedimiento de ventana que interceptar, y SDL arranca sin vibración avanzada (*haptics*), que esta versión no lleva |

## 3. Lo primero de todo: poder ver algo

En UWP no hay consola de texto, y es ahí donde el runtime escribe sus errores. Mientras eso no se arregló, todos
los fallos se veían igual: «se abre y se cierra». Ahora `stdout` y `stderr` van a
`LocalState\WiiCompiled\Logs\uwp-console.txt`, que se puede bajar desde el PC. Lo que pasa antes de que exista
ese archivo va a `mkw-uwp-traza.txt`, en la carpeta temporal del paquete.

## 4. Una compilación, dos juegos

Wiicompiled compila a la vez el juego original y Retro Rewind, y deja los objetos de los dos **en la misma
carpeta**. Comparten el runtime, Aurora, las bibliotecas y casi todo el código traducido, y cada uno tiene unos
pocos grupos suyos:

| Solo en Retro Rewind | Solo en el original |
|---|---|
| `shards_retro_mod_` | — |
| `shards_retro_portable_sensitive_` | `shards_base_portable_sensitive_` |
| `shards_retro_rewind_registration_` | `shards_base_registration_` |
| `shards_retro_rewind_dispatch_` | `shards_base_dispatch_` |
| `_product_retro_rewind_product.cpp` | `_product_base_product.cpp` |
| `_mod_data_patches` | — |

Cada ejecutable tiene que apartar los del otro, y **si no lo hace, el enlazador no se queja**. Con los dos
`dispatch`, el juego se abre, enseña la pantalla de carga y se cierra sin escribir ni una línea. Con
`_mod_data_patches` en el original, se cierra con `InvokeIndirectCpu: target 0x81805334 not translated`. Por eso
`enlazar_uwp.py` comprueba que quede exactamente un `indirect_dispatch`. Los nombres salen de la orden de
enlazado real de la compilación de PC, en `build.ninja`.

Aurora y las bibliotecas van en archivos estáticos, como en la compilación de PC, y no objeto por objeto: así el
enlazador toma solo lo que el runtime usa. Algunos módulos de Aurora piden símbolos que nadie tiene.

## 5. `0x8027025B`, y ni una palabra más

Es lo que contesta la consola cuando una aplicación no arranca. Aquí hubo dos causas:

1. **La cabecera del ejecutable dice que es para Windows 6.0.** Es lo que escribe `lld` por defecto, y un App
   Container exige 6.2 o más. Se arregla con `/subsystem:windows,10.0` al enlazar.
2. **Falta la biblioteca de C++.** El manifiesto pide las VCLibs de Microsoft, y meter sus DLL en el paquete no
   las sustituye. `desplegar.ps1` las manda junto con el juego.

## 6. La primera instalación no cabe

El primer paquete de una **familia** va a `D:\DevelopmentFiles`, unos 5 GB casi siempre llenos, y el portal
contesta «There is not enough space on the disk» aunque la consola parezca vacía.

Se rodea con la **semilla**: un paquete mínimo con la misma identidad, en la versión 0.1.0.0
(`src/semilla.cpp` es un programa que no hace nada). Entra primero, y el bueno entra después **como
actualización**, que se guarda en otro sitio. La arma y la firma `tools/semilla.ps1`.

## 7. El portal: los ZIP grandes, y los archivos que ya están

`subir_carpeta.ps1` manda los archivos en ZIP que la consola extrae. A partir de cierto tamaño deja de hacerlo:
contesta `InternalServerError`, sin explicación, y no deja nada en la consola. Ese tamaño no es fijo: un día
falló uno de 150 MB, y otro entraron de hasta 360. Los lotes se cortan en 100 MB, y un archivo que por sí solo
pase de ahí se sube sin extraer.

**Al extraer un ZIP, no sobrescribe.** Si un archivo ya estaba, el portal se queda con los dos: `main.dol` y
`main_0.dol`. (Uno que se sube suelto sí sustituye al viejo.) Por eso el guion mira qué hay ya en la consola,
manda solo lo que falta y quita las copias repetidas.

Y contesta `OK` a cada lote, pero no puede decir qué es lo que nunca se envió: si el almacenamiento se llena a
medias, el juego arranca igual y falla más tarde, en la pista que no está. `auditar_carpeta.ps1` vuelve a leer el
destino y lo compara con el origen, nombre y tamaño, archivo por archivo. **Una subida está hecha cuando eso dice
`COMPLETO`.**

Y un límite que es fácil confundir con esos: el almacenamiento de las aplicaciones en modo desarrollador es una
**partición fija de unos 30 GB** para todas juntas, y no tiene nada que ver con el de los juegos.

## 8. El congelamiento: dos hilos que se esperan el uno al otro

Hasta el paquete 0.1.0.0, hacer una captura de pantalla en plena carrera podía parar el juego del todo: la imagen
se quedaba quieta y solo quedaba cerrarlo desde la consola. La culpa no era de la captura: solo hacía probable
algo que ya estaba ahí.

| Hilo | Qué tiene cogido | Qué espera |
|---|---|---|
| El que **muestra** la imagen: `Queue::Submit` | El cerrojo de Dawn | A que el otro termine de entregar respuestas |
| El que **dibuja**: `ProcessEvents` → … → `Unmap` | La entrega de respuestas, a medias | El cerrojo de Dawn |

Una «respuesta» es el aviso de Dawn de que ya está lista una copia de la pantalla, o de su profundidad, que el
juego quiere en su propia memoria. Aurora la pedía con `CallbackMode::AllowSpontaneous`, «avísame cuando
quieras», y Dawn avisa desde dentro de su propio recuento de trabajos terminados, que es también lo que `Submit`
espera con el cerrojo ya cogido. Si los dos coinciden, ninguno vuelve a moverse. Una captura detiene los gráficos
un instante; al reanudarse, los dos hilos salen a la vez y se encuentran justo ahí.

**El arreglo es una palabra en dos sitios**, `efb_ram_copy.cpp` y `depth_peek.cpp`: `AllowProcessEvents` en vez
de `AllowSpontaneous`. Ahora la respuesta la recoge el hilo que dibuja, cuando él la pide y sin ningún cerrojo de
Dawn cogido.

Con una captura detrás de otra, en plena carrera en una Series X:

| | Sin el arreglo | Con él |
|---|---|---|
| El juego original | Se paró a la 3.ª | 70 en 38 segundos y 48 en 30, sin pararse |
| Retro Rewind | No se le vio pararse, pero lleva el mismo código | 61 en 34 segundos, sin pararse |

En una Series S, con el arreglo: 60 en 49 segundos en el juego original, entre la introducción y las carreras de
demostración, sin pararse.

## 9. Los shaders

La Wii no tiene shaders: tiene un circuito fijo que se configura con registros. Aurora traduce cada combinación
que usa el juego, y Dawn la compila para la gráfica de la consola. El paquete lleva `initial_pipeline_cache.db`,
la lista de combinaciones que Wiicompiled trae para este juego, y la primera vez la consola las prepara todas de
fondo: 1.199, de 70 a 80 segundos en una Series S. Mientras tanto bajan los FPS, y si hace falta una que aún no
está, ese dibujo se salta en vez de parar la imagen.

Lo que va preparando se queda en `LocalState\WiiCompiled\Cache`, y las veces siguientes solo tiene que cargarlo.

## 10. Lo que no está resuelto

- **Al volver de Home, el juego empieza de nuevo.** En modo desarrollador, la consola cierra la aplicación poco
  después de salir de ella. Evitarlo sería guardar y recuperar el estado entero del juego. La partida guardada no
  se pierde: solo la carrera que estabas jugando.
- **El juego original puede cerrarse la primera vez que se abre**, mientras prepara sus shaders: el registro
  termina con `E_OUTOFMEMORY`. Pasó en las dos consolas, aunque no siempre, y desde la segunda vez no volvió a pasar.
  Retro Rewind tiene el mismo código y no se le vio hacerlo.
- **No hay juego en línea** (sección 2).
