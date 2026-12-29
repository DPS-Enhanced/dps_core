-- dps_core: what time it is in the game.
--
-- The weather script sets the time (/noon, /time) but has no call that tells it, so the players' games
-- do (client/clock.lua). Between two reports the clock runs on by itself, two real seconds to a
-- minute, and stands still while the weather script says time is frozen. One clock for every script:
-- exports.dps_core:GameMinutes().

local WEATHER <const> = 'night_natural_disasters'
local AGREE <const> = 10            -- game minutes: clocks this close say the same time
local STALE <const> = 150000        -- ms after which what a player's clock said no longer counts
local STEP <const> = 2000

local clock = 7 * 60.0              -- game minutes since the first midnight; the game starts at 7:00
local ranAt = GetGameTimer()
local said = {}                     -- [player] = { off = minutes their clock is ahead of ours, at = when }

local function run()
    local now, frozen = GetGameTimer(), false
    if GetResourceState(WEATHER) == 'started' then
        local ok, answer = pcall(function() return exports[WEATHER]:GetIsTimeFrozen() end)
        frozen = ok and answer == true
    end
    if not frozen then clock = clock + (now - ranAt) / 2000 end
    ranAt = now
end

-- What most of them say counts, so one wrong clock changes nothing on a busy server.
local function agree()
    local now, best, most, latest = GetGameTimer(), nil, 0, 0
    for src, one in pairs(said) do if now - one.at > STALE then said[src] = nil end end
    for _, one in pairs(said) do
        local same = 0
        for _, other in pairs(said) do if math.abs(one.off - other.off) <= AGREE then same = same + 1 end end
        if same > most or same == most and one.at > latest then best, most, latest = one.off, same, one.at end
    end
    if not best or math.abs(best) <= AGREE then return end
    clock = clock + best
    for _, one in pairs(said) do one.off = one.off - best end
    local minutes = math.floor(clock) % 1440
    print(('[dps_core] clock: players see %02d:%02d, the server follows'):format(minutes // 60, minutes % 60))
end

-- A game says what time its player sees, in minutes since midnight.
RegisterNetEvent('dps_core:clock', function(minutes)
    local src = source
    if math.type(minutes) ~= 'integer' or minutes < 0 or minutes > 1439 then return end
    local now = GetGameTimer()
    if said[src] and now - said[src].at < 1000 then return end
    -- in a world of their own (a studio, a shell) the time may be another one
    if GetPlayerRoutingBucket(src) ~= 0 then return end
    run()
    -- the short way round: 23:50 and 0:10 are twenty minutes apart
    said[src] = { off = (minutes - clock + 720) % 1440 - 720, at = now }
    agree()
end)

AddEventHandler('playerDropped', function() said[source] = nil end)

---The time players see, in whole game minutes since the first midnight: % 1440 is the time of day.
---@return integer
exports('GameMinutes', function() return math.floor(clock) end)

CreateThread(function()
    while true do
        run()
        Wait(STEP)
    end
end)
