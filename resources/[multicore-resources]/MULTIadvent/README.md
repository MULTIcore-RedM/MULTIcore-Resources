# MULTIadvent

An advent calendar for MULTIcore. GPL v3.

**Credit:** MULTIadvent is **phils-advent by Phil**, renamed and fitted to MULTIcore with Phil's permission. Thank you, Phil.
MULTIcore was founded and created by RINGO (RINGOscripting).

- **One door a day.** From 1 to 25 December, use the **Advent Calendar** item (`adventcalendar`) to open the board. Today's door glows; click it to open it and get today's gift.
- **The reveal.** The door swings open, a gift pops out with sparkles and lights, and the gift is counted up, with sleigh bells and a Jingle Bells motif made in the page (no sound file).
- **Fair and safe.** The server alone decides which day it is. Each door can be opened once per character per year; a double click can never pay twice. If the gift does not fit in the satchel, the door stays shut so you can try again after making room.
- **A new calendar every year.** Opened doors are kept per year, so next December every door is shut again.
- Drawn in MULTIcore's black and white look, in 32 languages. Change the look in `html/custom.css`.

## Setup
1. Put `MULTIadvent` in `resources/[multicore]`.
2. In `server.cfg`, after MULTIcore and MULTIinventory: `ensure MULTIadvent`.
3. The table `multiadvent_opened` is made by itself on the first start (a copy is in `sql/multiadvent.sql`).
4. The **adventcalendar** item comes with this script: it is added to MULTIcore's items when the script starts (nothing to add by hand), and its picture `adventcalendar.png` is in MULTIimages. Hand it out however you like (a shop, an admin, a starter item).
5. Pick the gifts in `Config.Rewards`. On start, the console prints one warning line for every gift item that is not in MULTIcore's `shared/items.lua`.
6. Optional: `setr multicore_locale de` picks the language for all MULTI scripts.

## Which day it is
- The server's clock in UTC plus `Config.OffsetHours` (like MULTIweather's `RealOffsetHours`). Set it to your community's time zone so the doors change at your midnight.
- 1 to 25 December: that day's door. 26 to 31 December: the board still opens, but the calendar is over.
- Other months: the calendar cannot be used, unless `Config.AlwaysAvailable = true`. Then today's door is the day of the month, capped at 25. Doors opened outside December count for that year's calendar too, so this is meant for testing or for servers that run the calendar all year.

## Commands
| Command | What it does |
|---|---|
| `/adventtest [day]` | admins: plays the reveal of that day's gift (default today, else 13). Nothing is given or saved. |
| `/adventmenu` | admins: shows the board with sample doors (door 13 is today's). Nothing is given or saved. |

Admins are players with the `admin` ace (MULTIcore's server.cfg gives it to `group.admin`) or `add_ace group.admin multiadvent.admin allow`. The check is made on the server. Turn both commands off with `Config.TestCommands = false`.

## Config
Everything is in `config.lua`, one comment per option:

| Setting | Purpose |
|---|---|
| `Config.Locale` | language for this script only |
| `Config.Debug` | prints claims and SQL checks to the server console |
| `Config.Item` | the usable item that opens the calendar |
| `Config.OffsetHours` | hours added to UTC for "today" |
| `Config.AlwaysAvailable` | also usable outside December (day capped at 25) |
| `Config.CustomMenu` | `true` = the calendar board, `false` = a plain ox_lib list menu |
| `Config.AdventAnimation` | `enabled` (the reveal, else a notification), `duration` (ms), `sound` |
| `Config.TestCommands` | registers `/adventtest` and `/adventmenu` |
| `Config.AdminAce` | ace that may use the test commands |
| `Config.Rewards` | the gift for each day 1 to 25: `{ type = 'money', amount = 50 }` or `{ type = 'item', name = 'bread', count = 2 }` |

## Credits
- **Phil**: the original phils-advent (the calendar board with its 25 doors, the door reveal with lights, snow, sparkles and the gift, the synthesised sleigh bells and Jingle Bells, the rewards).
- **RINGO (RINGOscripting)**: founder of MULTIcore; the MULTIcore version.

## Licence
GPL-3.0-or-later. See `LICENSE`.
