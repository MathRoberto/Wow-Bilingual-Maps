# WoW Bilingual Maps

Hover a zone, city or continent on the **OpenMap** world map and see its name **in your client language**
with **English** right below it — so you never get lost when someone says "meet me in Ashenvale".

> **Vale Gris**
> Ashenvale

**Nothing is drawn on the map.** The tooltip only appears on hover, and everything extra is opt-in.

## Why it is safe to use next to other map addons
- No mouse-enabled frame is ever placed over the map: dragging, zooming and clicking are untouched.
- It steps aside while another addon's tooltip (Questie, HandyNotes, TomTom...) is on screen.
- It hides while you drag the map and waits a moment before showing, so sweeping the cursor does not flicker.
- Each feature has its own switch, in `/wbm` and in the OpenMap menu (On the map > WoW Bilingual Maps).

## Install
Copy the `WoWBilingualMaps` folder to `Interface/AddOns/`.

**OpenMap is recommended but not required.** With OpenMap, hover works on the whole stitched world map.
Without it the addon falls back to the standard Blizzard map (zone under the cursor on the continent view,
subzones on the zone view). The fallback is implemented but has only been tested in game with OpenMap.

## Minimap button
A button on the minimap (drag it anywhere around the minimap):
- **Left-click**: quick menu: names on/off, subzones, coordinates, level range, second language, when to show.
- **Right-click**: full settings panel.
- Hide it from the menu or the settings panel; bring it back with `/wbm minimap on`.
Also registered as a LibDataBroker launcher, so Titan Panel / ChocolateBar users get it in their bar.

## Settings
`/wbm config` (or Esc > Options > AddOns) shows the language your game runs in and lets you pick the second
language from the installed packs, when to show the tooltip, and the optional info lines.

## Commands (`/wbm`)
| Command | What it does |
|---|---|
| `mode always\|alt\|shift\|ctrl\|off` | When the tooltip shows. Hold-a-key modes = zero clutter |
| `find <name>` | Search in either language: `find ashen` -> `Vale Gris = Ashenvale` |
| `say` | Pre-fills chat with "I'm in Ashenvale (34, 48)" — press Enter to send |
| `subzones` | Toggle subzone names (The Crossroads, Refuge Pointe...) |
| `config` | Open the options panel |
| `minimap [on\|off]` | Show / hide the minimap button |
| `export` | Save the names your client shows (for building a language pack, see below) |
| `probe` | Shows what the client reports under the cursor (diagnostics for subzones) |
| `coords` / `levels` / `continent` | Optional info line: cursor coordinates, zone level range, continent |
| `lang <pack>` / `swap` | Choose the second language / put it on top |
| `scale`, `delay`, `same`, `yield` | Appearance and behaviour |
| `scan [all]` | Lists map names this client has that have no translation yet |
| `debug [live]`, `missing`, `here`, `reset` | Diagnostics |

## Included language packs (10 locales)
- **English** (`Locales/enUS.lua` + `Data/SubzonesEN.lua`): zones, cities and 1,081 subzones.
- **Português (Brasil)** (`Locales/pack_ptBR.lua`): 57 maps, 1,045 areas.
- **Deutsch (`deDE`)**, **Español (`esES` & `esMX`)**, **Français (`frFR`)**, **한국어 (`koKR`)**, **Русский (`ruRU`)**, **简体中文 (`zhCN`)**, **繁體中文 (`zhTW`)**: 57 maps and 1,368 areas each (including WoW Forever custom subzones).
- You can enable **multiple extra languages at once** from `/wbm config`, the minimap quick menu, or `/wbm lang +<locale>`.

## Add a language (contributions welcome)
Your own-language name always comes from the game itself, so a pack only has to carry the *second* language.
The easy way, no translating by hand: anyone playing in that language can generate the pack.
1. In game: `/wbm export`, then `/reload`.
2. Run `python3 tools/export_to_pack.py WoWBilingualMaps.lua` on the SavedVariables file (needs only Python 3)
   (`WTF/Account/<ACCOUNT>/SavedVariables/`). It writes `Locales/pack_<locale>.lua`.
3. Add that file to the `.toc` (before `Core.lua`) and pick it in `/wbm config`.

## Zones that are new in WoW Forever
Hyjal, Riverglades, Shen'dralas and Zephras Isle have no English subzone names yet (no public source lists their
area IDs). Anything you hover without a translation is saved in the SavedVariables file (`missingLog`) and listed
by `/wbm missing`. Send that list and it gets added.

## How it works
`OpenMapAPI` (v3+): `CursorPosition()` gives the point under the cursor, `MapAt(u,v)` gives the zone or city
there (cities inside zones are handled by OpenMap). Falls back to the Blizzard map if OpenMap is not stitched.

## Subzones
Text that is drawn *inside the map art* cannot be edited, so the addon does not touch it. Instead, hovering a subzone
shows its name in your language plus English. It asks the game which explored area is under the cursor
(`C_MapExplorationInfo.GetExploredAreaIDsAtPosition`) and for its local name (`C_Map.GetAreaInfo`); the English
name comes from `Data/SubzonesEN.lua` (by AreaTable ID). Only areas you have explored are reported by the game.

## Roadmap
Subzones for the WoW Forever-only zones (Hyjal...) · English subtitle on the zone-change banner · minimap zone tooltip · more language packs.

## Português
Passe o mouse sobre uma zona no mapa do OpenMap: o nome aparece no seu idioma e em inglês logo abaixo.
Por padrão nada fica escrito no mapa. Use `/wbm mode alt` para ver só segurando Alt e `/wbm find ashen` para achar
um lugar em qualquer idioma.

MIT License.
