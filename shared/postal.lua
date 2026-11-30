-- dps_core: the postal code for a place.
--
-- A postal is a short number for a spot on the map, such as 8094. Police, EMS and tow
-- drivers call places by it. The codes are the OCRP set, which is the set drawn on the
-- postal maps most cities use.
--
-- This is only the lookup: a list of points, each with a code, and "which point is nearest".
-- It draws nothing and has no loop. The HUD shows the code under the street. A dispatch call
-- can stamp its own.
--
-- The list is data/postals.json: 865 points. It comes from nearest-postal by DevBlocky, MIT
-- licence, and is read once, the first time a postal is asked for. To use a different set,
-- replace that file with one of the same shape: [{ "code": "8094", "x": 1.0, "y": 2.0 }, ...]

---@class DpsPostal
---@field code string
---@field x number
---@field y number

---@type DpsPostal[]?
local points

---Reads the list once. A file that is missing or broken gives an empty list, and one line
---in the console, so a city without postals still runs.
---@return DpsPostal[]
local function load()
    if points then return points end
    points = {}

    local raw = LoadResourceFile(GetCurrentResourceName(), 'data/postals.json')
    local list = raw and json.decode(raw) or nil

    if type(list) ~= 'table' then
        print('^3[dps_core] data/postals.json is missing or not valid. No postal codes will be given.^7')
        return points
    end

    for i = 1, #list do
        local p = list[i]
        local x, y = tonumber(p.x), tonumber(p.y)
        if p.code ~= nil and x and y then
            points[#points + 1] = { code = tostring(p.code), x = x, y = y }
        end
    end

    return points
end

---The nearest postal to a place. Height is ignored: a postal is a spot on the map.
---@param coords vector3 | vector2 | { x: number, y: number }
---@return string? code nil when there are no postals
---@return number? metres how far that postal's point is
function PostalAt(coords)
    local list = load()
    local x, y = coords.x, coords.y

    local best, bestSquared
    for i = 1, #list do
        local p = list[i]
        local dx, dy = p.x - x, p.y - y
        local squared = dx * dx + dy * dy

        if not bestSquared or squared < bestSquared then
            best, bestSquared = p, squared
        end
    end

    if not best then return nil, nil end
    return best.code, math.sqrt(bestSquared)
end

---Where a postal is, for setting a route to it.
---@param code string | number
---@return vector2? spot nil when no postal has that code
function PostalSpot(code)
    code = tostring(code)

    local list = load()
    for i = 1, #list do
        if list[i].code == code then return vec2(list[i].x, list[i].y) end
    end

    return nil
end
