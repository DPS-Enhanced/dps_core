-- dps_core: postal codes, on a player's game. The lookup is in shared/postal.lua.

-- Asked for by the HUD once a second, and maybe by other scripts in the same moment. The
-- answer is kept for half a second, so several askers cost one look through the list.
local KEEP_MS <const> = 500

local kept, keptAt

---The postal where this player is.
---@return string? code nil when there are no postals
exports('GetPostal', function()
    local now = GetGameTimer()

    if not keptAt or now - keptAt >= KEEP_MS then
        kept = PostalAt(GetEntityCoords(cache.ped))
        keptAt = now
    end

    return kept
end)

---The nearest postal to any place.
---@param coords vector3
---@return string? code
---@return number? metres
exports('PostalAt', function(coords)
    if type(coords) ~= 'vector3' and type(coords) ~= 'vector2' and type(coords) ~= 'table' then return nil end
    return PostalAt(coords)
end)

---Where a postal is, for setting a route to it.
---@param code string | number
---@return vector2? spot
exports('PostalSpot', function(code)
    return PostalSpot(code)
end)

-- ---------------------------------------------------------------------------------------------
-- /postal 8094    sets the GPS to that postal
-- /postal         clears it
-- ---------------------------------------------------------------------------------------------
--
-- It uses the game's own waypoint. So the route is drawn on the minimap by the game, the HUD's
-- waypoint mark points at it, and the game clears it on arrival. Nothing extra is drawn and
-- nothing loops. What it says goes through the city's notifications.

---@param title string
---@param kind 'success' | 'inform' | 'error'
local function say(title, kind)
    lib.notify({ id = 'dps_postal', title = title, type = kind, duration = 3000 })
end

RegisterCommand('postal', function(_, args)
    local code = args[1]

    if not code or code == '' then
        if IsWaypointActive() then
            SetWaypointOff()
            say('Route cleared', 'inform')
        else
            say('Type a postal, such as /postal 8094', 'inform')
        end
        return
    end

    -- Only what a postal can be made of, and a sensible length.
    code = code:gsub('[^%w]', ''):sub(1, 8)

    local spot = PostalSpot(code)
    if not spot then
        say(('No postal %s'):format(code), 'error')
        return
    end

    SetNewWaypoint(spot.x, spot.y)
    say(('Route set to postal %s'):format(code), 'success')
end, false)

-- The command box shows this beside the command as the player types.
TriggerEvent('chat:addSuggestion', '/postal', 'Set the GPS to a postal. No number clears it.', {
    { name = 'postal', help = 'The postal code, such as 8094' },
})
