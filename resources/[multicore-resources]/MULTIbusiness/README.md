# MULTIbusiness

Player-owned shops for MULTIcore servers. A player buys a storefront in a town, stocks it from the satchel, sets a
price for each item and buy orders, and hires staff. Customers buy and sell at the counter on a store screen in the
base-game look (the one MULTIstores uses). Money customers pay goes into the shop's till, not to the owner. NPC
customers buy now and then, within limits. Part of MULTIcore, GPL v3 (see `CREDITS.md`).

## Setup
1. `server.cfg`, after MULTIinventory (and MULTIstores, for NPC sales):
   ```
   ensure MULTIinventory
   ensure MULTIstores
   ensure MULTIbusiness
   ```
2. Tables are made on start (`CREATE TABLE IF NOT EXISTS`):
   - `multibusiness_shops` (`shop`, `owner`, `owner_name`, `name`, `till`, `bought_at`, `paid_until`): one row per owned business;
   - `multibusiness_stock` (`shop`, `item`, `stock`, `price`): what is on the shelves, and its price (`NULL` = not for sale);
   - `multibusiness_orders` (`shop`, `item`, `price`, `wanted`): buy orders;
   - `multibusiness_staff` (`shop`, `citizenid`, `name`, `can_stock`, `can_prices`, `can_till`): employees and their rights;
   - `multibusiness_ledger` (`id`, `shop`, `at`, `kind`, `item`, `amount`, `total`, `who`): what happened, kept `Config.Ledger.KeepDays` days.
3. Check the counter spots in `config/shops.lua` in game. They are door positions taken from MULTIdoors' door list and
   are marked `UNVERIFIED`; move each to where you want the counter.
4. Item pictures come from MULTIinventory's `Config.ImagePaths` (or set `Config.ImagePaths` here).

## Storefronts
| Id | Town | Price | Upkeep a week |
|---|---|---|---|
| `val-east` | Valentine | $600 | $15 |
| `rho-east` | Rhodes | $650 | $15 |
| `sd-north` | Saint Denis | $900 | $20 |
| `sd-west` | Saint Denis | $850 | $20 |
| `blk-main` | Blackwater | $750 | $15 |
| `str-main` | Strawberry | $500 | $15 |
| `ann-main` | Annesburg | $450 | $15 |

A storefront for sale has a blip "... (for sale)"; an owned shop has a blip with its name (`Config.Blips`).

## Using it
- **Buying a business.** Walk to the counter and hold Left Alt (MULTItarget), pick **Shop counter**. When MULTItarget
  is not running, a hold-**J** prompt shows instead (`Config.Interact`). A storefront for sale asks if you want to buy it,
  with its price and upkeep. One business per character (`Config.MaxPerCharacter`).
- **Customers.** At an owned shop the counter opens the store screen: a **For sale** tab with the owner's goods, and
  a **Sell** tab when the shop has buy orders for something you carry. Keys: Up / Down pick a row, Left / Right change
  the amount, Tab changes the tab, Enter buys or sells, Esc closes. Walking away closes the screen.
- **Owner and staff.** The same screen has a **Manage** button (key M). The manage screen has five sections
  (Tab or click to switch, Esc goes back to the store screen):
  - **Stock**: put stacks from your satchel on the shelf (with a price, or none to stock without selling), change a
    price, take stock off the shelf, take items back. Shows which items NPC customers will buy.
  - **Buy orders**: "buy item X at price Y, up to Z". Paid from the till; what is bought goes into stock.
  - **Till**: deposit and withdraw cash, and the ledger (sales, NPC sales, purchases, stock moves, upkeep).
  - **Staff** (owner): hire a player by server id (they must stand next to you and accept), give or take the rights
    Stock, Prices and Till, fire.
  - **Business**: rename the shop (owner), upkeep with a bar of the time paid for, pay upkeep from cash (owner) or the
    till (Till right), sell the business to a nearby player (owner), sell it back to the market (owner).

## Rules (all checked on the server)
- The screen must be open for that player, and the player must stand at the counter (`Config.MaxUseDistance`, OneSync).
- Stock is kept per item name. Only plain stacks can be stocked or sold to a shop: no weapons, no cash, no unique items,
  no items with their own data (serials, letters ...). Decaying items need `Config.Stock.MinQuality`; they are sold as new.
  `Config.Stock.Blacklist` keeps items out of every shop.
- Buying: stock, the buyer's money (`Config.Currency`, cents allowed) and room in the satchel (`CanAdd`) are checked
  before anything moves. If the satchel refuses the item after the money is taken, the money is given back. The money
  goes into the till (at most `Config.MaxTill`).
- Selling to a shop: only items with an open buy order, at most what the order still wants, what the till can pay and
  `Config.MaxStockPerItem`.
- Prices: from $0.01 to `Config.MaxPrice`. A shop holds at most `Config.MaxLines` different items (stock and orders).
- Rights: **Stock** moves goods on and off the shelf. **Prices** sets prices and buy orders (a buy order is paid from
  the till, so give it only to people you trust with the till). **Till** deposits, withdraws and pays upkeep from the till.
  The owner has every right; only the owner hires, fires, renames, sells or gives up the business.
- Upkeep (`Config.Upkeep`): every `PeriodDays` days the business owes `Amount` (a shop may set its own `upkeep`). When it
  is due it is taken from the till if the till has enough (`AutoFromTill`). The owner can pay up to `MaxPrepaid` periods
  ahead. An online owner is reminded while it is unpaid. Still unpaid `GraceDays` days after the due date, the business
  goes back to the market: owner, staff, stock, buy orders, till and ledger are gone. While upkeep is off, nothing is owed.
- Selling to a player: the buyer must stand within `Config.TransferDistance`, accept the offer and pay. The seller gets
  the price and the till; stock and buy orders go with the business; staff are let go. Offers end after `Config.OfferSeconds`.
- Selling back to the market: all stock must be taken back first. Pays `Config.SellBackPercent` of the price plus the till.
- NPC customers (`Config.NpcSales`): every `IntervalMinutes` each shop has `Chance` percent of an NPC sale, at most
  `MaxPerHour` an hour, `MaxAmount` units each. Only items that MULTIstores also sells, priced at or below `PriceCap` times
  the lowest MULTIstores price (with its price multiplier), so a shop cannot turn store goods into more money than the
  stores ask. Without MULTIstores running there are no NPC sales. `WhenOwner` limits them to an owner who is online or away.
  Not while upkeep is overdue.

## Admin
- `/businessreset <shop id>` takes a business back to the market (ace `Config.Admin.Ace` or MULTIcore permission
  `Config.Admin.RsgPermission`; also from the server console).
- `/businesslist` prints every shop, its owner, till and upkeep date to the server console.
- MULTIadmin, Settings page: businesses per character, sell-back share, upkeep on / amount / grace days, NPC sales
  on / chance / most per hour / price cap. Changed live; `config.lua` stays the default.

## Config
- `config.lua`: money, owning, stocking, upkeep, NPC sales, staff and offers, interaction, distance, blips, ledger,
  spam guard, admin. Every option is commented with its default.
- `config/shops.lua`: the storefronts (id, town, price, optional upkeep, counter coords, optional distance / blip / enabled).
- Words: `locales/` (32 languages). Looks: `html/custom.css` (shop screen classes `.mb-*`, manage screen `.bz-*`).

## Exports (server)
| Export | Returns |
|---|---|
| `IsReady()` | bool |
| `GetBusiness(id)` | `{ id, label, town, coords, price, owner, ownerName, till, paidUntil, upkeep, items, orders, staff }` or nil |
| `GetBusinesses()` | `{ { id, label, town, coords, price, owner } }` |
| `GetOwnedBy(citizenid)` | list of shop ids |
| `Repossess(id, reason?)` | bool. Takes a business back to the market (call from a thread) |
| `OpenShop(src, id)`, `CloseShop(src)` | `true` / `false, err` (`no_shop`, `not_owned`, `no_player`, `too_far`) |

Server events: `MULTIbusiness:ready`, `MULTIbusiness:opened / closed (src, shop)`,
`MULTIbusiness:purchased (src, shop, price)`, `MULTIbusiness:bought / sold (src, shop, item, amount, total)`,
`MULTIbusiness:npcSale (shop, item, amount, total)`, `MULTIbusiness:hired / fired (shop, citizenid)`,
`MULTIbusiness:transferred (shop, fromCitizenid, toCitizenid, price)`, `MULTIbusiness:repossessed (shop, citizenid, reason)`.
Client exports: `IsOpen()`, `Close()`.
