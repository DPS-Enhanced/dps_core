-- dps_core: the log, on a player's own game.
--
-- One way for every DPS script and screen to say what it is doing, so a fault can be read and
-- not guessed at. A line goes to two places: this player's F8 console, and the server log.
--
--   exports.dps_core:Log(message)             a plain line
--   exports.dps_core:Log(message, 'warn')     something looks wrong
--   exports.dps_core:Log(message, 'error')    something failed
--
-- Every line carries the name of the script that wrote it. dps_core reads that name itself, so
-- a script cannot write a line under another script's name.
--
-- It only writes when something happens. Nothing runs while nothing is said.

local MAX_LENGTH <const> = 300

-- The server gets at most this many lines from one player in ten seconds. The F8 console gets
-- every line. So a fault that repeats every frame cannot flood the server log.
local SEND_MAX <const> = 20
local SEND_WINDOW_MS <const> = 10000

local LABEL <const> = { warn = 'WARNING ', error = 'ERROR ' }

local sent, windowStart, skipped = 0, 0, 0

-- The last lines are kept here so /dpsstate can show them again.
local KEEP <const> = 25
---@type string[]
local recent = {}

---The switch. In server.cfg:
---
---    setr dps:log 1      troubleshooting on: every line is written
---    setr dps:log 0      off, the default: only warnings and errors are written
---
---It can be changed while the server runs, from the server console, and is read each time.
---@return boolean on
local function troubleshooting()
    return GetConvarInt('dps:log', 0) == 1
end

---@param text any
---@return string? clean plain characters only, cut to a set length
local function clean(text)
    if type(text) ~= 'string' and type(text) ~= 'number' then return nil end

    -- No control characters, and no ^ so a line cannot recolour the console.
    local plain = tostring(text):gsub('[%c%^]', ' '):sub(1, MAX_LENGTH)

    return plain ~= '' and plain or nil
end

---Writes one line to the F8 console and the server log.
---@param owner string the script the line is about
---@param message any
---@param level? 'info' | 'warn' | 'error'
function CoreLog(owner, message, level)
    local text = clean(message)
    if not text then return end

    level = LABEL[level] and level or 'info'

    -- Plain lines are only written while troubleshooting is on. A warning or an error is
    -- always written.
    if level == 'info' and not troubleshooting() then return end
    local line = ('[%s] %s%s'):format(owner, LABEL[level] or '', text)
    print(line)

    recent[#recent + 1] = ('%7.1f s  %s'):format(GetGameTimer() / 1000, line)
    if #recent > KEEP then table.remove(recent, 1) end

    local now = GetGameTimer()
    if now - windowStart > SEND_WINDOW_MS then
        if skipped > 0 then
            TriggerServerEvent('dps_core:log', 'dps_core', 'warn', ('%d lines were not sent to the server log, to keep it readable'):format(skipped))
        end
        windowStart, sent, skipped = now, 0, 0
    end

    if sent >= SEND_MAX then
        skipped += 1
        return
    end

    sent += 1
    TriggerServerEvent('dps_core:log', owner, level, text)
end

exports('Log', function(message, level)
    CoreLog(GetInvokingResource() or cache.resource, message, level)
end)

-- /dpsstate: who holds the keyboard right now, and the last lines of the log. It can be typed in
-- the F8 console, which works even while a screen holds the keyboard. It only prints. It changes
-- nothing.
---@param name string
---@param read fun(): any
---@return string line
local function fact(name, read)
    local ok, value = pcall(read)
    return ('  %-34s %s'):format(name, ok and tostring(value) or 'not available on this game')
end

RegisterCommand('dpsstate', function()
    local lines = {
        '[dps_core] state right now',
        fact('troubleshooting log (dps:log)', function() return troubleshooting() and 'on' or 'off' end),
        fact('a screen holds the keyboard', IsNuiFocused),
        fact('the game still gets keys too', IsNuiFocusKeepingInput),
        fact('pause menu open', IsPauseMenuActive),
        fact("the game's own text chat is typing", IsMpTextChatTyping),
        fact('player frozen', function() return IsEntityPositionFrozen(cache.ped) end),
        fact('player has control', function() return IsPlayerControlOn(cache.playerId) end),
        fact('in a vehicle', function() return cache.vehicle and true or false end),
        fact('dps_hud', function() return GetResourceState('dps_hud') end),
        fact('dps_chat', function() return GetResourceState('dps_chat') end),
        ('[dps_core] last %d log lines'):format(#recent),
    }

    for i = 1, #recent do lines[#lines + 1] = '  ' .. recent[i] end

    print(table.concat(lines, '\n'))
    TriggerServerEvent('dps_core:log', 'dps_core', 'info', ('dpsstate: keyboard held %s, pause %s, own chat typing %s, frozen %s'):format(
        select(2, pcall(IsNuiFocused)), select(2, pcall(IsPauseMenuActive)), select(2, pcall(IsMpTextChatTyping)),
        select(2, pcall(function() return IsEntityPositionFrozen(cache.ped) end))))
end, false)

-- The keyboard watch. It logs every time any screen on this game takes the keyboard, and every
-- time it is given back, with how long it was held. This covers every script, not only DPS
-- ones, because the game is asked and not the script.
--
-- The game does not say which script took it. A DPS script says so itself with Log, just
-- before it takes it, so its line sits right above this one.
CreateThread(function()
    local held, since = false, 0

    while true do
        local focused = IsNuiFocused()

        if focused ~= held then
            held = focused

            if focused then
                since = GetGameTimer()
                CoreLog('dps_core', ('a screen took the keyboard (in a vehicle: %s, pause menu: %s)'):format(
                    cache.vehicle and 'yes' or 'no', IsPauseMenuActive() and 'open' or 'closed'))
            else
                CoreLog('dps_core', ('the keyboard was given back after %.1f s'):format((GetGameTimer() - since) / 1000))
            end
        end

        Wait(100)
    end
end)
