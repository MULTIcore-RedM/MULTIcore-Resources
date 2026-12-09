-- ============================================================
-- MULTIpoker :: values an admin can change in game (MULTIadmin, Settings page)
-- The values in config.lua are the defaults; a value changed in game is kept by
-- MULTIcore (table multicore_settings) and applied live. Labels: locales/*.lua.
-- A change counts from the next turn or the next pot.
-- ============================================================

MCSettings.Register({
    { key = 'MULTIpoker.TurnSeconds', type = 'number', integer = true, default = Config.TurnSeconds, min = 10, max = 120, step = 5, unit = 'set_unit_sec',
      label = 'set_turn_seconds', category = 'setcat_poker',
      apply = function(v) Config.TurnSeconds = v end },
    { key = 'MULTIpoker.RakePercent', type = 'number', default = Config.Rake.Percent or 0, min = 0, max = 10, step = 0.5, unit = '%',
      label = 'set_rake_percent', category = 'setcat_poker',
      apply = function(v) Config.Rake.Percent = v end },
    { key = 'MULTIpoker.RakeCap', type = 'number', default = Config.Rake.Cap or 0, min = 0, max = 100, step = 0.25, unit = '$',
      label = 'set_rake_cap', category = 'setcat_poker',
      apply = function(v) Config.Rake.Cap = v end },
})
