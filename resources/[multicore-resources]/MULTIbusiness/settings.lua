-- ============================================================
-- MULTIbusiness :: values an admin can change in game (MULTIadmin, Settings page)
-- The values in config.lua are the defaults; a value changed in game is kept by
-- MULTIcore (table multicore_settings) and applied live. Labels: locales/*.lua.
-- ============================================================

MCSettings.Register({
    { key = 'MULTIbusiness.MaxPerCharacter', type = 'number', integer = true, default = Config.MaxPerCharacter, min = 0, max = 20, step = 1,
      label = 'set_max_per_character', category = 'setcat_owning',
      apply = function(v) Config.MaxPerCharacter = v end },
    { key = 'MULTIbusiness.SellBackPercent', type = 'number', integer = true, default = Config.SellBackPercent, min = 0, max = 100, step = 5, unit = '%',
      label = 'set_sell_back', category = 'setcat_owning',
      apply = function(v) Config.SellBackPercent = v end },
    { key = 'MULTIbusiness.UpkeepEnabled', type = 'bool', default = Config.Upkeep.Enabled == true,
      label = 'set_upkeep_enabled', category = 'setcat_upkeep',
      apply = function(v) Config.Upkeep.Enabled = v end },
    { key = 'MULTIbusiness.UpkeepAmount', type = 'number', default = Config.Upkeep.Amount, min = 0, max = 10000, step = 0.5, unit = '$',
      label = 'set_upkeep_amount', category = 'setcat_upkeep',
      apply = function(v) Config.Upkeep.Amount = v end },
    { key = 'MULTIbusiness.UpkeepGraceDays', type = 'number', integer = true, default = Config.Upkeep.GraceDays, min = 0, max = 60, step = 1, unit = 'set_unit_days',
      label = 'set_upkeep_grace', category = 'setcat_upkeep',
      apply = function(v) Config.Upkeep.GraceDays = v end },
    { key = 'MULTIbusiness.NpcEnabled', type = 'bool', default = Config.NpcSales.Enabled == true,
      label = 'set_npc_enabled', category = 'setcat_npc',
      apply = function(v) Config.NpcSales.Enabled = v end },
    { key = 'MULTIbusiness.NpcChance', type = 'number', integer = true, default = Config.NpcSales.Chance, min = 0, max = 100, step = 1, unit = '%',
      label = 'set_npc_chance', category = 'setcat_npc',
      apply = function(v) Config.NpcSales.Chance = v end },
    { key = 'MULTIbusiness.NpcMaxPerHour', type = 'number', integer = true, default = Config.NpcSales.MaxPerHour, min = 0, max = 60, step = 1,
      label = 'set_npc_max_hour', category = 'setcat_npc',
      apply = function(v) Config.NpcSales.MaxPerHour = v end },
    { key = 'MULTIbusiness.NpcPriceCap', type = 'number', default = Config.NpcSales.PriceCap, min = 0.1, max = 3.0, step = 0.05, unit = 'x',
      label = 'set_npc_price_cap', category = 'setcat_npc',
      apply = function(v) Config.NpcSales.PriceCap = v end },
})
