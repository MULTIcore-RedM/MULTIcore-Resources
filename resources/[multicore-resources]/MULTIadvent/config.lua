-- ============================================================
-- MULTIadvent settings
-- Based on phils-advent by Phil (renamed and fitted to MULTIcore with his permission).
-- ============================================================
Config = {}

Config.Locale = ''                  -- language for this script ('de', 'fr' ...); empty = MULTIcore's language (MULTIConfig.Language), else English
Config.Debug = false                -- prints claims and SQL checks to the server console

---------------------------------
-- the calendar
---------------------------------
Config.Item = 'adventcalendar'      -- the usable item that opens the calendar (added by this script on start)
Config.OffsetHours = 0              -- hours added to UTC for "today" (e.g. -5 for New York in winter, 1 for Berlin in winter)
Config.AlwaysAvailable = false      -- false = December only. true = also usable in other months: today's door is the
                                    -- day of the month, capped at 25 (the 26th to the 31st all count as door 25).
                                    -- Doors opened outside December count for that year's calendar too, so keep this
                                    -- for testing or for servers that run the calendar all year.

Config.CustomMenu = true            -- true = the calendar board; false = a plain ox_lib list menu

Config.AdventAnimation = {
    enabled = true,                 -- false = a plain notification instead of the reveal
    duration = 9000,                -- how long the reveal stays up (ms)
    sound = true,                   -- door whoosh, sleigh bells and a Jingle Bells motif (made in the page, no sound file)
}

---------------------------------
-- admins: /adventtest [day] plays the reveal of that day's reward (nothing is given),
--         /adventmenu shows the board with sample doors. Checked on the server.
---------------------------------
Config.TestCommands = true          -- false = the two commands are not registered
Config.AdminAce = 'multiadvent.admin' -- this ace (or the 'admin' ace) may use them: add_ace group.admin multiadvent.admin allow

---------------------------------
-- gifts, one per day
-- { type = 'money', amount = 50 }            cash
-- { type = 'item', name = 'bread', count = 2 } an item from MULTIcore shared/items.lua
-- A day without a gift gives $50.
---------------------------------
Config.Rewards = {
    [1]  = { type = 'money', amount = 25 },
    [2]  = { type = 'item', name = 'cookie_sugar', count = 3 },
    [3]  = { type = 'item', name = 'peppermint', count = 5 },
    [4]  = { type = 'item', name = 'coffee', count = 2 },
    [5]  = { type = 'item', name = 'cinnamon_buns', count = 2 },
    [6]  = { type = 'money', amount = 50 },
    [7]  = { type = 'item', name = 'candy_bag', count = 1 },
    [8]  = { type = 'item', name = 'tea_wild_berry', count = 2 },
    [9]  = { type = 'item', name = 'cookie_shortbread', count = 3 },
    [10] = { type = 'item', name = 'apple_caramel', count = 2 },
    [11] = { type = 'item', name = 'fieldbandage', count = 2 },
    [12] = { type = 'item', name = 'chocolate', count = 2 },
    [13] = { type = 'money', amount = 75 },
    [14] = { type = 'item', name = 'pie_pumpkin', count = 1 },
    [15] = { type = 'item', name = 'cigar', count = 2 },
    [16] = { type = 'item', name = 'licorice_red', count = 3 },
    [17] = { type = 'item', name = 'tonic_healing', count = 1 },
    [18] = { type = 'item', name = 'smores', count = 2 },
    [19] = { type = 'item', name = 'coffee_chocolate', count = 2 },
    [20] = { type = 'money', amount = 100 },
    [21] = { type = 'item', name = 'cake_chocolate', count = 1 },
    [22] = { type = 'item', name = 'honey', count = 2 },
    [23] = { type = 'item', name = 'wine_red', count = 1 },
    [24] = { type = 'item', name = 'brandy', count = 1 },
    [25] = { type = 'money', amount = 250 },
}
