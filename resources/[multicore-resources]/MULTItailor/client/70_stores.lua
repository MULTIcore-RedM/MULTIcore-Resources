--[[
    Public clothes stores (client): clerk peds + blips, and the try-on window (view 'store').

    The clerk is a local ped spawned while you are near (Config.Stores.list / multitailor_stores);
    target it (MULTItarget, or the key prompt) -> "Browse ready-made clothes". The camera turns to
    face you and every garment you pick is tried on your own character:
      MULTIinventory : exports.MULTIinventory:PreviewClothing(pieces) / ClearPreview()
      otherwise      : the piece is put on the ped directly; MULTIcore's saved look comes back on close
                       (exports.MULTIcore:ReloadLook).
    The clerk also opens the saved outfit list (Config.Stores.outfitsAtClerk, client/95_wardrobe.lua).
    NUI actions: preview { lineId, colour } · unpreview { cat } · view { view } · rotate { dir } · buy { lineId, colour }
]]
TStoreC = TStoreC or {}

local stores = {}        -- [id] = store
local clerks = {}        -- [id] = ped
local blips = {}
local S = { open = false, store = nil, payload = nil, cam = nil, view = 'full', fitting = {}, touched = false,
    camHeading = nil, orbitHeading = nil, returnCoords = nil, inFittingRoom = false, zoomDelta = 0 }

local SPAWN_DIST, DESPAWN_DIST = 40.0, 55.0

local function C() return Config.Stores end

-- ---------------------------------------------------------------- clerks / blips
local function loadModel(name)
    local list = { name }
    for _, m in ipairs(C().fallbackModels or {}) do list[#list + 1] = m end
    for _, m in ipairs(list) do
        local h = joaat(m)
        if IsModelValid(h) then
            RequestModel(h)
            local t = GetGameTimer() + 4000
            while not HasModelLoaded(h) and GetGameTimer() < t do Wait(0) end
            if HasModelLoaded(h) then return h end
        end
    end
    return nil
end

local function removeClerk(id)
    local ped = clerks[id]
    if ped then
        TT.removeEntity(ped)
        if DoesEntityExist(ped) then SetEntityAsMissionEntity(ped, true, true) DeleteEntity(ped) end
    end
    clerks[id] = nil
end

local function spawnClerk(s)
    local h = loadModel(s.model or C().defaultModel)
    if not h then
        print(('^3[MULTItailor] clerk model for store %s did not load^7'):format(tostring(s.id)))
        return
    end
    -- The store spots are where a player stands (body centre), so the feet go 1 m lower, as MULTIstores
    -- does. No "place on ground": inside a building whose floor is not loaded yet that dropped the clerk
    -- under the floor, where the freeze below kept him.
    local ped = CreatePed(h, s.clerk.x, s.clerk.y, s.clerk.z + (C().clerkZOffset or -1.0), s.clerk.w or 0.0, false, false, false, false)
    SetModelAsNoLongerNeeded(h)
    local t = GetGameTimer() + 2000
    while not DoesEntityExist(ped) and GetGameTimer() < t do Wait(0) end
    if not DoesEntityExist(ped) then
        print(('^3[MULTItailor] clerk for store %s could not be made^7'):format(tostring(s.id)))
        return
    end
    -- ours, not an ambient ped: without this the game's population cleanup may delete the clerk
    SetEntityAsMissionEntity(ped, true, true)
    Citizen.InvokeNative(0x283978A15512B2FE, ped, true)
    SetEntityInvincible(ped, true)
    SetEntityCanBeDamaged(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    FreezeEntityPosition(ped, true)
    TaskStandStill(ped, -1)
    clerks[s.id] = ped
    local options = {
        { label = L('opt_store'), icon = 'fa-solid fa-shirt', canInteract = function() return not TC.view end,
          onSelect = function() CreateThread(function() TStoreC.open(s.id) end) end },
    }
    if C().outfitsAtClerk ~= false then
        options[#options + 1] = { label = L('opt_outfits'), icon = 'fa-solid fa-box-archive', canInteract = function() return not TC.view end,
            onSelect = function() TriggerEvent('MULTItailor:client:openOutfits', { store = s.id }) end }
    end
    TT.addEntity(ped, { distance = C().interactDistance or 2.5, title = s.label, options = options })
end

local function removeBlip(id) if blips[id] then RemoveBlip(blips[id]) blips[id] = nil end end

local function addBlip(s)
    removeBlip(s.id)
    local cfg = C().blip or {}
    if cfg.enabled == false or s.blip == false then return end
    local b = Citizen.InvokeNative(0x554D9D53F696D002, 1664425300, s.clerk.x, s.clerk.y, s.clerk.z)
    SetBlipSprite(b, cfg.sprite or 1195729388, true)
    SetBlipScale(b, cfg.scale or 0.2)
    Citizen.InvokeNative(0x9CB1A1623062F402, b, s.label or cfg.name or 'Clothes Store')
    blips[s.id] = b
end

RegisterNetEvent('MULTItailor:stores', function(list)
    for id in pairs(stores) do removeClerk(id) removeBlip(id) end
    stores = {}
    for _, s in ipairs(type(list) == 'table' and list or {}) do
        if type(s) == 'table' and s.id and s.clerk then
            stores[s.id] = s
            addBlip(s)
        end
    end
end)

CreateThread(function()
    while true do
        local me = GetEntityCoords(PlayerPedId())
        for id, s in pairs(stores) do
            local d = #(me - vector3(s.clerk.x, s.clerk.y, s.clerk.z))
            -- a clerk that is gone (cleared by the game or another script) is spawned again
            if clerks[id] and not DoesEntityExist(clerks[id]) then TT.removeEntity(clerks[id]) clerks[id] = nil end
            if d < SPAWN_DIST and not clerks[id] then spawnClerk(s)
            elseif d > DESPAWN_DIST and clerks[id] then removeClerk(id) end
        end
        Wait(1500)
    end
end)

-- /tailorclerks: F8 shows each clothes store clerk near you - made or not, where he stands, visible or not
RegisterCommand('tailorclerks', function()
    local me = GetEntityCoords(PlayerPedId())
    for id, s in pairs(stores) do
        local spot = vector3(s.clerk.x, s.clerk.y, s.clerk.z)
        local d = #(me - spot)
        if d < 150.0 then
            local ped = clerks[id]
            if ped and DoesEntityExist(ped) then
                local c = GetEntityCoords(ped)
                print(('[MULTItailor] %s: clerk at %.2f %.2f %.2f (spot %.2f %.2f %.2f), visible %s, you are %.1f m away')
                    :format(id, c.x, c.y, c.z, spot.x, spot.y, spot.z, tostring(IsEntityVisible(ped)), d))
            else
                print(('[MULTItailor] %s: no clerk (spot %.2f %.2f %.2f, you are %.1f m away)'):format(id, spot.x, spot.y, spot.z, d))
            end
        end
    end
end, false)

-- ---------------------------------------------------------------- try-on
local function multiInv()
    return Config.Items.format ~= 'outfit' and GetResourceState(Config.Items.inventoryResource or 'MULTIinventory') == 'started'
end

local function lineOf(id)
    for _, l in ipairs(S.payload and S.payload.lines or {}) do if l.id == id then return l end end
    return nil
end

local function mySex() return IsPedMale(PlayerPedId()) and 'male' or 'female' end

local function applyFitting()
    local list = {}
    for _, f in pairs(S.fitting) do list[#list + 1] = f end
    if multiInv() then
        local specs = {}
        for _, f in ipairs(list) do specs[#specs + 1] = { category = f.vorp, comp = f.hash, gender = f.sex, label = f.label } end
        if #specs == 0 then pcall(function() exports[Config.Items.inventoryResource or 'MULTIinventory']:ClearPreview() end) return end
        pcall(function() exports[Config.Items.inventoryResource or 'MULTIinventory']:PreviewClothing(specs) end)
        return
    end
    local ped = PlayerPedId()
    S.tried = S.tried or {}
    for _, f in ipairs(list) do
        TCN.applyHash(ped, f.hash, f.cat == 'boots')
        TCN.updateVariation(ped)
        S.tried[f.cat] = true
    end
    S.touched = true
end

local function restoreLook()
    if multiInv() then
        pcall(function() exports[Config.Items.inventoryResource or 'MULTIinventory']:ClearPreview() end)
        return
    end
    if not S.touched then return end
    S.touched = false
    S.tried = {}
    -- MULTIcore puts the saved look back on (MULTItailor then puts the worn items on again)
    if GetResourceState('MULTIcore') == 'started' then
        CreateThread(function() pcall(function() exports.MULTIcore:ReloadLook() end) end)
    end
end

-- Try-on camera, zoom and fitting room (by Bula / RR Studio)
local function storeRow(id)
    for _, row in ipairs(C().list or {}) do
        if row.id == id then return row end
    end
    return nil
end

local function pinInteriorAt(x, y, z)
    local interior = GetInteriorAtCoords(x, y, z)
    if interior == 0 or not IsValidInterior(interior) then return end
    PinInteriorInMemory(interior)
    local t = GetGameTimer() + 8000
    while not IsInteriorReady(interior) and GetGameTimer() < t do Wait(50) end
end

local function placePedAt(coords4)
    local ped = PlayerPedId()
    RequestCollisionAtCoord(coords4.x, coords4.y, coords4.z)
    pinInteriorAt(coords4.x, coords4.y, coords4.z)
    SetEntityCoordsNoOffset(ped, coords4.x, coords4.y, coords4.z, false, false, false)
    SetEntityHeading(ped, coords4.w or GetEntityHeading(ped))
    S.camHeading = coords4.w or GetEntityHeading(ped)
end

local function enterFittingRoom(storeId)
    local room = C().fittingRoom or {}
    if room.enabled == false then return end
    local row = storeRow(storeId)
    if not row or not row.fitting then return end
    local ped = PlayerPedId()
    S.returnCoords = vector4(GetEntityCoords(ped).x, GetEntityCoords(ped).y, GetEntityCoords(ped).z, GetEntityHeading(ped))
    local fo = tonumber(room.fadeOut) or 450
    DoScreenFadeOut(fo)
    Wait(fo + 50)
    placePedAt(row.fitting)
    if room.useBucket ~= false then
        TriggerServerEvent('multitailor:store:fittingBucket', true, storeId)
    end
    S.inFittingRoom = true
    Wait(150)
    DoScreenFadeIn(tonumber(room.fadeIn) or 700)
end

local function leaveFittingRoom(storeId)
    if not S.inFittingRoom then return end
    local room = C().fittingRoom or {}
    local fo = tonumber(room.fadeOut) or 450
    DoScreenFadeOut(fo)
    Wait(fo + 50)
    if room.useBucket ~= false and storeId then
        TriggerServerEvent('multitailor:store:fittingBucket', false, storeId)
    end
    local back = S.returnCoords
    local row = storeId and storeRow(storeId)
    if row and row.exit then back = row.exit end
    if back then placePedAt(back) end
    S.returnCoords, S.inFittingRoom = nil, false
    Wait(150)
    DoScreenFadeIn(tonumber(room.fadeIn) or 700)
end

local function aimScale()
    local s = TU.finite((C().camera or {}).aimScale)
    return (s and s > 0.05 and s < 2.0) and s or 1.0
end

local function viewCamCfg()
    local cam = C().camera or {}
    return (cam.views or {})[S.view] or { z = 0.0, fov = 45.0 }
end

local function camDistance()
    local v = viewCamCfg()
    local base = TU.finite(v.distance) or TU.finite((C().camera or {}).distance) or 2.4
    local off = TU.finite(v.distanceOffset) or 0
    return math.max(0.75, base + off + (S.zoomDelta or 0))
end

local function viewLiftMul(v, key)
    local m = TU.finite(v and v[key or 'viewLift'])
    return (m and m > 0.05 and m < 3.0) and m or 1.0
end

local function camHeightAt()
    local cam = C().camera or {}
    local v = viewCamCfg()
    local scale = aimScale()
    local lift = viewLiftMul(v, 'camLift')
    if lift == 1.0 then lift = viewLiftMul(v, 'viewLift') end
    return (cam.height or 0.35) * scale * lift
end

local function cameraBehind(root, dist)
    local heading = S.orbitHeading or S.camHeading or GetEntityHeading(PlayerPedId())
    local h = math.rad(heading)
    return vector3(root.x - math.sin(h) * dist, root.y + math.cos(h) * dist, root.z + camHeightAt())
end

local function aim()
    if not S.cam then return end
    local cam = C().camera or {}
    local v = viewCamCfg()
    local ped = PlayerPedId()
    local root = GetEntityCoords(ped)
    local camPos = GetCamCoord(S.cam)
    local f = vector3(root.x - camPos.x, root.y - camPos.y, 0.0)
    local dist = #f
    local scale = aimScale()
    local aimZ = ((cam.aimBase or 0.55) + (v.z or 0.0)) * scale * viewLiftMul(v, 'viewLift')
    local zExtra = TU.finite(v.zExtra)
    if zExtra then aimZ = aimZ + zExtra * scale end
    local legsMul = TU.finite(v.legsDown)
    if S.view == 'legs' and legsMul and legsMul > 0.05 and legsMul < 1.5 then
        aimZ = aimZ * legsMul
    end
    local target = vector3(root.x, root.y, root.z + aimZ)
    if dist > 0.01 then
        f = f / dist
        local shift = TU.finite(v.panelShift) or cam.panelShift or 0.45
        local fov = v.fov or 45.0
        shift = shift * math.max(0.35, math.min(1.0, fov / 45.0))
        target = target + vector3(f.y, -f.x, 0.0) * (shift * dist / 2.2)
    end
    PointCamAtCoord(S.cam, target.x, target.y, target.z)
    SetCamFov(S.cam, v.fov or 45.0)
end

local function makeCam()
    local cam = C().camera or {}
    local ped = PlayerPedId()
    local root = GetEntityCoords(ped)
    S.orbitHeading = S.camHeading or GetEntityHeading(ped)
    local c = cameraBehind(root, camDistance())
    S.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', c.x, c.y, c.z, 0.0, 0.0, 0.0, cam.fov or 40.0, false, 0)
    SetCamActive(S.cam, true)
    RenderScriptCams(true, true, 500, true, true, 0)
    aim()
end

local function ensureCam()
    if S.cam and DoesCamExist(S.cam) then return end
    makeCam()
end

local function repositionCam()
    ensureCam()
    if not S.cam then return end
    local cam = C().camera or {}
    local root = GetEntityCoords(PlayerPedId())
    local c = cameraBehind(root, camDistance())
    SetCamCoord(S.cam, c.x, c.y, c.z)
    aim()
end

local function applyZoom(delta)
    if not S.open or delta == 0 then return end
    local cam = C().camera or {}
    local step = TU.finite(cam.zoomStep) or 0.07
    local lim = cam.zoomDelta or {}
    local lo, hi = TU.finite(lim.min) or -1.05, TU.finite(lim.max) or 0.95
    S.zoomDelta = TU.clamp((S.zoomDelta or 0) + step * delta, lo, hi) or 0
    repositionCam()
end

local function destroyCam()
    if S.cam then
        RenderScriptCams(false, true, 500, true, true, 0)
        SetCamActive(S.cam, false)
        DestroyCam(S.cam, true)
    end
    S.cam = nil
end

local function cleanup()
    S.open = false
    destroyCam()
    restoreLook()
    leaveFittingRoom(S.store)
    FreezeEntityPosition(PlayerPedId(), false)
    S.fitting, S.payload, S.store = {}, nil, nil
    S.camHeading, S.orbitHeading, S.returnCoords, S.inFittingRoom, S.zoomDelta = nil, nil, nil, false, 0
end

TC.onClose('store', function() if S.open then cleanup() end end)

function TStoreC.open(id)
    if TC.view or S.open then return end
    local payload, err = lib.callback.await('multitailor:store:open', false, id)
    if not payload then return TC.notify(err or L('err_store_closed'), 'error') end
    if payload.categories then
        -- full catalogue: how many styles each category has, and how many colours each style
        local cat = TCN.catalogue()
        if not cat then return TC.notify(L('err_no_catalogue', '-'), 'error') end
        payload.catalogue = {}
        for _, sex in ipairs({ 'male', 'female' }) do
            local out = {}
            for _, c in ipairs(payload.categories) do
                local models = cat[sex] and cat[sex][c.id]
                if models and #models > 0 then
                    local v = {}
                    for i, m in ipairs(models) do v[i] = #m.hashes end
                    out[c.id] = v
                end
            end
            payload.catalogue[sex] = out
        end
    end
    S.open, S.store, S.payload, S.view, S.fitting = true, id, payload, 'full', {}
    payload.pedSex = mySex()
    payload.preview = multiInv() and 'multi' or 'ped'
    local ped = PlayerPedId()
    ClearPedTasks(ped)
    FreezeEntityPosition(ped, true)
    enterFittingRoom(id)
    makeCam()
    S.zoomDelta = 0
    TC.open('store', payload)
    CreateThread(function()
        while S.open do
            Wait(500)
            if IsEntityDead(PlayerPedId()) then TC.close(true) end
        end
    end)
end

TC.on('store', 'preview', function(data)
    local l = lineOf(data.lineId)
    local n = TU.int(data.colour, 1, 1000)
    if not l or not n then return { ok = false } end
    if l.sex ~= mySex() then return { ok = false, error = L('err_preview_sex') } end
    local colour
    for _, c in ipairs(l.colours) do if c.n == n then colour = c break end end
    if not colour then return { ok = false } end
    S.fitting[l.cat] = { cat = l.cat, vorp = l.vorp, hash = colour.hash, sex = l.sex, label = l.label }
    applyFitting()
    return { ok = true }
end)

-- full catalogue: { cat, m (style), v (colour) } tried on your own character
TC.on('store', 'previewPiece', function(data)
    local c = type(data.cat) == 'string' and TS.category(data.cat)
    local m, v = TU.int(data.m, 1, 100000), TU.int(data.v, 1, 1000)
    if not c or not m or not v then return { ok = false } end
    local hash = TS.resolve(mySex(), c.id, m, v)
    if not hash then return { ok = false } end
    S.fitting[c.id] = { cat = c.id, vorp = c.vorp, hash = hash, sex = mySex(), label = c.label }
    applyFitting()
    return { ok = true }
end)

TC.on('store', 'buyPiece', function(data)
    if not S.store then return { ok = false } end
    return lib.callback.await('multitailor:store:buyPiece', false,
        { storeId = S.store, sex = data.sex, cat = data.cat, m = data.m, v = data.v }) or { ok = false }
end)

TC.on('store', 'unpreview', function(data)
    if type(data.cat) == 'string' then S.fitting[data.cat] = nil else S.fitting = {} end
    if multiInv() then applyFitting() else restoreLook() Wait(600) applyFitting() end
    return { ok = true }
end)

TC.on('store', 'view', function(data)
    local slot = data.camView or data.view
    if ((C().camera or {}).views or {})[slot] then S.view = slot end
    S.zoomDelta = 0
    repositionCam()
    return { ok = true, view = S.view }
end)

TC.on('store', 'zoom', function(data)
    applyZoom(tonumber(data.delta) or 0)
    return { ok = true }
end)

TC.on('store', 'rotate', function(data)
    ensureCam()
    local ped = PlayerPedId()
    local step = (C().camera or {}).rotateStep or 30.0
    local heading = (GetEntityHeading(ped) + step * ((tonumber(data.dir) or 1) >= 0 and 1 or -1)) % 360.0
    SetEntityHeading(ped, heading)
    aim()
    return { ok = true }
end)

TC.on('store', 'buy', function(data)
    if not S.store then return { ok = false } end
    return lib.callback.await('multitailor:store:buy', false, { storeId = S.store, lineId = data.lineId, colour = data.colour }) or { ok = false }
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if S.open then
        destroyCam()
        restoreLook()
        if S.inFittingRoom then TriggerServerEvent('multitailor:store:fittingBucket', false, S.store) end
        FreezeEntityPosition(PlayerPedId(), false)
    end
    for id in pairs(clerks) do removeClerk(id) end
    for id in pairs(blips) do removeBlip(id) end
end)
