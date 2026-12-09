# Credits for MULTItravel

MULTItravel is GPL v3, part of MULTIcore by RINGO (RINGOscripting). It is written for MULTIcore and uses no code
from other authors. No VORP code, no RSG resource code and no code from any paid travel script is used.

## MULTIcore
- The ticket screen, agents, prompts / targets, blips, money handling, rate limit and distance checks follow
  MULTIstores (MULTIcore, GPL v3).
- Interaction through `@MULTIcore/lib/interact.lua`, words through `@MULTIcore/shared/i18n.lua`, in-game settings
  through `@MULTIcore/lib/settings.lua`, the look through MULTIcore's `html/theme`.

## Game data
- Coach and boat model names: `stagecoach001x`, `stagecoach002x`, `coach2` and `keelboat` are the ones MULTIwagons
  and MULTIcore's `shared/vehicles.lua` list; `boatsteam02x` is the steamboat RINGOboats sells.
- Natives (`TASK_START_SCENARIO_IN_PLACE_HASH`, `_SET_BLIP_NAME`, `_SET_RANDOM_OUTFIT_VARIATION`) as MULTIstores uses
  them; `TASK_VEHICLE_DRIVE_TO_COORD` (0xE2A2AA2F659D77A7) as RINGO's earlier coach scripts use it.
- Blip names and hashes are not in the local game-data files and are marked UNVERIFIED in the config.
