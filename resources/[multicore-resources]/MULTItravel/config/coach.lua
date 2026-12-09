-- ============================================================
-- MULTItravel :: stagecoach
-- At a coach stop the player talks to the agent, picks a town, pays and rides:
-- a real stagecoach with an NPC driver drives there on the roads. The player may
-- skip the ride with a key (the screen fades, the player arrives; same price).
-- A coach that gets stuck or is wrecked fades everyone on it to the town.
-- Players who buy the same ride while the coach waits at the stop share it.
-- ============================================================

Config = Config or {}

Config.Coach = {
    Enabled = true,                 -- default true (false = no coach stops at all)

    ---------------------------------
    -- prices
    ---------------------------------
    -- price = BasePrice + PricePerKm x straight-line distance in km (map metres / 1000),
    -- then x Config.PriceMultiplier. A route in Routes has a fixed price instead.
    BasePrice = 0.50,               -- default 0.50 (dollars, every ticket)
    PricePerKm = 1.00,              -- default 1.00 (dollars per km; Valentine - Saint Denis is about 3.6 km)
    -- Fixed prices, 'from:to' with stop ids. Used both ways unless the other way is listed too.
    Routes = {                      -- default {} (no fixed prices)
        -- ['valentine:rhodes'] = 2.50,
    },
    CooldownSeconds = 30,           -- default 30 (seconds after buying before the same player may buy another coach ticket)

    ---------------------------------
    -- the coach
    ---------------------------------
    Model = 'stagecoach001x',       -- default 'stagecoach001x' (MULTIwagons' "Common Stagecoach")
    Fallbacks = { 'stagecoach002x', 'coach2' }, -- default { 'stagecoach002x', 'coach2' } (tried in turn when the model does not load)
    -- Passenger seats players are put in (-1 = driver, 0 = next to him). Their number is the
    -- most players one coach takes.
    Seats = { 2, 3, 4, 5 },         -- default { 2, 3, 4, 5 }
    DriverModel = 's_m_m_coachtaxidriver_01', -- default 's_m_m_coachtaxidriver_01' (the NPC driver)
    DriverFallbacks = { 'a_m_m_valtownfolk_01' }, -- default { 'a_m_m_valtownfolk_01' }
    DriverInvincible = true,        -- default true (the driver cannot be shot off the box)
    DriveSpeed = 8.0,               -- default 8.0 (metres per second the driver aims for)
    DrivingStyle = 786603,          -- default 786603 (driving flags: keep to the road, stop for traffic)
    StopRange = 8.0,                -- default 8.0 (the driver stops this close to the stop)
    ArriveDistance = 20.0,          -- default 20.0 (the ride counts as arrived this close to the stop)
    RoadFactor = 1.4,               -- default 1.4 (roads are this much longer than a straight line; for the "about n min" on the screen)

    ---------------------------------
    -- boarding and sharing
    ---------------------------------
    BoardSeconds = 15,              -- default 15 (the coach waits at the stop this long after the first ticket, then leaves)
    ShareRides = true,              -- default true (a ticket for the same ride while the coach waits puts the player on that coach)

    ---------------------------------
    -- skipping and fallbacks
    ---------------------------------
    AllowSkip = true,               -- default true (players may skip the ride: fade out, arrive, same price)
    SkipKey = 'J',                  -- default 'J' (key name from MULTIcore's shared/keybinds.lua)
    StuckSeconds = 25,              -- default 25 (no progress for this long = stuck)
    StuckMinProgress = 10.0,        -- default 10.0 (metres the coach must gain on its goal within StuckSeconds)
    StuckRetries = 1,               -- default 1 (times the driver is told again before everyone is faded to the town)
    LeaveGraceSeconds = 15,         -- default 15 (a player off the coach this long has left the ride; no refund)
    MaxRideFactor = 3.0,            -- default 3.0 (the server ends a ride that takes this many times the expected time, and fades everyone there)
    DespawnSeconds = 20,            -- default 20 (the coach is removed this long after arriving)
    Blip = 'blip_ambient_coach',    -- default 'blip_ambient_coach' (blip texture of the stops) -- UNVERIFIED locally
    AgentModel = 's_m_m_trainstationworker_01', -- default 's_m_m_trainstationworker_01' (ticket agent; a stop may set its own `model`)
    AgentFallbacks = { 'a_m_m_valtownfolk_01' }, -- default { 'a_m_m_valtownfolk_01' }
}

-- ============================================================
-- The stops
--   id       unique id (used in Routes and in the server's checks)
--   town     locale key town_<town> (the stop's name: "Valentine")
--   agent    the ticket agent: x, y, z, heading (prompt / target / blip / server distance check)
--   spawn    where the coach waits at this stop, on the road, facing the way out (x, y, z, heading);
--            also where a coach driving TO this stop stops
--   arrive   optional: where a player who skips or is faded here stands (default: 1.5 m in front of the agent)
--   model    optional agent model
--   enabled  false = stop is off
-- Valentine, Rhodes, Saint Denis, Blackwater, Strawberry: at the railway stations.
-- The other four: near the general store (MULTIstores' counters), best guesses.
-- ============================================================
Config.Coach.Stops = {
    { id = 'valentine',  town = 'valentine',  agent = vector4(-177.79, 638.10, 114.10, 215.80),  spawn = vector4(-193.71, 644.74, 113.41, 143.91) },   -- UNVERIFIED
    { id = 'rhodes',     town = 'rhodes',     agent = vector4(1231.18, -1299.55, 76.90, 140.00), spawn = vector4(1233.41, -1288.40, 76.93, 216.00) },  -- UNVERIFIED
    { id = 'saintdenis', town = 'saintdenis', agent = vector4(2747.98, -1396.32, 46.18, 29.78),  spawn = vector4(2731.20, -1414.80, 46.10, 115.00) },  -- UNVERIFIED
    { id = 'blackwater', town = 'blackwater', agent = vector4(-875.12, -1330.40, 43.97, 90.00),  spawn = vector4(-863.40, -1335.10, 43.50, 270.00) },  -- UNVERIFIED
    { id = 'strawberry', town = 'strawberry', agent = vector4(-1763.50, -384.20, 157.74, 48.00), spawn = vector4(-1792.20, -377.40, 160.20, 140.00) }, -- UNVERIFIED
    { id = 'annesburg',  town = 'annesburg',  agent = vector4(2937.50, 1284.90, 44.65, 70.00),   spawn = vector4(2925.00, 1292.00, 44.50, 340.00) },  -- UNVERIFIED
    { id = 'vanhorn',    town = 'vanhorn',    agent = vector4(2985.00, 570.00, 44.50, 180.00),   spawn = vector4(2980.00, 558.00, 44.40, 270.00) },   -- UNVERIFIED
    { id = 'armadillo',  town = 'armadillo',  agent = vector4(-3729.00, -2603.00, -12.90, 90.00), spawn = vector4(-3715.00, -2612.00, -13.30, 0.00) }, -- UNVERIFIED
    { id = 'tumbleweed', town = 'tumbleweed', agent = vector4(-5497.00, -2933.00, -1.50, 180.00), spawn = vector4(-5500.00, -2950.00, -2.00, 90.00) }, -- UNVERIFIED
}
