-- ============================================================
-- MULTImedic :: town doctor (NPC) on the patient's screen
-- The server keeps the time, takes the fee and does the revive
-- (server/main.lua, Config.NpcDoctor). This file only shows it:
--   Mode 'npc'  - a doctor walks up and kneels by the player
--   Mode 'fade' - the screen fades out while the doctor works
-- Nothing is drawn in the world (no markers, dots or 3D text).
-- ============================================================

local dbg = MedicC.dbg

local N = {   -- natives (femga natives.json)
    SET_RANDOM_OUTFIT_VARIATION       = 0x283978A15512B2FE, -- _SET_RANDOM_OUTFIT_VARIATION (ped, p1)
    TASK_GO_TO_ENTITY                 = 0x6A071245EB0D1882, -- (ped, target, duration, distance, speed, p5, p6)
    TASK_TURN_PED_TO_FACE_ENTITY      = 0x5AD23D40115353AC, -- (ped, targetEntity, duration, p3, p4, p5)
    TASK_START_SCENARIO_IN_PLACE_HASH = 0x524B54361229154F, -- (ped, scenarioHash, duration, playEnterAnim, conditionalHash, heading, p6)
    TASK_WANDER_STANDARD              = 0xBB9CE077274F6A1B, -- (ped, p1, p2)
    CLEAR_PED_TASKS                   = 0xE1EF3C1216AFF2CD, -- (ped, p1, p2)
}

local doc = nil       -- the doctor ped (only while a visit runs)
local visit = 0       -- bumped on every visit and every leave, so old threads stop
local faded = false   -- this file faded the screen out ('fade' mode)

local function removeDoctor()
    if doc and DoesEntityExist(doc) then
        SetEntityAsMissionEntity(doc, true, true)
        DeleteEntity(doc)
    end
    doc = nil
end

local function fadeBackIn()
    if faded then
        faded = false
        DoScreenFadeIn(800)
    end
end

-- a spot SpawnDistance metres from the player, on the ground
local function startSpot(pos, dist)
    local a = math.random() * math.pi * 2
    local x, y = pos.x + math.cos(a) * dist, pos.y + math.sin(a) * dist
    local found, gz = GetGroundZFor_3dCoord(x, y, pos.z + 10.0, false)
    return vector3(x, y, found and gz or pos.z), math.deg(math.atan(pos.y - y, pos.x - x)) - 90.0
end

local function spawnDoctor(cfg)
    local model = joaat(cfg.Model or 'u_m_m_valdoctor_01')
    if not IsModelValid(model) then dbg('town doctor: model not valid', cfg.Model) return nil end
    RequestModel(model, false)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(model) then dbg('town doctor: model did not load', cfg.Model) return nil end
    local me = PlayerPedId()
    local at, heading = startSpot(GetEntityCoords(me), tonumber(cfg.SpawnDistance) or 25.0)
    local ped = CreatePed(model, at.x, at.y, at.z, heading, cfg.Networked == true, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if not ped or ped == 0 then return nil end
    Citizen.InvokeNative(N.SET_RANDOM_OUTFIT_VARIATION, ped, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedKeepTask(ped, true)
    return ped
end

-- 'npc' mode: walk up (run if far), kneel, stay until the server revives the player
local function npcVisit(token, arrive, cfg)
    doc = spawnDoctor(cfg)
    if not doc then return end
    local me = PlayerPedId()
    -- speed 2.0 = run; p5 / p6 as GTA V scripts pass them (meaning UNVERIFIED in RDR2)
    Citizen.InvokeNative(N.TASK_GO_TO_ENTITY, doc, me, -1, 1.3, 2.0, 1073741824.0, 0)
    local reachBy = GetGameTimer() + math.max(1000, arrive * 1000 - 1500)
    while token == visit and doc and DoesEntityExist(doc) and GetGameTimer() < reachBy do
        if #(GetEntityCoords(doc) - GetEntityCoords(PlayerPedId())) < 1.8 then break end
        Wait(250)
    end
    if token ~= visit or not doc or not DoesEntityExist(doc) then return end
    me = PlayerPedId()
    -- stuck on the way (fence, river): put the doctor beside the player
    if #(GetEntityCoords(doc) - GetEntityCoords(me)) >= 1.8 then
        local p = GetOffsetFromEntityInWorldCoords(me, 0.9, 0.4, 0.0)
        SetEntityCoords(doc, p.x, p.y, p.z, false, false, false, false)
    end
    Citizen.InvokeNative(N.CLEAR_PED_TASKS, doc, true, true)
    Citizen.InvokeNative(N.TASK_TURN_PED_TO_FACE_ENTITY, doc, me, 1000, 0, 0, 0)
    Wait(1000)
    if token ~= visit or not doc or not DoesEntityExist(doc) then return end
    -- scenario from redm-info Scenarios.lua
    Citizen.InvokeNative(N.TASK_START_SCENARIO_IN_PLACE_HASH, doc, joaat(cfg.Scenario or 'WORLD_HUMAN_CROUCH_INSPECT'), -1, true, 0,
        GetEntityHeading(doc), false)
end

-- 'fade' mode: the screen goes dark shortly before the revive and comes back after it
local function fadeVisit(token, arrive, work)
    local fadeAt = GetGameTimer() + math.max(0, (arrive + work) * 1000 - 1500)
    while token == visit and GetGameTimer() < fadeAt do Wait(200) end
    if token ~= visit then return end
    faded = true
    DoScreenFadeOut(800)
    -- safety: never leave the screen black if the server's answer does not come
    SetTimeout(15000, function() if token == visit then fadeBackIn() end end)
end

RegisterNetEvent('MULTImedic:client:npcDoctorComing', function(arrive, work)
    local cfg = Config.NpcDoctor or {}
    visit = visit + 1
    local token = visit
    removeDoctor()
    arrive, work = tonumber(arrive) or 20, tonumber(work) or 8
    CreateThread(function()
        if cfg.Mode == 'fade' then fadeVisit(token, arrive, work) else npcVisit(token, arrive, cfg) end
    end)
    dbg('town doctor on the way', arrive, work)
end)

-- the visit is over (revived, or the player got up some other way): the doctor walks off and is removed
RegisterNetEvent('MULTImedic:client:npcDoctorLeave', function()
    visit = visit + 1
    local token = visit
    fadeBackIn()
    local ped = doc
    if not ped or not DoesEntityExist(ped) then doc = nil return end
    Citizen.InvokeNative(N.CLEAR_PED_TASKS, ped, true, true)
    Citizen.InvokeNative(N.TASK_WANDER_STANDARD, ped, 10.0, 10)
    SetTimeout(math.max(0, tonumber((Config.NpcDoctor or {}).LeaveSeconds) or 8) * 1000, function()
        if doc == ped then removeDoctor() elseif DoesEntityExist(ped) then
            SetEntityAsMissionEntity(ped, true, true)
            DeleteEntity(ped)
        end
        if token == visit then dbg('town doctor gone') end
    end)
end)

-- logging out mid-visit
RegisterNetEvent('RSGCore:Client:OnPlayerUnload', function()
    visit = visit + 1
    removeDoctor()
    fadeBackIn()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    removeDoctor()
    fadeBackIn()
end)
