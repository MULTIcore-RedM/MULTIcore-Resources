Config = {}

Config.Locale = ''                  -- '' = MULTIcore's language (MULTIcore/config_multi.lua); or e.g. 'de'

Config.SpawnDistance = 80.0         -- default 80.0 (an NPC appears when a player is this close, and goes away beyond it)
Config.CheckEveryMs  = 1000         -- default 1000 (how often distances are checked)
Config.SnapToGround  = true         -- default true (puts each NPC on the ground under its coords, so z does not have to be exact)

-- In game:  /npccoords        prints a ready line with your position and heading (F8 console) to paste below
--           /npctest <model>  shows that model in front of you for 30 seconds (only you see it)
Config.CoordsCommand = 'npccoords'  -- '' turns it off
Config.TestCommand   = 'npctest'    -- '' turns it off
Config.TestSeconds   = 30

-- Defaults for every NPC below (each NPC can set its own value to override)
Config.Defaults = {
    frozen     = true,              -- stays exactly where it is put
    invincible = true,              -- cannot be hurt or killed
    ignore     = true,              -- does not react to players, shots or other events
}

--[[
Every NPC is one line. Only model and coords are needed:

    { model = 'U_M_M_NbxGeneralStoreOwner_01', coords = vector4(-324.32, 803.6, 117.88, 280.0) },

model    : any ped model name (the game's skin name), e.g. 'A_M_M_ValFarmer_01', 'U_F_M_RhdNudeWoman_01', 'A_C_Horse_Arabian_White'
coords   : vector4(x, y, z, heading). Stand where it should be and type /npccoords to get this.

Optional, per NPC:
outfit   : a number: the model's outfit preset (0, 1, 2 ...). Leave it out for a random outfit of that model.
scenario : a scenario name, e.g. 'WORLD_HUMAN_SMOKE', 'WORLD_HUMAN_LEAN_WALL_LEFT', 'PROP_HUMAN_SEAT_CHAIR'
anim     : { dict = 'amb_misc@world_human_drink@male_a@idle_a', name = 'idle_a' } (loops)
frozen / invincible / ignore : true or false, to change the defaults above for this NPC
]]
Config.Npcs = {
    -- examples (remove the -- in front of a line to use it, or write your own):
    -- { model = 'U_M_M_NbxGeneralStoreOwner_01', coords = vector4(-324.32, 803.6, 117.88, 280.0) },
    -- { model = 'A_M_M_ValFarmer_01', coords = vector4(-283.6, 801.4, 119.39, 190.0), scenario = 'WORLD_HUMAN_SMOKE' },
}
