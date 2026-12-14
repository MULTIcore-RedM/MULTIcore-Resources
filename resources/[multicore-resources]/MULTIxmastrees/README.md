# MULTIxmastrees

Christmas trees with a daily gift for MULTIcore. GPL v3.

**Credit:** MULTIxmastrees is **phils-xmastrees by Phil**, renamed and fitted to MULTIcore with Phil's permission. Thank you, Phil.
MULTIcore was founded and created by RINGO (RINGOscripting).

- **Christmas trees in town:** Valentine, Saint Denis, Rhodes, Blackwater, Strawberry and Armadillo (add more in `config.lua`). Each player's game places the tree when they come near and takes it away again when they leave; nothing is networked.
- **A gift a day:** hold **Left Alt** (MULTItarget) on a tree and pick **Claim daily gift**. Every character gets one gift per real day, picked at random from `Config.Rewards` (cash or items). The day is kept in the character's metadata.
- **The reveal:** a present drops in, pops open with a soft chime and shows what you got, in MULTIcore's look with a little snow. The chime is made by the page itself, so there is no sound file. The page never takes your mouse or keyboard.
- **Only in season:** by default from December 1 to January 6. Outside the season there are no trees and the server gives no gifts.
- **Safe claims:** the server checks the season, that you stand at a tree and that you have not had today's gift. The day is only used up when the gift was really given, so a full satchel does not cost you the gift.
- In 32 languages.

## Setup
1. Put `MULTIxmastrees` in `resources/[multicore]`.
2. In `server.cfg`, after MULTItarget and MULTIcore: `ensure MULTIxmastrees`.
3. No SQL and no new items: the rewards are items MULTIcore already has. An item in `Config.Rewards` that is not in MULTIcore's `shared/items.lua` is left out, with one warning in the console when the script starts.
4. Optional: `setr multicore_locale de` picks the language for all MULTI scripts.
5. Optional, for the preview command: `add_ace group.admin multixmastrees.admin allow` (the `admin` ace works too).

## Commands
| Command | What it does |
|---|---|
| `/gifttest` | admins: plays the reveal with one of the item rewards; nothing is given (name set by `Config.TestCommand`) |
| `/gifttest money` | admins: the same with the cash reward |

## Config
Everything is in `config.lua`, one comment per option:

| Setting | Purpose |
|---|---|
| `Config.Locale` | language for this script only |
| `Config.Debug` | prints season, spawn and claim checks |
| `Config.TreeModel` | the tree prop (`mp006_p_xmastree01x`) |
| `Config.Trees` | where the trees stand (x, y, z, heading) |
| `Config.SpawnDistance` | how near you must come before a tree is placed |
| `Config.TargetRadius` | how close you must be to claim (the server allows 3 more) |
| `Config.Season` | `{ From = '12-01', Until = '01-06' }`, month-day, may run over New Year; `false` = all year |
| `Config.OffsetHours` | hours added to UTC for "today" and for the season |
| `Config.MetaKey` | metadata field that keeps the day of the last gift |
| `Config.Rewards` | the gifts: `type` (`money` or `item`), `name` (items), `amount`, optional `weight` and `label` |
| `Config.NotifyDuration` | how long messages stay on screen |
| `Config.GiftAnimation` | the reveal on or off, how long it shows, the chime on or off |
| `Config.AdminAce` | ace that may use the preview |
| `Config.TestCommand` | name of the preview command; `false` = no command |

Change the look in `html/custom.css` (the present's colours are CSS variables there).

## Credits
- **Phil**: the original phils-xmastrees (the trees, the daily gift, the present reveal and its chime).
- **RINGO (RINGOscripting)**: founder of MULTIcore; the MULTIcore version.

## Licence
GPL-3.0-or-later. See `LICENSE`.
