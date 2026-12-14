-- ============================================================
-- MULTIlottery :: client
-- Ticket sellers with blips, the lottery menu and the ticket / payout animations.
-- Hold Left Alt (MULTItarget) on a seller: "Lottery tickets".
-- Based on phils-lottery by Phil (from Markus Mueller's VORP lottery). Part of MULTIcore (GPL v3).
-- ============================================================

local IsUIOpen = false
local Sellers = {}      -- [index] = ped
local Targeted = {}     -- [index] = true when the target option is on the ped
local Blips = {}
local TargetName = 'MULTIlottery:seller'

local function Debug(message)
    if Config.Debug then print('[MULTIlottery] ' .. message) end
end

local function Notify(kind, message)
    lib.notify({ title = _L('n_title'), description = message, type = kind or 'inform', duration = 6000 })
end

local function Texts()
    return _LT(), _LCode()
end

-- ------------------------------------------------------------
-- the menu
-- ------------------------------------------------------------
local function CloseUI()
    IsUIOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function HideOverlays()
    SendNUIMessage({ action = 'hidePayout' })
    SendNUIMessage({ action = 'hideTicket' })
end

local function OpenMenu()
    if IsUIOpen then return end
    local status = lib.callback.await('MULTIlottery:server:status', false)
    if not status then return Notify('error', _L('n_failed')) end
    if IsUIOpen then return end
    IsUIOpen = true
    SetNuiFocus(true, true)
    local text, lang = Texts()
    SendNUIMessage({ action = 'open', status = status, text = text, lang = lang })

    -- keep the numbers fresh while it is open; close it if the player dies
    CreateThread(function()
        local tick = 0
        while IsUIOpen do
            Wait(500)
            if IsEntityDead(PlayerPedId()) then
                CloseUI()
                break
            end
            tick = tick + 1
            if tick >= 20 then
                tick = 0
                local fresh = lib.callback.await('MULTIlottery:server:status', false)
                if fresh and IsUIOpen then SendNUIMessage({ action = 'status', status = fresh }) end
            end
        end
    end)
end

RegisterNUICallback('close', function(_, cb)
    CloseUI()
    cb({ ok = true })
end)

RegisterNUICallback('buy', function(_, cb)
    if IsUIOpen then TriggerServerEvent('MULTIlottery:server:buyTicket') end
    cb({ ok = true })
end)

RegisterNUICallback('claim', function(_, cb)
    if IsUIOpen then TriggerServerEvent('MULTIlottery:server:claimWinnings') end
    cb({ ok = true })
end)

RegisterNetEvent('MULTIlottery:client:status', function(status)
    if IsUIOpen and type(status) == 'table' then
        SendNUIMessage({ action = 'status', status = status })
    end
end)

local function ShowTicket(ticket, duration, sound)
    local text, lang = Texts()
    SendNUIMessage({ action = 'showTicket', ticket = ticket, duration = duration, sound = sound, text = text, lang = lang })
end

local function ShowPayout(amount, duration, sound)
    local text, lang = Texts()
    SendNUIMessage({ action = 'showPayout', amount = amount, duration = duration, sound = sound, text = text, lang = lang })
end

RegisterNetEvent('MULTIlottery:client:ticketBought', function(data)
    local anim = Config.TicketAnimation or {}
    if anim.Enabled then
        ShowTicket(data or {}, anim.Duration or 4500, anim.Sound ~= false)
    else
        Notify('success', _L('n_bought'))
    end
end)

RegisterNetEvent('MULTIlottery:client:winningsClaimed', function(amount)
    local anim = Config.PayoutAnimation or {}
    if IsUIOpen then CloseUI() end
    if anim.Enabled then
        ShowPayout(amount, anim.Duration or 8000, anim.Sound ~= false)
    else
        Notify('success', _L('n_claimed', amount))
    end
end)

-- /lottery payouttest | tickettest (admins; the server checks)
RegisterNetEvent('MULTIlottery:client:preview', function(kind, value)
    if kind == 'payouttest' then
        ShowPayout(math.floor(tonumber(value) or 1250), 10000, false)
    elseif kind == 'tickettest' then
        ShowTicket({ ticketCount = math.floor(tonumber(value) or 3), ticketPrice = Config.Rules.TicketPrice, timeLeft = 45 * 60 }, 10000, false)
    end
end)

-- ------------------------------------------------------------
-- blips
-- ------------------------------------------------------------
CreateThread(function()
    local cfg = Config.Blips or {}
    if not cfg.Enabled then return end
    for _, loc in ipairs(Config.Locations or {}) do
        local blip = BlipAddForCoords(cfg.Style or 1664425300, loc.coords.x, loc.coords.y, loc.coords.z)
        if blip and blip ~= 0 then
            SetBlipSprite(blip, cfg.Sprite or 1838354131, true)
            if cfg.Modifier and cfg.Modifier ~= '' then BlipAddModifier(blip, joaat(cfg.Modifier)) end
            Citizen.InvokeNative(0x9CB1A1623062F402, blip, _L('blip_label')) -- _SET_BLIP_NAME
            Blips[#Blips + 1] = blip
        end
    end
end)

-- ------------------------------------------------------------
-- sellers (MULTItarget answers ox_target calls)
-- ------------------------------------------------------------
local function AddTarget(ped)
    if GetResourceState('ox_target') ~= 'started' then return false end
    local ok, err = pcall(function()
        exports.ox_target:addLocalEntity(ped, {
            {
                name = TargetName,
                label = _L('target_label'),
                icon = 'fa-solid fa-ticket',
                distance = Config.Npc.TargetDistance or 2.5,
                onSelect = function() OpenMenu() end,
            },
        })
    end)
    if not ok then Debug('could not add the target option: ' .. tostring(err)) end
    return ok
end

local function RemoveSeller(i)
    local ped = Sellers[i]
    if ped and DoesEntityExist(ped) then
        pcall(function() exports.ox_target:removeLocalEntity(ped, TargetName) end)
        DeletePed(ped)
    end
    Sellers[i] = nil
    Targeted[i] = nil
end

local function SpawnSeller(loc)
    local model = joaat(Config.Npc.Model or 're_horserace_males_01')
    RequestModel(model, false)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(50) end
    if not HasModelLoaded(model) then
        print(('[MULTIlottery] could not load the seller model %s'):format(tostring(Config.Npc.Model)))
        return nil
    end
    local ped = CreatePed(model, loc.coords.x, loc.coords.y, loc.coords.z, loc.heading or 0.0, false, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if not ped or ped == 0 then return nil end
    Citizen.InvokeNative(0x283978A15512B2FE, ped, true) -- _SET_RANDOM_OUTFIT_VARIATION
    PlaceObjectOnGroundProperly(ped)
    SetEntityInvincible(ped, true)
    SetEntityCanBeDamaged(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    Debug('seller spawned at ' .. tostring(loc.name))
    return ped
end

CreateThread(function()
    if not (Config.Npc and Config.Npc.Enabled) then return end
    local range = Config.Npc.SpawnDistance or 80.0
    while true do
        Wait(1000)
        local pos = GetEntityCoords(PlayerPedId())
        for i, loc in ipairs(Config.Locations or {}) do
            local near = #(pos - loc.coords) < range
            if near and not Sellers[i] then
                Sellers[i] = SpawnSeller(loc)
            elseif not near and Sellers[i] then
                RemoveSeller(i)
            end
            local ped = Sellers[i]
            if ped and not DoesEntityExist(ped) then
                Sellers[i], Targeted[i] = nil, nil
            elseif ped and not Targeted[i] then
                Targeted[i] = AddTarget(ped)
            end
        end
    end
end)

-- MULTItarget restarted: its options are gone, add them again
AddEventHandler('onClientResourceStart', function(res)
    if res == 'MULTItarget' or res == 'ox_target' then
        Targeted = {}
    end
end)

-- ------------------------------------------------------------
-- winnings waiting reminder
-- ------------------------------------------------------------
RegisterNetEvent('RSGCore:Client:OnPlayerLoaded', function()
    Wait(5000)
    TriggerServerEvent('MULTIlottery:server:checkWinnings')
end)

RegisterNetEvent('RSGCore:Client:OnPlayerUnload', function()
    if IsUIOpen then CloseUI() end
    HideOverlays()
end)

-- ------------------------------------------------------------
-- clean up
-- ------------------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    for i in pairs(Sellers) do RemoveSeller(i) end
    for _, blip in ipairs(Blips) do RemoveBlip(blip) end
    Blips = {}
    SetNuiFocus(false, false)
end)
