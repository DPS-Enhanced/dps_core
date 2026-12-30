fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'dps_core'
author 'DPS Enhanced'
description 'The DPS service layer: one way to raise a dispatch call, hand out vehicle keys, move items, read fuel, read injuries, report what happened and keep a department account, so DPS resources never name the script underneath.'
version '0.10.0'
repository 'https://github.com/DPS-Enhanced/dps_core'
license 'GPL-3.0-or-later'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/injuries.lua',
    'shared/postal.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/accounts.lua',
    'server/hud.lua',
    'server/log.lua',
    'server/netids.lua',
    'server/record.lua',
    'server/clock.lua',
    'server/postal.lua',
}

client_scripts {
    'client/log.lua',
    'client/record.lua',
    'client/main.lua',
    'client/hud.lua',
    'client/unstick.lua',
    'client/indoors.lua',
    'client/postal.lua',
    'client/aiservices.lua',
    'client/frames.lua',
    'client/clock.lua',
}

-- The postal codes. Listed so a player's game can read the file as well as the server.
files {
    'data/postals.json',
    'data/timecycle_dps.xml',
}

-- The light setting that turns the sun and the moon off inside a shell (client/indoors.lua).
data_file 'TIMECYCLEMOD_FILE' 'data/timecycle_dps.xml'

-- dps_hud is not listed on purpose. The way out (client/unstick.lua) lives here and must keep
-- working when the HUD is off or broken. The HUD calls do nothing while the HUD is not running.
dependencies {
    'ox_lib',
    'qbx_core',
}
