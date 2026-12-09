# MULTItravel

Travel for MULTIcore servers. Two things only:

1. **Stagecoach**: paid coach rides between nine towns. A real stagecoach with an NPC driver drives you there on the
   roads. You may skip the ride with a key (the screen fades, you arrive, same price).
2. **Ferry**: one line, Blackwater - Rhodes - Saint Denis and back, on a timetable the server keeps. It lies at
   Rhodes for 5 minutes on each pass.

Part of MULTIcore, GPL v3 (see `CREDITS.md`).

## Setup
1. `server.cfg`, after MULTIcore, MULTIinventory and MULTItarget:
   ```
   ensure MULTItravel
   ```
2. No database tables. Tickets and trips live in the server's memory: they are gone after a restart, and a
   player's ticket is gone when the player leaves.
3. Check the coordinates in game (see **Coordinates to check** below).

## Stagecoach
Coach stops: Valentine, Rhodes, Saint Denis, Blackwater, Strawberry, Annesburg, Van Horn, Armadillo, Tumbleweed.
Each stop has a ticket agent (an NPC) and a blip.

- Walk up to the agent and hold Left Alt (MULTItarget): pick **Buy a coach ticket**. Without MULTItarget a hold-**J**
  prompt shows instead (`Config.Interact = 'auto'`, `'target'` or `'prompt'`).
- The screen lists every other stop with the distance, about how long the ride takes, and the fare. Up / Down
  pick a town, Enter buys, Esc closes. Walking away closes the screen.
- Fare: `BasePrice + PricePerKm x straight-line km` (defaults $0.50 + $1.00 per km; Valentine - Saint Denis is about
  $4.08), or a fixed price per route in `Config.Coach.Routes`. Everything is multiplied by `Config.PriceMultiplier`.
- After buying, the coach is made at the stop and you are put in a passenger seat. It waits
  `Config.Coach.BoardSeconds` (15 s), then the driver drives to the town (`TASK_VEHICLE_DRIVE_TO_COORD`).
- **Sharing**: a player who buys the same ride while the coach still waits gets a seat on that coach
  (`Config.Coach.ShareRides`, up to the number of `Config.Coach.Seats`, 4). Each player pays for his own ticket.
- **Skip**: on the coach, press **J** (`Config.Coach.SkipKey`): the screen fades and you stand at the town's agent.
  No refund, no extra charge. Off with `Config.Coach.AllowSkip = false`.
- **Fallbacks**: when the coach makes no progress for `StuckSeconds` (25 s) the driver is told again once
  (`StuckRetries`); after that, and when the coach is wrecked or the driver is dead, everyone on it is faded to the
  town. The server also ends any ride that takes more than `MaxRideFactor` (3) times the expected time.
- Getting off the coach for more than `LeaveGraceSeconds` (15 s) ends your ride (the ticket is used).
- The coach is removed `DespawnSeconds` (20 s) after it arrives.

Who drives: the game of the first rider makes the coach and the driver (networked) and gives the driving orders.
When that player skips or leaves, the next rider's game takes over. The server keeps the trip and removes the coach.

## Ferry
Docks: Blackwater (Flat Iron Lake), Rhodes (a river landing on the Lannahechee River, west of Rhodes) and Saint Denis
(the docks). Each dock has an agent and a blip.

- **Timetable** (the server is the clock; it starts when MULTItravel starts): the ferry lies at Blackwater for
  `BoardSeconds` (120 s), travels to Rhodes (`TravelSeconds`, 240 s), lies at Rhodes for `StopSeconds` (300 s),
  travels to Saint Denis (240 s), lies there 120 s, and comes back the same way. One round takes 30 minutes with the
  defaults.
- **Dock screen**: where the ferry is now and when it leaves or arrives, the next departures from this dock, the
  fares to the other docks with the next ferry, and your ticket. Times count down live.
- **Tickets**: one ticket per player, to any other dock on the line, `PricePerLeg` per leg ($1.00; Blackwater - Saint
  Denis is $2.00). A ticket not yet used can be handed back at any dock agent for the full price (`RefundTicket`).
- **Boarding**: be within `BoardDistance` (25 m) of the landing when the ferry leaves. Ticket holders are warned
  60 and 30 seconds before. A missed ferry keeps the ticket good for the next one (`KeepMissedTicket`; false =
  the ticket is lost).
- **The ride**: the screen fades to a "Travelling to ..." card with a progress bar. At the next dock you stand on
  the landing again. The ride never depends on a boat finding its way on the water.
- **Rhodes**: a ticket to Rhodes puts you ashore. With a ticket through to Saint Denis (or Blackwater) you are put
  on the landing too, with "Ferry to Saint Denis leaves in 5:00": stretch your legs, and be back at the landing
  before it leaves, or you miss it.
- **Countdown**: within `CountdownDistance` (60 m) of a dock a line at the top of the screen shows
  "Ferry to Saint Denis leaves in 4:59" while it lies there, else when the next ferry leaves.
- **Boat for looks**: while the ferry lies at a dock, a small steamboat (`boatsteam02x`, else `keelboat`) is put on
  the water at the dock's `boat` spot for players near it. It is only for looks (`Config.Ferry.Boat`).

## Rules (all checked on the server)
- The stop or dock must exist and the player must stand at its agent (`Config.MaxUseDistance`, OneSync).
- Money (`Config.Currency`, cents allowed) is taken through MULTIcore like MULTIstores; cash is MULTIinventory's
  money item.
- No coach ticket within `CooldownSeconds` (30 s) of the last one; no ticket while riding a coach or the ferry.
- One ferry ticket at a time; who boards and where riders get off is decided by the server's timetable.
- `Config.RateLimit` (8 calls in 3 s per player) guards every ticket call.

## Coordinates to check
None of the stop and dock spots were checked in game; each is marked `-- UNVERIFIED` in the config:
- `config/coach.lua`: every stop's `agent` and `spawn`. Valentine, Rhodes, Saint Denis, Blackwater and Strawberry are
  at the railway stations. Annesburg, Van Horn, Armadillo and Tumbleweed are best guesses near the general stores:
  check those first. The `spawn` must be on a road, facing the way out of town.
- `config/ferry.lua`: every dock's `agent`, `landing` and `boat`. The Saint Denis dock is a best guess on the docks
  next to the moored riverboat. The `boat` spots must be on open water.
- `config.lua`: `Config.Blips.Style`; `config/coach.lua` `Blip`; `config/ferry.lua` `Blip` (blip names and hashes are not
  in the local game-data files).

To fix one: stand on the right spot, facing the right way, and type **/travelpos** (admins, `Config.Admin`). It prints
`vector4(x, y, z, heading)` to a notify, to F8 and to the server console. Paste it into the config.
Teleports put the player on the ground even when a z is a little off.

## Config
- `config.lua`: money, interaction, distance checks, agents, blips, fades, spam guard, admin command.
- `config/coach.lua`: fares, the coach and driver, boarding and sharing, skip key, stuck and wreck fallbacks, the stops.
- `config/ferry.lua`: the line, the timetable, fares, boarding, countdown, the boat for looks, the docks.
- In game (MULTIadmin, Settings page): price multiplier, coach base price and price per km, ferry price per leg,
  coach cooldown, skip allowed, sharing. The ferry timetable is not there on purpose (changing it would move the
  running ferry).
- Words: `locales/` (32 languages). Looks: `html/custom.css`.

## Exports and events
Client exports: `IsOpen()`, `IsTravelling()`.
Server events: `MULTItravel:coachTicket (src, from, to, price)`, `MULTItravel:ferryTicket (src, from, to, price)`.
