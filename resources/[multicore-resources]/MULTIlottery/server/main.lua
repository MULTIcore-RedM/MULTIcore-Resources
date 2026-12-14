-- ============================================================
-- MULTIlottery :: server
-- Tickets, timed draws, the jackpot, rollover, winnings to claim, admin commands, Discord.
-- Based on phils-lottery by Phil (from Markus Mueller's VORP lottery). Part of MULTIcore (GPL v3).
-- ============================================================

local RSGCore = exports['rsg-core']:GetCoreObject()

local T = Config.Tables or {}
local StateTable = '`' .. (T.State or 'multilottery_state') .. '`'
local TicketTable = '`' .. (T.Tickets or 'multilottery_tickets') .. '`'
local WinTable = '`' .. (T.Winnings or 'multilottery_winnings') .. '`'
local HistoryTable = '`' .. (T.History or 'multilottery_history') .. '`'

local Ready = false
local IsDrawing = false
local PendingBuys = 0
local SoonAnnounced = false

local State = { jackpot = 0, round = 1, nextDraw = 0 }
local Counts = {}       -- [citizenid] = tickets this round
local TotalTickets = 0
local History = {}      -- recent winners, newest first

local BuyBusy = {}      -- [source] = true while a purchase runs
local ClaimBusy = {}    -- [citizenid] = true while a claim runs

-- ------------------------------------------------------------
-- helpers
-- ------------------------------------------------------------
local function Debug(message)
    if Config.Debug then print('[MULTIlottery] ' .. message) end
end

local function IsAdmin(src)
    if src == 0 then return true end
    return IsPlayerAceAllowed(src, Config.AdminAce or 'multilottery.admin')
        or IsPlayerAceAllowed(src, 'admin')
end

local function Notify(src, kind, title, message, duration)
    TriggerClientEvent('ox_lib:notify', src, {
        title = title or _L('n_title'),
        description = message,
        type = kind or 'inform',
        duration = duration or 6000,
    })
end

local function Price()
    return math.max(0, math.floor(tonumber(Config.Rules.TicketPrice) or 0))
end

local function MaxTickets()
    return math.max(0, math.floor(tonumber(Config.Rules.MaxTicketsPerPlayer) or 0))
end

local function StartingJackpot()
    return math.max(0, math.floor(tonumber(Config.Rules.StartingJackpot) or 0))
end

local function IntervalSeconds(minutes)
    return math.max(1, math.floor((tonumber(minutes) or 60) * 60))
end

local function SecondsLeft()
    return math.max(0, State.nextDraw - os.time())
end

local function FormatTime(seconds)
    local minutes = math.floor((seconds or 0) / 60)
    if minutes < 1 then return _L('time_less_minute') end
    if minutes == 1 then return _L('time_minute') end
    if minutes >= 60 then return _L('time_hours', math.floor(minutes / 60), minutes % 60) end
    return _L('time_minutes', minutes)
end

local function PlayerCount()
    local n = 0
    for _ in pairs(Counts) do n = n + 1 end
    return n
end

local function CharName(Player, src)
    local c = Player and Player.PlayerData and Player.PlayerData.charinfo or {}
    local name = (tostring(c.firstname or '') .. ' ' .. tostring(c.lastname or '')):gsub('^%s+', ''):gsub('%s+$', '')
    if name == '' then name = GetPlayerName(src) or '?' end
    return name:sub(1, 100)
end

local function OnlineSource(citizenid)
    local Player = RSGCore.Functions.GetPlayerByCitizenId(citizenid)
    return Player and Player.PlayerData and Player.PlayerData.source or nil
end

local function GetWinnings(citizenid)
    local amount = MySQL.scalar.await(('SELECT `amount` FROM %s WHERE `citizenid` = ?'):format(WinTable), { citizenid })
    return tonumber(amount) or 0
end

local function AddWinnings(citizenid, amount)
    return MySQL.update.await(('INSERT INTO %s (`citizenid`, `amount`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `amount` = `amount` + ?'):format(WinTable),
        { citizenid, amount, amount })
end

-- ------------------------------------------------------------
-- Discord (URL only from the server convar, never from config.lua)
-- ------------------------------------------------------------
local function SendWebhook(title, description, fields, color)
    local url = GetConvar('multilottery_webhook', '')
    if url == '' then return end
    local hook = Config.Webhook or {}
    local embed = {
        title = title,
        description = description,
        color = color or hook.Color or 3066993,
        fields = fields or {},
        timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
        footer = { text = hook.Footer or 'MULTIlottery' },
    }
    if hook.Logo and hook.Logo ~= '' then embed.thumbnail = { url = hook.Logo } end
    PerformHttpRequest(url, function(status)
        Debug('webhook sent, status ' .. tostring(status))
    end, 'POST', json.encode({ username = hook.Name or 'MULTIlottery', embeds = { embed } }), { ['Content-Type'] = 'application/json' })
end

-- ------------------------------------------------------------
-- database
-- ------------------------------------------------------------
local function CreateTables()
    MySQL.update.await(([[
        CREATE TABLE IF NOT EXISTS %s (
            `id` tinyint unsigned NOT NULL,
            `jackpot` int unsigned NOT NULL DEFAULT 0,
            `round` int unsigned NOT NULL DEFAULT 1,
            `next_draw` int unsigned NOT NULL DEFAULT 0,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]]):format(StateTable))
    MySQL.update.await(([[
        CREATE TABLE IF NOT EXISTS %s (
            `id` int unsigned NOT NULL AUTO_INCREMENT,
            `round` int unsigned NOT NULL,
            `citizenid` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL DEFAULT '',
            `bought_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            KEY `multilottery_tickets_round` (`round`, `citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]]):format(TicketTable))
    MySQL.update.await(([[
        CREATE TABLE IF NOT EXISTS %s (
            `citizenid` varchar(50) NOT NULL,
            `amount` int unsigned NOT NULL DEFAULT 0,
            `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]]):format(WinTable))
    MySQL.update.await(([[
        CREATE TABLE IF NOT EXISTS %s (
            `id` int unsigned NOT NULL AUTO_INCREMENT,
            `round` int unsigned NOT NULL,
            `name` varchar(100) NOT NULL DEFAULT '',
            `amount` int unsigned NOT NULL DEFAULT 0,
            `tickets` int unsigned NOT NULL DEFAULT 0,
            `players` int unsigned NOT NULL DEFAULT 0,
            `drawn_at` datetime NOT NULL,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]]):format(HistoryTable))
end

local function SaveState()
    MySQL.update.await(('UPDATE %s SET `jackpot` = ?, `round` = ?, `next_draw` = ? WHERE `id` = 1'):format(StateTable),
        { State.jackpot, State.round, State.nextDraw })
end

local function LoadHistory()
    local rows = MySQL.query.await(('SELECT `name`, `amount`, `drawn_at` FROM %s ORDER BY `id` DESC LIMIT ?'):format(HistoryTable),
        { math.max(1, tonumber(Config.HistorySize) or 10) })
    History = {}
    for _, row in ipairs(rows or {}) do
        local date = row.drawn_at
        if type(date) == 'number' then date = os.date('%Y-%m-%d %H:%M', math.floor(date / 1000)) end
        History[#History + 1] = { name = row.name, amount = tonumber(row.amount) or 0, date = tostring(date or ''):sub(1, 16) }
    end
end

local function LoadCounts()
    Counts, TotalTickets = {}, 0
    local rows = MySQL.query.await(('SELECT `citizenid`, COUNT(*) AS `n` FROM %s WHERE `round` = ? GROUP BY `citizenid`'):format(TicketTable), { State.round })
    for _, row in ipairs(rows or {}) do
        local n = tonumber(row.n) or 0
        Counts[row.citizenid] = n
        TotalTickets = TotalTickets + n
    end
end

local function LoadState()
    MySQL.insert.await(('INSERT IGNORE INTO %s (`id`, `jackpot`, `round`, `next_draw`) VALUES (1, ?, 1, ?)'):format(StateTable),
        { StartingJackpot(), os.time() + IntervalSeconds(Config.Timer.DrawInterval) })
    local row = MySQL.single.await(('SELECT * FROM %s WHERE `id` = 1'):format(StateTable))
    State.jackpot = tonumber(row and row.jackpot) or StartingJackpot()
    State.round = tonumber(row and row.round) or 1
    State.nextDraw = tonumber(row and row.next_draw) or 0
    if State.nextDraw <= 0 then
        State.nextDraw = os.time() + IntervalSeconds(Config.Timer.DrawInterval)
        SaveState()
    end
    LoadCounts()
    LoadHistory()
end

-- ------------------------------------------------------------
-- status for the menu
-- ------------------------------------------------------------
local function Status(src)
    local status = {
        jackpot = State.jackpot,
        round = State.round,
        timeLeft = SecondsLeft(),
        drawing = IsDrawing,
        totalPlayers = PlayerCount(),
        totalTickets = TotalTickets,
        yourTickets = 0,
        winnings = 0,
        price = Price(),
        maxTickets = MaxTickets(),
        history = History,
    }
    if src then
        local Player = RSGCore.Functions.GetPlayer(src)
        local cid = Player and Player.PlayerData and Player.PlayerData.citizenid
        if cid then
            status.yourTickets = Counts[cid] or 0
            local ok, amount = pcall(GetWinnings, cid)
            status.winnings = ok and amount or 0
        end
    end
    return status
end

local function PushStatus(src)
    TriggerClientEvent('MULTIlottery:client:status', src, Status(src))
end

lib.callback.register('MULTIlottery:server:status', function(src)
    if not Ready then return nil end
    return Status(src)
end)

-- ------------------------------------------------------------
-- rounds and the draw
-- ------------------------------------------------------------
local function NewRound(jackpot)
    State.round = State.round + 1
    State.jackpot = jackpot
    State.nextDraw = os.time() + IntervalSeconds(Config.Timer.DrawInterval)
    Counts, TotalTickets = {}, 0
    SoonAnnounced = false
    SaveState()
    MySQL.update.await(('DELETE FROM %s WHERE `round` < ?'):format(TicketTable), { State.round })
end

local function AnnounceAll(kind, title, message)
    Notify(-1, kind, title, message, 9000)
end

-- let purchases that already took the money finish first
local function WaitForBuys()
    local waited = 0
    while PendingBuys > 0 and waited < 10000 do
        Wait(100)
        waited = waited + 100
    end
end

local function Draw()
    if IsDrawing or not Ready then return false end
    IsDrawing = true
    WaitForBuys()

    local ok, err = pcall(function()
        local rows = MySQL.query.await(('SELECT `citizenid`, `name` FROM %s WHERE `round` = ?'):format(TicketTable), { State.round }) or {}
        local players = {}
        local playerCount = 0
        for _, row in ipairs(rows) do
            if not players[row.citizenid] then
                players[row.citizenid] = true
                playerCount = playerCount + 1
            end
        end
        local totalTickets = #rows
        Debug(('draw round %d: %d players, %d tickets, jackpot %d'):format(State.round, playerCount, totalTickets, State.jackpot))

        -- nobody bought a ticket
        if totalTickets == 0 then
            local keep = Config.Rules.RolloverOnNoWinner ~= false
            local jackpot = keep and State.jackpot or StartingJackpot()
            if Config.Announce.NoWinner then
                AnnounceAll('inform', _L('n_title'), keep and _L('n_no_winner', jackpot) or _L('n_no_winner_reset'))
            end
            if Config.Webhook.NoWinner then
                SendWebhook(_L('w_no_winner_title'), keep and _L('n_no_winner', jackpot) or _L('n_no_winner_reset'), {
                    { name = _L('w_players'), value = '0', inline = true },
                    { name = keep and _L('w_rolls_over') or _L('w_new_jackpot'), value = '$' .. jackpot, inline = true },
                }, 15158332)
            end
            NewRound(jackpot)
            return
        end

        -- too few players: try again later, tickets stay in the round
        local minimum = tonumber(Config.Rules.MinimumPlayers) or 1
        if playerCount < minimum then
            local retry = IntervalSeconds(Config.Timer.RetryInterval)
            State.nextDraw = os.time() + retry
            SoonAnnounced = false
            SaveState()
            local message = _L('n_not_enough_players', minimum - playerCount, FormatTime(retry))
            if Config.Announce.NoWinner then AnnounceAll('inform', _L('n_title'), message) end
            if Config.Webhook.NoWinner then
                SendWebhook(_L('w_no_winner_title'), message, {
                    { name = _L('w_players'), value = tostring(playerCount), inline = true },
                    { name = _L('w_rolls_over'), value = '$' .. State.jackpot, inline = true },
                }, 15158332)
            end
            return
        end

        -- pick one ticket at random
        local winner = rows[math.random(1, totalTickets)]
        local prize = State.jackpot
        local tax = 0
        if Config.Rules.TaxEnabled then
            tax = math.floor(prize * ((tonumber(Config.Rules.TaxPercent) or 0) / 100))
            prize = math.max(0, prize - tax)
        end

        if prize > 0 then AddWinnings(winner.citizenid, prize) end
        MySQL.insert.await(('INSERT INTO %s (`round`, `name`, `amount`, `tickets`, `players`, `drawn_at`) VALUES (?, ?, ?, ?, ?, ?)'):format(HistoryTable),
            { State.round, winner.name, prize, totalTickets, playerCount, os.date('%Y-%m-%d %H:%M:%S') })
        local keepRows = math.max(1, tonumber(Config.HistorySize) or 10)
        local cut = MySQL.scalar.await(('SELECT `id` FROM %s ORDER BY `id` DESC LIMIT ?, 1'):format(HistoryTable), { keepRows })
        if cut then MySQL.update.await(('DELETE FROM %s WHERE `id` <= ?'):format(HistoryTable), { cut }) end
        Debug(('winner %s (%s) prize %d tax %d'):format(winner.name, winner.citizenid, prize, tax))

        if Config.Announce.Winner then
            AnnounceAll('success', _L('n_winner_title'), _L('n_winner', winner.name, prize))
        end
        local winnerSrc = OnlineSource(winner.citizenid)
        if winnerSrc then Notify(winnerSrc, 'success', _L('n_winner_title'), _L('n_you_won', prize), 12000) end

        if Config.Webhook.Winners then
            local fields = {
                { name = _L('w_prize'), value = '$' .. prize, inline = true },
                { name = _L('w_players'), value = tostring(playerCount), inline = true },
                { name = _L('w_tickets'), value = tostring(totalTickets), inline = true },
            }
            if tax > 0 then fields[#fields + 1] = { name = _L('w_tax'), value = '$' .. tax, inline = true } end
            SendWebhook(_L('w_winner_title'), _L('w_winner_desc', winner.name), fields, 3066993)
        end

        -- other scripts (a newspaper, for example) can listen to this
        TriggerEvent('MULTIlottery:server:winner', winner.name, prize, totalTickets, playerCount)

        NewRound(StartingJackpot())
        LoadHistory()
    end)

    IsDrawing = false
    if not ok then
        print(('[MULTIlottery] the draw failed: %s'):format(tostring(err)))
        return false
    end
    return true
end

-- ------------------------------------------------------------
-- start up and the timer
-- ------------------------------------------------------------
MySQL.ready(function()
    CreateThread(function()
        local ok, err = pcall(function()
            CreateTables()
            LoadState()
        end)
        if not ok then
            print(('[MULTIlottery] could not set up the database: %s'):format(tostring(err)))
            return
        end
        Ready = true
        Debug(('ready: round %d, jackpot %d, next draw in %ds, %d tickets'):format(State.round, State.jackpot, SecondsLeft(), TotalTickets))
    end)
end)

CreateThread(function()
    while true do
        Wait(1000)
        if Ready and not IsDrawing then
            local left = SecondsLeft()
            if left <= 0 then
                Draw()
            elseif left <= 60 and not SoonAnnounced then
                SoonAnnounced = true
                if Config.Announce.DrawingSoon then
                    for cid in pairs(Counts) do
                        local src = OnlineSource(cid)
                        if src then Notify(src, 'inform', _L('n_title'), _L('n_drawing_soon')) end
                    end
                end
            end
        end
    end
end)

-- ------------------------------------------------------------
-- buying a ticket
-- ------------------------------------------------------------
RegisterNetEvent('MULTIlottery:server:buyTicket', function()
    local src = source
    if not Ready then return Notify(src, 'error', _L('n_title'), _L('a_not_ready')) end
    if IsDrawing then return Notify(src, 'error', _L('n_title'), _L('n_drawing')) end
    if BuyBusy[src] then return end

    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    local cid = Player.PlayerData.citizenid
    local name = CharName(Player, src)
    local price = Price()
    local max = MaxTickets()

    if max > 0 and (Counts[cid] or 0) >= max then
        return Notify(src, 'error', _L('n_title'), _L('n_max_tickets', max))
    end
    if (tonumber(Player.Functions.GetMoney('cash')) or 0) < price then
        return Notify(src, 'error', _L('n_title'), _L('n_no_money', price))
    end

    BuyBusy[src] = true
    PendingBuys = PendingBuys + 1
    local round = State.round

    -- money first, then the ticket
    local paid = price <= 0 or Player.Functions.RemoveMoney('cash', price, 'lottery-ticket')
    if not paid then
        PendingBuys = PendingBuys - 1
        BuyBusy[src] = nil
        return Notify(src, 'error', _L('n_title'), _L('n_no_money', price))
    end

    local ok, insertId = pcall(MySQL.insert.await,
        ('INSERT INTO %s (`round`, `citizenid`, `name`) VALUES (?, ?, ?)'):format(TicketTable), { round, cid, name })
    if not ok or not insertId then
        if price > 0 then Player.Functions.AddMoney('cash', price, 'lottery-ticket-refund') end
        PendingBuys = PendingBuys - 1
        BuyBusy[src] = nil
        print(('[MULTIlottery] could not save a ticket for %s: %s'):format(cid, tostring(insertId)))
        return Notify(src, 'error', _L('n_title'), _L('n_failed'))
    end

    Counts[cid] = (Counts[cid] or 0) + 1
    TotalTickets = TotalTickets + 1
    if Config.Rules.JackpotGrowth and price > 0 then
        State.jackpot = State.jackpot + price
        pcall(MySQL.update.await, ('UPDATE %s SET `jackpot` = `jackpot` + ? WHERE `id` = 1'):format(StateTable), { price })
    end
    PendingBuys = PendingBuys - 1
    BuyBusy[src] = nil

    Debug(('ticket bought by %s (%s), now %d'):format(name, cid, Counts[cid]))
    TriggerClientEvent('MULTIlottery:client:ticketBought', src, {
        ticketCount = Counts[cid],
        ticketPrice = price,
        timeLeft = SecondsLeft(),
    })
    PushStatus(src)

    if Config.Webhook.TicketPurchases then
        SendWebhook(_L('w_ticket_title'), _L('w_ticket_desc', name), {
            { name = _L('w_their_tickets'), value = tostring(Counts[cid]), inline = true },
            { name = _L('w_total_tickets'), value = tostring(TotalTickets), inline = true },
            { name = _L('w_jackpot'), value = '$' .. State.jackpot, inline = true },
        }, 3447003)
    end
end)

-- ------------------------------------------------------------
-- claiming winnings (row removed first, then paid, so it can't be claimed twice)
-- ------------------------------------------------------------
RegisterNetEvent('MULTIlottery:server:claimWinnings', function()
    local src = source
    if not Ready then return Notify(src, 'error', _L('n_title'), _L('a_not_ready')) end
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    local cid = Player.PlayerData.citizenid
    if ClaimBusy[cid] then return end
    ClaimBusy[cid] = true

    local ok, amount = pcall(GetWinnings, cid)
    if not ok or amount <= 0 then
        ClaimBusy[cid] = nil
        return Notify(src, 'inform', _L('n_title'), _L('n_no_winnings'))
    end

    local dok, affected = pcall(MySQL.update.await,
        ('DELETE FROM %s WHERE `citizenid` = ? AND `amount` = ?'):format(WinTable), { cid, amount })
    if not dok or affected ~= 1 then
        ClaimBusy[cid] = nil
        return Notify(src, 'error', _L('n_title'), _L('n_failed'))
    end

    if not Player.Functions.AddMoney('cash', amount, 'lottery-winnings') then
        pcall(AddWinnings, cid, amount) -- put it back so nothing is lost
        ClaimBusy[cid] = nil
        return Notify(src, 'error', _L('n_title'), _L('n_failed'))
    end
    ClaimBusy[cid] = nil

    Debug(('%s claimed %d'):format(cid, amount))
    TriggerClientEvent('MULTIlottery:client:winningsClaimed', src, amount)
    PushStatus(src)
end)

-- a character came in: remind them of winnings waiting
RegisterNetEvent('MULTIlottery:server:checkWinnings', function()
    local src = source
    if not Ready then return end
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    local ok, amount = pcall(GetWinnings, Player.PlayerData.citizenid)
    if ok and amount > 0 then Notify(src, 'success', _L('n_title'), _L('n_waiting', amount), 10000) end
end)

AddEventHandler('playerDropped', function()
    BuyBusy[source] = nil
end)

-- ------------------------------------------------------------
-- /lottery draw | add <amount> | reset | status | payouttest | tickettest (admins, console too)
-- ------------------------------------------------------------
local function Reply(src, kind, message)
    if src == 0 then return print('[MULTIlottery] ' .. message) end
    Notify(src, kind, _L('n_title'), message)
end

RegisterCommand(Config.Command or 'lottery', function(src, args)
    if not IsAdmin(src) then return Reply(src, 'error', _L('a_admin_only')) end
    local sub = tostring(args[1] or ''):lower()

    if sub == 'payouttest' or sub == 'tickettest' then
        if src == 0 then return print('[MULTIlottery] this one must be run in game') end
        TriggerClientEvent('MULTIlottery:client:preview', src, sub, tonumber(args[2]))
        return
    end

    if not Ready then return Reply(src, 'error', _L('a_not_ready')) end

    if sub == 'draw' then
        if IsDrawing then return Reply(src, 'error', _L('a_already_drawing')) end
        Reply(src, 'inform', _L('a_forced'))
        CreateThread(Draw)
    elseif sub == 'add' then
        local amount = tonumber(args[2])
        if not amount or amount < 1 or amount ~= math.floor(amount) or amount > 100000000 then
            return Reply(src, 'error', _L('a_bad_amount'))
        end
        State.jackpot = State.jackpot + amount
        MySQL.update.await(('UPDATE %s SET `jackpot` = `jackpot` + ? WHERE `id` = 1'):format(StateTable), { amount })
        Reply(src, 'success', _L('a_added', amount))
    elseif sub == 'reset' then
        if IsDrawing then return Reply(src, 'error', _L('a_already_drawing')) end
        IsDrawing = true -- no purchases while the round is thrown away
        WaitForBuys()
        local ok, err = pcall(NewRound, StartingJackpot())
        IsDrawing = false
        if not ok then
            print(('[MULTIlottery] reset failed: %s'):format(tostring(err)))
            return Reply(src, 'error', _L('n_failed'))
        end
        Reply(src, 'success', _L('a_reset'))
    elseif sub == 'status' then
        local unclaimed = tonumber(MySQL.scalar.await(('SELECT COALESCE(SUM(`amount`), 0) FROM %s'):format(WinTable))) or 0
        Reply(src, 'inform', _L('a_status', State.round, State.jackpot, FormatTime(SecondsLeft()), PlayerCount(), TotalTickets, unclaimed))
    else
        Reply(src, 'inform', _L('a_usage', Config.Command or 'lottery'))
    end
end, false)

-- ------------------------------------------------------------
-- exports
-- ------------------------------------------------------------
exports('GetJackpot', function() return State.jackpot end)
exports('GetStatus', function() return Status() end)
exports('AddToJackpot', function(amount)
    amount = math.floor(tonumber(amount) or 0)
    if not Ready or amount <= 0 then return false end
    State.jackpot = State.jackpot + amount
    MySQL.update(('UPDATE %s SET `jackpot` = `jackpot` + ? WHERE `id` = 1'):format(StateTable), { amount })
    return true
end)
