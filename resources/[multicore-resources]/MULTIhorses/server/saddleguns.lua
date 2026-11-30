-- ============================================================
-- MULTIhorses :: server/saddleguns.lua
-- Guns on the saddle. MULTIinventory moves the guns (server/weapons/saddle.lua there) and hands them to
-- the game's horse inventory, so they sit in the saddle holster and come back through the weapon wheel.
-- This file is the "saddle provider" MULTIinventory asks: which horse is the player's own, where its guns
-- are kept (one container per horse, 'horsesaddle_<horseid>') and whether it wears a saddle.
--   * the client reports its horse's network id when the horse is out (MULTIhorses:server:saddleHorse);
--   * the server checks it is the player's active horse (database row, model, the player's own entity);
--   * a sold or dead horse gives its guns back to the player first.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

local Core = exports['rsg-core']:GetCoreObject()

SaddleGuns = SaddleGuns or {}
local SG = SaddleGuns

local horses = {}   -- [src] = { netId, horseid, name, model, saddle }

local function cfg() return Config.SaddleGuns or {} end
local function invOn() return GetResourceState('MULTIinventory') == 'started' end
function SG.enabled() return cfg().Enabled ~= false and invOn() end

function SG.containerId(horseid) return 'horsesaddle_' .. tostring(horseid) end

local function hasSaddle(components)
    if type(components) == 'string' and components ~= '' then
        local ok, d = pcall(json.decode, components)
        components = ok and d or nil
    end
    return type(components) == 'table' and (tonumber(components.Saddles) or 0) > 0
end

local function register(horseid, name)
    pcall(function()
        exports.MULTIinventory:RegisterSecondary({
            id = SG.containerId(horseid),
            label = _L('sv_saddle_label', tostring(name or horseid)),
            slots = math.max(1, math.floor(tonumber(cfg().Slots) or 2)),
            acceptWeapons = true,
            shared = true,
        })
    end)
end

local function entityOf(netId)
    local ent = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not ent or ent == 0 or not DoesEntityExist(ent) then return nil end
    return ent
end

---------------------------------
-- the provider MULTIinventory asks
---------------------------------
exports('SaddleGunInfo', function(src, netId, _purpose)
    if not SG.enabled() then return { ok = false, why = _L('sv_saddle_off') } end
    local h = horses[tonumber(src)]
    if not h or h.netId ~= tonumber(netId) then return { ok = false, why = _L('sv_saddle_not_yours') } end
    local ent = entityOf(h.netId)
    if not ent or GetEntityModel(ent) ~= h.model then
        horses[tonumber(src)] = nil
        return { ok = false, why = _L('sv_saddle_not_yours') }
    end
    return {
        ok = true,
        container = SG.containerId(h.horseid),
        slots = math.max(1, math.floor(tonumber(cfg().Slots) or 2)),
        fitted = (cfg().NeedSaddle == false) or h.saddle,
        name = h.name,
    }
end)

local function registerProvider()
    if not SG.enabled() then return end
    pcall(function() exports.MULTIinventory:RegisterSaddleProvider('SaddleGunInfo') end)
end

AddEventHandler('onResourceStart', function(res)
    if res == GetCurrentResourceName() or res == 'MULTIinventory' then
        SetTimeout(1000, registerProvider)
    end
end)

---------------------------------
-- the player's horse is out
---------------------------------
RegisterNetEvent('MULTIhorses:server:saddleHorse', function(netId)
    local src = source
    if not SG.enabled() then return end
    netId = tonumber(netId)
    if not netId then return end
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return end

    local rows = MySQL.query.await('SELECT horseid, name, horse, components FROM player_horses WHERE citizenid = ? AND active = 1 LIMIT 1',
        { Player.PlayerData.citizenid })
    local row = rows and rows[1]
    if not row then return end

    -- the entity reaches the server a moment after the client made it
    local ent
    for _ = 1, 25 do
        ent = entityOf(netId)
        if ent then break end
        Wait(200)
    end
    if not ent then return end
    if GetEntityType(ent) ~= 1 then return end
    local model = GetEntityModel(ent)
    -- both hashes as unsigned 32-bit numbers (one side may come back signed)
    if (model % 4294967296) ~= (joaat(tostring(row.horse or '')) % 4294967296) then return end
    if NetworkGetEntityOwner(ent) ~= src and NetworkGetFirstEntityOwner(ent) ~= src then return end

    horses[src] = { netId = netId, horseid = row.horseid, name = row.name, model = model, saddle = hasSaddle(row.components) }
    register(row.horseid, row.name)
    pcall(function() exports.MULTIinventory:RefreshSaddle(src, netId, SG.containerId(row.horseid)) end)
end)

--- the saddle changed at a stable (SaveComponents)
function SG.componentsSaved(src, horseid, components)
    local h = horses[tonumber(src)]
    if h and tostring(h.horseid) == tostring(horseid) then h.saddle = hasSaddle(components) end
end

---------------------------------
-- a horse leaves for good: its guns go back to the player
---------------------------------
---true when the saddle is empty now (or the system is off); false when guns did not fit
function SG.giveBack(src, horseid)
    if not invOn() then return true end
    local cid = SG.containerId(horseid)
    local okC, n = pcall(function() return exports.MULTIinventory:SaddleGunCount(cid) end)
    if not okC or (tonumber(n) or 0) == 0 then return true end
    local ok, moved, left = pcall(function() return exports.MULTIinventory:SaddleEmptyTo(src, cid) end)
    if not ok then return false end
    if (tonumber(moved) or 0) > 0 then
        TriggerClientEvent('ox_lib:notify', src, { title = _L('sv_saddle_guns_returned', tonumber(moved)), type = 'inform', duration = 5000 })
    end
    for s, h in pairs(horses) do
        if tostring(h.horseid) == tostring(horseid) then
            pcall(function() exports.MULTIinventory:RefreshSaddle(s, h.netId, cid) end)
        end
    end
    return (tonumber(left) or 0) == 0
end

AddEventHandler('playerDropped', function() horses[source] = nil end)
