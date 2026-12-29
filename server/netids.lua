-- dps_core: who uses up the net IDs.
--
-- The server kicks a player with "NetID request spam" when it has no net IDs left to give them.
-- Its own log does not say what took them. This file counts the networked entities each player's
-- game makes, and writes down which model and which script when it is a lot, or when somebody is
-- kicked for it. It changes nothing in the game and never stops an entity.
--
-- No loop: it only runs when an entity is made or goes, and when a player leaves.

local SLOT_MS <const> = 10000       -- counted in steps of ten seconds
local SLOTS <const> = 12            -- and kept for two minutes
local MANY <const> = 100            -- this many made by one player in one step is written down
local QUIET_MS <const> = 60000      -- at most one warning a minute for each player
local TOP <const> = 8

local KIND <const> = { [1] = 'ped', [2] = 'vehicle', [3] = 'object' }

---@class NetCount
---@field since integer
---@field made integer
---@field gone integer
---@field warned integer
---@field slots table<integer, { id: integer, made: integer, what: table<string, integer> }>

---@type table<integer, NetCount>
local players = {}
---@type table<integer, integer> entity handle -> the player whose game made it
local born = {}

---@param level 'info' | 'warn'
---@param text string
local function write(level, text)
    if level == 'info' and GetConvarInt('dps:log', 0) ~= 1 then return end
    print(('[log] [net ids] %s%s'):format(level == 'warn' and 'WARNING ' or '', text))
end

---@param src integer
---@return NetCount
local function countOf(src)
    local count = players[src]
    if not count then
        count = { since = GetGameTimer(), made = 0, gone = 0, warned = -QUIET_MS, slots = {} }
        players[src] = count
    end
    return count
end

---@param src integer
---@return string
local function whereIs(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return 'place not known' end
    local at = GetEntityCoords(ped)
    return ('at %.0f, %.0f, %.0f'):format(at.x, at.y, at.z)
end

---The kinds of entity made most in the time we keep.
---@param count NetCount
---@param now integer
---@return string[] lines, integer made
local function most(count, now)
    local sum, made, oldest = {}, 0, now // SLOT_MS - SLOTS
    for _, slot in pairs(count.slots) do
        if slot.id > oldest then
            made += slot.made
            for what, n in pairs(slot.what) do sum[what] = (sum[what] or 0) + n end
        end
    end

    local list = {}
    for what, n in pairs(sum) do list[#list + 1] = { what = what, n = n } end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.what < b.what
    end)

    local lines = {}
    for i = 1, math.min(TOP, #list) do lines[i] = ('  %d x %s'):format(list[i].n, list[i].what) end
    return lines, made
end

---@param src integer
---@param count NetCount
---@param level 'info' | 'warn'
---@param why string
local function report(src, count, level, why)
    local now = GetGameTimer()
    local lines, made = most(count, now)
    write(level, ('player %d %s, %s: %d made in the last two minutes, %d made and %d gone in %d s'):format(
        src, why, whereIs(src), made, count.made, count.gone, (now - count.since) // 1000))
    for i = 1, #lines do write(level, lines[i]) end
end

AddEventHandler('entityCreating', function(entity)
    local src = NetworkGetFirstEntityOwner(entity)
    if not src or src <= 0 then return end

    local now = GetGameTimer()
    local count, id = countOf(src), now // SLOT_MS
    local slot = count.slots[id % SLOTS]
    if not slot or slot.id ~= id then
        slot = { id = id, made = 0, what = {} }
        count.slots[id % SLOTS] = slot
    end

    local what = ('%s model %d, %s'):format(KIND[GetEntityType(entity)] or 'entity', GetEntityModel(entity),
        GetEntityScript(entity) or ('the game itself, population type %d'):format(GetEntityPopulationType(entity)))
    slot.what[what] = (slot.what[what] or 0) + 1
    slot.made += 1
    count.made += 1
    born[entity] = src

    if slot.made >= MANY and now - count.warned >= QUIET_MS then
        count.warned = now
        report(src, count, 'warn', ('made %d entities in ten seconds'):format(slot.made))
    end
end)

AddEventHandler('entityRemoved', function(entity)
    local src = born[entity]
    if not src then return end
    born[entity] = nil
    if players[src] then players[src].gone += 1 end
end)

AddEventHandler('playerDropped', function(reason)
    local src = source
    local kicked = type(reason) == 'string' and reason:lower():find('netid', 1, true) ~= nil
    -- An empty count is written too: then the net IDs did not go to entities.
    report(src, countOf(src), kicked and 'warn' or 'info', kicked and 'was kicked, no net IDs left' or 'left')
    players[src] = nil
    for entity, owner in pairs(born) do
        if owner == src then born[entity] = nil end
    end
end)
