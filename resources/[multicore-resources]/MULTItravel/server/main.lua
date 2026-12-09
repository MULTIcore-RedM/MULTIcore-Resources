-- ============================================================
-- MULTItravel :: server helpers
-- Rate limit, distance checks, money and notify for the coach and the ferry,
-- and the /travelpos admin command.
-- Money moves through MULTIcore (Player.Functions.GetMoney / RemoveMoney /
-- AddMoney, like MULTIstores); cash is MULTIinventory's money item, MULTIcore
-- handles that.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

MT = MT or {}
local RSGCore = exports['rsg-core']:GetCoreObject()
MT.Core = RSGCore

local calls = {}
local busy = {}

function MT.Dbg(...)
    if Config.Debug then print('[MULTItravel]', ...) end
end
function MT.Warn(msg) print(('^3[MULTItravel] %s^7'):format(msg)) end

function MT.Notify(src, key, kind, ...)
    exports.MULTIcore:Notify(src, { text = _L(key, ...), title = _L('title'), type = kind or 'info' })
end

-- ------------------------------------------------------------
-- checks
-- ------------------------------------------------------------
function MT.RateLimited(src)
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

function MT.PlayerCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

--- true when the player stands within `dist` of `coords` (always true without the server check).
function MT.Near(src, coords, dist)
    if not Config.ServerDistanceCheck then return true end
    local pos = MT.PlayerCoords(src)
    if not pos then return false end
    return #(pos - MT.V3(coords)) <= dist
end

--- Runs fn(src, ...) once at a time per player. → what fn returns | false, 'busy' / 'failed'
function MT.Locked(src, fn, ...)
    if busy[src] then return false, 'busy' end
    busy[src] = true
    local ok, a, b, c = pcall(fn, src, ...)
    busy[src] = nil
    if not ok then
        print(('^1[MULTItravel] %s^7'):format(tostring(a)))
        return false, 'failed'
    end
    return a, b, c
end

-- ------------------------------------------------------------
-- money
-- ------------------------------------------------------------
function MT.Cash(src)
    local P = RSGCore.Functions.GetPlayer(src)
    return P and (tonumber(P.Functions.GetMoney(Config.Currency)) or 0) or 0
end

--- Takes `amount` from the player. → true | false, err ('no_player', 'no_money')
function MT.Pay(src, amount, reason)
    local P = RSGCore.Functions.GetPlayer(src)
    if not P then return false, 'no_player' end
    amount = MT.Round2(amount)
    if amount <= 0 then return true end
    local have = tonumber(P.Functions.GetMoney(Config.Currency)) or 0
    if have < amount or not P.Functions.RemoveMoney(Config.Currency, amount, reason) then return false, 'no_money' end
    return true
end

function MT.Refund(src, amount, reason)
    local P = RSGCore.Functions.GetPlayer(src)
    amount = MT.Round2(amount)
    if P and amount > 0 then P.Functions.AddMoney(Config.Currency, amount, reason) end
end

--- true while the player rides a coach or the ferry (the two never mix).
function MT.Travelling(src)
    if MT.CoachRiding and MT.CoachRiding(src) then return true end
    if MT.FerryRiding and MT.FerryRiding(src) then return true end
    return false
end

AddEventHandler('playerDropped', function()
    local src = source
    calls[src], busy[src] = nil, nil
end)

-- ------------------------------------------------------------
-- admin: a config line for the spot the admin stands on
-- ------------------------------------------------------------
if type(Config.Admin) == 'table' and type(Config.Admin.Command) == 'string' and Config.Admin.Command ~= '' then
    RSGCore.Commands.Add(Config.Admin.Command, _L('cmd_travelpos'), {}, false, function(src)
        local ped = GetPlayerPed(src)
        if not ped or ped == 0 then return end
        local pos = GetEntityCoords(ped)
        local line = ('vector4(%.2f, %.2f, %.2f, %.2f)'):format(pos.x, pos.y, pos.z, GetEntityHeading(ped))
        print(('[MULTItravel] %s %s'):format(GetPlayerName(src) or src, line))
        TriggerClientEvent('MULTItravel:client:posLine', src, line)
    end, Config.Admin.Permission or 'admin')
end
