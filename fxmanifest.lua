fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'dps_core'
author 'DPS Enhanced'
description 'The DPS service layer: one way to raise a dispatch call, hand out vehicle keys, move items, read fuel, read injuries, report what happened and keep a department account, so DPS resources never name the script underneath.'
version '0.7.0'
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
    'server/log.lua',
}

client_scripts {
    'client/log.lua',
    'client/main.lua',
    'client/hud.lua',
    'client/unstick.lua',
}

-- dps_hud is not listed on purpose. The way out (client/unstick.lua) lives here and must keep
-- working when the HUD is off or broken. The HUD calls do nothing while the HUD is not running.
dependencies {
    'ox_lib',
    'qbx_core',
}
