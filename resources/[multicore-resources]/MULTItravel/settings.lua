-- ============================================================
-- MULTItravel :: values an admin can change in game (MULTIadmin, Settings page)
-- The values in config.lua and config/*.lua are the defaults; a value changed in
-- game is kept by MULTIcore (table multicore_settings) and applied live.
-- Labels: locales/*.lua. The ferry timetable is not here on purpose: changing it
-- while the ferry runs would move the ferry; change it in config/ferry.lua.
-- ============================================================

MCSettings.Register({
    { key = 'MULTItravel.PriceMultiplier', type = 'number', default = Config.PriceMultiplier or 1.0, min = 0.1, max = 10.0, step = 0.05, unit = 'x', client = true,
      label = 'set_price_multiplier', category = 'setcat_prices',
      apply = function(v) Config.PriceMultiplier = v end },
    { key = 'MULTItravel.CoachBasePrice', type = 'number', default = Config.Coach.BasePrice or 0.5, min = 0.0, max = 100.0, step = 0.05, client = true,
      label = 'set_coach_base', category = 'setcat_prices',
      apply = function(v) Config.Coach.BasePrice = v end },
    { key = 'MULTItravel.CoachPricePerKm', type = 'number', default = Config.Coach.PricePerKm or 1.0, min = 0.0, max = 100.0, step = 0.05, client = true,
      label = 'set_coach_per_km', category = 'setcat_prices',
      apply = function(v) Config.Coach.PricePerKm = v end },
    { key = 'MULTItravel.FerryPricePerLeg', type = 'number', default = Config.Ferry.PricePerLeg or 1.0, min = 0.0, max = 100.0, step = 0.05, client = true,
      label = 'set_ferry_per_leg', category = 'setcat_prices',
      apply = function(v) Config.Ferry.PricePerLeg = v end },
    { key = 'MULTItravel.CoachCooldown', type = 'number', integer = true, default = Config.Coach.CooldownSeconds or 30, min = 0, max = 3600, step = 5, unit = 'set_unit_sec',
      label = 'set_coach_cooldown', category = 'setcat_coach',
      apply = function(v) Config.Coach.CooldownSeconds = v end },
    { key = 'MULTItravel.CoachAllowSkip', type = 'bool', default = Config.Coach.AllowSkip ~= false, client = true,
      label = 'set_coach_skip', category = 'setcat_coach',
      apply = function(v) Config.Coach.AllowSkip = v end },
    { key = 'MULTItravel.CoachShare', type = 'bool', default = Config.Coach.ShareRides ~= false,
      label = 'set_coach_share', category = 'setcat_coach',
      apply = function(v) Config.Coach.ShareRides = v end },
})
