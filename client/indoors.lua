-- dps_core: no weather and no sun inside.
--
-- A housing shell is a prop, so the game thinks a player standing in one is outdoors. It lets the
-- rain fall on them, and it lets the sun and the moon shine straight through the walls and roof.
-- House and room scripts already say when a player goes in and comes out, with the two events
-- every housing script uses:
--
--   qb-weathersync:client:DisableSync     going inside (a daytime hour may be given, for a photo booth)
--   qb-weathersync:client:EnableSync      back outside
--
-- This file answers them. Inside: clear weather, no rain, no sun or moon, and no daylight from the
-- sky, for that player only. A soft warm light that is the same at noon and at midnight takes the
-- sky's place, so a shell with no lamps is not black. The shell's own lamps and lit windows are not
-- touched. Outside: the weather, the
-- light and the clock go back to whatever the world is doing.
--
-- An ask that names a daytime hour (6 to 19) wants that daylight, as the photo booths do, so the
-- sun is left on for it and the clock is held there. For any other ask the clock is left alone.
--
-- Scripts can ask more than once (the house, then a room in it), so the asks are counted and
-- everything only comes back when the last one lets go.

-- The light setting in data/timecycle_dps.xml that turns the sun, the moon and the daylight off.
local SEALED <const> = 'dps_sealed'

local holds = 0
local darkHolds = 0
local heldHour = nil
local clockToken = 0

---Whether an ask wants the sun, the moon and the daylight off: every ask but one for a daytime hour.
local function wantsDark(hour)
    return type(hour) ~= 'number' or hour < 6 or hour >= 20
end

---Holds the clock at an hour until it is let go. The game pulls the clock back to the world's
---time by itself, so it is set again every frame; set less often, the light blinks between the
---two (seen 20 Dec 2026 with one set a second).
local function holdClock(hour)
    heldHour = math.floor(hour)
    clockToken = clockToken + 1
    local my = clockToken
    CreateThread(function()
        while heldHour and clockToken == my do
            NetworkOverrideClockTime(heldHour, 0, 0)
            Wait(0)
        end
    end)
end

local function freeClock()
    if not heldHour then return end
    heldHour = nil
    clockToken = clockToken + 1
    NetworkClearClockTimeOverride()
end

---Writes to the game log when the seal is not what it should be: the light setting missing or
---taken out of its slot, or the clock away from the held hour. One line per change, so a fight
---between two scripts shows as a run of lines.
local function watch()
    CreateThread(function()
        local own = GetTimecycleModifierIndexByName(SEALED)
        print(('[dps_core] seal check: light setting %s is number %d, clock at %02d:%02d'):format(SEALED, own, GetClockHours(), GetClockMinutes()))
        local lastSlot, lastHour, lines = nil, nil, 0
        while holds > 0 and lines < 40 do
            local slot = darkHolds > 0 and GetExtraTimecycleModifierIndex() or own
            local clock = heldHour and GetClockHours() or heldHour
            if slot ~= lastSlot or clock ~= lastHour then
                if slot ~= own or clock ~= heldHour then
                    lines = lines + 1
                    print(('[dps_core] seal check: slot holds %s (ours is %d), clock hour %s (held %s)'):format(tostring(slot), own, tostring(clock), tostring(heldHour)))
                end
                lastSlot, lastHour = slot, clock
            end
            if darkHolds > 0 and slot ~= own and own ~= -1 then
                SetExtraTimecycleModifier(SEALED)
                SetExtraTimecycleModifierStrength(1.0)
            end
            Wait(100)
        end
    end)
end

local function inside(hour)
    holds = holds + 1
    -- no hold for a night hour: the game pulls the clock back to the world's time, and the whole shell
    -- flashes between the two (seen 20, 24 and 26 Dec 2026). The light setting keeps the sun out by itself
    if not wantsDark(hour) then
        holdClock(hour)
    else
        darkHolds = darkHolds + 1
        if darkHolds == 1 then
            SetExtraTimecycleModifier(SEALED)
            SetExtraTimecycleModifierStrength(1.0)
        end
    end
    if holds > 1 then return end
    SetOverrideWeather('CLEAR')
    SetRainLevel(0.0)
    print(('[dps_core] weather held: inside, sun %s'):format(darkHolds > 0 and 'off' or 'left on'))
    watch()
end

local function outside(hour)
    if holds == 0 then return end
    holds = holds - 1
    if darkHolds > 0 and (wantsDark(hour) or holds == 0) then
        darkHolds = holds == 0 and 0 or darkHolds - 1
        if darkHolds == 0 then ClearExtraTimecycleModifier() end
    end
    if holds > 0 then return end
    ClearOverrideWeather()
    SetRainLevel(-1.0)
    freeClock()
    print('[dps_core] weather given back: outside')
end

RegisterNetEvent('qb-weathersync:client:DisableSync', inside)
RegisterNetEvent('qb-weathersync:client:EnableSync', outside)

-- The way out also lets everything go, so a script that failed inside cannot leave it held.
AddEventHandler('dps_core:unstick', function()
    if holds > 0 then holds = 1 outside() end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and holds > 0 then holds = 1 outside() end
end)

---Whether the weather is held because the player is inside.
exports('WeatherHeld', function() return holds > 0 end)
