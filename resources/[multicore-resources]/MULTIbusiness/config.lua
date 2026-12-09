-- ============================================================
-- MULTIbusiness settings (part of MULTIcore by RINGO (RINGOscripting), GPL v3)
-- Player-owned shops. The storefronts are in config/shops.lua.
-- A player buys a storefront, stocks it from the satchel, sets a price per
-- item and buy orders, and hires staff. Customers pay into the shop's till,
-- not to the owner. Prices are dollars with cents.
-- ============================================================
Config = {}

Config.Locale = ''                  -- default '' (language for this script; empty = MULTIcore's language (MULTIConfig.Language), else English)
Config.Debug = false                -- default false (prints every sale, purchase and till change to the server console)

---------------------------------
-- money
---------------------------------
Config.Currency = 'cash'            -- default 'cash' (MULTIcore money type players pay with and are paid in)
Config.CurrencySign = '$'           -- default '$' (money sign on the screens)
Config.MaxPerPurchase = 100         -- default 100 (most of one item bought or sold at once)
Config.MaxPrice = 5000.00           -- default 5000.00 (highest price an owner may set for one item, sell price or buy order)
Config.MaxTill = 100000.00          -- default 100000.00 (most money one till may hold; deposits and sales stop above it)

---------------------------------
-- owning a business
---------------------------------
Config.MaxPerCharacter = 1          -- default 1 (businesses one character may own at the same time; 0 = no limit)
Config.SellBackPercent = 50         -- default 50 (selling the business back to the market pays this share of its price, plus the till)
Config.NameMaxLength = 32           -- default 32 (longest shop name an owner may set)
Config.MaxLines = 60                -- default 60 (most different items one shop may hold, stock and buy orders together)
Config.MaxStockPerItem = 1000       -- default 1000 (most of one item a shop may hold)

---------------------------------
-- stocking from the satchel
---------------------------------
-- Stock is kept per item name, not per stack. So only plain stacks can be stocked:
-- no weapons, no cash, no items with their own data (serials, letters, keys ...).
-- Items that decay (info.quality) are taken when good enough and sold as new.
Config.Stock = {
    MinQuality = 75,                -- default 75 (a decaying item needs at least this quality to be stocked or sold to a shop)
    Blacklist = {                   -- default {} (item names that may never be stocked or bought by a shop)
        -- ['moonshine'] = true,
    },
}

---------------------------------
-- weekly upkeep (tax)
---------------------------------
-- Each business owes `Amount` every `PeriodDays`. It is taken from the till by itself
-- when `AutoFromTill` is on and the till has enough; the owner can also pay ahead in the
-- manage screen. A business still unpaid `GraceDays` after the due date goes back to the
-- market: owner, staff, stock, buy orders and the till are gone.
Config.Upkeep = {
    Enabled = true,                 -- default true (false = no upkeep, a business is kept for ever)
    Amount = 15.00,                 -- default 15.00 (dollars per period; a shop may set its own `upkeep` in config/shops.lua)
    PeriodDays = 7,                 -- default 7 (days in one period)
    GraceDays = 3,                  -- default 3 (days after the due date before the business is taken back)
    AutoFromTill = true,            -- default true (the upkeep is taken from the till by itself when it is due)
    MaxPrepaid = 4,                 -- default 4 (most periods an owner may pay ahead)
    CheckEveryMinutes = 10,         -- default 10 (how often upkeep is looked at)
    WarnEveryMinutes = 60,          -- default 60 (an online owner with unpaid upkeep is reminded this often)
}

---------------------------------
-- NPC customers
---------------------------------
-- Now and then an NPC buys something in stock. Only items that MULTIstores also sells,
-- priced at or below `PriceCap` times the lowest MULTIstores price, are bought, so a shop
-- cannot turn store goods into more money than the stores ask for them.
Config.NpcSales = {
    Enabled = true,                 -- default true (false = only players buy)
    IntervalMinutes = 10,           -- default 10 (minutes between two chances of a sale, per shop)
    Chance = 20,                    -- default 20 (percent chance of a sale each interval)
    MaxPerHour = 3,                 -- default 3 (most NPC sales per shop in one hour)
    MaxAmount = 3,                  -- default 3 (most units one NPC buys at once)
    PriceCap = 1.0,                 -- default 1.0 (only items priced at or below this times the MULTIstores price; above 1.0 a shop can earn from store goods)
    WhenOwner = 'any',              -- default 'any' ('any' = always; 'online' = only while the owner is online; 'offline' = only while the owner is away)
    NotifyOwner = true,             -- default true (an online owner is told about each NPC sale)
    PriceRefreshMinutes = 30,       -- default 30 (how often the MULTIstores prices are read again)
}

---------------------------------
-- staff and handing over
---------------------------------
Config.Staff = {
    Max = 3,                        -- default 3 (employees per business)
    HireDistance = 5.0,             -- default 5.0 (metres: the player hired must stand this close to the owner)
}
Config.TransferDistance = 5.0       -- default 5.0 (metres: the buyer must stand this close to the owner)
Config.OfferSeconds = 60            -- default 60 (a job offer or sale offer is withdrawn after this long)

---------------------------------
-- how players use a counter
---------------------------------
Config.Interact = 'auto'            -- default 'auto' ('auto' = MULTItarget when it runs, else hold-key prompts; 'target' = MULTItarget on the counter; 'prompt' = hold-key prompt)
Config.PromptKey = 'J'              -- default 'J' (key name from MULTIcore's shared/keybinds.lua; prompt mode only)
Config.PromptDistance = 2.0         -- default 2.0 (metres from the counter at which the prompt shows; prompt mode only)
Config.TargetIcon = 'fas fa-shop'   -- default 'fas fa-shop' (MULTItarget icon; target mode only)
Config.TargetRadius = 1.2           -- default 1.2 (size of the MULTItarget sphere on the counter; target mode only)
Config.TargetDistance = 2.5         -- default 2.5 (how close the player must stand to use the target; target mode only)

-- The server re-checks every action at the counter: the player must stand this close
-- to it (needs OneSync, which MULTIcore servers run).
Config.ServerDistanceCheck = true   -- default true (false only when OneSync is off)
Config.MaxUseDistance = 6.0         -- default 6.0 (metres from the counter; a shop may set its own `distance`)
Config.CheckIntervalMs = 1000       -- default 1000 (ms between client checks for walking away from an open screen)

---------------------------------
-- blips
---------------------------------
Config.Blips = {
    Enabled = true,                 -- default true
    ShowForSale = true,             -- default true (storefronts for sale have a blip)
    ShowOwned = true,               -- default true (owned shops have a blip with their name)
    Style = 1664425300,             -- default 1664425300 (BlipAddForCoords style; the value RSG v2 scripts use) -- UNVERIFIED locally
    Sprite = 'blip_shop_store',     -- default 'blip_shop_store' (blip texture of owned shops)
    ForSaleSprite = 'blip_shop_store', -- default 'blip_shop_store' (blip texture of storefronts for sale)
    Scale = 0.2,                    -- default 0.2
}

---------------------------------
-- ledger
---------------------------------
Config.Ledger = {
    Show = 40,                      -- default 40 (latest entries shown in the manage screen)
    KeepDays = 30,                  -- default 30 (older entries are deleted at start)
}

---------------------------------
-- spam guard
---------------------------------
Config.RateLimit = {
    Calls = 8,                      -- default 8 (at most this many shop actions ...)
    WindowMs = 3000,                -- default 3000 (... in this many ms, per player)
}

---------------------------------
-- item pictures
---------------------------------
Config.ImagePaths = nil             -- default nil (nil = use MULTIinventory's Config.ImagePaths; or a list of nui:// folders)

---------------------------------
-- admin
---------------------------------
Config.Admin = {
    Ace = 'multi_admin',            -- default 'multi_admin' (ace permission that may use the admin command)
    RsgPermission = 'admin',        -- default 'admin' (MULTIcore permission group that may use it too; '' = ace only)
    Command = 'businessreset',      -- default 'businessreset' (/businessreset <shop id> takes a business back to the market)
    ListCommand = 'businesslist',   -- default 'businesslist' (/businesslist prints every shop, its owner and till)
}
