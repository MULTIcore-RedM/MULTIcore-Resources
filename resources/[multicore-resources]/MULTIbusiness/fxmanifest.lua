fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

name 'MULTIbusiness'
author 'RINGO (RINGOscripting)'    -- founder of MULTIcore
description 'Player-owned shops for MULTIcore: buy a storefront, stock it from your satchel, set prices and buy orders, hire staff. GPL v3.'
version '0.1.0'
license 'GPL-3.0'

ui_page 'html/index.html'

shared_scripts {
    '@ox_lib/init.lua',
    '@MULTIcore/shared/i18n.lua',
    'config.lua',
    'config/*.lua',
    'locales/*.lua',
    '@MULTIcore/lib/settings.lua', -- values an admin can change in game (MULTIadmin, Settings page)
    'settings.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',     -- shops, till, stock, buy orders, staff, upkeep, NPC sales, exports
}

client_scripts {
    '@MULTIcore/lib/interact.lua',  -- MULTItarget / prompt helper (Config.Interact)
    'client/main.lua',     -- prompts / targets, blips, shop screen, manage screen, offers
}

files {
    'html/index.html',
    'html/app.js',
    'html/manage.js',
    'html/style.css',
    'html/manage.css',
    'html/custom.css',
}

dependencies {
    'MULTItarget',   -- MULTIcore's target system (every MULTI script needs it)
    'oxmysql',
    'ox_lib',
    'MULTIcore',
    'MULTIinventory',
}
