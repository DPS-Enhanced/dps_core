-- dps_core: the HUD calls, on a player's own game.
--
-- A script puts something on the HUD by calling dps_core. It never names the HUD resource.
--
--   exports.dps_core:Hud(slot, id, values)     set or update
--   exports.dps_core:HudClear(slot, id)        take away
--
-- From here a script can set only this player's own screen. Only the server can set another
-- player's, with HudFor (see server/hud.lua).
--
-- What is set belongs to the script that set it. dps_core passes the caller's name along, so a
-- script cannot change or clear what another script put up.

---@return string owner the script that is calling
local function caller()
    return GetInvokingResource() or cache.resource
end

---The HUD may be switched off. dps_core still runs then, because the way out (see unstick.lua)
---lives here and must not go down with the HUD. A call to the HUD while it is off does nothing.
---@return boolean running
local function hudRunning()
    return GetResourceState('dps_hud') == 'started'
end

---Puts something on this player's HUD, or updates it.
---@param slot 'dial' | 'readout' | 'tracker' | 'warning'
---@param id string a name for this thing, of the script's own choosing
---@param values table plain values only. See the dps_hud README for each slot.
---@return boolean shown false when the HUD is not running
exports('Hud', function(slot, id, values)
    if not hudRunning() then return false end
    return exports.dps_hud:Set(caller(), slot, id, values)
end)

---Takes something off this player's HUD.
---@param slot 'dial' | 'readout' | 'tracker' | 'warning'
---@param id string
---@return boolean cleared false when the HUD is not running
exports('HudClear', function(slot, id)
    if not hudRunning() then return false end
    return exports.dps_hud:Clear(caller(), slot, id)
end)

-- The server set or cleared something for this player with HudFor or HudClearFor.
RegisterNetEvent('dps_core:hud', function(owner, slot, id, values)
    if type(owner) ~= 'string' or not hudRunning() then return end

    if values == false then
        exports.dps_hud:Clear(owner, slot, id)
    else
        exports.dps_hud:Set(owner, slot, id, values)
    end
end)
