-- ============================================================
-- MULTIxmastrees :: server
-- The season, the daily gift (one per character per real day) and the admin preview.
-- Based on phils-xmastrees by Phil. Part of MULTIcore (GPL v3).
-- ============================================================

local RSGCore = exports['rsg-core']:GetCoreObject()

local MetaKey = Config.MetaKey or 'multixmastrees_day'
local SeasonKey = 'MULTIxmastrees_season'
local HeightTolerance = 15.0        -- the tree is put on the ground, so the Z in the config may be a little off
local Busy = {}                     -- [src] = true while a claim is being handled
local RewardPool = {}
local TotalWeight = 0

local function Debug(message)
    if Config.Debug then print('[MULTIxmastrees] ' .. message) end
end

local function IsAdmin(src)
    return IsPlayerAceAllowed(src, Config.AdminAce or 'multixmastrees.admin')
        or IsPlayerAceAllowed(src, 'admin')
end

local function Notify(src, kind, message)
    TriggerClientEvent('MULTIxmastrees:client:notify', src, message, kind)
end

-- ------------------------------------------------------------
-- the clock: UTC plus Config.OffsetHours
-- ------------------------------------------------------------
local function Clock()
    return os.time() + math.floor((tonumber(Config.OffsetHours) or 0) * 3600)
end

local function Today()
    return os.date('!%Y-%m-%d', Clock())
end

-- ------------------------------------------------------------
-- the season ('MM-DD' to 'MM-DD', may run over New Year)
-- ------------------------------------------------------------
local function ParseMonthDay(text)
    if type(text) ~= 'string' then return nil end
    local month, day = text:match('^(%d%d?)%-(%d%d?)$')
    month, day = tonumber(month), tonumber(day)
    if not month or not day or month < 1 or month > 12 or day < 1 or day > 31 then return nil end
    return month * 100 + day
end

local SeasonFrom, SeasonUntil
if type(Config.Season) == 'table' then
    SeasonFrom = ParseMonthDay(Config.Season.From)
    SeasonUntil = ParseMonthDay(Config.Season.Until)
    if not SeasonFrom or not SeasonUntil then
        print('[MULTIxmastrees] Config.Season needs From and Until like \'12-01\'; the trees are out all year')
        SeasonFrom, SeasonUntil = nil, nil
    end
end

local function InSeason()
    if not SeasonFrom then return true end
    local now = os.date('!*t', Clock())
    local today = now.month * 100 + now.day
    if SeasonFrom <= SeasonUntil then
        return today >= SeasonFrom and today <= SeasonUntil
    end
    return today >= SeasonFrom or today <= SeasonUntil
end

-- clients read this flag so they only place trees in season
CreateThread(function()
    while true do
        local now = InSeason()
        if GlobalState[SeasonKey] ~= now then
            GlobalState[SeasonKey] = now
            Debug('season ' .. tostring(now))
        end
        Wait(60000)
    end
end)

-- ------------------------------------------------------------
-- rewards
-- ------------------------------------------------------------
local function BuildRewardPool()
    local items = RSGCore.Shared.Items or {}
    for _, reward in ipairs(Config.Rewards or {}) do
        local weight = tonumber(reward.weight) or 1
        local amount = math.max(1, math.floor(tonumber(reward.amount) or 1))
        if weight > 0 then
            if reward.type == 'money' then
                RewardPool[#RewardPool + 1] = { type = 'money', amount = amount, weight = weight, label = reward.label }
                TotalWeight = TotalWeight + weight
            elseif reward.type == 'item' then
                local item = type(reward.name) == 'string' and items[reward.name] or nil
                if item then
                    RewardPool[#RewardPool + 1] = {
                        type = 'item', name = reward.name, amount = amount, weight = weight,
                        label = reward.label or item.label or reward.name,
                    }
                    TotalWeight = TotalWeight + weight
                else
                    print(('[MULTIxmastrees] reward item "%s" is not in MULTIcore shared/items.lua; it is left out'):format(tostring(reward.name)))
                end
            else
                print(('[MULTIxmastrees] reward type "%s" is unknown (use money or item); it is left out'):format(tostring(reward.type)))
            end
        end
    end
    if #RewardPool == 0 then print('[MULTIxmastrees] Config.Rewards has no usable reward; no gifts can be given') end
end
BuildRewardPool()

local function PickReward()
    local roll = math.random() * TotalWeight
    for _, reward in ipairs(RewardPool) do
        roll = roll - reward.weight
        if roll <= 0 then return reward end
    end
    return RewardPool[#RewardPool]
end

local function RewardLabel(reward)
    if reward.label and reward.label ~= '' then return reward.label end
    if reward.type == 'money' then return _L('cash_label') end
    return reward.name
end

-- what the page shows
local function Payload(reward)
    return { type = reward.type, name = reward.name, amount = reward.amount, label = RewardLabel(reward) }
end

local function GiveReward(Player, src, reward)
    if reward.type == 'money' then
        return Player.Functions.AddMoney('cash', reward.amount, 'multixmastrees-gift') and true or false
    end
    if not Player.Functions.AddItem(reward.name, reward.amount) then return false end
    local itemData = RSGCore.Shared.Items[reward.name]
    if itemData then TriggerClientEvent('rsg-inventory:client:ItemBox', src, itemData, 'add', reward.amount) end
    return true
end

-- ------------------------------------------------------------
-- claiming
-- ------------------------------------------------------------
local function NearTree(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local pos = GetEntityCoords(ped)
    local reach = (tonumber(Config.TargetRadius) or 3.0) + 3.0
    for _, tree in ipairs(Config.Trees or {}) do
        local c = tree.coords
        local dx, dy = pos.x - c.x, pos.y - c.y
        if dx * dx + dy * dy <= reach * reach and math.abs(pos.z - c.z) <= HeightTolerance then
            return true
        end
    end
    return false
end

local function Claim(src)
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end

    if not InSeason() then return Notify(src, 'error', _L('m_out_of_season')) end
    if not NearTree(src) then return Notify(src, 'error', _L('m_too_far')) end

    local today = Today()
    local metadata = Player.PlayerData and Player.PlayerData.metadata or {}
    if metadata[MetaKey] == today then return Notify(src, 'error', _L('m_already')) end

    if #RewardPool == 0 then return Notify(src, 'error', _L('m_failed')) end

    local reward = PickReward()
    local ok, given = pcall(GiveReward, Player, src, reward)
    if not ok then
        print(('[MULTIxmastrees] could not give a gift to %d: %s'):format(src, tostring(given)))
        given = false
    end
    if not given then
        return Notify(src, 'error', reward.type == 'item' and _L('m_no_room') or _L('m_failed'))
    end

    -- only now, so a full satchel does not use up the day
    Player.Functions.SetMetaData(MetaKey, today)
    Debug(('gift src=%d %s %s x%d day=%s'):format(src, reward.type, tostring(reward.name or 'cash'), reward.amount, today))

    if Config.GiftAnimation and Config.GiftAnimation.enabled ~= false then
        TriggerClientEvent('MULTIxmastrees:client:showGift', src, Payload(reward))
    else
        Notify(src, 'success', _L('m_received', RewardLabel(reward)))
    end
end

RegisterNetEvent('MULTIxmastrees:server:claim', function()
    local src = source
    if Busy[src] then return end
    Busy[src] = true
    local ok, err = pcall(Claim, src)
    Busy[src] = nil
    if not ok then print(('[MULTIxmastrees] claim failed for %d: %s'):format(src, tostring(err))) end
end)

AddEventHandler('playerDropped', function()
    Busy[source] = nil
end)

-- ------------------------------------------------------------
-- admin preview (/gifttest): plays the reveal, gives nothing
-- ------------------------------------------------------------
lib.callback.register('MULTIxmastrees:server:preview', function(src, kind)
    if not IsAdmin(src) then return nil end

    if kind == 'money' then
        for _, reward in ipairs(RewardPool) do
            if reward.type == 'money' then return Payload(reward) end
        end
        return { type = 'money', amount = 150, label = _L('cash_label') }
    end

    local items = {}
    for _, reward in ipairs(RewardPool) do
        if reward.type == 'item' then items[#items + 1] = reward end
    end
    if #items == 0 then return { type = 'item', amount = 1, label = _L('ui_gift') } end
    return Payload(items[math.random(#items)])
end)
