-- ============================================================
-- MULTIlottery settings
-- Based on phils-lottery by Phil (renamed and fitted to MULTIcore with his permission), itself a conversion of Markus Mueller's VORP lottery.
-- ============================================================
Config = {}

Config.Locale = ''                  -- language for this script ('de', 'fr' ...); empty = MULTIcore's language (MULTIConfig.Language), else English
Config.Debug = false                -- prints draws, purchases and SQL checks to the server console
Config.AdminAce = 'multilottery.admin' -- this ace (or the 'admin' ace) may use the admin commands: add_ace group.admin multilottery.admin allow

---------------------------------
-- the draw
---------------------------------
Config.Timer = {
    DrawInterval = 60,              -- minutes between draws
    RetryInterval = 120,            -- minutes to wait when too few players took part
}

---------------------------------
-- the rules (checked on the server)
---------------------------------
Config.Rules = {
    MinimumPlayers = 1,             -- different players (characters) needed for a draw
    TicketPrice = 5,                -- cash per ticket (whole dollars)
    MaxTicketsPerPlayer = 1,        -- tickets per character and round (0 = no limit)
    StartingJackpot = 300,          -- jackpot of a new round (and after /lottery reset)
    JackpotGrowth = true,           -- ticket money is added to the jackpot
    RolloverOnNoWinner = true,      -- no tickets sold: keep the jackpot for the next round (false = back to StartingJackpot)
    TaxEnabled = false,             -- take tax off the prize
    TaxPercent = 10,                -- tax in percent (when TaxEnabled)
}

Config.HistorySize = 10             -- recent winners shown in the menu

---------------------------------
-- messages to everyone (ox_lib notify)
---------------------------------
Config.Announce = {
    Winner = true,                  -- tell all players who won
    NoWinner = true,                -- tell all players when nobody won / too few players
    DrawingSoon = true,             -- tell ticket holders who are online one minute before the draw
}

---------------------------------
-- animations
---------------------------------
Config.TicketAnimation = {
    Enabled = true,                 -- false = a plain notification instead
    Duration = 4500,                -- ms on screen
    Sound = true,                   -- paper flick and stamp
}
Config.PayoutAnimation = {
    Enabled = true,                 -- false = a plain notification instead
    Duration = 8000,                -- ms on screen
    Sound = true,                   -- bag thud and coins
}

---------------------------------
-- sellers and blips
---------------------------------
Config.Npc = {
    Enabled = true,
    Model = 're_horserace_males_01',
    SpawnDistance = 80.0,           -- the seller appears when you are this close
    TargetDistance = 2.5,           -- how close you must be to talk to him (MULTItarget, hold Left Alt)
}

Config.Blips = {
    Enabled = true,
    Style = 1664425300,             -- BlipAddForCoords style (the value phils-lottery used)
    Sprite = 1838354131,            -- blip icon hash (the value phils-lottery used)
    Modifier = 'BLIP_MODIFIER_MP_COLOR_8', -- blip colour ('' = none)
}

Config.Locations = {                -- name is only for you and the console
    { name = 'Blackwater',  coords = vector3(-808.3, -1292.35, 42.66),   heading = 269.78 },
    { name = 'Valentine',   coords = vector3(-260.39, 842.85, 122.59),   heading = 180.0 },
    { name = 'Rhodes',      coords = vector3(1311.66, -1312.31, 75.79),  heading = 327.44 },
    { name = 'Saint Denis', coords = vector3(2531.12, -1202.2, 52.68),   heading = 272.05 },
    { name = 'Strawberry',  coords = vector3(-1765.58, -386.56, 156.72), heading = 90.0 },
}

---------------------------------
-- admin command
---------------------------------
Config.Command = 'lottery'          -- /lottery draw | add <amount> | reset | status | payouttest [amount] | tickettest [count]

---------------------------------
-- Discord webhook
-- Do NOT put the URL here (this file is sent to every player).
-- Put it in server.cfg instead:  set multilottery_webhook "https://discord.com/api/webhooks/..."
-- No URL = no webhook.
---------------------------------
Config.Webhook = {
    Name = 'MULTIlottery',          -- bot name shown in Discord
    Logo = '',                      -- thumbnail picture URL ('' = none)
    Color = 3066993,
    Footer = 'MULTIlottery',
    Winners = true,                 -- post winners
    NoWinner = true,                -- post rounds without a winner
    TicketPurchases = true,         -- post every ticket bought
}

---------------------------------
-- database (made by itself on start)
---------------------------------
Config.Tables = {
    State = 'multilottery_state',
    Tickets = 'multilottery_tickets',
    Winnings = 'multilottery_winnings',
    History = 'multilottery_history',
}
