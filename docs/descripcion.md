# Plantillas de descripción

Hay dos, porque las normas no son iguales:
- **CurseForge** permite la web del autor y enlaces de donación **al final** de la descripción, en tamaño moderado (Moderation Policies, oct. 2026).
- **Wago** prohíbe "any form of advertising or promotion to a brand or service" en el addon y en su página (Developer Agreement, cláusula 1(c)(7)). Allí va solo el crédito de autor, sin enlace ni llamada a visitar la web; la web va en el campo **Website** de la ficha, que es un campo propio de Wago. Si Wago confirma por escrito que se permite más, se cambia.

Sustituye el texto entre corchetes. Va en inglés (es el idioma que más se lee en las dos webs); la línea de idiomas avisa de que el addon está en español y portugués.

## CurseForge

---

A free addon for **World of Warcraft Forever**, made by [GG Forge](https://gg-forge.com/en/?ref=trinketflip).

A small bar with your two trinkets: click one to use it, hover it to swap it from your bags. In combat the swap waits and happens the moment the fight ends. Optional rotation: when you use a trinket, the next ready one goes on.

## How it works

1. Click a trinket on the bar to use it (or bind a key: Key Bindings > AddOns > TrinketFlip).
2. Hover it (or right-click) to see the trinkets in your bags and click one to put it on. In combat it waits with a gold border; click it again to cancel.
3. Alt+click trinkets in a slot's list to build its rotation. When you use the one you wear, the next ready one goes on after combat. A trinket with 30 s or less left counts as ready, a ready one stays until you use it, one you put on yourself is respected, and a used trinket's effect is waited for.

## Commands

- `/tflip`: window with how it works and your rotations.
- `/tflip bar`: show or hide the bar. `/tflip lock`: lock it (Shift+drag moves it).
- `/tflip auto`: rotation on or off. `/tflip clear`: empty the rotations.
- `/tflip hover`: open the list on mouse over or only with right-click.
- `/tflip reset`: bar back to the center. `/tflip minimap`: minimap icon.

## Lightweight

About 30 KB of Lua, no OnUpdate and no repeating timers: everything runs on game events. The list and the window are created the first time you open them. It never uses an item by itself: using a trinket is always your click or your key. English, Spanish and Portuguese.

## More from GG Forge

More free addons for WoW Forever: **[all GG Forge addons on CurseForge](https://www.curseforge.com/members/gg_forge/projects)**.

Source code: https://github.com/GG-Forge-Dev/trinket-flip

---

## Wago

---

A free addon for **World of Warcraft Forever**, by GG Forge.

[Mismo texto que en CurseForge desde "Una o dos frases" hasta "Lightweight", incluido.]

Source code: https://github.com/GG-Forge-Dev/trinket-flip

---

Campo **Website** de la ficha: `https://gg-forge.com/en/?ref=trinketflip`
