-- ============================================================
-- MULTItravel :: ferry
-- One ferry line: Blackwater (Flat Iron Lake) - Rhodes (a river landing on the
-- Lannahechee River) - Saint Denis (the docks), and back the same way.
-- The server is the clock: the ferry lies at a dock for a while, leaves, travels,
-- lies at the next dock, and so on, round and round. Players buy a ticket at a dock
-- agent for any other stop on the line and must stand at the landing when the ferry
-- leaves. The ride itself is a fade with a "Travelling to ..." screen: it never
-- depends on a boat finding its way on the water.
-- A ferry boat is put at the dock for looks while the ferry is there (optional).
-- ============================================================

Config = Config or {}

Config.Ferry = {
    Enabled = true,                 -- default true (false = no ferry, no docks)

    ---------------------------------
    -- the line and the timetable
    ---------------------------------
    -- Dock ids in line order. The ferry goes first to last, then back.
    Route = { 'blackwater', 'rhodes', 'saintdenis' }, -- default { 'blackwater', 'rhodes', 'saintdenis' }
    BoardSeconds = 120,             -- default 120 (seconds the ferry lies at the two end docks before it leaves)
    StopSeconds = 300,              -- default 300 (seconds the ferry lies at the stops in between: Rhodes, 5 minutes)
    -- Travel time per leg, 'a:b' with dock ids, either way.
    TravelSeconds = {
        ['blackwater:rhodes'] = 240, -- default 240
        ['rhodes:saintdenis'] = 240, -- default 240
    },
    DefaultTravelSeconds = 240,     -- default 240 (a leg not listed above)
    -- With the defaults one round (Blackwater - Saint Denis - Blackwater) takes 30 minutes.

    ---------------------------------
    -- tickets
    ---------------------------------
    PricePerLeg = 1.00,             -- default 1.00 (dollars per leg: Blackwater - Rhodes $1, Blackwater - Saint Denis $2; x Config.PriceMultiplier)
    BoardDistance = 25.0,           -- default 25.0 (metres from the landing a ticket holder must be when the ferry leaves)
    KeepMissedTicket = true,        -- default true (a missed ferry leaves the ticket good for the next one; false = the ticket is lost)
    RefundTicket = true,            -- default true (a ticket not yet used can be handed back at any dock agent for the full price)

    ---------------------------------
    -- what players see
    ---------------------------------
    CountdownDistance = 60.0,       -- default 60.0 (near a dock where the ferry lies: "Ferry to Saint Denis leaves in 4:59" on screen)
    WarnSeconds = { 60, 30 },       -- default { 60, 30 } (ticket holders near the dock are told this many seconds before it leaves)
    Blip = 2033397166,              -- default 2033397166 (blip sprite of the docks; a texture name works too) -- UNVERIFIED locally
    AgentModel = 'a_m_m_sddockforeman_01', -- default 'a_m_m_sddockforeman_01' (dock agent; a dock may set its own `model`)
    AgentFallbacks = { 'a_m_m_valtownfolk_01' }, -- default { 'a_m_m_valtownfolk_01' }

    ---------------------------------
    -- a ferry boat at the dock, for looks only
    ---------------------------------
    Boat = {
        Enabled = true,             -- default true (false = no boat; the ferry still runs)
        Model = 'boatsteam02x',     -- default 'boatsteam02x' (small steamboat)
        Fallbacks = { 'keelboat' }, -- default { 'keelboat' } (tried in turn when the model does not load)
        ShowDistance = 250.0,       -- default 250.0 (the boat is made when the player is this close to the dock)
    },
}

-- ============================================================
-- The docks
--   town     locale key town_<town> (the dock's name: "Rhodes landing")
--   agent    the dock agent: x, y, z, heading (prompt / target / blip / server distance check)
--   landing  where players arrive and must stand to board (x, y, z, heading)
--   boat     where the ferry boat lies for looks (on the water; x, y, z, heading); nil = no boat here
--   model    optional agent model
-- ============================================================
Config.Ferry.Docks = {
    -- Flat Iron Lake, Blackwater's waterfront
    blackwater = {
        town = 'blackwater',
        agent   = vector4(-683.50, -1309.56, 43.10, 245.00),   -- UNVERIFIED
        landing = vector4(-687.00, -1312.50, 43.10, 245.00),   -- UNVERIFIED
        boat    = vector4(-700.00, -1322.00, 40.30, 245.00),   -- UNVERIFIED
    },
    -- river landing on the Lannahechee River, west of Rhodes
    rhodes = {
        town = 'rhodes',
        agent   = vector4(617.65, -1259.46, 41.56, 122.00),    -- UNVERIFIED
        landing = vector4(613.50, -1262.00, 41.56, 122.00),    -- UNVERIFIED
        boat    = vector4(600.00, -1270.00, 40.22, 122.00),    -- UNVERIFIED
    },
    -- the Saint Denis docks (next to the moored riverboat)
    saintdenis = {
        town = 'saintdenis',
        agent   = vector4(2846.00, -1436.00, 42.70, 50.00),    -- UNVERIFIED
        landing = vector4(2849.00, -1432.00, 42.70, 50.00),    -- UNVERIFIED
        boat    = vector4(2875.00, -1455.00, 40.30, 50.00),    -- UNVERIFIED
    },
}
