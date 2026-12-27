# Aviso

*(English: [NOTICE.md](NOTICE.md))*

## Sin afiliación

Esto es un proyecto de aficionado, no oficial y sin ánimo de lucro. **No está afiliado a Nintendo ni
a Microsoft**, ni cuenta con su respaldo o aprobación, ni lo está con el equipo de Retro Rewind, ni
con el autor de Wiicompiled, ni con el de [Aurora](https://github.com/encounter/aurora). *Mario Kart
Wii*, *Xbox* y todos los nombres y marcas relacionados son de sus respectivos propietarios, y aquí
se usan solo para decir con qué funciona esto.

Aquí no se vende nada, y nada de esto está monetizado.

## Qué no distribuye este repositorio

Ni imagen del disco. Ni datos del juego o del mod: ni `Code.pul`, ni pistas, ni menús, ni `.szs`. Ni
ejecutable compilado. Ni `.msix`. Ni partidas. Ni mosaicos del paquete (`package/Assets/` está
vacía, y [`docs/ASSETS.es.md`](docs/ASSETS.es.md) te pide los tuyos).

**Ni ninguna de las bibliotecas de UWP**: Dawn, SDL3, `nod`, `libuwp`, `dxcompiler`, libpng y zlib son
binarios de otros. La guía dice de dónde salen.

**Aquí no hay capturas de pantalla.** Una captura de esto funcionando sería casi toda arte de
Nintendo.

## Qué contiene de trabajo de otros, y con qué permiso

`tools/parchar_uwp.py` cita las líneas que cambia. Se contó antes de publicar: **37 parches en 17 archivos.**

| Árbol | Parches | Su licencia | Por qué se puede |
|---|---|---|---|
| El `runtime/` de Wiicompiled | **26**, en 10 archivos | **GPL-3.0** | La GPL concede el derecho a modificar y redistribuir, siempre que la obra derivada lleve la misma licencia. Este repositorio es **GPL-3.0** |
| Crypto++, dentro de ese mismo `runtime/` | **2**, en 1 archivo | **Boost Software License 1.0**, y dominio público archivo por archivo | Permite versiones modificadas y es compatible con la GPL-3.0 |
| [Aurora](https://github.com/encounter/aurora) | **9**, en 6 archivos | **MIT**, © 2022 Luke Street | La MIT permite versiones modificadas y es compatible con la GPL-3.0. Su aviso de copyright está abajo |

`src/uwp_main.cpp` sigue el esquema de la entrada UWP de Dusklight, de SternXD. Las herramientas de `tools/` y
la semilla de `src/semilla.cpp` son propias.

### La licencia de Aurora

Se deja en inglés, que es el texto que vale:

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

## Correcciones a lo publicado antes

Hasta la versión 1.0.2, este repositorio tenía dos errores sobre el trabajo de otros:

- **Decía que Wiicompiled no tenía licencia.** Es GPL-3.0, y ya lo era. Por eso sus cambios solo estaban
  descritos; ahora están aquí, con esa misma licencia, y este repositorio pasa de MIT a GPL-3.0.
- **Publicaba `patches/aurora-uwp.patch` sin decir de quién era.** Es obra de **SternXD**, con **Daniel
  Worley**: el commit «UWP: Add UWP support» de
  [XboxEmulationHub/aurora](https://github.com/XboxEmulationHub/aurora), con licencia MIT. El juego nunca lo
  llevó, y ni siquiera se podía aplicar a la Aurora de Wiicompiled 0.2.31. Se ha quitado.

## Retirada y contacto

Si tienes derechos sobre este material y quieres que algo de aquí se quite o se cambie, escribe a
**jajdpmail@gmail.com** diciendo a qué te opones y en calidad de qué escribes.

Las peticiones de quien tiene los derechos se atienden: se quita la parte en disputa, o se retira el
repositorio, sin discutir, y recibirás una respuesta confirmándolo. No hace falta ningún aviso ni
proceso legal más allá de ese correo.
