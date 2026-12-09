-- ============================================================
-- MULTItravel :: client
-- Ticket agents at the coach stops and ferry docks (prompts or MULTItarget),
-- blips, the ticket screen, and the fade / teleport helper the coach and
-- ferry rides use. The client never changes money or tickets: it asks the
-- server (lib.callback) and shows the answer.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

MT = MT or {}

local isOpen = false
local openKind, openId, openCoords = nil, nil, nil
local staticSent = false
local blips, agents, zones, prompts = {}, {}, {}, {}
local interactMode = nil  -- 'target' or 'prompt' once MCI.Run has decided

-- natives (femga natives.json, the same ones MULTIstores uses)
local SET_BLIP_NAME = 0x9CB1A1623062F402                -- _SET_BLIP_NAME
local SET_RANDOM_OUTFIT_VARIATION = 0x283978A15512B2FE  -- _SET_RANDOM_OUTFIT_VARIATION
local TASK_START_SCENARIO_IN_PLACE_HASH = 0x524B54361229154F

function MT.Notify(text, kind, duration)
    exports.MULTIcore:Notify({ text = text, title = _L('title'), type = kind or 'info', duration = duration })
end

--- true while the player rides a coach or the ferry (set by client/coach.lua and client/ferry.lua)
function MT.Busy() return MT.CoachBusy == true or MT.FerryBusy == true end

-- ---------------------------------------------------------------
-- the places: coach stops and ferry docks
-- ---------------------------------------------------------------
local function points()
    local out = {}
    for _, s in ipairs(MT.Stops()) do
        out[#out + 1] = {
            key = 'coach_' .. s.id, kind = 'coach', id = s.id, at = s.agent,
            label = _L('stop_name', MT.TownLabel(s.town)), prompt = _L('prompt_coach'),
            model = s.model or Config.Coach.AgentModel, fallbacks = Config.Coach.AgentFallbacks,
            blip = Config.Coach.Blip,
        }
    end
    if MT.FerryOn() then
        for _, id in ipairs(Config.Ferry.Route) do
            local d = MT.Dock(id)
            if d and d.agent then
                out[#out + 1] = {
                    key = 'ferry_' .. id, kind = 'ferry', id = id, at = d.agent,
                    label = MT.DockLabel(id), prompt = _L('prompt_ferry'),
                    model = d.model or Config.Ferry.AgentModel, fallbacks = Config.Ferry.AgentFallbacks,
                    blip = Config.Ferry.Blip,
                }
            end
        end
    end
    return out
end

-- ---------------------------------------------------------------
-- models, fades, teleports
-- ---------------------------------------------------------------
--- Loads the first model of name + fallbacks that exists. → hash | nil
function MT.LoadModel(name, fallbacks, timeoutMs)
    local list = { name }
    for _, f in ipairs(fallbacks or {}) do list[#list + 1] = f end
    for _, m in ipairs(list) do
        local hash = type(m) == 'number' and m or joaat(m)
        if IsModelValid(hash) then
            RequestModel(hash, false)
            local deadline = GetGameTimer() + (timeoutMs or Config.Npc.LoadTimeoutMs)
            while not HasModelLoaded(hash) and GetGameTimer() < deadline do Wait(0) end
            if HasModelLoaded(hash) then return hash end
        end
    end
    return nil
end

function MT.FadeOut()
    if IsScreenFadedOut() then return end
    DoScreenFadeOut(Config.Fade.OutMs)
    local deadline = GetGameTimer() + Config.Fade.OutMs + 2000
    while not IsScreenFadedOut() and GetGameTimer() < deadline do Wait(0) end
end

function MT.FadeIn()
    DoScreenFadeIn(Config.Fade.InMs)
end

--- Puts the player at p (x, y, z, heading) on the ground, behind a black screen.
--- fadeIn false = the screen stays black.
function MT.Teleport(p, fadeIn)
    local ped = PlayerPedId()
    MT.FadeOut()
    ClearPedTasksImmediately(ped)
    FreezeEntityPosition(ped, true)
    SetEntityCoords(ped, p.x + 0.0, p.y + 0.0, p.z + 0.0, false, false, false, false)
    local deadline = GetGameTimer() + Config.Fade.CollisionTimeoutMs
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < deadline do
        RequestCollisionAtCoord(p.x + 0.0, p.y + 0.0, p.z + 0.0)
        Wait(0)
    end
    -- stand on the ground, also when the configured z is a little off
    local found, gz = GetGroundZFor_3dCoord(p.x + 0.0, p.y + 0.0, p.z + 5.0, false)
    local z = (found and math.abs(gz - p.z) < 10.0) and gz or p.z
    SetEntityCoords(ped, p.x + 0.0, p.y + 0.0, z + 0.0, false, false, false, false)
    if p.w then SetEntityHeading(ped, p.w + 0.0) end
    FreezeEntityPosition(ped, false)
    if fadeIn ~= false then MT.FadeIn() end
end

-- ---------------------------------------------------------------
-- the ticket screen
-- ---------------------------------------------------------------
function MT.SendStatic()
    if staticSent then return end
    staticSent = true
    SendNUIMessage({
        action = 'setup', locale = _LT(), lang = _LCode(),
        sign = Config.CurrencySign, skipKey = Config.Coach and Config.Coach.SkipKey or '',
    })
end

function MT.Ui(msg)
    MT.SendStatic()
    SendNUIMessage(msg)
end

local function closeScreen()
    if not isOpen then return end
    isOpen, openKind, openId, openCoords = false, nil, nil, nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end
MT.CloseScreen = closeScreen

local function requestOpen(kind, id)
    if isOpen or IsPauseMenuActive() then return end
    if MT.Busy() then
        MT.Notify(_L('err_travelling'), 'error')
        return
    end
    if kind ~= 'coach' and kind ~= 'ferry' then return end
    local state = lib.callback.await('MULTItravel:' .. kind .. 'Open', false, id)
    if type(state) ~= 'table' then return end
    local at
    if kind == 'coach' then
        local s = MT.Stop(id)
        at = s and s.agent
    else
        local d = MT.Dock(id)
        at = d and d.agent
    end
    MT.SendStatic()
    isOpen, openKind, openId = true, kind, id
    openCoords = at and MT.V3(at) or nil
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', state = state })
end
-- local event the agent prompt fires (MULTIcore createPrompt, type 'client', args = { kind, id })
-- (in its own thread: the server is asked and waited for)
local function requestOpenAsync(kind, id)
    CreateThread(function() requestOpen(kind, id) end)
end
AddEventHandler('MULTItravel:client:request', requestOpenAsync)

RegisterNUICallback('close', function(_, cb)
    closeScreen()
    cb({})
end)

RegisterNUICallback('buy', function(data, cb)
    if not isOpen or type(data) ~= 'table' or type(data.to) ~= 'string' then return cb({ ok = false }) end
    local kind, id = openKind, openId
    local r = lib.callback.await('MULTItravel:' .. kind .. 'Buy', false, id, data.to) or { ok = false }
    cb(r)
    -- a coach ticket: the coach is on its way, the screen goes
    if r.ok and kind == 'coach' then closeScreen() end
end)

RegisterNUICallback('giveBack', function(_, cb)
    if not isOpen or openKind ~= 'ferry' then return cb({ ok = false }) end
    cb(lib.callback.await('MULTItravel:ferryReturn', false, openId) or { ok = false })
end)

-- walking away closes the screen
CreateThread(function()
    while true do
        Wait(Config.CheckIntervalMs)
        if isOpen and openCoords and #(GetEntityCoords(PlayerPedId()) - openCoords) > Config.MaxUseDistance + 1.0 then closeScreen() end
    end
end)

-- /travelpos answer
RegisterNetEvent('MULTItravel:client:posLine', function(line)
    print(('[MULTItravel] %s'):format(tostring(line)))
    MT.Notify(_L('pos_line', tostring(line)), 'info', 15000)
end)

-- ---------------------------------------------------------------
-- prompts / targets and blips
-- ---------------------------------------------------------------
local function option(p)
    return {
        name = 'multitravel_' .. p.key,
        label = p.prompt,
        icon = Config.TargetIcon,
        distance = Config.TargetDistance,
        onSelect = function() requestOpenAsync(p.kind, p.id) end,
    }
end

MCI.Run(Config.Interact, function(mode)
    interactMode = mode
    for _, p in ipairs(points()) do
        if mode == 'target' then
            zones[#zones + 1] = MCI.AddZone({ coords = MT.V3(p.at), radius = Config.TargetRadius, options = { option(p) } })
            if agents[p.key] then MCI.AddEntity(agents[p.key], { option(p) }) end
        else
            MCI.AddPrompt('multitravel_' .. p.key, MT.V3(p.at), Config.PromptKey, p.prompt,
                { type = 'client', event = 'MULTItravel:client:request', args = { p.kind, p.id } }, Config.PromptDistance)
            prompts[#prompts + 1] = 'multitravel_' .. p.key
        end
    end
end, function()
    for _, id in ipairs(zones) do MCI.RemoveZone(id) end
    zones = {}
    for _, ped in pairs(agents) do MCI.RemoveEntity(ped) end
    for _, name in ipairs(prompts) do MCI.RemovePrompt(name) end
    prompts = {}
    interactMode = nil
end)

CreateThread(function()
    if not Config.Blips.Enabled then return end
    for _, p in ipairs(points()) do
        if p.blip then
            local blip = BlipAddForCoords(Config.Blips.Style, p.at.x, p.at.y, p.at.z)
            SetBlipSprite(blip, type(p.blip) == 'number' and p.blip or joaat(p.blip), true)
            SetBlipScale(blip, Config.Blips.Scale)
            Citizen.InvokeNative(SET_BLIP_NAME, blip, p.label)
            blips[#blips + 1] = blip
        end
    end
end)

-- ---------------------------------------------------------------
-- agents
-- ---------------------------------------------------------------
local function spawnAgent(p)
    local model = MT.LoadModel(p.model, p.fallbacks)
    if not model then return nil end
    local ped = CreatePed(model, p.at.x, p.at.y, p.at.z + Config.Npc.ZOffset, p.at.w, false, false, false, false)
    Citizen.InvokeNative(SET_RANDOM_OUTFIT_VARIATION, ped, true)
    SetEntityInvincible(ped, true)
    SetEntityCanBeDamaged(ped, false)
    FreezeEntityPosition(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(model)
    if Config.Npc.Scenario and Config.Npc.Scenario ~= '' then
        Citizen.InvokeNative(TASK_START_SCENARIO_IN_PLACE_HASH, ped, joaat(Config.Npc.Scenario), -1, true, 0, -1.0, false)
    end
    return ped
end

CreateThread(function()
    if not Config.Npc.Enabled then return end
    local list = points()
    while true do
        Wait(Config.CheckIntervalMs)
        local pos = GetEntityCoords(PlayerPedId())
        for _, p in ipairs(list) do
            local near = #(pos - MT.V3(p.at)) < Config.Npc.SpawnDistance
            if near and not agents[p.key] then
                agents[p.key] = spawnAgent(p)
                if agents[p.key] and interactMode == 'target' then MCI.AddEntity(agents[p.key], { option(p) }) end
            elseif not near and agents[p.key] then
                MCI.RemoveEntity(agents[p.key])
                if DoesEntityExist(agents[p.key]) then DeletePed(agents[p.key]) end
                agents[p.key] = nil
            end
        end
    end
end)

-- for /mcinteract
MCI.Counter('npcs', function()
    local n = 0
    for _ in pairs(agents) do n = n + 1 end
    return n
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if isOpen then SetNuiFocus(false, false) end
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    for _, ped in pairs(agents) do
        if DoesEntityExist(ped) then DeletePed(ped) end
    end
    for _, name in ipairs(prompts) do MCI.RemovePrompt(name) end
    -- MULTItarget drops this script's zones and entity options by itself when it stops
end)

exports('IsOpen', function() return isOpen end)
exports('IsTravelling', function() return MT.Busy() end)
