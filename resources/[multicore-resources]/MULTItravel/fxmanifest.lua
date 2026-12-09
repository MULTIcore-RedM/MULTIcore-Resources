fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

name 'MULTItravel'
author 'RINGO (RINGOscripting)'    -- founder of MULTIcore
description 'Travel for MULTIcore: paid stagecoach rides between towns and a timetabled ferry Blackwater - Rhodes - Saint Denis. GPL v3.'
version '0.1.0'
license 'GPL-3.0'

ui_page 'html/index.html'

shared_scripts {
    '@ox_lib/init.lua',
    '@MULTIcore/shared/i18n.lua',
    'config.lua',
    'config/*.lua',
    'locales/*.lua',
    'shared/main.lua',              -- distances, prices, the ferry timetable (same on server and client)
    '@MULTIcore/lib/settings.lua',  -- values an admin can change in game (MULTIadmin, Settings page)
    'settings.lua',
}

server_scripts {
    'server/main.lua',     -- checks, money, notify, /travelpos
    'server/coach.lua',    -- tickets and coach trips
    'server/ferry.lua',    -- ferry clock, tickets, boarding and arrivals
}

client_scripts {
    '@MULTIcore/lib/interact.lua',  -- MULTItarget / prompt helper (Config.Interact)
    'client/main.lua',     -- agents, blips, prompts / targets, the travel screen, fades
    'client/coach.lua',    -- the coach ride
    'client/ferry.lua',    -- the ferry ride, dock countdown, ferry boat for looks
}

files {
    'html/index.html',
    'html/app.js',
    'html/style.css',
    'html/custom.css',
}

dependencies {
    'MULTItarget',   -- MULTIcore's target system (every MULTI script needs it)
    'ox_lib',
    'MULTIcore',
    'MULTIinventory',
}
