-- ============================================================
-- MULTIxmastrees :: client
-- Christmas trees in town (only in season). Hold Left Alt (MULTItarget) on one:
-- "Claim daily gift". The server decides; the page plays the present reveal.
-- Based on phils-xmastrees by Phil. Part of MULTIcore (GPL v3).
-- The trees are local props (not networked) and are removed when the script stops.
-- The page never takes the mouse or keyboard (no NUI focus).
-- ============================================================

local SeasonKey = 'MULTIxmastrees_season'
local InSeason = GlobalState[SeasonKey] == true
local Trees = {}                    -- [index] = { obj = handle, zone = target zone id }
local GiftPlaying = false
local ClaimPending = false
local GiftDuration = (Config.GiftAnimation and tonumber(Config.GiftAnimation.duration)) or 8000

local function Debug(message)
    if Config.Debug then print('[MULTIxmastrees] ' .. message) end
end

local function Notify(message, kind)
    lib.notify({
        title = _L('title'),
        description = message,
        type = kind or 'inform',
        duration = Config.NotifyDuration or 7000,
    })
end

RegisterNetEvent('MULTIxmastrees:client:notify', function(message, kind)
    Notify(message, kind)
end)

-- ------------------------------------------------------------
-- the gift reveal (no focus: the page only shows, never listens)
-- ------------------------------------------------------------
local function ShowGift(reward)
    GiftPlaying = true
    SendNUIMessage({
        action = 'showGift',
        reward = reward or {},
        duration = GiftDuration,
        sound = (Config.GiftAnimation == nil) or (Config.GiftAnimation.sound ~= false),
        text = _LT(),
        lang = _LCode(),
    })
    SetTimeout(GiftDuration, function() GiftPlaying = false end)
end

RegisterNetEvent('MULTIxmastrees:client:showGift', function(reward)
    if type(reward) ~= 'table' then return end
    ShowGift(reward)
end)

local function Claim()
    if GiftPlaying or ClaimPending or not InSeason then return end
    ClaimPending = true
    TriggerServerEvent('MULTIxmastrees:server:claim')
    SetTimeout(1500, function() ClaimPending = false end)
end

-- ------------------------------------------------------------
-- target zones (MULTItarget answers ox_target calls), one per placed tree
-- ------------------------------------------------------------
local function AddZone(index)
    local tree = Trees[index]
    if not tree or tree.zone or not DoesEntityExist(tree.obj) then return end
    if GetResourceState('ox_target') ~= 'started' then return end
    local pos = GetEntityCoords(tree.obj)
    local ok, zoneId = pcall(function()
        return exports.ox_target:addSphereZone({
            coords = vector3(pos.x, pos.y, pos.z + 1.0),
            radius = Config.TargetRadius or 3.0,
            debug = Config.Debug == true,
            options = {
                {
                    name = 'MULTIxmastrees:claim_' .. index,
                    label = _L('target_label'),
                    icon = 'fa-solid fa-gift',
                    distance = Config.TargetRadius or 3.0,
                    canInteract = function() return InSeason and not GiftPlaying end,
                    onSelect = Claim,
                },
            },
        })
    end)
    if ok and zoneId then
        tree.zone = zoneId
        Debug('zone added for tree ' .. index)
    elseif not ok then
        print(('[MULTIxmastrees] could not add the target for tree %d: %s'):format(index, tostring(zoneId)))
    end
end

local function RemoveZone(index)
    local tree = Trees[index]
    if not tree or not tree.zone then return end
    local zoneId = tree.zone
    tree.zone = nil
    pcall(function() exports.ox_target:removeZone(zoneId) end)
end

-- ------------------------------------------------------------
-- the trees
-- ------------------------------------------------------------
local function SpawnTree(index, coords)
    local loaded = pcall(lib.requestModel, Config.TreeModel, 10000)
    if not loaded then
        print('[MULTIxmastrees] the tree model could not be loaded')
        return
    end
    local obj = CreateObject(Config.TreeModel, coords.x, coords.y, coords.z, false, false, false)
    SetModelAsNoLongerNeeded(Config.TreeModel)
    if not obj or obj == 0 then return end
    SetEntityHeading(obj, coords.w or 0.0)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    Trees[index] = { obj = obj }
    Debug('tree ' .. index .. ' placed')
    AddZone(index)
end

local function DeleteTree(index)
    local tree = Trees[index]
    if not tree then return end
    RemoveZone(index)
    if tree.obj and DoesEntityExist(tree.obj) then
        SetEntityAsMissionEntity(tree.obj, true, true)
        DeleteObject(tree.obj)
    end
    Trees[index] = nil
    Debug('tree ' .. index .. ' removed')
end

local function DeleteAllTrees()
    for index in pairs(Trees) do DeleteTree(index) end
end

CreateThread(function()
    while true do
        InSeason = GlobalState[SeasonKey] == true
        if InSeason then
            local pos = GetEntityCoords(PlayerPedId())
            local near = Config.SpawnDistance or 150.0
            for index, tree in ipairs(Config.Trees or {}) do
                local c = tree.coords
                local distance = #(pos - vector3(c.x, c.y, c.z))
                local placed = Trees[index]
                if placed and not DoesEntityExist(placed.obj) then
                    DeleteTree(index)
                    placed = nil
                end
                if distance <= near then
                    if not placed then
                        SpawnTree(index, c)
                    elseif not placed.zone then
                        AddZone(index)  -- MULTItarget was not ready or restarted
                    end
                elseif placed and distance > near + 30.0 then
                    DeleteTree(index)
                end
            end
        elseif next(Trees) then
            DeleteAllTrees()
        end
        Wait(1500)
    end
end)

-- the server sets the season flag; out of season the trees go away
AddStateBagChangeHandler(SeasonKey, 'global', function(_, _, value)
    InSeason = value == true
    Debug('season ' .. tostring(InSeason))
end)

-- MULTItarget restarted: its zones are gone, the loop adds them again
AddEventHandler('onClientResourceStart', function(resourceName)
    if resourceName ~= 'MULTItarget' then return end
    for _, tree in pairs(Trees) do tree.zone = nil end
end)

-- ------------------------------------------------------------
-- admin preview: /gifttest (an item) or /gifttest money
-- ------------------------------------------------------------
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(_, args)
        local kind = args and args[1] == 'money' and 'money' or 'item'
        local reward = lib.callback.await('MULTIxmastrees:server:preview', false, kind)
        if not reward then return Notify(_L('m_no_permission'), 'error') end
        ShowGift(reward)
    end, false)
end

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    DeleteAllTrees()
    SendNUIMessage({ action = 'hideGift' })
    SetNuiFocus(false, false)
end)
