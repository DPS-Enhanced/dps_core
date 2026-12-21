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
    -- dps_medical answers to this name. The state names it uses are in shared/injuries.lua.
    injuries = 'qbx_medical',
}

---The fuel scripts dps_core knows. The first one running is the one in use. Both keep fuel on
---the vehicle itself, as the state value `fuel` from 0 to 100.
local FUEL_SCRIPTS <const> = { 'qs-fuelstations', 'ox_fuel' }

---@param service string 'fuel' or a key of PROVIDER
---@return string? script the script behind the service, nil when none is running
local function provider(service)
    if service ~= 'fuel' then
        return GetResourceState(PROVIDER[service]) == 'started' and PROVIDER[service] or nil
    end

    for i = 1, #FUEL_SCRIPTS do
        if GetResourceState(FUEL_SCRIPTS[i]) == 'started' then return FUEL_SCRIPTS[i] end
    end
end

---@param service string 'fuel' or a key of PROVIDER
---@return boolean running
local function has(service)
    return provider(service) ~= nil
end

-- ---------------------------------------------------------------------------------------------
-- Dispatch
-- ---------------------------------------------------------------------------------------------

---The text fields of a call, and the most characters each may have.
local TEXT_FIELDS <const> = { code = 12, type = 64, location = 120, suspect = 120, weapon = 60, direction = 60 }

---Cuts text down to letters, digits, spaces and a little plain punctuation.
---@param text any
---@param limit integer
---@return string? clean nil when nothing usable is left
local function cleanText(text, limit)
    if type(text) ~= 'string' then return nil end

    local clean = text:gsub("[^%w%s,%.%-'#/:!%?%(%)]", ''):gsub('%s+', ' '):gsub('^ ', ''):sub(1, limit)
    return clean:find('%w') and clean or nil
end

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
---  domain    'ems' for the medical board. Anything else goes to the police board.
---@return string? callId nil when there is no dispatch board, or the call was unusable
exports('Dispatch', function(call)
    if type(call) ~= 'table' or not has('dispatch') then return nil end

    -- A copy, so the caller's table is not changed, with every piece of text cut down to plain
    -- characters. Text on a call often began in a player's game (a street name, a typed message)
    -- and ends on a dispatcher's screen, so nothing a screen could read as markup gets through.
    local clean = {}
    for key, value in pairs(call) do clean[key] = value end
    for field, limit in pairs(TEXT_FIELDS) do
        clean[field] = cleanText(call[field], limit)
    end

    -- A vector does not survive the trip to every dispatch board. A plain table does.
    local coords = call.coords
    if coords then
        local okCoords, x, y, z = pcall(function() return coords.x, coords.y, coords.z end)
        clean.coords = okCoords and tonumber(x) and tonumber(y)
            and { x = x + 0.0, y = y + 0.0, z = (tonumber(z) or 0.0) + 0.0 } or nil
    end

    local ok, callId = pcall(function()
        return exports[PROVIDER.dispatch]:mdtCreateCall(clean)
    end)

    return ok and callId or nil
end)

---The same cleaning Dispatch does, for a script that also shows the text somewhere else, such as
---in a notice to officers.
---@param text any
---@param limit integer? the most characters to keep. Default 120.
---@return string? clean nil when nothing usable is left
exports('CleanText', function(text, limit)
    return cleanText(text, limit or 120)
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

-- The fuel script keeps fuel on the vehicle itself, as a state value from 0 to 100, so these two
-- work whether or not one is running: the number is simply not used by anything without it.
-- qs-fuelstations names a server write to that state value as its way to set fuel.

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
-- Reports: "this happened"
-- ---------------------------------------------------------------------------------------------
--
-- A DPS resource says what happened, once, and does not care who listens. A records screen, a
-- log or a jail script can each listen for the event below, and the resource that reported
-- never has to change.
--
-- The event is a plain server event, not a net event: a player's game cannot fire it.

---How many reports are kept in memory, for a script that starts late and wants the recent ones.
local REPORTS_KEPT <const> = 200
---The most fields one report may carry, and the longest a text field may be.
local REPORT_FIELDS <const> = 24
local REPORT_TEXT <const> = 200

---@type { kind: string, at: integer, from: string, data: table }[]
local reports = {}

---One value of a report, made safe to pass on. Text is cleaned, numbers and booleans are
---kept, a vector becomes a plain table, and anything else is dropped.
---@param value any
---@return any
local function reportValue(value)
    local kind = type(value)

    if kind == 'string' then return cleanText(value, REPORT_TEXT) end
    if kind == 'boolean' then return value end
    if kind == 'number' then return (value == value and math.abs(value) ~= math.huge) and value or nil end
    if kind == 'vector3' or kind == 'vector4' then return { x = value.x, y = value.y, z = value.z } end
end

---Reports that something happened.
---
---Only for a server script, about something it has already checked and done. What goes in is
---believed.
---@param kind string what happened, as 'area.event' in lower case, for example 'police.fine'
---@param data table<string, string | number | boolean | vector3>? flat details. Text is cleaned.
---@return boolean reported false when the kind is not usable
exports('Report', function(kind, data)
    if type(kind) ~= 'string' or not kind:match('^[a-z][a-z_]*%.[a-z][a-z_]*$') or #kind > 48 then return false end

    local clean, count = {}, 0
    if type(data) == 'table' then
        for key, value in pairs(data) do
            if count >= REPORT_FIELDS then break end
            if type(key) == 'string' and key:match('^[%a_][%w_]*$') and #key <= 32 then
                local safe = reportValue(value)
                if safe ~= nil then
                    clean[key] = safe
                    count += 1
                end
            end
        end
    end

    local report = { kind = kind, at = os.time(), from = GetInvokingResource() or 'dps_core', data = clean }

    reports[#reports + 1] = report
    if #reports > REPORTS_KEPT then table.remove(reports, 1) end

    TriggerEvent('dps_core:report', report)
    return true
end)

---The most recent reports, newest last. Kept in memory only: a restart clears them.
---@param kind string? only this kind, or only this area when it ends in a dot, e.g. 'police.'
---@param limit integer? how many at most. 50 when left out.
---@return { kind: string, at: integer, from: string, data: table }[]
exports('RecentReports', function(kind, limit)
    limit = math.max(1, math.min(tonumber(limit) or 50, REPORTS_KEPT))

    local found = {}
    for i = #reports, 1, -1 do
        local report = reports[i]
        if not kind or report.kind == kind or (kind:sub(-1) == '.' and report.kind:sub(1, #kind) == kind) then
            table.insert(found, 1, report)
            if #found >= limit then break end
        end
    end

    return found
end)

-- ---------------------------------------------------------------------------------------------

---Which services have a running script behind them. For a resource that wants to say so, and
---for the boot line below.
---@return table<string, boolean>
exports('Services', function()
    local list = {}
    for service in pairs(PROVIDER) do list[service] = has(service) end
    list.fuel = has('fuel')
    return list
end)

CreateThread(function()
    -- Other resources start after this one, so give the server a moment before reporting.
    Wait(5000)

    local parts = {}
    for _, service in ipairs({ 'dispatch', 'keys', 'items', 'fuel', 'injuries' }) do
        local script = provider(service)
        parts[#parts + 1] = ('%s %s'):format(service, script and ('^2on^7 (%s)'):format(script) or '^3off^7')
    end

    print(('^2[dps_core]^7 v%s ready: %s'):format(
        GetResourceMetadata(GetCurrentResourceName(), 'version', 0), table.concat(parts, ', ')))
end)
