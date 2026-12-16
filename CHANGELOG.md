# Changelog

## 0.1.1
- Fix: swapping a trinket gave a Lua error ("attempt to call a nil value") and did nothing. The WoW Forever client has no global EquipItemByName; TrinketFlip now uses C_Item.EquipItemByName.
- The list's cooldowns use C_Item.GetItemCooldown, the same call as the rotation.

## 0.1.0
- First version: trinket bar (click to use), swap list from your bags, combat swap queue and per-slot rotation.
