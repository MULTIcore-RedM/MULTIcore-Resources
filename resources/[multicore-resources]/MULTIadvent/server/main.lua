-- ============================================================
-- MULTIadvent :: server
-- The server alone decides which day it is, which doors are open and what is given.
-- Opened doors are kept per character and per year in `multiadvent_opened`.
-- Based on phils-advent by Phil. Part of MULTIcore (GPL v3).
-- ============================================================

local RSGCore = exports['rsg-core']:GetCoreObject()

local TableRef = '`multiadvent_opened`'
local DbReady = false
local Busy = {}                     -- one claim at a time per player

-- ------------------------------------------------------------
-- helpers
-- ------------------------------------------------------------
local function Debug(message)
    if Config.Debug then print('[MULTIadvent] ' .. message) end
end

local function IsAdmin(src)
    return IsPlayerAceAllowed(src, Config.AdminAce or 'multiadvent.admin')
        or IsPlayerAceAllowed(src, 'admin')
end

local function Notify(src, kind, message)
    TriggerClientEvent('ox_lib:notify', src, { title = _L('title'), description = message, type = kind })
end

local function CitizenId(src)
    local Player = RSGCore.Functions.GetPlayer(src)
    return Player and Player.PlayerData and Player.PlayerData.citizenid or nil, Player
end

--- Today on the server clock (UTC + Config.OffsetHours).
--- Returns year, day, available. In December the day is the day of the month (26-31 = the calendar is over).
--- With Config.AlwaysAvailable other months count too, the day capped at 25.
local function Today()
    local t = os.date('!*t', os.time() + math.floor((tonumber(Config.OffsetHours) or 0) * 3600))
    if t.month == 12 then return t.year, t.day, true end
    if Config.AlwaysAvailable then return t.year, math.min(t.day, 25), true end
    return t.year, t.day, false
end

local function RewardFor(day)
    return Config.Rewards and Config.Rewards[day] or { type = 'money', amount = 50 }
end

--- What the page shows for a reward (labels from the locales and MULTIcore's items).
local function DisplayReward(reward)
    if reward.type == 'item' then
        local item = RSGCore.Shared.Items and RSGCore.Shared.Items[reward.name]
        return { type = 'item', name = reward.name, count = tonumber(reward.count) or 1, label = item and item.label or reward.name }
    end
    return { type = 'money', amount = tonumber(reward.amount) or 0, label = _L('cash_label') }
end

-- ------------------------------------------------------------
-- database
-- ------------------------------------------------------------
local function CreateTable()
    MySQL.update.await(([[
        CREATE TABLE IF NOT EXISTS %s (
            `citizenid` varchar(50) NOT NULL,
            `year` smallint unsigned NOT NULL,
            `day` tinyint unsigned NOT NULL,
            `opened_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`citizenid`, `year`, `day`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]]):format(TableRef))
end

local function OpenedDays(citizenid, year)
    local rows = MySQL.query.await(('SELECT `day` FROM %s WHERE `citizenid` = ? AND `year` = ?'):format(TableRef), { citizenid, year })
    local opened = {}
    for _, row in ipairs(rows or {}) do opened[tostring(row.day)] = true end
    return opened
end

--- Claims a door. Returns true only for the one request that inserted the row.
local function Claim(citizenid, year, day)
    local affected = MySQL.update.await(('INSERT IGNORE INTO %s (`citizenid`, `year`, `day`, `opened_at`) VALUES (?, ?, ?, NOW())'):format(TableRef),
        { citizenid, year, day })
    return (tonumber(affected) or 0) > 0
end

local function Unclaim(citizenid, year, day)
    MySQL.update.await(('DELETE FROM %s WHERE `citizenid` = ? AND `year` = ? AND `day` = ?'):format(TableRef), { citizenid, year, day })
end

MySQL.ready(function()
    CreateThread(function()
        local ok, err = pcall(CreateTable)
        if not ok then
            print(('[MULTIadvent] could not create the table: %s'):format(tostring(err)))
            return
        end
        DbReady = true
        Debug('SQL ready, table multiadvent_opened')
    end)
end)

-- the calendar item comes with this script: it is added to MULTIcore's items on start
-- (skipped when a server already has an item with that name)
do
    local name = Config.Item or 'adventcalendar'
    if RSGCore.Shared.Items and not RSGCore.Shared.Items[name] then
        local ok, why = exports['MULTIcore']:AddItem(name, {
            name = name, label = 'Advent Calendar', weight = 200, type = 'item',
            image = 'adventcalendar.png', unique = false, useable = true, shouldClose = true,
            description = 'Open one door a day from the 1st to the 25th of December.', category = 'general',
        })
        if not ok then print(('[MULTIadvent] could not add the %s item: %s'):format(name, tostring(why))) end
    end
end

-- one warning line per gift item that MULTIcore does not know
CreateThread(function()
    Wait(1000)
    local items = RSGCore.Shared.Items or {}
    for day = 1, 25 do
        local reward = Config.Rewards and Config.Rewards[day]
        if reward and reward.type == 'item' and not items[reward.name] then
            print(('[MULTIadvent] warning: day %d gives item "%s", which is not in MULTIcore shared/items.lua'):format(day, tostring(reward.name)))
        end
    end
end)

-- ------------------------------------------------------------
-- open the calendar (the item)
-- ------------------------------------------------------------
local function OpenCalendar(src)
    local year, today, available = Today()
    if not available then return Notify(src, 'error', _L('m_only_december')) end
    if not DbReady then return Notify(src, 'error', _L('m_failed')) end

    local citizenid = CitizenId(src)
    if not citizenid then return end

    local ok, opened = pcall(OpenedDays, citizenid, year)
    if not ok then
        print(('[MULTIadvent] could not read opened doors: %s'):format(tostring(opened)))
        return Notify(src, 'error', _L('m_failed'))
    end
    TriggerClientEvent('MULTIadvent:client:open', src, today, opened, false)
end

RSGCore.Functions.CreateUseableItem(Config.Item or 'adventcalendar', function(source)
    OpenCalendar(source)
end)

-- ------------------------------------------------------------
-- open a door
-- ------------------------------------------------------------
local function Fail(src, kind, message)
    TriggerClientEvent('MULTIadvent:client:failed', src)
    Notify(src, kind, message)
end

local function GiveReward(src, Player, reward)
    if reward.type == 'item' then
        local itemData = RSGCore.Shared.Items and RSGCore.Shared.Items[reward.name]
        if not itemData then
            print(('[MULTIadvent] item "%s" is not in MULTIcore shared/items.lua, nothing given'):format(tostring(reward.name)))
            return false, 'm_failed'
        end
        local count = tonumber(reward.count) or 1
        if not Player.Functions.AddItem(reward.name, count) then return false, 'm_cant_carry' end
        TriggerClientEvent('rsg-inventory:client:ItemBox', src, itemData, 'add', count)
        return true
    end

    local amount = tonumber(reward.amount) or 0
    if amount <= 0 then return true end
    if Player.Functions.AddMoney('cash', amount, 'advent-calendar') == false then return false, 'm_failed' end
    return true
end

local function OpenDay(src, day)
    day = math.tointeger(tonumber(day))
    if not day or day < 1 or day > 25 then return Fail(src, 'error', _L('m_only_today')) end

    local year, today, available = Today()
    if not available then return Fail(src, 'error', _L('m_only_december')) end
    if today > 25 then return Fail(src, 'error', _L('m_over')) end
    if day ~= today then return Fail(src, 'error', _L('m_only_today')) end
    if not DbReady then return Fail(src, 'error', _L('m_failed')) end

    local citizenid, Player = CitizenId(src)
    if not citizenid then return Fail(src, 'error', _L('m_failed')) end
    -- only someone holding a calendar can open a door
    local held = Player.Functions.GetItemByName and Player.Functions.GetItemByName(Config.Item or 'adventcalendar')
    if not held or (tonumber(held.amount) or 0) < 1 then return Fail(src, 'error', _L('m_failed')) end

    local ok, claimed = pcall(Claim, citizenid, year, day)
    if not ok then
        print(('[MULTIadvent] could not save door %d for %s: %s'):format(day, citizenid, tostring(claimed)))
        return Fail(src, 'error', _L('m_failed'))
    end
    if not claimed then return Fail(src, 'inform', _L('m_already')) end

    local reward = RewardFor(day)
    local gaveOk, given, reason = pcall(GiveReward, src, Player, reward)
    if not gaveOk then
        print(('[MULTIadvent] error giving door %d to %s: %s'):format(day, citizenid, tostring(given)))
        given, reason = false, 'm_failed'
    end
    if not given then
        pcall(Unclaim, citizenid, year, day)
        Debug(('door %d for %s not given (%s), claim removed'):format(day, citizenid, tostring(reason)))
        return Fail(src, 'error', _L(reason or 'm_failed'))
    end

    Debug(('door %d opened by %s (%s)'):format(day, citizenid, reward.type == 'item' and tostring(reward.name) or ('$' .. tostring(reward.amount))))
    TriggerClientEvent('MULTIadvent:client:opened', src, DisplayReward(reward), day)
end

RegisterNetEvent('MULTIadvent:server:openDay', function(day)
    local src = source
    if Busy[src] then return end
    Busy[src] = true
    local ok, err = pcall(OpenDay, src, day)
    Busy[src] = nil
    if not ok then
        print(('[MULTIadvent] error opening a door: %s'):format(tostring(err)))
        Fail(src, 'error', _L('m_failed'))
    end
end)

AddEventHandler('playerDropped', function()
    Busy[source] = nil
end)

-- ------------------------------------------------------------
-- admin previews (nothing is saved or given)
-- ------------------------------------------------------------
if Config.TestCommands ~= false then
    -- /adventtest [day]: the reveal of that day's gift
    RegisterCommand('adventtest', function(src, args)
        if src == 0 then return print('[MULTIadvent] /adventtest must be run in game') end
        if not IsAdmin(src) then return Notify(src, 'error', _L('m_no_admin')) end
        local _, today = Today()
        local day = math.tointeger(tonumber(args and args[1])) or (today <= 25 and today or 13)
        day = math.max(1, math.min(25, day))
        TriggerClientEvent('MULTIadvent:client:opened', src, DisplayReward(RewardFor(day)), day, true)
    end, false)

    -- /adventmenu: the board with sample doors (door 13 is today's)
    RegisterCommand('adventmenu', function(src)
        if src == 0 then return print('[MULTIadvent] /adventmenu must be run in game') end
        if not IsAdmin(src) then return Notify(src, 'error', _L('m_no_admin')) end
        local opened = {}
        for day = 1, 12 do
            if day % 3 ~= 0 then opened[tostring(day)] = true end
        end
        TriggerClientEvent('MULTIadvent:client:open', src, 13, opened, true)
    end, false)
end
