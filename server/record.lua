-- dps_core: the record, on the server.
--
-- What happened in the city, kept in the database so staff can look it up later: who did it,
-- when, in which script, and what. Any DPS script on the server writes a line with
--
--   exports.dps_core:Record('house.bought', source, 'bought 12 Grove St for $250000')
--   exports.dps_core:Record('shell.setup', source, 'set up House: K4 House 1', { model = 'k4_house1_shell' })
--
-- The script's name is read by dps_core, so a script cannot write under another's name.
-- Lines are saved in small batches, so a busy minute costs one query, not hundreds.
-- With setr dps:log 1 each line is also printed in the server log.
-- Staff search it in game with /dpslogs (ace: admin).

local MAX_MESSAGE <const> = 500
local MAX_EVENT <const> = 40
local FLUSH_MS <const> = 2000
local SEARCH_LIMIT <const> = 100

local queue = {}
local ready = false

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_log (
        id BIGINT NOT NULL AUTO_INCREMENT,
        at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
        resource VARCHAR(40) NOT NULL,
        event VARCHAR(40) NOT NULL,
        actor VARCHAR(64) DEFAULT NULL,
        citizenid VARCHAR(50) DEFAULT NULL,
        license VARCHAR(60) DEFAULT NULL,
        message VARCHAR(500) NOT NULL,
        data TEXT DEFAULT NULL,
        PRIMARY KEY (id), KEY at_idx (at), KEY resource_idx (resource), KEY citizen_idx (citizenid))]])
    ready = true
end)

---@param text any
---@param limit integer
local function clean(text, limit)
    if type(text) ~= 'string' then return nil end
    local plain = text:gsub('%^%d', ''):gsub('[%c]', ' '):gsub('%*%*', ''):sub(1, limit)
    return plain ~= '' and plain or nil
end

---Who a player is: name, citizen id (if a character is loaded) and licence.
local function who(src)
    src = tonumber(src)
    if not src or src <= 0 or not GetPlayerName(src) then return 'server' end
    local cid
    if GetResourceState('qbx_core') == 'started' then
        local p = exports.qbx_core:GetPlayer(src)
        cid = p and p.PlayerData.citizenid
    end
    return GetPlayerName(src):sub(1, 64), cid, GetPlayerIdentifierByType(src, 'license')
end

local function flush()
    if not ready or #queue == 0 then return end
    local batch = queue
    queue = {}
    local rows, args = {}, {}
    for i = 1, #batch do
        local r = batch[i]
        rows[i] = '(?, ?, ?, ?, ?, ?, ?, ?)'
        local n = #args
        args[n + 1], args[n + 2], args[n + 3], args[n + 4] = r.at, r.resource, r.event, r.actor
        args[n + 5], args[n + 6], args[n + 7], args[n + 8] = r.citizenid, r.license, r.message, r.data
    end
    MySQL.insert('INSERT INTO dps_log (at, resource, event, actor, citizenid, license, message, data) VALUES ' .. table.concat(rows, ', '), args)
end

CreateThread(function()
    while true do
        Wait(FLUSH_MS)
        flush()
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then flush() end
end)

---Writes one line to the record.
---@param event string short name, e.g. 'house.bought'
---@param src? number the player it is about (nil or 0 for the server)
---@param message string what happened, in plain words
---@param data? table extra facts, saved as JSON
exports('Record', function(event, src, message, data)
    local ev = clean(event, MAX_EVENT)
    local text = clean(message, MAX_MESSAGE)
    if not ev or not text then return end
    local actor, cid, license = who(src)
    local res = GetInvokingResource() or GetCurrentResourceName()
    queue[#queue + 1] = {
        at = os.date('%Y-%m-%d %H:%M:%S'), resource = res, event = ev, actor = actor, citizenid = cid,
        license = license, message = text, data = type(data) == 'table' and json.encode(data) or nil,
    }
    if GetConvarInt('dps:log', 0) == 1 then
        print(('[record] [%s] %s %s: %s'):format(res, ev, actor, text))
    end
end)

---Staff search: script, player (name, citizen id or licence), words, last N hours.
lib.callback.register('dps_core:searchRecord', function(src, f)
    if not IsPlayerAceAllowed(src, 'admin') then return nil end
    flush()
    f = type(f) == 'table' and f or {}
    local where, args = { 'at >= NOW() - INTERVAL ? HOUR' }, { math.min(math.max(tonumber(f.hours) or 24, 1), 24 * 90) }
    local res = clean(f.resource, 40)
    if res then where[#where + 1] = 'resource = ?'; args[#args + 1] = res end
    local p = clean(f.player, 64)
    if p then
        where[#where + 1] = '(actor LIKE ? OR citizenid = ? OR license = ?)'
        args[#args + 1], args[#args + 2], args[#args + 3] = '%' .. p .. '%', p, p
    end
    local words = clean(f.words, 100)
    if words then where[#where + 1] = 'message LIKE ?'; args[#args + 1] = '%' .. words .. '%' end
    local rows = MySQL.query.await(('SELECT id, DATE_FORMAT(at, "%%d %%b %%H:%%i:%%s") AS at, resource, event, actor, citizenid, message, data FROM dps_log WHERE %s ORDER BY id DESC LIMIT %d')
        :format(table.concat(where, ' AND '), SEARCH_LIMIT), args) or {}
    local scripts = MySQL.query.await('SELECT DISTINCT resource FROM dps_log ORDER BY resource') or {}
    return { rows = rows, scripts = scripts }
end)
