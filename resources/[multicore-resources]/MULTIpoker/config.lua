-- ============================================================
-- MULTIpoker settings (part of MULTIcore by RINGO (RINGOscripting), GPL v3)
-- Texas Hold'em between players at the saloon poker tables, for cash.
-- Players buy chips with cash when they sit down and get cash back when
-- they leave. The server deals, keeps the chips and runs every hand.
-- Money in this file is dollars with cents; the server counts in cents.
-- ============================================================
Config = {}

Config.Locale = ''                  -- default '' (language for this script; empty = MULTIcore's language (MULTIConfig.Language), else English)
Config.Debug = false                -- default false (prints every hand, pot and cash-out to the server console)

---------------------------------
-- money
---------------------------------
Config.Currency = 'cash'            -- default 'cash' (MULTIcore money type players buy chips with and are paid in)
Config.CurrencySign = '$'           -- default '$' (money sign on the table screen)

---------------------------------
-- stakes (a table may set its own, see Config.Tables)
---------------------------------
Config.Stakes = {
    SmallBlind = 0.25,              -- default 0.25 (dollars)
    BigBlind = 0.50,                -- default 0.50 (dollars; at least the small blind)
    MinBuyIn = 10.0,                -- default 10.0 (least cash a player sits down with)
    MaxBuyIn = 50.0,                -- default 50.0 (most chips a player may have at the table, also after adding chips)
}
Config.MaxPlayers = 6               -- default 6 (players per table, 2 to 6; never more than the table has chairs; a table may set `maxPlayers`)

---------------------------------
-- house rake
---------------------------------
-- Off by default. When on, the house takes a percent of every pot that saw a flop.
-- These values can also be changed in game (MULTIadmin, Settings page); this file stays the default.
Config.Rake = {
    Percent = 0,                    -- default 0 (percent of each pot; 0 = no rake)
    Cap = 0,                        -- default 0 (most rake from one pot in dollars; 0 = no cap)
    NoFlopNoDrop = true,            -- default true (no rake from a hand that ended before the flop)
    Account = '',                   -- default '' ('' = the rake goes to nobody; else a MULTIbank job account name, e.g. 'saloon')
}

---------------------------------
-- timing
---------------------------------
Config.TurnSeconds = 30             -- default 30 (seconds a player has to act; then check if he can, else fold)
Config.TimeoutsToSitOut = 2         -- default 2 (turns missed in a row before the player is sat out)
Config.SitOutMinutes = 10           -- default 10 (a player sitting out, or with no chips, this long is stood up and cashed out; 0 = never)
Config.NextHandMs = 4000            -- default 4000 (pause between hands)
Config.ShowdownMs = 6000            -- default 6000 (how long the showdown stays on the screen)
Config.WinMs = 3000                 -- default 3000 (how long an uncontested win stays on the screen)
Config.RunoutDelayMs = 1500         -- default 1500 (pause between streets when everyone is all in)
Config.PayoutDelayMs = 8000         -- default 8000 (wait after a character loads before chips left at a table are paid back)

---------------------------------
-- how players sit down
---------------------------------
Config.Interact = 'auto'            -- default 'auto' ('auto' = MULTItarget when it runs, else hold-key prompts; 'target' = MULTItarget on the table; 'prompt' = hold-key prompt)
Config.PromptKey = 'J'              -- default 'J' (key name from MULTIcore's shared/keybinds.lua; prompt mode only)
Config.PromptDistance = 2.5         -- default 2.5 (metres from the table centre at which the prompt shows; prompt mode only)
Config.TargetIcon = 'fas fa-coins'  -- default 'fas fa-coins' (MULTItarget icon; target mode only)
Config.TargetRadius = 1.3           -- default 1.3 (size of the MULTItarget sphere on the table; target mode only)
Config.TargetDistance = 2.5         -- default 2.5 (how close the player must stand to use the target; target mode only)
Config.FocusKey = 'X'               -- default 'X' (key name from MULTIcore's shared/keybinds.lua: gives the mouse back to the table screen after Esc)

-- The server re-checks every buy-in and watches seated players: a player must
-- be this close to the table centre (needs OneSync, which MULTIcore servers run).
Config.ServerDistanceCheck = true   -- default true (false only when OneSync is off)
Config.MaxUseDistance = 4.0         -- default 4.0 (metres from the table centre; a table may set its own `distance`)
Config.CheckIntervalMs = 1000       -- default 1000 (ms between checks of seated players: distance, death, sitting out)

---------------------------------
-- seats and table props
---------------------------------
Config.SeatScenario = 'PROP_HUMAN_SEAT_CHAIR'   -- default 'PROP_HUMAN_SEAT_CHAIR' (scenario a seated player plays)
-- Poker table models the game places in the saloons. The client looks for one near each
-- table's coords and uses its real position (tables without their own `seats`).
Config.TableModels = {
    'p_tablepoker01x', 'p_tablepoker02x', 'p_tablepoker04x', 'p_tablepoker04ax',
    'p_gen_tablepoker01x', 'p_pokertable01x', 's_tablepoker01x', 'p_tum_pokertable01x',
}
Config.FindRadius = 3.0             -- default 3.0 (metres around a table's coords to look for a table prop; a table may set `findRadius`)
-- Seats around a table that has no `seats` list (offsets from the table centre)
Config.Ring = {
    Radius = 1.22,                  -- default 1.22 (metres from the table centre to a seat)
    SeatHeight = 0.5,               -- default 0.5 (seat height above the table origin)
    StartAngle = 0.0,               -- default 0.0 (degrees; turns the ring of seats)
}
-- A table with `spawn` set places that table model itself (only on each player's PC) when no
-- table prop is found, with a chair at each seat.
Config.ChairModel = 'p_chairpokerfancy01x'      -- default 'p_chairpokerfancy01x' (chair for spawned tables) -- UNVERIFIED in game
Config.ChairHeadingOffset = 180.0   -- default 180.0 (added to a spawned chair's heading so its seat faces the table) -- UNVERIFIED in game
Config.SpawnDistance = 40.0         -- default 40.0 (spawned tables and chairs appear within this range)

---------------------------------
-- blips
---------------------------------
Config.Blips = {
    Enabled = false,                -- default false (the saloons have their own blips)
    Sprite = 'blip_mp_poker',       -- default 'blip_mp_poker' (blip texture name) -- UNVERIFIED
    Style = 1664425300,             -- default 1664425300 (BlipAddForCoords style; the value RSG v2 scripts use) -- UNVERIFIED locally
    Scale = 0.2,                    -- default 0.2
}

---------------------------------
-- spam guard
---------------------------------
Config.RateLimit = {
    Calls = 10,                     -- default 10 (at most this many table actions ...)
    WindowMs = 3000,                -- default 3000 (... in this many ms, per player)
}

---------------------------------
-- tables
---------------------------------
-- name:        unique id (kept in the database while a player has chips there)
-- label:       shown on the screen and the prompt
-- coords:      table centre (the table prop's origin, on the floor)
-- heading:     table heading (only used for ring seats and spawned tables)
-- seats:       chair points (seat height); players face the table centre. Without a list,
--              Config.Ring places the seats around the table.
-- spawn:       table model to place when no table prop is found (saloons without a poker table)
-- maxPlayers, smallBlind, bigBlind, minBuyIn, maxBuyIn, distance, findRadius: per-table values
-- enabled:     false switches a table off
--
-- Valentine, Blackwater, Saint Denis, Rhodes and Tumbleweed are the game's own poker tables
-- (positions from RINGOcasino, see CREDITS.md). Van Horn and Annesburg have no poker table
-- in the game: a table is placed there (`spawn`). Strawberry has no saloon, so no table.
Config.Tables = {
    {
        name = 'valentine', label = "Smithfield's Saloon",
        coords = vector3(-304.535, 801.135, 117.979),
        seats = {
            vector3(-303.716, 801.951, 118.480), vector3(-303.396, 800.837, 118.480), vector3(-304.225, 799.997, 118.480),
            vector3(-305.364, 800.295, 118.480), vector3(-305.681, 801.433, 118.480), vector3(-304.851, 802.273, 118.480),
        },
    },
    {
        name = 'rhodes', label = 'Rhodes Parlour House',
        coords = vector3(1436.750, -1370.540, 84.710),
        seats = {
            vector3(1435.870, -1369.640, 85.210), vector3(1437.010, -1369.530, 85.210), vector3(1437.680, -1370.480, 85.210),
            vector3(1437.220, -1371.500, 85.210), vector3(1436.070, -1371.640, 85.210), vector3(1435.400, -1370.690, 85.210),
        },
    },
    {
        name = 'saintdenis', label = 'La Bastille',
        coords = vector3(2630.740, -1226.250, 52.379),
        smallBlind = 0.50, bigBlind = 1.0, minBuyIn = 20.0, maxBuyIn = 100.0,
        seats = {
            vector3(2629.714, -1226.850, 52.880), vector3(2629.707, -1225.661, 52.880), vector3(2630.726, -1225.050, 52.880),
            vector3(2631.768, -1225.650, 52.880), vector3(2631.767, -1226.817, 52.880), vector3(2630.747, -1227.438, 52.880),
        },
    },
    {
        name = 'blackwater', label = 'Blackwater Saloon',
        coords = vector3(-813.215, -1316.547, 42.679),
        seats = {
            vector3(-813.215, -1315.317, 43.179), vector3(-812.150, -1315.932, 43.179), vector3(-812.150, -1317.162, 43.179),
            vector3(-813.215, -1317.777, 43.179), vector3(-814.280, -1317.162, 43.179), vector3(-814.280, -1315.932, 43.179),
        },
    },
    {
        name = 'tumbleweed', label = 'Tumbleweed Saloon',
        coords = vector3(-5510.395, -2913.764, 0.635),
        seats = {
            vector3(-5509.817, -2912.762, 1.138), vector3(-5509.076, -2913.737, 1.138), vector3(-5509.749, -2914.840, 1.138),
            vector3(-5510.962, -2914.770, 1.138), vector3(-5511.639, -2913.779, 1.138), vector3(-5511.031, -2912.759, 1.138),
        },
    },
    {
        -- Old Light Saloon: the game has no poker table here, one is placed in the room in front of the bar
        name = 'vanhorn', label = 'Old Light Saloon',
        coords = vector3(2947.50, 524.00, 44.34), heading = 0.0,   -- UNVERIFIED
        spawn = 'p_tablepoker01x', findRadius = 6.0,
    },
    {
        -- Annesburg saloon: no poker table in the game, one is placed in the room in front of the bar
        name = 'annesburg', label = 'Annesburg Saloon',
        coords = vector3(2964.00, 1362.50, 43.86), heading = 0.0,  -- UNVERIFIED
        spawn = 'p_tablepoker01x', findRadius = 6.0,
    },
}
