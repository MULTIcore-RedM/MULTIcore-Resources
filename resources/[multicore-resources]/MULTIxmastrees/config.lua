-- ============================================================
-- MULTIxmastrees settings
-- Based on phils-xmastrees by Phil (renamed and fitted to MULTIcore with his permission).
-- ============================================================
Config = {}

Config.Locale = ''                  -- language for this script ('de', 'fr' ...); empty = MULTIcore's language (MULTIConfig.Language), else English
Config.Debug = false                -- prints season, spawn and claim checks to the console

---------------------------------
-- the trees
---------------------------------
Config.TreeModel = `mp006_p_xmastree01x`

Config.Trees = {                    -- x, y, z, heading; the tree is put on the ground by itself
    { coords = vector4(-263.63, 786.07, 118.3, 22.69) },     -- Valentine
    { coords = vector4(2700.28, -1407.66, 45.0, 5.17) },     -- Saint Denis
    { coords = vector4(1304.96, -1281.91, 74.0, 203.67) },   -- Rhodes
    { coords = vector4(-806.31, -1324.89, 42.0, 262.94) },   -- Blackwater
    { coords = vector4(-1808.59, -377.98, 160.0, 273.55) },  -- Strawberry
    { coords = vector4(-3721.59, -2610.66, -14.0, 259.17) }, -- Armadillo
}

Config.SpawnDistance = 150.0        -- a tree is placed when you come this close and taken away again when you leave
Config.TargetRadius = 3.0           -- how close you must be to pick "Claim daily gift" (hold Left Alt, MULTItarget)

---------------------------------
-- season and the day
---------------------------------
-- Trees and gifts only in this season (month-day, both days included). false = all year.
-- Uses the same clock as the daily gift (UTC plus Config.OffsetHours).
Config.Season = { From = '12-01', Until = '01-06' }

Config.OffsetHours = 0              -- hours added to UTC for "today" (0 = UTC, 1 = Central Europe, -5 = US Eastern)
Config.MetaKey = 'multixmastrees_day' -- player metadata field that keeps the day of the last gift

---------------------------------
-- rewards (one is picked at random; a higher weight comes up more often, default 1)
---------------------------------
-- type 'money': cash. type 'item': an item from MULTIcore shared/items.lua (unknown items are left out with a warning).
-- label is optional: items use their own label, cash uses the locale line 'cash_label'.
Config.Rewards = {
    { type = 'money', amount = 50, weight = 30 },
    { type = 'item', name = 'candy_bag',          amount = 2, weight = 15 },
    { type = 'item', name = 'chocolate',          amount = 2, weight = 15 },
    { type = 'item', name = 'cake_orange_ginger', amount = 1, weight = 10 },
    { type = 'item', name = 'apple_caramel',      amount = 2, weight = 10 },
    { type = 'item', name = 'coffee_chocolate',   amount = 2, weight = 10 },
    { type = 'item', name = 'wine_red',           amount = 1, weight = 5 },
    { type = 'item', name = 'cigar',              amount = 1, weight = 5 },
}

---------------------------------
-- messages and the reveal
---------------------------------
Config.NotifyDuration = 7000        -- ms a message stays on screen

Config.GiftAnimation = {            -- the present that drops in and pops open
    enabled = true,                 -- false = a plain message instead
    duration = 8000,                -- ms it stays on screen
    sound = true,                   -- soft chime when the present opens (made in the page, no sound file)
}

---------------------------------
-- admins
---------------------------------
Config.AdminAce = 'multixmastrees.admin' -- this ace (or the 'admin' ace) may use the preview: add_ace group.admin multixmastrees.admin allow
Config.TestCommand = 'gifttest'     -- admins: /gifttest (an item) or /gifttest money plays the reveal without a real gift; false = no command
