-- ============================================================
-- MULTIconsumables :: overeating (server)
-- Food and drink that would push hunger / thirst past Config.Overeat.FullAt fill a hidden
-- "stomach" (kept in memory only; it empties by itself in minutes). A warning first, then the
-- player throws up: the stomach empties and hunger / thirst drop. See Config.Overeat.
-- ============================================================

MC.Overeat = {}
local O = MC.Overeat
local stomach = {}      -- [src] = { v = overfull points, at = os.time() of the last change }
local vomitUntil = {}   -- [src] = GetGameTimer() until which the player is throwing up

local function cfg() return Config.Overeat end

local function need(src, key)
    local ok, v = pcall(function() return exports.MULTIhud:GetNeed(src, key) end)
    return ok and tonumber(v) or nil
end

--- The stomach after digesting since the last change.
local function current(src)
    local st = stomach[src]
    if not st then return 0 end
    local now = os.time()
    local digested = (cfg().DigestPerMinute or 0) * (now - st.at) / 60
    st.v = math.max(0, st.v - digested)
    st.at = now
    if st.v <= 0 then stomach[src] = nil return 0 end
    return st.v
end

--- Overfull points this item would add (0 when nothing goes past full). Call before the needs change.
function O.Measure(src, def)
    local C = cfg()
    if not C or not C.Enabled or type(def) ~= 'table' then return 0 end
    local full = C.FullAt or 100
    local total = 0
    local function part(key, delta, factor)
        delta = tonumber(delta) or 0
        if delta <= 0 then return end
        local cur = need(src, key)
        if not cur then return end
        local past = math.max(0, math.min(100, cur) + delta - full)
        total = total + math.min(past, delta) * factor
    end
    if C.CountHunger then part('hunger', def.hunger, 1.0) end
    if C.CountThirst then part('thirst', def.thirst, C.ThirstFactor or 1.0) end
    return total
end

function O.IsVomiting(src)
    return (vomitUntil[tonumber(src)] or 0) > GetGameTimer()
end

function O.Get(src) return current(tonumber(src)) end

--- Lets the player use items again straight away (self-test only; a pending throw-up still happens).
function O.ClearVomit(src) vomitUntil[tonumber(src)] = nil end

--- Throw up after `delayMs`: the vomit animation, the stomach empties, hunger and thirst drop.
function O.Vomit(src, delayMs)
    src = tonumber(src)
    local C = cfg()
    delayMs = math.max(0, tonumber(delayMs) or 0)
    stomach[src] = nil
    vomitUntil[src] = GetGameTimer() + delayMs + (C.VomitMs or 0)
    MC.Debug('overeat: %s throws up in %d ms', src, delayMs)
    SetTimeout(delayMs, function()
        if not MC.Player(src) then vomitUntil[src] = nil return end
        MC.Notify(src, 'overeat_vomit', 'error')
        TriggerClientEvent('MULTIconsumables:client:vomit', src, C.VomitDict, C.VomitClip, C.VomitMs)
        local function add(key, delta)
            if delta and delta ~= 0 then pcall(function() exports.MULTIhud:AddNeed(src, key, delta) end) end
        end
        add('hunger', -(C.HungerLoss or 0))
        add('thirst', -(C.ThirstLoss or 0))
        add('stress', C.StressAdd or 0)
        if (C.Sober or 0) > 0 and MC.Drunk then MC.Drunk.Add(src, -C.Sober) MC.Save(src) end
        TriggerEvent('MULTIconsumables:vomited', src)
    end)
end

--- Adds overfull points; warns or makes the player throw up. waitMs = eating animation still running.
function O.Add(src, points, waitMs)
    src = tonumber(src)
    local C = cfg()
    if not C or not C.Enabled or not src or (tonumber(points) or 0) <= 0 then return end
    if O.IsVomiting(src) then return end
    local v = current(src) + points
    stomach[src] = { v = v, at = os.time() }
    MC.Debug('overeat: %s stomach %.1f / %s', src, v, tostring(C.VomitAt))
    if C.VomitAt and v >= C.VomitAt then
        O.Vomit(src, (tonumber(waitMs) or 0) + (C.VomitDelayMs or 0))
    elseif (C.QueasyAt or 0) > 0 and v >= C.QueasyAt then
        MC.Notify(src, 'overeat_queasy', 'warning')
    elseif C.WarnFull then
        MC.Notify(src, 'overeat_full', 'info')
    end
end

local function forget(src) src = tonumber(src) if src then stomach[src], vomitUntil[src] = nil, nil end end
AddEventHandler('playerDropped', function() forget(source) end)
AddEventHandler('RSGCore:Server:OnPlayerUnload', function(src) forget(src) end)
AddEventHandler('MULTIcore:characterSelected', function(src) forget(src) end)

--- Overfull points in the player's stomach (0 = not overfull).
exports('GetOverfull', function(src) return O.Get(src) end)
--- Is the player throwing up from eating too much?
exports('IsVomiting', function(src) return O.IsVomiting(src) end)

if GetConvar('multicore_selftest', 'false') == 'true' then
    --- Test hook: sets the overfull points (0 empties the stomach).
    exports('_TestSetOverfull', function(src, v)
        src = tonumber(src)
        v = tonumber(v) or 0
        stomach[src] = v > 0 and { v = v, at = os.time() } or nil
        return true
    end)
end
