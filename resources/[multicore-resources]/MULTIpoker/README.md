# MULTIpoker

Texas Hold'em poker for MULTIcore servers: players sit down at the saloon poker tables and play each other for
cash. The server shuffles, deals and runs every hand; each player sees only his own cards until the showdown.
Players buy chips with cash when they sit down and get cash back when they leave. Part of MULTIcore, GPL v3
(see `CREDITS.md`).

## Setup
1. `server.cfg`, after MULTIinventory:
   ```
   ensure MULTIinventory
   ensure MULTIpoker
   ```
2. The table is made on start (`CREATE TABLE IF NOT EXISTS`):
   - `multipoker_chips` (`citizenid`, `table`, `chips` in cents, `updated_at`): the chips of every player at a table.
     While a hand runs it holds each player's stack from the start of that hand.
3. Nothing else: no items, no jobs. The rake is off unless you turn it on.

## Tables
| Table | Where | Notes |
|---|---|---|
| Smithfield's Saloon | Valentine | the game's poker table |
| Rhodes Parlour House | Rhodes | the game's poker table |
| La Bastille | Saint Denis | the game's poker table, higher stakes ($0.50 / $1, buy-in $20 to $100) |
| Blackwater Saloon | Blackwater | the game's poker table |
| Tumbleweed Saloon | Tumbleweed | the game's poker table |
| Old Light Saloon | Van Horn | no poker table in the game: one is placed (`spawn`), position UNVERIFIED |
| Annesburg Saloon | Annesburg | no poker table in the game: one is placed (`spawn`), position UNVERIFIED |

Strawberry has no saloon, so it has no table. The five game tables use the chair positions from RINGOcasino
(see `CREDITS.md`). For a table without a `seats` list, the client looks for a poker table prop
(`Config.TableModels`) within `findRadius` of its coords and puts six seats around it (`Config.Ring`). A table with
`spawn` places that model itself (only on each player's PC) when no table prop is there, with a chair at each seat.
Check the two placed tables in game and move them in `config.lua` if they stand in the wrong spot.

## Playing
Walk up to the table and hold Left Alt (MULTItarget): pick **Play poker**. When MULTItarget is not running, a
hold-**J** prompt shows within `Config.PromptDistance` (2.5 m) of the table instead (`Config.Interact = 'auto'`,
`'target'` or `'prompt'`). The buy-in screen shows the blinds, the buy-in range and your cash; pick an amount with the
slider or the arrows and press **Sit down**. You take the free chair closest to you and sit down.

The table screen shows the table, the board, the pot, every seat (name, chips, bet, last action, dealer button)
and your own cards with the name of your hand. On your turn: **Fold**, **Check** / **Call**, **Bet** / **Raise to**
(slider, Min, Half pot, Pot, or type the amount) and **All in**. A bar shows the time left.
Keys: F fold, C check or call, R or Enter bet or raise, Left / Right change the amount, Esc gives the mouse back to
the game (to talk, look around); **X** (`Config.FocusKey`) brings it back to the table.
**Sit out** skips hands without leaving, **Add chips** tops up between hands (up to the table's buy-in maximum),
**Leave table** cashes out.

## Rules (all on the server)
- No-limit Texas Hold'em, 2 to 6 players (`Config.MaxPlayers`, or `maxPlayers` per table; never more than the
  table's chairs). The dealer button moves one player each hand. Small and big blind; heads-up the button posts
  the small blind and acts first before the flop.
- Betting rounds before the flop, on the flop, the turn and the river. Check, call, bet, raise, fold, all in.
  The smallest bet is the big blind; a raise must be at least as big as the last full bet or raise. An all-in for
  less than a full raise does not let players who already acted raise again.
- Side pots for every all-in; the part of a bet nobody could match goes back. When nobody can bet any more, all
  cards are shown and the board is dealt out.
- Showdown: best five of seven cards, every tie and kicker counted; split pots share equally, an odd cent goes to
  the first winner left of the button.
- The deck is shuffled on the server (Fisher-Yates). A client only ever gets its own hole cards and what everyone
  may see (other players' cards only at the showdown).
- Turn timer `Config.TurnSeconds` (30): when it runs out the player checks if he can, else folds. After
  `Config.TimeoutsToSitOut` (2) missed turns in a row he sits out. A player who sits out (or has no chips) for
  `Config.SitOutMinutes` (10) is stood up and cashed out.
- Players who sit down during a hand play from the next one.
- Leaving, walking away from the table, dying or disconnecting mid-hand folds the hand; the chips left are cashed
  out. Chips of a player who disconnected are paid back when the character next loads.
- Buy-in, adding chips and every action: the player must be at the table (`Config.MaxUseDistance`, OneSync), alive,
  and have the cash (`Config.Currency`, through MULTIcore's money functions, cash being an item in MULTIinventory).
- Rake: off (`Config.Rake.Percent = 0`). When on, the house takes that percent of each pot that saw a flop, up to
  `Config.Rake.Cap`, paid to nobody or to a MULTIbank job account (`Config.Rake.Account`).
- A crash or restart loses nothing: `multipoker_chips` keeps every stack (the one at the start of a running hand,
  so a hand cut off by a crash is called off). What is there is paid back as cash when MULTIpoker starts again
  for players in the game, or when the character next loads.

## Config
- `config.lua`: money, stakes, rake, timing, interaction, distance, seats and table props, blips (off), spam guard,
  the tables. Every option is commented with its default.
- In game (MULTIadmin, Settings page): seconds per turn, rake percent, rake cap.
- Words: `locales/` (32 languages). Looks: `html/custom.css`.

## Exports (server)
| Export | Returns |
|---|---|
| `Sit(src, tableName, seat, amount)` | `true` / `false, err`. Seats a player with `amount` dollars of chips (taken from his cash) |
| `Leave(src)` | bool. Stands the player up and cashes out his chips |
| `Action(src, action, amount?)` | `true` / `false, err`. `action`: `fold`, `check`, `call`, `raise` (`amount` = dollars to raise to), `allin` |
| `IsSeated(src)` | bool |
| `GetPlayerTable(src)` | `{ table, seat, chips, sitOut }` or nil (chips in dollars) |
| `GetTables()` | `{ { name, label, coords, max, players, smallBlind, bigBlind, minBuyIn, maxBuyIn, playing } }` |
| `IsReady()` | bool |

Errors: `not_ready`, `no_table`, `no_player`, `seated`, `dead`, `too_far`, `bad_amount`, `table_full`, `no_money`,
`not_seated`, `in_hand`, `too_many`, `not_your_turn`, `cant_check`, `cant_raise`, `raise_too_small`, `no_chips`,
`busy`, `failed`.

Server events: `MULTIpoker:ready`, `MULTIpoker:seated (src, table, seat, cents)`, `MULTIpoker:left (src, table, cents, reason)`,
`MULTIpoker:handStarted (table, hand)`, `MULTIpoker:handEnded (table, hand, results)`.
Client exports: `IsSeated()`, `GetSeat()`.
