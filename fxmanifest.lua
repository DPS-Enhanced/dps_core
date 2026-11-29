fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'dps_core'
author 'DPS Enhanced'
description 'The DPS service layer: one way to raise a dispatch call, hand out vehicle keys, move items, read fuel and read injuries, so DPS resources never name the script underneath.'
version '0.2.1'
repository 'https://github.com/DPS-Enhanced/dps_core'
license 'GPL-3.0-or-later'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/injuries.lua',
}

server_script 'server/main.lua'
client_script 'client/main.lua'

dependencies {
    'ox_lib',
    'qbx_core',
}
