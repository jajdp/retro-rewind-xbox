# Los mosaicos del paquete

*(English: [ASSETS.md](ASSETS.md))*

`package/Assets/` está **vacía a propósito**. Los mosaicos del paquete real se hicieron con el propio
material artístico del juego, que es de Nintendo: ver [`../NOTICE.es.md`](../NOTICE.es.md). Los pones tú.

## El camino corto: cuatro imágenes

Haz estas cuatro imágenes PNG, ponlas en una carpeta tuya y deja que el guion saque de ellas las trece. Para
probar valen colores lisos.

| Archivo | Medida | Dónde se ve |
|---|---|---|
| `xbox-sq1.png` | 150 × 150 | El cuadrado pequeño |
| `xbox-sq2.png` | 300 × 300 | El mosaico de **Mis juegos y aplicaciones** |
| `xbox-ss1.png` | 620 × 300 | El mosaico ancho |
| `xbox-ss2.png` | 1240 × 600 | La pantalla de carga |

Si alguna viene con otra medida, se recorta por el centro y se escala.

> **Dónde se escribe:** en **PowerShell 7** —pulsa la tecla **Windows**, escribe `pwsh` y pulsa
> **Enter**—, en una ventana **normal**: no hace falta «ejecutar como administrador», desde la carpeta
> de este repositorio.

```powershell
py -3 -m pip install pillow
py -3 tools\generar_assets.py D:\mis-imagenes
```

`D:\mis-imagenes` es la carpeta con las cuatro. Termina diciendo `13 mosaicos`, y los deja en
`package\Assets\`.

## El camino largo: las trece

`empaquetar_uwp.py` se detiene si falta alguna de estas, y dice cuál.

| Archivo | Medida |
|---|---|
| `Square150x150Logo.png` | 300 × 300 |
| `Square150x150Logo.scale-200.png` | 300 × 300 |
| `Square44x44Logo.png` | 88 × 88 |
| `Square44x44Logo.scale-200.png` | 88 × 88 |
| `Square44x44Logo.targetsize-24_altform-unplated.png` | 24 × 24 |
| `Wide310x150Logo.png` | 620 × 300 |
| `Wide310x150Logo.scale-200.png` | 620 × 300 |
| `SplashScreen.png` | 1240 × 600 |
| `SplashScreen.scale-200.png` | 1240 × 600 |
| `StoreLogo.png` | 50 × 50 |
| `StoreLogo.scale-200.png` | 100 × 100 |
| `LockScreenLogo.png` | 48 × 48 |
| `LockScreenLogo.scale-200.png` | 48 × 48 |

Las variantes `.scale-200` llevan la misma medida que la básica a propósito: el manifiesto pide las imágenes
por su nombre y la consola elige la escala que quiere, así que lo sencillo, y lo que funciona, es poner las dos
en grande.

Que el arte que hagas sea tuyo: las capturas, los logotipos y los dibujos de los personajes del
juego son de sus dueños, y un paquete que los lleve es un paquete que no puedes compartir.
