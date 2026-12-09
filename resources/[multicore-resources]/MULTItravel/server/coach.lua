-- ============================================================
-- MULTItravel :: stagecoach (server)
-- Sells coach tickets and keeps every trip: who rides, which seat, who drives
-- it (the "leader": the game of the first rider makes the coach and its NPC
-- driver, another rider takes over when the leader leaves), when it leaves,
-- and how it ends. The server checks the stop, the distance to the agent,
-- the cooldown and the money before anything moves, and ends any ride that
-- takes far too long by fading everyone to the town.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

local trips = {}        -- id -> trip
local riderTrip = {}    -- src -> trip id
local cooldown = {}     -- src -> os.time() from which the player may buy again
local nextId = 0

function MT.CoachRiding(src) return riderTrip[src] ~= nil end

local function riderCount(trip)
    local n = 0
    for _ in pairs(trip.riders) do n = n + 1 end
    return n
end

local function freeSeat(trip)
    local used = {}
    for _, seat in pairs(trip.riders) do used[seat] = true end
    for _, seat in ipairs(Config.Coach.Seats or {}) do
        if not used[seat] then return seat end
    end
    return nil
end

local function tripInfo(trip, src)
    return {
        id = trip.id, from = trip.from, to = trip.to, seat = trip.riders[src],
        leader = trip.leader == src, state = trip.state,
        departIn = math.max(0, trip.departAt - os.time()),
        veh = trip.veh, driver = trip.driver,
    }
end

local function deleteNet(netId)
    netId = tonumber(netId)
    if not netId then return end
    local ent = NetworkGetEntityFromNetworkId(netId)
    if ent and ent ~= 0 and DoesEntityExist(ent) then DeleteEntity(ent) end
end

--- Forgets a trip and removes its coach and driver after `delay` seconds.
local function cleanup(trip, delay)
    trip.state = 'done'
    trips[trip.id] = nil
    local veh, drv, horses = trip.veh, trip.driver, trip.horses or {}
    SetTimeout(math.max(0, tonumber(delay) or 0) * 1000, function()
        for _, h in ipairs(horses) do deleteNet(h) end
        deleteNet(drv)
        deleteNet(veh)
    end)
end

--- Ends a trip for everyone on it. teleport = fade everyone to the town (stuck, wrecked, too slow).
local function endTrip(trip, teleport, reason)
    if trip.state == 'done' then return end
    for src in pairs(trip.riders) do
        riderTrip[src] = nil
        TriggerClientEvent('MULTItravel:client:coachEnd', src, { id = trip.id, to = trip.to, teleport = teleport == true, reason = reason })
    end
    MT.Dbg(('coach %d %s -> %s ended (%s)'):format(trip.id, trip.from, trip.to, tostring(reason)))
    cleanup(trip, teleport and 3 or (tonumber(Config.Coach.DespawnSeconds) or 20))
end

--- Takes one player off a trip; the next rider takes over the coach when the leader goes.
local function removeRider(src, trip)
    trip.riders[src] = nil
    riderTrip[src] = nil
    if riderCount(trip) == 0 then
        cleanup(trip, 2)
        return
    end
    if trip.leader == src then
        trip.leader = next(trip.riders)
        TriggerClientEvent('MULTItravel:client:coachLead', trip.leader, tripInfo(trip, trip.leader))
        MT.Dbg(('coach %d: %s takes over'):format(trip.id, trip.leader))
    end
end

local function tripOf(src, id)
    local trip = trips[riderTrip[src] or -1]
    if not trip or trip.id ~= tonumber(id) then return nil end
    return trip
end

-- ------------------------------------------------------------
-- the ticket screen
-- ------------------------------------------------------------
local function coachState(src, a)
    local dests = {}
    for _, b in ipairs(MT.Stops()) do
        if b.id ~= a.id then
            local seats
            for _, t in pairs(trips) do
                if t.state == 'boarding' and t.from == a.id and t.to == b.id then
                    local n = #(Config.Coach.Seats or {}) - riderCount(t)
                    if n > 0 then seats = n end
                end
            end
            dests[#dests + 1] = {
                id = b.id, label = MT.TownLabel(b.town), price = MT.CoachPrice(a, b),
                km = math.floor(MT.CoachKm(a, b) * 10 + 0.5) / 10,
                minutes = math.max(1, math.floor(MT.CoachSeconds(a, b) / 60 + 0.5)),
                seats = seats,
            }
        end
    end
    table.sort(dests, function(x, y) return x.km < y.km end)
    return {
        kind = 'coach', id = a.id, label = MT.TownLabel(a.town), cash = MT.Cash(src),
        cooldown = math.max(0, (cooldown[src] or 0) - os.time()),
        skip = Config.Coach.AllowSkip ~= false, travelling = MT.Travelling(src),
        dests = dests,
    }
end

local function doBuy(src, fromId, toId)
    if not Config.Coach or Config.Coach.Enabled == false then return false, 'off' end
    local a, b = MT.Stop(fromId), MT.Stop(toId)
    if not a or not b or a.id == b.id then return false, 'no_stop' end
    if not MT.Near(src, a.agent, Config.MaxUseDistance) then return false, 'too_far' end
    if MT.Travelling(src) then return false, 'travelling' end
    if (cooldown[src] or 0) > os.time() then return false, 'cooldown' end
    if not Config.Coach.Seats or not Config.Coach.Seats[1] then return false, 'failed' end
    local price = MT.CoachPrice(a, b)
    -- a coach for the same ride that still waits at the stop
    local join
    if Config.Coach.ShareRides ~= false then
        for _, t in pairs(trips) do
            if t.state == 'boarding' and t.from == a.id and t.to == b.id and freeSeat(t) and os.time() < t.departAt - 1 then
                join = t
                break
            end
        end
    end
    local ok, err = MT.Pay(src, price, ('coach ticket %s - %s'):format(a.id, b.id))
    if not ok then return false, err end
    cooldown[src] = os.time() + (tonumber(Config.Coach.CooldownSeconds) or 0)
    if join then
        join.riders[src] = freeSeat(join)
        riderTrip[src] = join.id
        TriggerClientEvent('MULTItravel:client:coachJoin', src, tripInfo(join, src))
    else
        nextId = nextId + 1
        local trip = {
            id = nextId, from = a.id, to = b.id, leader = src, riders = { [src] = Config.Coach.Seats[1] },
            state = 'boarding', departAt = os.time() + math.max(3, tonumber(Config.Coach.BoardSeconds) or 15),
            expected = MT.CoachSeconds(a, b),
        }
        trips[trip.id] = trip
        riderTrip[src] = trip.id
        TriggerClientEvent('MULTItravel:client:coachLead', src, tripInfo(trip, src))
    end
    MT.Dbg(('%s bought a coach ticket %s -> %s for %s%s'):format(src, a.id, b.id, MT.Money(price), join and ' (shared)' or ''))
    TriggerEvent('MULTItravel:coachTicket', src, a.id, b.id, price)
    return true, nil, { price = price, to = b.id, shared = join ~= nil }
end

lib.callback.register('MULTItravel:coachOpen', function(src, stopId)
    if type(stopId) ~= 'string' or MT.RateLimited(src) then return nil end
    local a = MT.Stop(stopId)
    if not a then return nil end
    if not MT.Near(src, a.agent, Config.MaxUseDistance) then
        MT.Notify(src, 'err_too_far', 'error')
        return nil
    end
    return coachState(src, a)
end)

lib.callback.register('MULTItravel:coachBuy', function(src, stopId, toId)
    if MT.RateLimited(src) then return { ok = false, err = 'busy' } end
    local ok, err, info = MT.Locked(src, doBuy, stopId, toId)
    if ok then
        MT.Notify(src, info.shared and 'coach_bought_shared' or 'coach_bought', 'success', MT.TownLabel((MT.Stop(info.to) or {}).town), MT.Money(info.price))
    else
        MT.Notify(src, 'err_' .. tostring(err), 'error')
    end
    local a = MT.Stop(stopId)
    return { ok = ok == true, err = err, state = a and coachState(src, a) or nil }
end)

-- the player pressed the skip key: off the coach, fade to the town (the ticket is already paid)
lib.callback.register('MULTItravel:coachSkip', function(src, id)
    if Config.Coach.AllowSkip == false then return false end
    local trip = tripOf(src, id)
    if not trip then return false end
    local to = trip.to
    removeRider(src, trip)
    MT.Dbg(('%s skipped coach %d to %s'):format(src, trip.id, to))
    return true, to
end)

-- ------------------------------------------------------------
-- reports from the riders' games
-- ------------------------------------------------------------
-- the leader made the coach and the driver
RegisterNetEvent('MULTItravel:server:coachSpawned', function(id, vehNet, drvNet, horses)
    local src = source
    local trip = tripOf(src, id)
    local list = {}
    if type(horses) == 'table' then
        for i = 1, math.min(#horses, 6) do list[#list + 1] = tonumber(horses[i]) end
    end
    if not trip or trip.leader ~= src then
        -- the trip ended meanwhile: take the new coach away again
        for _, h in ipairs(list) do deleteNet(h) end
        deleteNet(drvNet)
        deleteNet(vehNet)
        return
    end
    trip.veh, trip.driver, trip.horses = tonumber(vehNet), tonumber(drvNet), list
    for r in pairs(trip.riders) do
        if r ~= src then TriggerClientEvent('MULTItravel:client:coachVehicle', r, tripInfo(trip, r)) end
    end
end)

-- the leader could not make the coach: fade everyone there
RegisterNetEvent('MULTItravel:server:coachFailed', function(id)
    local src = source
    local trip = tripOf(src, id)
    if trip and trip.leader == src then endTrip(trip, true, 'no_coach') end
end)

RegisterNetEvent('MULTItravel:server:coachArrived', function(id)
    local src = source
    local trip = tripOf(src, id)
    if not trip or trip.leader ~= src or trip.state ~= 'driving' then return end
    local b = MT.Stop(trip.to)
    if not b or not MT.Near(src, b.spawn, (tonumber(Config.Coach.ArriveDistance) or 20.0) + 40.0) then return end
    endTrip(trip, false, 'arrived')
end)

RegisterNetEvent('MULTItravel:server:coachStuck', function(id)
    local src = source
    local trip = tripOf(src, id)
    if trip and trip.leader == src and trip.state == 'driving' then endTrip(trip, true, 'stuck') end
end)

-- a rider saw the coach wrecked or the driver dead
RegisterNetEvent('MULTItravel:server:coachBroken', function(id)
    local src = source
    local trip = tripOf(src, id)
    if trip then endTrip(trip, true, 'broken') end
end)

-- a rider got off the coach and stayed off
RegisterNetEvent('MULTItravel:server:coachLeft', function(id)
    local src = source
    local trip = tripOf(src, id)
    if not trip then return end
    removeRider(src, trip)
    MT.Notify(src, 'coach_left', 'error')
end)

-- ------------------------------------------------------------
-- departures and the long-ride guard
-- ------------------------------------------------------------
CreateThread(function()
    while true do
        Wait(1000)
        local now = os.time()
        for _, trip in pairs(trips) do
            if trip.state == 'boarding' and now >= trip.departAt then
                if trip.veh then
                    trip.state, trip.startedAt = 'driving', now
                    for r in pairs(trip.riders) do TriggerClientEvent('MULTItravel:client:coachDepart', r, trip.id) end
                    MT.Dbg(('coach %d %s -> %s leaves with %d rider(s)'):format(trip.id, trip.from, trip.to, riderCount(trip)))
                elseif now >= trip.departAt + 15 then
                    endTrip(trip, true, 'no_coach')
                end
            elseif trip.state == 'driving' then
                local limit = trip.expected * (tonumber(Config.Coach.MaxRideFactor) or 3.0) + 60
                if now - trip.startedAt > limit then endTrip(trip, true, 'too_slow') end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local trip = trips[riderTrip[src] or -1]
    if trip then removeRider(src, trip) end
    riderTrip[src], cooldown[src] = nil, nil
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, trip in pairs(trips) do
        for _, h in ipairs(trip.horses or {}) do deleteNet(h) end
        deleteNet(trip.driver)
        deleteNet(trip.veh)
    end
end)
