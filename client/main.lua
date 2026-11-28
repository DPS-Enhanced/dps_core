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

---@param vehicle integer the vehicle entity
---@return number fuel 0 to 100
exports('GetFuel', function(vehicle)
    if not DoesEntityExist(vehicle) then return 0.0 end
    return Entity(vehicle).state.fuel or GetVehicleFuelLevel(vehicle) or 0.0
end)

---Sets a vehicle's fuel. Only takes effect for a vehicle this client controls, which is the
---same rule ox_fuel follows.
---@param vehicle integer the vehicle entity
---@param amount number 0 to 100
---@return boolean set
exports('SetFuel', function(vehicle, amount)
    if not DoesEntityExist(vehicle) then return false end
    amount = math.max(0.0, math.min(100.0, (tonumber(amount) or 0.0) + 0.0))
    Entity(vehicle).state:set('fuel', amount, true)
    SetVehicleFuelLevel(vehicle, amount)
    return true
end)
