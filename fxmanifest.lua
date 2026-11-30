fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'dps_core'
author 'DPS Enhanced'
description 'The DPS service layer: one way to raise a dispatch call, hand out vehicle keys, move items, read fuel, read injuries, report what happened and keep a department account, so DPS resources never name the script underneath.'
version '0.5.0'
repository 'https://github.com/DPS-Enhanced/dps_core'
license 'GPL-3.0-or-later'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/injuries.lua',
}

server_scripts {
    'server/main.lua',
    'server/accounts.lua',
    'server/hud.lua',
}

client_scripts {
    'client/main.lua',
    'client/hud.lua',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'dps_hud',
}
