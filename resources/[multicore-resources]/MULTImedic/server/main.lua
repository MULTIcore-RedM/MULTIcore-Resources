-- ============================================================
-- MULTImedic :: server
-- Owns the death state (metadata isdead, state bag isDead), checks every
-- respawn, revive, treatment and doctor call. Revives and heals go through
-- MULTIcore's Core.Player (VORP face) so VORP's and MULTIcore's own events
-- fire once, from one place.
-- ============================================================

local RSGCore = exports['rsg-core']:GetCoreObject()

Medic = {}

local deathAt = {}       -- [src] = os.time() of the death
local deathDone = {}     -- [src] = true once the death actions (fee, losses) ran for this death
local deathInjured = {}  -- [src] = true once death injuries were given for this death
local lastCall = {}      -- [src] = os.time() of the last doctor call
local pending = {}       -- [src] = { target, kind, t } a medic action in progress
local lastHit = {}       -- [src] = os.time() of the last counted body hit
local respawning = {}    -- [src] = true while a respawn is being handled
local extraTime = {}     -- [src] = seconds added to this death's respawn timer (vorp_core:Client:AddTimeToRespawn)
local npcVisit = {}      -- [src] = { token, fee } the town doctor is on the way
local lastNpc = {}       -- [src] = os.time() of the last town doctor visit
local npcSeq = 0

local function dbg(...)
    if Config.Debug then print('[MULTImedic]', ...) end
end
Medic.dbg = dbg

local function notify(src, text, kind)
    exports.MULTIcore:Notify(src, { text = text, type = kind or 'medic' })
end
Medic.notify = notify

local function getP(src)
    return src and RSGCore.Functions.GetPlayer(tonumber(src) or -1) or nil
end
Medic.getP = getP

local function fullName(P)
    local c = P and P.PlayerData.charinfo or {}
    return ('%s %s'):format(c.firstname or '?', c.lastname or '')
end
Medic.fullName = fullName

function Medic.IsAdmin(src)
    if not src or src == 0 then return true end -- server console
    return RSGCore.Functions.HasPermission(src, Config.AdminPermissions)
end

--- A medic job: listed by name in Config.MedicJobs, or its job type is in Config.MedicJobTypes.
function Medic.IsMedicJob(name, jobType)
    if name and Config.MedicJobs[name] then return true end
    if jobType == nil and name and RSGCore.Shared.Jobs[name] then jobType = RSGCore.Shared.Jobs[name].type end
    return jobType ~= nil and (Config.MedicJobTypes or {})[jobType] == true
end

function Medic.IsMedic(P)
    if not P then return false end
    local job = P.PlayerData.job or {}
    if not Medic.IsMedicJob(job.name, job.type) then return false end
    return (not Config.RequireOnDuty) or job.onduty == true
end

function Medic.IsDead(src)
    local P = getP(src)
    return P ~= nil and P.PlayerData.metadata.isdead == true
end

local function pedCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local c = GetEntityCoords(ped)
    if c.x == 0.0 and c.y == 0.0 and c.z == 0.0 then return nil end
    return c
end
Medic.pedCoords = pedCoords

-- true when a and b stand within max metres (always true with the check off)
local function near(a, b, max)
    if not Config.ServerDistanceCheck then return true end
    local ca, cb = pedCoords(a), pedCoords(b)
    if not ca or not cb then return false end
    return #(ca - cb) <= max
end

local function core()
    local ok, c = pcall(function() return exports.vorp_core:GetCore() end)
    return ok and c or nil
end

-- ------------------------------------------------------------
-- death state
-- ------------------------------------------------------------
local function setDead(src, P, dead)
    P.Functions.SetMetaData({ isdead = dead, inlaststand = false })
    Player(src).state:set('isDead', dead, true)
end

local function clearDeath(src)
    local P = getP(src)
    deathAt[src], deathDone[src], deathInjured[src], lastCall[src], respawning[src] = nil, nil, nil, nil, nil
    extraTime[src] = nil
    if npcVisit[src] then  -- up again some other way: the town doctor turns back
        npcVisit[src] = nil
        TriggerClientEvent('MULTImedic:client:npcDoctorLeave', src)
    end
    if not P then return end
    local wasDead = P.PlayerData.metadata.isdead == true
    setDead(src, P, false)
    TriggerClientEvent('MULTImedic:client:closeDeath', src)
    if wasDead then
        Medic.ResetInjuries(src)
        TriggerEvent('MULTImedic:server:onRevive', src)
        dbg('alive again', src)
    end
end
Medic.ClearDeath = clearDeath

-- the client reports its own death (from MULTIcore's vorp_core:Client:OnPlayerDeath or its own check)
RegisterNetEvent('MULTImedic:server:died', function(killerId, cause)
    local src = source
    local P = getP(src)
    if not P then return end
    if deathAt[src] then return end -- already down
    setDead(src, P, true)
    deathAt[src] = os.time()
    extraTime[src] = nil
    deathDone[src] = nil

    if Config.Injuries.Enabled and Config.Injuries.DeathInjuries then Medic.ApplyDeathInjuries(src) end

    killerId = tonumber(killerId) or 0
    if Config.Compat.DeathLog then
        local killer = (killerId > 0 and getP(killerId)) and ('%s (%d)'):format(GetPlayerName(killerId) or '?', killerId) or _L('log_unknown')
        TriggerEvent('rsg-log:server:CreateLog', 'death',
            _L('log_title', GetPlayerName(src) or '?', src),
            'red', _L('log_text', fullName(P), killer, tostring(cause or '?')))
    end
    TriggerEvent('MULTImedic:server:onDeath', src, killerId, cause)
    dbg('died', src, 'killer', killerId, 'cause', cause)
end)

-- MULTIcore's Core.Player.Revive / Respawn fire these (also when MULTIadmin revives)
AddEventHandler('vorp_core:Server:OnPlayerRevive', function(src) clearDeath(tonumber(src)) end)
AddEventHandler('vorp_core:Server:OnPlayerRespawn', function(src) clearDeath(tonumber(src)) end)

--- Brings a player back where they lie. healthPct: health after the revive (percent of max);
--- corePct: health and stamina cores (0-100, default Config.Revive.CorePercent).
function Medic.Revive(src, healthPct, corePct)
    src = tonumber(src)
    if not getP(src) then return false end
    local c = core()
    if c and c.Player and c.Player.Revive then
        c.Player.Revive(src)       -- core resurrects, fires VORP's OnPlayerRevive (we clear the state there)
    else
        clearDeath(src)
        TriggerClientEvent('MULTIcore:vorp:revive', src)
    end
    clearDeath(src)                -- in case the core event did not reach us
    TriggerClientEvent('MULTImedic:client:afterRevive', src, tonumber(healthPct) or 100,
        tonumber(corePct) or tonumber(Config.Revive.CorePercent) or 100)
    return true
end

-- ------------------------------------------------------------
-- money: fees and the doctor's bill (metadata medicdebt)
-- ------------------------------------------------------------
local function round2(n) return math.floor((tonumber(n) or 0) * 100 + 0.5) / 100 end

--- Takes up to amount: cash first, then the bank (fromBank). Returns what was taken.
function Medic.Charge(src, amount, fromBank, reason)
    local P = getP(src)
    amount = round2(amount)
    if not P or amount <= 0 then return 0 end
    local taken = 0
    local cash = P.Functions.GetMoney('cash') or 0
    local fromCash = round2(math.min(cash, amount))
    if fromCash > 0 and P.Functions.RemoveMoney('cash', fromCash, reason or 'doctor-fee') then taken = taken + fromCash end
    local rest = round2(amount - taken)
    if rest > 0 and fromBank then
        local bank = P.Functions.GetMoney('bank') or 0
        local fromBankAmt = round2(math.min(bank, rest))
        if fromBankAmt > 0 and P.Functions.RemoveMoney('bank', fromBankAmt, reason or 'doctor-fee') then taken = taken + fromBankAmt end
    end
    return round2(taken)
end

--- Cash (plus bank when fromBank) a player could pay with.
function Medic.Funds(src, fromBank)
    local P = getP(src)
    if not P then return 0 end
    return (P.Functions.GetMoney('cash') or 0) + (fromBank and (P.Functions.GetMoney('bank') or 0) or 0)
end

function Medic.GetDebt(src)
    local P = getP(src)
    return P and math.max(0, tonumber(P.PlayerData.metadata.medicdebt) or 0) or 0
end

function Medic.SetDebt(src, amount)
    local P = getP(src)
    if P then P.Functions.SetMetaData('medicdebt', math.max(0, round2(amount))) end
end

--- Pays what it can of the doctor's bill. Returns what was paid.
function Medic.PayDebt(src, fromBank)
    local debt = Medic.GetDebt(src)
    if debt <= 0 then return 0 end
    local paid = Medic.Charge(src, debt, fromBank, 'doctor-bill')
    if paid > 0 then
        Medic.SetDebt(src, debt - paid)
        notify(src, _L('debt_paid', paid), 'money')
    end
    return paid
end

-- ------------------------------------------------------------
-- what a respawn takes (Config.Respawn: LoseItems, KeepItems, LoseWeapons, LoseAmmo, LoseWorn)
-- ------------------------------------------------------------
local MONEY_ITEMS = { 'dollar', 'cent', 'blood_dollar', 'blood_cent' } -- MULTIcore server/moneyitems.lua

local function keepList()
    local R = Config.Respawn
    local keep = {}
    for _, n in ipairs(R.KeepItems or {}) do keep[#keep + 1] = n end
    if R.KeepMoneyItems ~= false then
        local cfg = RSGCore.Config or {}
        if cfg.Money and cfg.Money.EnableMoneyItems then
            for _, n in ipairs(MONEY_ITEMS) do keep[#keep + 1] = n end
        end
        if cfg.Gold and cfg.Gold.EnableGoldItems and cfg.Money and cfg.Money.GoldItem then keep[#keep + 1] = cfg.Money.GoldItem end
        -- MULTIinventory money as items: the dollar / cent items ARE the cash, so clearing them would take it all
        if GetResourceState('MULTIinventory') == 'started' then
            local ok, names = pcall(function() return exports.MULTIinventory:GetMoneyItems() end)
            if ok and type(names) == 'table' then
                for _, n in ipairs(names) do keep[#keep + 1] = n end
            end
        end
    end
    return keep
end
Medic.KeepList = keepList

local function isWeaponName(n) return type(n) == 'string' and n:lower():find('^weapon_') ~= nil end

--- Clears the satchel as Config.Respawn says. Returns true when the inventory took the request.
function Medic.ClearInventory(src)
    local R = Config.Respawn
    if not (R.LoseItems or R.LoseWeapons or R.LoseAmmo or R.LoseWorn) then return false end
    local keep = keepList()
    -- MULTIinventory: one server call, weapons / ammo / worn clothes each on their own switch
    if GetResourceState('MULTIinventory') == 'started' then
        local ok, done, info = pcall(function()
            return exports.MULTIinventory:ClearOnDeath(src, {
                keep = keep, items = R.LoseItems == true, weapons = R.LoseWeapons == true,
                ammo = R.LoseAmmo == true, worn = R.LoseWorn == true,
            })
        end)
        if ok and done then return true end
        dbg('MULTIinventory ClearOnDeath failed', src, tostring(done), tostring(info))
    end
    -- another inventory with rsg-inventory's ClearInventory (takes weapons too): keep by name what must stay
    if GetResourceState('rsg-inventory') == 'started' then
        local P = getP(src)
        for _, it in pairs(P and P.PlayerData.items or {}) do
            if type(it) == 'table' and it.name then
                local weapon = isWeaponName(it.name)
                if (weapon and not R.LoseWeapons) or (not weapon and not R.LoseItems) then keep[#keep + 1] = it.name end
            end
        end
        local ok = pcall(function() exports['rsg-inventory']:ClearInventory(src, keep) end)
        if ok then return true end
        dbg('rsg-inventory ClearInventory failed', src)
    end
    return false
end

function Medic.Heal(src)
    src = tonumber(src)
    if not getP(src) then return false end
    local c = core()
    if c and c.Player and c.Player.Heal then c.Player.Heal(src) else TriggerClientEvent('MULTIcore:vorp:heal', src) end
    Medic.ResetInjuries(src)
    return true
end

-- ------------------------------------------------------------
-- death actions: fee and losses (once per death)
-- ------------------------------------------------------------
function Medic.DeathActions(src)
    local P = getP(src)
    if not P or deathDone[src] then return 0 end
    deathDone[src] = true
    local R = Config.Respawn

    -- an unpaid doctor's bill first, then the fee
    local charged = Medic.PayDebt(src, R.FeeFromBank)
    if (R.Fee or 0) > 0 then charged = charged + Medic.Charge(src, R.Fee, R.FeeFromBank, 'doctor-fee') end

    local pct = R.LoseCash and 100 or math.max(0, math.min(100, tonumber(R.LoseCashPercent) or 0))
    local cash = P.Functions.GetMoney('cash') or 0
    if pct > 0 and cash > 0 then
        if pct >= 100 then
            P.Functions.SetMoney('cash', 0, 'death')
            notify(src, _L('lost_cash'), 'warning')
        else
            local lose = round2(cash * pct / 100)
            if lose > 0 and P.Functions.RemoveMoney('cash', lose, 'death') then
                notify(src, _L('lost_cash_part', lose), 'warning')
            end
        end
    end
    if R.LoseBloodmoney and P.PlayerData.money.bloodmoney ~= nil and P.PlayerData.money.bloodmoney > 0 then
        P.Functions.SetMoney('bloodmoney', 0, 'death')
        notify(src, _L('lost_bloodmoney'), 'warning')
    end
    if Medic.ClearInventory(src) then
        if R.LoseItems then notify(src, _L('lost_items'), 'warning')
        elseif R.LoseWeapons then notify(src, _L('lost_weapons'), 'warning') end
    end
    return round2(charged)
end

local function nearestLocation(pos)
    local best, bestDist = Config.Respawn.Locations[1], math.huge
    if not pos then return best end
    for _, loc in ipairs(Config.Respawn.Locations) do
        local d = #(pos - vector3(loc.coords.x, loc.coords.y, loc.coords.z))
        if d < bestDist then best, bestDist = loc, d end
    end
    return best
end

-- a script added time to this death's respawn timer (vorp_core:Client:AddTimeToRespawn, client/compat.lua).
-- It can only make the wait longer, so the client is trusted with it; capped like on the client.
RegisterNetEvent('MULTImedic:server:addRespawnTime', function(seconds)
    local src = source
    seconds = math.floor(tonumber(seconds) or 0)
    if not deathAt[src] or seconds <= 0 then return end
    local max = tonumber(Config.Compat.MaxAddRespawnSeconds) or 0
    local now = extraTime[src] or 0
    if max > 0 then seconds = math.min(seconds, math.max(0, max - now)) end
    extraTime[src] = now + seconds
end)

-- the player held E after the timer
RegisterNetEvent('MULTImedic:server:respawn', function(clientPos)
    local src = source
    local P = getP(src)
    if not P or respawning[src] then return end
    if P.PlayerData.metadata.isdead ~= true or not deathAt[src] then return end
    if os.time() - deathAt[src] < Config.RespawnTimer + (extraTime[src] or 0) - 2 then
        notify(src, _L('too_early'), 'error')
        return
    end
    respawning[src] = true

    local pos = pedCoords(src)
    if not pos and not Config.ServerDistanceCheck and type(clientPos) == 'vector3' then pos = clientPos end
    local loc = nearestLocation(pos)

    local charged = Medic.DeathActions(src)

    if Config.Respawn.ResetNeeds and GetResourceState('MULTIhud') == 'started' then
        pcall(function() exports.MULTIhud:SetNeeds(src, Config.Respawn.Needs) end)
    end

    local c = core()
    if Config.Respawn.UseCoreRespawn and c and c.Player and c.Player.Respawn then
        c.Player.Respawn(src, loc.coords)  -- the core fires OnPlayerRespawn (clears our state)
        clearDeath(src)
        TriggerClientEvent('MULTImedic:client:afterRevive', src, Config.Respawn.HealthPercent, Config.Respawn.CorePercent or 100)
    else
        clearDeath(src)
        TriggerClientEvent('MULTImedic:client:respawnAt', src, loc.coords, Config.Respawn.HealthPercent, Config.Respawn.CorePercent or 100)
        -- the core's Respawn would fire this; MULTImedic moved the player itself, so it fires it once here
        TriggerEvent('vorp_core:Server:OnPlayerRespawn', src)
    end

    if charged > 0 then
        notify(src, _L('respawned_fee', _L(loc.label), charged), 'money')
    else
        notify(src, _L('respawned', _L(loc.label)), 'medic')
    end
    dbg('respawn', src, loc.label, 'fee', charged)
end)

-- ------------------------------------------------------------
-- doctor calls
-- ------------------------------------------------------------
function Medic.MedicCount()
    local n = 0
    for _, P in pairs(RSGCore.Functions.GetRSGPlayers()) do
        if Medic.IsMedic(P) then n = n + 1 end
    end
    return n
end

--- Sends a call to every medic. Returns how many got it.
function Medic.Alert(coords, text, fromSrc)
    if type(coords) ~= 'vector3' then return 0 end
    local n = 0
    for medicSrc, P in pairs(RSGCore.Functions.GetRSGPlayers()) do
        if medicSrc ~= fromSrc and Medic.IsMedic(P) then
            TriggerClientEvent('MULTImedic:client:alert', medicSrc, coords, text)
            n = n + 1
        end
    end
    return n
end

local function callAllowed(src)
    local now = os.time()
    if lastCall[src] and now - lastCall[src] < Config.Call.Cooldown then return false end
    lastCall[src] = now
    return true
end
Medic.CallAllowed = callAllowed

RegisterNetEvent('MULTImedic:server:callDoctor', function()
    local src = source
    local P = getP(src)
    if not P or not Config.Call.Enabled then return end
    if P.PlayerData.metadata.isdead ~= true then return end
    if not callAllowed(src) then
        TriggerClientEvent('MULTImedic:client:callResult', src, false, 'cooldown')
        return
    end
    local pos = pedCoords(src)
    if not pos then
        TriggerClientEvent('MULTImedic:client:callResult', src, false, 'no_pos')
        return
    end
    local n = Medic.Alert(pos, _L('alert_text', fullName(P)), src)
    TriggerClientEvent('MULTImedic:client:callResult', src, n > 0, n > 0 and 'sent' or 'none')
    notify(src, n > 0 and _L('doctor_called') or _L('no_medics'), n > 0 and 'medic' or 'warning')
    dbg('doctor call from', src, 'reached', n)
end)

lib.callback.register('MULTImedic:medicCount', function() return Medic.MedicCount() end)

-- ------------------------------------------------------------
-- town doctor (NPC) when no medic is on duty (Config.NpcDoctor)
-- ------------------------------------------------------------
--- Medics on duty who could come, not counting exceptSrc and medics who are down themselves.
--- Uses MULTIjobs' duty list when it runs, else the job's onduty flag.
function Medic.OnDutyMedics(exceptSrc)
    exceptSrc = tonumber(exceptSrc)
    if GetResourceState('MULTIjobs') == 'started' then
        local n = 0
        local ok = pcall(function()
            local jobs = {}
            for job, on in pairs(Config.MedicJobs) do if on then jobs[job] = true end end
            for job, def in pairs(RSGCore.Shared.Jobs or {}) do
                if type(def) == 'table' and (Config.MedicJobTypes or {})[def.type] then jobs[job] = true end
            end
            local counted = {}
            for job in pairs(jobs) do
                for _, s in ipairs(exports.MULTIjobs:GetOnDuty(job) or {}) do
                    s = tonumber(s)
                    if s and s ~= exceptSrc and not counted[s] and not Medic.IsDead(s) then
                        counted[s] = true
                        n = n + 1
                    end
                end
            end
        end)
        if ok then return n end
    end
    local n = 0
    for s, P in pairs(RSGCore.Functions.GetRSGPlayers()) do
        local job = P.PlayerData.job or {}
        if tonumber(s) ~= exceptSrc and Medic.IsMedicJob(job.name, job.type) and job.onduty == true
            and P.PlayerData.metadata.isdead ~= true then
            n = n + 1
        end
    end
    return n
end

--- What the death screen shows about the town doctor.
function Medic.NpcState(src)
    local N = Config.NpcDoctor or {}
    if not N.Enabled then return { enabled = false } end
    local now = os.time()
    local medics = Medic.OnDutyMedics(src)
    return {
        enabled = true,
        available = medics == 0,
        fee = tonumber(N.Fee) or 0,
        debt = Medic.GetDebt(src),
        waitLeft = deathAt[src] and math.max(0, (N.WaitAfterDeath or 0) - (now - deathAt[src])) or 0,
        cooldown = lastNpc[src] and math.max(0, (N.Cooldown or 0) - (now - lastNpc[src])) or 0,
        coming = npcVisit[src] ~= nil,
    }
end

lib.callback.register('MULTImedic:deathInfo', function(src)
    return { medics = Medic.MedicCount(), npc = Medic.NpcState(src) }
end)

--- Can the player pay fee (plus the open bill) as Config.NpcDoctor.CannotPay allows?
local function npcCanPay(src, fee)
    local N = Config.NpcDoctor
    local due = fee + Medic.GetDebt(src)
    if due <= 0 then return true end
    local short = due - Medic.Funds(src, N.FeeFromBank)
    if short <= 0 or N.CannotPay == 'free' then return true end
    if N.CannotPay == 'debt' then return (N.MaxDebt or 0) <= 0 or short <= N.MaxDebt end
    return false -- 'refuse'
end

--- The town doctor got there: charge, then revive. token: the visit this timer belongs to.
function Medic.FinishNpcDoctor(src, token)
    local v = npcVisit[src]
    if not v or v.token ~= token then return end
    npcVisit[src] = nil
    local P = getP(src)
    if not P or P.PlayerData.metadata.isdead ~= true or respawning[src] then
        TriggerClientEvent('MULTImedic:client:npcDoctorLeave', src)
        return
    end
    local N = Config.NpcDoctor
    if not npcCanPay(src, v.fee) then -- the money went while the doctor was on the way
        TriggerClientEvent('MULTImedic:client:npcDoctorLeave', src)
        TriggerClientEvent('MULTImedic:client:npcResult', src, false, 'cant_pay')
        notify(src, _L('npc_cant_pay', round2(v.fee + Medic.GetDebt(src))), 'error')
        return
    end
    local paid = Medic.PayDebt(src, N.FeeFromBank)
    local charged = Medic.Charge(src, v.fee, N.FeeFromBank, 'town-doctor')
    local short = round2(v.fee - charged)
    if short > 0 and N.CannotPay == 'debt' then
        Medic.SetDebt(src, Medic.GetDebt(src) + short)
        notify(src, _L('npc_debt', short, round2(Medic.GetDebt(src))), 'warning')
    end
    Medic.Revive(src, N.HealthPercent, Config.Revive.CorePercent)
    TriggerClientEvent('MULTImedic:client:npcDoctorLeave', src)
    if charged > 0 then notify(src, _L('npc_revived_fee', charged), 'money')
    else notify(src, _L('npc_revived'), 'medic') end
    TriggerEvent('MULTImedic:server:onNpcRevive', src, round2(charged + paid))
    dbg('town doctor revived', src, 'charged', charged, 'bill paid', paid, 'short', short)
end

--- The downed player src sends for the town doctor. Returns true, or false and a reason
--- ('off', 'not_down', 'busy', 'too_soon', 'cooldown', 'medics_on', 'cant_pay').
function Medic.RequestNpcDoctor(src)
    src = tonumber(src)
    local N = Config.NpcDoctor or {}
    local P = getP(src)
    if not P or not N.Enabled then return false, 'off' end
    if P.PlayerData.metadata.isdead ~= true or not deathAt[src] or respawning[src] then return false, 'not_down' end
    local function no(reason, ...)
        TriggerClientEvent('MULTImedic:client:npcResult', src, false, reason)
        notify(src, _L('npc_' .. reason, ...), 'error')
        return false, reason
    end
    if npcVisit[src] then return no('busy') end
    local now = os.time()
    if now - deathAt[src] < (N.WaitAfterDeath or 0) - 1 then return no('too_soon') end
    if lastNpc[src] and now - lastNpc[src] < (N.Cooldown or 0) then return no('cooldown') end
    if Medic.OnDutyMedics(src) > 0 then return no('medics_on') end
    local fee = math.max(0, round2(N.Fee))
    if not npcCanPay(src, fee) then return no('cant_pay', round2(fee + Medic.GetDebt(src))) end

    lastNpc[src] = now
    npcSeq = npcSeq + 1
    local token = npcSeq
    npcVisit[src] = { token = token, fee = fee }
    local arrive = math.max(1, tonumber(N.ArriveSeconds) or 20)
    local work = math.max(1, tonumber(N.ReviveSeconds) or 8)
    TriggerClientEvent('MULTImedic:client:npcDoctorComing', src, arrive, work)
    TriggerClientEvent('MULTImedic:client:npcResult', src, true, 'coming')
    notify(src, _L('npc_coming'), 'medic')
    -- the server keeps the time: the revive happens here whatever the doctor ped does on the client
    SetTimeout((arrive + work) * 1000, function() Medic.FinishNpcDoctor(src, token) end)
    dbg('town doctor sent for', src, 'fee', fee)
    return true
end

-- the downed player sends for the town doctor (death screen)
RegisterNetEvent('MULTImedic:server:npcDoctor', function() Medic.RequestNpcDoctor(source) end)

-- ------------------------------------------------------------
-- test hooks (setr multicore_selftest true only; never on a live server)
-- ------------------------------------------------------------
if GetConvar('multicore_selftest', 'false') == 'true' then
    -- puts pretend player src down, as if they died secondsAgo seconds ago
    exports('_TestSetDead', function(src, secondsAgo)
        src = tonumber(src)
        local P = getP(src)
        if not P then return false end
        setDead(src, P, true)
        deathAt[src] = os.time() - (tonumber(secondsAgo) or 0)
        deathDone[src], respawning[src], extraTime[src] = nil, nil, nil
        return true
    end)
    exports('_TestDeathActions', function(src) return Medic.DeathActions(tonumber(src)) end)
    exports('_TestNpcDoctor', function(src) return Medic.RequestNpcDoctor(src) end)
    -- the town doctor arrives now (skips the wait); returns true when a visit was finished
    exports('_TestFinishNpcDoctor', function(src)
        src = tonumber(src)
        local v = npcVisit[src]
        if not v then return false end
        Medic.FinishNpcDoctor(src, v.token)
        return true
    end)
    exports('_TestNpcState', function(src) return Medic.NpcState(tonumber(src)) end)
    exports('_TestResetNpc', function(src) src = tonumber(src) npcVisit[src], lastNpc[src] = nil, nil end)
end

-- ------------------------------------------------------------
-- medic revive / treat (two steps: start, then finish after the animation)
-- ------------------------------------------------------------
--- Checks a medic action. kind = 'revive' (target must be down) or 'treat' (target must be up).
function Medic.CheckAction(src, target, kind)
    target = tonumber(target)
    local P, T = getP(src), getP(target)
    if not P then return false end
    if not T or target == src then return false, 'no_player' end
    if not Medic.IsMedic(P) then return false, 'not_medic' end
    if Medic.IsDead(src) then return false, 'no_player' end
    local dead = T.PlayerData.metadata.isdead == true
    if kind == 'revive' and not dead then return false, 'not_down' end
    if kind == 'treat' and dead then return false, 'is_down' end
    if not near(src, target, Config.Revive.MaxDistance) then return false, 'too_far' end
    local need = kind == 'revive' and Config.Revive or Config.Treat
    if need.RequireItem and Medic.ItemCount(src, need.Item) < 1 then return false, 'need_item' end
    return true, nil, P, T
end

lib.callback.register('MULTImedic:startAction', function(src, target, kind)
    if kind ~= 'revive' and kind ~= 'treat' then return false end
    local ok, err = Medic.CheckAction(src, target, kind)
    if not ok then
        if err then notify(src, Medic.ErrText(err, kind), 'error') end
        return false
    end
    pending[src] = { target = tonumber(target), kind = kind, t = GetGameTimer() }
    return true
end)

--- Revive (medic) after the checks. Used by the finish event and by rsg-medic:server:RevivePlayer.
function Medic.MedicRevive(src, target)
    local ok, err, P, T = Medic.CheckAction(src, target, 'revive')
    if not ok then
        if err then notify(src, Medic.ErrText(err, 'revive'), 'error') end
        return false
    end
    if Config.Revive.RequireItem and not Medic.TakeItem(src, Config.Revive.Item) then
        notify(src, _L('need_item', Medic.ItemLabel(Config.Revive.Item)), 'error')
        return false
    end
    Medic.Revive(tonumber(target), Config.Revive.HealthPercent)
    notify(src, _L('you_revived', fullName(T)), 'success')
    notify(tonumber(target), _L('revived_by', fullName(P)), 'medic')
    TriggerEvent('MULTImedic:server:onMedicRevive', src, tonumber(target))
    dbg('medic', src, 'revived', target)
    return true
end

function Medic.MedicTreat(src, target)
    local ok, err, P, T = Medic.CheckAction(src, target, 'treat')
    if not ok then
        if err then notify(src, Medic.ErrText(err, 'treat'), 'error') end
        return false
    end
    if Config.Treat.RequireItem and not Medic.TakeItem(src, Config.Treat.Item) then
        notify(src, _L('need_item', Medic.ItemLabel(Config.Treat.Item)), 'error')
        return false
    end
    target = tonumber(target)
    TriggerClientEvent('MULTImedic:client:treated', target, Config.Treat.HealthPercent)
    local healed = Medic.TreatInjuries(target)
    notify(src, _L('you_treated', fullName(T)), 'success')
    if healed then notify(src, _L('treat_healed', healed), 'info') end
    notify(target, _L('treated_by', fullName(P)), 'medic')
    dbg('medic', src, 'treated', target)
    return true
end

RegisterNetEvent('MULTImedic:server:finishAction', function(target)
    local src = source
    local p = pending[src]
    pending[src] = nil
    if not p or p.target ~= tonumber(target) then return end
    local need = (p.kind == 'revive' and Config.Revive.Time or Config.Treat.Time) * Config.Revive.MinTimeFactor
    if GetGameTimer() - p.t < need then
        dbg('action finished too fast, refused', src, p.kind)
        return
    end
    if p.kind == 'revive' then Medic.MedicRevive(src, target) else Medic.MedicTreat(src, target) end
end)

RegisterNetEvent('MULTImedic:server:cancelAction', function() pending[source] = nil end)

-- ------------------------------------------------------------
-- simple injuries (metadata 'injuries', same shape as rsg-medic)
-- ------------------------------------------------------------
local ORDER = { healthy = 0, injured = 1, broken = 2, bleeding = 3 }
local NEXT_WORSE = { healthy = 'injured', injured = 'broken', broken = 'bleeding' }
local NEXT_BETTER = { bleeding = 'broken', broken = 'injured', injured = 'healthy' }
local VALID_PART = {}
for _, part in ipairs(Config.Injuries.Parts) do VALID_PART[part] = true end

local function healthyTable()
    local t = {}
    for _, part in ipairs(Config.Injuries.Parts) do t[part] = 'healthy' end
    return t
end

function Medic.GetInjuries(src)
    local P = getP(src)
    if not P then return nil end
    local inj = P.PlayerData.metadata.injuries
    if type(inj) ~= 'table' then inj = healthyTable() end
    return inj, P
end

function Medic.SetInjuries(src, inj)
    local P = getP(src)
    if not P then return end
    P.Functions.SetMetaData('injuries', inj)
    -- same client event rsg-medic sends (the patient's own client and rsg scripts listen to it)
    TriggerClientEvent('rsg-medic:client:updateInjuries', src, src, inj, fullName(P))
end

function Medic.ResetInjuries(src)
    local P = getP(src)
    if not P then return end
    local inj = P.PlayerData.metadata.injuries
    if type(inj) ~= 'table' then return end -- nothing stored, nothing to reset
    Medic.SetInjuries(src, healthyTable())
end

function Medic.RecordHit(src, part)
    if not Config.Injuries.Enabled or not VALID_PART[part] then return end
    local now = os.time()
    if lastHit[src] and now - lastHit[src] < Config.Injuries.HitCooldown then return end
    lastHit[src] = now
    local inj = Medic.GetInjuries(src)
    if not inj then return end
    local cur = inj[part] or 'healthy'
    local nxt = NEXT_WORSE[cur]
    if not nxt or math.random() >= (Config.Injuries.Chance[nxt] or 0) then return end
    inj[part] = nxt
    Medic.SetInjuries(src, inj)
    notify(src, _L('injury_worse', _L('part_' .. part), _L('state_' .. nxt)), 'warning')
end

function Medic.ApplyDeathInjuries(src)
    if not Config.Injuries.Enabled or deathInjured[src] then return end
    deathInjured[src] = true
    local inj = healthyTable()
    for _, part in ipairs(Config.Injuries.Parts) do
        local r = math.random()
        if r < 0.1 then inj[part] = 'bleeding'
        elseif r < 0.3 then inj[part] = 'broken'
        elseif r < 0.6 then inj[part] = 'injured' end
    end
    Medic.SetInjuries(src, inj)
end

--- Makes the worst injured part one step better. Returns true if something changed.
function Medic.ImproveWorst(src)
    local inj = Medic.GetInjuries(src)
    if not inj then return false end
    local worst, worstLvl = nil, 0
    for _, part in ipairs(Config.Injuries.Parts) do
        local lvl = ORDER[inj[part] or 'healthy'] or 0
        if lvl > worstLvl then worst, worstLvl = part, lvl end
    end
    if not worst then return false end
    inj[worst] = NEXT_BETTER[inj[worst]] or 'healthy'
    Medic.SetInjuries(src, inj)
    return true
end

--- A medic's treatment: heals every injury (Config.Treat.HealAllInjuries) or makes the worst one a step better.
--- Returns the healed parts as text for the medic, e.g. "left leg (broken), right arm (injured)", or nil.
function Medic.TreatInjuries(src)
    if not Config.Injuries.Enabled then return nil end
    local inj = Medic.GetInjuries(src)
    if not inj then return nil end
    local function label(part, st) return _L('part_' .. part) .. ' (' .. _L('state_' .. st) .. ')' end
    if Config.Treat.HealAllInjuries == false then
        local worst, worstLvl = nil, 0
        for _, part in ipairs(Config.Injuries.Parts) do
            local lvl = ORDER[inj[part] or 'healthy'] or 0
            if lvl > worstLvl then worst, worstLvl = part, lvl end
        end
        if not worst then return nil end
        local was = inj[worst]
        Medic.ImproveWorst(src)
        return label(worst, was)
    end
    local list = {}
    for _, part in ipairs(Config.Injuries.Parts) do
        local st = inj[part] or 'healthy'
        if (ORDER[st] or 0) > 0 then list[#list + 1] = label(part, st) end
    end
    if #list == 0 then return nil end
    Medic.SetInjuries(src, healthyTable())
    return table.concat(list, ', ')
end

RegisterNetEvent('MULTImedic:server:bodyHit', function(part)
    Medic.RecordHit(source, part)
end)

-- ------------------------------------------------------------
-- admin commands (rsg-medic registered these)
-- ------------------------------------------------------------
local function cmdTarget(src, arg)
    local t = tonumber(arg) or src
    if not t or t == 0 or not getP(t) then
        if src ~= 0 then notify(src, _L('no_player'), 'error') else print('[MULTImedic] ' .. _L('no_player')) end
        return nil
    end
    return t
end

CreateThread(function()
    -- MULTIadmin has /heal, /revive and /kill too (logged, rank-checked, a heal revives a downed player):
    -- when it is installed these are left to it, so no command name is registered twice
    if GetResourceState('MULTIadmin') ~= 'missing' then return end
    local C = Config.Commands
    if C.Revive and C.Revive ~= '' then
        RSGCore.Commands.Add(C.Revive, _L('cmd_revive'), { { name = 'id', help = _L('cmd_id') } }, false, function(src, args)
            local t = cmdTarget(src, args[1])
            if t then Medic.Revive(t, 100) end
        end, C.Permission)
    end
    if C.Heal and C.Heal ~= '' then
        RSGCore.Commands.Add(C.Heal, _L('cmd_heal'), { { name = 'id', help = _L('cmd_id') } }, false, function(src, args)
            local t = cmdTarget(src, args[1])
            if t then Medic.Heal(t) end
        end, C.Permission)
    end
    if C.Kill and C.Kill ~= '' then
        RSGCore.Commands.Add(C.Kill, _L('cmd_kill'), { { name = 'id', help = _L('cmd_id') } }, true, function(src, args)
            local t = cmdTarget(src, args[1])
            if t then TriggerClientEvent('MULTImedic:client:kill', t) end
        end, C.Permission)
    end
end)

-- ------------------------------------------------------------
-- exports
-- ------------------------------------------------------------
exports('IsDead', function(src) return Medic.IsDead(src) end)
exports('Revive', function(src, healthPct) return Medic.Revive(src, healthPct) end)
exports('Heal', function(src) return Medic.Heal(src) end)
exports('Kill', function(src) if getP(src) then TriggerClientEvent('MULTImedic:client:kill', tonumber(src)) return true end return false end)
exports('IsMedic', function(src) return Medic.IsMedic(getP(src)) end)
exports('GetMedicCount', function() return Medic.MedicCount() end)
exports('AlertMedics', function(coords, text) return Medic.Alert(coords, tostring(text or '')) end)
exports('GetInjuries', function(src) return (Medic.GetInjuries(src)) end)
exports('ResetInjuries', function(src) Medic.ResetInjuries(src) end)
exports('GetDoctorDebt', function(src) return Medic.GetDebt(src) end)       -- unpaid town doctor bill ($)
exports('SetDoctorDebt', function(src, amount) Medic.SetDebt(src, tonumber(amount) or 0) end)
exports('GetOnDutyMedics', function(exceptSrc) return Medic.OnDutyMedics(exceptSrc) end)

AddEventHandler('playerDropped', function()
    local src = source
    deathAt[src], deathDone[src], deathInjured[src], lastCall[src], pending[src], lastHit[src], respawning[src] = nil, nil, nil, nil, nil, nil, nil
    extraTime[src], npcVisit[src], lastNpc[src] = nil, nil, nil
end)
