# TrinketFlip

[English](README.md)

Addon para WoW Forever (cliente 1.60, Interface 16001), hecho por [GG Forge](https://gg-forge.com/?ref=trinketflip). En inglés, español y portugués.

Una barra pequeña con tus dos abalorios: pulsa uno para usarlo y pasa el ratón para cambiarlo por otro de tus bolsas. En combate el cambio espera y se hace al terminar la pelea. Rotación opcional: cuando usas un abalorio, se pone el siguiente que esté listo.

## Uso
- Pulsa un abalorio de la barra: lo usas (o asigna una tecla en Atajos de teclado > Accesorios > TrinketFlip).
- Pasa el ratón por un abalorio (o clic derecho): los abalorios de tus bolsas. Pulsa uno para ponértelo; en combate espera (borde dorado) y se pone al salir de combate. Púlsalo otra vez para cancelar.
- Alt+clic en un abalorio de la lista: lo añade a la rotación de esa ranura (o lo quita). Cuando usas el que llevas, se pone el siguiente de la rotación que esté listo (fuera de combate). Uno con 30 s o menos cuenta como listo, el que está listo se queda hasta que lo uses, el que te pones tú se queda hasta que lo uses y se espera a que acabe el efecto del que has usado.
- Mayús+arrastrar un botón: mueve la barra.
- Icono del minimapa o `/tflip`: ventana con cómo funciona y tus rotaciones.
- `/tflip bar`, `lock`, `auto`, `hover`, `clear`, `reset`, `minimap`, `help`.

## Ligero
Unos 30 KB de Lua en la versión publicada (sin comentarios), sin `OnUpdate` ni temporizadores repetitivos: todo va por eventos del juego y, cuando hay que esperar (un abalorio que estará listo luego, un hechizo en curso), programa un único temporizador. La lista y la ventana se crean la primera vez que se abren. Nunca usa un objeto por su cuenta: usar un abalorio es siempre tu clic o tu tecla.

## Desarrollo
```
cd tools && npm ci && cd ..
node tools/check.js
node tools/test.js
```
Se publica subiendo un tag `vX.Y.Z` (ver `docs/publicar.md`). Créditos: ver `THIRD_PARTY_NOTICES.md`.
