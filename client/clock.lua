-- dps_core: tells the server what time this player sees (server/clock.lua).
--
-- When they come in, when somebody sets another time, and once a minute. Not while they are inside:
-- the clock may be held there (client/indoors.lua).

local LOOK <const> = 1500
local AGAIN <const> = 60000

CreateThread(function()
    local told, toldAt
    while true do
        if LocalPlayer.state.isLoggedIn and not exports.dps_core:WeatherHeld() then
            local now, minutes = GetGameTimer(), GetClockHours() * 60 + GetClockMinutes()
            local function apart(from) return math.abs((minutes - from + 720) % 1440 - 720) end
            -- nothing to say when it ran on as it should, or stood still
            if not toldAt or now - toldAt >= AGAIN or apart(told + (now - toldAt) / 2000) > 5 and apart(told) > 5 then
                told, toldAt = minutes, now
                TriggerServerEvent('dps_core:clock', minutes)
            end
        end
        Wait(LOOK)
    end
end)
