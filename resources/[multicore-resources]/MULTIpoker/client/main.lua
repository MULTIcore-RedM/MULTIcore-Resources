-- ============================================================
-- MULTIpoker :: client
-- MULTItarget or prompts at each table, finding (or placing) the table
-- prop, sitting down and standing up, and the table screen. The client
-- never changes chips or money: it asks the server (lib.callback) and
-- shows what the server sends.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

local seated = nil              -- { table = name, seat = n } while sitting at a table
local focused = false           -- the table screen has the mouse
local buying = nil              -- { table, seat, mode } while the buy-in screen is open
local staticSent = false
local zones, prompts, blips = {}, {}, {}
local placed = {}               -- table name -> { table = obj, chairs = { obj, ... } } (tables placed by this script)
local seatPos, seatHeading = nil, nil
local lastSit = 0

-- natives (the hashes MULTIstores and other RINGO scripts use)
local TASK_START_SCENARIO_AT_POSITION = 0x4D1F61FC34AF3CD1
local SET_BLIP_NAME = 0x9CB1A1623062F402                -- _SET_BLIP_NAME

local function notify(text, kind)
    exports.MULTIcore:Notify({ text = text, title = _L('title'), type = kind or 'info' })
end

local function defOf(name)
    for _, d in ipairs(Config.Tables or {}) do
        if d.name == name and d.enabled ~= false then return d end
    end
    return nil
end

local function enabledTables()
    local out = {}
    for _, d in ipairs(Config.Tables or {}) do
        if d.enabled ~= false and type(d.name) == 'string' and d.coords then out[#out + 1] = d end
    end
    return out
end

-- ---------------------------------------------------------------
-- where the table and its seats are
-- ---------------------------------------------------------------
local function headingTo(from, to)
    return (math.deg(math.atan(-(to.x - from.x), to.y - from.y)) + 360.0) % 360.0
end

-- table-space offset (x right, y forward) to world
local function offset(center, heading, ox, oy, oz)
    local r = math.rad(heading)
    local c, s = math.cos(r), math.sin(r)
    return vector3(center.x + ox * c - oy * s, center.y + ox * s + oy * c, center.z + (oz or 0.0))
end

--- The table prop near a table's coords (the game's own, or the one placed here), or nil.
local function findProp(def)
    if placed[def.name] and DoesEntityExist(placed[def.name].table) then return placed[def.name].table end
    local c = def.coords
    local radius = tonumber(def.findRadius) or Config.FindRadius
    for _, model in ipairs(Config.TableModels) do
        local obj = GetClosestObjectOfType(c.x, c.y, c.z, radius, joaat(model), false, false, false)
        if obj and obj ~= 0 and DoesEntityExist(obj) then return obj end
    end
    return nil
end

--- Centre and heading of a table: the real prop when there is one, else the config.
local function tableGeo(def)
    local obj = findProp(def)
    if obj then return GetEntityCoords(obj), GetEntityHeading(obj) end
    return vector3(def.coords.x, def.coords.y, def.coords.z), tonumber(def.heading) or 0.0
end

-- ring seat `chair` of 6 around a centre
local function ringPoint(center, heading, chair)
    local a = math.rad((Config.Ring.StartAngle or 0.0) + (chair - 1) * 60.0)
    return offset(center, heading, math.sin(a) * Config.Ring.Radius, math.cos(a) * Config.Ring.Radius, Config.Ring.SeatHeight)
end

--- Where a player sits for seat number `seat`, and which way he faces.
local function seatPoint(def, seat)
    local chair = MPSeats.Chair(def, seat)
    if type(def.seats) == 'table' and def.seats[chair] then
        local p = def.seats[chair]
        local pos = vector3(p.x, p.y, p.z)
        return pos, headingTo(pos, def.coords)
    end
    local center, heading = tableGeo(def)
    local pos = ringPoint(center, heading, chair)
    return pos, headingTo(pos, center)
end

--- The free seat closest to the player.
local function nearestSeat(def, free)
    local best, bestD
    local me = GetEntityCoords(cache.ped)
    for _, seat in ipairs(free or {}) do
        local pos = seatPoint(def, seat)
        local d = #(me - pos)
        if not bestD or d < bestD then best, bestD = seat, d end
    end
    return best
end

-- ---------------------------------------------------------------
-- tables placed where the game has none (`spawn`)
-- ---------------------------------------------------------------
local function loadModel(model)
    local hash = joaat(model)
    if not IsModelValid(hash) then return nil end
    RequestModel(hash, false)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do Wait(0) end
    return HasModelLoaded(hash) and hash or nil
end

local function placeObject(hash, pos, heading)
    local obj = CreateObject(hash, pos.x, pos.y, pos.z, false, false, false, false, false)
    if not obj or obj == 0 then return nil end
    SetEntityHeading(obj, heading)
    PlaceObjectOnGroundProperly(obj, true)
    FreezeEntityPosition(obj, true)
    return obj
end

local function removePlaced(name)
    local p = placed[name]
    if not p then return end
    for _, o in ipairs(p.chairs) do
        if DoesEntityExist(o) then DeleteObject(o) end
    end
    if DoesEntityExist(p.table) then DeleteObject(p.table) end
    placed[name] = nil
end

local function placeTable(def)
    -- the game's own table is there after all: use it
    for _, model in ipairs(Config.TableModels) do
        local c = def.coords
        local obj = GetClosestObjectOfType(c.x, c.y, c.z, tonumber(def.findRadius) or Config.FindRadius, joaat(model), false, false, false)
        if obj and obj ~= 0 then return end
    end
    local th = loadModel(def.spawn)
    if not th then
        print(('^3[MULTIpoker] table %s: model %s could not be loaded^7'):format(def.name, tostring(def.spawn)))
        placed[def.name] = { table = 0, chairs = {} }   -- do not try again every second
        return
    end
    local heading = tonumber(def.heading) or 0.0
    local tableObj = placeObject(th, def.coords, heading)
    SetModelAsNoLongerNeeded(th)
    if not tableObj then return end
    local entry = { table = tableObj, chairs = {} }
    placed[def.name] = entry
    local ch = loadModel(Config.ChairModel)
    if not ch then return end
    local center = GetEntityCoords(tableObj)
    for seat = 1, MPSeats.Max(def) do
        local chair = MPSeats.Chair(def, seat)
        local pos
        if type(def.seats) == 'table' and def.seats[chair] then
            local s = def.seats[chair]
            pos = vector3(s.x, s.y, center.z)
        else
            pos = ringPoint(center, heading, chair)
            pos = vector3(pos.x, pos.y, center.z)
        end
        local obj = placeObject(ch, pos, (headingTo(pos, center) + (Config.ChairHeadingOffset or 0.0)) % 360.0)
        if obj then entry.chairs[#entry.chairs + 1] = obj end
    end
    SetModelAsNoLongerNeeded(ch)
end

CreateThread(function()
    local list = {}
    for _, d in ipairs(enabledTables()) do
        if type(d.spawn) == 'string' and d.spawn ~= '' then list[#list + 1] = d end
    end
    if #list == 0 then return end
    while true do
        Wait(1000)
        local me = GetEntityCoords(cache.ped)
        for _, d in ipairs(list) do
            local dist = #(me - vector3(d.coords.x, d.coords.y, d.coords.z))
            if dist < Config.SpawnDistance and not placed[d.name] then
                Wait(500) -- let the interior stream in before looking for its own table
                placeTable(d)
            elseif dist > Config.SpawnDistance + 10.0 and placed[d.name] then
                removePlaced(d.name)
            end
        end
    end
end)

-- ---------------------------------------------------------------
-- sitting down and standing up
-- ---------------------------------------------------------------
local function sitPed()
    if not seatPos then return end
    local ped = cache.ped
    SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
    ClearPedTasksImmediately(ped)
    Citizen.InvokeNative(TASK_START_SCENARIO_AT_POSITION, ped, joaat(Config.SeatScenario),
        seatPos.x, seatPos.y, seatPos.z, seatHeading, 0, false, true)
    lastSit = GetGameTimer()
end

local function standPed()
    local ped = cache.ped
    if IsEntityDead(ped) then return end
    ClearPedTasks(ped)
    CreateThread(function()
        Wait(2500)
        if not seated and IsPedUsingAnyScenario(cache.ped) then ClearPedTasksImmediately(cache.ped) end
    end)
end

local function sendStatic()
    if staticSent then return end
    staticSent = true
    SendNUIMessage({ action = 'setup', locale = _LT(), lang = _LCode(), sign = Config.CurrencySign, focusKey = Config.FocusKey })
end

local function setFocus(on)
    focused = on
    SetNuiFocus(on, on)
    SendNUIMessage({ action = 'focus', on = on })
end

local function closeBuyin()
    if not buying then return end
    buying = nil
    SendNUIMessage({ action = 'buyinClose' })
    if not seated then SetNuiFocus(false, false) end
end

local function requestSit(name)
    if seated or buying or IsPauseMenuActive() or IsEntityDead(cache.ped) then return end
    local def = defOf(name)
    if not def then return end
    local info = lib.callback.await('MULTIpoker:info', false, name)
    if type(info) ~= 'table' or not info.ok then return end
    sendStatic()
    buying = { table = name, seat = nearestSeat(def, info.free), mode = 'sit' }
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'buyin', mode = 'sit', info = info })
end
-- local event the table prompt fires (MULTIcore createPrompt, type 'client', args = { tableName })
AddEventHandler('MULTIpoker:client:request', function(name) CreateThread(function() requestSit(name) end) end)

RegisterNetEvent('MULTIpoker:client:seated', function(name, seat)
    local def = defOf(name)
    if not def then return end
    buying = nil
    seated = { table = name, seat = seat }
    seatPos, seatHeading = seatPoint(def, seat)
    sitPed()
    sendStatic()
    SendNUIMessage({ action = 'seated' })
    setFocus(true)
end)

RegisterNetEvent('MULTIpoker:client:state', function(state)
    if seated and type(state) == 'table' and state.name == seated.table then
        SendNUIMessage({ action = 'state', state = state })
    end
end)

RegisterNetEvent('MULTIpoker:client:unseat', function()
    if not seated then return end
    seated, seatPos, seatHeading = nil, nil, nil
    SendNUIMessage({ action = 'close' })
    focused = false
    SetNuiFocus(false, false)
    standPed()
end)

-- ---------------------------------------------------------------
-- the screen
-- ---------------------------------------------------------------
RegisterNUICallback('buyin', function(data, cb)
    if not buying or type(data) ~= 'table' then return cb({ ok = false }) end
    local amount = tonumber(data.amount)
    local r
    if buying.mode == 'add' then
        r = lib.callback.await('MULTIpoker:addChips', false, amount) or { ok = false }
        if r.ok then closeBuyin() end
    else
        r = lib.callback.await('MULTIpoker:sit', false, buying.table, buying.seat, amount) or { ok = false }
    end
    cb(r)
end)

RegisterNUICallback('cancel', function(_, cb)
    closeBuyin()
    cb({})
end)

RegisterNUICallback('addChips', function(_, cb)
    if seated and not buying then buying = { table = seated.table, mode = 'add' } end
    cb({ ok = seated ~= nil })
end)

RegisterNUICallback('action', function(data, cb)
    if not seated or type(data) ~= 'table' then return cb({ ok = false }) end
    cb(lib.callback.await('MULTIpoker:action', false, tostring(data.action), tonumber(data.amount)) or { ok = false })
end)

RegisterNUICallback('sitOut', function(data, cb)
    if not seated or type(data) ~= 'table' then return cb({ ok = false }) end
    cb(lib.callback.await('MULTIpoker:sitOut', false, data.out == true) or { ok = false })
end)

RegisterNUICallback('leave', function(_, cb)
    if not seated then return cb({ ok = false }) end
    cb(lib.callback.await('MULTIpoker:leave', false) or { ok = false })
end)

RegisterNUICallback('unfocus', function(_, cb)
    if seated then setFocus(false) end
    cb({})
end)

-- while seated: keep the player in the chair, give the mouse back on the focus key, leave on death
local BLOCKED = { 'W', 'A', 'S', 'D', 'SPACEBAR', 'SHIFT', 'CTRL', 'MOUSE1', 'MOUSE2', 'F', 'R', 'Q', 'TAB' }
CreateThread(function()
    local blocked, focusKey
    local nextCheck = 0
    while true do
        if not seated then
            Wait(500)
        else
            Wait(0)
            if not blocked then
                blocked = {}
                for _, k in ipairs(BLOCKED) do blocked[#blocked + 1] = MCI.Key(k) end
                focusKey = MCI.Key(Config.FocusKey)
            end
            for _, c in ipairs(blocked) do DisableControlAction(0, c, true) end
            if not focused and not IsPauseMenuActive() and IsControlJustReleased(0, focusKey) then
                setFocus(true)
                TriggerServerEvent('MULTIpoker:server:refresh')
            end
            local t = GetGameTimer()
            if t >= nextCheck then
                nextCheck = t + 500
                local ped = cache.ped
                if IsEntityDead(ped) then
                    TriggerServerEvent('MULTIpoker:server:died')
                    nextCheck = t + 3000
                elseif not IsPedUsingAnyScenario(ped) and t - lastSit > 3000 then
                    sitPed() -- knocked out of the chair: sit down again
                end
            end
        end
    end
end)

-- ---------------------------------------------------------------
-- targets / prompts and blips
-- ---------------------------------------------------------------
local function tableOption(d)
    return {
        name = 'multipoker_' .. d.name,
        label = _L('prompt_sit', d.label or d.name),
        icon = Config.TargetIcon,
        distance = Config.TargetDistance,
        canInteract = function() return not seated and not buying end,
        onSelect = function() CreateThread(function() requestSit(d.name) end) end,
    }
end

-- MULTItarget (Config.Interact 'auto' / 'target') or hold-key prompts, see @MULTIcore/lib/interact.lua
MCI.Run(Config.Interact, function(mode)
    for _, d in ipairs(enabledTables()) do
        local c = vector3(d.coords.x, d.coords.y, d.coords.z + 0.8) -- the table top
        if mode == 'target' then
            zones[#zones + 1] = MCI.AddZone({ coords = c, radius = Config.TargetRadius, options = { tableOption(d) } })
        else
            MCI.AddPrompt('multipoker_' .. d.name, c, Config.PromptKey, _L('prompt_sit', d.label or d.name),
                { type = 'client', event = 'MULTIpoker:client:request', args = { d.name } }, Config.PromptDistance)
            prompts[#prompts + 1] = 'multipoker_' .. d.name
        end
    end
end, function()
    for _, id in ipairs(zones) do MCI.RemoveZone(id) end
    zones = {}
    for _, name in ipairs(prompts) do MCI.RemovePrompt(name) end
    prompts = {}
end)

CreateThread(function()
    if not Config.Blips.Enabled then return end
    for _, d in ipairs(enabledTables()) do
        if d.blip ~= false then
            local blip = BlipAddForCoords(Config.Blips.Style, d.coords.x, d.coords.y, d.coords.z)
            SetBlipSprite(blip, joaat(Config.Blips.Sprite), true)
            SetBlipScale(blip, Config.Blips.Scale)
            Citizen.InvokeNative(SET_BLIP_NAME, blip, d.label or d.name)
            blips[#blips + 1] = blip
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if seated or buying or focused then SetNuiFocus(false, false) end
    if seated then
        seated = nil
        standPed()
    end
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    for name in pairs(placed) do removePlaced(name) end
    for _, name in ipairs(prompts) do MCI.RemovePrompt(name) end
    -- MULTItarget drops this script's zones by itself when it stops
end)

exports('IsSeated', function() return seated ~= nil end)
exports('GetSeat', function() return seated and { table = seated.table, seat = seated.seat } or nil end)
