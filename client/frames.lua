-- dps_core: how fast the game runs, written down.
--
-- Only while troubleshooting is on (setr dps:log 1). Every ten seconds one line in the log: the
-- frames per second, the slowest half second, where the player is, and what is around them.
-- The game counts its own frames, so nothing here runs every frame.

local STEP_MS <const> = 500
local STEPS <const> = 20

---@return integer peds, integer networked, integer vehicles
local function around()
    local peds, networked = GetGamePool('CPed'), 0
    for i = 1, #peds do
        if NetworkGetEntityIsNetworked(peds[i]) then networked += 1 end
    end
    return #peds, networked, #GetGamePool('CVehicle')
end

CreateThread(function()
    while true do
        if GetConvarInt('dps:log', 0) ~= 1 or not LocalPlayer.state.isLoggedIn then
            Wait(5000)
        else
            local startFrame, startTime = GetFrameCount(), GetGameTimer()
            local lastFrame, lastTime, lowest = startFrame, startTime, math.huge

            for _ = 1, STEPS do
                Wait(STEP_MS)
                local frame, time = GetFrameCount(), GetGameTimer()
                if time > lastTime then lowest = math.min(lowest, (frame - lastFrame) * 1000 / (time - lastTime)) end
                lastFrame, lastTime = frame, time
            end

            local at, peds, networked, vehicles = GetEntityCoords(cache.ped), around()
            CoreLog('dps_core', ('fps %.0f, lowest %.0f, at %.0f, %.0f, %.0f, facing %.0f | %d peds (%d networked), %d vehicles%s'):format(
                (lastFrame - startFrame) * 1000 / math.max(1, lastTime - startTime), lowest, at.x, at.y, at.z,
                GetGameplayCamRot(2).z % 360, peds, networked, vehicles, IsPauseMenuActive() and ', menu open' or ''))
        end
    end
end)
