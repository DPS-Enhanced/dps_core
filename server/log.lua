-- dps_core: the log, on the server.
--
-- Lines that players' games send with exports.dps_core:Log arrive here and are printed, so a
-- fault on a player's screen can be read in the server log. Each line shows the player and the
-- script it is about.
--
-- This event comes from a player's game, so nothing in it is trusted. It is only ever printed.
-- It is cut to a set length, cleaned to plain characters, and limited for each player.

local MAX_LENGTH <const> = 300
local MAX_OWNER_LENGTH <const> = 40
local LIMIT <const> = 30
local WINDOW_MS <const> = 10000

local LABEL <const> = { info = '', warn = 'WARNING ', error = 'ERROR ' }

---@type table<integer, { start: integer, count: integer }>
local windows = {}

---@param text any
---@param limit integer
---@return string? clean
local function clean(text, limit)
    if type(text) ~= 'string' then return nil end

    local plain = text:gsub('[%c%^]', ' '):sub(1, limit)

    return plain ~= '' and plain or nil
end

RegisterNetEvent('dps_core:log', function(owner, level, message)
    local src = source
    local now = GetGameTimer()

    local window = windows[src]
    if not window or now - window.start > WINDOW_MS then
        window = { start = now, count = 0 }
        windows[src] = window
    end

    window.count += 1
    if window.count > LIMIT then return end

    local about = clean(owner, MAX_OWNER_LENGTH)
    local text = clean(message, MAX_LENGTH)
    if not about or not text or not LABEL[level] then return end

    print(('[log] player %d [%s] %s%s'):format(src, about, LABEL[level], text))
end)

AddEventHandler('playerDropped', function()
    windows[source] = nil
end)

---Writes one line to the server log from a server script, in the same shape.
---@param message string
---@param level? 'info' | 'warn' | 'error'
exports('Log', function(message, level)
    -- Off, the default: only warnings and errors are written, the same rule as a player's game.
    if level ~= 'warn' and level ~= 'error' and GetConvarInt('dps:log', 0) ~= 1 then return end

    local text = clean(message, MAX_LENGTH)
    if not text then return end

    print(('[log] [%s] %s%s'):format(GetInvokingResource() or GetCurrentResourceName(), LABEL[level] or '', text))
end)
