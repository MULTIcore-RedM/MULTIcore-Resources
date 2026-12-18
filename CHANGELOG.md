# Changelog

*MULTIcore was founded and created by RINGO (RINGOscripting).*

## 2026-12-17c (latest: injured walks show)

**Checked on our test server: MULTIemotes and MULTIconsumables start without errors. Nothing has been tried in game yet. Please report anything that is off in the bug channel or a ticket.**

### Fixed
- **MULTIemotes 0.1.3: the "injured" walk style looked like a normal walk.** It now limps. Characters who picked it keep it.
- **MULTIconsumables 0.3.1: opium did not give the limping walk** its preset promises. It now does, and the player's own walk style comes back when the effect ends.
- Both had the same cause as the MULTImedic limp fixed in 2026-12-17b.

### Good to know
- Smoking presets in `MULTIconsumables/config.lua` (`Config.SmokeFx.Presets`) have a new `motion` field next to `loco`. For a limp use `loco = 'default', motion = 'injured_general'`.

### Update
1. Copy `MULTIemotes` and `MULTIconsumables` from `resources/[multicore-resources]`, or download `MULTIemotes-0.1.3.zip` and `MULTIconsumables-0.3.1.zip` from the release.
2. If you keep your own `MULTIconsumables/config.lua`, change the opium preset's `loco = 'injured_general'` to `loco = 'default', motion = 'injured_general'`. If you keep your own `MULTIemotes/config/walkstyles.lua`, change the `injured` line to `loco = 'default', motion = 'injured_general'`.
3. Restart the server. No server.cfg changes.

## 2026-12-17b (medics heal broken bones, limp shows)

**Checked on our test server: MULTImedic starts without errors. Nothing has been tried in game yet. Please report anything that is off in the bug channel or a ticket.**

### Fixed
- **MULTImedic 0.3.1: medics could not heal broken bones.** A medic's treatment only made one injury a step better, so a broken leg needed two treatments and a player with several injuries needed more. A treatment now heals every injury, and the medic is told what was healed (for example "Healed: left leg (broken), right arm (injured)").
- **The limp did not show.** A hurt leg slowed the player to a walk, but the limping walk never appeared, so nobody could tell a leg was hurt. Players with a hurt leg now limp, and other players see it too.

### Good to know
- **Injuries are off by default.** To get broken bones, limping, shaky aim and bleeding, set `Config.Injuries.Enabled = true` in `MULTImedic/config.lua`.
- A bandage still only makes the worst injury one step better, so broken bones need a medic.
- `Config.Treat.HealAllInjuries = false` puts back the old one-step treatment.

### Update
1. Copy `MULTImedic` from `resources/[multicore-resources]`, or download `MULTImedic-0.3.1.zip` from the release.
2. If you changed your `MULTImedic/config.lua`, keep yours and add `HealAllInjuries = true,` to `Config.Treat`. Without it, treatment heals every injury anyway.
3. Restart the server. No server.cfg changes.

## 2026-12-17 (faster start on slow databases)

**Checked on our test server: everything starts without errors, and the start-up no longer looks items or house doors up one by one. Nothing has been tried in game yet. Please report anything that is off in the bug channel or a ticket.**

### Fixed
- **MULTIinventory 1.4.1: long lists of "took 200ms to execute a query" and "server thread hitch warning" at start-up on slow databases.** On start, MULTIinventory asked the database once for each ammo item it had not loaded yet, and the crafting menu did the same for each recipe whose item was missing. They now use the item list MULTIinventory has already loaded.
- **MULTIhouses 1.0.2:** house and door rows are now written in one query each on start, instead of one query per house and per door (about 140 before).

### Good to know
- **Slow-query lines from oxmysql are warnings, not errors.** They show a query took longer than oxmysql's limit. If you see many of them during play, your database server is slow or far away from the game server, so ask your host about it.
- **Adding your own items:** put them in `MULTIinventory/items_custom.lua`, not in `MULTIcore/shared/items.lua`. It is kept when you update, and items MULTIcore already has are kept as MULTIcore's (with one warning line each) instead of breaking. See "Your own items" in the MULTIinventory README.

### Update
1. Copy `MULTIinventory` from `resources/[multicore]` and `MULTIhouses` from `resources/[multicore-resources]`, or download `MULTIinventory-1.4.1.zip` and `MULTIhouses-1.0.2.zip` from the release.
2. Restart the server. No server.cfg changes.

## 2026-12-16 (clothing store try-on fixes by Bula)

**Checked on our test server: MULTItailor starts without errors. Nothing has been tried in game yet. Please report anything that is off in the bug channel or a ticket.**

Thanks to **Bula (RR Studio)** for finding these and sending the fix.

### Fixed
- **MULTItailor 1.4.0: the FULL / HEAD / TORSO / LEGS buttons in the clothing stores did nothing.** They now move the camera. The same fix makes these buttons work in the outfit designer.
- **Try-on camera:** it no longer ends up behind the clerk or other people, frames the player beside the store panel, and stays still while the player turns.
- **Annesburg and Van Horn:** the clothing counters are now in the right spot inside the stores.

### Added
- **Fitting rooms:** trying clothes on in a store now fades out and moves the player to a fitting spot, in a private space so nobody walks into the shot. Closing the store brings them back out. Every store in `config/stores.lua` has a `fitting` and `exit` spot. Stores added from the admin menu try on at the counter as before.
- **Zoom:** + and − buttons next to the turn buttons in the store, in every language.

### Settings
In `MULTItailor/config/stores.lua`:
- `fittingRoom.enabled = false` keeps players at the counter (camera fixes still apply).
- `fittingRoom.useBucket = false` uses the fitting spot without the private space.
- `camera.views`, `zoomStep` and `zoomDelta` tune the framing and zoom.

### Update
1. Copy `MULTItailor` from `resources/[multicore-resources]`, or download `MULTItailor-1.4.0.zip` from the release.
2. If you changed `config/stores.lua`, add the new `fittingRoom` block, the camera settings and each store's `fitting` and `exit` lines to your copy.
3. Restart the server. No server.cfg changes.

## 2026-12-14 (medic tools, Saint Denis doctor doors, inquest admin switch)

**Checked on our test server: everything starts without errors. Nothing has been tried in game yet. Please report anything that is off in the bug channel or a ticket.**

### Changed
- **MULTImedic 0.3.0: medics have their own tools.**
  - A job counts as medic by its name (`Config.MedicJobs`) or, like rsg-medic, by its job type (`Config.MedicJobTypes`, default `medic`).
  - **First aid kits are for medics only** (`medicOnly = true` in `Config.SelfCare.Items`). Bandages, field bandages and salves stay open to everyone, as in rsg-medic.
  - **`/medsupplies`** opens the doctors' free supply cupboard (bandages, field bandages, first aid kits) for medics on duty.
  - Medic tools only work on duty: use `/duty`, or the new Medic page in the F6 menu.
- **MULTIradial 0.1.1: Medic page** in the F6 menu, only for medics: on/off duty, revive, treat wounds, medical supplies. In all 32 languages.
- **MULTIcoroner 1.0.2:** `Config.AdminBypass`. Admins may always perform inquests; set it to `false` to test as a normal player.

### Fixed
- **MULTIdoors 0.1.2: a door at the Saint Denis doctor could not be opened by anyone.** The five doors inside (upstairs) had no rule, so the game kept them locked. They now start open and medics can lock them with the Saint Denis doctor key.

### Good to know
- **Admins open every door:** with `Config.AdminsUseAll = true` (the default), an admin can lock and unlock every managed door, job or not. Set it to `false` to test as a normal player.
- **Item pictures:** guns, canteens, backpacks, some orchids and herbs, and a few animals have no picture yet. Add your own to `MULTIimages/images` (see its README).

### Update
1. Copy `MULTImedic`, `MULTIradial`, `MULTIdoors` and `MULTIcoroner` into `resources/[multicore-resources]`.
2. Restart the server. No server.cfg changes. If you changed `config/locks.lua` in MULTIdoors, copy the five `sd_doctor_room` lines into yours.

## 2026-12-13b (four Christmas and town scripts by Phil)

**Checked on our test server: all four start without errors, make their tables, and the lottery and bell exports work. The menus were checked in a browser. Nothing has been tried in game yet. Please report anything that is off in the bug channel or a ticket.**

### Added
Four of Phil's scripts, renamed and fitted to MULTIcore with his permission. Thank you, Phil. Each one has MULTIcore's black and white look, 32 languages, and needs nothing extra.
- **MULTIadvent 1.0.0** (from phils-advent): an **Advent Calendar** item (`adventcalendar`), which the script adds itself on start. Use it to open the board and open today's door, one gift a day from 1 to 25 December. Gifts are set per day in the config. Opened doors are saved in the database per year, so the calendar starts fresh every December. Only someone holding a calendar can open a door, and a gift that doesn't fit in the satchel can be opened again after making room.
- **MULTIchurchbells 1.0.0** (from phils-churchbells): stand at a church bell and hold the prompt to ring it or stop it, or use `/ringbell`. Everyone nearby hears it, louder the closer they are. It plays through the script itself: **xsound and interact-sound are not needed**. Admins: `/ringbelladmin <number or name>`. Valentine's church is set up; add more in `Config.Bells`.
- **MULTIlottery 1.0.0** (from phils-lottery, Phil's RSG version of Markus Mueller's VORP lottery): ticket sellers in Blackwater, Valentine, Rhodes, Saint Denis and Strawberry. Buy a ticket for the next draw (every 60 minutes by default). The jackpot grows with every ticket and rolls over when nobody wins. Winnings wait at any seller, even when the winner was offline. Everything is saved in the database. Admins: `/lottery draw | add <amount> | reset | status`. The Discord webhook is set in server.cfg (`set multilottery_webhook "..."`), never in a file.
- **MULTIxmastrees 1.0.0** (from phils-xmastrees): Christmas trees in Valentine, Saint Denis, Rhodes, Blackwater, Strawberry and Armadillo. Hold **Left Alt** at a tree to claim one gift a day. The trees stand from 1 December to 6 January (`Config.Season`).

### Update
1. Copy `MULTIadvent`, `MULTIchurchbells`, `MULTIlottery`, `MULTIxmastrees` and `MULTIimages` into `resources/[multicore-resources]`.
2. In `server.cfg`, below `ensure MULTItravel`, add:
   ```
   ensure MULTIlottery
   ensure MULTIchurchbells
   ensure MULTIadvent
   ensure MULTIxmastrees
   ```
3. Restart the server. The tables are made on the first start, and MULTIadvent adds its `adventcalendar` item itself (no change to MULTIcore). To hand out calendars, give the item, e.g. `/giveitem <id> adventcalendar 1`.

## 2026-12-13 (in-game job creator)

**Checked on our test server: making, changing, resetting and deleting jobs works, and saved jobs come back after a restart. The menu itself has not been tried in game yet. Please report anything that is off in the bug channel or a ticket.**

### Added
- **MULTIjobs 0.3.0: in-game job creator (`/jobcreator`, admins).** Make new jobs and change existing ones without touching any file:
  - the job name, the name players see, the type (normal, law, medic), on duty when taking the job, paid when off duty;
  - up to 25 ranks, each with a name, pay and a Boss tick for the boss menu;
  - offer the job at the job centres with your own description, or leave it off for a **private job** (given by its boss or with `/setjob`);
  - set a boss desk or duty point where you stand; it shows up for everyone at once.
  - Saved jobs are kept in the database, so they stay through restarts and MULTIcore updates. A job from `shared/jobs.lua` you change keeps your version, and **Reset to file** gives the file version back. Jobs made in game can be deleted.
  - Admins are players with the `admin` permission (group.admin) or the ace `multijobs.admin`. 32 languages.

### Update
1. Copy `MULTIjobs` into `resources/[multicore-resources]`.
2. Restart the server. No server.cfg changes. The `multijobs_custom` table is made on the first start.

## 2026-12-11b (clearer MULTIhelpers lines)

### Fixed
- **MULTIhelpers 0.2.1:** when the real `feather-menu`, `feather-progressbar`, `vorp_progressbar` or `bcc-minigames` runs (MULTIcore ships them for BCC scripts), the F8 console said to remove its `ensure` line, several times in red. Keep those lines. MULTIhelpers steps aside for the real resource, as it did before, and now prints one plain line per resource saying nothing needs changing. 32 languages.

### Update
1. Copy `MULTIhelpers` into `resources/[multicore-resources]`.
2. Restart the server.

## 2026-12-11 (MULTInpcs)

**Checked on our test server (starts without errors). Not tried in game yet. Please report anything that is off in the bug channel or a ticket.**

### Added
- **MULTInpcs 1.0.0: put any NPC anywhere.** Add one line per NPC to `Config.Npcs` in `MULTInpcs/config.lua`: the model name (skin) and `vector4` coordinates. Optional per NPC: outfit number, a scenario (smoking, leaning, sitting ...) or a looping animation, and whether it is frozen, can be hurt or reacts to players. NPCs appear only for players who are near (`Config.SpawnDistance`), so they cost nothing elsewhere.
  - `/npccoords` prints a ready line with your position and heading in the F8 console, to paste into the config.
  - `/npctest <model> [outfit]` shows a model in front of you for 30 seconds (only you see it), to try it before adding it.
  - Other scripts can add and remove NPCs with `exports.MULTInpcs:AddNpc`, `RemoveNpc` and `GetNpc` (client side).
  - 32 languages.

### Update
1. Copy `MULTInpcs` into `resources/[multicore-resources]`.
2. In your `server.cfg`, add `ensure MULTInpcs` after `ensure MULTIrobberies`.
3. Add your NPCs to `MULTInpcs/config.lua` and restart the server.

## 2026-12-09 (bank robbery, injuries, scrap yard worker, ragdoll key, RSG v3 jobs, needs testing)

**The injury, scrap yard, kitchen and ragdoll changes have not been tested in game yet. Please report anything that is off in the bug channel or a ticket.**

### Fixed
- **MULTIrobberies 0.2.2:** the bank robbery could not be started at some vaults. The vault safe model `sr_start` was missing from `Config.Bank.SafeModels`, and a safe spot found without a safe prop sat too low (`SpotHeight` is now 3.0, was 1.0). Thanks to the server owner who reported it.
- **MULTImedic 0.2.2:** a broken or hurt leg now makes the player limp (an injured walk style that other players see too), and a broken arm gives shaky aim. Stamina no longer gets stuck at about a third while a leg is hurt. Both only apply with `Config.Injuries.Enabled = true` (off by default). New options in `Config.Injuries`: `LimpWalkStyle`, `LimpReapplyMs`, `ArmAimShake`.
- **MULTIwagons 2.1.1:** the scrap yard now has a worker NPC (he was missing).
- **MULTIcrafting 0.1.1:** every saloon kitchen line in `config/stations.lua` now shows `enabled = true`. Set it to `false` to switch that kitchen off.

### Added
- **MULTIjobs 0.2.0:** answers RSG v3's job calls (`AddPlayerJob`, `RemovePlayerJob`, `GetPlayerJobs`, `HasPlayerJob`, `CanTakePlayerJob`, `GetPlayerJobCount`, `GetJobDefinition(s)`, `SaveJobDefinition`, `DeleteJobDefinition`), so RSG v3 scripts can use MULTIcore's jobs (with MULTIcore 0.2.0 from MULTIcore-Server).
- **MULTIemotes 0.1.2:** a ragdoll key: press Z to fall over and lie limp, press Z again to get up. Settings in `Config.Ragdoll` (key, hold or press, cooldown).

### Update
Replace `MULTIrobberies`, `MULTImedic`, `MULTIwagons`, `MULTIcrafting`, `MULTIemotes` and `MULTIjobs` in `resources/[multicore-resources]`. If you keep your own `config.lua`, add `'sr_start'` to `Config.Bank.SafeModels` and set `SpotHeight = 3.0`. Restart the server.

## 2026-12-09 (new player shops, poker, stagecoach and ferry, needs testing)

**These scripts have not been tested in game yet. Please test them and report anything that is off in the bug channel or a ticket.**

### Added
- **MULTIbusiness 0.1.0:** player-owned shops. Buy a storefront in Valentine, Rhodes, Saint Denis, Blackwater, Strawberry or Annesburg, stock it from your satchel, set your prices and what the shop buys from other players. Customers pay into the shop's till. Hire up to 3 staff with their own rights, sell the business to another player, and pay a weekly upkeep (or the shop goes back on the market). NPC customers buy now and then, never above store prices. Admin: `/businesslist`, `/businessreset <id>`. 32 languages.
- **MULTIpoker 0.1.0:** Texas Hold'em at the saloon poker tables in Valentine, Rhodes, La Bastille (Saint Denis), Blackwater, Tumbleweed, Old Light (Van Horn) and Annesburg. 2 to 6 players, buy in with cash, side pots, 30-second turns. Chips go back to cash when you leave, disconnect or the server restarts. 32 languages.
- **MULTItravel 0.1.0:** stagecoach rides between nine towns: pay the coach agent and ride with an NPC driver, or press J to skip the ride. And the ferry Blackwater - Rhodes - Saint Denis and back on a timetable, with a 5-minute stop at Rhodes. Admin: `/travelpos` prints your spot for the config. 32 languages.

### Update
Copy `MULTIbusiness`, `MULTIpoker` and `MULTItravel` into `resources/[multicore-resources]` and add their `ensure` lines from MULTIcore-Server's `server.cfg.example` (after `MULTIrobberies`). Each makes its own database tables on the first start. Restart the server.

## 2026-12-07 (later: canteens at water pumps, needs testing)

**These changes have not been tested in game yet. Please test them again and report anything that is off in the bug channel or a ticket.**

### Added
- **MULTIconsumables 0.3.0:** fill canteens at water pumps. Hold Left Alt on a pump and choose **Fill canteens** to fill every canteen in your satchel at once, or use a canteen next to a pump. Rivers and lakes still fill them too. Settings: `Config.Water` (rivers, pumps, pump models, distance, fill all at once). 32 languages.

### Update
Copy `MULTIconsumables` over yours. Restart the server.

## 2026-12-07 (cash as an item, needs testing)

**These changes have not been tested in game yet. Please test them again and report anything that is off in the bug channel or a ticket.**

### Fixed
- **MULTImedic 0.2.1:** with cash as an item (MULTIinventory 1.2.0), you keep your cash items when you respawn, even when `Config.Respawn.LoseItems` is on. What you lose in cash is still set by MULTImedic's own cash rules. `KeepMoneyItems = false` turns this off.

### Update
Copy `MULTImedic` over yours, together with MULTIinventory 1.2.0 from MULTIcore-Server. Restart the server.

## 2026-11-30 (later: guns on the saddle, hotel starter room, wagons that stay put, needs testing again)

**These changes have not been tested in game yet. Please test them again and report anything that is off in the bug channel or a ticket.**

### Added
- **MULTIhorses 2.1.0:** guns on the saddle (with MULTIinventory 1.1.0): up to 2 long guns per horse while it wears a saddle. Selling, trading or losing the horse gives the guns back first. 32 languages.
- **MULTIhotel 1.1.0:** starter room: new characters get a room with some rent-free days (`Config.StarterRoom`, off by default).
- **MULTIwagons 2.1.0:** wagons stay where you left them through logout and restarts (`Config.Persist`, off by default), and owned wagons are no longer removed by the game.

### Fixed
- **MULTIrobberies 0.2.1:** every safe in a bank vault is found, from the game's own safe models.
- **Smoother play:** MULTIcamps 0.1.1, MULTIconsumables 0.2.1, MULTIcoroner 1.0.1, MULTIdoors 0.1.1, MULTIemotes 0.1.1, MULTIgathering 0.2.1, MULTIhorses 2.1.0, MULTIhouses 1.0.1, MULTItailor 1.3.1, MULTIwagons 2.1.0 and MULTIbelt 1.0.1 no longer do work every frame while nothing is happening.

### Update
Copy those scripts over yours (`MULTIbelt` is in `[multicore-addons]`), together with today's later MULTIcore-Server update. Restart the server.

## 2026-11-30 (community suggestions and bug fixes, needs testing again)

**These changes have not been tested in game yet. Please test them again and report anything that is off in the bug channel or a ticket.**

### Added
- **MULTIconsumables 0.2.0:**
  - Eating or drinking too much makes you throw up, and your stomach is empty again.
  - Smoking and drugs have screen effects.
  - Cigarettes and cigars stay in your mouth while you walk and ride: **U** to puff, hold **U** to take it in your hand or put it back, hold **X** to put it out. The pipe works as before.
- **MULTImedic 0.2.0:**
  - A town doctor NPC: walk up and press **H** to be treated for $25. With no money the bill goes on your account (up to $500).
  - Respawn: you come back at full health. The satchel is emptied, but weapons, ammo and licences are kept by default (`Config.Respawn.LoseWeapons`, `LoseAmmo`, `LoseItems`).
- **MULTIstores 0.1.4:** the general store sells a compass ($1.00) and a knife ($2.50). `GetStore` also returns item pictures.

### Fixed
- **MULTIhorses 2.0.1:** the screen no longer flickers behind the horse buy menu at night.

### Update
Copy `MULTIconsumables`, `MULTImedic`, `MULTIstores`, `MULTIhorses` and `MULTIimages` over yours, together with today's MULTIcore-Server update (`MULTIcore`, `MULTIhud`, `MULTIinventory`, `MULTIweather`). Restart the server.

## 2026-11-29 (hunting: sell whole animals, every butcher and trapper buys everything)
- **MULTIhunting 0.2.0:** sell a whole animal. Carry an unskinned animal to any butcher or trapper and hold **G** on "Sell the carcass". The store pays what the skinned pelt (at its grade), meat and parts would fetch there, and the animal leaves your shoulder. Each animal pays once; the server checks the animal itself. Settings: `Config.CarcassSale` (stores, distance, pay percent, key). New server exports `SellCarcass` and `CarcassPrice`, and the event `MULTIhunting:carcassSold`.
- **MULTIstores 0.1.3:** butchers and trappers buy each other's hunting goods, so every butcher and every trapper takes everything a hunt gives (pelts, skins, teeth, claws, antlers, horns, meat, hearts, small game; fish stay at the butcher). Towns with only a butcher (Blackwater, Annesburg, Van Horn) now buy animal parts. Turn it off with `Config.ShareHuntingGoods = false` in `config/products.lua`.
- **MULTIstores 0.1.3:** a store full of goods players sold (for example a butcher's meat) uses some up at each restock, so it buys again instead of staying full.

## 2026-11-28 (MULTIstores 0.1.2)
- **MULTIstores 0.1.2:** new server export `RemoveProduct(store, itemName)` takes an item off a store (no longer sold, no longer bought back). Used by MULTIcore Premium scripts, for example to make moonshine illegal.

## 2026-11-28 (later)
- **MULTIstores 0.1.1:** new server export `AddProduct(store, item)` adds one line to a store from another script (used by MULTIcore Premium scripts to sell their own items). Returns `true`, or `false` and `no_store` / `exists` / `bad_item`.

## 2026-11-28
- **In-game settings:** MULTIstores (price and pay-out multipliers, selling, most per purchase, restock, opening hours), MULTIjobs (boss pay limits, idle off-duty minutes), MULTIbank (fees) and MULTImedic (respawn timer) can be changed from MULTIadmin's Settings page while the server runs. Needs the MULTIcore and MULTIadmin of 2026-11-28 from MULTIcore-Server.

## 2026-11-27 (the MULTI scripts move here from MULTIcore-Server)
- **`resources/[multicore-resources]`**: 25 MULTI scripts and the item pictures (MULTIimages) moved here from MULTIcore-Server, unchanged: MULTIbank, MULTIbathing, MULTIcamps, MULTIconsumables, MULTIcoroner, MULTIcrafting, MULTIdoors, MULTIemotes, MULTIfarming, MULTIgathering, MULTIhelpers, MULTIhorses, MULTIhotel, MULTIhouses, MULTIhunting, MULTIimages, MULTIjobs, MULTIlaw, MULTImedic, MULTIradial, MULTIrobberies, MULTIstores, MULTItailor, MULTItelegram, MULTIvendor and MULTIwagons.
  - MULTIcore-Server now holds only the base server. Two smaller downloads let txAdmin's recipe install MULTIcore again on slower connections. The recipe installs both, and MULTIcore-Server.zip still has everything.
- `resources/[multicore-addons]` stays optional and is not installed by the recipe.

## 2026-11-25
- **MULTIbelt** added: a lantern, Davy lantern, metal detector, lasso or machete you carry shows on your belt while it is not in your hand, and an arrow bundle sits on your back while you carry a bow. Everyone near you sees it. Needs no database or items.

## 2026-11-22
- MULTIcore Resources started: the home for MULTIcore's optional extra scripts.
