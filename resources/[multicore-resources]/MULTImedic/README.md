# MULTImedic

Death, respawn and medics for MULTIcore. GPL v3. Stands in for **rsg-medic** (`provide 'rsg-medic'`).

- **Death screen** in the game's own style: black fade, "You are unconscious", a countdown, then "Hold E to respawn". A "Call for a doctor" button (key G) sends a call with a map blip and GPS route to every medic on duty, and shows how many doctors are on duty.
- **The player stays down.** cfx spawnmanager's auto respawn is turned off (if it runs). Death is set **server-side**: metadata `isdead`, state bag `isDead` (pma-voice and others read it).
- **Respawn** at the nearest doctor, with a doctor's fee (cash, then bank), full health and cores, and needs refilled through MULTIhud. By default a respawn **loses everything in the satchel and the weapons** (papers in `Config.Respawn.KeepItems` stay, worn clothes stay); a share of the cash and blood money can go too. All of it is done on the server.
- **Town doctor** when no medic is on duty: the death screen offers "Send for the town doctor" (key H). After a short wait a doctor walks up, kneels by the player and brings them round, for a fee (cash, then bank). A player who cannot pay is revived and the rest goes on a doctor's bill, or the doctor does not come (`Config.NpcDoctor.CannotPay`).
- **No bodies left behind:** a revive or respawn brings the player's own body back; no dead copy stays lying in the road for other players.
- **Medic revive and treatment** with an animation (scenario `WORLD_HUMAN_CROUCH_INSPECT`), through MULTItarget on players or the `/medrevive` and `/medtreat` commands. The server checks the job, duty, distance (OneSync), the patient's state and how long the action took.
- **Admins:** MULTIadmin's revive / heal already go through MULTIcore's core revive; MULTImedic hears them and clears the death state. `/revive [id]`, `/heal [id]`, `/kill id` as rsg-medic had them.
- **Logging out while dead** brings the player back down on the next login.
- **Simple injuries** (off by default): big hits can hurt a body part; a hurt leg means a limping walk (seen by other players too) and walking only, a broken arm shakes the aim, a bleeding part costs health now and then. A bandage makes the worst injury one step better; a medic's treatment heals them all, broken bones included, and tells the medic what was healed (`Config.Treat.HealAllInjuries`). Respawn and revive clear them.

## Setup
1. Put `MULTImedic` in `resources/[multicore]`.
2. In `server.cfg`, after MULTIcore and MULTIhud: `ensure MULTImedic`.
3. Do **not** run `rsg-medic` as well; MULTImedic takes its place.
4. Recommended: MULTItarget ("Revive" / "Treat wounds" on players for medics, Left Alt). MULTImedic waits for MULTItarget at start and adds them again if MULTItarget is restarted. `/mcinteract` (MULTIcore) prints them to the server console.
5. Optional: `setr multicore_locale de` picks the language for all MULTI scripts.

## Config
Everything is in `config.lua`, one comment per option:
- `Config.MedicJobs`, `Config.RequireOnDuty`, `Config.AdminPermissions`, `Config.ServerDistanceCheck`
- `Config.RespawnTimer`, `Config.HoldSeconds`, keys, `Config.KeepDeadOnRelog`, `Config.Screen` (mouse cursor, fee, doctor count)
- `Config.Call`: cooldown, blip time and look, GPS route
- `Config.Respawn`: fee, losses, health after respawn, needs reset, hospital list
- `Config.NpcDoctor`: the town doctor (key, wait after death, cooldown, fee, what happens when the player cannot pay, ped model, walk-up or screen fade)
- `Config.Revive`, `Config.Treat`, `Config.Target`: times, health, distance, commands
- `Config.Commands`: admin command names and permission
- `Config.Compat`: whether rsg-medic client revive events from other scripts are trusted, death log
- `Config.Injuries`: on/off, chances, limp, bleeding

Text is in `locales/<lang>.lua` (32 languages: en, de, fr, es, pt-br, it, pl, ru, nl, tr, ro, cs, hu, uk, bg, el, sv, da, no, fi, pt, sk, hr, sr, sl, zh, ja, ko, ar, id, vi, th). Extra styling goes in `html/custom.css`. The death screen follows MULTIcore's UI preset (classic, parchment, modern).

## What a respawn takes
Set in `Config.Respawn` (the defaults in brackets):
| Setting | What it does |
|---|---|
| `LoseItems` (true) | everything in the satchel goes, except `KeepItems` |
| `KeepItems` (`goldclaimlicense`, `tailor_licence`) | item names a player always keeps: papers, quest items |
| `KeepMoneyItems` (true) | cash / blood money / gold kept as items stay (the cash rules decide money) |
| `LoseWeapons` (false) | weapons in the satchel and on the body go; false = weapons stay |
| `LoseAmmo` (false) | the gunbelt and loaded rounds go |
| `LoseWorn` (false) | worn clothing goes |
| `LoseCashPercent` (0) | share of the cash that goes (100 = all; the old `LoseCash = true` still means all) |
| `LoseBloodmoney` (false) | blood money goes |
| `HealthPercent` / `CorePercent` (100 / 100) | health and the health / stamina cores after the respawn |

A medic's or the town doctor's revive takes nothing. With MULTIinventory the satchel is cleared through its `ClearOnDeath` export (MULTIinventory's own `Config.Death.keepItems` are kept too); with another inventory that has rsg-inventory's `ClearInventory`, that is used.

## Town doctor
When no medic is on duty (MULTIjobs' duty list; a medic who is down does not count) the death screen shows "Send for the town doctor" with the fee. The server checks again: the player is down, `WaitAfterDeath` has passed, no medic is on duty, `Cooldown` has passed, and the player can pay.
- `Mode = 'npc'`: a doctor (`u_m_m_valdoctor_01`) walks up from `SpawnDistance` metres away and kneels by the player; if the way is blocked he is put beside the player. Only the patient sees him (`Networked = false`); he walks off and is removed after the revive.
- `Mode = 'fade'`: no doctor ped; the screen fades out while the doctor works.
- The server keeps the time (`ArriveSeconds + ReviveSeconds`) and does the revive itself, at `HealthPercent`.
- The fee is taken from cash, then the bank (`FeeFromBank`). `CannotPay = 'debt'` revives anyway and puts the rest on the doctor's bill (metadata `medicdebt`, capped by `MaxDebt`); the bill is paid first from the next doctor's fee (respawn or town doctor). `'refuse'`: the doctor does not come. `'free'`: the rest is let go.
- A medic coming on duty does not stop a doctor already on the way. A respawn or a medic's revive sends him back.

## Items
Items go through MULTIinventory:
- Medics use up a first aid kit per revive and a bandage per treatment (`Config.Revive.Item` / `Config.Treat.Item`; set `RequireItem = false` to need none). Doctor stores sell both.
- Bandage, field bandage and first aid can be used on yourself from the satchel (`Config.SelfCare`): health back and the worst wounds get better. The item is only used up when the bandaging finishes.
- A respawn empties the satchel (see "What a respawn takes").
- Medic supplies are sold by MULTIstores (the doctor stores).

## Commands
- `/revive [id]`, `/heal [id]`, `/kill id` (admin; names in `Config.Commands`)
- `/medrevive`: revive the nearest downed player (medic)
- `/medtreat`: treat the nearest player (medic)

## Exports
Server:
- `exports.MULTImedic:IsDead(src)`
- `exports.MULTImedic:Revive(src, healthPercent)` / `Heal(src)` / `Kill(src)`
- `exports.MULTImedic:IsMedic(src)`, `GetMedicCount()`
- `exports.MULTImedic:AlertMedics(vector3, text)` returns how many medics got it
- `exports.MULTImedic:GetInjuries(src)`, `ResetInjuries(src)`
- `exports.MULTImedic:GetDoctorDebt(src)`, `SetDoctorDebt(src, amount)`: the unpaid town doctor bill in dollars
- `exports.MULTImedic:GetOnDutyMedics(exceptSrc)`: medics on duty who are not down themselves

Client:
- `exports.MULTImedic:IsDead()`

`exports['rsg-medic']:IsDead()` answers too (client and server).

## Events
Fired by MULTImedic for other scripts:
- server: `MULTImedic:server:onDeath (src, killerId, cause)`, `MULTImedic:server:onRevive (src)`, `MULTImedic:server:onMedicRevive (medicSrc, patientSrc)`, `MULTImedic:server:onNpcRevive (src, amountPaid)`
- client: `MULTImedic:client:onDeath (killerId, cause)`, `MULTImedic:client:onRevive`

VORP's `vorp_core:Client:OnPlayerDeath`, `OnPlayerRevive`, `OnPlayerRespawn` come from MULTIcore (MULTImedic uses the core's revive). When MULTImedic moves the player to the doctor itself (`Config.Respawn.UseCoreRespawn = false`), it fires `vorp_core:Client:OnPlayerRespawn` and `vorp_core:Server:OnPlayerRespawn` once, as the core's respawn would.

`vorp_core:Client:AddTimeToRespawn (seconds)` (a client event VORP scripts send to a downed player, for example when a doctor takes the call) adds those seconds to the respawn timer of the current death, on the screen and in the server check. It only ever makes the wait longer, is ignored while alive, and is capped per death by `Config.Compat.MaxAddRespawnSeconds` (default 900, 0 = no cap).

## rsg-medic compatibility
Server events (other scripts' clients send these):
| Event | Arguments | What MULTImedic does |
|---|---|---|
| `rsg-medic:server:RevivePlayer` | target id | medic revive, full server checks |
| `rsg-medic:server:TreatWounds` | target id | medic treatment, full server checks |
| `rsg-medic:server:healSelfInjury` | none | improves the worst injury one step (injuries on) |
| `rsg-medic:server:resetPlayerInjuries` | none | clears the sender's own injuries (only while alive) |
| `rsg-medic:server:medicAlert` | text | sends the text to medics on duty, at the sender's position (cooldown) |
| `rsg-medic:server:deathactions` | none | fee / losses, once per death, only while dead |
| `rsg-medic:server:applyDeathInjuries` | none | random injuries, once per death, only while dead |
| `rsg-medic:server:recordBodyHit` | part name | counts a hit (injuries on, cooldown) |
| `rsg-medic:server:watchSkeleton`, `unwatchSkeleton`, `openSkeletonAdmin`, `buyMedicItem`, `openstash`, `removeitem` | | accepted and ignored (debug print) |

Callbacks: `rsg-medic:server:getmedics` (medics on duty), `rsg-medic:server:getPlayerInjuries` (own, or a medic's patient).

Client events: `rsg-medic:client:adminRevive`, `playerRevive`, `adminHeal` (sent on to the server, see `Config.Compat.TrustClientRevive`), `revive` (respawn request), `KillPlayer`, `medicAlert (coords, text)`, `RevivePlayer` / `TreatWounds` (nearest player, rsg-radialmenu), `ToggleDuty`, `updateInjuries`. The office menu, supplies, storage, skeleton screen, bandage and death cam events are accepted and ignored.

## Credits
Doctor coordinates, event names and argument shapes come from rsg-medic and the scripts of the RSG v2 framework (GPL v3). No code was copied. No VORP code was used.

## RedEM:RP (redemrp_respawn)

`TriggerEvent('redemrp_respawn:IsPlayerDead', src, cb)`, the server event `redemrp_respawn:server:RequestRevivePlayer (id)`, the client event `redemrp_respawn:client:Revived` and the client callback `redemrp_respawn:IsPlayerDead` all work, with MULTImedic's own checks.

