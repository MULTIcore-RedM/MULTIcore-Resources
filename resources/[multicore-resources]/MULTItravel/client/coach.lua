-- ============================================================
-- MULTItravel :: the coach ride (client)
-- The leader's game (the first rider) makes the coach and its NPC driver at
-- the stop, sits the player down and, when the server says the coach leaves,
-- tells the driver to drive to the next town (TASK_VEHICLE_DRIVE_TO_COORD).
-- The leader also watches for the arrival and for a coach that makes no
-- progress. Every rider watches for a wrecked coach or a dead driver, and
-- for himself getting off. The skip key fades the player to the town.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

local ride = nil    -- the ride this player is on (see startRide)

-- natives (femga natives.json)
local SET_RANDOM_OUTFIT_VARIATION = 0x283978A15512B2FE  -- _SET_RANDOM_OUTFIT_VARIATION
local TASK_VEHICLE_DRIVE_TO_COORD = 0xE2A2AA2F659D77A7  -- TASK_VEHICLE_DRIVE_TO_COORD
local GET_PED_IN_DRAFT_HARNESS = 0xA8BA0BAE0173457B    -- _GET_PED_IN_DRAFT_HARNESS (vehicle, index)

local function entFromNet(net)
    net = tonumber(net)
    if not net or not NetworkDoesEntityExistWithNetworkId(net) then return nil end
    local e = NetworkGetEntityFromNetworkId(net)
    if e and e ~= 0 and DoesEntityExist(e) then return e end
    return nil
end

local function hud()
    if not ride then
        MT.Ui({ action = 'ride', show = false })
        return
    end
    local b = MT.Stop(ride.to)
    local msg = { action = 'ride', show = true, to = b and MT.TownLabel(b.town) or ride.to, state = ride.state,
        skip = Config.Coach.AllowSkip ~= false and ride.seated == true }
    if ride.state == 'boarding' then
        msg.left = math.max(0, math.floor((ride.departAt - GetGameTimer()) / 1000))
    elseif ride.veh and DoesEntityExist(ride.veh) and b then
        msg.km = math.floor(#(GetEntityCoords(ride.veh) - MT.V3(b.spawn)) / 100 + 0.5) / 10
    end
    MT.Ui(msg)
end

local function endLocal()
    ride = nil
    MT.CoachBusy = false
    hud()
end

local function startRide(info)
    ride = {
        id = info.id, from = info.from, to = info.to, seat = info.seat, leader = info.leader == true,
        state = info.state or 'boarding', departAt = GetGameTimer() + (tonumber(info.departIn) or 0) * 1000,
        seated = false, offSince = nil, reported = false,
    }
    MT.CoachBusy = true
    MT.CloseScreen()
end

--- Puts the player in his seat (or any free passenger seat).
local function seatMe()
    if not ride or not ride.veh or not DoesEntityExist(ride.veh) then return false end
    local ped = PlayerPedId()
    if IsPedInVehicle(ped, ride.veh, false) then return true end
    local seat = ride.seat
    if not seat or not IsVehicleSeatFree(ride.veh, seat) then
        seat = nil
        for _, s in ipairs(Config.Coach.Seats or {}) do
            if IsVehicleSeatFree(ride.veh, s) then seat = s break end
        end
    end
    if not seat then return false end
    SetPedIntoVehicle(ped, ride.veh, seat)
    ride.seated = true
    return true
end

--- Tells the NPC driver to drive to the stop (the leader's game only).
local function drive()
    if not ride or not ride.veh or not ride.driver then return end
    local veh, drv = ride.veh, ride.driver
    if not DoesEntityExist(veh) or not DoesEntityExist(drv) then return end
    NetworkRequestControlOfEntity(veh)
    NetworkRequestControlOfEntity(drv)
    local deadline = GetGameTimer() + 2000
    while (not NetworkHasControlOfEntity(drv) or not NetworkHasControlOfEntity(veh)) and GetGameTimer() < deadline do Wait(50) end
    local b = MT.Stop(ride.to)
    if not b then return end
    local C = Config.Coach
    FreezeEntityPosition(veh, false)
    SetBlockingOfNonTemporaryEvents(drv, true)
    SetPedKeepTask(drv, true)
    local ok = pcall(TaskVehicleDriveToCoord, drv, veh, b.spawn.x + 0.0, b.spawn.y + 0.0, b.spawn.z + 0.0,
        (tonumber(C.DriveSpeed) or 8.0) + 0.0, 0, GetEntityModel(veh), tonumber(C.DrivingStyle) or 786603, (tonumber(C.StopRange) or 8.0) + 0.0, -1.0)
    if not ok then
        Citizen.InvokeNative(TASK_VEHICLE_DRIVE_TO_COORD, drv, veh, b.spawn.x + 0.0, b.spawn.y + 0.0, b.spawn.z + 0.0,
            (tonumber(C.DriveSpeed) or 8.0) + 0.0, 0, GetEntityModel(veh), tonumber(C.DrivingStyle) or 786603, (tonumber(C.StopRange) or 8.0) + 0.0, -1.0)
    end
    ride.best, ride.bestAt = #(GetEntityCoords(veh) - MT.V3(b.spawn)), GetGameTimer()
end

--- The leader's game makes the coach and the driver at the stop.
local function spawnCoach(id)
    local a = MT.Stop(ride and ride.from)
    if not a then return end
    local C = Config.Coach
    local vehHash = MT.LoadModel(C.Model, C.Fallbacks, 10000)
    local drvHash = MT.LoadModel(C.DriverModel, C.DriverFallbacks, 10000)
    if not ride or ride.id ~= id then return end
    if not vehHash or not drvHash then
        TriggerServerEvent('MULTItravel:server:coachFailed', id)
        return
    end
    local sp = a.spawn
    RequestCollisionAtCoord(sp.x + 0.0, sp.y + 0.0, sp.z + 0.0)
    local veh = CreateVehicle(vehHash, sp.x + 0.0, sp.y + 0.0, sp.z + 0.0, sp.w + 0.0, true, false, false, false)
    if not veh or veh == 0 then
        TriggerServerEvent('MULTItravel:server:coachFailed', id)
        return
    end
    SetEntityAsMissionEntity(veh, true, true)
    SetVehicleOnGroundProperly(veh)
    local drv = CreatePed(drvHash, sp.x + 0.0, sp.y + 0.0, sp.z + 1.0, sp.w + 0.0, true, false, false, false)
    if not drv or drv == 0 then
        DeleteEntity(veh)
        TriggerServerEvent('MULTItravel:server:coachFailed', id)
        return
    end
    SetEntityAsMissionEntity(drv, true, true)
    Citizen.InvokeNative(SET_RANDOM_OUTFIT_VARIATION, drv, true)
    SetPedIntoVehicle(drv, veh, -1)
    SetBlockingOfNonTemporaryEvents(drv, true)
    SetPedKeepTask(drv, true)
    if C.DriverInvincible ~= false then SetEntityInvincible(drv, true) end
    SetModelAsNoLongerNeeded(vehHash)
    SetModelAsNoLongerNeeded(drvHash)
    local vehNet, drvNet = NetworkGetNetworkIdFromEntity(veh), NetworkGetNetworkIdFromEntity(drv)
    local deadline = GetGameTimer() + 5000
    while not (NetworkDoesEntityExistWithNetworkId(vehNet) and NetworkDoesEntityExistWithNetworkId(drvNet)) and GetGameTimer() < deadline do Wait(50) end
    if not ride or ride.id ~= id then
        DeleteEntity(drv)
        DeleteEntity(veh)
        return
    end
    ride.veh, ride.driver = veh, drv
    seatMe()
    -- the harnessed horses are their own entities: the server removes them with the coach
    local horses = {}
    for i = 0, 5 do
        local h = Citizen.InvokeNative(GET_PED_IN_DRAFT_HARNESS, veh, i)
        if h and h ~= 0 and DoesEntityExist(h) then
            SetEntityAsMissionEntity(h, true, true)
            horses[#horses + 1] = NetworkGetNetworkIdFromEntity(h)
        end
    end
    TriggerServerEvent('MULTItravel:server:coachSpawned', id, vehNet, drvNet, horses)
end

--- Joiners and a new leader: find the coach and driver from their network ids.
local function attach(info)
    if not ride or ride.id ~= info.id then return end
    local deadline = GetGameTimer() + 8000
    local veh, drv
    while GetGameTimer() < deadline do
        veh, drv = entFromNet(info.veh), entFromNet(info.driver)
        if veh then break end
        Wait(100)
    end
    if not ride or ride.id ~= info.id or not veh then return end
    ride.veh, ride.driver = veh, drv
    if not ride.seated then seatMe() end
end

-- ---------------------------------------------------------------
-- watching the ride
-- ---------------------------------------------------------------
local function watch(id)
    local C = Config.Coach
    while ride and ride.id == id do
        Wait(1000)
        if not ride or ride.id ~= id then break end
        local ped = PlayerPedId()
        local veh = ride.veh
        if veh and DoesEntityExist(veh) then
            local inside = IsPedInVehicle(ped, veh, false)
            if not inside and not ride.seated and ride.state == 'boarding' then inside = seatMe() end
            if inside then
                ride.offSince, ride.wasInside = nil, true
                local drv = ride.driver
                local wrecked = IsEntityDead(veh) or (drv ~= nil and (not DoesEntityExist(drv) or IsEntityDead(drv)))
                if wrecked and not ride.reported then
                    ride.reported = true
                    TriggerServerEvent('MULTItravel:server:coachBroken', id)
                end
            elseif ride.seated then
                ride.offSince = ride.offSince or GetGameTimer()
                if GetGameTimer() - ride.offSince > (tonumber(C.LeaveGraceSeconds) or 15) * 1000 then
                    TriggerServerEvent('MULTItravel:server:coachLeft', id)
                    endLocal()
                    break
                end
            end
            -- the leader: arrival and progress
            if ride.leader and ride.state == 'driving' and not ride.reported then
                local b = MT.Stop(ride.to)
                local dist = b and #(GetEntityCoords(veh) - MT.V3(b.spawn)) or 0
                if dist <= (tonumber(C.ArriveDistance) or 20.0) then
                    ride.reported = true
                    TriggerServerEvent('MULTItravel:server:coachArrived', id)
                elseif ride.best and dist < ride.best - (tonumber(C.StuckMinProgress) or 10.0) then
                    ride.best, ride.bestAt = dist, GetGameTimer()
                elseif ride.bestAt and GetGameTimer() - ride.bestAt > (tonumber(C.StuckSeconds) or 25) * 1000 then
                    ride.retries = (ride.retries or 0) + 1
                    if ride.retries <= (tonumber(C.StuckRetries) or 1) then
                        drive()
                    else
                        ride.reported = true
                        TriggerServerEvent('MULTItravel:server:coachStuck', id)
                    end
                end
            end
        elseif ride.wasInside and not ride.reported then
            -- the coach is gone from under the player
            ride.reported = true
            TriggerServerEvent('MULTItravel:server:coachBroken', id)
        end
        hud()
    end
end

-- the skip key
local function skipKeys(id)
    local key = MCI.Key(Config.Coach.SkipKey)
    while ride and ride.id == id do
        Wait(0)
        if ride and ride.id == id and ride.seated and Config.Coach.AllowSkip ~= false and IsControlJustPressed(0, key) then
            local ok, to = lib.callback.await('MULTItravel:coachSkip', false, id)
            if ok then
                local b = MT.Stop(to)
                endLocal()
                if b then MT.Teleport(MT.ArrivePoint(b)) end
                MT.Notify(_L('coach_arrived', b and MT.TownLabel(b.town) or ''), 'success')
            end
            Wait(1000)
        end
    end
end

local function begin(info)
    startRide(info)
    local id = info.id
    CreateThread(function() watch(id) end)
    CreateThread(function() skipKeys(id) end)
    hud()
end

-- ---------------------------------------------------------------
-- events from the server
-- ---------------------------------------------------------------
-- a new trip with this player as leader, or this player takes over the coach
RegisterNetEvent('MULTItravel:client:coachLead', function(info)
    if type(info) ~= 'table' then return end
    if ride and ride.id == info.id then
        ride.leader = true
        CreateThread(function()
            attach(info)
            if ride and ride.id == info.id and ride.state == 'driving' then drive() end
        end)
        return
    end
    begin(info)
    CreateThread(function() spawnCoach(info.id) end)
end)

-- a ticket for a coach that already waits at the stop
RegisterNetEvent('MULTItravel:client:coachJoin', function(info)
    if type(info) ~= 'table' then return end
    begin(info)
    if info.veh then CreateThread(function() attach(info) end) end
end)

-- the leader made the coach: get in
RegisterNetEvent('MULTItravel:client:coachVehicle', function(info)
    if type(info) ~= 'table' then return end
    CreateThread(function() attach(info) end)
end)

RegisterNetEvent('MULTItravel:client:coachDepart', function(id)
    if not ride or ride.id ~= id then return end
    ride.state = 'driving'
    ride.retries = 0
    if ride.leader then CreateThread(drive) end
    MT.Notify(_L('coach_departs'), 'info')
end)

RegisterNetEvent('MULTItravel:client:coachEnd', function(info)
    if type(info) ~= 'table' or not ride or ride.id ~= info.id then return end
    local veh = ride.veh
    local b = MT.Stop(info.to)
    endLocal()
    local town = b and MT.TownLabel(b.town) or ''
    if info.teleport then
        if b then MT.Teleport(MT.ArrivePoint(b)) end
        MT.Notify(_L('coach_end_' .. tostring(info.reason), town), 'info')
    else
        local ped = PlayerPedId()
        if veh and DoesEntityExist(veh) and IsPedInVehicle(ped, veh, false) then TaskLeaveVehicle(ped, veh, 0) end
        MT.Notify(_L('coach_arrived', town), 'success')
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not ride then return end
    MT.CoachBusy = false
end)
