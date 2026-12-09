-- ============================================================
-- MULTItravel settings (part of MULTIcore by RINGO (RINGOscripting), GPL v3)
-- Two things: paid stagecoach rides between towns (config/coach.lua) and one
-- ferry line Blackwater - Rhodes - Saint Denis on a server timetable (config/ferry.lua).
-- Prices are dollars with cents, at 1899 level.
-- Coordinates marked -- UNVERIFIED were not checked in game. Stand on the right spot,
-- type /travelpos and paste the line it prints.
-- ============================================================
Config = {}

Config.Locale = ''                  -- default '' (language for this script; empty = MULTIcore's language (MULTIConfig.Language), else English)
Config.Debug = false                -- default false (prints every ticket, ride and ferry stop to the server console)

---------------------------------
-- money
---------------------------------
Config.Currency = 'cash'            -- default 'cash' (MULTIcore money type tickets are paid with)
Config.CurrencySign = '$'           -- default '$' (money sign on the ticket screen)
-- Every ticket price (coach and ferry) is multiplied by this.
-- Can also be changed in game (MULTIadmin, Settings page); this file stays the default.
Config.PriceMultiplier = 1.0        -- default 1.0 (0.5 = half price, 2.0 = double)

---------------------------------
-- how players talk to the ticket agents
---------------------------------
Config.Interact = 'auto'            -- default 'auto' ('auto' = MULTItarget when it runs, else hold-key prompts; 'target' = MULTItarget on the agent; 'prompt' = hold-key prompt)
Config.PromptKey = 'J'              -- default 'J' (key name from MULTIcore's shared/keybinds.lua; prompt mode only)
Config.PromptDistance = 2.5         -- default 2.5 (metres from the agent spot at which the prompt shows; prompt mode only)
Config.TargetIcon = 'fas fa-ticket' -- default 'fas fa-ticket' (MULTItarget icon; target mode only)
Config.TargetRadius = 1.2           -- default 1.2 (size of the MULTItarget sphere on the agent spot; target mode only)
Config.TargetDistance = 2.5         -- default 2.5 (how close the player must stand to use the target; target mode only)

-- The server re-checks every ticket: the player must stand this close to the agent
-- (needs OneSync, which MULTIcore servers run).
Config.ServerDistanceCheck = true   -- default true (false only when OneSync is off)
Config.MaxUseDistance = 6.0         -- default 6.0 (metres from the agent spot)
Config.CheckIntervalMs = 1000       -- default 1000 (ms between client checks: agents near, walked away from an open screen)

---------------------------------
-- ticket agents (NPCs at the stops and docks)
---------------------------------
Config.Npc = {
    Enabled = true,                 -- default true (an agent stands at every stop and dock)
    SpawnDistance = 40.0,           -- default 40.0 (agent is made when the player is this close, removed beyond it)
    ZOffset = -1.0,                 -- default -1.0 (added to the agent z so he stands on the ground)
    LoadTimeoutMs = 5000,           -- default 5000 (give up loading a model after this long)
    Scenario = 'WORLD_HUMAN_WRITE_NOTEBOOK', -- default 'WORLD_HUMAN_WRITE_NOTEBOOK' (what the agent does; '' = stands still)
}

---------------------------------
-- blips
---------------------------------
Config.Blips = {
    Enabled = true,                 -- default true
    Style = 1664425300,             -- default 1664425300 (BlipAddForCoords style; the value RSG v2 scripts use) -- UNVERIFIED locally
    Scale = 0.2,                    -- default 0.2
}

---------------------------------
-- fades and teleports
---------------------------------
Config.Fade = {
    OutMs = 800,                    -- default 800 (screen fades to black in this many ms)
    InMs = 800,                     -- default 800 (screen fades back in)
    CollisionTimeoutMs = 5000,      -- default 5000 (longest wait for the world to load at the arrival point)
}

---------------------------------
-- spam guard
---------------------------------
Config.RateLimit = {
    Calls = 8,                      -- default 8 (at most this many ticket actions ...)
    WindowMs = 3000,                -- default 3000 (... in this many ms, per player)
}

---------------------------------
-- admin
---------------------------------
-- /travelpos prints where the admin stands as a config line:
--   vector4(x, y, z, heading)   (to the chat notify, F8 and the server console)
Config.Admin = {
    Command = 'travelpos',          -- default 'travelpos' ('' = no command)
    Permission = 'admin',           -- default 'admin' (MULTIcore permission level that may use it)
}
