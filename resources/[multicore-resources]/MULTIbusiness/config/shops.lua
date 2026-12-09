-- ============================================================
-- MULTIbusiness :: the storefronts players can buy
-- Coordinates are door positions from MULTIdoors data/doors.lua (femga's door list),
-- one metre up so the prompt and target sit at standing height. They are shop and
-- store fronts that MULTIstores, MULTItailor and the other MULTI scripts do not use.
-- None of them were walked to in game yet: each is marked UNVERIFIED. Stand at the
-- counter in game and use the spot you want instead.
--
-- Fields:
--   id       unique id, kept in the database (do not change it once a shop is owned)
--   town     locale key town_<town> (the default name is built from it: "Valentine Shop")
--   price    what a player pays to buy the business, dollars with cents
--   upkeep   optional upkeep per period for this shop (default Config.Upkeep.Amount)
--   coords   the counter: prompt / target / blip / server distance check
--   distance optional metres for the server distance check (default Config.MaxUseDistance)
--   blip     false = no blip for this shop
--   enabled  false = shop is off (an owned shop that is turned off keeps its data)
-- ============================================================

Config.Shops = {
    -- Valentine, east end of the main street (p_door04x)
    { id = 'val-east',     town = 'valentine',  price = 600.00, coords = vector3(-238.97, 774.23, 118.15) },     -- UNVERIFIED
    -- Rhodes, east of the main square (p_door04x)
    { id = 'rho-east',     town = 'rhodes',     price = 650.00, coords = vector3(1359.10, -1297.53, 77.79) },    -- UNVERIFIED
    -- Saint Denis, north-east (p_door41x)
    { id = 'sd-north',     town = 'saintdenis', price = 900.00, upkeep = 20.00, coords = vector3(2801.35, -1169.06, 47.92) }, -- UNVERIFIED
    -- Saint Denis, west of the market (p_door34x, ground floor)
    { id = 'sd-west',      town = 'saintdenis', price = 850.00, upkeep = 20.00, coords = vector3(2555.30, -1287.17, 49.21) }, -- UNVERIFIED
    -- Blackwater, main street (row of p_door55x shop doors)
    { id = 'blk-main',     town = 'blackwater', price = 750.00, coords = vector3(-810.46, -1312.29, 43.68) },    -- UNVERIFIED
    -- Strawberry, sliding front doors of the store on the main road (p_str03_frtslide)
    { id = 'str-main',     town = 'strawberry', price = 500.00, coords = vector3(-1760.56, -385.51, 157.78) },   -- UNVERIFIED
    -- Annesburg, main street (p_door54x)
    { id = 'ann-main',     town = 'annesburg',  price = 450.00, coords = vector3(2957.26, 1340.48, 44.87) },     -- UNVERIFIED
}
