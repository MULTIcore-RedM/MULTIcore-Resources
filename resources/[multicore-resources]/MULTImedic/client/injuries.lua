-- ============================================================
-- MULTImedic :: simple injuries (Config.Injuries.Enabled, default off)
-- A big health drop counts as a hit on a random body part (the server
-- decides whether it gets worse). A hurt leg means a limping walk and
-- walking only; a broken arm shakes the aim; a bleeding part costs health
-- now and then. Treatment and revives heal.
-- ============================================================

if not Config.Injuries.Enabled then return end

local RSGCore = exports['rsg-core']:GetCoreObject()
local I = Config.Injuries

local N = {   -- natives (femga / alloc8or natives.json)
    SET_PED_MAX_MOVE_BLEND_RATIO = 0x433083750C5E064A, -- (ped, value); per frame
    SET_LOCO      = 0x923583741DC87BCE, -- _SET_PED_DESIRED_LOCO_FOR_MODEL (ped, archetype); walk style, as MULTIemotes / rsg-radialmenu
    CLEAR_LOCO    = 0x4FD80C3DD84B817B, -- _CLEAR_PED_DESIRED_LOCO_FOR_MODEL (ped)
    -- 'injured_general' is a walk motion type, not a walk base: given to SET_LOCO it showed no limp
    SET_MOTION    = 0x89F5E7ADECCCB49C, -- _SET_PED_DESIRED_LOCO_MOTION_TYPE (ped, type), as MULTIemotes
    CLEAR_MOTION  = 0x58F7DB5BD8FA2288, -- _CLEAR_PED_DESIRED_LOCO_MOTION_TYPE (ped)
    RESTART_SHAKE = 0xC3E9E5D4F413B773, -- _RESTART_GAMEPLAY_CAM_SHAKE_WITH_NAME (name, intensity), as MULTIconsumables
    STOP_SHAKE    = 0x4285804FD65D8066, -- _STOP_GAMEPLAY_CAM_SHAKING_WITH_NAME (name, p1)
    -- _FAKE_SET_PED_LOCO_INJURED (ped, enabled): the name is only a guess in natives.json ("_FAKE_").
    -- Older versions switched it on for a hurt leg: it showed no limp, and it kept the stamina at about
    -- a third until a revive cleared the injuries (likely cause, UNVERIFIED in game). It is now only
    -- ever switched off, to undo what an older version left on the ped.
    FAKE_SET_PED_LOCO_INJURED = 0x8B3CB08158E98481,
}
local LIMP_BAG = 'medicLimp'        -- state bag: walk style of a limping player (every client puts it on that ped), false = none
local AIM_SHAKE = 'HAND_SHAKE'      -- camera shake name (natives.json lists it; MULTIconsumables uses it for shaky aim)
local LEVEL = { healthy = 0, injured = 1, broken = 2, bleeding = 3 }

local injuries = nil   -- latest table from the server
local limp, bleeding, armBroken = false, false, false
local aimShaking = false

local function limpStyle()
    local s = I.LimpWalkStyle
    return type(s) == 'string' and s ~= '' and s or false
end

local function apply(inj)
    injuries = type(inj) == 'table' and inj or nil
    limp, bleeding, armBroken = false, false, false
    if injuries then
        for part, state in pairs(injuries) do
            local lvl = LEVEL[state] or 0
            if state == 'bleeding' then bleeding = true end
            if I.LimpOnLegs and (part == 'left_leg' or part == 'right_leg') and lvl > 0 then limp = true end
            if (part == 'left_arm' or part == 'right_arm') and lvl >= LEVEL.broken then armBroken = true end
        end
    end
    LocalPlayer.state:set('isInjured', limp or bleeding, true)
    local style = limp and limpStyle() or false
    if LocalPlayer.state[LIMP_BAG] ~= style then LocalPlayer.state:set(LIMP_BAG, style, true) end
    Citizen.InvokeNative(N.FAKE_SET_PED_LOCO_INJURED, PlayerPedId(), false)
end

-- the server sends this (same event rsg-medic uses): (targetSrc, injuries, patientName)
RegisterNetEvent('rsg-medic:client:updateInjuries', function(targetSrc, inj)
    if tonumber(targetSrc) == GetPlayerServerId(PlayerId()) then apply(inj) end
end)

RegisterNetEvent('MULTIcore:client:characterSelected', function()
    local d = RSGCore.Functions.GetPlayerData()
    apply(d and d.metadata and d.metadata.injuries)
end)

RegisterNetEvent('RSGCore:Client:OnPlayerUnload', function() apply(nil) end)

-- resource (re)started while the character is already in the game
CreateThread(function()
    Wait(1000)
    if LocalPlayer.state.isLoggedIn then
        local d = RSGCore.Functions.GetPlayerData()
        apply(d and d.metadata and d.metadata.injuries)
    end
end)

-- hits
CreateThread(function()
    local last, lastPed = nil, nil
    local parts = I.Parts
    while true do
        Wait(250)
        local ped = PlayerPedId()
        if LocalPlayer.state.isLoggedIn and not MedicC.IsDead() then
            local h = GetEntityHealth(ped)
            if ped ~= lastPed then lastPed, last = ped, h end
            if h > 0 and last and last - h >= I.DamageThreshold then
                TriggerServerEvent('MULTImedic:server:bodyHit', parts[math.random(#parts)])
            end
            last = h
        else
            last = nil
        end
    end
end)

-- limp: cap the move speed every frame while a leg is hurt (walking only, no running or sprinting)
CreateThread(function()
    while true do
        if limp and not MedicC.IsDead() then
            Citizen.InvokeNative(N.SET_PED_MAX_MOVE_BLEND_RATIO, PlayerPedId(), I.LimpMaxMoveBlend + 0.0)
            Wait(0)
        else
            Wait(500)
        end
    end
end)

-- limp: the injured walk style on every limping player near us (own ped included). The walk style is
-- not synced by the game, so each client puts it on (as MULTIemotes does). A ragdoll, a respawn or a
-- look reload resets it, so it is put on again every LimpReapplyMs.
CreateThread(function()
    local applied = {}   -- [serverId] = { ped, style, at }
    while true do
        Wait(500)
        local now = GetGameTimer()
        local every = math.max(500, tonumber(I.LimpReapplyMs) or 3000)
        local myPly = PlayerId()
        local seen = {}
        for _, ply in ipairs(GetActivePlayers()) do
            local sid = GetPlayerServerId(ply)
            seen[sid] = true
            local v = Player(sid).state[LIMP_BAG]
            local style = type(v) == 'string' and v ~= '' and v or nil
            local ped = GetPlayerPed(ply)
            local a = applied[sid]
            if style then
                if ped ~= 0 and DoesEntityExist(ped) and not IsEntityDead(ped)
                    and (not a or a.ped ~= ped or a.style ~= style or now - a.at >= every) then
                    Citizen.InvokeNative(N.SET_LOCO, ped, 'default')
                    Citizen.InvokeNative(N.SET_MOTION, ped, style)
                    applied[sid] = { ped = ped, style = style, at = now }
                end
            elseif a then
                -- healed: back to the normal walk; MULTIemotes puts the player's own walk style back on
                -- (only for the own ped; another player's chosen style shows again when their ped is re-synced)
                if DoesEntityExist(a.ped) then
                    Citizen.InvokeNative(N.CLEAR_LOCO, a.ped)
                    Citizen.InvokeNative(N.CLEAR_MOTION, a.ped)
                end
                applied[sid] = nil
                if ply == myPly then TriggerEvent('MULTIemotes:client:reapplyWalk') end
            end
        end
        for sid in pairs(applied) do
            if not seen[sid] then applied[sid] = nil end
        end
    end
end)

-- broken arm: shaky aim
if (tonumber(I.ArmAimShake) or 0) > 0 then
    CreateThread(function()
        while true do
            Wait(250)
            local want = armBroken and not MedicC.IsDead() and IsPlayerFreeAiming(PlayerId())
            if want and not aimShaking then
                Citizen.InvokeNative(N.RESTART_SHAKE, AIM_SHAKE, I.ArmAimShake + 0.0)
                aimShaking = true
            elseif not want and aimShaking then
                Citizen.InvokeNative(N.STOP_SHAKE, AIM_SHAKE, false)
                aimShaking = false
            end
        end
    end)
end

-- bleeding
CreateThread(function()
    while true do
        Wait(I.BleedInterval * 1000)
        if bleeding and not MedicC.IsDead() and LocalPlayer.state.isLoggedIn then
            local ped = PlayerPedId()
            local h = GetEntityHealth(ped)
            if h > 0 then
                SetEntityHealth(ped, math.max(0, h - I.BleedDamage), 0)
                exports.MULTIcore:Notify({ text = _L('bleeding'), type = 'warning', duration = 3000 })
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if aimShaking then Citizen.InvokeNative(N.STOP_SHAKE, AIM_SHAKE, false) end
    if LocalPlayer.state[LIMP_BAG] then
        LocalPlayer.state:set(LIMP_BAG, false, true)
        Citizen.InvokeNative(N.CLEAR_LOCO, PlayerPedId())
        Citizen.InvokeNative(N.CLEAR_MOTION, PlayerPedId())
        TriggerEvent('MULTIemotes:client:reapplyWalk')
    end
end)
