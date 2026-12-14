-- ============================================================
-- MULTIchurchbells settings
-- Based on phils-churchbells by Phil (renamed and fitted to MULTIcore with his permission).
-- ============================================================
Config = {}

Config.Locale = ''                  -- language for this script ('de', 'fr' ...); empty = MULTIcore's language (MULTIConfig.Language), else English

---------------------------------
-- sound (played by this script's own page, nothing else needed)
---------------------------------
Config.Sound = {
    volume = 0.8,                   -- loudness right at the bell, 0.0 - 1.0 (a bell can set its own)
    distance = 120.0,               -- metres the bell can be heard (a bell can set its own radius)
    falloff = 'linear',             -- how it fades with distance: 'linear' or 'squared' (quieter sooner)
    updateInterval = 250,           -- ms between distance checks on each player
    oneShotSeconds = 30,            -- a single ring (RingBell export) follows your distance this long
}

---------------------------------
-- the bells
---------------------------------
Config.CooldownSeconds = 30         -- seconds after a bell is stopped before players may start it again (stopping is always allowed)

-- Add as many as you like. A bell rings in a loop until it is stopped.
-- Optional per bell: radius, volume, prompt (label while silent), stopPrompt (label while ringing),
-- interactDistance (how close a player must be for the server to accept them ringing it).
Config.Bells = {
    {
        name = 'Valentine Church',
        coords = vector3(-232.47, 797.3, 124.63),
        radius = 50.0,
        volume = 0.5,
    },
    -- {
    --     name = 'My Church',
    --     coords = vector3(0.0, 0.0, 0.0),
    --     radius = 120.0,
    --     volume = 0.8,
    -- },
}

---------------------------------
-- announcing
---------------------------------
Config.Announce = true              -- tell nearby players when a bell starts or stops
Config.AnnounceRange = 2.0          -- players within the bell's radius x this are told

---------------------------------
-- native prompt at each bell
---------------------------------
Config.UsePrompts = true            -- show the prompt when you stand at a bell
Config.PromptDistance = 3.0         -- how close you must be for the prompt to appear
Config.PromptHold = true            -- true = hold the key, false = tap it
Config.PromptControl = 0x760A9C6F   -- the key shown in the prompt (interact key)

---------------------------------
-- target (MULTItarget, hold Left Alt)
---------------------------------
Config.UseTarget = false            -- add a Ring / Stop option at each bell
Config.TargetIcon = 'fa-solid fa-bell' -- icon of the option
Config.TargetDistance = 3.0         -- how close you must be for the option

---------------------------------
-- commands
---------------------------------
Config.EnableCommand = true         -- /ringbell rings or stops the nearest bell
Config.Command = 'ringbell'         -- its name
Config.CommandRange = 25.0          -- you must be this close to a bell to use it
Config.EnableAdminCommand = true    -- /ringbelladmin <number or name> rings or stops any bell, no cooldown (also from the console)
Config.AdminCommand = 'ringbelladmin' -- its name
Config.AdminAce = 'multichurchbells.admin' -- this ace (or the 'admin' ace) may use it: add_ace group.admin multichurchbells.admin allow
