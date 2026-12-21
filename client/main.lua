-- dps_core, client side. The few things a client script needs to ask without naming the script
-- underneath. Anything that changes the world (keys, items, dispatch) is server-only on purpose.

---@param vehicle integer the vehicle entity
---@return boolean hasKeys false when no keys script is running
exports('HasKeys', function(vehicle)
    if GetResourceState('qbx_vehiclekeys') ~= 'started' or not DoesEntityExist(vehicle) then return false end

    local ok, result = pcall(function()
        return exports.qbx_vehiclekeys:HasKeys(vehicle)
    end)

    return ok and result == true
end)

---The Quasar fuel script, when it is the one running. It has its own calls to read and set a
---tank; ox_fuel has none and is served by the state value alone.
local QUASAR_FUEL <const> = 'qs-fuelstations'

---@param call string 'GetFuel' or 'SetFuel'
---@param vehicle integer the vehicle entity
---@param amount number?
---@return boolean answered false when the Quasar fuel script is not running or the call failed
---@return any result
local function quasarFuel(call, vehicle, amount)
    if GetResourceState(QUASAR_FUEL) ~= 'started' then return false end

    return pcall(function()
        return exports[QUASAR_FUEL][call](exports[QUASAR_FUEL], vehicle, amount)
    end)
end

---@param vehicle integer the vehicle entity
---@return number fuel 0 to 100
exports('GetFuel', function(vehicle)
    if not DoesEntityExist(vehicle) then return 0.0 end

    local answered, fuel = quasarFuel('GetFuel', vehicle)
    if answered and type(fuel) == 'number' then return fuel end

    return Entity(vehicle).state.fuel or GetVehicleFuelLevel(vehicle) or 0.0
end)

-- ---------------------------------------------------------------------------------------------
-- Injuries
-- ---------------------------------------------------------------------------------------------

---What is wrong with this player. Same table the server export returns.
---@return DpsInjuries? injuries nil when there is no medical script running
exports('GetInjuries', function()
    if GetResourceState('qbx_medical') ~= 'started' then return nil end
    return ReadInjuries(LocalPlayer.state)
end)

-- Tell other scripts when this player's injuries change, so a screen can update at once and
-- does not have to keep asking. Several values often change in the same moment (a hit sets a
-- limb and starts a bleed), so the event waits one frame and fires once.
local pending = false

local function injuriesChanged()
    if pending then return end
    pending = true

    SetTimeout(0, function()
        pending = false
        TriggerEvent('dps_core:injuriesChanged', ReadInjuries(LocalPlayer.state))
    end)
end

CreateThread(function()
    local bag = ('player:%s'):format(cache.serverId)

    for i = 1, #InjuryStateKeys do
        AddStateBagChangeHandler(InjuryStateKeys[i], bag, injuriesChanged)
    end
end)

-- ---------------------------------------------------------------------------------------------

---Sets a vehicle's fuel. Only takes effect for a vehicle this client controls, which is the
---same rule ox_fuel follows.
---@param vehicle integer the vehicle entity
---@param amount number 0 to 100
---@return boolean set
exports('SetFuel', function(vehicle, amount)
    if not DoesEntityExist(vehicle) then return false end
    amount = math.max(0.0, math.min(100.0, (tonumber(amount) or 0.0) + 0.0))

    if quasarFuel('SetFuel', vehicle, amount) then return true end

    Entity(vehicle).state:set('fuel', amount, true)
    SetVehicleFuelLevel(vehicle, amount)
    return true
end)
