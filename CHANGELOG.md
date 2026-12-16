# Changelog
## 1.0.0
- Added 8 new complete language packs generated from WoW Forever clients (57 maps + 1,368 areas each, including custom WoW Forever subzones): **Deutsch (`deDE`)**, **Español (`esES` & `esMX`)**, **Français (`frFR`)**, **한국어 (`koKR`)**, **Русский (`ruRU`)**, **简体中文 (`zhCN`)**, and **繁體中文 (`zhTW`)** — joining **English (`enUS`)** and **Português (`ptBR`)**.
- Multi-language tooltip support: select one or multiple extra languages simultaneously in `/wbm config`, in the minimap quick menu, or via `/wbm lang +<locale>`.
- Optional language tags (`[EN]`, `[ES]`, `[FR]`, etc.) automatically appear when multiple extra languages are active (toggleable via `/wbm tags` or `/wbm config`).
- Automatic migration of existing `0.9.x` SavedVariables (`secondary` -> `secondaryLangs`).

## 0.9.3
- Fix: the SavedVariables file is `WoWBilingualMaps.lua` (the addon name); texts and the export tool pointed at a wrong file name.

## 0.9.2
- `/wbm export` keeps one export per game language, so switching the client language and exporting again no longer overwrites the previous one. `tools/export_to_pack.py` writes a pack for each.

## 0.9.1
- Language pack **Português (Brasil)** (57 maps, 1045 areas) generated from a real pt-BR WoW Forever client, usable as a second language.
- `/wbm export` also lists areas the client knows that the English table lacks (new Forever zones).
- `tools/export_to_pack.py` rewritten: reads real SavedVariables files (positional lists), no dependencies.
- pt-BR name safety net rebuilt from real client data.

## 0.9.0
- Minimap button (draggable) with a quick menu on left-click and the settings panel on right-click.
- LibDataBroker launcher when LDB is installed. `/wbm minimap [on|off]`.

## 0.8.0
- Options panel (`/wbm config`): shows the game language, choose the second language, mode, optional lines, scale.
- Language packs now cover subzones too; `/wbm export` + `tools/export_to_pack.py` build a pack from any client.
- Untranslated names are saved to SavedVariables (`missingLog`) so new-zone data can be collected.
- Works without OpenMap: Blizzard map fallback now supports subzones on the zone view.
- `/wbm say` always uses the English name. Author: Maromushi.

## 0.7.1
- Mouse-focus check is now on by default (tooltip hides when another window is over the map); existing settings are migrated.
- The "loaded" chat message is delayed so it shows after login.

## 0.7.0
- Subzone names on hover (e.g. A Encruzilhada / The Crossroads), 1081 English area names by AreaTable ID.
- `/wbm subzones` switch + OpenMap menu entry, `/wbm probe` diagnostics.

## 0.6.2
- FIX: 0.6.1 did not load in game. `/wbm scan` used `goto`, which does not exist in WoW's Lua 5.1, so Core.lua failed to compile. Removed. All files are now checked under Lua 5.1.

## 0.6.1
- Added the WoW Forever-only maps: Mount Hyjal, Shen'dralas, Riverglades, Darkspear Islands, Zephras Isle and the three battlegrounds.
- All other uiMapIDs verified against the Forever map list (Kalimdor 23 maps, Eastern Kingdoms 26 maps).
- `/wbm scan` now also walks the world map (Azeroth).

## 0.6.0
- Interface 16001 (WoW Forever); loads after OpenMap.
- Hover-only tooltip via OpenMapAPI CursorPosition/MapAt. No permanent labels.
- Modes (hover / Alt / Shift / Ctrl / off), dwell delay, yields to other tooltips, hides while dragging.
- Optional coordinates, level range, continent. `/wbm find`, `/wbm say`, `/wbm scan`.
- Language packs (second language) + name fallback; OpenMap menu switches.
