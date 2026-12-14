-- ============================================================
-- MULTIchurchbells :: server
-- Which bells ring lives in GlobalState.MULTIchurchbells ({ ['1'] = true, ... }), so players
-- who join late hear them too. Cooldowns, distance checks, commands and exports.
-- Based on phils-churchbells by Phil. Part of MULTIcore (GPL v3).
-- ============================================================

local STATE_KEY = 'MULTIchurchbells'

local Ringing = {}   -- [index] = true while the bell rings
local LastStop = {}  -- [index] = os.time() of the last stop (for the cooldown)

-- ------------------------------------------------------------
-- helpers
-- ------------------------------------------------------------
local function BellCoords(bell)
    local c = bell and bell.coords
    if not c then return nil end
    local t = type(c)
    if t == 'vector3' then return c end
    if t == 'vector4' then return vector3(c.x, c.y, c.z) end
    if t == 'table' and c.x and c.y and c.z then return vector3(c.x + 0.0, c.y + 0.0, c.z + 0.0) end
    return nil
end

local function GetBell(index)
    index = tonumber(index)
    local bell = index and Config.Bells[index]
    if not bell or not BellCoords(bell) then return nil end
    return bell
end

local function BellName(index)
    local bell = Config.Bells[index]
    return (bell and bell.name) or _L('bell_number', index)
end

-- a bell number or a bell name (any case) -> index
local function ResolveBell(value)
    local index = tonumber(value)
    if index then
        index = math.floor(index)
        return GetBell(index) and index or nil
    end
    if type(value) ~= 'string' then return nil end
    local needle = value:lower()
    for i, bell in ipairs(Config.Bells) do
        if bell.name and bell.name:lower() == needle and GetBell(i) then return i end
    end
    return nil
end

local function IsAdmin(src)
    if src == 0 then return true end
    return IsPlayerAceAllowed(src, Config.AdminAce or 'multichurchbells.admin')
        or IsPlayerAceAllowed(src, 'admin')
end

local function Notify(src, message, kind)
    if src == 0 then return print('[MULTIchurchbells] ' .. message) end
    TriggerClientEvent('ox_lib:notify', src, { title = _L('notify_title'), description = message, type = kind or 'inform' })
end

local function PlayerCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

-- server ids of every player within range of a point
local function PlayersNear(coords, range)
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local pos = src and PlayerCoords(src)
        if pos and #(pos - coords) <= range then list[#list + 1] = src end
    end
    return list
end

local function BellRadius(bell)
    return bell.radius or Config.Sound.distance or 120.0
end

-- ------------------------------------------------------------
-- state
-- ------------------------------------------------------------
local function PushState()
    local state = {}
    for index in pairs(Ringing) do state[tostring(index)] = true end
    GlobalState[STATE_KEY] = state
end

local function Announce(index, started)
    if not Config.Announce then return end
    local bell = GetBell(index)
    if not bell then return end
    local message = _L(started and 'started' or 'stopped', BellName(index))
    for _, src in ipairs(PlayersNear(BellCoords(bell), BellRadius(bell) * (Config.AnnounceRange or 2.0))) do
        Notify(src, message, 'inform')
    end
end

-- returns true when the bell changed
local function SetRinging(index, on, announce)
    if not GetBell(index) then return false end
    if (Ringing[index] == true) == on then return false end
    Ringing[index] = on or nil
    if not on then LastStop[index] = os.time() end
    PushState()
    if announce then Announce(index, on) end
    return true
end

local function CooldownLeft(index)
    local cd = Config.CooldownSeconds or 30
    local last = LastStop[index]
    if not last then return 0 end
    local left = cd - (os.time() - last)
    return left > 0 and left or 0
end

-- start if silent, stop if ringing. Returns ok, 'started' | 'stopped' | seconds left | 'invalid'
local function ToggleBell(index, ignoreCooldown)
    if not GetBell(index) then return false, 'invalid' end
    if Ringing[index] then
        SetRinging(index, false, true)
        return true, 'stopped'
    end
    if not ignoreCooldown then
        local left = CooldownLeft(index)
        if left > 0 then return false, left end
    end
    SetRinging(index, true, true)
    return true, 'started'
end

-- one ring for players in earshot (no loop)
local function RingOnce(index)
    local bell = GetBell(index)
    if not bell then return false end
    for _, src in ipairs(PlayersNear(BellCoords(bell), BellRadius(bell))) do
        TriggerClientEvent('MULTIchurchbells:client:ringOnce', src, index)
    end
    return true
end

local function NearestBell(coords)
    local nearestIndex, nearestDist = nil, nil
    for i, bell in ipairs(Config.Bells) do
        local bcoords = BellCoords(bell)
        if bcoords then
            local dist = #(coords - bcoords)
            local range = bell.interactDistance or Config.CommandRange or 25.0
            if dist <= range and (not nearestDist or dist < nearestDist) then
                nearestIndex, nearestDist = i, dist
            end
        end
    end
    return nearestIndex
end

-- the player must stand near the bell, so it cannot be rung from afar
local function IsNearBell(src, index)
    local bell = GetBell(index)
    local pos = PlayerCoords(src)
    if not bell or not pos then return false end
    local maxDist = bell.interactDistance
        or math.max(Config.CommandRange or 25.0, Config.PromptDistance or 3.0, Config.TargetDistance or 3.0)
    return #(pos - BellCoords(bell)) <= maxDist + 5.0
end

local function PlayerToggle(src, index)
    local ok, result = ToggleBell(index)
    if not ok and type(result) == 'number' then
        Notify(src, _L('cooldown', result), 'error')
    end
end

-- clean start: nothing rings after a restart
GlobalState[STATE_KEY] = {}

-- ------------------------------------------------------------
-- prompt / target / client export
-- ------------------------------------------------------------
RegisterNetEvent('MULTIchurchbells:server:toggle', function(index)
    local src = source
    index = tonumber(index)
    if not index or not GetBell(index) then return end
    if not IsNearBell(src, index) then
        return Notify(src, _L('too_far'), 'error')
    end
    PlayerToggle(src, index)
end)

-- ------------------------------------------------------------
-- commands
-- ------------------------------------------------------------
if Config.EnableCommand then
    RegisterCommand(Config.Command or 'ringbell', function(src)
        if src == 0 then return end
        local pos = PlayerCoords(src)
        local index = pos and NearestBell(pos)
        if not index then return Notify(src, _L('no_bell'), 'error') end
        PlayerToggle(src, index)
    end, false)
end

if Config.EnableAdminCommand then
    local name = Config.AdminCommand or 'ringbelladmin'
    RegisterCommand(name, function(src, args)
        if not IsAdmin(src) then return Notify(src, _L('no_permission'), 'error') end
        local arg = args and table.concat(args, ' ') or ''
        if arg == '' then return Notify(src, _L('admin_usage', name), 'error') end

        local index = ResolveBell(arg)
        if not index then return Notify(src, _L('not_found', arg), 'error') end

        local ok, status = ToggleBell(index, true)
        if ok then
            Notify(src, _L(status == 'started' and 'admin_started' or 'admin_stopped', BellName(index)), 'success')
        end
    end, false)
end

-- ------------------------------------------------------------
-- exports (a bell is its number in Config.Bells or its name)
-- ------------------------------------------------------------
exports('StartBell', function(bell)
    local index = ResolveBell(bell)
    if not index then return false end
    SetRinging(index, true, false)
    return Ringing[index] == true
end)

exports('StopBell', function(bell)
    local index = ResolveBell(bell)
    if not index then return false end
    return SetRinging(index, false, false)
end)

exports('ToggleBell', function(bell)
    local index = ResolveBell(bell)
    if not index then return false end
    return (ToggleBell(index, true))
end)

exports('IsBellRinging', function(bell)
    local index = ResolveBell(bell)
    return index ~= nil and Ringing[index] == true
end)

exports('RingBell', function(bell)
    local index = ResolveBell(bell)
    if not index then return false end
    return RingOnce(index)
end)

exports('RingNearest', function(coords)
    local t = type(coords)
    if (t ~= 'vector3' and t ~= 'vector4' and t ~= 'table') or not (coords.x and coords.y and coords.z) then return false end
    local index = NearestBell(vector3(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0))
    if not index then return false end
    return RingOnce(index)
end)

-- stopped or restarted: silence every bell
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    Ringing = {}
    GlobalState[STATE_KEY] = {}
end)
