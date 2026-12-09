fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

name 'MULTIpoker'
author 'RINGO (RINGOscripting)'    -- founder of MULTIcore
description 'Texas Hold\'em poker for MULTIcore: players play each other for cash at the saloon tables. GPL v3.'
version '0.1.0'
license 'GPL-3.0'

ui_page 'html/index.html'

shared_scripts {
    '@ox_lib/init.lua',
    '@MULTIcore/shared/i18n.lua',
    'config.lua',
    'locales/*.lua',
    'shared/seats.lua',             -- which chair each seat number uses
    '@MULTIcore/lib/settings.lua',  -- values an admin can change in game (MULTIadmin, Settings page)
    'settings.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/hand.lua',     -- hand evaluator, pots and splits (plain functions)
    'server/main.lua',     -- tables, seats, chips, the game, exports
}

client_scripts {
    '@MULTIcore/lib/interact.lua',  -- MULTItarget / prompt helper (Config.Interact)
    'client/main.lua',     -- targets / prompts, finding the tables, sitting, the table screen
}

files {
    'html/index.html',
    'html/app.js',
    'html/style.css',
    'html/custom.css',
}

dependencies {
    'MULTItarget',   -- MULTIcore's target system (every MULTI script needs it)
    'oxmysql',
    'ox_lib',
    'MULTIcore',
    'MULTIinventory',
}
