# MULTIlottery

A lottery for MULTIcore. GPL v3.

**Credit:** MULTIlottery is **phils-lottery by Phil** (his RSG conversion of **Markus Mueller's** VORP lottery), renamed and fitted to MULTIcore with Phil's permission. Thank you, Phil.
MULTIcore was founded and created by RINGO (RINGOscripting).

- **Ticket sellers** stand in Blackwater, Valentine, Rhodes, Saint Denis and Strawberry, each with a blip. Hold **Left Alt** (MULTItarget) on one and pick **Lottery tickets**.
- **The menu** shows the jackpot, the time to the next draw, players, tickets sold, your tickets, your share of the pool and the recent winners. Buy a ticket (with a confirmation) or claim your winnings.
- **Draws** happen by themselves every `Config.Timer.DrawInterval` minutes. One ticket is drawn at random, so more tickets mean better odds. Ticket money can grow the jackpot, tax can be taken off the prize, and if nobody bought a ticket the jackpot can roll over.
- **Too few players:** the draw waits `Config.Timer.RetryInterval` minutes and the tickets stay in.
- **Winnings are kept for you.** Offline winners are paid when they come back: claim at any seller. Players are reminded when they log in.
- **Everything is saved in the database** (round, jackpot, next draw time, tickets, unclaimed winnings, recent winners), so restarts lose nothing.
- **Phil's ticket and payout animations**, drawn in MULTIcore's black and white look, in 32 languages.
- Optional **Discord** posts for winners, rounds without a winner and ticket sales.

## Setup
1. Put `MULTIlottery` in `resources/[multicore]`.
2. In `server.cfg`, after MULTItarget and MULTIcore: `ensure MULTIlottery`.
3. The tables are made by themselves on the first start (a copy is in `sql/multilottery.sql`).
4. Admins: the `admin` ace (MULTIcore's server.cfg gives it to `group.admin`) or `add_ace group.admin multilottery.admin allow`.
5. Optional Discord webhook, in `server.cfg` (never in `config.lua`, which every player receives):
   `set multilottery_webhook "https://discord.com/api/webhooks/..."`
   No URL = no Discord posts.
6. Optional: `setr multicore_locale de` picks the language for all MULTI scripts.

## Commands
Admins only (or the server console):

| Command | What it does |
|---|---|
| `/lottery draw` | draws now |
| `/lottery add <amount>` | adds money to the jackpot |
| `/lottery reset` | starts a new round with the starting jackpot; tickets of the running round are dropped (not refunded) |
| `/lottery status` | round, jackpot, time to the draw, players, tickets and unclaimed winnings |
| `/lottery payouttest [amount]` | shows the payout animation (in game) |
| `/lottery tickettest [count]` | shows the ticket animation (in game) |

The command name is set by `Config.Command`.

## Config
Everything is in `config.lua`, one comment per option:

| Setting | Purpose |
|---|---|
| `Config.Locale` | language for this script only |
| `Config.Debug` | prints draws, purchases and SQL checks |
| `Config.AdminAce` | ace for the admin commands |
| `Config.Timer.DrawInterval`, `Config.Timer.RetryInterval` | minutes between draws, and before a retry when too few players took part |
| `Config.Rules.MinimumPlayers` | different characters needed for a draw |
| `Config.Rules.TicketPrice`, `Config.Rules.MaxTicketsPerPlayer` | price and tickets per character and round (0 = no limit) |
| `Config.Rules.StartingJackpot`, `Config.Rules.JackpotGrowth` | jackpot of a new round; ticket money added to it |
| `Config.Rules.RolloverOnNoWinner` | keep the jackpot when no ticket was sold |
| `Config.Rules.TaxEnabled`, `Config.Rules.TaxPercent` | tax taken off the prize |
| `Config.HistorySize` | recent winners kept and shown |
| `Config.Announce` | tell everyone about winners / no winner; warn ticket holders a minute before the draw |
| `Config.TicketAnimation`, `Config.PayoutAnimation` | animations on or off, how long, sound |
| `Config.Npc` | sellers on or off, model, spawn distance, target distance |
| `Config.Blips` | blips on or off, style, icon, colour |
| `Config.Locations` | where the sellers stand |
| `Config.Command` | the admin command |
| `Config.Webhook` | Discord name, picture, colour, footer and what is posted (the URL comes from `multilottery_webhook`) |
| `Config.Tables` | table names |

Change the look in `html/custom.css`.

## Exports (server)
```lua
exports.MULTIlottery:GetJackpot()          -- current jackpot
exports.MULTIlottery:GetStatus()           -- { jackpot, round, timeLeft (seconds), drawing, totalPlayers, totalTickets, price, maxTickets, history }
exports.MULTIlottery:AddToJackpot(amount)  -- adds a whole amount above 0; returns true / false
```
After every winning draw the server event `MULTIlottery:server:winner` fires with `(name, prize, tickets, players)`, for a newspaper or similar.

## Credits
- **Markus Mueller**: the original VORP lottery.
- **Phil**: phils-lottery, the RSG version (sellers, menu, ticket and payout animations, Discord posts).
- **RINGO (RINGOscripting)**: founder of MULTIcore; the MULTIcore version.

## Licence
GPL-3.0-or-later. See `LICENSE`.
