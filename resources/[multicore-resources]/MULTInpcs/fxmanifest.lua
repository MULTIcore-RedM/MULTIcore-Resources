fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

name 'MULTInpcs'
author 'RINGO (RINGOscripting)'    -- founder of MULTIcore
license 'GPL-3.0-or-later'
description 'Put any NPC anywhere: a model name and coordinates in config.lua. Standing, frozen, with a scenario or an animation.'
version '1.0.0'

shared_scripts {
    '@MULTIcore/shared/i18n.lua',   -- _L (MULTIcore's shared language helper)
    'config.lua',
    'locales/*.lua',
}

client_scripts {
    'client/main.lua',
}
