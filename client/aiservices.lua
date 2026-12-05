-- dps_core: the game's own emergency services.
--
-- GTA sends its own police after a player who breaks the law: wanted stars, cruisers, road
-- blocks, helicopters, SWAT. On a role play server the police are players, so that response is
-- off. The game's ambulance and fire engine still come to a scene.
--
-- One setting, a replicated convar in server.cfg:
--
--   setr dps:aiPolice 0    -- no police response and no wanted stars (the default)
--   setr dps:aiPolice 1    -- the game's police respond as in single player
--
-- Ambulance and fire are not touched by either value.

-- The game's dispatch services that are police or military, by their number.
local POLICE_SERVICES <const> = {
    1,  -- police cars
    2,  -- police helicopter
    4,  -- SWAT cars
    6,  -- police on foot
    7,  -- police vehicle request
    8,  -- road blocks
    9,  -- police waiting at a pulled-over car
    10, -- police cruising nearby
    12, -- SWAT helicopter
    13, -- police boat
    14, -- army
}

local CHECK_EVERY_MS <const> = 5000

local function policeOn()
    return GetConvarInt('dps:aiPolice', 0) == 1
end

---Applies the setting. The game can switch services back on (a mission script, a new session),
---so this runs again every few seconds. Each call is cheap.
local function apply()
    local on = policeOn()

    for _, service in ipairs(POLICE_SERVICES) do
        EnableDispatchService(service, on)
    end

    if not on then
        SetMaxWantedLevel(0)
        local player = PlayerId()
        if GetPlayerWantedLevel(player) ~= 0 then
            ClearPlayerWantedLevel(player)
            SetPlayerWantedLevelNow(player, false)
        end
    else
        SetMaxWantedLevel(5)
    end
end

CreateThread(function()
    while true do
        apply()
        Wait(CHECK_EVERY_MS)
    end
end)
