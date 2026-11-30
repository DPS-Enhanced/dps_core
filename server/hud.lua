-- dps_core: the HUD calls, on the server.
--
--   exports.dps_core:HudFor(target, slot, id, values)     set or update
--   exports.dps_core:HudClearFor(target, slot, id)        take away
--
-- target is one player, or a list of players, so a job can set a tracker for a whole crew in
-- one call. Only the server can set another player's screen.
--
-- These are exports, so only a server script can reach them. There is no net event here for a
-- player's game to fire.

---@param target integer | integer[]
---@return integer[] players the ones that are online
local function players(target)
    local list = type(target) == 'table' and target or { target }
    local online = {}

    for i = 1, math.min(#list, 128) do
        local src = tonumber(list[i])
        if src and GetPlayerName(src) then online[#online + 1] = src end
    end

    return online
end

---Puts something on one player's HUD, or on several players', or updates it.
---@param target integer | integer[] a player, or a list of players
---@param slot 'dial' | 'readout' | 'tracker' | 'warning'
---@param id string
---@param values table plain values only
---@return integer sent how many players it went to
exports('HudFor', function(target, slot, id, values)
    if type(slot) ~= 'string' or type(id) ~= 'string' or type(values) ~= 'table' then return 0 end

    local owner = GetInvokingResource() or GetCurrentResourceName()
    local list = players(target)

    for i = 1, #list do
        TriggerClientEvent('dps_core:hud', list[i], owner, slot, id, values)
    end

    return #list
end)

---Takes something off one player's HUD, or off several players'.
---@param target integer | integer[]
---@param slot 'dial' | 'readout' | 'tracker' | 'warning'
---@param id string
---@return integer sent
exports('HudClearFor', function(target, slot, id)
    if type(slot) ~= 'string' or type(id) ~= 'string' then return 0 end

    local owner = GetInvokingResource() or GetCurrentResourceName()
    local list = players(target)

    for i = 1, #list do
        TriggerClientEvent('dps_core:hud', list[i], owner, slot, id, false)
    end

    return #list
end)
