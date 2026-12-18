-- ============================================================
-- MULTIconsumables settings (part of MULTIcore by RINGO (RINGOscripting), GPL v3)
-- What each item does is in config/consumables.lua, the animations and props
-- in config/anims.lua, the items this resource adds in config/items.lua.
-- Needs (hunger, thirst, stress) are 0-100 like MULTIhud / RSG: 100 hunger = full,
-- 100 stress = very stressed. Times are real seconds unless the name says Ms.
-- ============================================================
Config = {}

Config.Locale = ''                  -- default '' (language for this script; empty = MULTIcore's language (MULTIConfig.Language), else English)
Config.Debug = false                -- default false (prints every use, drunk change and addiction change to the server console)

---------------------------------
-- using an item
---------------------------------
Config.Use = {
    ApplyOnStart = true,            -- default true (effects apply as soon as the use starts; false = only when the animation finishes)
                                    -- The item is always taken when the use starts; stopping early never gives it back.
    CancelKey = 'X',                -- default 'X' (key name from MULTIcore's shared/keybinds.lua that stops eating / drinking / smoking early)
    CooldownMs = 1000,              -- default 1000 (gap after one use ends before the next can start)
    MaxAnimMs = 30000,              -- default 30000 (server gives up waiting for a client's "finished" after this long)
    Unarm = true,                   -- default true (put the weapon away before eating or drinking)
    AllowOnMount = true,            -- default true (eat and drink in the saddle; smoking and chewing play no animation there)
    AllowInWater = false,           -- default false (no eating or drinking while swimming)
    BlockWhenDead = true,           -- default true (nothing can be used while dead or down)
    FinishTimeoutMs = 2000,         -- default 2000 (extra time allowed for the client's "finished" message to arrive)
}

---------------------------------
-- filling canteens (rivers, lakes and water pumps)
-- A canteen is every item in config/consumables.lua with a `refill` (canteen0 ... canteen75 -> canteen100).
-- Using one while standing in a river or lake, or next to a water pump, fills it. Hold Left Alt on a
-- pump and choose "Fill canteens" to fill every canteen in the satchel at once.
---------------------------------
Config.Water = {
    Rivers = true,                  -- default true (rivers and lakes fill canteens: stand in the water on foot)
    Pumps = true,                   -- default true (water pumps fill canteens too)
    PumpModels = {                  -- default (the game's pump props, from its prop list)
        'p_waterpump01x',             -- hand pump (towns, ranches, camps)
        'p_wellpumpnbx01x',           -- well pump
    },
    PumpDistance = 2.0,             -- default 2.0 (metres from the pump)
    PumpTarget = true,              -- default true (hold Left Alt on a pump: "Fill canteens")
    FillAll = true,                 -- default true (the pump option fills every canteen at once; false = one per use)
}

---------------------------------
-- drunk system (per character, kept in the metadata as 'multi_drunk')
---------------------------------
Config.Drunk = {
    Enabled = true,                 -- default true
    Max = 100,                      -- default 100 (highest drunk level)
    TickSeconds = 30,               -- default 30 (how often the level goes down)
    DecayPerMinute = 1.5,           -- default 1.5 (drunk points lost per minute; 30 points take 20 minutes)
    OfflineDecay = true,            -- default true (time spent logged out sobers too)
    ToleranceReduces = true,        -- default true (a heavy drinker gets less drunk from the same drink, see Config.Addiction)

    -- effects by level: the highest level whose `min` is reached applies
    --   drunkness   game drunk walk and sway, _SET_PED_DRUNKNESS 0.0-1.0 (natives.json: 0.25 slightly, 0.5 moderately, 1.0 very)
    --   postfx      screen effect (ANIMPOSTFX_PLAY name, see README for where each name was seen)
    --   camShake    DRUNK_SHAKE camera sway intensity (0 = none)
    --   aimShake    HAND_SHAKE intensity while aiming (0 = none)
    --   noLockon    true = no aim lock-on (slower, harder aiming)
    --   stumble     % chance per check to stumble and fall while walking or running (0 = never)
    Levels = {
        { min = 10, key = 'tipsy',      drunkness = 0.25, postfx = 'PlayerDrunk01',      camShake = 0.0,  aimShake = 0.1, noLockon = false, stumble = 0 },
        { min = 30, key = 'drunk',      drunkness = 0.5,  postfx = 'PlayerDrunk01',      camShake = 0.15, aimShake = 0.3, noLockon = false, stumble = 0 },
        { min = 55, key = 'very_drunk', drunkness = 1.0,  postfx = 'PlayerDrunkSaloon1', camShake = 0.3,  aimShake = 0.5, noLockon = true,  stumble = 4 },
        { min = 75, key = 'wasted',     drunkness = 1.0,  postfx = 'PlayerDrunkSaloon1', camShake = 0.5,  aimShake = 0.8, noLockon = true,  stumble = 10 },
    },
    StumbleCheckSeconds = 6,        -- default 6 (how often a stumble is rolled while moving on foot)
    StumbleMinSpeed = 1.2,          -- default 1.2 (metres per second; standing players never stumble)
    StumbleRagdollMs = { 1200, 2500 }, -- default { 1200, 2500 } (how long a stumble keeps the player down, min / max)
    CamShakeName = 'DRUNK_SHAKE',   -- default 'DRUNK_SHAKE' (natives.json lists it as a confirmed shake name)
    AimShakeName = 'HAND_SHAKE',    -- default 'HAND_SHAKE' (natives.json lists it as a confirmed shake name)
    NotifyLevels = true,            -- default true (a notification when the player gets tipsy, drunk, very drunk ... and sober again)

    -- blackout at the top
    Blackout = {
        Enabled = true,             -- default true
        At = 95,                    -- default 95 (drunk level that knocks the player out)
        Vomit = true,               -- default true (throw up before passing out)
        VomitDict = 'amb_misc@world_human_vomit@male_a@idle_b', -- default (rsg-consume; dict in redm-info animations.lua)
        VomitClip = 'idle_f',       -- default 'idle_f' (rsg-consume)
        VomitMs = 6000,             -- default 6000
        SleepDict = 'amb_rest@world_human_sleep_ground@arm@male_b@idle_b', -- default (rsg-consume; dict in redm-info animations.lua)
        SleepClip = 'idle_f',       -- default 'idle_f' (rsg-consume)
        FadeOutMs = 3000,           -- default 3000 (screen fades to black)
        BlackSeconds = 20,          -- default 20 (how long the screen stays black: "you wake up later")
        FadeInMs = 4000,            -- default 4000
        PassOutFx = 'PlayerDrunk01_PassOut', -- default (rsg-consume)
        WakeFx = 'PlayerWakeUpDrunk',  -- default (rsg-consume)
        WakeFxMs = 8000,            -- default 8000 (how long the wake-up effect plays)
        WakeLevel = 45,             -- default 45 (drunk level after waking up)
        Hangover = { hunger = -10, thirst = -20, stress = 10 }, -- default (needs change on waking; negative = lower)
        SafetySeconds = 90,         -- default 90 (server wakes the player itself if the client never reports back)
    },
}

---------------------------------
-- addiction (per character and substance, kept in the metadata as 'multi_addiction')
-- level 0-100 rises with each use. At `addictedAt` or more the character is addicted:
--   after `cravingAfter` seconds without it: craving messages now and then;
--   after `withdrawalAfter` seconds: withdrawal (stress up, cores drained, shaky hands, notifications);
--   after `recoverAfter` seconds clean the level drops by `recoverPerHour` each hour (logged out too),
--   and below `addictedAt` the habit is broken.
-- tolerance: at level 100 the item's good effects (stress relief, healing, stamina, drunkenness for
--   alcohol) are cut by this share (0.5 = halved); in between it scales with the level.
---------------------------------
Config.Addiction = {
    Enabled = true,                 -- default true
    TickSeconds = 60,               -- default 60 (how often cravings, withdrawal and recovery are checked)
    NotifyEveryTicks = 5,           -- default 5 (withdrawal message every this many ticks; cravings are random)
    Substances = {
        alcohol = {
            gainPerUse = 3,         -- default 3 (level added per drink; an item may set its own `addiction`)
            addictedAt = 40,        -- default 40
            cravingAfter = 1800,    -- default 1800 (30 minutes)
            withdrawalAfter = 5400, -- default 5400 (90 minutes)
            recoverAfter = 21600,   -- default 21600 (6 hours clean before the level falls)
            recoverPerHour = 4,     -- default 4
            tolerance = 0.5,        -- default 0.5
            cravingChance = 25,     -- default 25 (% chance per tick of a craving message)
            withdrawal = { stress = 2, healthCore = -2, staminaCore = -3, shake = 0.35, postfx = 'PlayerHealthPoorCS' },
        },
        tobacco = {
            gainPerUse = 4, addictedAt = 35, cravingAfter = 1200, withdrawalAfter = 3600,
            recoverAfter = 14400, recoverPerHour = 5, tolerance = 0.4, cravingChance = 30,
            withdrawal = { stress = 3, healthCore = 0, staminaCore = -2, shake = 0.15, postfx = false },
        },
        laudanum = {
            gainPerUse = 8, addictedAt = 30, cravingAfter = 1800, withdrawalAfter = 5400,
            recoverAfter = 43200, recoverPerHour = 3, tolerance = 0.6, cravingChance = 35,
            withdrawal = { stress = 4, healthCore = -4, staminaCore = -4, shake = 0.5, postfx = 'PlayerHealthPoorCS' },
        },
    },
    -- withdrawal effect names: `stress` is added each tick (MULTIhud), `healthCore` / `staminaCore` are added
    -- to the game's inner cores (0-100) each tick, `shake` is HAND_SHAKE while aiming, `postfx` a screen effect
    -- that plays while in withdrawal (false = none).
}

---------------------------------
-- overeating (decided on the server)
-- Eating or drinking past full fills a hidden "stomach": every point of hunger / thirst that
-- would go past FullAt is counted (thirst only by ThirstFactor). The stomach empties slowly
-- by itself. Past QueasyAt a warning; at VomitAt the player throws up (the blackout vomit
-- animation), which empties the stomach: hunger and thirst go down by the amounts below.
---------------------------------
Config.Overeat = {
    Enabled = true,                 -- default true (false = eat and drink as much as you like, as before)
    FullAt = 100,                   -- default 100 (hunger / thirst value that counts as full; 95 makes it stricter)
    CountHunger = true,             -- default true (food past full counts)
    CountThirst = true,             -- default true (drink past full counts)
    ThirstFactor = 0.5,             -- default 0.5 (a point of thirst past full counts half: water sits lighter than stew)
    DigestPerMinute = 5,            -- default 5 (overfull points the stomach empties by itself each minute)
    WarnFull = true,                -- default true (a "you are full" notification when something goes past full)
    QueasyAt = 25,                  -- default 25 (overfull points for the "one more bite" warning; 0 = no warning)
    VomitAt = 40,                   -- default 40 (overfull points that make the player throw up)
    VomitDelayMs = 1500,            -- default 1500 (wait after the eating / drinking animation before throwing up)
    VomitMs = 6000,                 -- default 6000 (how long the vomit animation plays; no other use in that time)
    VomitDict = 'amb_misc@world_human_vomit@male_a@idle_b', -- default (same as Config.Drunk.Blackout: rsg-consume; dict in redm-info animations.lua)
    VomitClip = 'idle_f',           -- default 'idle_f' (rsg-consume)
    HungerLoss = 30,                -- default 30 (hunger taken away by throwing up)
    ThirstLoss = 20,                -- default 20 (thirst taken away by throwing up)
    StressAdd = 5,                  -- default 5 (stress added by throwing up; 0 = none)
    Sober = 0,                      -- default 0 (drunk level removed by throwing up; 0 = none)
}

---------------------------------
-- screen effects from smoking (client)
-- An item gets the preset named by its own `smokeFx` field (config/consumables.lua; false = none),
-- else the preset its animation has in ByAnim. Mouth smoking plays it when lit and again on every puff.
-- Preset fields:
--   postfx       screen effect name (ANIMPOSTFX_PLAY) or false
--   strength     0.0-1.0 (_ANIMPOSTFX_SET_STRENGTH, femga natives.json: "strength 0.0f - 1.0f")
--   seconds      how long it lasts (a puff while it runs starts the time again)
--   camShake     camera sway intensity (Config.Drunk.CamShakeName = DRUNK_SHAKE; 0 = none)
--   slowWalk     true = no running or sprinting while it lasts (SET_PED_MAX_MOVE_BLEND_RATIO 1.0 = walk)
--   loco         walk base while it lasts (_SET_PED_DESIRED_LOCO_FOR_MODEL; names from its natives.json
--                comment, e.g. 'lost_man', 'war_veteran'; false = keep the normal walk)
--   motion       walk motion type on top of it (_SET_PED_DESIRED_LOCO_MOTION_TYPE), e.g. 'injured_general'
--                for a limp (with loco = 'default'); false = none
-- Effect names and where they were seen working:
--   PlayerDrunk01         rsg-consume and MULTIconsumables' own drunk levels
--   PlayerDrunkAberdeen   RINGOspiritblends (a working script on the owner's server)
--   PlayerDrugsPoisonWell RINGOspiritblends
--   PlayerHealthPoorCS    rsg-consume
---------------------------------
Config.SmokeFx = {
    Enabled = true,                 -- default true (false = no smoking screen effects at all)
    ByAnim = {                      -- animation key = preset (items without their own `smokeFx`)
        smoke_cigarette = 'tobacco',  -- default 'tobacco'
        smoke_cigar = 'tobacco',      -- default 'tobacco'
        smoke_pipe = 'tobacco',       -- default 'tobacco'
    },
    Presets = {
        -- tobacco: a light, short head rush (set postfx = false to turn it off)
        tobacco = { postfx = 'PlayerDrunkAberdeen',   strength = 0.25, seconds = 8,   camShake = 0.0,  slowWalk = false, loco = false },
        -- example drug presets (used by the example drug items, config/consumables_library.lua)
        opium   = { postfx = 'PlayerDrugsPoisonWell', strength = 0.8,  seconds = 90,  camShake = 0.25, slowWalk = true,  loco = 'default', motion = 'injured_general' },
        hemp    = { postfx = 'PlayerDrunk01',         strength = 0.5,  seconds = 60,  camShake = 0.1,  slowWalk = false, loco = false },
        peyote  = { postfx = 'PlayerDrugsPoisonWell', strength = 1.0,  seconds = 120, camShake = 0.4,  slowWalk = true,  loco = 'lost_man' },
    },
}

---------------------------------
-- smoking with the cigarette / cigar / pipe in the mouth (client; puffs are checked on the server)
-- In 'mouth' mode the item is lit and put between the teeth: the player keeps walking, riding and
-- shooting. Tap PuffKey for a puff (short upper-body animation), hold it to move the smoke between
-- mouth and hand, hold PutOutKey to put it out. Each puff gives (the item's stress relief / puffs);
-- the other effects (cores, habit) apply when it is lit. It burns out after burnSeconds.
---------------------------------
Config.Smoking = {
    Enabled = true,                 -- default true (false = every smoke item plays its old animation / scenario)
    Mode = {                        -- 'mouth', or 'old' = the animation / scenario in config/anims.lua
        smoke_cigarette = 'mouth',    -- default 'mouth' ('old' = WORLD_HUMAN_SMOKE scenario as before)
        smoke_cigar = 'mouth',        -- default 'mouth' ('old' = WORLD_HUMAN_SMOKE_CIGAR scenario as before)
        smoke_pipe = 'old',           -- default 'old' (the standing pipe animation; 'mouth' = pipe in the teeth)
    },
    PuffKey = 'U',                  -- default 'U' (MULTIcore shared/keybinds.lua name: tap = puff, hold = mouth / hand)
    PutOutKey = 'X',                -- default 'X' (MULTIcore shared/keybinds.lua name: hold to put it out)
    HoldMs = 700,                   -- default 700 (how long a key must be held to count as held)
    Commands = {                    -- chat commands doing the same (false = no command)
        puff = 'puff',                -- default 'puff'
        hand = 'smokehand',           -- default 'smokehand' (mouth <-> hand)
        out = 'putout',               -- default 'putout'
    },
    PuffFlag = 30,                  -- default 30 (upper body only, the player keeps moving; [server] working smoke script)
    PuffOnMount = true,             -- default true (puff in the saddle)
    PuffWhileAiming = false,        -- default false (no puff while aiming; aiming stops a puff)
    StartIn = 'mouth',              -- default 'mouth' (where it sits when lit: 'mouth' or 'hand')
    Help = true,                    -- default true (a notification with the keys when lit)
    OutInWater = true,              -- default true (swimming puts it out)
    DropOnOut = true,               -- default true (a put-out smoke falls to the ground and is removed after DropSeconds)
    DropSeconds = 5,                -- default 5
    PuffSlackMs = 400,              -- default 400 (server: a puff may come this much sooner than the puff animation allows)
    -- a breath of smoke after a puff (looped particle at the mouth for Ms). OFF by default: the
    -- effect is real ([server] RINGOmoonshine chimney smoke, asset 'core') but it is not made for
    -- a mouth; check the look in game before turning it on.
    Exhale = {
        Enabled = false,              -- default false
        Asset = 'core',               -- default 'core' (particle asset)
        Name = 'ent_amb_smoke',       -- default 'ent_amb_smoke' (particle effect)
        Scale = 0.08,                 -- default 0.08
        Ms = 1500,                    -- default 1500 (how long it runs)
        Pos = { 0.0, 0.12, 0.0 },     -- default { 0.0, 0.12, 0.0 } (offset from the head bone)
    },
    -- per kind: prop (redm-info objects.lua), seconds it burns, puffs it has, where it sits
    -- (bone + offset + rotation) in the mouth and in the hand, and the puff animation.
    -- Bones 'skel_head', 'SKEL_R_Finger12', 'SKEL_R_Finger13' are used by working scripts ([server]).
    -- There is no confirmed mouth or jaw bone, so the mouth spot is an offset from the head bone.
    Kinds = {
        cigarette = {
            prop = 'p_cigarette01x',  -- [redm-info objects.lua]
            burnSeconds = 240,        -- default 240 (4 minutes)
            puffs = 8,                -- default 8
            mouth = { bone = 'skel_head', pos = { -0.017, 0.1, -0.01 }, rot = { 0.0, 90.0, -90.0 } },        -- [server] offsets
            hand = { bone = 'SKEL_R_Finger13', pos = { 0.017, -0.01, -0.01 }, rot = { 0.0, 120.0, 10.0 } },  -- [server] offsets
            puff = { dict = 'amb_rest@world_human_smoking@nervous_stressed@male_b@idle_a', clip = 'idle_a', ms = 3200 }, -- dict [redm-info]; clip [server]
            puffFemale = { dict = 'amb_rest@world_human_smoking@female_b@idle_a', clip = 'idle_b', ms = 4300 },         -- dict [redm-info]; clip [server]
        },
        cigar = {
            prop = 'p_cigar01x',      -- [redm-info objects.lua] (p_cigarlit01x, a lit cigar, is listed too)
            burnSeconds = 600,        -- default 600 (10 minutes)
            puffs = 12,               -- default 12
            mouth = { bone = 'skel_head', pos = { -0.02, 0.11, -0.01 }, rot = { 0.0, 90.0, -90.0 } },         -- UNVERIFIED offsets (the cigarette's, a little further out)
            hand = { bone = 'SKEL_R_Finger12', pos = { 0.01, -0.005, 0.0155 }, rot = { 0.024, 300.0, -40.0 } }, -- [server] offsets
            puff = { dict = 'amb_rest@world_human_smoke_cigar@male_a@idle_b', clip = 'idle_d', ms = 5000 },   -- dict [redm-info]; clip [server]
            puffFemale = false,       -- no female cigar dict in redm-info: women use the same clip
        },
        pipe = {
            prop = 'p_pipe01x',       -- [redm-info objects.lua]
            burnSeconds = 360,        -- default 360 (6 minutes)
            puffs = 10,               -- default 10
            mouth = { bone = 'skel_head', pos = { -0.01, 0.1, -0.03 }, rot = { 0.0, 90.0, -90.0 } },          -- UNVERIFIED offsets
            hand = { bone = 'SKEL_R_Finger13', pos = { 0.005, -0.045, 0.0 }, rot = { -170.0, 10.0, -15.0 } }, -- [server] offsets (same as the pipe animation)
            puff = { dict = 'amb_rest@world_human_smoking@male_b@idle_a', clip = 'idle_a', ms = 6000 },       -- dict [redm-info]; clip [server] (a long clip, cut after ms)
            puffFemale = false,
        },
    },
}
