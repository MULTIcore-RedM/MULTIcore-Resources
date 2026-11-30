-- ============================================================
-- MULTIconsumables :: smoking with the cigarette / cigar / pipe in the mouth (server)
-- The item is taken and lit in MC.Use; the client holds it in the mouth or hand. Each puff
-- the client reports gives one share of the item's stress relief, checked here: no more
-- puffs than the kind has, not faster than the puff animation, not after it burnt down.
-- ============================================================

MC.Smoke = {}
local SM = MC.Smoke
local active = {}   -- [src] = { name, token, kind, puffs, max, share, last, gap, expires }

local function kindCfg(key) return Config.Smoking.Kinds and Config.Smoking.Kinds[key] end

function SM.Active(src)
    local s = active[tonumber(src)]
    if not s then return false end
    if os.time() > s.expires then active[tonumber(src)] = nil return false end
    return true
end

--- Shortest puff animation of a kind (male / female), in ms.
local function puffMs(K)
    local ms = K.puff and K.puff.ms or 3000
    if K.puffFemale and K.puffFemale.ms and K.puffFemale.ms < ms then ms = K.puffFemale.ms end
    return ms
end

function SM.Start(src, name, def, anim, token)
    src = tonumber(src)
    local K = kindCfg(anim.smoke)
    if not K then return false end
    local max = math.max(1, math.floor(tonumber(K.puffs) or 1))
    local stress = tonumber(def.stress) or 0
    active[src] = {
        name = name, token = token, kind = anim.smoke, puffs = 0, max = max,
        share = stress / max, last = 0, substance = def.substance,
        gap = math.max(0, puffMs(K) - (Config.Smoking.PuffSlackMs or 0)),
        expires = os.time() + math.floor(tonumber(K.burnSeconds) or 300) + 30,
    }
    if Config.Smoking.Help then
        MC.Notify(src, 'smoke_help', 'info', Config.Smoking.PuffKey or '?', Config.Smoking.PutOutKey or '?')
    end
    MC.Debug('%s lit %s (%d puffs, %.2f stress each)', src, name, max, stress / max)
    return true
end

-- a puff: one share of the stress relief (weaker with the tobacco habit's tolerance)
function SM.Puff(src, token)
    src = tonumber(src)
    local s = active[src]
    if not s or s.token ~= token then return false end
    if os.time() > s.expires then active[src] = nil return false end
    local now = GetGameTimer()
    if s.last > 0 and now - s.last < s.gap then return false end
    if s.puffs >= s.max or MC.Blackout[src] then return false end
    s.last = now
    s.puffs = s.puffs + 1
    local share = s.share
    if share < 0 and s.substance then
        local st = MC.Get(src)
        if st then share = share * MC.Addiction.ToleranceMult(st, s.substance) end
    end
    if share ~= 0 then pcall(function() exports.MULTIhud:AddNeed(src, 'stress', share) end) end
    TriggerEvent('MULTIconsumables:puffed', src, s.name, s.puffs, s.max)
    MC.Debug('%s puff %d / %d of %s (stress %.2f)', src, s.puffs, s.max, s.name, share)
    if s.puffs >= s.max then active[src] = nil end
    return true
end

RegisterNetEvent('MULTIconsumables:server:puff', function(token) SM.Puff(source, token) end)

--- Ends the session that has this token (put out, burnt down, dead, never lit).
function SM.End(src, token)
    src = tonumber(src)
    local s = active[src]
    if s and s.token == token then active[src] = nil end
end

RegisterNetEvent('MULTIconsumables:server:smokeEnd', function(token) SM.End(source, token) end)

local function forget(src) src = tonumber(src) if src then active[src] = nil end end
AddEventHandler('playerDropped', function() forget(source) end)
AddEventHandler('RSGCore:Server:OnPlayerUnload', function(src) forget(src) end)
AddEventHandler('MULTIcore:characterSelected', function(src) forget(src) end)

--- Is the player smoking a cigarette / cigar / pipe held in the mouth or hand?
exports('IsSmoking', function(src) return SM.Active(src) end)

if GetConvar('multicore_selftest', 'false') == 'true' then
    --- Test hook: the smoking session ({ name, puffs, max, share } copy) or nil.
    exports('_TestSmoke', function(src)
        local s = active[tonumber(src)]
        return s and { name = s.name, token = s.token, puffs = s.puffs, max = s.max, share = s.share } or nil
    end)
    --- Test hook: one puff as if the client reported it (skips the time between puffs).
    exports('_TestPuff', function(src)
        local s = active[tonumber(src)]
        if not s then return false end
        s.last = 0
        return SM.Puff(src, s.token)
    end)
end
