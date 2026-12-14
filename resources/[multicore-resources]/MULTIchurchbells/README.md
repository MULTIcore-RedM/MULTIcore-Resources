# MULTIchurchbells

Church bells for MULTIcore. GPL v3.

**Credit:** MULTIchurchbells is **phils-churchbells by Phil**, renamed and fitted to MULTIcore with Phil's permission. Thank you, Phil.
MULTIcore was founded and created by RINGO (RINGOscripting).

- **Ring a bell.** Stand at a bell and hold the prompt (**Ring Valentine Church**). It rings in a loop until someone stops it the same way (**Stop Valentine Church**).
- **Heard by everyone nearby.** The bell is loud at the church and fades out at its radius. Walk away and it goes quiet, come back and it is still ringing. Players who join while a bell rings hear it too.
- **Cooldown:** after a bell is stopped, players must wait `Config.CooldownSeconds` before starting it again. Stopping is always allowed. The server checks that you stand at the bell.
- **Nearby players are told** when a bell starts or stops (`Config.Announce`).
- Optional `/ringbell` (nearest bell), a MULTItarget option at each bell, and an admin command. In 32 languages.
- No xsound or interact-sound needed: the script plays the bell with its own page.

## Setup
1. Put `MULTIchurchbells` in `resources/[multicore-resources]`.
2. In `server.cfg`, after MULTIcore: `ensure MULTIchurchbells`.
3. Add your bells to `Config.Bells` in `config.lua` (Valentine church is there already).
4. Optional: `setr multicore_locale de` picks the language for all MULTI scripts.

## Commands
| Command | What it does |
|---|---|
| `/ringbell` | rings or stops the nearest bell within `Config.CommandRange` (name set by `Config.Command`) |
| `/ringbelladmin <number or name>` | admins and the console: rings or stops any bell, no cooldown (name set by `Config.AdminCommand`) |

Admins: the `admin` ace (MULTIcore's server.cfg gives it to `group.admin`) or `add_ace group.admin multichurchbells.admin allow`.

## Config
Everything is in `config.lua`, one comment per option:

| Setting | Purpose |
|---|---|
| `Config.Locale` | language for this script only |
| `Config.Sound.volume`, `Config.Sound.distance` | loudness at the bell and how far it is heard (a bell can set its own `volume` and `radius`) |
| `Config.Sound.falloff` | `'linear'` or `'squared'` fade with distance |
| `Config.Sound.updateInterval` | ms between distance checks |
| `Config.Sound.oneShotSeconds` | how long a single ring follows your distance |
| `Config.CooldownSeconds` | wait after a stop before the bell can start again |
| `Config.Bells` | the bells: `name`, `coords`, optional `radius`, `volume`, `prompt`, `stopPrompt`, `interactDistance` |
| `Config.Announce`, `Config.AnnounceRange` | tell players within radius x range when a bell starts or stops |
| `Config.UsePrompts`, `Config.PromptDistance`, `Config.PromptHold`, `Config.PromptControl` | the native prompt |
| `Config.UseTarget`, `Config.TargetIcon`, `Config.TargetDistance` | the MULTItarget option |
| `Config.EnableCommand`, `Config.Command`, `Config.CommandRange` | `/ringbell` |
| `Config.EnableAdminCommand`, `Config.AdminCommand`, `Config.AdminAce` | `/ringbelladmin` |

## Exports
A bell is its number in `Config.Bells` or its name.

Server:
```lua
exports.MULTIchurchbells:StartBell(1)                  -- start the loop
exports.MULTIchurchbells:StopBell('Valentine Church')  -- stop it
exports.MULTIchurchbells:ToggleBell(1)                 -- start or stop, no cooldown
exports.MULTIchurchbells:IsBellRinging(1)              -- true / false
exports.MULTIchurchbells:RingBell(1)                   -- one ring, no loop
exports.MULTIchurchbells:RingNearest(coords)           -- one ring of the nearest bell within Config.CommandRange of coords
```

Client:
```lua
exports.MULTIchurchbells:RingNearest()                 -- rings or stops the bell you stand at (like /ringbell)
```

Which bells ring is in `GlobalState.MULTIchurchbells` (`{ ['1'] = true }`).

## Credits
- **Phil**: the original phils-churchbells (looping bells, prompts, cooldowns, commands, exports and the bell sound).
- **RINGO (RINGOscripting)**: founder of MULTIcore; the MULTIcore version.

## Licence
GPL-3.0-or-later. See `LICENSE`.
