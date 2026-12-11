-- MULTInpcs :: client
-- Every NPC in Config.Npcs (and any added with exports.MULTInpcs:AddNpc) is made on this
-- client when the player comes within Config.SpawnDistance and removed again beyond it.
-- The peds are local (not networked), so every player sees their own copy and nothing has
-- to be synced or cleaned up on the server.

local SET_RANDOM_OUTFIT_VARIATION   = 0x283978A15512B2FE
local EQUIP_META_PED_OUTFIT_PRESET  = 0x77FF8D35EEC6BBC4
local TASK_START_SCENARIO_IN_PLACE  = 0x524B54361229154F
local MODEL_TIMEOUT_MS = 5000

local npcs = {}        -- [id] = definition
local spawned = {}     -- [id] = ped
local warned = {}      -- [model] = true once a bad model was reported

local function opt(def, key)
    if def[key] ~= nil then return def[key] end
    return Config.Defaults[key]
end

local function loadModel(model)
    local hash = type(model) == 'number' and model or joaat(model)
    if not IsModelValid(hash) then
        if not warned[model] then
            warned[model] = true
            print('^1[MULTInpcs] ' .. _L('bad_model', tostring(model)) .. '^7')
        end
        return nil
    end
    RequestModel(hash)
    local deadline = GetGameTimer() + MODEL_TIMEOUT_MS
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do Wait(0) end
    if not HasModelLoaded(hash) then return nil end
    return hash
end

local function groundZ(c)
    if not Config.SnapToGround then return c.z end
    local found, gz = GetGroundZFor_3dCoord(c.x, c.y, c.z + 1.0, false)
    if found and math.abs(gz - c.z) < 3.0 then return gz end
    return c.z
end

local function makePed(def, c)
    local hash = loadModel(def.model)
    if not hash then return nil end
    local ped = CreatePed(hash, c.x, c.y, groundZ(c), c.w or 0.0, false, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not ped or ped == 0 then return nil end

    if def.outfit ~= nil then
        Citizen.InvokeNative(EQUIP_META_PED_OUTFIT_PRESET, ped, tonumber(def.outfit) or 0, false)
    else
        Citizen.InvokeNative(SET_RANDOM_OUTFIT_VARIATION, ped, true)
    end
    SetEntityHeading(ped, c.w or 0.0)

    if opt(def, 'invincible') then
        SetEntityInvincible(ped, true)
        SetEntityCanBeDamaged(ped, false)
    end
    if opt(def, 'ignore') then
        SetBlockingOfNonTemporaryEvents(ped, true)
    end
    if opt(def, 'frozen') then
        FreezeEntityPosition(ped, true)
    end

    if def.scenario then
        Citizen.InvokeNative(TASK_START_SCENARIO_IN_PLACE, ped, joaat(def.scenario), -1, true, 0, -1.0, false)
    elseif type(def.anim) == 'table' and def.anim.dict and def.anim.name then
        RequestAnimDict(def.anim.dict)
        local deadline = GetGameTimer() + MODEL_TIMEOUT_MS
        while not HasAnimDictLoaded(def.anim.dict) and GetGameTimer() < deadline do Wait(0) end
        if HasAnimDictLoaded(def.anim.dict) then
            TaskPlayAnim(ped, def.anim.dict, def.anim.name, 8.0, -8.0, -1, def.anim.flag or 1, 0.0, false, false, false)
        end
    end
    return ped
end

local function remove(id)
    local ped = spawned[id]
    spawned[id] = nil
    if ped and DoesEntityExist(ped) then DeleteEntity(ped) end
end

-- Config NPCs get ids 1, 2, 3 ...; scripts add their own with string ids.
for i, def in ipairs(Config.Npcs or {}) do
    if def.model and def.coords then
        npcs[i] = def
    else
        print('^1[MULTInpcs] ' .. _L('bad_entry', i) .. '^7')
    end
end

CreateThread(function()
    while true do
        local pos = GetEntityCoords(PlayerPedId())
        for id, def in pairs(npcs) do
            local c = def.coords
            local near = #(pos - vector3(c.x, c.y, c.z)) < Config.SpawnDistance
            if near and spawned[id] == nil then
                spawned[id] = makePed(def, c) or false   -- false: tried and failed, do not retry every second
            elseif not near and spawned[id] ~= nil then
                remove(id)
            end
        end
        Wait(Config.CheckEveryMs)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(spawned) do remove(id) end
end)

-- For other scripts (client side):
--   exports.MULTInpcs:AddNpc('my_guard', { model = 'S_M_M_ValDeputy_01', coords = vector4(...), scenario = '...' })
--   exports.MULTInpcs:RemoveNpc('my_guard')
--   exports.MULTInpcs:GetNpc('my_guard')  -> the ped while it is spawned, else nil
exports('AddNpc', function(id, def)
    if id == nil or type(def) ~= 'table' or not def.model or not def.coords then return false end
    remove(id)
    npcs[id] = def
    return true
end)

exports('RemoveNpc', function(id)
    remove(id)
    npcs[id] = nil
end)

exports('GetNpc', function(id)
    return spawned[id] or nil
end)

-- /npccoords : a line ready to paste into Config.Npcs
if Config.CoordsCommand and Config.CoordsCommand ~= '' then
    RegisterCommand(Config.CoordsCommand, function()
        local ped = PlayerPedId()
        local p = GetEntityCoords(ped)
        local found, gz = GetGroundZFor_3dCoord(p.x, p.y, p.z + 1.0, false)
        local z = found and gz or (p.z - 1.0)
        local line = ("{ model = 'A_M_M_ValFarmer_01', coords = vector4(%.2f, %.2f, %.2f, %.1f) },"):format(p.x, p.y, z, GetEntityHeading(ped))
        print(line)
        TriggerEvent('chat:addMessage', { args = { 'MULTInpcs', _L('coords_printed') } })
    end, false)
end

-- /npctest <model> : see a model in front of you before adding it (only you see it)
if Config.TestCommand and Config.TestCommand ~= '' then
    local testPed
    RegisterCommand(Config.TestCommand, function(_, args)
        local model = args[1]
        if not model then
            TriggerEvent('chat:addMessage', { args = { 'MULTInpcs', _L('test_usage', Config.TestCommand) } })
            return
        end
        if testPed and DoesEntityExist(testPed) then DeleteEntity(testPed) end
        local ped = PlayerPedId()
        local front = GetOffsetFromEntityInWorldCoords(ped, 0.0, 2.0, 0.0)
        local c = vector4(front.x, front.y, front.z, (GetEntityHeading(ped) + 180.0) % 360.0)
        local def = { model = model, outfit = tonumber(args[2]) }
        testPed = makePed(def, c)
        if not testPed then
            TriggerEvent('chat:addMessage', { args = { 'MULTInpcs', _L('bad_model', model) } })
            return
        end
        local mine = testPed
        SetTimeout((Config.TestSeconds or 30) * 1000, function()
            if mine and DoesEntityExist(mine) then DeleteEntity(mine) end
        end)
    end, false)
end
