-- ============================================================
-- MULTItravel :: shared helpers (server and client)
-- Stops, docks, prices and the ferry timetable. The timetable is worked out
-- the same way on both sides from config/ferry.lua; only the start time
-- (epoch) comes from the server, which is the clock.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

MT = MT or {}

function MT.Round2(n) return math.floor((tonumber(n) or 0) * 100 + 0.5) / 100 end
function MT.Money(n) return ('%s%.2f'):format(Config.CurrencySign or '$', tonumber(n) or 0) end

--- m:ss (or h:mm:ss) for a number of seconds.
function MT.Clock(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
    if h > 0 then return ('%d:%02d:%02d'):format(h, m, s) end
    return ('%d:%02d'):format(m, s)
end

local function v3(v) return vector3(v.x + 0.0, v.y + 0.0, v.z + 0.0) end
MT.V3 = v3

-- ---------------------------------------------------------------
-- coach stops
-- ---------------------------------------------------------------
function MT.Stops()
    local out = {}
    if not Config.Coach or Config.Coach.Enabled == false then return out end
    for _, s in ipairs(Config.Coach.Stops or {}) do
        if s.enabled ~= false and s.id and s.agent and s.spawn then out[#out + 1] = s end
    end
    return out
end

function MT.Stop(id)
    for _, s in ipairs(MT.Stops()) do
        if s.id == id then return s end
    end
    return nil
end

function MT.TownLabel(town) return _L('town_' .. tostring(town)) end

--- Where a player who arrives without the coach stands (x, y, z, heading).
function MT.ArrivePoint(s)
    if s.arrive then return s.arrive end
    local h = math.rad(s.agent.w or 0.0)
    -- 1.5 m in front of the agent, looking at him
    local x = s.agent.x - math.sin(h) * 1.5
    local y = s.agent.y + math.cos(h) * 1.5
    return vector4(x, y, s.agent.z, ((s.agent.w or 0.0) + 180.0) % 360.0)
end

function MT.CoachKm(a, b)
    return #(v3(a.spawn) - v3(b.spawn)) / 1000.0
end

--- Ticket price from stop a to stop b (Config.PriceMultiplier applied).
function MT.CoachPrice(a, b)
    local C = Config.Coach
    local fixed = C.Routes and (C.Routes[a.id .. ':' .. b.id] or C.Routes[b.id .. ':' .. a.id])
    local price = tonumber(fixed) or ((tonumber(C.BasePrice) or 0) + (tonumber(C.PricePerKm) or 0) * MT.CoachKm(a, b))
    return MT.Round2(math.max(0, price) * (tonumber(Config.PriceMultiplier) or 1.0))
end

--- Expected ride time in seconds (road length / speed).
function MT.CoachSeconds(a, b)
    local speed = math.max(1.0, tonumber(Config.Coach.DriveSpeed) or 8.0)
    return math.floor(MT.CoachKm(a, b) * 1000.0 * (tonumber(Config.Coach.RoadFactor) or 1.4) / speed)
end

-- ---------------------------------------------------------------
-- ferry docks and timetable
-- ---------------------------------------------------------------
function MT.FerryOn()
    return Config.Ferry and Config.Ferry.Enabled ~= false and #(Config.Ferry.Route or {}) >= 2
end

function MT.Dock(id) return Config.Ferry and Config.Ferry.Docks and Config.Ferry.Docks[id] or nil end

function MT.DockIndex(id)
    for i, d in ipairs(Config.Ferry.Route or {}) do
        if d == id then return i end
    end
    return nil
end

function MT.DockLabel(id)
    local d = MT.Dock(id)
    return _L('dock_name', MT.TownLabel(d and d.town or id))
end

local function legSeconds(a, b)
    local t = Config.Ferry.TravelSeconds or {}
    return math.max(10, tonumber(t[a .. ':' .. b] or t[b .. ':' .. a] or Config.Ferry.DefaultTravelSeconds) or 240)
end

--- Legs between two docks on the line, and the direction (1 = towards the last dock, -1 = back).
function MT.FerryLegs(fromId, toId)
    local a, b = MT.DockIndex(fromId), MT.DockIndex(toId)
    if not a or not b or a == b then return nil end
    return math.abs(b - a), (b > a) and 1 or -1
end

function MT.FerryPrice(fromId, toId)
    local legs = MT.FerryLegs(fromId, toId)
    if not legs then return nil end
    return MT.Round2(legs * (tonumber(Config.Ferry.PricePerLeg) or 0) * (tonumber(Config.PriceMultiplier) or 1.0))
end

--- The timetable of one round: a list of segments
---   { kind = 'dock', at = i, dir = 1 | -1, start, len }      the ferry lies at dock i, then leaves in direction dir
---   { kind = 'travel', from = i, to = j, dir, start, len }   the ferry is on its way from dock i to dock j
--- start is seconds after the start of the round. Returns segments, round length.
local segCache, segKey
function MT.FerrySegments()
    local F = Config.Ferry
    local route = F.Route
    local n = #route
    local key = table.concat(route, ',') .. '|' .. tostring(F.BoardSeconds) .. '|' .. tostring(F.StopSeconds)
    if segCache and segKey == key then return segCache.list, segCache.cycle end
    local order = {}
    for i = 1, n do order[#order + 1] = i end
    for i = n - 1, 2, -1 do order[#order + 1] = i end
    local list, t = {}, 0
    for k, idx in ipairs(order) do
        local nxt = order[k + 1] or order[1]
        local dir = nxt > idx and 1 or -1
        local stay = (idx == 1 or idx == n) and F.BoardSeconds or F.StopSeconds
        stay = math.max(10, tonumber(stay) or 120)
        list[#list + 1] = { kind = 'dock', at = idx, dir = dir, start = t, len = stay }
        t = t + stay
        local go = legSeconds(route[idx], route[nxt])
        list[#list + 1] = { kind = 'travel', from = idx, to = nxt, dir = dir, start = t, len = go }
        t = t + go
    end
    segCache, segKey = { list = list, cycle = t }, key
    return list, t
end

--- Where the ferry is at time `now` (seconds, server clock) for a timetable started at `epoch`.
--- Returns seg, absolute start of that segment, a running number of the segment (goes up forever).
function MT.FerryAt(now, epoch)
    local list, cycle = MT.FerrySegments()
    local el = math.max(0, now - epoch)
    local c = math.floor(el / cycle)
    local r = el - c * cycle
    for i, s in ipairs(list) do
        if r >= s.start and r < s.start + s.len then
            return s, epoch + c * cycle + s.start, c * #list + i
        end
    end
    local s = list[#list]
    return s, epoch + c * cycle + s.start, c * #list + #list
end

--- The next `count` departures from dock index `idx` after `now` (dir nil = both ways).
--- Returns { { at = time, dir = 1 | -1 }, ... } soonest first.
function MT.FerryDepartures(idx, dir, now, epoch, count)
    local list, cycle = MT.FerrySegments()
    local out = {}
    local c0 = math.floor(math.max(0, now - epoch) / cycle)
    for c = c0, c0 + 2 do
        for _, s in ipairs(list) do
            if s.kind == 'dock' and s.at == idx and (dir == nil or s.dir == dir) then
                local dep = epoch + c * cycle + s.start + s.len
                if dep > now then out[#out + 1] = { at = dep, dir = s.dir } end
            end
        end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    while #out > (count or 1) do table.remove(out) end
    return out
end
