-- dps_core: no weather inside.
--
-- A housing shell is a prop, so the game thinks a player standing in one is outdoors and lets
-- the rain fall on them. House and room scripts already say when a player goes in and comes out,
-- with the two events every housing script uses:
--
--   qb-weathersync:client:DisableSync     going inside (an hour may be given, to hold the clock there)
--   qb-weathersync:client:EnableSync      back outside
--
-- This file answers them. Inside: clear weather and no rain, for that player only. Outside: the
-- weather and the clock go back to whatever the world is doing.
--
-- Scripts can ask more than once (the house, then a room in it), so the asks are counted and the
-- weather only comes back when the last one lets go.

local holds = 0
local clockHeld = false

local function inside(hour)
    holds = holds + 1
    if type(hour) == 'number' and hour >= 0 and hour <= 23 then
        NetworkOverrideClockTime(math.floor(hour), 0, 0)
        clockHeld = true
    end
    if holds > 1 then return end
    SetOverrideWeather('CLEAR')
    SetRainLevel(0.0)
    print('[dps_core] weather held: inside')
end

local function outside()
    if holds == 0 then return end
    holds = holds - 1
    if holds > 0 then return end
    ClearOverrideWeather()
    SetRainLevel(-1.0)
    if clockHeld then
        NetworkClearClockTimeOverride()
        clockHeld = false
    end
    print('[dps_core] weather given back: outside')
end

RegisterNetEvent('qb-weathersync:client:DisableSync', inside)
RegisterNetEvent('qb-weathersync:client:EnableSync', outside)

-- The way out also lets the weather go, so a script that failed inside cannot leave it held.
AddEventHandler('dps_core:unstick', function()
    if holds > 0 then holds = 1 outside() end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and holds > 0 then holds = 1 outside() end
end)

---Whether the weather is held because the player is inside.
exports('WeatherHeld', function() return holds > 0 end)
