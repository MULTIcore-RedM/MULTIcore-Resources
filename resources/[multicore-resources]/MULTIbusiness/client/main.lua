-- ============================================================
-- MULTIbusiness :: client
-- Prompts or MULTItarget at each counter, blips, the shop screen (customers),
-- the manage screen (owner and staff) and job / sale offers. The client never
-- changes money, items or stock: it asks the server (lib.callback) and shows
-- the answer.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

local isOpen = false
local openName = nil
local openCoords, openDist = nil, nil
local staticSent = false
local asking = false
local public = {}       -- shop id -> { label, owned, price } (sent by the server)
local blips, zones, prompts = {}, {}, {}

-- natives (femga natives.json)
local SET_BLIP_NAME = 0x9CB1A1623062F402                -- _SET_BLIP_NAME

local function notify(text, kind)
    exports.MULTIcore:Notify({ text = text, title = _L('title'), type = kind or 'info' })
end

local function enabledShops()
    local out = {}
    for _, s in ipairs(Config.Shops or {}) do
        if s.enabled ~= false and s.coords and type(s.id) == 'string' then out[#out + 1] = s end
    end
    return out
end

local function defaultLabel(s)
    return _L('shop_default', _L('town_' .. tostring(s.town)))
end

-- ---------------------------------------------------------------
-- the screens
-- ---------------------------------------------------------------
local function imagePaths()
    if type(Config.ImagePaths) == 'table' then return Config.ImagePaths end
    if GetResourceState('MULTIinventory') == 'started' then
        local ok, list = pcall(function() return exports.MULTIinventory:GetImagePaths() end)
        if ok and type(list) == 'table' then return list end
    end
    return {}
end

local function sendStatic()
    if staticSent then return end
    staticSent = true
    SendNUIMessage({
        action = 'setup', locale = _LT(), lang = _LCode(), images = imagePaths(),
        sign = Config.CurrencySign, max = Config.MaxPerPurchase,
    })
end

local function closeShop(tellServer)
    if not isOpen then return end
    isOpen, openName, openCoords = false, nil, nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    if tellServer ~= false then TriggerServerEvent('MULTIbusiness:server:close') end
end

RegisterNetEvent('MULTIbusiness:client:open', function(state, coords, dist)
    if type(state) ~= 'table' then return end
    sendStatic()
    isOpen, openName = true, state.name
    openCoords = coords and vector3(coords.x, coords.y, coords.z) or nil
    openDist = (tonumber(dist) or Config.MaxUseDistance) + 1.0
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', state = state })
end)

-- shop screen state (also sends a manager back to the shop screen when the server says so)
RegisterNetEvent('MULTIbusiness:client:state', function(state)
    if isOpen and type(state) == 'table' and state.name == openName then
        SendNUIMessage({ action = 'state', state = state })
    end
end)

RegisterNetEvent('MULTIbusiness:client:manage', function(state)
    if isOpen and type(state) == 'table' and state.id == openName then
        SendNUIMessage({ action = 'manage', state = state })
    end
end)

RegisterNetEvent('MULTIbusiness:client:close', function() closeShop(false) end)

local function requestOpen(id)
    if isOpen or asking or IsPauseMenuActive() then return end
    asking = true
    CreateThread(function()
        local r = lib.callback.await('MULTIbusiness:open', false, id)
        if type(r) == 'table' and r.forSale then
            if r.limit then
                notify(_L('err_limit_owned'), 'error')
            else
                local content = _L('buy_confirm_text', r.label, r.price)
                if r.upkeep then content = content .. '\n\n' .. _L('buy_confirm_upkeep', r.upkeep, r.days, r.grace) end
                local answer = lib.alertDialog({
                    header = _L('buy_confirm_title'), content = content, centered = true, cancel = true,
                    labels = { confirm = _L('ui_buy'), cancel = _L('ui_cancel') },
                })
                if answer == 'confirm' and lib.callback.await('MULTIbusiness:purchase', false, id) then
                    Wait(250)
                    lib.callback.await('MULTIbusiness:open', false, id)   -- the new owner's shop opens at once
                end
            end
        end
        asking = false
    end)
end
-- local event the counter prompt fires (MULTIcore createPrompt, type 'client', args = { shopId })
AddEventHandler('MULTIbusiness:client:request', requestOpen)

RegisterNUICallback('close', function(_, cb)
    closeShop(true)
    cb({})
end)

RegisterNUICallback('buy', function(data, cb)
    if not isOpen or type(data) ~= 'table' then return cb({ ok = false }) end
    cb(lib.callback.await('MULTIbusiness:buy', false, openName, tostring(data.i), tonumber(data.amount)) or { ok = false })
end)

RegisterNUICallback('sell', function(data, cb)
    if not isOpen or type(data) ~= 'table' then return cb({ ok = false }) end
    cb(lib.callback.await('MULTIbusiness:sell', false, openName, tonumber(data.slot), tonumber(data.amount)) or { ok = false })
end)

-- shop screen <-> manage screen
RegisterNUICallback('mode', function(data, cb)
    if not isOpen or type(data) ~= 'table' then return cb({}) end
    cb(lib.callback.await('MULTIbusiness:mode', false, openName, data.manage == true) or {})
end)

-- one manage action: { action = 'stock_add', data = { ... } }
RegisterNUICallback('action', function(data, cb)
    if not isOpen or type(data) ~= 'table' or type(data.action) ~= 'string' then return cb({ ok = false }) end
    cb(lib.callback.await('MULTIbusiness:manage', false, openName, data.action, type(data.data) == 'table' and data.data or {}) or { ok = false })
end)

-- walking away closes the screen
CreateThread(function()
    while true do
        Wait(Config.CheckIntervalMs)
        if isOpen and openCoords and #(GetEntityCoords(cache.ped) - openCoords) > openDist then closeShop(true) end
    end
end)

-- ---------------------------------------------------------------
-- offers: a job at a business, or a business for sale
-- ---------------------------------------------------------------
RegisterNetEvent('MULTIbusiness:client:offer', function(o)
    if type(o) ~= 'table' or not o.id then return end
    CreateThread(function()
        if isOpen then closeShop(true) end
        local answer = lib.alertDialog({
            header = tostring(o.title or _L('title')), content = tostring(o.text or ''), centered = true, cancel = true,
            labels = { confirm = _L('ui_accept'), cancel = _L('ui_decline') },
        })
        lib.callback.await('MULTIbusiness:answer', false, o.id, answer == 'confirm')
    end)
end)

-- ---------------------------------------------------------------
-- blips
-- ---------------------------------------------------------------
local function rebuildBlips()
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    blips = {}
    if not Config.Blips.Enabled then return end
    for _, s in ipairs(enabledShops()) do
        local p = public[s.id]
        if p and s.blip ~= false then
            local sprite, label
            if p.owned and Config.Blips.ShowOwned then
                sprite, label = Config.Blips.Sprite, p.label
            elseif not p.owned and Config.Blips.ShowForSale then
                sprite, label = Config.Blips.ForSaleSprite, _L('blip_for_sale', p.label or defaultLabel(s))
            end
            if sprite then
                local blip = BlipAddForCoords(Config.Blips.Style, s.coords.x, s.coords.y, s.coords.z)
                SetBlipSprite(blip, joaat(sprite), true)
                SetBlipScale(blip, Config.Blips.Scale)
                Citizen.InvokeNative(SET_BLIP_NAME, blip, label)
                blips[#blips + 1] = blip
            end
        end
    end
end

RegisterNetEvent('MULTIbusiness:client:public', function(list)
    if type(list) ~= 'table' then return end
    public = list
    rebuildBlips()
end)

local function askPublic()
    local list = lib.callback.await('MULTIbusiness:public', false)
    if type(list) == 'table' then
        public = list
        rebuildBlips()
    end
end

CreateThread(askPublic)
RegisterNetEvent('RSGCore:Client:OnPlayerLoaded', function() CreateThread(askPublic) end)

-- ---------------------------------------------------------------
-- prompts / targets
-- ---------------------------------------------------------------
local function shopOption(s)
    return {
        name = 'multibusiness_' .. s.id,
        label = _L('prompt_open'),
        icon = Config.TargetIcon,
        distance = Config.TargetDistance,
        onSelect = function() requestOpen(s.id) end,
    }
end

-- MULTItarget (Config.Interact 'auto' / 'target') or hold-key prompts, see @MULTIcore/lib/interact.lua
MCI.Run(Config.Interact, function(mode)
    for _, s in ipairs(enabledShops()) do
        if mode == 'target' then
            zones[#zones + 1] = MCI.AddZone({ coords = s.coords, radius = Config.TargetRadius, options = { shopOption(s) } })
        else
            MCI.AddPrompt('multibusiness_' .. s.id, s.coords, Config.PromptKey, _L('prompt_open'),
                { type = 'client', event = 'MULTIbusiness:client:request', args = { s.id } }, Config.PromptDistance)
            prompts[#prompts + 1] = 'multibusiness_' .. s.id
        end
    end
end, function()
    for _, id in ipairs(zones) do MCI.RemoveZone(id) end
    zones = {}
    for _, name in ipairs(prompts) do MCI.RemovePrompt(name) end
    prompts = {}
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if isOpen then SetNuiFocus(false, false) end
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    for _, name in ipairs(prompts) do MCI.RemovePrompt(name) end
    -- MULTItarget drops this script's zones by itself when it stops
end)

exports('IsOpen', function() return isOpen end)
exports('Close', function() closeShop(true) end)
