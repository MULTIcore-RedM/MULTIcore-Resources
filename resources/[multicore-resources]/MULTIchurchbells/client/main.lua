-- ============================================================
-- MULTIchurchbells :: client
-- Stand at a bell and hold the prompt (or use /ringbell, or MULTItarget) to ring or stop it.
-- The server keeps which bells ring in GlobalState.MULTIchurchbells; this file plays them
-- through the script's own page, louder the closer you are.
-- Based on phils-churchbells by Phil. Part of MULTIcore (GPL v3).
-- ============================================================

local STATE_KEY = 'MULTIchurchbells'

local Playing = {}      -- [index] = 'playing' | 'paused'
local LastVolume = {}   -- [index] = last volume sent to the page
local OneShots = {}     -- [id] = { index = n, expires = game timer }
local OneShotSeq = 0
local TargetZones = {}  -- zone ids added to MULTItarget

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

local function BellName(index)
    local bell = Config.Bells[index]
    return (bell and bell.name) or _L('bell_number', index)
end

local function IsRinging(index)
    local state = GlobalState[STATE_KEY]
    return type(state) == 'table' and state[tostring(index)] == true
end

local function Notify(message, kind)
    lib.notify({ title = _L('notify_title'), description = message, type = kind or 'inform' })
end

-- volume of one bell where you stand: full at the bell, 0 at its radius
local function VolumeAt(bell, pos)
    local coords = BellCoords(bell)
    if not coords then return 0.0 end
    local radius = bell.radius or Config.Sound.distance or 120.0
    local base = bell.volume or Config.Sound.volume or 0.8
    local dist = #(pos - coords)
    if radius <= 0 or dist >= radius then return 0.0 end
    local f = 1.0 - dist / radius
    if Config.Sound.falloff == 'squared' then f = f * f end
    return math.floor(base * f * 1000 + 0.5) / 1000
end

-- ------------------------------------------------------------
-- the sound: check every bell a few times a second
-- ------------------------------------------------------------
local PageReady = false

RegisterNUICallback('ready', function(_, cb)
    PageReady = true
    Playing, LastVolume = {}, {}
    cb({ ok = true })
end)

CreateThread(function()
    local waited = 0
    while not PageReady and waited < 10000 do Wait(250) waited = waited + 250 end  -- the page says when it is ready
    while true do
        local pos = GetEntityCoords(PlayerPedId())

        for i, bell in ipairs(Config.Bells or {}) do
            local id = 'bell_' .. i
            if IsRinging(i) then
                local volume = VolumeAt(bell, pos)
                if volume > 0 then
                    if Playing[i] ~= 'playing' then
                        SendNUIMessage({ action = 'play', id = id, loop = true, volume = volume })
                        Playing[i], LastVolume[i] = 'playing', volume
                    elseif math.abs(volume - (LastVolume[i] or 0)) > 0.005 then
                        SendNUIMessage({ action = 'volume', id = id, volume = volume })
                        LastVolume[i] = volume
                    end
                elseif Playing[i] == 'playing' then
                    -- out of earshot: pause, it carries on when you come back
                    SendNUIMessage({ action = 'pause', id = id })
                    Playing[i], LastVolume[i] = 'paused', nil
                end
            elseif Playing[i] then
                SendNUIMessage({ action = 'stop', id = id })
                Playing[i], LastVolume[i] = nil, nil
            end
        end

        -- single rings follow your distance until they are done
        local now = GetGameTimer()
        for id, shot in pairs(OneShots) do
            local bell = Config.Bells[shot.index]
            if now > shot.expires or not bell then
                OneShots[id] = nil
            else
                SendNUIMessage({ action = 'volume', id = id, volume = VolumeAt(bell, pos) })
            end
        end

        Wait(Config.Sound.updateInterval or 250)
    end
end)

-- a single ring (RingBell / RingNearest exports on the server)
RegisterNetEvent('MULTIchurchbells:client:ringOnce', function(index)
    index = tonumber(index)
    local bell = index and Config.Bells[index]
    if not bell or not PageReady then return end
    local volume = VolumeAt(bell, GetEntityCoords(PlayerPedId()))
    if volume <= 0 then return end
    OneShotSeq = OneShotSeq + 1
    local id = ('once_%d_%d'):format(index, OneShotSeq)
    OneShots[id] = { index = index, expires = GetGameTimer() + (Config.Sound.oneShotSeconds or 30) * 1000 }
    SendNUIMessage({ action = 'play', id = id, loop = false, volume = volume })
end)

-- ------------------------------------------------------------
-- ring / stop the nearest bell (client export RingNearest)
-- ------------------------------------------------------------
local function RingNearest()
    local pos = GetEntityCoords(PlayerPedId())
    local nearestIndex, nearestDist = nil, nil
    for i, bell in ipairs(Config.Bells or {}) do
        local coords = BellCoords(bell)
        if coords then
            local dist = #(pos - coords)
            local range = bell.interactDistance or Config.CommandRange or 25.0
            if dist <= range and (not nearestDist or dist < nearestDist) then
                nearestIndex, nearestDist = i, dist
            end
        end
    end
    if not nearestIndex then
        Notify(_L('no_bell'), 'error')
        return false
    end
    TriggerServerEvent('MULTIchurchbells:server:toggle', nearestIndex)
    return true
end

exports('RingNearest', RingNearest)

-- ------------------------------------------------------------
-- native prompt at each bell
-- ------------------------------------------------------------
local PromptGroup = GetRandomIntInRange(0, 0xffffff)

local function RegisterPrompt(control, label, hold)
    local prompt = PromptRegisterBegin()
    PromptSetControlAction(prompt, control)
    PromptSetText(prompt, CreateVarString(10, 'LITERAL_STRING', label))
    PromptSetEnabled(prompt, true)
    PromptSetVisible(prompt, true)
    PromptSetHoldMode(prompt, hold)
    if not hold then PromptSetStandardMode(prompt, true) end
    PromptSetGroup(prompt, PromptGroup)
    PromptRegisterEnd(prompt)
    return prompt
end

local BellPrompt = nil

CreateThread(function()
    if not Config.UsePrompts then return end
    if not Config.Bells or #Config.Bells == 0 then
        print('[MULTIchurchbells] no bells configured: add them to Config.Bells in config.lua')
        return
    end
    Wait(500)

    local hold = Config.PromptHold ~= false
    BellPrompt = RegisterPrompt(Config.PromptControl or 0x760A9C6F, _L('prompt_ring', BellName(1)), hold)
    local range = Config.PromptDistance or 3.0
    local lastUse = 0
    local currentLabel = nil

    while true do
        local sleep = 500
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)

        local nearestIndex, nearestDist = nil, nil
        for i, bell in ipairs(Config.Bells) do
            local coords = BellCoords(bell)
            if coords then
                local dist = #(pos - coords)
                if dist <= range and (not nearestDist or dist < nearestDist) then
                    nearestIndex, nearestDist = i, dist
                end
            end
        end

        if nearestIndex and not IsPedDeadOrDying(ped, true) then
            sleep = 0
            local bell = Config.Bells[nearestIndex]
            local label
            if IsRinging(nearestIndex) then
                label = bell.stopPrompt or _L('prompt_stop', BellName(nearestIndex))
            else
                label = bell.prompt or _L('prompt_ring', BellName(nearestIndex))
            end
            if label ~= currentLabel then
                currentLabel = label
                PromptSetText(BellPrompt, CreateVarString(10, 'LITERAL_STRING', label))
            end
            PromptSetActiveGroupThisFrame(PromptGroup, CreateVarString(10, 'LITERAL_STRING', _L('prompt_group')))

            local completed
            if hold then
                completed = PromptHasHoldModeCompleted(BellPrompt)
            else
                completed = PromptHasStandardModeCompleted(BellPrompt, 0)
            end

            if completed and (GetGameTimer() - lastUse) > 500 then
                lastUse = GetGameTimer()
                TriggerServerEvent('MULTIchurchbells:server:toggle', nearestIndex)
                -- reset the prompt so it must be used again before the next ring
                PromptSetEnabled(BellPrompt, false)
                PromptSetVisible(BellPrompt, false)
                Wait(300)
                PromptSetEnabled(BellPrompt, true)
                PromptSetVisible(BellPrompt, true)
            end
        else
            currentLabel = nil
        end

        Wait(sleep)
    end
end)

-- ------------------------------------------------------------
-- target options (MULTItarget answers ox_target calls)
-- ------------------------------------------------------------
local function TargetRunning()
    return GetResourceState('ox_target') == 'started' or GetResourceState('MULTItarget') == 'started'
end

local function RemoveTargets()
    for _, zoneId in ipairs(TargetZones) do
        pcall(function() exports.ox_target:removeZone(zoneId) end)
    end
    TargetZones = {}
end

local function RegisterTargets()
    if not Config.UseTarget then return true end
    if not TargetRunning() then return false end
    RemoveTargets()
    local distance = Config.TargetDistance or 3.0
    local ok, err = pcall(function()
        for i, bell in ipairs(Config.Bells or {}) do
            local coords = BellCoords(bell)
            if coords then
                local zoneId = exports.ox_target:addSphereZone({
                    coords = coords,
                    radius = distance,
                    debug = false,
                    options = {
                        {
                            name = 'MULTIchurchbells:ring_' .. i,
                            icon = Config.TargetIcon or 'fa-solid fa-bell',
                            label = bell.prompt or _L('prompt_ring', BellName(i)),
                            distance = distance,
                            canInteract = function() return not IsRinging(i) end,
                            onSelect = function() TriggerServerEvent('MULTIchurchbells:server:toggle', i) end,
                        },
                        {
                            name = 'MULTIchurchbells:stop_' .. i,
                            icon = Config.TargetIcon or 'fa-solid fa-bell',
                            label = bell.stopPrompt or _L('prompt_stop', BellName(i)),
                            distance = distance,
                            canInteract = function() return IsRinging(i) end,
                            onSelect = function() TriggerServerEvent('MULTIchurchbells:server:toggle', i) end,
                        },
                    },
                })
                if zoneId then TargetZones[#TargetZones + 1] = zoneId end
            end
        end
    end)
    if not ok then
        print(('[MULTIchurchbells] could not add target options: %s'):format(tostring(err)))
        return false
    end
    return true
end

local function RegisterTargetsLoop()
    CreateThread(function()
        for _ = 1, 60 do  -- tries for 30 seconds; a MULTItarget (re)start adds them again anyway
            if RegisterTargets() then return end
            Wait(500)
        end
    end)
end

if Config.UseTarget then RegisterTargetsLoop() end

-- MULTItarget restarted: its options are gone, add them again
AddEventHandler('onClientResourceStart', function(res)
    if not Config.UseTarget then return end
    if res == 'MULTItarget' or res == 'ox_target' then
        TargetZones = {}
        CreateThread(function()
            Wait(500)
            RegisterTargetsLoop()
        end)
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    RemoveTargets()
    if BellPrompt then PromptDelete(BellPrompt) end
end)
