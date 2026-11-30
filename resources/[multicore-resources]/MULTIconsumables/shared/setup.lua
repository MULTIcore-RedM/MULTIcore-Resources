-- ============================================================
-- MULTIconsumables :: shared helpers (loaded after config.lua and config/*.lua)
-- ============================================================

-- example drugs (config/consumables_library.lua): only when switched on
local ex = Config.DrugExamples
if type(ex) == 'table' and ex.Enabled then
    Config.Consumables = Config.Consumables or {}
    Config.NewItems = Config.NewItems or {}
    for name, def in pairs(ex.Consumables or {}) do
        if Config.Consumables[name] == nil then Config.Consumables[name] = def end
    end
    for name, def in pairs(ex.Items or {}) do
        if Config.NewItems[name] == nil then Config.NewItems[name] = def end
    end
end

--- The animation key an item really uses: a smoke animation turns into its mouth version
--- when Config.Smoking says 'mouth'. Server and client both call this.
function MCAnimKey(animKey)
    local S = Config.Smoking
    if type(animKey) == 'string' and S and S.Enabled and S.Mode and S.Mode[animKey] == 'mouth' then
        local mouthKey = animKey .. '_mouth'
        local a = Config.Anims[mouthKey]
        if a and a.kind == 'mouth' and S.Kinds and S.Kinds[a.smoke] then return mouthKey end
    end
    return animKey
end

--- The screen effect preset for an item (or nil).
function MCSmokeFxFor(def, animKey)
    local F = Config.SmokeFx
    if not F or not F.Enabled or type(def) ~= 'table' then return nil end
    local key = def.smokeFx
    if key == false then return nil end
    if key == nil then key = F.ByAnim and F.ByAnim[animKey or def.anim] end
    return key and F.Presets and F.Presets[key] or nil
end
