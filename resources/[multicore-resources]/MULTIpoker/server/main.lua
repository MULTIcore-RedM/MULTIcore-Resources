-- ============================================================
-- MULTIpoker :: tables and the game (server)
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
--
-- The server runs every hand: it shuffles, deals, takes the blinds, checks
-- every action, builds the pots and pays the winners. A client is sent only
-- its own hole cards and what everyone at the table may see.
-- Chips are kept here in whole cents. Cash moves through MULTIcore
-- (Player.Functions.RemoveMoney / AddMoney) when a player sits down, adds
-- chips or leaves. Each player's chips are written to multipoker_chips
-- (the stack at the start of the hand while a hand runs), so a crash or a
-- restart loses nothing: what is left there is paid back as cash when the
-- character next loads.
-- ============================================================

MP = MP or {}
local RSGCore = exports['rsg-core']:GetCoreObject()
local H = MP.Hand

MP.Tables = {}          -- name -> table
MP.BySrc = {}           -- src -> player seated at a table
MP.ByCid = {}           -- citizenid -> player seated at a table
MP.ready = false        -- true once the tables are built and the database is read

local busy = {}
local calls = {}
local owed = {}         -- citizenid -> cents left at a table (crash, restart, disconnect), paid at next load
local farCount = {}     -- src -> distance checks failed in a row

local function dbg(...)
    if Config.Debug then print('[MULTIpoker]', ...) end
end
local function warn(msg) print(('^3[MULTIpoker] %s^7'):format(msg)) end

local function toCents(dollars)
    dollars = tonumber(dollars)
    if not dollars or dollars ~= dollars or dollars == math.huge or dollars == -math.huge then return nil end
    return math.floor(dollars * 100 + 0.5)
end
local function money(c) return ('%s%.2f'):format(Config.CurrencySign or '$', (c or 0) / 100) end
local function now() return GetGameTimer() end

-- ------------------------------------------------------------
-- database (one queue, so writes for a player land in order)
-- ------------------------------------------------------------
local queue = {}
local function dbRun(sql, args) queue[#queue + 1] = { sql, args } end

CreateThread(function()
    while true do
        if #queue > 0 then
            local q = table.remove(queue, 1)
            local ok, err = pcall(MySQL.query.await, q[1], q[2])
            if not ok then warn('database: ' .. tostring(err)) end
        else
            Wait(100)
        end
    end
end)

local function saveChips(cid, tableName, chips)
    dbRun('INSERT INTO `multipoker_chips` (`citizenid`, `table`, `chips`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `table` = VALUES(`table`), `chips` = VALUES(`chips`)',
        { cid, tableName, chips })
end
local function deleteChips(cid)
    dbRun('DELETE FROM `multipoker_chips` WHERE `citizenid` = ?', { cid })
end

local function loadDb()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `multipoker_chips` (
          `citizenid` VARCHAR(50) NOT NULL,
          `table` VARCHAR(50) NOT NULL,
          `chips` INT UNSIGNED NOT NULL DEFAULT 0,
          `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
          PRIMARY KEY (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    -- no one sits at a table at start: every row is chips to pay back
    for _, r in ipairs(MySQL.query.await('SELECT `citizenid`, `chips` FROM `multipoker_chips`') or {}) do
        local c = math.floor(tonumber(r.chips) or 0)
        if c > 0 then owed[r.citizenid] = c else deleteChips(r.citizenid) end
    end
end

-- ------------------------------------------------------------
-- checks
-- ------------------------------------------------------------
local function rateLimited(src)
    local t = now()
    local keep = {}
    for _, at in ipairs(calls[src] or {}) do
        if t - at < Config.RateLimit.WindowMs then keep[#keep + 1] = at end
    end
    calls[src] = keep
    if #keep >= Config.RateLimit.Calls then return true end
    keep[#keep + 1] = t
    return false
end

local function nearTable(src, T)
    if not Config.ServerDistanceCheck then return true end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - T.coords) <= T.distance
end

-- MULTImedic keeps the death state in the player's metadata (isdead)
local function isDead(P)
    return P ~= nil and P.PlayerData.metadata ~= nil and P.PlayerData.metadata.isdead == true
end

local function notify(src, key, kind, ...)
    exports.MULTIcore:Notify(src, { text = _L(key, ...), title = _L('title'), type = kind or 'info' })
end
MP.Notify = notify

local function charName(P)
    local ci = P.PlayerData.charinfo or {}
    local name = ((ci.firstname or '') .. ' ' .. (ci.lastname or '')):gsub('^%s+', ''):gsub('%s+$', '')
    if name == '' then name = GetPlayerName(P.PlayerData.source) or '?' end
    return name
end

-- ------------------------------------------------------------
-- paying back chips left at a table
-- ------------------------------------------------------------
--- Pays a character the chips the database still holds for it (after a crash, restart or disconnect).
local function payOwed(src, cid)
    local amount = owed[cid]
    if not amount or MP.ByCid[cid] then return end
    local P = RSGCore.Functions.GetPlayer(src)
    if not P or P.PlayerData.citizenid ~= cid then return end
    owed[cid] = nil
    if P.Functions.AddMoney(Config.Currency, amount / 100, 'poker chips returned') then
        deleteChips(cid)
        notify(src, 'chips_returned', 'money', money(amount))
        dbg(('%s (%s) was paid back %s'):format(src, cid, money(amount)))
    else
        owed[cid] = amount
    end
end

-- ------------------------------------------------------------
-- what a player sees
-- ------------------------------------------------------------
local function codes(cards)
    local out = {}
    for i, c in ipairs(cards or {}) do out[i] = H.Code(c) end
    return out
end

local function liveCount(h)
    local n = 0
    for _, p in ipairs(h.order) do
        if not p.folded then n = n + 1 end
    end
    return n
end

local function ableCount(h)
    local n = 0
    for _, p in ipairs(h.order) do
        if not p.folded and not p.allIn then n = n + 1 end
    end
    return n
end

local function potOf(h)
    local n = 0
    for _, p in ipairs(h.order) do n = n + p.total - p.bet end
    return n
end

--- May this player raise: not acted yet, or a full raise came after his last action, and someone can still answer.
local function canRaise(h, p)
    if p.acted and p.seen >= h.raises then return false end
    for _, o in ipairs(h.order) do
        if o ~= p and not o.folded and not o.allIn then return true end
    end
    return false
end

local function kindOf(cards)
    local score, cat = H.Score(cards)
    return H.Kind(score, cat)
end

--- The table as `viewer` sees it.
local function stateFor(T, viewer)
    local h = T.hand
    local t = now()
    local s = {
        name = T.name, label = T.label, max = T.max, sb = T.sb, bb = T.bb, minBuy = T.minBuy, maxBuy = T.maxBuy,
        button = T.button, seats = {}, mySeat = viewer and viewer.seat or nil,
    }
    for i = 1, T.max do
        local p = T.seats[i]
        if p then
            local e = {
                seat = i, name = p.name, chips = p.chips, sitOut = p.sitOut or nil,
            }
            if h and p.inHand then
                e.inHand = true
                e.bet = p.bet
                e.folded = p.folded or nil
                e.allIn = p.allIn or nil
                e.last = p.last
                if p == viewer or (h.reveal and not p.folded) then
                    e.cards = codes(p.hole)
                    if #h.board >= 3 and not p.folded then
                        local all = { p.hole[1], p.hole[2] }
                        for _, c in ipairs(h.board) do all[#all + 1] = c end
                        e.kind = kindOf(all)
                    end
                end
            end
            s.seats[#s.seats + 1] = e
        end
    end
    if h then
        s.hand = {
            id = h.id, street = h.street, board = codes(h.board), pot = potOf(h), curBet = h.curBet,
            done = h.done or nil, results = h.results,
        }
        local tp = h.toAct and h.order[h.toAct]
        if tp and not h.done and not h.runout and h.deadline then
            s.hand.turn = { seat = tp.seat, left = math.max(0, h.deadline - t), total = (tonumber(Config.TurnSeconds) or 30) * 1000 }
            if tp == viewer then
                local toCall = h.curBet - tp.bet
                local maxTo = tp.bet + tp.chips
                local minTo = math.min(maxTo, h.curBet + h.minRaise)
                s.me = {
                    toCall = math.min(toCall, tp.chips), canCheck = toCall <= 0,
                    canRaise = canRaise(h, tp) and maxTo > h.curBet,
                    minTo = minTo, maxTo = maxTo, myBet = tp.bet, betting = h.curBet == 0,
                }
            end
        end
    else
        s.waiting = true
    end
    return s
end

local function push(T)
    for i = 1, T.max do
        local p = T.seats[i]
        if p then TriggerClientEvent('MULTIpoker:client:state', p.src, stateFor(T, p)) end
    end
end
MP.Push = push

-- ------------------------------------------------------------
-- the game
-- ------------------------------------------------------------
local endStreet, progress, winUncontested, showdown

local function commit(p, amount)
    amount = math.max(0, math.min(amount, p.chips))
    p.chips = p.chips - amount
    p.bet = p.bet + amount
    p.total = p.total + amount
    if p.chips == 0 then p.allIn = true end
    return amount
end

local function needsAction(h, p)
    return not p.folded and not p.allIn and (not p.acted or p.bet < h.curBet)
end

-- the only player who can still act, with nothing to call: nobody is left to bet against
local function lonely(h, p)
    return ableCount(h) <= 1 and p.bet >= h.curBet
end

local function nextToAct(h, from)
    local n = #h.order
    for k = 1, n do
        local i = (from + k - 1) % n + 1
        if needsAction(h, h.order[i]) then return i end
    end
    return nil
end

local function setTurn(T, i)
    local h = T.hand
    h.toAct = i
    h.deadline = now() + math.max(5, tonumber(Config.TurnSeconds) or 30) * 1000
end

local function deal(h, n)
    local out = {}
    for k = 1, n do out[k] = table.remove(h.deck) end
    return out
end

--- Gives back the part of this street's biggest bet that nobody matched.
local function returnUncalled(h)
    local top, second, topP = -1, -1, nil
    for _, p in ipairs(h.order) do
        if p.bet > top then
            second, top, topP = top, p.bet, p
        elseif p.bet > second then
            second = p.bet
        end
    end
    if topP and second >= 0 and top > second then
        local back = top - second
        topP.bet, topP.total, topP.chips = second, topP.total - back, topP.chips + back
        if topP.chips > 0 then topP.allIn = false end
    end
end

--- Takes the house rake from the pots (main pot first). → cents taken
local function takeRake(T, pots, total)
    local pct = tonumber(Config.Rake.Percent) or 0
    if pct <= 0 or total <= 0 then return 0 end
    if Config.Rake.NoFlopNoDrop and #T.hand.board < 3 then return 0 end
    local rake = math.floor(total * pct / 100)
    local cap = toCents(Config.Rake.Cap) or 0
    if cap > 0 then rake = math.min(rake, cap) end
    local left = rake
    for _, pot in ipairs(pots) do
        local take = math.min(left, pot.amount)
        pot.amount = pot.amount - take
        left = left - take
        if left <= 0 then break end
    end
    rake = rake - left
    if rake > 0 then
        local acc = Config.Rake.Account
        if type(acc) == 'string' and acc ~= '' then
            local ok, res = pcall(function() return exports.MULTIbank:AddAccountMoney(acc, rake / 100, 'poker rake ' .. T.name) end)
            if not ok or not res then warn(('rake %s could not be paid to account %s'):format(money(rake), acc)) end
        end
        dbg(('table %s: rake %s'):format(T.name, money(rake)))
    end
    return rake
end

local function finishHand(T)
    local h = T.hand
    if not h then return end
    for _, p in ipairs(h.order) do
        p.inHand, p.hole, p.bet, p.total, p.folded, p.allIn, p.acted, p.seen, p.last = false, nil, 0, 0, false, false, false, -1, nil
        if not p.left then
            saveChips(p.cid, T.name, p.chips)
            if p.chips <= 0 and not p.sitOut then
                p.sitOut, p.sitOutAt = true, os.time()
                notify(p.src, 'no_chips_left', 'info')
            end
        end
    end
    T.hand = nil
    T.nextStart = now() + Config.NextHandMs
    push(T)
end

local function endHand(T, results, holdMs)
    local h = T.hand
    h.done, h.results, h.toAct, h.deadline = true, results, nil, nil
    h.endAt = now() + holdMs
    -- stacks are final: write them now, so a crash during the pause loses nothing
    for _, p in ipairs(h.order) do
        if not p.left then saveChips(p.cid, T.name, p.chips) end
    end
    push(T)
    TriggerEvent('MULTIpoker:handEnded', T.name, h.id, results)
end

winUncontested = function(T)
    local h = T.hand
    returnUncalled(h)
    local winner
    for _, p in ipairs(h.order) do
        if not p.folded then winner = p end
    end
    local total = 0
    for _, p in ipairs(h.order) do total = total + p.total end
    local pots = { { amount = total } }
    takeRake(T, pots, total)
    local results = {}
    if winner then
        winner.chips = winner.chips + pots[1].amount
        results[1] = { seat = winner.seat, name = winner.name, amount = pots[1].amount }
        dbg(('table %s hand %d: %s wins %s uncontested'):format(T.name, h.id, winner.name, money(pots[1].amount)))
    end
    endHand(T, results, Config.WinMs)
end

showdown = function(T)
    local h = T.hand
    h.street, h.reveal = 'showdown', true
    local list = {}
    for i, p in ipairs(h.order) do list[i] = { id = i, total = p.total, folded = p.folded } end
    local pots, refund = H.BuildPots(list)
    if refund then
        local p = h.order[refund.id]
        p.chips, p.total = p.chips + refund.amount, p.total - refund.amount
    end
    local total = 0
    for _, pot in ipairs(pots) do total = total + pot.amount end
    takeRake(T, pots, total)

    local scores = {}
    for i, p in ipairs(h.order) do
        if not p.folded then
            local all = { p.hole[1], p.hole[2] }
            for _, c in ipairs(h.board) do all[#all + 1] = c end
            local score, cat = H.Score(all)
            scores[i] = { score = score, kind = H.Kind(score, cat) }
        end
    end
    local won = {}
    for _, pot in ipairs(pots) do
        local best, winners = -1, {}
        for _, i in ipairs(pot.eligible) do   -- eligible ids are order indexes: seat order from left of the button
            local sc = scores[i].score
            if sc > best then best, winners = sc, { i }
            elseif sc == best then winners[#winners + 1] = i end
        end
        for i, share in pairs(H.Split(pot.amount, winners)) do
            h.order[i].chips = h.order[i].chips + share
            won[i] = (won[i] or 0) + share
        end
    end
    local results = {}
    for i, p in ipairs(h.order) do
        if won[i] then
            results[#results + 1] = { seat = p.seat, name = p.name, amount = won[i], kind = scores[i].kind }
            dbg(('table %s hand %d: %s wins %s'):format(T.name, h.id, p.name, money(won[i])))
        end
    end
    endHand(T, results, Config.ShowdownMs)
end

endStreet = function(T)
    local h = T.hand
    returnUncalled(h)
    for _, p in ipairs(h.order) do
        p.bet, p.acted, p.seen = 0, false, -1
        if not p.folded and not p.allIn then p.last = nil end
    end
    h.curBet, h.minRaise, h.raises, h.toAct, h.deadline = 0, T.bb, 0, nil, nil
    if h.street == 'river' then return showdown(T) end
    table.remove(h.deck) -- burn
    if h.street == 'preflop' then
        h.street = 'flop'
        for _, c in ipairs(deal(h, 3)) do h.board[#h.board + 1] = c end
    elseif h.street == 'flop' then
        h.street = 'turn'
        h.board[#h.board + 1] = deal(h, 1)[1]
    else
        h.street = 'river'
        h.board[#h.board + 1] = deal(h, 1)[1]
    end
    if ableCount(h) < 2 then
        -- nobody can bet any more: show the cards and deal the rest
        h.runout, h.reveal = true, true
        h.nextAt = now() + Config.RunoutDelayMs
        push(T)
        return
    end
    setTurn(T, nextToAct(h, #h.order))
    push(T)
end

--- Moves the hand on after an action (acted = true) or after a player left out of turn.
progress = function(T, acted)
    local h = T.hand
    if not h or h.done then return end
    if liveCount(h) <= 1 then return winUncontested(T) end
    if h.runout then return push(T) end
    local cur = h.toAct
    local i
    if not acted and cur and needsAction(h, h.order[cur]) then
        i = cur
    else
        i = nextToAct(h, cur or #h.order)
    end
    if i and lonely(h, h.order[i]) then i = nil end
    if not i then return endStreet(T) end
    if acted or i ~= cur then setTurn(T, i) end
    push(T)
end

local function canPlay(p)
    return p ~= nil and not p.left and not p.sitOut and p.chips > 0
end

local function startHand(T)
    local count = 0
    for i = 1, T.max do
        if canPlay(T.seats[i]) then count = count + 1 end
    end
    if count < 2 then return false end
    -- the button moves to the next player who plays this hand
    local btn
    for k = 1, T.max do
        local i = (T.button + k - 1) % T.max + 1
        if canPlay(T.seats[i]) then
            btn = i
            break
        end
    end
    T.button = btn
    -- order[1] is the first seat left of the button, order[#order] the button
    local order = {}
    for k = 1, T.max do
        local i = (btn + k - 1) % T.max + 1
        local p = T.seats[i]
        if canPlay(p) then order[#order + 1] = p end
    end
    T.handNo = T.handNo + 1
    local h = {
        id = T.handNo, order = order, deck = H.Deck(), board = {}, street = 'preflop',
        curBet = 0, minRaise = T.bb, raises = 0,
    }
    T.hand = h
    for _, p in ipairs(order) do
        -- the stack before the blinds: a crash during the hand gives everyone this back
        saveChips(p.cid, T.name, p.chips)
        p.inHand, p.bet, p.total, p.folded, p.allIn, p.acted, p.seen, p.last = true, 0, 0, false, false, false, -1, nil
        p.hole = {}
    end
    for _ = 1, 2 do
        for _, p in ipairs(order) do p.hole[#p.hole + 1] = table.remove(h.deck) end
    end
    -- blinds: heads-up the button posts the small blind
    local n = #order
    local sbI, bbI
    if n == 2 then sbI, bbI = 2, 1 else sbI, bbI = 1, 2 end
    commit(order[sbI], T.sb)
    order[sbI].last = 'sb'
    commit(order[bbI], T.bb)
    order[bbI].last = 'bb'
    h.curBet = T.bb
    dbg(('table %s hand %d: %d players, button seat %d'):format(T.name, h.id, n, btn))
    TriggerEvent('MULTIpoker:handStarted', T.name, h.id)
    h.toAct = bbI
    progress(T, true)
    return true
end

--- A player's action. → true | false, err
local function doAction(src, action, amount)
    local p = MP.BySrc[src]
    if not p then return false, 'not_seated' end
    local T = p.table
    local h = T.hand
    if not h or h.done or h.runout or not h.toAct or h.order[h.toAct] ~= p then return false, 'not_your_turn' end
    local toCall = h.curBet - p.bet

    local function call()
        commit(p, toCall)
        p.last = p.allIn and 'allin' or 'call'
    end

    if action == 'fold' then
        p.folded, p.last = true, 'fold'
    elseif action == 'check' then
        if toCall > 0 then return false, 'cant_check' end
        p.last = 'check'
    elseif action == 'call' then
        if toCall <= 0 then p.last = 'check' else call() end
    elseif action == 'raise' or action == 'allin' then
        local maxTo = p.bet + p.chips
        local to = action == 'allin' and maxTo or toCents(amount)
        if not to then return false, 'bad_amount' end
        if to <= h.curBet or not canRaise(h, p) then
            -- all in for no more than the bet, or no raise allowed: it is a call
            if action ~= 'allin' then return false, to <= h.curBet and 'bad_amount' or 'cant_raise' end
            if toCall <= 0 then p.last = 'check' else call() end
        else
            if to > maxTo then return false, 'bad_amount' end
            if to < h.curBet + h.minRaise and to ~= maxTo then return false, 'raise_too_small' end
            local wasBet = h.curBet == 0
            local raiseBy = to - h.curBet
            commit(p, to - p.bet)
            if raiseBy >= h.minRaise then
                h.minRaise = raiseBy
                h.raises = h.raises + 1
            end
            h.curBet = to
            p.last = p.allIn and 'allin' or (wasBet and 'bet' or 'raise')
        end
    else
        return false, 'failed'
    end
    p.acted, p.seen, p.timeouts = true, h.raises, 0
    progress(T, true)
    return true
end

local function timeout(T)
    local h = T.hand
    local p = h.order[h.toAct]
    if h.curBet - p.bet <= 0 then p.last = 'check' else p.folded, p.last = true, 'fold' end
    p.acted, p.seen = true, h.raises
    p.timeouts = (p.timeouts or 0) + 1
    if p.timeouts >= (tonumber(Config.TimeoutsToSitOut) or 2) and not p.sitOut then
        p.sitOut, p.sitOutAt = true, os.time()
        notify(p.src, 'sat_out_timeouts', 'info')
    end
    progress(T, true)
end

-- ------------------------------------------------------------
-- sitting down, adding chips, leaving
-- ------------------------------------------------------------
--- Stands a player up: folds his hand, frees the seat and cashes out his chips.
--- reason: 'leave', 'far', 'dead', 'sitout', 'drop' (gone: the chips are kept for his next login), 'stop'
local function standUp(p, reason)
    if not p or p.left then return end
    local T = p.table
    local h = T.hand
    p.left = true
    if T.seats[p.seat] == p then T.seats[p.seat] = nil end
    MP.BySrc[p.src], MP.ByCid[p.cid] = nil, nil
    farCount[p.src] = nil
    if h and p.inHand and not p.folded and not h.done then
        p.folded, p.last = true, 'fold'
        if h.toAct and h.order[h.toAct] == p then progress(T, true) else progress(T, false) end
    end
    local amount = p.chips
    p.chips = 0
    local P = reason ~= 'drop' and RSGCore.Functions.GetPlayer(p.src) or nil
    if amount <= 0 then
        deleteChips(p.cid)
    elseif P and P.PlayerData.citizenid == p.cid and P.Functions.AddMoney(Config.Currency, amount / 100, 'poker cash-out ' .. T.name) then
        deleteChips(p.cid)
        notify(p.src, 'cashed_out', 'money', money(amount))
    else
        owed[p.cid] = (owed[p.cid] or 0) + amount
        saveChips(p.cid, T.name, owed[p.cid])
    end
    dbg(('%s left table %s (%s) with %s'):format(p.name, T.name, reason, money(amount)))
    if reason ~= 'drop' then
        TriggerClientEvent('MULTIpoker:client:unseat', p.src, reason)
        if reason == 'far' then notify(p.src, 'left_far', 'info')
        elseif reason == 'dead' then notify(p.src, 'left_dead', 'error')
        elseif reason == 'sitout' then notify(p.src, 'left_sitout', 'info') end
    end
    TriggerEvent('MULTIpoker:left', p.src, T.name, amount, reason)
    push(T)
end
MP.StandUp = standUp

local function freeSeats(T)
    local out = {}
    for i = 1, T.max do
        if not T.seats[i] then out[#out + 1] = i end
    end
    return out
end

local function doSit(src, name, seat, amount)
    if not MP.ready then return false, 'not_ready' end
    local T = MP.Tables[name or '']
    if not T then return false, 'no_table' end
    local P = RSGCore.Functions.GetPlayer(src)
    if not P then return false, 'no_player' end
    local cid = P.PlayerData.citizenid
    if MP.BySrc[src] or MP.ByCid[cid] then return false, 'seated' end
    if isDead(P) then return false, 'dead' end
    if not nearTable(src, T) then return false, 'too_far' end
    payOwed(src, cid)
    amount = toCents(amount)
    if not amount or amount < T.minBuy or amount > T.maxBuy then return false, 'bad_amount' end
    seat = tonumber(seat)
    seat = seat and math.tointeger(seat)
    if not seat or seat < 1 or seat > T.max or T.seats[seat] then seat = freeSeats(T)[1] end
    if not seat then return false, 'table_full' end
    local have = tonumber(P.Functions.GetMoney(Config.Currency)) or 0
    if have + 0.001 < amount / 100 or not P.Functions.RemoveMoney(Config.Currency, amount / 100, 'poker buy-in ' .. T.name) then
        return false, 'no_money'
    end
    -- taking the cash may wait on the inventory: look again that the seat is still free
    if T.seats[seat] then seat = freeSeats(T)[1] end
    if not seat or MP.ByCid[cid] or MP.BySrc[src] then
        P.Functions.AddMoney(Config.Currency, amount / 100, 'poker buy-in back ' .. T.name)
        return false, seat and 'seated' or 'table_full'
    end
    local p = {
        src = src, cid = cid, name = charName(P), table = T, seat = seat, chips = amount,
        sitOut = false, timeouts = 0, inHand = false, bet = 0, total = 0, seen = -1,
    }
    T.seats[seat] = p
    MP.BySrc[src], MP.ByCid[cid] = p, p
    saveChips(cid, T.name, amount)
    if not T.hand then T.nextStart = math.max(T.nextStart or 0, now() + 3000) end
    dbg(('%s sat at %s seat %d with %s'):format(p.name, T.name, seat, money(amount)))
    TriggerClientEvent('MULTIpoker:client:seated', src, T.name, seat)
    notify(src, 'seated', 'success', money(amount))
    TriggerEvent('MULTIpoker:seated', src, T.name, seat, amount)
    push(T)
    return true
end

local function doAddChips(src, amount)
    local p = MP.BySrc[src]
    if not p then return false, 'not_seated' end
    local T = p.table
    if T.hand and p.inHand and not T.hand.done then return false, 'in_hand' end
    amount = toCents(amount)
    if not amount or amount < 1 then return false, 'bad_amount' end
    if p.chips + amount > T.maxBuy then return false, 'too_many' end
    local P = RSGCore.Functions.GetPlayer(src)
    if not P then return false, 'no_player' end
    if not nearTable(src, T) then return false, 'too_far' end
    local have = tonumber(P.Functions.GetMoney(Config.Currency)) or 0
    if have + 0.001 < amount / 100 or not P.Functions.RemoveMoney(Config.Currency, amount / 100, 'poker chips ' .. T.name) then
        return false, 'no_money'
    end
    -- taking the cash may wait on the inventory: the player may have left or a hand started meanwhile
    if p.left then
        P.Functions.AddMoney(Config.Currency, amount / 100, 'poker chips back ' .. T.name)
        return false, 'not_seated'
    end
    local wasEmpty = p.chips <= 0
    p.chips = p.chips + amount
    local running = T.hand and p.inHand and not T.hand.done
    saveChips(p.cid, T.name, running and p.chips + p.total or p.chips)
    if wasEmpty then p.sitOut, p.sitOutAt, p.timeouts = false, nil, 0 end
    notify(src, 'added_chips', 'success', money(amount))
    push(T)
    return true
end

local function doSitOut(src, out)
    local p = MP.BySrc[src]
    if not p then return false, 'not_seated' end
    out = out == true
    if not out and p.chips <= 0 then return false, 'no_chips' end
    p.sitOut, p.sitOutAt, p.timeouts = out, out and os.time() or nil, 0
    push(p.table)
    return true
end

local function locked(src, fn, ...)
    if busy[src] then return false, 'busy' end
    busy[src] = true
    local ok, a, b = pcall(fn, src, ...)
    busy[src] = nil
    if not ok then
        print(('^1[MULTIpoker] %s^7'):format(tostring(a)))
        return false, 'failed'
    end
    return a, b
end

--- Seats a player at a table with `amount` dollars of chips. → true | false, err
function MP.Sit(src, name, seat, amount) return locked(tonumber(src), doSit, name, seat, amount) end
--- A seated player's action: 'fold', 'check', 'call', 'raise' (amount = dollars to raise to), 'allin'. → true | false, err
function MP.Action(src, action, amount) return locked(tonumber(src), doAction, action, amount) end
--- Stands a seated player up and cashes out his chips. → true | false
function MP.Leave(src)
    local p = MP.BySrc[tonumber(src) or -1]
    if not p then return false end
    standUp(p, 'leave')
    return true
end

-- ------------------------------------------------------------
-- client requests
-- ------------------------------------------------------------
local function answer(src, ok, err)
    if not ok and err then notify(src, 'err_' .. tostring(err), 'error') end
    return { ok = ok == true, err = err }
end

lib.callback.register('MULTIpoker:info', function(src, name)
    if type(name) ~= 'string' or rateLimited(src) then return { ok = false, err = 'busy' } end
    local T = MP.Tables[name]
    if not T then return answer(src, false, 'no_table') end
    local P = RSGCore.Functions.GetPlayer(src)
    if not P then return answer(src, false, 'no_player') end
    if MP.BySrc[src] then return answer(src, false, 'seated') end
    if not nearTable(src, T) then return answer(src, false, 'too_far') end
    local free = freeSeats(T)
    if #free == 0 then return answer(src, false, 'table_full') end
    return {
        ok = true, name = T.name, label = T.label, sb = T.sb, bb = T.bb, minBuy = T.minBuy, maxBuy = T.maxBuy,
        max = T.max, free = free, cash = toCents(P.Functions.GetMoney(Config.Currency)) or 0,
    }
end)

lib.callback.register('MULTIpoker:sit', function(src, name, seat, amount)
    if rateLimited(src) then return { ok = false, err = 'busy' } end
    return answer(src, MP.Sit(src, name, seat, amount))
end)

lib.callback.register('MULTIpoker:action', function(src, action, amount)
    if rateLimited(src) then return { ok = false, err = 'busy' } end
    if type(action) ~= 'string' then return { ok = false, err = 'failed' } end
    return answer(src, MP.Action(src, action, amount))
end)

lib.callback.register('MULTIpoker:addChips', function(src, amount)
    if rateLimited(src) then return { ok = false, err = 'busy' } end
    return answer(src, locked(src, doAddChips, amount))
end)

lib.callback.register('MULTIpoker:sitOut', function(src, out)
    if rateLimited(src) then return { ok = false, err = 'busy' } end
    return answer(src, locked(src, doSitOut, out))
end)

lib.callback.register('MULTIpoker:leave', function(src)
    if rateLimited(src) then return { ok = false, err = 'busy' } end
    return { ok = MP.Leave(src) }
end)

-- the client saw its ped die while seated (it can only hurt its own seat by sending this)
RegisterNetEvent('MULTIpoker:server:died', function()
    local src = source
    local p = MP.BySrc[src]
    if p then standUp(p, 'dead') end
end)

-- the client asks for a fresh state (screen opened again)
RegisterNetEvent('MULTIpoker:server:refresh', function()
    local src = source
    local p = MP.BySrc[src]
    if p and not rateLimited(src) then TriggerClientEvent('MULTIpoker:client:state', src, stateFor(p.table, p)) end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local p = MP.BySrc[src]
    if p then standUp(p, 'drop') end
    busy[src], calls[src], farCount[src] = nil, nil, nil
end)

-- back to the character screen: the character is gone from the table, its chips wait for its next load
AddEventHandler('RSGCore:Server:OnPlayerUnload', function(src)
    local p = MP.BySrc[tonumber(src) or -1]
    if p then standUp(p, 'drop') end
end)

AddEventHandler('RSGCore:Server:PlayerLoaded', function(P)
    if not P or not P.PlayerData then return end
    local src, cid = P.PlayerData.source, P.PlayerData.citizenid
    if not owed[cid] then return end
    CreateThread(function()
        Wait(Config.PayoutDelayMs)
        payOwed(src, cid)
    end)
end)

-- ------------------------------------------------------------
-- start-up and timers
-- ------------------------------------------------------------
local function buildTables()
    local n = 0
    for _, d in ipairs(Config.Tables or {}) do
        if d.enabled ~= false then
            if type(d.name) ~= 'string' or d.name == '' or #d.name > 50 or not d.coords then
                warn(('table %s: needs a name and coords, skipped'):format(tostring(d.name)))
            elseif MP.Tables[d.name] then
                warn(('table %s: the name is used twice, skipped'):format(d.name))
            else
                local sb = toCents(d.smallBlind or Config.Stakes.SmallBlind) or 25
                local bb = toCents(d.bigBlind or Config.Stakes.BigBlind) or 50
                sb = math.max(1, sb)
                bb = math.max(sb, bb)
                local minBuy = math.max(bb, toCents(d.minBuyIn or Config.Stakes.MinBuyIn) or bb * 20)
                local maxBuy = math.max(minBuy, toCents(d.maxBuyIn or Config.Stakes.MaxBuyIn) or minBuy)
                MP.Tables[d.name] = {
                    name = d.name, label = d.label or d.name,
                    coords = vector3(d.coords.x, d.coords.y, d.coords.z),
                    distance = tonumber(d.distance) or Config.MaxUseDistance,
                    max = MPSeats.Max(d), sb = sb, bb = bb, minBuy = minBuy, maxBuy = maxBuy,
                    seats = {}, button = 0, handNo = 0, hand = nil, nextStart = 0,
                }
                n = n + 1
            end
        end
    end
    return n
end

CreateThread(function()
    -- a fresh seed mixed with the one Lua started with (shuffles must not repeat after a restart)
    math.randomseed(math.random(1, 2 ^ 31) ~ os.time(), math.random(1, 2 ^ 31) ~ math.floor(os.clock() * 1000000))
    loadDb()
    local n = buildTables()
    local t = 0
    while not (GetResourceState('MULTIinventory') == 'started' and exports.MULTIinventory:IsReady()) do
        Wait(250)
        t = t + 1
        if t == 120 then warn('waiting for MULTIinventory (ensure MULTIinventory before MULTIpoker)') end
    end
    MP.ready = true
    print(('[MULTIpoker] %d tables ready'):format(n))
    TriggerEvent('MULTIpoker:ready')
    -- characters already in the game get chips back that a crash or restart left at a table
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local P = src and RSGCore.Functions.GetPlayer(src)
        if P and owed[P.PlayerData.citizenid] then payOwed(src, P.PlayerData.citizenid) end
    end
end)

-- an error in a running hand: every player gets back what he put in (unless the pots were
-- already paid), the hand is dropped
local function voidHand(T)
    local h = T.hand
    T.hand = nil
    if not h then return end
    for _, p in ipairs(h.order) do
        if not p.left and not h.done then p.chips = p.chips + (p.total or 0) end
        p.inHand, p.hole, p.bet, p.total, p.folded, p.allIn, p.acted, p.seen, p.last = false, nil, 0, 0, false, false, false, -1, nil
        if not p.left then saveChips(p.cid, T.name, p.chips) end
    end
    push(T)
end

-- the game clock: hands start, turns run out, all-in boards are dealt, results clear
CreateThread(function()
    while true do
        Wait(200)
        if MP.ready then
            local t = now()
            for _, T in pairs(MP.Tables) do
                local ok, err = pcall(function()
                    local h = T.hand
                    if h then
                        if h.done then
                            if t >= h.endAt then finishHand(T) end
                        elseif h.runout then
                            if t >= h.nextAt then endStreet(T) end
                        elseif h.toAct and h.deadline and t >= h.deadline then
                            timeout(T)
                        end
                    elseif t >= T.nextStart then
                        if not startHand(T) then T.nextStart = t + 1000 end
                    end
                end)
                if not ok then
                    print(('^1[MULTIpoker] table %s: %s^7'):format(T.name, tostring(err)))
                    pcall(voidHand, T)
                    T.nextStart = t + 5000
                end
            end
        end
    end
end)

-- seated players: still at the table, alive, not sitting out for too long
CreateThread(function()
    while true do
        Wait(math.max(250, tonumber(Config.CheckIntervalMs) or 1000))
        local list = {}
        for _, p in pairs(MP.BySrc) do list[#list + 1] = p end
        for _, p in ipairs(list) do
            if not p.left then
                local P = RSGCore.Functions.GetPlayer(p.src)
                local T = p.table
                if not P then
                    standUp(p, 'drop')
                elseif isDead(P) then
                    standUp(p, 'dead')
                elseif not nearTable(p.src, T) then
                    -- two checks in a row, so one bad position read does not stand a player up
                    farCount[p.src] = (farCount[p.src] or 0) + 1
                    if farCount[p.src] >= 2 then standUp(p, 'far') end
                else
                    farCount[p.src] = nil
                    local mins = tonumber(Config.SitOutMinutes) or 0
                    local busyInHand = T.hand and p.inHand and not T.hand.done
                    if mins > 0 and p.sitOut and p.sitOutAt and not busyInHand and os.time() - p.sitOutAt >= mins * 60 then
                        standUp(p, 'sitout')
                    end
                end
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    -- the database keeps every stack (the one at the start of a running hand):
    -- it is paid back as cash when MULTIpoker starts again or the character next loads
    for src in pairs(MP.BySrc) do TriggerClientEvent('MULTIpoker:client:unseat', src, 'stop') end
end)

-- ------------------------------------------------------------
-- exports
-- ------------------------------------------------------------
exports('IsReady', function() return MP.ready end)
exports('Sit', MP.Sit)
exports('Leave', MP.Leave)
exports('Action', MP.Action)
exports('IsSeated', function(src) return MP.BySrc[tonumber(src) or -1] ~= nil end)
exports('GetTables', function()
    local out = {}
    for name, T in pairs(MP.Tables) do
        local players = 0
        for i = 1, T.max do
            if T.seats[i] then players = players + 1 end
        end
        out[#out + 1] = {
            name = name, label = T.label, coords = T.coords, max = T.max, players = players,
            smallBlind = T.sb / 100, bigBlind = T.bb / 100, minBuyIn = T.minBuy / 100, maxBuyIn = T.maxBuy / 100,
            playing = T.hand ~= nil,
        }
    end
    return out
end)
exports('GetPlayerTable', function(src)
    local p = MP.BySrc[tonumber(src) or -1]
    if not p then return nil end
    return { table = p.table.name, seat = p.seat, chips = p.chips / 100, sitOut = p.sitOut == true }
end)
