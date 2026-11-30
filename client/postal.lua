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
