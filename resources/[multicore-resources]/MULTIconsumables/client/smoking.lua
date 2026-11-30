-- ============================================================
-- MULTIconsumables :: cigarette / cigar / pipe held in the mouth (client)
-- The server took the item and lit it (server/60_smoking.lua). Here the prop sits on the
-- head bone (mouth) or the right hand, the player moves, rides and shoots freely, and:
--   tap  Config.Smoking.PuffKey   a puff (short upper-body animation; the server gives a share of relief)
--   hold Config.Smoking.PuffKey   mouth <-> hand
--   hold Config.Smoking.PutOutKey put it out
-- Same with the chat commands in Config.Smoking.Commands. No markers or 3D text in the world.
-- Natives (femga natives.json): GET_ENTITY_BONE_INDEX_BY_NAME, ATTACH_ENTITY_TO_ENTITY, TASK_PLAY_ANIM,
-- STOP_ANIM_TASK, IS_PLAYER_FREE_AIMING, IS_PED_SWIMMING, ACTIVATE_PHYSICS, particle natives below.
-- ============================================================

local RSGCore = exports['rsg-core']:GetCoreObject()
local S = nil            -- the smoke now: { name, token, K, def, fx, prop, where, endsAt, puffsLeft, puffing }
MCSmoking = {}

local PTFX = {
    REQUEST = 0xF2B2353BBC0D4E8F,            -- REQUEST_NAMED_PTFX_ASSET(hash)
    LOADED = 0x65BB72F29138F5D6,             -- HAS_NAMED_PTFX_ASSET_LOADED(hash)
    USE = 0xA10DB07FC234DD12,                -- USE_PARTICLE_FX_ASSET(name)
    START_ON_BONE = 0xD3BA6EC7F2FBD5E9,      -- START_PARTICLE_FX_LOOPED_ON_ENTITY_BONE(name, entity, x, y, z, rx, ry, rz, bone, scale, ax, ay, az)
    STOP = 0x22970F3A088B133B,               -- STOP_PARTICLE_FX_LOOPED(handle, p1)
}

local function C() return Config.Smoking end

local function key(name)
    local keys = RSGCore.Shared and RSGCore.Shared.Keybinds or {}
    return name and keys[name] or nil
end

local function notify(k, kind)
    pcall(function() exports.MULTIcore:Notify({ text = _L(k), type = kind or 'info' }) end)
end

local function loadModel(model)
    local hash = type(model) == 'string' and joaat(model) or model
    if not hash or not IsModelValid(hash) then return nil end
    RequestModel(hash)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(10) end
    return HasModelLoaded(hash) and hash or nil
end

local function loadDict(dict)
    if not dict or not DoesAnimDictExist(dict) then return false end
    RequestAnimDict(dict)
    local t = GetGameTimer() + 5000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < t do Wait(10) end
    return HasAnimDictLoaded(dict)
end

local function boneOf(ped, name)
    local b = GetEntityBoneIndexByName(ped, name or 'skel_head')
    if not b or b < 0 then b = GetEntityBoneIndexByName(ped, 'skel_head') end
    return b
end

--- Puts the prop on the mouth or hand spot of its kind.
local function attach(where)
    if not S or not S.prop or not DoesEntityExist(S.prop) then return end
    local ped = PlayerPedId()
    local spot = S.K[where] or S.K.mouth
    local p, r = spot.pos or { 0.0, 0.0, 0.0 }, spot.rot or { 0.0, 0.0, 0.0 }
    DetachEntity(S.prop, true, true)
    AttachEntityToEntity(S.prop, ped, boneOf(ped, spot.bone),
        p[1] + 0.0, p[2] + 0.0, p[3] + 0.0, r[1] + 0.0, r[2] + 0.0, r[3] + 0.0, true, true, false, true, 1, true)
end

local function deleteLater(obj, seconds)
    if not obj or not DoesEntityExist(obj) then return end
    if seconds and seconds > 0 then
        DetachEntity(obj, true, true)
        ActivatePhysics(obj)
        SetTimeout(math.floor(seconds * 1000), function()
            if DoesEntityExist(obj) then DeleteObject(obj) end
        end)
    else
        DetachEntity(obj, true, true)
        DeleteObject(obj)
    end
end

local function puffAnim(ped)
    if not S then return nil end
    if not IsPedMale(ped) and S.K.puffFemale then return S.K.puffFemale end
    return S.K.puff
end

local function exhale()
    local E = C().Exhale
    if not E or not E.Enabled or not S then return end
    CreateThread(function()
        local hash = joaat(E.Asset)
        Citizen.InvokeNative(PTFX.REQUEST, hash)
        local t = GetGameTimer() + 3000
        local function loaded() local v = Citizen.InvokeNative(PTFX.LOADED, hash) return v == true or v == 1 end
        while not loaded() and GetGameTimer() < t do Wait(10) end
        local ped = PlayerPedId()
        local p = E.Pos or { 0.0, 0.12, 0.0 }
        Citizen.InvokeNative(PTFX.USE, E.Asset)
        local h = Citizen.InvokeNative(PTFX.START_ON_BONE, E.Name, ped, p[1] + 0.0, p[2] + 0.0, p[3] + 0.0,
            0.0, 0.0, 0.0, boneOf(ped, 'skel_head'), (E.Scale or 0.08) + 0.0, false, false, false, Citizen.ResultAsInteger())
        if h and h ~= 0 then
            Wait(E.Ms or 1500)
            Citizen.InvokeNative(PTFX.STOP, h, false)
        end
    end)
end

--- Puts the smoke out. reason: 'out' (by hand), 'burnt', 'water', 'dead', or nil (quietly).
function MCSmoking.PutOut(reason)
    local cur = S
    if not cur then return end
    S = nil
    local ped = PlayerPedId()
    if cur.puffing and cur.anim then StopAnimTask(ped, cur.anim.dict, cur.anim.clip, 1.0) end
    deleteLater(cur.prop, C().DropOnOut and reason and C().DropSeconds or 0)
    TriggerServerEvent('MULTIconsumables:server:smokeEnd', cur.token)
    if reason == 'out' then notify('smoke_out')
    elseif reason == 'burnt' then notify('smoke_burnt')
    elseif reason == 'water' then notify('smoke_wet', 'error') end
end

--- Mouth <-> hand.
function MCSmoking.Toggle()
    if not S or S.puffing then return end
    S.where = S.where == 'mouth' and 'hand' or 'mouth'
    attach(S.where)
end

--- Takes it out of the mouth (before throwing up, for example).
function MCSmoking.ToHand()
    if S and S.where == 'mouth' then S.where = 'hand' attach('hand') end
end

function MCSmoking.IsSmoking() return S ~= nil end

--- One puff: short animation with the smoke in the hand, then back where it was.
function MCSmoking.Puff()
    if not S or S.puffing or S.puffsLeft <= 0 then return end
    local ped = PlayerPedId()
    if IsEntityDead(ped) or LocalPlayer.state.inv_busy then return end
    local mounted = IsPedOnMount(ped) or IsPedInAnyVehicle(ped, false)
    if mounted and not C().PuffOnMount then return end
    if not C().PuffWhileAiming and IsPlayerFreeAiming(PlayerId()) then return end
    local anim = puffAnim(ped)
    if not anim or not loadDict(anim.dict) then return end
    local cur = S
    cur.puffing, cur.anim = true, anim
    CreateThread(function()
        attach('hand')
        TaskPlayAnim(ped, anim.dict, anim.clip, 8.0, -8.0, anim.ms or 3000, C().PuffFlag or 30, 0, false, false, false)
        RemoveAnimDict(anim.dict)
        cur.puffsLeft = cur.puffsLeft - 1
        TriggerServerEvent('MULTIconsumables:server:puff', cur.token)
        if cur.fx and MCFx then MCFx.Play(cur.fx) end
        local stopAt = GetGameTimer() + (anim.ms or 3000)
        while GetGameTimer() < stopAt and S == cur do
            Wait(0)
            if not C().PuffWhileAiming and IsPlayerFreeAiming(PlayerId()) then break end
        end
        if S ~= cur then return end
        StopAnimTask(ped, anim.dict, anim.clip, 1.0)
        cur.puffing = false
        attach(cur.where)
        exhale()
        if cur.puffsLeft <= 0 then MCSmoking.PutOut('burnt') end
    end)
end

--- Lights a smoke (client/use.lua, kind 'mouth'). a = the Config.Anims entry, def = the item.
function MCSmoking.Light(name, token, a, def)
    if S then MCSmoking.PutOut(nil) end
    local K = C().Kinds and C().Kinds[a.smoke]
    if not K then return end
    local ped = PlayerPedId()
    local hash = loadModel(def.smokeProp or K.prop)
    if not hash then
        TriggerServerEvent('MULTIconsumables:server:smokeEnd', token)
        return
    end
    local c = GetEntityCoords(ped)
    local obj = CreateObject(hash, c.x, c.y, c.z + 0.2, true, true, false, false, true)
    SetModelAsNoLongerNeeded(hash)
    S = {
        name = name, token = token, K = K, def = def, prop = obj,
        fx = MCSmokeFxFor(def),
        where = C().StartIn == 'hand' and 'hand' or 'mouth',
        endsAt = GetGameTimer() + math.floor((tonumber(K.burnSeconds) or 300) * 1000),
        puffsLeft = math.max(1, math.floor(tonumber(K.puffs) or 1)),
        puffing = false,
    }
    attach(S.where)
    if S.fx and MCFx then MCFx.Play(S.fx) end
end

-- keys and watching: burnt down, dead, swimming, prop gone
CreateThread(function()
    local puffDown, puffHeld, outDown = nil, false, nil
    while true do
        if not S then
            puffDown, puffHeld, outDown = nil, false, nil
            Wait(250)
        else
            Wait(0)
            local ped = PlayerPedId()
            local now = GetGameTimer()
            if IsEntityDead(ped) then MCSmoking.PutOut('dead')
            elseif not DoesEntityExist(S.prop) then MCSmoking.PutOut(nil)
            elseif now >= S.endsAt and not S.puffing then MCSmoking.PutOut('burnt')
            elseif C().OutInWater and IsPedSwimming(ped) then MCSmoking.PutOut('water')
            else
                local pk, ok = key(C().PuffKey), key(C().PutOutKey)
                if pk then
                    if IsControlJustPressed(0, pk) or IsDisabledControlJustPressed(0, pk) then puffDown, puffHeld = now, false end
                    if puffDown and not puffHeld and (IsControlPressed(0, pk) or IsDisabledControlPressed(0, pk))
                        and now - puffDown >= (C().HoldMs or 700) then
                        puffHeld = true
                        MCSmoking.Toggle()
                    end
                    if puffDown and (IsControlJustReleased(0, pk) or IsDisabledControlJustReleased(0, pk)) then
                        if not puffHeld then MCSmoking.Puff() end
                        puffDown, puffHeld = nil, false
                    end
                end
                if ok and S then
                    if IsControlJustPressed(0, ok) or IsDisabledControlJustPressed(0, ok) then outDown = now end
                    if outDown and not (IsControlPressed(0, ok) or IsDisabledControlPressed(0, ok)) then outDown = nil end
                    if outDown and now - outDown >= (C().HoldMs or 700) then
                        outDown = nil
                        MCSmoking.PutOut('out')
                    end
                end
            end
        end
    end
end)

-- chat commands
local cmds = Config.Smoking and Config.Smoking.Commands or {}
if cmds.puff then RegisterCommand(cmds.puff, function() MCSmoking.Puff() end, false) end
if cmds.hand then RegisterCommand(cmds.hand, function() MCSmoking.Toggle() end, false) end
if cmds.out then RegisterCommand(cmds.out, function() MCSmoking.PutOut('out') end, false) end

-- passing out, logging out, resource stop: no smoke left floating
RegisterNetEvent('MULTIconsumables:client:blackout', function()
    if GetInvokingResource() then return end
    MCSmoking.PutOut('dead')
    if MCFx then MCFx.Stop() end
end)
RegisterNetEvent('RSGCore:Client:OnPlayerUnload', function() MCSmoking.PutOut(nil) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not S then return end
    local cur = S
    S = nil
    if cur.prop and DoesEntityExist(cur.prop) then DetachEntity(cur.prop, true, true) DeleteObject(cur.prop) end
end)
