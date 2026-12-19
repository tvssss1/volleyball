# Volleyball for Dota 2

This repository contains the editable Hammer map, the volleyball net model and materials, and the compiled addon with its Lua scripts.

## Install

Close the running map and back up any existing volleyball addon before copying files. Use the Dota 2 installation folder as the base for both destinations.

| Repository folder | Destination under `dota 2 beta` |
| --- | --- |
| `content/` | `content/dota_addons/volleyball/` |
| `game/` | `game/dota_addons/volleyball/` |

Copy the contents of each folder directly into its destination. Open the `volleyball` addon in Dota 2 Workshop Tools. To test the compiled map, run `dota_launch_custom_game volleyball volleyball` in the tools console.

## Edit

- Open `content/maps/volleyball.vmap` in Hammer and rebuild the map after changes. The compiled package is `game/maps/volleyball.vpk`.
- Edit `CAMERA_DISTANCE` and `HERO_SCALE_FACTOR` in `game/scripts/vscripts/addon_game_mode.lua` to adjust the player view.
- The map measures 48 × 32 tiles. The court measures 32 × 16 tiles. Each tile spans 256 Hammer units.
- Keep the `Court | collision` mesh assigned to `materials/tools/dota_nav_walkable.vmat` so heroes can move across the bridge.
