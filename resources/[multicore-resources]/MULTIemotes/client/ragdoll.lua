-- ============================================================
-- MULTIemotes :: ragdoll key
--   Z  fall over (Config.Ragdoll): press to fall, press again to get up
--      (or, with Hold = true, stay down while the key is held)
-- Not used while typing or in a menu, in an emote, mounted, in a wagon,
-- swimming, cuffed, hogtied or dead.
-- By RINGO (RINGOscripting). GPL v3.
-- ============================================================

local RSGCore = exports['rsg-core']:GetCoreObject()

local R = Config.Ragdoll or {}
if R.Enabled == false then return end

local IS_PED_CUFFED = 0x74E559B3BC910685   -- femga natives.json
local IS_PED_HOGTIED = 0x3AA24CCC0D451379  -- femga natives.json

local key = R.Key
if type(key) ~= 'number' then key = key and key ~= '' and RSGCore.Shared.Keybinds[key] or nil end
if not key then return end

local down = false
local lastAt = 0

local function isTrue(v) return v == true or (type(v) == 'number' and v ~= 0) end

--- May the player fall over now?
local function allowed()
    local ped = cache.ped
    if IsPauseMenuActive() or IsNuiFocused() then return false end
    if IsEntityDead(ped) or IsPedFalling(ped) then return false end
    if IsPedInAnyVehicle(ped, false) or IsPedOnMount(ped) or IsPedSwimming(ped) then return false end
    if MEM.IsPlaying() or LocalPlayer.state.inv_busy then return false end -- in an emote, eating, crafting ...
    local okC, cuffed = pcall(Citizen.InvokeNative, IS_PED_CUFFED, ped, Citizen.ResultAsInteger())
    local okH, tied = pcall(Citizen.InvokeNative, IS_PED_HOGTIED, ped, Citizen.ResultAsInteger())
    if (okC and isTrue(cuffed)) or (okH and isTrue(tied)) then return false end
    return true
end

local function setDown(on)
    down = on
    lastAt = GetGameTimer()
    if on and R.Holster ~= false then SetCurrentPedWeapon(cache.ped, joaat('WEAPON_UNARMED'), true) end
end

CreateThread(function()
    while true do
        Wait(0)
        local cooled = GetGameTimer() - lastAt >= (tonumber(R.CooldownMs) or 1000)
        if R.Hold then
            if not down and IsDisabledControlPressed(0, key) and cooled and allowed() then setDown(true)
            elseif down and not IsDisabledControlPressed(0, key) then setDown(false) end
        elseif IsDisabledControlJustPressed(0, key) then
            if down then setDown(false)
            elseif cooled and allowed() then setDown(true) end
        end

        if down then
            local ped = cache.ped
            if IsEntityDead(ped) or IsPedOnMount(ped) or IsPedInAnyVehicle(ped, false) then
                down = false
            else
                -- keep the ped limp; it gets up by itself once this stops
                SetPedToRagdoll(ped, 1000, 1000, 0, false, false, false)
            end
        end
    end
end)

--- Export for other scripts.
exports('IsRagdolled', function() return down end)
