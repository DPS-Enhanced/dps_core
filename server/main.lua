-- dps_core, server side.
--
-- A DPS resource asks dps_core for a thing, and dps_core asks whichever script provides it. So a
-- resource says exports.dps_core:Dispatch(...) and never names an MDT, a keys script, an
-- inventory or a fuel script. Swap what is underneath and only this file changes.
--
-- Every service is optional. If the script behind one is not running, the call returns false
-- (or nil) and does nothing else: a resource must not break because a server chose not to run
-- a phone or a keys script.

---The script each service stands on. One place to change it.
local PROVIDER <const> = {
    dispatch = 'sd-phone',
    keys = 'qbx_vehiclekeys',
    items = 'ox_inventory',
    fuel = 'ox_fuel',
    -- dps_medical answers to this name. The state names it uses are in shared/injuries.lua.
    injuries = 'qbx_medical',
}

---@param service string a key of PROVIDER
---@return boolean running
local function has(service)
    return GetResourceState(PROVIDER[service]) == 'started'
end

-- ---------------------------------------------------------------------------------------------
-- Dispatch
-- ---------------------------------------------------------------------------------------------

---Raises a call on the dispatch board.
---
---Only for alerts a server script decides on by itself. Anything a client asked for must be
---checked by the calling script first: this is the trusted path, and what goes in is believed.
---@param call { code: string?, type: string?, priority: integer?, location: string?, coords: vector3?, suspect: string?, weapon: string?, ttl: integer? }
---  code      short code shown on the board, for example '10-31'
---  type      what happened, in a few words
---  priority  1 is the most urgent
---  location  street or place name
---  coords    where it is
---@return string? callId nil when there is no dispatch board, or the call was unusable
exports('Dispatch', function(call)
    if type(call) ~= 'table' or not has('dispatch') then return nil end

    local ok, callId = pcall(function()
        return exports[PROVIDER.dispatch]:mdtCreateCall(call)
    end)

    return ok and callId or nil
end)

-- ---------------------------------------------------------------------------------------------
-- Vehicle keys
-- ---------------------------------------------------------------------------------------------

---@param name 'GiveKeys' | 'RemoveKeys' | 'HasKeys'
---@param source integer
---@param vehicle integer the vehicle entity
---@return boolean
local function keys(name, source, vehicle, ...)
    if not has('keys') or not DoesEntityExist(vehicle) then return false end

    local extra = { ... }
    local ok, result = pcall(function()
        return exports[PROVIDER.keys][name](nil, source, vehicle, table.unpack(extra))
    end)

    -- GiveKeys and RemoveKeys return nothing, so "it did not error" is the answer for those.
    if name == 'HasKeys' then return ok and result == true end
    return ok
end

---Gives a player the keys to a vehicle.
---@param source integer
---@param vehicle integer the vehicle entity
---@param quiet boolean? true to skip the "you got keys" notice
---@return boolean given
exports('GiveKeys', function(source, vehicle, quiet)
    return keys('GiveKeys', source, vehicle, quiet == true)
end)

---Takes a player's keys to a vehicle away.
---@param source integer
---@param vehicle integer the vehicle entity
---@param quiet boolean?
---@return boolean removed
exports('RemoveKeys', function(source, vehicle, quiet)
    return keys('RemoveKeys', source, vehicle, quiet == true)
end)

---@param source integer
---@param vehicle integer the vehicle entity
---@return boolean hasKeys
exports('HasKeys', function(source, vehicle)
    return keys('HasKeys', source, vehicle)
end)

-- ---------------------------------------------------------------------------------------------
-- Items
-- ---------------------------------------------------------------------------------------------

---Gives a player an item. Fails cleanly when they cannot carry it.
---@param source integer
---@param item string
---@param count integer? default 1
---@param metadata table?
---@return boolean added
exports('AddItem', function(source, item, count, metadata)
    if not has('items') then return false end
    count = count or 1

    local ok, added = pcall(function()
        if not exports[PROVIDER.items]:CanCarryItem(source, item, count, metadata) then return false end
        return exports[PROVIDER.items]:AddItem(source, item, count, metadata)
    end)

    return ok and added == true
end)

---Takes an item from a player.
---@param source integer
---@param item string
---@param count integer? default 1
---@param metadata table?
---@return boolean removed
exports('RemoveItem', function(source, item, count, metadata)
    if not has('items') then return false end

    local ok, removed = pcall(function()
        return exports[PROVIDER.items]:RemoveItem(source, item, count or 1, metadata)
    end)

    return ok and removed == true
end)

---How many of an item a player holds.
---@param source integer
---@param item string
---@return integer count
exports('CountItem', function(source, item)
    if not has('items') then return 0 end

    local ok, count = pcall(function()
        return exports[PROVIDER.items]:GetItemCount(source, item)
    end)

    return ok and tonumber(count) or 0
end)

-- ---------------------------------------------------------------------------------------------
-- Fuel
-- ---------------------------------------------------------------------------------------------

-- ox_fuel keeps fuel on the vehicle itself, as a state value from 0 to 100, so these two work
-- whether or not ox_fuel is running: the number is simply not used by anything without it.

---@param vehicle integer the vehicle entity
---@return number fuel 0 to 100. 0 when the vehicle does not exist.
exports('GetFuel', function(vehicle)
    if not DoesEntityExist(vehicle) then return 0.0 end
    return Entity(vehicle).state.fuel or GetVehicleFuelLevel(vehicle) or 0.0
end)

---@param vehicle integer the vehicle entity
---@param amount number 0 to 100
---@return boolean set
exports('SetFuel', function(vehicle, amount)
    if not DoesEntityExist(vehicle) then return false end
    amount = math.max(0.0, math.min(100.0, (tonumber(amount) or 0.0) + 0.0))
    Entity(vehicle).state:set('fuel', amount, true)
    return true
end)

-- ---------------------------------------------------------------------------------------------
-- Injuries
-- ---------------------------------------------------------------------------------------------

---What is wrong with a player: alive, downed or dead, how badly they bleed, and which body
---parts are hurt.
---
---Read only. Nothing here changes a player's health: that stays with the medical script.
---@param source integer
---@return DpsInjuries? injuries nil when there is no medical script, or no such player
exports('GetInjuries', function(source)
    if not has('injuries') or not GetPlayerName(source) then return nil end
    return ReadInjuries(Player(source).state)
end)

-- ---------------------------------------------------------------------------------------------

---Which services have a running script behind them. For a resource that wants to say so, and
---for the boot line below.
---@return table<string, boolean>
exports('Services', function()
    local list = {}
    for service in pairs(PROVIDER) do list[service] = has(service) end
    return list
end)

CreateThread(function()
    -- Other resources start after this one, so give the server a moment before reporting.
    Wait(5000)

    local parts = {}
    for _, service in ipairs({ 'dispatch', 'keys', 'items', 'fuel', 'injuries' }) do
        parts[#parts + 1] = ('%s %s'):format(service, has(service) and ('^2on^7 (%s)'):format(PROVIDER[service]) or '^3off^7')
    end

    print(('^2[dps_core]^7 v%s ready: %s'):format(
        GetResourceMetadata(GetCurrentResourceName(), 'version', 0), table.concat(parts, ', ')))
end)
