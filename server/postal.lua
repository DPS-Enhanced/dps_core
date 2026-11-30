-- dps_core: postal codes, on the server. The lookup is in shared/postal.lua.
--
-- On the server so a dispatch call, a report or a log line can carry a postal without asking
-- a player's game for it.

---The nearest postal to a place.
---@param coords vector3
---@return string? code nil when there are no postals
---@return number? metres
exports('PostalAt', function(coords)
    if type(coords) ~= 'vector3' and type(coords) ~= 'vector2' and type(coords) ~= 'table' then return nil end
    return PostalAt(coords)
end)

---The postal where a player is.
---@param source integer
---@return string? code
exports('GetPostal', function(source)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return nil end

    return (PostalAt(GetEntityCoords(ped)))
end)

---Where a postal is.
---@param code string | number
---@return vector2? spot
exports('PostalSpot', function(code)
    return PostalSpot(code)
end)
