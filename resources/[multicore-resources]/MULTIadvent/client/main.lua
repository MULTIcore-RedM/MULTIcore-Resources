-- ============================================================
-- MULTIadvent :: client
-- Use the Advent Calendar item: the board shows doors 1 to 25, today's door glows.
-- Open it and the reveal plays. The server decides everything; this file only shows it.
-- Based on phils-advent by Phil. Part of MULTIcore (GPL v3).
-- ============================================================

local MenuOpen = false

local function CloseCalendar()
    if not MenuOpen then return end
    MenuOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hideCalendar' })
end

-- the board closes when the player dies
local function WatchDeath()
    CreateThread(function()
        while MenuOpen do
            Wait(500)
            if MenuOpen and IsEntityDead(PlayerPedId()) then CloseCalendar() end
        end
    end)
end

local function ShowBoard(today, opened, preview)
    MenuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'showCalendar',
        today = today,
        opened = opened or {},
        preview = preview == true,
        text = _LT(),
        lang = _LCode(),
    })
    WatchDeath()
end

-- the plain ox_lib list (Config.CustomMenu = false)
local function ShowList(today, opened)
    local options = {}
    for day = 1, 25 do
        local isOpened = opened[tostring(day)] == true
        local canOpen = day == today and not isOpened
        local description = _L('ctx_locked')
        if isOpened then
            description = _L('ctx_opened')
        elseif day == today then
            description = _L('ctx_open')
        elseif day < today then
            description = _L('ctx_missed')
        end
        options[#options + 1] = {
            title = _L('ctx_day', day),
            description = description,
            disabled = not canOpen,
            onSelect = function()
                if canOpen then TriggerServerEvent('MULTIadvent:server:openDay', day) end
            end,
        }
    end
    lib.registerContext({ id = 'multiadvent_calendar', title = _L('title'), options = options })
    lib.showContext('multiadvent_calendar')
end

RegisterNetEvent('MULTIadvent:client:open', function(today, opened, preview)
    today = tonumber(today) or 0
    opened = type(opened) == 'table' and opened or {}
    if Config.CustomMenu ~= false or preview then
        ShowBoard(today, opened, preview)
    else
        ShowList(today, opened)
    end
end)

-- a door was opened (or an admin preview): the reveal, or a plain notification
RegisterNetEvent('MULTIadvent:client:opened', function(reward, day, preview)
    CloseCalendar()
    if type(reward) ~= 'table' then return end
    pcall(lib.hideContext)

    local anim = Config.AdventAnimation or {}
    if anim.enabled ~= false or preview then
        SendNUIMessage({
            action = 'showAdvent',
            day = day,
            reward = reward,
            duration = preview and 12000 or (anim.duration or 9000),
            sound = anim.sound ~= false,
            text = _LT(),
            lang = _LCode(),
        })
        return
    end

    local message
    if reward.type == 'item' then
        message = _L('m_item', tostring(reward.count or 1), tostring(reward.label or reward.name))
    else
        message = _L('m_cash', tostring(reward.amount or 0))
    end
    lib.notify({ title = _L('title'), description = message, type = 'success' })
end)

-- the server said no: let the player try again at once
RegisterNetEvent('MULTIadvent:client:failed', function()
    SendNUIMessage({ action = 'resetPending' })
end)

RegisterNUICallback('openDay', function(data, cb)
    local day = tonumber(data and data.day)
    if MenuOpen and day then TriggerServerEvent('MULTIadvent:server:openDay', day) end
    cb({ ok = true })
end)

RegisterNUICallback('close', function(_, cb)
    CloseCalendar()
    cb({ ok = true })
end)

RegisterNetEvent('RSGCore:Client:OnPlayerUnload', function()
    CloseCalendar()
    SendNUIMessage({ action = 'hideAdvent' })
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    if MenuOpen then SetNuiFocus(false, false) end
    MenuOpen = false
end)
