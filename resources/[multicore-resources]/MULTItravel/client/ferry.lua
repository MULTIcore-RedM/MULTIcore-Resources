-- ============================================================
-- MULTItravel :: the ferry (client)
-- The ride: when the ferry leaves with the player, the screen fades to a
-- "Travelling to ..." card with a progress bar; at the next dock the player
-- stands on the landing again. The server decides who rides and when.
-- Near a dock the player sees when the ferry leaves ("Ferry to Saint Denis
-- leaves in 4:59"), worked out from the shared timetable and the server's
-- clock. A ferry boat lies at the dock for looks while the ferry is there.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

if not MT.FerryOn() then return end

local route = Config.Ferry.Route
local clock = nil           -- { epoch, now, timer = GetGameTimer() when received }
local riding = nil          -- { to, endsAt } while on the ferry
local boats = {}            -- dock id -> boat entity (local, for looks)
local lastText = nil

-- ---------------------------------------------------------------
-- the server's clock
-- ---------------------------------------------------------------
local function syncClock()
    local r = lib.callback.await('MULTItravel:ferryClock', false)
    if type(r) == 'table' and tonumber(r.epoch) and tonumber(r.now) then
        clock = { epoch = tonumber(r.epoch), now = tonumber(r.now), timer = GetGameTimer() }
    end
end

local function serverNow()
    return clock.now + math.floor((GetGameTimer() - clock.timer) / 1000)
end

CreateThread(function()
    while true do
        syncClock()
        Wait(clock and 300000 or 10000)  -- again every 5 minutes (or soon, when it failed)
    end
end)

-- ---------------------------------------------------------------
-- the ride
-- ---------------------------------------------------------------
local function setHidden(hidden)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, hidden)
    SetEntityInvincible(ped, hidden)
    SetEntityVisible(ped, not hidden)
end

local function stopRiding()
    riding = nil
    MT.FerryBusy = false
    setHidden(false)
    MT.Ui({ action = 'travel', show = false })
end

RegisterNetEvent('MULTItravel:client:ferryRide', function(info)
    if type(info) ~= 'table' then return end
    MT.FerryBusy = true
    MT.CloseScreen()
    local seconds = tonumber(info.seconds) or 60
    riding = { to = info.to, endsAt = GetGameTimer() + seconds * 1000 }
    MT.FadeOut()
    setHidden(true)
    MT.Ui({ action = 'travel', show = true, to = info.toLabel, seconds = seconds, final = info.final == true })
    MT.Notify(_L('ferry_departs', info.toLabel or ''), 'info')
    -- the server should end the ride; if it never does (restart), let the player go
    local mine = riding
    CreateThread(function()
        while riding == mine do
            Wait(1000)
            if riding == mine and GetGameTimer() > mine.endsAt + 60000 then
                stopRiding()
                MT.FadeIn()
            end
        end
    end)
end)

RegisterNetEvent('MULTItravel:client:ferryArrive', function(info)
    if type(info) ~= 'table' then return end
    local d = MT.Dock(info.dock)
    if not d then
        stopRiding()
        MT.FadeIn()
        return
    end
    MT.Ui({ action = 'travel', show = false })
    MT.Teleport(d.landing or d.agent, false)
    stopRiding()
    MT.FadeIn()
    if info.final then
        MT.Notify(_L('ferry_arrived', MT.DockLabel(info.dock)), 'success')
    else
        MT.Notify(_L('ferry_stopover', info.nextLabel or '', MT.Clock(info.seconds)), 'info', 10000)
    end
end)

-- ---------------------------------------------------------------
-- near a dock: countdown and the boat
-- ---------------------------------------------------------------
local function deleteBoat(id)
    if boats[id] and DoesEntityExist(boats[id]) then DeleteEntity(boats[id]) end
    boats[id] = nil
end

local function spawnBoat(id, d)
    local B = Config.Ferry.Boat
    local hash = MT.LoadModel(B.Model, B.Fallbacks, 10000)
    if not hash then return end
    local veh = CreateVehicle(hash, d.boat.x + 0.0, d.boat.y + 0.0, d.boat.z + 0.0, (d.boat.w or 0.0) + 0.0, false, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not veh or veh == 0 then return end
    SetEntityAsMissionEntity(veh, true, true)
    FreezeEntityPosition(veh, true)
    SetEntityInvincible(veh, true)
    boats[id] = veh
end

CreateThread(function()
    local B = Config.Ferry.Boat or {}
    local cdDist = tonumber(Config.Ferry.CountdownDistance) or 60.0
    while true do
        Wait(500)
        local text
        if clock and not riding then
            local now = serverNow()
            local seg, segStart = MT.FerryAt(now, clock.epoch)
            local pos = GetEntityCoords(PlayerPedId())
            for i, id in ipairs(route) do
                local d = MT.Dock(id)
                if d and d.agent then
                    local dist = #(pos - MT.V3(d.landing or d.agent))
                    local here = seg.kind == 'dock' and seg.at == i
                    -- the boat, for looks
                    if B.Enabled and d.boat then
                        if here and dist <= (tonumber(B.ShowDistance) or 250.0) then
                            if not boats[id] then spawnBoat(id, d) end
                        elseif boats[id] then
                            deleteBoat(id)
                        end
                    end
                    -- the countdown
                    if dist <= cdDist and not text then
                        if here then
                            text = _L('ferry_countdown', MT.DockLabel(route[i + seg.dir]), MT.Clock(segStart + seg.len - now))
                        else
                            local dep = MT.FerryDepartures(i, nil, now, clock.epoch, 1)[1]
                            if dep then text = _L('ferry_next', MT.DockLabel(route[i + dep.dir]), MT.Clock(dep.at - now)) end
                        end
                    end
                end
            end
        end
        if text ~= lastText then
            lastText = text
            MT.Ui({ action = 'countdown', show = text ~= nil, text = text })
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(boats) do deleteBoat(id) end
    if riding then
        setHidden(false)
        DoScreenFadeIn(0)
    end
end)
