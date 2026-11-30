-- ============================================================
-- MULTIwagons :: wagons stay in the world (Config.Persist, off by default)
-- A wagon that is out stays where it was left: its spot is saved every
-- Config.Persist.saveSeconds and when the script stops. When its owner leaves it stays
-- standing. After a restart the wagon is put back on its spot by the game of a player
-- who comes near it (its looks, name and storage are the same wagon). Its owner gets it
-- back as "their" wagon when they come online. Sending it away, selling or scrapping it,
-- or calling it somewhere else is what removes it.
-- ============================================================
local P = Config.Persist or {}
local wagons = MW.Wagons
local parked = {}        -- [wagonID] = { x, y, z, h }
local pending = {}       -- [wagonID] = { src, token, at } restore asked of a player
local tokens = 0

function MW.PersistOn() return P.enabled == true end

local function keep(e)
    -- the server keeps the entity when the player whose game made it leaves
    pcall(function() SetEntityOrphanMode(e, 2) end)
end

local function spotOf(netId)
    local e, pos = MW.Entity(netId)
    if not e then return nil end
    return { x = pos.x + 0.0, y = pos.y + 0.0, z = pos.z + 0.0, h = GetEntityHeading(e) + 0.0 }
end

function MW.SaveParked(netId)
    if not MW.PersistOn() then return end
    local r = wagons[netId]
    local spot = r and spotOf(netId)
    if not spot then return end
    local old = parked[r.wagonID]
    if old and math.abs(old.x - spot.x) < 0.5 and math.abs(old.y - spot.y) < 0.5 and math.abs((old.h or 0) - spot.h) < 5 then return end
    parked[r.wagonID] = spot
    MySQL.update('UPDATE rsg_wagons SET parked = ? WHERE id = ?', { json.encode(spot), r.wagonID })
end

function MW.SaveAllParked()
    for netId in pairs(wagons) do MW.SaveParked(netId) end
end

function MW.ClearParked(wagonID)
    wagonID = tonumber(wagonID)
    if not wagonID or not parked[wagonID] then return end
    parked[wagonID] = nil
    pending[wagonID] = nil
    MySQL.update('UPDATE rsg_wagons SET parked = NULL WHERE id = ?', { wagonID })
end

local function onlineByCitizen()
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local cid = src and MW.CitizenId(src)
        if cid then out[cid] = src end
    end
    return out
end

-- a player's game made the wagon back: register it like a called wagon
RegisterNetEvent('MULTIwagons:server:restoredWagon', function(netId, wagonID, token)
    local src = source
    wagonID, netId = tonumber(wagonID), tonumber(netId)
    local p = wagonID and pending[wagonID]
    if not p or p.src ~= src or p.token ~= token or not netId then return end
    pending[wagonID] = nil
    if MW.OutById(wagonID) then return end            -- its owner called it meanwhile
    local w = MW.Get(wagonID)
    if not w or not parked[wagonID] then
        local e = MW.Entity(netId)
        if e then DeleteEntity(e) end
        return
    end
    local owner = onlineByCitizen()[w.citizenid]
    MW.MarkOut(owner, netId, w)
    local e = MW.Entity(netId)
    if e then keep(e) end
    if owner then TriggerClientEvent('MULTIwagons:client:adoptWagon', owner, netId, w.id, w.model, w.custom.name) end
end)

CreateThread(function()
    if not MW.PersistOn() then return end
    while not MW.ready do Wait(500) end
    for _, row in ipairs(MySQL.query.await('SELECT id, parked FROM rsg_wagons WHERE parked IS NOT NULL') or {}) do
        local ok, spot = pcall(json.decode, row.parked)
        if ok and type(spot) == 'table' and tonumber(spot.x) then
            parked[tonumber(row.id)] = { x = tonumber(spot.x), y = tonumber(spot.y), z = tonumber(spot.z), h = tonumber(spot.h) or 0.0 }
        end
    end
    local n = 0
    for _ in pairs(parked) do n = n + 1 end
    print(('[MULTIwagons] %d wagon(s) parked in the world'):format(n))

    local nextSave = 0
    while true do
        Wait(5000)
        local now = os.time()
        if now >= nextSave then
            nextSave = now + (tonumber(P.saveSeconds) or 30)
            MW.SaveAllParked()
        end
        -- every wagon out: kept by the server, and handed to its owner when they are online
        local online = onlineByCitizen()
        for netId, r in pairs(wagons) do
            local e = MW.Entity(netId)
            if e then keep(e) end
            if not r.owner and r.citizenid and online[r.citizenid] then
                r.owner = online[r.citizenid]
                TriggerClientEvent('MULTIwagons:client:adoptWagon', r.owner, netId, r.wagonID, r.wagonModel, nil)
            end
        end
        -- parked wagons nobody has made yet: the nearest player's game puts them back
        local reach = tonumber(P.restoreDistance) or 200.0
        for wagonID, spot in pairs(parked) do
            local p = pending[wagonID]
            if not MW.OutById(wagonID) and not (p and now - p.at < 20) then
                local v = vector3(spot.x, spot.y, spot.z)
                local best, bestD
                for _, id in ipairs(GetPlayers()) do
                    local pos = MW.PlayerPos(id)
                    local d = pos and #(pos - v)
                    if d and d <= reach and (not bestD or d < bestD) then best, bestD = tonumber(id), d end
                end
                if best then
                    local w = MW.Get(wagonID)
                    if not w then
                        parked[wagonID] = nil
                    else
                        tokens = tokens + 1
                        pending[wagonID] = { src = best, token = tokens, at = now }
                        TriggerClientEvent('MULTIwagons:client:restoreWagon', best, {
                            id = w.id, model = w.model, custom = w.custom, x = spot.x, y = spot.y, z = spot.z, h = spot.h,
                            token = tokens, mine = w.citizenid == MW.CitizenId(best),
                        })
                    end
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    for id, p in pairs(pending) do if p.src == src then pending[id] = nil end end
end)
