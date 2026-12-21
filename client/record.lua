-- dps_core: the record, for staff. /dpslogs asks what to look for, then lists the newest
-- matching lines (up to 100). Pick a line to read all of it. Ace: admin.

local last = { hours = 24 }

local function show(row)
    local lines = {
        ('**When:** %s'):format(row.at),
        ('**Script:** %s  |  **Event:** %s'):format(row.resource, row.event),
        ('**Who:** %s%s'):format(row.actor or 'server', row.citizenid and (' (' .. row.citizenid .. ')') or ''),
        '', row.message,
    }
    if row.data then lines[#lines + 1] = '\n' .. row.data end
    lib.alertDialog({ header = 'Record #' .. row.id, content = table.concat(lines, '  \n'), centered = true, size = 'lg' })

    -- Back to the list the line was picked from.
    lib.showContext('dps_core_record')
end

local function search()
    local first = lib.callback.await('dps_core:searchRecord', false, { hours = 1 })
    if not first then return lib.notify({ type = 'error', description = 'Needs the admin permission' }) end
    local scripts = { { value = '', label = 'All scripts' } }
    for _, s in ipairs(first.scripts) do scripts[#scripts + 1] = { value = s.resource, label = s.resource } end

    local r = lib.inputDialog('Search the record', {
        { type = 'select', label = 'Script', options = scripts, default = last.resource or '' },
        { type = 'input', label = 'Player (name, citizen id or licence)', default = last.player },
        { type = 'input', label = 'Words in the line', default = last.words },
        { type = 'number', label = 'Last hours', default = last.hours, min = 1, max = 2160 },
    })
    if not r then return end
    last = { resource = r[1] ~= '' and r[1] or nil, player = r[2] ~= '' and r[2] or nil, words = r[3] ~= '' and r[3] or nil, hours = r[4] or 24 }

    local found = lib.callback.await('dps_core:searchRecord', false, last)
    if not found then return end
    if #found.rows == 0 then return lib.notify({ type = 'inform', description = 'Nothing found' }) end

    local options = {}
    for _, row in ipairs(found.rows) do
        options[#options + 1] = {
            title = ('%s  %s'):format(row.at, row.event),
            description = ('%s | %s: %s'):format(row.resource, row.actor or 'server', row.message),
            onSelect = function() show(row) end,
        }
    end
    lib.registerContext({ id = 'dps_core_record', title = ('Record: %d lines'):format(#found.rows), options = options })
    lib.showContext('dps_core_record')
end

RegisterCommand('dpslogs', search, false)
