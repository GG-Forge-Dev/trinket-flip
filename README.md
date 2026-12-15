# TrinketFlip

[Español](README.es.md)

Addon for WoW Forever (client 1.60, Interface 16001), made by [GG Forge](https://gg-forge.com/en/?ref=trinketflip). In English, Spanish and Portuguese.

A small bar with your two trinkets: click one to use it, hover it to swap it from your bags. In combat the swap waits and happens when the fight ends. Optional rotation: when you use a trinket, the next ready one goes on.

## Usage
- Click a trinket on the bar: use it (or bind a key in Key Bindings > AddOns > TrinketFlip).
- Hover a trinket (or right-click it): the trinkets in your bags. Click one to put it on; in combat it waits (gold border) and goes on when combat ends. Click it again to cancel.
- Alt+click a trinket in the list: add it to (or remove it from) that slot's rotation. When you use the trinket you wear, the next ready one in the rotation goes on (out of combat). A trinket with 30 s or less left counts as ready, a ready trinket stays until you use it, a trinket you put on yourself stays until you use it, and a used trinket's effect is waited for.
- Shift+drag a button: move the bar.
- Minimap icon or `/tflip`: window with how it works and your rotations.
- `/tflip bar`, `lock`, `auto`, `hover`, `clear`, `reset`, `minimap`, `help`.

## Lightweight
About 30 KB of Lua once published (comments stripped), no `OnUpdate` and no repeating timers: everything runs on game events, and when it has to wait (a trinket that will be ready later, a spell being cast) it sets a single one-off timer. The list and the window are created the first time you open them. It never uses an item by itself: using a trinket is always your click or your key.

## Development
```
cd tools && npm ci && cd ..
node tools/check.js
node tools/test.js
```
Releases are published to CurseForge and Wago by pushing a `vX.Y.Z` tag (see `docs/publicar.md`). Credits: see `THIRD_PARTY_NOTICES.md`.
