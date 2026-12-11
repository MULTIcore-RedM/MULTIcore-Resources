# MULTInpcs

Put any NPC anywhere on your MULTIcore server: write the model name and the coordinates in `config.lua`, restart, done.
MULTIcore was founded and created by RINGO (RINGOscripting).

- **Any model:** townsfolk, shopkeepers, lawmen, story characters, even animals. Use the game's model name (skin name).
- **Standing still, or doing something:** each NPC can play a scenario (smoking, leaning, sitting ...) or a looping animation.
- **Light on the server:** an NPC only exists for a player who is near it (`Config.SpawnDistance`), and goes away when they leave.
  The NPCs are made on each player's own game, so nothing has to be synced.
- **Safe by default:** frozen in place, cannot be hurt, does not react to players or shots. Each NPC can change that.
- **Easy coordinates:** stand where the NPC should be and type `/npccoords`. A ready line appears in the F8 console.
- **Try a model first:** `/npctest A_M_M_ValFarmer_01` shows that model in front of you for 30 seconds (only you see it).
- 32 languages (MULTIcore's language setting).

## Setup
1. Put `MULTInpcs` in `resources/[multicore-resources]`.
2. `server.cfg`, after MULTIcore: `ensure MULTInpcs`.
3. Add your NPCs to `Config.Npcs` in `config.lua` and restart the server.

## Adding an NPC
One line per NPC. Only `model` and `coords` are needed:

```lua
Config.Npcs = {
    { model = 'A_M_M_ValFarmer_01', coords = vector4(-283.6, 801.4, 119.39, 190.0) },
    { model = 'U_M_M_NbxGeneralStoreOwner_01', coords = vector4(-324.32, 803.6, 117.88, 280.0), scenario = 'WORLD_HUMAN_SMOKE' },
}
```

| Field | Needed | What it does |
|---|---|---|
| `model` | yes | The ped model name, e.g. `'A_M_M_ValFarmer_01'`. A wrong name prints a red line in the F8 console. |
| `coords` | yes | `vector4(x, y, z, heading)`. Get it with `/npccoords`. With `Config.SnapToGround` the NPC is put on the ground, so z does not have to be exact. |
| `outfit` | no | The model's outfit number (0, 1, 2 ...). Without it, the model wears a random outfit of its own. |
| `scenario` | no | A scenario name, e.g. `'WORLD_HUMAN_SMOKE'`, `'WORLD_HUMAN_LEAN_WALL_LEFT'`. |
| `anim` | no | A looping animation: `{ dict = '...', name = '...' }`. Used when there is no scenario. |
| `frozen` | no | `false` lets the NPC move (default `true`). |
| `invincible` | no | `false` lets the NPC be hurt (default `true`). |
| `ignore` | no | `false` lets the NPC react to players and shots (default `true`). |

## Config
| Setting | Default | What it does |
|---|---|---|
| `Locale` | `''` | `''` uses MULTIcore's language, or set one, e.g. `'de'` |
| `SpawnDistance` | `80.0` | An NPC appears when a player is this close |
| `CheckEveryMs` | `1000` | How often distances are checked |
| `SnapToGround` | `true` | Puts each NPC on the ground under its coords |
| `CoordsCommand` | `'npccoords'` | The coordinates command (`''` turns it off) |
| `TestCommand` | `'npctest'` | The model preview command (`''` turns it off) |
| `TestSeconds` | `30` | How long the preview stays |
| `Defaults` | frozen, invincible, ignore | Defaults for every NPC |

## For other scripts (client side)
```lua
exports.MULTInpcs:AddNpc('my_guard', { model = 'S_M_M_ValDeputy_01', coords = vector4(x, y, z, h), scenario = 'WORLD_HUMAN_GUARD_LANTERN' })
exports.MULTInpcs:RemoveNpc('my_guard')
local ped = exports.MULTInpcs:GetNpc('my_guard')   -- the ped while a player is near, else nil
```

## Licence
GPL v3 (see LICENSE).
