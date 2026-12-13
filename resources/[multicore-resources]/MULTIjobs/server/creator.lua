-- ============================================================
-- MULTIjobs :: in-game job creator (/jobcreator, admins only)
-- Admins make jobs and edit existing ones in game: name, label, type, ranks,
-- pay, boss rank, job centre listing, an extra boss desk and duty point.
-- Every change is saved in `multijobs_custom` and put back on each start,
-- so it lasts through restarts and MULTIcore updates. A job edited here
-- wins over MULTIcore's shared/jobs.lua; "Reset" gives the file version back.
-- Checks: the job itself goes through MJ.CleanJob (server/compat.lua, the
-- same rules as rsg-core 3.x); every request checks the admin rights again.
-- GPL v3.
-- ============================================================

local RSGCore = exports['rsg-core']:GetCoreObject()
AddEventHandler('RSGCore:Server:UpdateObject', function()
    RSGCore = exports['rsg-core']:GetCoreObject()
end)

local function Jobs() return RSGCore.Shared.Jobs end

local custom = {}       -- [job] = { def, public, desc, boss = {x,y,z}, duty = {x,y,z}, original = def|nil }
local origPublic = nil  -- Config.PublicJobs as config.lua had it
local MAX_DESC = 300

local function fail(key, ...) return { ok = false, err = key, msg = _L(key, ...) } end

local function copy(t)
    if type(t) ~= 'table' then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = copy(v) end
    return out
end

local function trim(s)
    if type(s) ~= 'string' then return '' end
    return (s:gsub('^%s+', ''):gsub('%s+$', ''))
end

local function decode(s)
    if type(s) ~= 'string' or s == '' then return nil end
    local ok, v = pcall(json.decode, s)
    return ok and type(v) == 'table' and v or nil
end

local function point(p)
    if type(p) ~= 'table' then return nil end
    local x, y, z = tonumber(p.x), tonumber(p.y), tonumber(p.z)
    if not x or not y or not z then return nil end
    return { x = math.floor(x * 100 + 0.5) / 100, y = math.floor(y * 100 + 0.5) / 100, z = math.floor(z * 100 + 0.5) / 100 }
end

---------------------------------
-- rights
---------------------------------
function MJ.CreatorAllowed(src)
    src = tonumber(src)
    if not src then return false end
    if src == 0 then return true end
    if not Config.Creator.Enabled then return false end
    if IsPlayerAceAllowed(tostring(src), Config.Creator.Ace) then return true end
    local perm = Config.Creator.RsgPermission
    return perm ~= nil and perm ~= '' and RSGCore.Functions.HasPermission(src, perm) == true
end

---------------------------------
-- applying a saved entry
---------------------------------
local function applyDef(def)
    local job = copy(def)
    if Jobs()[def.name] then return RSGCore.Functions.UpdateJob(def.name, job) end
    return RSGCore.Functions.AddJob(def.name, job)
end

local function applyPublic(name)
    local c = custom[name]
    local orig = origPublic[name]
    if not c then
        Config.PublicJobs[name] = orig and copy(orig) or nil
    elseif c.public then
        Config.PublicJobs[name] = { desc = orig and orig.desc or nil, text = c.desc ~= '' and c.desc or nil }
    else
        Config.PublicJobs[name] = nil
    end
end

-- extra boss desks and duty points: server lists (checks) and a GlobalState copy for the clients
local function applyPoints()
    for _, list in ipairs({ Config.BossPoints, Config.DutyPoints }) do
        for i = #list, 1, -1 do
            if list[i].custom then table.remove(list, i) end
        end
    end
    local share = { boss = {}, duty = {} }
    local names = {}
    for name in pairs(custom) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local c = custom[name]
        if c.boss then
            Config.BossPoints[#Config.BossPoints + 1] = { job = name, coords = vector3(c.boss.x, c.boss.y, c.boss.z), custom = true }
            share.boss[#share.boss + 1] = { job = name, x = c.boss.x, y = c.boss.y, z = c.boss.z }
        end
        if c.duty then
            Config.DutyPoints[#Config.DutyPoints + 1] = { job = name, coords = vector3(c.duty.x, c.duty.y, c.duty.z), custom = true }
            share.duty[#share.duty + 1] = { job = name, x = c.duty.x, y = c.duty.y, z = c.duty.z }
        end
    end
    GlobalState.MULTIjobsPoints = share
end

-- players who work the job now get the new label, rank names and pay at once
local function refreshHolders(name)
    local def = Jobs()[name]
    local top = -1
    if def then
        for k in pairs(def.grades or {}) do
            local n = tonumber(k)
            if n and n > top then top = n end
        end
    end
    for _, s in ipairs(RSGCore.Functions.GetPlayers() or {}) do
        local P = RSGCore.Functions.GetPlayer(s)
        if P and def then
            local v = P.PlayerData.metadata and P.PlayerData.metadata.vorp
            local h = v and type(v.multijobs) == 'table' and v.multijobs[name]
            if h then
                h.label = def.label
                if (tonumber(h.grade) or 0) > top then h.grade = top end
                P.Functions.SetMetaData('vorp', v)
            end
            local j = P.PlayerData.job
            if j and j.name == name then
                local lvl = math.min(tonumber(j.grade and j.grade.level) or 0, top)
                local duty = j.onduty == true
                P.Functions.SetJob(name, lvl)
                local P2 = RSGCore.Functions.GetPlayer(s)
                if P2 and P2.PlayerData.job.onduty ~= duty then P2.Functions.SetJobDuty(duty) end
            end
            if h or (j and j.name == name) then MJ.PushRefresh(s) end
        end
    end
end

---------------------------------
-- start-up
---------------------------------
function MJ.LoadCustom()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `multijobs_custom` (
          `name` VARCHAR(50) NOT NULL,
          `data` LONGTEXT NOT NULL,
          `updated_by` VARCHAR(100) NULL,
          `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
          PRIMARY KEY (`name`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    origPublic = origPublic or copy(Config.PublicJobs)
    local n = 0
    for _, r in ipairs(MySQL.query.await('SELECT `name`, `data` FROM `multijobs_custom`') or {}) do
        local d = decode(r.data)
        local def, err = MJ.CleanJob(d and d.def)
        if not def or def.name ~= r.name then
            print(('^3[MULTIjobs] job creator: saved job "%s" skipped (%s)^7'):format(tostring(r.name), tostring(err or 'name')))
        else
            custom[def.name] = {
                def = def, public = d.public == true, desc = trim(d.desc):sub(1, MAX_DESC),
                boss = point(d.boss), duty = point(d.duty), original = type(d.original) == 'table' and d.original or nil,
            }
            applyDef(def)
            applyPublic(def.name)
            n = n + 1
        end
    end
    applyPoints()
    if n > 0 then print(('[MULTIjobs] job creator: %d job(s) made or edited in game'):format(n)) end
end

---------------------------------
-- page state
---------------------------------
local function gradesOf(def)
    local out = {}
    for k, g in pairs(def.grades or {}) do
        local lvl = tonumber(k)
        if lvl then out[#out + 1] = { level = lvl, name = g.name or tostring(lvl), payment = tonumber(g.payment) or 0, isboss = g.isboss == true } end
    end
    table.sort(out, function(a, b) return a.level < b.level end)
    return out
end

function MJ.CreatorState()
    local list = {}
    for name, def in pairs(Jobs()) do
        if type(def) == 'table' then
            local c = custom[name]
            local pub = Config.PublicJobs[name]
            list[#list + 1] = {
                name = name, label = def.label or name, type = def.type or '',
                defaultDuty = def.defaultDuty == true, offDutyPay = def.offDutyPay == true,
                grades = gradesOf(def),
                custom = c ~= nil, edited = c ~= nil and c.original ~= nil, fromFile = c == nil or c.original ~= nil,
                public = pub ~= nil, desc = (c and c.desc) or (pub and (pub.text or _L(pub.desc or ('desc_' .. name)))) or '',
                boss = c and c.boss or nil, duty = c and c.duty or nil,
                locked = name == 'unemployed',
            }
        end
    end
    table.sort(list, function(a, b) return a.label:lower() < b.label:lower() end)
    return { jobs = list }
end

function MJ.CreatorOpen(src)
    if not MJ.CreatorAllowed(src) then return fail('cr_not_admin') end
    if not MJ.TablesReady then return fail('failed') end
    return { ok = true, state = MJ.CreatorState() }
end

---------------------------------
-- save / delete
---------------------------------
local function writeRow(src, name)
    local c = custom[name]
    local by = src == 0 and 'console' or (GetPlayerName(src) or tostring(src))
    MySQL.insert.await('INSERT INTO `multijobs_custom` (`name`, `data`, `updated_by`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `data` = VALUES(`data`), `updated_by` = VALUES(`updated_by`)',
        { name, json.encode({ def = c.def, public = c.public, desc = c.desc, boss = c.boss, duty = c.duty, original = c.original }), by })
end

local function here(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local v = GetEntityCoords(ped)
    return point({ x = v.x, y = v.y, z = v.z })
end

local function save(src, data)
    local input = type(data.job) == 'table' and data.job or nil
    local def, err = MJ.CleanJob(input)
    if not def then return fail(err or 'adm_err_invalid') end
    if def.name == 'unemployed' then return fail('adm_err_unemployed') end
    local exists = Jobs()[def.name] ~= nil
    if data.isNew == true and exists then return fail('cr_exists', def.name) end
    if data.isNew ~= true and not exists then return fail('adm_err_missing') end
    local hasBoss = false
    for _, g in pairs(def.grades) do if g.isboss then hasBoss = true end end
    local desc = trim(data.desc)
    if #desc > MAX_DESC then return fail('cr_err_desc', MAX_DESC) end

    local c = custom[def.name]
    local fresh = c == nil
    c = c or { original = exists and copy(Jobs()[def.name]) or nil }
    local function pointFor(op, old)
        if op == 'here' then return here(src) end
        if op == 'clear' then return nil end
        return old
    end
    local boss, duty = pointFor(data.boss, c.boss), pointFor(data.duty, c.duty)
    if (data.boss == 'here' and not boss) or (data.duty == 'here' and not duty) then return fail('cr_err_position') end

    c.def, c.public, c.desc, c.boss, c.duty = def, data.public == true, desc, boss, duty
    local ok = applyDef(def)
    if not ok then
        if fresh then custom[def.name] = nil end
        return fail('adm_err_invalid')
    end
    custom[def.name] = c
    writeRow(src, def.name)
    -- the creator sets the pay itself: pay set earlier in the boss menu no longer applies
    MySQL.update.await('DELETE FROM `multijobs_pay` WHERE `job` = ?', { def.name })
    applyPublic(def.name)
    applyPoints()
    refreshHolders(def.name)
    print(('[MULTIjobs] job creator: %s saved job "%s"'):format(src == 0 and 'console' or GetPlayerName(src) or src, def.name))
    return { ok = true, msg = _L(hasBoss and 'cr_saved' or 'cr_saved_no_boss', def.label), saved = def.name }
end

local function remove(src, name)
    if type(name) ~= 'string' or not Jobs()[name] then return fail('adm_err_missing') end
    if name == 'unemployed' then return fail('adm_err_unemployed') end
    local c = custom[name]
    if not c then return fail('cr_err_file_job') end
    local label = (Jobs()[name] or {}).label or name
    if c.original then
        -- an edited job from the file: give the file version back
        custom[name] = nil
        RSGCore.Functions.UpdateJob(name, copy(c.original))
        MySQL.update.await('DELETE FROM `multijobs_custom` WHERE `name` = ?', { name })
        applyPublic(name)
        applyPoints()
        refreshHolders(name)
        print(('[MULTIjobs] job creator: %s reset job "%s"'):format(src == 0 and 'console' or GetPlayerName(src) or src, name))
        return { ok = true, msg = _L('cr_reset_done', label) }
    end
    local ok, err, holders = MJ.DeleteJobDefinition(name)
    if not ok then return fail(err or 'failed') end
    custom[name] = nil
    MySQL.update.await('DELETE FROM `multijobs_custom` WHERE `name` = ?', { name })
    MySQL.update.await('DELETE FROM `multijobs_pay` WHERE `job` = ?', { name })
    applyPublic(name)
    applyPoints()
    print(('[MULTIjobs] job creator: %s deleted job "%s" (%d holders)'):format(src == 0 and 'console' or GetPlayerName(src) or src, name, holders or 0))
    return { ok = true, msg = _L('cr_deleted', label, holders or 0) }
end

function MJ.Creator(src, action, data)
    src = tonumber(src)
    if not MJ.CreatorAllowed(src) then return fail('cr_not_admin') end
    if not MJ.TablesReady then return fail('failed') end
    data = type(data) == 'table' and data or {}
    local res
    if action == 'save' then res = save(src, data)
    elseif action == 'delete' then res = remove(src, data.name)
    elseif action == 'state' then res = { ok = true }
    else return fail('failed') end
    res.state = MJ.CreatorState()
    return res
end

exports('IsCustomJob', function(name) return custom[name] ~= nil end)
