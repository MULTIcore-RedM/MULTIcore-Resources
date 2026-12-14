fx_version 'cerulean'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
game 'rdr3'

lua54 'yes'

name 'MULTIlottery'
author 'Phil (original phils-lottery, from Markus Mueller\'s VORP lottery); MULTIcore by RINGO (RINGOscripting)'
description 'Lottery for MULTIcore: ticket sellers in five towns, timed draws, a growing jackpot, rollover and claimable winnings.'
version '1.0.0'
license 'GPL-3.0-or-later'

shared_scripts {
    '@ox_lib/init.lua',
    '@MULTIcore/shared/i18n.lua',  -- _L / _LT / _LCode
    'config.lua',
    'locales/*.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/lottery.css',
    'html/lottery.js',
    'html/custom.css',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'MULTIcore',
    'MULTItarget',
}
