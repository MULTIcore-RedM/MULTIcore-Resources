-- ============================================================
-- MULTIbusiness :: player-owned shops (server)
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
--
-- A business is a storefront from config/shops.lua that a character owns.
-- Its stock, prices, buy orders, staff and till are kept here and in MySQL.
-- Every action is checked on the server: the screen must be open for that
-- player, the player must stand at the counter (OneSync), permissions,
-- stock, money and room in the satchel are checked before anything moves.
-- Items move through MULTIinventory (CanAdd / AddItem / RemoveItem) and
-- money through MULTIcore (Player.Functions.AddMoney / RemoveMoney), the
-- same way MULTIstores does it. Customers pay into the till, not to the owner.
-- ============================================================

MB = MB or {}
local RSGCore = exports['rsg-core']:GetCoreObject()
local MI = exports.MULTIinventory

MB.Shops = {}           -- id -> shop
MB.Sessions = {}        -- src -> { id = shop id, manage = true when the manage screen is open }
MB.ready = false        -- true once the database is read and MULTIinventory is ready

local busy = {}
local calls = {}
local offers = {}       -- offer id -> { kind = 'hire' | 'sale', from, fromCid, to, toCid, shop, perms, price, expires }
local offerSeq = 0
local defs = {}         -- item name -> item definition, or false (not registered)
local storePrices = {}  -- item name -> lowest MULTIstores price (with its price multiplier)
local storePricesAt = 0

local DAY = 86400
local PLAIN_INFO = { quality = true, lastUpdate = true }   -- the only item info a stocked stack may carry

local function dbg(...)
    if Config.Debug then print('[MULTIbusiness]', ...) end
end
local function warn(msg) print(('^3[MULTIbusiness] %s^7'):format(msg)) end

local function round2(n) return math.floor((tonumber(n) or 0) * 100 + 0.5) / 100 end
local function money(n) return ('%s%.2f'):format(Config.CurrencySign or '$', n or 0) end

local function posInt(v, max)
    v = tonumber(v)
    if not v or v ~= v or v < 1 or v ~= math.floor(v) then return nil end
    if max and v > max then return nil end
    return v
end

--- A price an owner may set: at least one cent, at most Config.MaxPrice. → number | nil
local function validPrice(v)
    v = tonumber(v)
    if not v or v ~= v or v < 0.01 or v > (tonumber(Config.MaxPrice) or 5000) then return nil end
    return round2(v)
end

--- An amount of money moved in or out of a till. → number | nil
local function validMoney(v)
    v = tonumber(v)
    if not v or v ~= v or v < 0.01 or v > (tonumber(Config.MaxTill) or 100000) then return nil end
    return round2(v)
end

local function notify(src, key, kind, ...)
    exports.MULTIcore:Notify(src, { text = _L(key, ...), title = _L('title'), type = kind or 'info' })
end
MB.Notify = notify

-- ------------------------------------------------------------
-- players
-- ------------------------------------------------------------
local function playerOf(src) return RSGCore.Functions.GetPlayer(tonumber(src) or -1) end
local function citizenOf(P) return P and P.PlayerData and P.PlayerData.citizenid or nil end

local function nameOf(P)
    if not P then return '?' end
    local c = P.PlayerData.charinfo or {}
    local n = (((c.firstname or '') .. ' ' .. (c.lastname or '')):gsub('^%s+', ''):gsub('%s+$', ''))
    if n == '' then n = GetPlayerName(P.PlayerData.source) or '?' end
    return n
end

local function cashOf(P) return P and tonumber(P.Functions.GetMoney(Config.Currency)) or 0 end

local function onlineByCitizen(cid)
    if not cid then return nil end
    return RSGCore.Functions.GetPlayerByCitizenId(cid)
end

local function playerInv(src)
    local ok, id = pcall(function() return MI:PlayerInv(src) end)
    return ok and id or nil
end

local function rateLimited(src)
    local now = GetGameTimer()
    local keep = {}
    for _, t in ipairs(calls[src] or {}) do
        if now - t < Config.RateLimit.WindowMs then keep[#keep + 1] = t end
    end
    calls[src] = keep
    if #keep >= Config.RateLimit.Calls then return true end
    keep[#keep + 1] = now
    return false
end

local function nearShop(src, shop)
    if not Config.ServerDistanceCheck then return true end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - shop.coords) <= (shop.distance or Config.MaxUseDistance)
end

local function nearPlayer(a, b, dist)
    if not Config.ServerDistanceCheck then return true end
    local pa, pb = GetPlayerPed(a), GetPlayerPed(b)
    if not pa or pa == 0 or not pb or pb == 0 then return false end
    return #(GetEntityCoords(pa) - GetEntityCoords(pb)) <= dist
end

local function locked(src, fn, ...)
    if not src then return false, 'no_player' end
    if busy[src] then return false, 'busy' end
    busy[src] = true
    local ok, a, b, c, d = pcall(fn, src, ...)
    busy[src] = nil
    if not ok then
        print(('^1[MULTIbusiness] %s^7'):format(tostring(a)))
        return false, 'failed'
    end
    return a, b, c, d
end

-- ------------------------------------------------------------
-- items
-- ------------------------------------------------------------
local function itemDef(name)
    if type(name) ~= 'string' or name == '' then return nil end
    local d = defs[name]
    if d == nil then
        d = MI:GetItemDef(name) or false
        if d then defs[name] = d end   -- an unknown name is asked again later (items may be registered late)
    end
    return d or nil
end

local function itemView(name)
    local d = itemDef(name) or {}
    return d.label or name, d.image or (name .. '.png'), d.description or d.desc or '', tonumber(d.weight) or 0
end

--- May this item be stocked or bought by a shop? → def | nil, err
local function stockable(name)
    if type(name) ~= 'string' or name == '' or #name > 100 then return nil, 'unknown_item' end
    local def = itemDef(name:lower()) or itemDef(name)
    if not def then return nil, 'unknown_item' end
    local n = def.name or name:lower()
    if (Config.Stock.Blacklist or {})[n] then return nil, 'not_allowed_item' end
    if def.type == 'weapon' or n:lower():find('^weapon_') then return nil, 'not_allowed_item' end
    if def.unique then return nil, 'not_allowed_item' end
    local ok, isMoney = pcall(function() return MI:IsMoneyItem(n) end)
    if ok and isMoney then return nil, 'not_allowed_item' end
    return def
end

--- Is this satchel stack plain enough to become stock? → true | false, err
local function stackOk(stack)
    local info = type(stack.info) == 'table' and stack.info or {}
    for k in pairs(info) do
        if not PLAIN_INFO[k] then return false, 'unique_item' end
    end
    local q = tonumber(info.quality)
    if q and q < (tonumber(Config.Stock.MinQuality) or 0) then return false, 'quality_low' end
    return true
end

-- ------------------------------------------------------------
-- shops
-- ------------------------------------------------------------
local function shopLabel(shop)
    if shop.name and shop.name ~= '' then return shop.name end
    return _L('shop_default', _L('town_' .. tostring(shop.town)))
end
MB.Label = shopLabel

local function period() return math.max(1, tonumber(Config.Upkeep.PeriodDays) or 7) * DAY end
local function upkeepOf(shop) return round2(tonumber(shop.upkeep) or tonumber(Config.Upkeep.Amount) or 0) end
local function upkeepOn(shop) return Config.Upkeep.Enabled == true and upkeepOf(shop) > 0 end
local function overdue(shop) return upkeepOn(shop) and os.time() >= (shop.paidUntil or 0) end

local function permsOf(shop, cid)
    if not shop.owner or not cid then return nil end
    if shop.owner == cid then return { owner = true, stock = true, prices = true, till = true } end
    local s = shop.staff[cid]
    if s then return { owner = false, stock = s.stock == true, prices = s.prices == true, till = s.till == true } end
    return nil
end

local function countOwned(cid)
    local n = 0
    for _, s in pairs(MB.Shops) do
        if cid and s.owner == cid then n = n + 1 end
    end
    return n
end

local function countStaff(shop)
    local n = 0
    for _ in pairs(shop.staff) do n = n + 1 end
    return n
end

--- Different item names a shop holds, stock lines and buy orders together.
local function countLines(shop)
    local seen, n = {}, 0
    for name in pairs(shop.items) do seen[name] = true n = n + 1 end
    for name in pairs(shop.orders) do
        if not seen[name] then n = n + 1 end
    end
    return n
end

local function stockOf(shop, name)
    local it = shop.items[name]
    return it and it.stock or 0
end

local function blank(shop)
    shop.owner, shop.ownerName, shop.name = nil, '', ''
    shop.till, shop.boughtAt, shop.paidUntil = 0, 0, 0
    shop.items, shop.orders, shop.staff, shop.ledger = {}, {}, {}, {}
    shop.npcWindow, shop.npcCount, shop.npcRollAt, shop.warnedAt = 0, 0, os.time(), 0
end

-- ------------------------------------------------------------
-- tables
-- ------------------------------------------------------------
local function createTables()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `multibusiness_shops` (
          `shop` VARCHAR(64) NOT NULL,
          `owner` VARCHAR(50) NOT NULL,
          `owner_name` VARCHAR(100) NOT NULL DEFAULT '',
          `name` VARCHAR(100) NOT NULL DEFAULT '',
          `till` DECIMAL(12,2) NOT NULL DEFAULT 0,
          `bought_at` INT UNSIGNED NOT NULL DEFAULT 0,
          `paid_until` INT UNSIGNED NOT NULL DEFAULT 0,
          PRIMARY KEY (`shop`),
          KEY `idx_owner` (`owner`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `multibusiness_stock` (
          `shop` VARCHAR(64) NOT NULL,
          `item` VARCHAR(100) NOT NULL,
          `stock` INT NOT NULL DEFAULT 0,
          `price` DECIMAL(10,2) NULL DEFAULT NULL,
          PRIMARY KEY (`shop`, `item`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `multibusiness_orders` (
          `shop` VARCHAR(64) NOT NULL,
          `item` VARCHAR(100) NOT NULL,
          `price` DECIMAL(10,2) NOT NULL DEFAULT 0,
          `wanted` INT NOT NULL DEFAULT 0,
          PRIMARY KEY (`shop`, `item`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `multibusiness_staff` (
          `shop` VARCHAR(64) NOT NULL,
          `citizenid` VARCHAR(50) NOT NULL,
          `name` VARCHAR(100) NOT NULL DEFAULT '',
          `can_stock` TINYINT(1) NOT NULL DEFAULT 1,
          `can_prices` TINYINT(1) NOT NULL DEFAULT 0,
          `can_till` TINYINT(1) NOT NULL DEFAULT 0,
          PRIMARY KEY (`shop`, `citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `multibusiness_ledger` (
          `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
          `shop` VARCHAR(64) NOT NULL,
          `at` INT UNSIGNED NOT NULL DEFAULT 0,
          `kind` VARCHAR(16) NOT NULL DEFAULT '',
          `item` VARCHAR(100) NOT NULL DEFAULT '',
          `amount` INT NOT NULL DEFAULT 0,
          `total` DECIMAL(12,2) NOT NULL DEFAULT 0,
          `who` VARCHAR(100) NOT NULL DEFAULT '',
          PRIMARY KEY (`id`),
          KEY `idx_shop` (`shop`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
end

local function saveShop(shop)
    if not shop.owner then return end
    MySQL.prepare([[INSERT INTO `multibusiness_shops` (`shop`, `owner`, `owner_name`, `name`, `till`, `bought_at`, `paid_until`)
        VALUES (?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE `owner` = VALUES(`owner`), `owner_name` = VALUES(`owner_name`),
        `name` = VALUES(`name`), `till` = VALUES(`till`), `bought_at` = VALUES(`bought_at`), `paid_until` = VALUES(`paid_until`)]],
        { shop.id, shop.owner, shop.ownerName or '', shop.name or '', round2(shop.till), shop.boughtAt or 0, shop.paidUntil or 0 })
end

--- Saves one stock line; a line with no stock and no price is deleted.
local function saveItem(shop, name)
    local it = shop.items[name]
    if it and it.stock <= 0 and not it.price then
        shop.items[name] = nil
        it = nil
    end
    if not it then
        MySQL.prepare('DELETE FROM `multibusiness_stock` WHERE `shop` = ? AND `item` = ?', { shop.id, name })
        return
    end
    MySQL.prepare('INSERT INTO `multibusiness_stock` (`shop`, `item`, `stock`, `price`) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE `stock` = VALUES(`stock`), `price` = VALUES(`price`)',
        { shop.id, name, it.stock, it.price })
end

--- Saves one buy order; a filled or removed order is deleted.
local function saveOrder(shop, name)
    local o = shop.orders[name]
    if o and o.wanted <= 0 then
        shop.orders[name] = nil
        o = nil
    end
    if not o then
        MySQL.prepare('DELETE FROM `multibusiness_orders` WHERE `shop` = ? AND `item` = ?', { shop.id, name })
        return
    end
    MySQL.prepare('INSERT INTO `multibusiness_orders` (`shop`, `item`, `price`, `wanted`) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE `price` = VALUES(`price`), `wanted` = VALUES(`wanted`)',
        { shop.id, name, o.price, o.wanted })
end

local function saveStaff(shop, cid)
    local s = shop.staff[cid]
    if not s then
        MySQL.prepare('DELETE FROM `multibusiness_staff` WHERE `shop` = ? AND `citizenid` = ?', { shop.id, cid })
        return
    end
    MySQL.prepare('INSERT INTO `multibusiness_staff` (`shop`, `citizenid`, `name`, `can_stock`, `can_prices`, `can_till`) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE `name` = VALUES(`name`), `can_stock` = VALUES(`can_stock`), `can_prices` = VALUES(`can_prices`), `can_till` = VALUES(`can_till`)',
        { shop.id, cid, s.name or '', s.stock and 1 or 0, s.prices and 1 or 0, s.till and 1 or 0 })
end

--- Deletes every row of a shop (called from threads: waits, so a new owner's rows are never deleted after they are written).
local function wipeRows(id)
    MySQL.query.await('DELETE FROM `multibusiness_shops` WHERE `shop` = ?', { id })
    MySQL.query.await('DELETE FROM `multibusiness_stock` WHERE `shop` = ?', { id })
    MySQL.query.await('DELETE FROM `multibusiness_orders` WHERE `shop` = ?', { id })
    MySQL.query.await('DELETE FROM `multibusiness_staff` WHERE `shop` = ?', { id })
    MySQL.query.await('DELETE FROM `multibusiness_ledger` WHERE `shop` = ?', { id })
end

--- One ledger line: kind = sale, npc, bought, stock, take, deposit, withdraw, upkeep, purchase, transfer.
local function ledger(shop, kind, item, amount, total, who)
    local e = { at = os.time(), kind = kind, item = item or '', amount = math.floor(tonumber(amount) or 0), total = round2(total), who = who or '' }
    table.insert(shop.ledger, 1, e)
    local keep = math.max(1, tonumber(Config.Ledger.Show) or 40)
    while #shop.ledger > keep do table.remove(shop.ledger) end
    MySQL.insert('INSERT INTO `multibusiness_ledger` (`shop`, `at`, `kind`, `item`, `amount`, `total`, `who`) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { shop.id, e.at, e.kind, e.item, e.amount, e.total, e.who })
end

local function loadDb()
    createTables()
    local keepDays = tonumber(Config.Ledger.KeepDays) or 30
    if keepDays > 0 then
        MySQL.query.await('DELETE FROM `multibusiness_ledger` WHERE `at` < ?', { os.time() - keepDays * DAY })
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `multibusiness_shops`') or {}) do
        local shop = MB.Shops[r.shop]
        if shop then
            shop.owner = r.owner
            shop.ownerName = r.owner_name or ''
            shop.name = r.name or ''
            shop.till = round2(r.till)
            shop.boughtAt = tonumber(r.bought_at) or 0
            shop.paidUntil = tonumber(r.paid_until) or 0
        else
            warn(('business "%s" is in the database but not in config/shops.lua (or turned off): its data is kept, it is not loaded'):format(tostring(r.shop)))
        end
    end
    local function owned(id) return MB.Shops[id] and MB.Shops[id].owner end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `multibusiness_stock`') or {}) do
        if owned(r.shop) then
            MB.Shops[r.shop].items[r.item] = { name = r.item, stock = math.max(0, tonumber(r.stock) or 0), price = r.price ~= nil and validPrice(r.price) or nil }
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `multibusiness_orders`') or {}) do
        if owned(r.shop) and (tonumber(r.wanted) or 0) > 0 then
            MB.Shops[r.shop].orders[r.item] = { name = r.item, price = round2(r.price), wanted = math.floor(tonumber(r.wanted)) }
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `multibusiness_staff`') or {}) do
        if owned(r.shop) then
            MB.Shops[r.shop].staff[r.citizenid] = {
                cid = r.citizenid, name = r.name or '',
                stock = tonumber(r.can_stock) == 1, prices = tonumber(r.can_prices) == 1, till = tonumber(r.can_till) == 1,
            }
        end
    end
    local keep = math.max(1, tonumber(Config.Ledger.Show) or 40)
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `multibusiness_ledger` ORDER BY `id` DESC') or {}) do
        local shop = owned(r.shop) and MB.Shops[r.shop]
        if shop and #shop.ledger < keep then
            shop.ledger[#shop.ledger + 1] = { at = tonumber(r.at) or 0, kind = r.kind, item = r.item or '', amount = tonumber(r.amount) or 0, total = round2(r.total), who = r.who or '' }
        end
    end
end

-- ------------------------------------------------------------
-- MULTIstores prices (NPC sales may not ask more than PriceCap times these)
-- ------------------------------------------------------------
local function refreshStorePrices()
    storePricesAt = os.time()
    if GetResourceState('MULTIstores') ~= 'started' then
        storePrices = {}
        return
    end
    local ok, list = pcall(function() return exports.MULTIstores:GetStores() end)
    if not ok or type(list) ~= 'table' then return end
    local mult = 1.0
    local okm, m = pcall(function() return exports.MULTIcore:GetSetting('MULTIstores.PriceMultiplier') end)
    if okm and tonumber(m) then mult = tonumber(m) end
    local low = {}
    for _, s in ipairs(list) do
        local okS, st = pcall(function() return exports.MULTIstores:GetStore(s.name) end)
        if okS and type(st) == 'table' then
            for _, e in ipairs(st.items or {}) do
                local p = tonumber(e.price)
                if p and p > 0 then
                    p = p * mult
                    if not low[e.name] or p < low[e.name] then low[e.name] = p end
                end
            end
        end
    end
    storePrices = low
    local n = 0
    for _ in pairs(low) do n = n + 1 end
    dbg(('%d MULTIstores prices read for NPC sales'):format(n))
end

AddEventHandler('MULTIstores:ready', function() SetTimeout(1000, refreshStorePrices) end)

-- ------------------------------------------------------------
-- what the screens show
-- ------------------------------------------------------------
local function publicList()
    local out = {}
    for id, s in pairs(MB.Shops) do
        out[id] = { label = shopLabel(s), owned = s.owner ~= nil, price = s.price }
    end
    return out
end

local function pushPublic(target)
    TriggerClientEvent('MULTIbusiness:client:public', target or -1, publicList())
end
MB.PushPublic = pushPublic

local function byLabel(a, b) return a.label < b.label end

--- The player's stacks this shop has a buy order for: { slot, name, label, image, amount, price, max, tooPoor, why }.
local function sellList(src, shop)
    local out = {}
    if not next(shop.orders) then return out end
    local pid = playerInv(src)
    local inv = pid and MI:Get(pid)
    if type(inv) ~= 'table' or type(inv.items) ~= 'table' then return out end
    for slot, s in pairs(inv.items) do
        local o = shop.orders[s.name]
        if o and o.wanted > 0 then
            local ok, why = stackOk(s)
            local label, image = itemView(s.name)
            local max = math.min(tonumber(s.amount) or 1, o.wanted, math.floor((shop.till + 1e-9) / o.price),
                (tonumber(Config.MaxStockPerItem) or 1000) - stockOf(shop, s.name), Config.MaxPerPurchase)
            out[#out + 1] = {
                slot = tonumber(s.slot) or tonumber(slot), name = s.name, label = label, image = image,
                amount = tonumber(s.amount) or 1, price = o.price, max = math.max(0, max), wanted = o.wanted,
                tooPoor = (not ok) or nil, why = why and _L('err_' .. why) or nil,
            }
        end
    end
    table.sort(out, function(a, b) return a.slot < b.slot end)
    return out
end

--- Everything the shop screen (customers) needs for this player.
function MB.State(src, shop)
    local P = playerOf(src)
    local items = {}
    for name, it in pairs(shop.items) do
        if it.price then
            local label, image, desc, weight = itemView(name)
            items[#items + 1] = {
                i = name, name = name, label = label, desc = desc, image = image,
                price = it.price, stock = it.stock, category = 'goods', weight = weight,
            }
        end
    end
    table.sort(items, byLabel)
    return {
        name = shop.id, label = shopLabel(shop), typeLabel = _L('ui_run_by', shop.ownerName or ''),
        cash = cashOf(P), items = items, categories = { { key = 'goods', label = _L('ui_for_sale') } },
        sell = sellList(src, shop), buys = next(shop.orders) ~= nil,
        canManage = permsOf(shop, citizenOf(P)) ~= nil,
    }
end

--- Everything the manage screen (owner and staff) needs.
function MB.ManageState(src, shop)
    local P = playerOf(src)
    local perms = permsOf(shop, citizenOf(P)) or {}
    local now = os.time()
    local items, orders, satchel, staff, led = {}, {}, {}, {}, {}
    for name, it in pairs(shop.items) do
        local label, image = itemView(name)
        local sp = storePrices[name]
        items[#items + 1] = { name = name, label = label, image = image, stock = it.stock, price = it.price,
            npc = (sp and it.price and it.price <= sp * (tonumber(Config.NpcSales.PriceCap) or 1.0) + 1e-9) or false }
    end
    table.sort(items, byLabel)
    for name, o in pairs(shop.orders) do
        local label, image = itemView(name)
        orders[#orders + 1] = { name = name, label = label, image = image, price = o.price, wanted = o.wanted, stock = stockOf(shop, name) }
    end
    table.sort(orders, byLabel)
    if perms.stock then
        local pid = playerInv(src)
        local inv = pid and MI:Get(pid)
        if type(inv) == 'table' and type(inv.items) == 'table' then
            for slot, s in pairs(inv.items) do
                if stockable(s.name) then
                    local ok, why = stackOk(s)
                    local label, image = itemView(s.name)
                    satchel[#satchel + 1] = {
                        slot = tonumber(s.slot) or tonumber(slot), name = s.name, label = label, image = image,
                        amount = tonumber(s.amount) or 1, listed = shop.items[s.name] ~= nil,
                        why = (not ok) and _L('err_' .. why) or nil,
                    }
                end
            end
            table.sort(satchel, function(a, b) return a.slot < b.slot end)
        end
    end
    if perms.owner then
        for cid, s in pairs(shop.staff) do
            staff[#staff + 1] = { cid = cid, name = s.name, stock = s.stock, prices = s.prices, till = s.till }
        end
        table.sort(staff, function(a, b) return a.name < b.name end)
    end
    if perms.till then
        for _, e in ipairs(shop.ledger) do
            local label = e.item ~= '' and (itemView(e.item)) or ''
            led[#led + 1] = { at = e.at, kind = e.kind, label = label, amount = e.amount, total = e.total, who = e.who }
        end
    end
    return {
        id = shop.id, label = shopLabel(shop), town = _L('town_' .. tostring(shop.town)), owner = shop.ownerName,
        perms = perms, till = round2(shop.till), cash = cashOf(P), price = shop.price,
        sellBack = round2(shop.price * (tonumber(Config.SellBackPercent) or 0) / 100),
        name = shop.name or '', nameMax = Config.NameMaxLength, maxPrice = Config.MaxPrice, maxTill = Config.MaxTill,
        maxStaff = Config.Staff.Max, maxLines = Config.MaxLines, lines = countLines(shop), maxStock = Config.MaxStockPerItem,
        npc = { enabled = Config.NpcSales.Enabled == true, cap = tonumber(Config.NpcSales.PriceCap) or 1.0 },
        upkeep = {
            enabled = upkeepOn(shop), amount = upkeepOf(shop), left = (shop.paidUntil or 0) - now,
            period = period(), grace = math.max(0, tonumber(Config.Upkeep.GraceDays) or 0) * DAY,
            maxAhead = math.max(1, tonumber(Config.Upkeep.MaxPrepaid) or 1) * period(), auto = Config.Upkeep.AutoFromTill == true,
        },
        items = items, orders = orders, satchel = satchel, staff = staff, ledger = led,
    }
end

--- Sends the open screen (shop or manage) to one player again.
function MB.Push(src)
    local s = MB.Sessions[src]
    if not s then return end
    local shop = MB.Shops[s.id]
    if not shop or not shop.owner then
        MB.CloseShop(src)
        return
    end
    if s.manage and not permsOf(shop, citizenOf(playerOf(src))) then s.manage = false end
    if s.manage then
        TriggerClientEvent('MULTIbusiness:client:manage', src, MB.ManageState(src, shop))
    else
        TriggerClientEvent('MULTIbusiness:client:state', src, MB.State(src, shop))
    end
end

--- Sends the new state to everyone who has this shop open (but `skip`, who gets it in the answer).
function MB.Refresh(shop, skip)
    for src, s in pairs(MB.Sessions) do
        if s.id == shop.id and src ~= skip then MB.Push(src) end
    end
end

-- ------------------------------------------------------------
-- open / close
-- ------------------------------------------------------------
function MB.CloseShop(src)
    src = tonumber(src)
    if not src or not MB.Sessions[src] then return false end
    local id = MB.Sessions[src].id
    MB.Sessions[src] = nil
    TriggerClientEvent('MULTIbusiness:client:close', src)
    TriggerEvent('MULTIbusiness:closed', src, id)
    return true
end

--- Opens a shop's screen for a player at its counter. → true | false, err
function MB.OpenShop(src, id)
    src = tonumber(src)
    local shop = MB.Shops[id or '']
    if not src or not shop then return false, 'no_shop' end
    if not shop.owner then return false, 'not_owned' end
    if not playerOf(src) then return false, 'no_player' end
    if not nearShop(src, shop) then return false, 'too_far' end
    MB.Sessions[src] = { id = shop.id, manage = false }
    TriggerClientEvent('MULTIbusiness:client:open', src, MB.State(src, shop), shop.coords, shop.distance or Config.MaxUseDistance)
    TriggerEvent('MULTIbusiness:opened', src, shop.id)
    return true
end

--- The shop this player has open, re-checked. → shop, nil, Player | nil, err
local function openShopOf(src, id)
    local shop = MB.Shops[id or '']
    if not shop then return nil, 'no_shop' end
    local s = MB.Sessions[src]
    if not s or s.id ~= shop.id then return nil, 'not_open' end
    if not shop.owner then return nil, 'not_owned' end
    local P = playerOf(src)
    if not P then return nil, 'no_player' end
    if not nearShop(src, shop) then return nil, 'too_far' end
    return shop, nil, P
end

-- ------------------------------------------------------------
-- buying a business
-- ------------------------------------------------------------
local function doPurchase(src, id)
    local shop = MB.Shops[id or '']
    if not shop then return false, 'no_shop' end
    if shop.owner then return false, 'already_owned' end
    local P = playerOf(src)
    if not P then return false, 'no_player' end
    if not nearShop(src, shop) then return false, 'too_far' end
    local cid = citizenOf(P)
    local max = tonumber(Config.MaxPerCharacter) or 1
    if max > 0 and countOwned(cid) >= max then return false, 'limit_owned' end
    local price = round2(shop.price)
    if price > 0 and (cashOf(P) < price or not P.Functions.RemoveMoney(Config.Currency, price, 'business ' .. shop.id)) then
        return false, 'no_money'
    end
    blank(shop)
    shop.owner, shop.ownerName = cid, nameOf(P)
    shop.boughtAt = os.time()
    shop.paidUntil = shop.boughtAt + period()
    saveShop(shop)
    ledger(shop, 'purchase', '', 0, price, shop.ownerName)
    pushPublic()
    dbg(('%s bought business %s for %s'):format(src, shop.id, money(price)))
    TriggerEvent('MULTIbusiness:purchased', src, shop.id, price)
    return true, nil, { label = shopLabel(shop), price = price }
end

--- Takes a business back to the market: owner, staff, stock, orders, till and ledger are gone.
--- reason: 'upkeep', 'admin', 'released' or a script's own word. Call from a thread. → true | false
function MB.Repossess(id, reason)
    local shop = MB.Shops[id or '']
    if not shop or not shop.owner then return false end
    local old = shop.owner
    local label = shopLabel(shop)
    for src, s in pairs(MB.Sessions) do
        if s.id == shop.id then MB.CloseShop(src) end
    end
    for oid, o in pairs(offers) do
        if o.shop == shop.id then offers[oid] = nil end
    end
    blank(shop)
    wipeRows(shop.id)
    pushPublic()
    local P = onlineByCitizen(old)
    if P and reason ~= 'released' then
        notify(P.PlayerData.source, reason == 'upkeep' and 'lost_upkeep' or 'lost_admin', 'error', label)
    end
    print(('[MULTIbusiness] business %s (%s) went back to the market (%s)'):format(shop.id, label, tostring(reason)))
    TriggerEvent('MULTIbusiness:repossessed', shop.id, old, reason)
    return true
end

-- ------------------------------------------------------------
-- customers: buy / sell
-- ------------------------------------------------------------
local function doBuy(src, id, name, amount)
    local shop, err, P = openShopOf(src, id)
    if not shop then return false, err end
    local it = type(name) == 'string' and shop.items[name] or nil
    if not it or not it.price then return false, 'not_for_sale' end
    amount = posInt(amount, Config.MaxPerPurchase)
    if not amount then return false, 'bad_amount' end
    if amount > it.stock then return false, 'out_of_stock' end
    local total = round2(it.price * amount)
    if shop.till + total > (tonumber(Config.MaxTill) or 100000) then return false, 'till_full' end
    local pid = playerInv(src)
    if not pid then return false, 'no_player' end
    local can, cerr = MI:CanAdd(pid, name, amount)
    if not can then return false, cerr or 'no_space' end
    if cashOf(P) < total or not P.Functions.RemoveMoney(Config.Currency, total, 'business ' .. shop.id) then
        return false, 'no_money'
    end
    if not MI:AddItem(pid, name, amount, nil, nil, 'business ' .. shop.id) then
        P.Functions.AddMoney(Config.Currency, total, 'business refund ' .. shop.id)
        return false, 'no_space'
    end
    it.stock = it.stock - amount
    saveItem(shop, name)
    shop.till = round2(shop.till + total)
    saveShop(shop)
    ledger(shop, 'sale', name, amount, total, nameOf(P))
    MB.Refresh(shop, src)
    local label = itemView(name)
    dbg(('%s bought %dx %s at %s for %s'):format(src, amount, name, shop.id, money(total)))
    TriggerEvent('MULTIbusiness:bought', src, shop.id, name, amount, total)
    return true, nil, { name = name, label = label, amount = amount, total = total }
end

local function doSell(src, id, slot, amount)
    local shop, err, P = openShopOf(src, id)
    if not shop then return false, err end
    local pid = playerInv(src)
    if not pid then return false, 'no_player' end
    slot = posInt(slot)
    local stack = slot and MI:GetSlot(pid, slot)
    if type(stack) ~= 'table' then return false, 'no_item' end
    local name = stack.name
    local o = shop.orders[name]
    if not o or o.wanted <= 0 then return false, 'not_bought' end
    local _, serr = stockable(name)
    if serr then return false, serr end
    local ok, why = stackOk(stack)
    if not ok then return false, why end
    amount = posInt(amount, Config.MaxPerPurchase)
    if not amount then return false, 'bad_amount' end
    if amount > (tonumber(stack.amount) or 0) then return false, 'no_item' end
    if amount > o.wanted then return false, 'order_full' end
    if stockOf(shop, name) + amount > (tonumber(Config.MaxStockPerItem) or 1000) then return false, 'shop_full' end
    local total = round2(o.price * amount)
    if total <= 0 then return false, 'not_bought' end
    if total > shop.till + 1e-9 then return false, 'till_empty' end
    if not MI:RemoveItem(pid, name, amount, slot, nil, 'sold to business ' .. shop.id) then return false, 'no_item' end
    shop.till = round2(shop.till - total)
    P.Functions.AddMoney(Config.Currency, total, 'business ' .. shop.id)
    o.wanted = o.wanted - amount
    saveOrder(shop, name)
    local it = shop.items[name] or { name = name, stock = 0, price = nil }
    it.stock = it.stock + amount
    shop.items[name] = it
    saveItem(shop, name)
    saveShop(shop)
    ledger(shop, 'bought', name, amount, total, nameOf(P))
    MB.Refresh(shop, src)
    local label = itemView(name)
    dbg(('%s sold %dx %s to %s for %s'):format(src, amount, name, shop.id, money(total)))
    TriggerEvent('MULTIbusiness:sold', src, shop.id, name, amount, total)
    return true, nil, { name = name, label = label, amount = amount, total = total }
end

--- Buys `amount` of item `name` from the business the player has open. → true, nil, info | false, err
function MB.Buy(src, id, name, amount) return locked(tonumber(src), doBuy, id, name, amount) end
--- Sells `amount` from the player's satchel slot to the business the player has open. → true, nil, info | false, err
function MB.Sell(src, id, slot, amount) return locked(tonumber(src), doSell, id, slot, amount) end

-- ------------------------------------------------------------
-- offers (hire, sale of the business)
-- ------------------------------------------------------------
local function pendingOfferFor(target)
    local now = os.time()
    for oid, o in pairs(offers) do
        if o.expires < now then offers[oid] = nil
        elseif o.to == target then return true end
    end
    return false
end

local function makeOffer(o, title, text)
    offerSeq = offerSeq + 1
    o.id = offerSeq
    o.expires = os.time() + math.max(10, tonumber(Config.OfferSeconds) or 60)
    offers[o.id] = o
    TriggerClientEvent('MULTIbusiness:client:offer', o.to, { id = o.id, title = title, text = text })
end

--- A nearby player another player can make an offer to. → src, Player | nil, err
local function offerTarget(src, target, dist)
    target = tonumber(target)
    if not target or target == src then return nil, 'bad_player' end
    local TP = playerOf(target)
    if not TP then return nil, 'bad_player' end
    if not nearPlayer(src, target, dist) then return nil, 'player_far' end
    if pendingOfferFor(target) then return nil, 'offer_pending' end
    return target, TP
end

local function doAnswer(src, oid, yes)
    local o = offers[tonumber(oid) or -1]
    if not o or o.to ~= src then return false, 'offer_expired' end
    offers[o.id] = nil
    if o.expires < os.time() then return false, 'offer_expired' end
    local FP = playerOf(o.from)
    local shop = MB.Shops[o.shop]
    if not yes then
        if FP then notify(o.from, 'offer_declined', 'error', nameOf(playerOf(src))) end
        return true, nil, 'declined'
    end
    if not FP or not shop or shop.owner ~= o.fromCid or citizenOf(FP) ~= o.fromCid then return false, 'offer_expired' end
    local TP = playerOf(src)
    if not TP or citizenOf(TP) ~= o.toCid then return false, 'offer_expired' end
    local dist = o.kind == 'hire' and Config.Staff.HireDistance or Config.TransferDistance
    if not nearPlayer(src, o.from, dist) then return false, 'player_far' end
    local cid = o.toCid
    if o.kind == 'hire' then
        if shop.owner == cid or shop.staff[cid] then return false, 'already_staff' end
        if countStaff(shop) >= (tonumber(Config.Staff.Max) or 0) then return false, 'staff_full' end
        shop.staff[cid] = { cid = cid, name = nameOf(TP), stock = o.perms.stock, prices = o.perms.prices, till = o.perms.till }
        saveStaff(shop, cid)
        notify(o.from, 'hired_owner', 'success', nameOf(TP))
        notify(src, 'hired_staff', 'success', shopLabel(shop))
        MB.Refresh(shop)
        TriggerEvent('MULTIbusiness:hired', shop.id, cid)
        return true, nil, 'hired'
    end
    -- sale of the business
    local max = tonumber(Config.MaxPerCharacter) or 1
    if max > 0 and countOwned(cid) >= max then return false, 'limit_owned' end
    local price = round2(o.price)
    if price > 0 and (cashOf(TP) < price or not TP.Functions.RemoveMoney(Config.Currency, price, 'business bought ' .. shop.id)) then
        return false, 'no_money'
    end
    if price > 0 then FP.Functions.AddMoney(Config.Currency, price, 'business sold ' .. shop.id) end
    -- the till goes to the seller; stock and buy orders stay with the business; staff are let go
    local tillOut = round2(shop.till)
    if tillOut > 0 then FP.Functions.AddMoney(Config.Currency, tillOut, 'business till ' .. shop.id) end
    shop.till = 0
    for scid in pairs(shop.staff) do
        shop.staff[scid] = nil
        saveStaff(shop, scid)
    end
    local fromName = shop.ownerName
    shop.owner, shop.ownerName = cid, nameOf(TP)
    shop.boughtAt = os.time()
    saveShop(shop)
    ledger(shop, 'transfer', '', 0, price, fromName .. ' > ' .. shop.ownerName)
    pushPublic()
    notify(o.from, 'transfer_seller', 'success', shopLabel(shop), money(price), money(tillOut))
    notify(src, 'transfer_buyer', 'success', shopLabel(shop), money(price))
    MB.Refresh(shop)
    TriggerEvent('MULTIbusiness:transferred', shop.id, o.fromCid, cid, price)
    return true, nil, 'transferred'
end

-- ------------------------------------------------------------
-- manage actions (owner and staff)
-- each: function(src, P, shop, perms, data) → ok, err, doneKey, doneArgs
-- ------------------------------------------------------------
local ACT = {}

ACT.stock_add = function(src, P, shop, perms, d)
    if not perms.stock then return false, 'no_permission' end
    local pid = playerInv(src)
    if not pid then return false, 'no_player' end
    local slot = posInt(d.slot)
    local stack = slot and MI:GetSlot(pid, slot)
    if type(stack) ~= 'table' then return false, 'no_item' end
    local name = stack.name
    local _, serr = stockable(name)
    if serr then return false, serr end
    local ok, why = stackOk(stack)
    if not ok then return false, why end
    local amount = posInt(d.amount, tonumber(stack.amount) or 0)
    if not amount then return false, 'bad_amount' end
    local it = shop.items[name]
    if not it and not shop.orders[name] and countLines(shop) >= (tonumber(Config.MaxLines) or 60) then return false, 'too_many_lines' end
    if stockOf(shop, name) + amount > (tonumber(Config.MaxStockPerItem) or 1000) then return false, 'shop_full' end
    local price
    if d.price ~= nil and d.price ~= '' then
        if not perms.prices then return false, 'no_permission' end
        price = validPrice(d.price)
        if not price then return false, 'bad_price' end
    end
    if not MI:RemoveItem(pid, name, amount, slot, nil, 'stocked business ' .. shop.id) then return false, 'no_item' end
    it = shop.items[name] or { name = name, stock = 0, price = nil }
    it.stock = it.stock + amount
    if price then it.price = price end
    shop.items[name] = it
    saveItem(shop, name)
    ledger(shop, 'stock', name, amount, 0, nameOf(P))
    return true, nil, 'done_stocked', { amount, (itemView(name)) }
end

ACT.stock_take = function(src, P, shop, perms, d)
    if not perms.stock then return false, 'no_permission' end
    local name = type(d.name) == 'string' and d.name or ''
    local it = shop.items[name]
    if not it then return false, 'no_line' end
    local amount = posInt(d.amount, it.stock)
    if not amount then return false, 'bad_amount' end
    local pid = playerInv(src)
    if not pid then return false, 'no_player' end
    local can, cerr = MI:CanAdd(pid, name, amount)
    if not can then return false, cerr or 'no_space' end
    if not MI:AddItem(pid, name, amount, nil, nil, 'taken from business ' .. shop.id) then return false, 'no_space' end
    it.stock = it.stock - amount
    saveItem(shop, name)
    ledger(shop, 'take', name, amount, 0, nameOf(P))
    return true, nil, 'done_taken', { amount, (itemView(name)) }
end

ACT.price_set = function(src, P, shop, perms, d)
    if not perms.prices then return false, 'no_permission' end
    local name = type(d.name) == 'string' and d.name or ''
    local it = shop.items[name]
    if not it then return false, 'no_line' end
    if d.price == nil or d.price == '' or d.price == false then
        it.price = nil
        saveItem(shop, name)
        return true, nil, 'done_unlisted', { (itemView(name)) }
    end
    local price = validPrice(d.price)
    if not price then return false, 'bad_price' end
    it.price = price
    saveItem(shop, name)
    return true, nil, 'done_price', { (itemView(name)), money(price) }
end

ACT.order_set = function(src, P, shop, perms, d)
    if not perms.prices then return false, 'no_permission' end
    local def, serr = stockable(type(d.name) == 'string' and d.name:gsub('^%s+', ''):gsub('%s+$', '') or '')
    if not def then return false, serr end
    local name = def.name
    local price = validPrice(d.price)
    if not price then return false, 'bad_price' end
    local wanted = posInt(d.wanted, tonumber(Config.MaxStockPerItem) or 1000)
    if not wanted then return false, 'bad_amount' end
    if not shop.orders[name] and not shop.items[name] and countLines(shop) >= (tonumber(Config.MaxLines) or 60) then return false, 'too_many_lines' end
    shop.orders[name] = { name = name, price = price, wanted = wanted }
    saveOrder(shop, name)
    return true, nil, 'done_order', { wanted, (itemView(name)), money(price) }
end

ACT.order_remove = function(src, P, shop, perms, d)
    if not perms.prices then return false, 'no_permission' end
    local name = type(d.name) == 'string' and d.name or ''
    if not shop.orders[name] then return false, 'no_line' end
    shop.orders[name] = nil
    saveOrder(shop, name)
    return true, nil, 'done_order_removed', { (itemView(name)) }
end

ACT.till_deposit = function(src, P, shop, perms, d)
    if not perms.till then return false, 'no_permission' end
    local amount = validMoney(d.amount)
    if not amount then return false, 'bad_amount' end
    if shop.till + amount > (tonumber(Config.MaxTill) or 100000) then return false, 'till_full' end
    if cashOf(P) < amount or not P.Functions.RemoveMoney(Config.Currency, amount, 'business deposit ' .. shop.id) then return false, 'no_money' end
    shop.till = round2(shop.till + amount)
    saveShop(shop)
    ledger(shop, 'deposit', '', 0, amount, nameOf(P))
    return true, nil, 'done_deposit', { money(amount) }
end

ACT.till_withdraw = function(src, P, shop, perms, d)
    if not perms.till then return false, 'no_permission' end
    local amount = validMoney(d.amount)
    if not amount then return false, 'bad_amount' end
    if amount > shop.till + 1e-9 then return false, 'till_empty' end
    shop.till = round2(shop.till - amount)
    saveShop(shop)
    P.Functions.AddMoney(Config.Currency, amount, 'business withdraw ' .. shop.id)
    ledger(shop, 'withdraw', '', 0, amount, nameOf(P))
    return true, nil, 'done_withdraw', { money(amount) }
end

ACT.upkeep_pay = function(src, P, shop, perms, d)
    local fromTill = d.from == 'till'
    if fromTill and not perms.till then return false, 'no_permission' end
    if not fromTill and not perms.owner then return false, 'no_permission' end
    if not upkeepOn(shop) then return false, 'no_upkeep' end
    local amount = upkeepOf(shop)
    local maxAhead = math.max(1, tonumber(Config.Upkeep.MaxPrepaid) or 1) * period()
    if shop.paidUntil - os.time() >= maxAhead then return false, 'prepaid_max' end
    if fromTill then
        if amount > shop.till + 1e-9 then return false, 'till_empty' end
        shop.till = round2(shop.till - amount)
    elseif cashOf(P) < amount or not P.Functions.RemoveMoney(Config.Currency, amount, 'business upkeep ' .. shop.id) then
        return false, 'no_money'
    end
    shop.paidUntil = shop.paidUntil + period()
    shop.warnedAt = 0
    saveShop(shop)
    ledger(shop, 'upkeep', '', 0, amount, nameOf(P))
    return true, nil, 'done_upkeep', { money(amount) }
end

ACT.rename = function(src, P, shop, perms, d)
    if not perms.owner then return false, 'no_permission' end
    local name = tostring(d.name or ''):gsub('[%c<>]', ''):gsub('%s+', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    local len = utf8.len(name)
    if not len or len > (tonumber(Config.NameMaxLength) or 32) then return false, 'bad_name' end
    shop.name = name
    saveShop(shop)
    pushPublic()
    return true, nil, 'done_renamed', { shopLabel(shop) }
end

ACT.staff_hire = function(src, P, shop, perms, d)
    if not perms.owner then return false, 'no_permission' end
    if countStaff(shop) >= (tonumber(Config.Staff.Max) or 0) then return false, 'staff_full' end
    local target, TP = offerTarget(src, d.id, Config.Staff.HireDistance)
    if not target then return false, TP end
    local tcid = citizenOf(TP)
    if tcid == shop.owner or shop.staff[tcid] then return false, 'already_staff' end
    local p = { stock = d.stock == true, prices = d.prices == true, till = d.till == true }
    makeOffer({ kind = 'hire', from = src, fromCid = shop.owner, to = target, toCid = tcid, shop = shop.id, perms = p },
        _L('offer_hire_title'), _L('offer_hire_text', nameOf(P), shopLabel(shop)))
    return true, nil, 'done_offer_sent', { nameOf(TP) }
end

ACT.staff_set = function(src, P, shop, perms, d)
    if not perms.owner then return false, 'no_permission' end
    local s = type(d.cid) == 'string' and shop.staff[d.cid] or nil
    if not s then return false, 'no_staff' end
    s.stock, s.prices, s.till = d.stock == true, d.prices == true, d.till == true
    saveStaff(shop, s.cid)
    return true, nil, 'done_staff_set', { s.name }
end

ACT.staff_fire = function(src, P, shop, perms, d)
    if not perms.owner then return false, 'no_permission' end
    local s = type(d.cid) == 'string' and shop.staff[d.cid] or nil
    if not s then return false, 'no_staff' end
    shop.staff[s.cid] = nil
    saveStaff(shop, s.cid)
    local SP = onlineByCitizen(s.cid)
    if SP then notify(SP.PlayerData.source, 'fired_staff', 'error', shopLabel(shop)) end
    TriggerEvent('MULTIbusiness:fired', shop.id, s.cid)
    return true, nil, 'done_fired', { s.name }
end

ACT.transfer = function(src, P, shop, perms, d)
    if not perms.owner then return false, 'no_permission' end
    local price = tonumber(d.price)
    if not price or price ~= price or price < 0 or price > 1000000 then return false, 'bad_price' end
    price = round2(price)
    local target, TP = offerTarget(src, d.id, Config.TransferDistance)
    if not target then return false, TP end
    local tcid = citizenOf(TP)
    local max = tonumber(Config.MaxPerCharacter) or 1
    if max > 0 and countOwned(tcid) >= max then return false, 'limit_owned_other' end
    makeOffer({ kind = 'sale', from = src, fromCid = shop.owner, to = target, toCid = tcid, shop = shop.id, price = price },
        _L('offer_sale_title'), _L('offer_sale_text', nameOf(P), shopLabel(shop), money(price)))
    return true, nil, 'done_offer_sent', { nameOf(TP) }
end

ACT.release = function(src, P, shop, perms, d)
    if not perms.owner then return false, 'no_permission' end
    for _, it in pairs(shop.items) do
        if it.stock > 0 then return false, 'stock_not_empty' end
    end
    local label = shopLabel(shop)
    local pay = round2(shop.price * (tonumber(Config.SellBackPercent) or 0) / 100 + shop.till)
    MB.Repossess(shop.id, 'released')
    if pay > 0 then P.Functions.AddMoney(Config.Currency, pay, 'business sold back') end
    return true, nil, 'done_released', { label, money(pay) }, true
end

local function doManage(src, id, action, data)
    local shop, err, P = openShopOf(src, id)
    if not shop then return false, err end
    local perms = permsOf(shop, citizenOf(P))
    if not perms then return false, 'no_permission' end
    local fn = ACT[action]
    if not fn then return false, 'failed' end
    local ok, aerr, key, args, closed = fn(src, P, shop, perms, type(data) == 'table' and data or {})
    if ok and not closed then MB.Refresh(shop, src) end
    if ok then dbg(('%s %s at %s'):format(src, action, shop.id)) end
    return ok, aerr, key, args
end

-- ------------------------------------------------------------
-- client requests
-- ------------------------------------------------------------
lib.callback.register('MULTIbusiness:public', function()
    return publicList()
end)

lib.callback.register('MULTIbusiness:open', function(src, id)
    if type(id) ~= 'string' or rateLimited(src) then return false end
    if not MB.ready then return false end
    local shop = MB.Shops[id]
    if not shop then return false end
    if not nearShop(src, shop) then
        notify(src, 'err_too_far', 'error')
        return false
    end
    if not shop.owner then
        local P = playerOf(src)
        return {
            forSale = true, label = shopLabel(shop), price = money(shop.price),
            upkeep = upkeepOn(shop) and money(upkeepOf(shop)) or nil, days = Config.Upkeep.PeriodDays,
            grace = Config.Upkeep.GraceDays,
            limit = (tonumber(Config.MaxPerCharacter) or 1) > 0 and countOwned(citizenOf(P)) >= (tonumber(Config.MaxPerCharacter) or 1),
        }
    end
    local ok, err = MB.OpenShop(src, id)
    if not ok then notify(src, 'err_' .. tostring(err), 'error') end
    return ok
end)

lib.callback.register('MULTIbusiness:purchase', function(src, id)
    if type(id) ~= 'string' or rateLimited(src) then return false end
    local ok, err, info = locked(src, doPurchase, id)
    if ok then
        notify(src, 'bought_business', 'success', info.label, money(info.price))
    else
        notify(src, 'err_' .. tostring(err), 'error')
    end
    return ok == true
end)

lib.callback.register('MULTIbusiness:buy', function(src, id, name, amount)
    if rateLimited(src) then return { ok = false, err = 'busy' } end
    local ok, err, info = MB.Buy(src, id, name, amount)
    if ok then
        notify(src, 'bought', 'success', info.amount, info.label, money(info.total))
    else
        notify(src, 'err_' .. tostring(err), 'error')
    end
    local s = MB.Sessions[src]
    local shop = s and MB.Shops[s.id]
    return { ok = ok == true, err = err, state = shop and shop.owner and MB.State(src, shop) or nil }
end)

lib.callback.register('MULTIbusiness:sell', function(src, id, slot, amount)
    if rateLimited(src) then return { ok = false, err = 'busy' } end
    local ok, err, info = MB.Sell(src, id, slot, amount)
    if ok then
        notify(src, 'sold', 'money', info.amount, info.label, money(info.total))
    else
        notify(src, 'err_' .. tostring(err), 'error')
    end
    local s = MB.Sessions[src]
    local shop = s and MB.Shops[s.id]
    return { ok = ok == true, err = err, state = shop and shop.owner and MB.State(src, shop) or nil }
end)

-- from the shop screen to the manage screen and back
lib.callback.register('MULTIbusiness:mode', function(src, id, manage)
    if rateLimited(src) then return nil end
    local shop, err, P = openShopOf(src, id)
    if not shop then
        notify(src, 'err_' .. tostring(err), 'error')
        return nil
    end
    if manage and not permsOf(shop, citizenOf(P)) then
        notify(src, 'err_no_permission', 'error')
        return nil
    end
    MB.Sessions[src].manage = manage == true
    if manage then return { mode = 'manage', state = MB.ManageState(src, shop) } end
    return { mode = 'shop', state = MB.State(src, shop) }
end)

lib.callback.register('MULTIbusiness:manage', function(src, id, action, data)
    if rateLimited(src) then return { ok = false, msg = _L('err_busy') } end
    if type(action) ~= 'string' then return { ok = false, msg = _L('err_failed') } end
    local ok, err, key, args = locked(src, doManage, id, action, data)
    local msg
    if ok then msg = _L(key or 'done', table.unpack(args or {})) else msg = _L('err_' .. tostring(err)) end
    local s = MB.Sessions[src]
    local shop = s and MB.Shops[s.id]
    local state, mode
    if shop and shop.owner then
        if s.manage and permsOf(shop, citizenOf(playerOf(src))) then
            state, mode = MB.ManageState(src, shop), 'manage'
        else
            s.manage = false
            state, mode = MB.State(src, shop), 'shop'
        end
    end
    return { ok = ok == true, msg = msg, state = state, mode = mode }
end)

lib.callback.register('MULTIbusiness:answer', function(src, oid, yes)
    if rateLimited(src) then return false end
    local ok, err = locked(src, doAnswer, oid, yes == true)
    if not ok then notify(src, 'err_' .. tostring(err), 'error') end
    return ok == true
end)

RegisterNetEvent('MULTIbusiness:server:close', function()
    local src = source
    if MB.Sessions[src] then
        local id = MB.Sessions[src].id
        MB.Sessions[src] = nil
        TriggerEvent('MULTIbusiness:closed', src, id)
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    MB.Sessions[src], busy[src], calls[src] = nil, nil, nil
    for oid, o in pairs(offers) do
        if o.to == src or o.from == src then offers[oid] = nil end
    end
end)

-- an owner who logs in with unpaid upkeep is told so
local function warnOwner(P)
    local cid = citizenOf(P)
    if not cid then return end
    for _, shop in pairs(MB.Shops) do
        if shop.owner == cid and overdue(shop) then
            local left = math.max(0, shop.paidUntil + (tonumber(Config.Upkeep.GraceDays) or 0) * DAY - os.time())
            notify(P.PlayerData.source, 'upkeep_due', 'error', shopLabel(shop), money(upkeepOf(shop)), math.ceil(left / 3600))
            shop.warnedAt = os.time()
        end
    end
end

AddEventHandler('RSGCore:Server:PlayerLoaded', function(P)
    if not MB.ready or type(P) ~= 'table' then return end
    SetTimeout(10000, function()
        local fresh = playerOf(P.PlayerData and P.PlayerData.source)
        if fresh then warnOwner(fresh) end
    end)
end)

-- ------------------------------------------------------------
-- start-up
-- ------------------------------------------------------------
local function buildShops()
    local n = 0
    for _, s in ipairs(Config.Shops or {}) do
        if type(s.id) ~= 'string' or s.id == '' or #s.id > 64 or not s.coords then
            warn(('a shop in config/shops.lua has no id or coords, skipped (%s)'):format(tostring(s.id)))
        elseif MB.Shops[s.id] then
            warn(('shop id "%s" is used twice in config/shops.lua, the second is skipped'):format(s.id))
        elseif s.enabled ~= false then
            local shop = {
                id = s.id, town = s.town or '', price = round2(tonumber(s.price) or 0), upkeep = tonumber(s.upkeep),
                coords = vector3(s.coords.x, s.coords.y, s.coords.z), distance = tonumber(s.distance),
            }
            blank(shop)
            MB.Shops[s.id] = shop
            n = n + 1
        end
    end
    return n
end

CreateThread(function()
    local n = buildShops()
    loadDb()
    local t = 0
    while not (GetResourceState('MULTIinventory') == 'started' and MI:IsReady()) do
        Wait(250)
        t = t + 1
        if t == 120 then warn('waiting for MULTIinventory (ensure MULTIinventory before MULTIbusiness)') end
    end
    local owned = 0
    for _, s in pairs(MB.Shops) do
        if s.owner then owned = owned + 1 end
    end
    MB.ready = true
    pushPublic()
    print(('[MULTIbusiness] %d storefronts ready, %d owned'):format(n, owned))
    TriggerEvent('MULTIbusiness:ready')
    if GetResourceState('MULTIstores') == 'started' then refreshStorePrices() end
end)

-- upkeep: the till pays what is due, unpaid businesses go back to the market after the grace days
CreateThread(function()
    while not MB.ready do Wait(500) end
    while true do
        local now = os.time()
        for id, shop in pairs(MB.Shops) do
            if shop.owner then
                if not upkeepOn(shop) then
                    -- nothing is owed while upkeep is off: the due date moves along
                    if (shop.paidUntil or 0) < now then
                        shop.paidUntil = now
                        saveShop(shop)
                    end
                else
                    local amount = upkeepOf(shop)
                    local paid = 0
                    while Config.Upkeep.AutoFromTill and now >= shop.paidUntil and shop.till + 1e-9 >= amount and paid < 52 do
                        shop.till = round2(shop.till - amount)
                        shop.paidUntil = shop.paidUntil + period()
                        paid = paid + 1
                        ledger(shop, 'upkeep', '', 0, amount, _L('ui_till'))
                    end
                    if paid > 0 then
                        shop.warnedAt = 0
                        saveShop(shop)
                        MB.Refresh(shop)
                    end
                    local grace = math.max(0, tonumber(Config.Upkeep.GraceDays) or 0) * DAY
                    if now >= shop.paidUntil + grace then
                        MB.Repossess(id, 'upkeep')
                    elseif now >= shop.paidUntil and now - (shop.warnedAt or 0) >= (tonumber(Config.Upkeep.WarnEveryMinutes) or 60) * 60 then
                        local P = onlineByCitizen(shop.owner)
                        if P then
                            local left = math.max(0, shop.paidUntil + grace - now)
                            notify(P.PlayerData.source, 'upkeep_due', 'error', shopLabel(shop), money(amount), math.ceil(left / 3600))
                            shop.warnedAt = now
                        end
                    end
                end
            end
        end
        Wait(math.max(1, tonumber(Config.Upkeep.CheckEveryMinutes) or 10) * 60000)
    end
end)

-- NPC customers
local function npcTry(shop)
    local N = Config.NpcSales
    if overdue(shop) then return end
    local online = onlineByCitizen(shop.owner) ~= nil
    if N.WhenOwner == 'online' and not online then return end
    if N.WhenOwner == 'offline' and online then return end
    local now = os.time()
    if now - (shop.npcWindow or 0) >= 3600 then shop.npcWindow, shop.npcCount = now, 0 end
    if shop.npcCount >= (tonumber(N.MaxPerHour) or 0) then return end
    if math.random(100) > (tonumber(N.Chance) or 0) then return end
    local cap = tonumber(N.PriceCap) or 1.0
    local pool = {}
    for name, it in pairs(shop.items) do
        local sp = storePrices[name]
        if it.price and it.stock > 0 and sp and sp > 0 and it.price <= sp * cap + 1e-9 then pool[#pool + 1] = it end
    end
    if #pool == 0 then return end
    local it = pool[math.random(#pool)]
    local amount = math.random(1, math.max(1, math.min(tonumber(N.MaxAmount) or 1, it.stock)))
    local total = round2(it.price * amount)
    if shop.till + total > (tonumber(Config.MaxTill) or 100000) then return end
    it.stock = it.stock - amount
    saveItem(shop, it.name)
    shop.till = round2(shop.till + total)
    saveShop(shop)
    shop.npcCount = shop.npcCount + 1
    ledger(shop, 'npc', it.name, amount, total, _L('ui_npc_customer'))
    MB.Refresh(shop)
    local label = itemView(it.name)
    if N.NotifyOwner then
        local P = onlineByCitizen(shop.owner)
        if P then notify(P.PlayerData.source, 'npc_sale', 'money', amount, label, money(total), shopLabel(shop)) end
    end
    dbg(('NPC bought %dx %s at %s for %s'):format(amount, it.name, shop.id, money(total)))
    TriggerEvent('MULTIbusiness:npcSale', shop.id, it.name, amount, total)
end

CreateThread(function()
    while not MB.ready do Wait(500) end
    while true do
        Wait(60000)
        local now = os.time()
        for oid, o in pairs(offers) do
            if o.expires < now then offers[oid] = nil end
        end
        if Config.NpcSales.Enabled then
            if now - storePricesAt >= (tonumber(Config.NpcSales.PriceRefreshMinutes) or 30) * 60 then refreshStorePrices() end
            local every = math.max(1, tonumber(Config.NpcSales.IntervalMinutes) or 10) * 60
            for _, shop in pairs(MB.Shops) do
                if shop.owner and now - (shop.npcRollAt or 0) >= every then
                    shop.npcRollAt = now
                    local ok, err = pcall(npcTry, shop)
                    if not ok then print(('^1[MULTIbusiness] NPC sale: %s^7'):format(tostring(err))) end
                end
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src in pairs(MB.Sessions) do TriggerClientEvent('MULTIbusiness:client:close', src) end
end)

-- ------------------------------------------------------------
-- admin
-- ------------------------------------------------------------
function MB.IsAdmin(src)
    src = tonumber(src)
    if not src then return false end
    if src == 0 then return true end
    if Config.Admin.Ace and Config.Admin.Ace ~= '' and IsPlayerAceAllowed(tostring(src), Config.Admin.Ace) then return true end
    local perm = Config.Admin.RsgPermission
    if perm and perm ~= '' then
        local ok, yes = pcall(function() return RSGCore.Functions.HasPermission(src, perm) end)
        if ok and yes then return true end
    end
    return false
end

local function reply(src, key, kind, ...)
    if src == 0 then print('[MULTIbusiness] ' .. _L(key, ...)) else notify(src, key, kind, ...) end
end

if Config.Admin.Command and Config.Admin.Command ~= '' then
    RegisterCommand(Config.Admin.Command, function(src, args)
        if not MB.IsAdmin(src) then
            reply(src, 'err_no_permission', 'error')
            return
        end
        local id = args[1]
        local shop = id and MB.Shops[id]
        if not shop then
            reply(src, 'admin_no_shop', 'error', tostring(id))
            return
        end
        if not shop.owner then
            reply(src, 'admin_not_owned', 'error', id)
            return
        end
        CreateThread(function()
            MB.Repossess(id, 'admin')
            reply(src, 'admin_reset', 'success', id)
        end)
    end, false)
end

if Config.Admin.ListCommand and Config.Admin.ListCommand ~= '' then
    RegisterCommand(Config.Admin.ListCommand, function(src)
        if not MB.IsAdmin(src) then
            reply(src, 'err_no_permission', 'error')
            return
        end
        local ids = {}
        for id in pairs(MB.Shops) do ids[#ids + 1] = id end
        table.sort(ids)
        print('[MULTIbusiness] shop / owner / till / upkeep paid until')
        for _, id in ipairs(ids) do
            local s = MB.Shops[id]
            if s.owner then
                print(('  %s  "%s"  %s (%s)  till %s  paid until %s'):format(id, shopLabel(s), s.ownerName, s.owner, money(s.till), os.date('%Y-%m-%d %H:%M', s.paidUntil)))
            else
                print(('  %s  for sale at %s'):format(id, money(s.price)))
            end
        end
        if src ~= 0 then notify(src, 'admin_listed', 'info', #ids) end
    end, false)
end

-- ------------------------------------------------------------
-- exports
-- ------------------------------------------------------------
local function copyOf(s)
    local items, orders, staff = {}, {}, {}
    for name, it in pairs(s.items) do items[#items + 1] = { name = name, stock = it.stock, price = it.price } end
    for name, o in pairs(s.orders) do orders[#orders + 1] = { name = name, price = o.price, wanted = o.wanted } end
    for cid, st in pairs(s.staff) do staff[#staff + 1] = { citizenid = cid, name = st.name, stock = st.stock, prices = st.prices, till = st.till } end
    return {
        id = s.id, label = shopLabel(s), town = s.town, coords = s.coords, price = s.price, owner = s.owner, ownerName = s.ownerName,
        till = s.till, paidUntil = s.paidUntil, upkeep = upkeepOf(s), items = items, orders = orders, staff = staff,
    }
end

exports('IsReady', function() return MB.ready end)
exports('GetBusiness', function(id)
    local s = MB.Shops[id or '']
    return s and copyOf(s) or nil
end)
exports('GetBusinesses', function()
    local out = {}
    for id, s in pairs(MB.Shops) do out[#out + 1] = { id = id, label = shopLabel(s), town = s.town, coords = s.coords, price = s.price, owner = s.owner } end
    return out
end)
exports('GetOwnedBy', function(citizenid)
    local out = {}
    for id, s in pairs(MB.Shops) do
        if citizenid and s.owner == citizenid then out[#out + 1] = id end
    end
    return out
end)
exports('Repossess', function(id, reason) return MB.Repossess(id, reason or 'script') end)
exports('OpenShop', MB.OpenShop)
exports('CloseShop', MB.CloseShop)
