-- ============================================================
-- MULTItravel :: ferry (server)
-- The server is the ferry's clock: the timetable (shared/main.lua) starts when
-- MULTItravel starts and runs round and round. Each second the server looks
-- where the ferry is; when it leaves a dock, every ticket holder for that way
-- who stands at the landing rides; when it reaches a dock, riders whose ticket
-- ends there are put ashore, through riders are put ashore too and must be
-- back at the landing before it leaves again.
-- Tickets live here only (one per player, gone when the player leaves).
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

if not MT.FerryOn() then
    function MT.FerryRiding() return false end
    lib.callback.register('MULTItravel:ferryClock', function() return nil end)
    lib.callback.register('MULTItravel:ferryOpen', function() return nil end)
    lib.callback.register('MULTItravel:ferryBuy', function() return { ok = false, err = 'off' } end)
    lib.callback.register('MULTItravel:ferryReturn', function() return { ok = false, err = 'off' } end)
    return
end

local epoch = os.time()     -- the timetable's start (the ferry lies at the first dock)
local tickets = {}          -- src -> { from, to, dir, at = dock index it waits at, price, riding, legTo }
local lastNum = nil         -- running number of the timetable segment last seen
local warned = {}           -- 'segment:seconds' -> true

local route = Config.Ferry.Route

function MT.FerryRiding(src)
    local t = tickets[src]
    return t ~= nil and t.riding == true
end

local function segByNum(num)
    local list = MT.FerrySegments()
    return list[((num - 1) % #list) + 1]
end

local function label(i) return MT.DockLabel(route[i]) end

-- ------------------------------------------------------------
-- what the dock screen shows
-- ------------------------------------------------------------
local function ferryState(src, dockId)
    local now = os.time()
    local idx = MT.DockIndex(dockId)
    local seg, segStart = MT.FerryAt(now, epoch)
    local where
    if seg.kind == 'dock' then
        where = { kind = 'dock', at = label(seg.at), next = label(seg.at + seg.dir), till = segStart + seg.len }
    else
        where = { kind = 'travel', from = label(seg.from), to = label(seg.to), till = segStart + seg.len }
    end
    local departures = {}
    for _, dir in ipairs({ 1, -1 }) do
        if route[idx + dir] then
            for _, d in ipairs(MT.FerryDepartures(idx, dir, now, epoch, 3)) do
                departures[#departures + 1] = { to = label(idx + dir), at = d.at }
            end
        end
    end
    table.sort(departures, function(a, b) return a.at < b.at end)
    local dests = {}
    for j, id in ipairs(route) do
        if j ~= idx then
            local legs, dir = MT.FerryLegs(dockId, id)
            local nextDep = MT.FerryDepartures(idx, dir, now, epoch, 1)[1]
            dests[#dests + 1] = { id = id, label = label(j), price = MT.FerryPrice(dockId, id), legs = legs, at = nextDep and nextDep.at or nil }
        end
    end
    local tk = tickets[src]
    local ticket
    if tk then
        ticket = { from = MT.DockLabel(tk.from), to = MT.DockLabel(tk.to), wait = label(tk.at), price = tk.price, riding = tk.riding == true }
        local d = not tk.riding and MT.FerryDepartures(tk.at, tk.dir, now, epoch, 1)[1]
        if d then ticket.at = d.at end
    end
    return {
        kind = 'ferry', id = dockId, label = MT.DockLabel(dockId), cash = MT.Cash(src), now = now,
        where = where, departures = departures, dests = dests, ticket = ticket,
        refund = Config.Ferry.RefundTicket ~= false, travelling = MT.Travelling(src),
    }
end

-- ------------------------------------------------------------
-- buy / hand back
-- ------------------------------------------------------------
local function doBuy(src, dockId, toId)
    local d = MT.Dock(dockId)
    local idx = MT.DockIndex(dockId)
    if not d or not idx then return false, 'no_stop' end
    local legs, dir = MT.FerryLegs(dockId, toId)
    if not legs then return false, 'no_stop' end
    if not MT.Near(src, d.agent, Config.MaxUseDistance) then return false, 'too_far' end
    if tickets[src] then return false, 'have_ticket' end
    if MT.Travelling(src) then return false, 'travelling' end
    local price = MT.FerryPrice(dockId, toId)
    local ok, err = MT.Pay(src, price, ('ferry ticket %s - %s'):format(dockId, toId))
    if not ok then return false, err end
    tickets[src] = { from = dockId, to = toId, dir = dir, at = idx, price = price }
    local nextDep = MT.FerryDepartures(idx, dir, os.time(), epoch, 1)[1]
    MT.Dbg(('%s bought a ferry ticket %s -> %s for %s'):format(src, dockId, toId, MT.Money(price)))
    TriggerEvent('MULTItravel:ferryTicket', src, dockId, toId, price)
    return true, nil, { price = price, to = toId, wait = nextDep and (nextDep.at - os.time()) or 0 }
end

local function doReturn(src, dockId)
    if Config.Ferry.RefundTicket == false then return false, 'no_refund' end
    local d = MT.Dock(dockId)
    if not d then return false, 'no_stop' end
    if not MT.Near(src, d.agent, Config.MaxUseDistance) then return false, 'too_far' end
    local tk = tickets[src]
    if not tk then return false, 'no_ticket' end
    if tk.riding then return false, 'travelling' end
    tickets[src] = nil
    MT.Refund(src, tk.price, 'ferry ticket returned')
    return true, nil, { price = tk.price }
end

lib.callback.register('MULTItravel:ferryClock', function()
    return { epoch = epoch, now = os.time() }
end)

lib.callback.register('MULTItravel:ferryOpen', function(src, dockId)
    if type(dockId) ~= 'string' or MT.RateLimited(src) then return nil end
    local d = MT.Dock(dockId)
    if not d or not MT.DockIndex(dockId) then return nil end
    if not MT.Near(src, d.agent, Config.MaxUseDistance) then
        MT.Notify(src, 'err_too_far', 'error')
        return nil
    end
    return ferryState(src, dockId)
end)

lib.callback.register('MULTItravel:ferryBuy', function(src, dockId, toId)
    if MT.RateLimited(src) then return { ok = false, err = 'busy' } end
    local ok, err, info = MT.Locked(src, doBuy, dockId, toId)
    if ok then
        MT.Notify(src, 'ferry_bought', 'success', MT.DockLabel(info.to), MT.Money(info.price), MT.Clock(info.wait))
    else
        MT.Notify(src, 'err_' .. tostring(err), 'error')
    end
    return { ok = ok == true, err = err, state = MT.Dock(dockId) and ferryState(src, dockId) or nil }
end)

lib.callback.register('MULTItravel:ferryReturn', function(src, dockId)
    if MT.RateLimited(src) then return { ok = false, err = 'busy' } end
    local ok, err, info = MT.Locked(src, doReturn, dockId)
    if ok then
        MT.Notify(src, 'ferry_returned', 'money', MT.Money(info.price))
    else
        MT.Notify(src, 'err_' .. tostring(err), 'error')
    end
    return { ok = ok == true, err = err, state = MT.Dock(dockId) and ferryState(src, dockId) or nil }
end)

-- ------------------------------------------------------------
-- departures and arrivals
-- ------------------------------------------------------------
--- The ferry leaves dock seg.at in direction seg.dir.
local function depart(seg, travel)
    local d = MT.Dock(route[seg.at])
    local toIdx = seg.at + seg.dir
    local n = 0
    for src, tk in pairs(tickets) do
        if not tk.riding and tk.at == seg.at and tk.dir == seg.dir then
            if d and MT.Near(src, d.landing or d.agent, tonumber(Config.Ferry.BoardDistance) or 25.0) and not MT.CoachRiding(src) then
                tk.riding, tk.legTo = true, toIdx
                n = n + 1
                TriggerClientEvent('MULTItravel:client:ferryRide', src, {
                    to = route[toIdx], toLabel = label(toIdx), seconds = travel.len,
                    final = route[toIdx] == tk.to,
                })
            elseif Config.Ferry.KeepMissedTicket ~= false then
                MT.Notify(src, 'ferry_missed_keep', 'error', label(seg.at))
            else
                tickets[src] = nil
                MT.Notify(src, 'ferry_missed', 'error', label(seg.at))
            end
        end
    end
    MT.Dbg(('ferry leaves %s for %s with %d rider(s)'):format(route[seg.at], route[toIdx], n))
end

--- The ferry reaches dock seg.to; `stay` is the dock segment that follows.
local function arrive(seg, stay)
    local n = 0
    for src, tk in pairs(tickets) do
        if tk.riding and tk.legTo == seg.to then
            n = n + 1
            if route[seg.to] == tk.to then
                tickets[src] = nil
                TriggerClientEvent('MULTItravel:client:ferryArrive', src, { dock = route[seg.to], final = true })
            else
                tk.riding, tk.legTo, tk.at = false, nil, seg.to
                TriggerClientEvent('MULTItravel:client:ferryArrive', src, {
                    dock = route[seg.to], final = false, seconds = stay.len,
                    nextLabel = label(seg.to + tk.dir),
                })
            end
        end
    end
    MT.Dbg(('ferry reaches %s, %d rider(s)'):format(route[seg.to], n))
end

--- Warns ticket holders waiting at a dock some seconds before the ferry leaves.
local function warn(seg, num, left)
    for _, w in ipairs(Config.Ferry.WarnSeconds or {}) do
        local key = num .. ':' .. w
        if left <= w and left > w - 5 and not warned[key] then
            warned[key] = true
            for src, tk in pairs(tickets) do
                if not tk.riding and tk.at == seg.at and tk.dir == seg.dir then
                    MT.Notify(src, 'ferry_warn', 'info', label(seg.at + seg.dir), MT.Clock(left))
                end
            end
        end
    end
end

CreateThread(function()
    local list, cycle = MT.FerrySegments()
    print(('[MULTItravel] ferry %s: one round takes %s'):format(table.concat(route, ' - '), MT.Clock(cycle)))
    while true do
        local now = os.time()
        local seg, segStart, num = MT.FerryAt(now, epoch)
        if lastNum and num > lastNum then
            for k = lastNum + 1, num do
                local prev, cur = segByNum(k - 1), segByNum(k)
                if prev.kind == 'dock' then depart(prev, cur) else arrive(prev, cur) end
            end
            warned = {}
        end
        lastNum = num
        if seg.kind == 'dock' then warn(seg, num, segStart + seg.len - now) end
        Wait(1000)
    end
end)

AddEventHandler('playerDropped', function()
    tickets[source] = nil
end)
