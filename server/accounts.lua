-- dps_core: accounts.
--
-- One place for money that belongs to a department or a business and not to a person: the
-- police account that fines are paid into, a hospital's, a city's.
--
-- A resource says exports.dps_core:AccountAdd('police', 250, 'Fine') and never names a banking
-- script.
--
-- Where the money is kept:
--   * The bank script on the server keeps an account for every job. When it holds an account
--     with this name, the money goes there, so a boss sees it and can use it at the bank.
--   * Any other name, or a server with no bank script, is kept here in one small table.
--   * 'city' is the city's own account, for fines and taxes. It is made in the bank at start.
-- The ledger is written here either way.
--
-- The trusted path, like Dispatch: for a server script, about money it has already checked and
-- taken. Nothing here is reachable from a player's game.
--
-- It needs oxmysql. Without it every call returns false (or nil) and does nothing else.

local MAX_AMOUNT <const> = 10000000

---The name the bank script answers to for business accounts. One place to change it.
---It must give GetAccount(name), AddMoney(name, amount, reason) and
---RemoveMoney(name, amount, reason), and must refuse to take more than an account holds.
local BANK <const> = 'qb-management'

---The city's own account: fines and, later, taxes are paid into it. It is not a job, so the bank
---does not make it by itself. It is made at start, through the call named here.
local CITY <const> = 'city'
local BANK_MAKER <const> = 'Renewed-Banking'

---@return boolean running
local function hasDatabase()
    return GetResourceState('oxmysql') == 'started'
end

---An account name: lower case letters, digits and underscores. A job name fits.
---@param name any
---@return string? name nil when it is not usable
local function accountName(name)
    if type(name) ~= 'string' then return nil end
    name = name:lower()
    return name:match('^[a-z0-9_]+$') and #name <= 50 and name or nil
end

---A whole, positive amount of money, within a sane limit.
---@param amount any
---@return integer? amount nil when it is not usable
local function wholeAmount(amount)
    if type(amount) ~= 'number' or amount ~= amount then return nil end
    amount = math.floor(amount)
    return amount >= 1 and amount <= MAX_AMOUNT and amount or nil
end

---Why money moved, as plain text for a ledger. Cut to plain characters and a set length.
---@param reason any
---@return string reason
local function plainReason(reason)
    if type(reason) ~= 'string' then return '' end
    return (reason:gsub("[^%w%s,%.%-'#/:]", ''):gsub('%s+', ' '):sub(1, 120))
end

---What the bank holds in an account. This is also how we learn whether the bank has it at all.
---@param name string
---@return integer? balance nil when no bank script is running, or it has no account by this name
local function bankBalance(name)
    local ok, balance = pcall(function() return exports[BANK]:GetAccount(name) end)
    if not ok or type(balance) ~= 'number' then return nil end
    return math.floor(balance)
end

---Pays into, or takes out of, an account the bank holds.
---@param name string
---@param amount integer positive for money in, negative for money out
---@param reason string shown on the bank's statement
---@return boolean moved
local function bankMove(name, amount, reason)
    local ok, moved = pcall(function()
        if amount > 0 then
            return exports[BANK]:AddMoney(name, amount, reason ~= '' and reason or nil)
        end
        return exports[BANK]:RemoveMoney(name, -amount, reason ~= '' and reason or nil)
    end)
    return ok and moved == true
end

---Writes one line to the ledger and reports the movement. A failure here never undoes the
---movement itself: the balance is the record that matters.
---@param name string
---@param amount integer positive for money in, negative for money out
---@param reason string
---@param by string? the citizen ID of whoever caused it, when there is one
---@param from string the resource that asked
local function record(name, amount, reason, by, from)
    pcall(function()
        exports.oxmysql:insert_async(
            'INSERT INTO dps_account_ledger (account, amount, reason, by_citizen, from_resource) VALUES (?, ?, ?, ?, ?)',
            { name, amount, reason, type(by) == 'string' and by:sub(1, 50) or nil, from:sub(1, 60) }
        )
    end)

    pcall(function()
        exports.dps_core:Report(amount > 0 and 'account.deposit' or 'account.withdraw', {
            account = name,
            amount = math.abs(amount),
            reason = reason,
            by = by,
        })
    end)
end

---Pays money into an account. The account is made if it does not exist yet.
---@param name string the account, for example a job name: 'police'
---@param amount number whole money, 1 or more
---@param reason string? why, for the ledger
---@param by string? the citizen ID of whoever caused it
---@return boolean paid
exports('AccountAdd', function(name, amount, reason, by)
    name, amount = accountName(name), wholeAmount(amount)
    if not name or not amount or not hasDatabase() then return false end
    reason = plainReason(reason)

    if bankBalance(name) then
        -- The bank can refuse, for example when staff have frozen the account.
        if not bankMove(name, amount, reason) then return false end
    else
        local ok = pcall(function()
            exports.oxmysql:update_async(
                'INSERT INTO dps_accounts (name, balance) VALUES (?, ?) ON DUPLICATE KEY UPDATE balance = balance + VALUES(balance)',
                { name, amount }
            )
        end)
        if not ok then return false end
    end

    record(name, amount, reason, by, GetInvokingResource() or 'dps_core')
    return true
end)

---Takes money out of an account. Refused when the account does not hold that much: the check
---and the taking are one step in the database, so two calls at once cannot both succeed.
---@param name string
---@param amount number whole money, 1 or more
---@param reason string? why, for the ledger
---@param by string? the citizen ID of whoever caused it
---@return boolean taken
exports('AccountRemove', function(name, amount, reason, by)
    name, amount = accountName(name), wholeAmount(amount)
    if not name or not amount or not hasDatabase() then return false end
    reason = plainReason(reason)

    if bankBalance(name) then
        if not bankMove(name, -amount, reason) then return false end
    else
        local ok, changed = pcall(function()
            return exports.oxmysql:update_async(
                'UPDATE dps_accounts SET balance = balance - ? WHERE name = ? AND balance >= ?',
                { amount, name, amount }
            )
        end)
        if not ok or (tonumber(changed) or 0) < 1 then return false end
    end

    record(name, -amount, reason, by, GetInvokingResource() or 'dps_core')
    return true
end)

---What an account holds.
---@param name string
---@return integer? balance 0 for an account that does not exist yet. nil with no database.
exports('AccountBalance', function(name)
    name = accountName(name)
    if not name or not hasDatabase() then return nil end

    local held = bankBalance(name)
    if held then return held end

    local ok, balance = pcall(function()
        return exports.oxmysql:scalar_async('SELECT balance FROM dps_accounts WHERE name = ?', { name })
    end)
    if not ok then return nil end

    return math.floor(tonumber(balance) or 0)
end)

-- The two tables, made on first start.
CreateThread(function()
    -- oxmysql starts before this resource on a normal server. Give it a moment either way.
    local waited = 0
    while not hasDatabase() and waited < 30 do
        Wait(1000)
        waited += 1
    end

    if not hasDatabase() then
        return print('^3[dps_core]^7 accounts off: oxmysql is not running')
    end

    local ok, problem = pcall(function()
        exports.oxmysql:query_async([[
            CREATE TABLE IF NOT EXISTS dps_accounts (
                name VARCHAR(50) NOT NULL PRIMARY KEY,
                balance BIGINT NOT NULL DEFAULT 0,
                updated TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
            )
        ]])
        exports.oxmysql:query_async([[
            CREATE TABLE IF NOT EXISTS dps_account_ledger (
                id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
                account VARCHAR(50) NOT NULL,
                amount BIGINT NOT NULL,
                reason VARCHAR(120) NOT NULL DEFAULT '',
                by_citizen VARCHAR(50) NULL,
                from_resource VARCHAR(60) NOT NULL DEFAULT '',
                at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
                KEY account_at (account, at)
            )
        ]])
    end)

    if not ok then
        return print(('^1[dps_core]^7 accounts off: the tables could not be made: %s'):format(problem))
    end

    -- The bank script starts after this resource. Wait for it, then hand over anything that was
    -- paid in here before it was up, or before the server had a bank at all.
    local jobs = GetResourceState('qbx_core') == 'started' and exports.qbx_core:GetJobs() or {}
    local probe = next(jobs)
    waited = 0
    while probe and not bankBalance(probe) and waited < 120 do
        Wait(1000)
        waited += 1
    end

    if not probe or not bankBalance(probe) then
        return print('^2[dps_core]^7 accounts on (kept in dps_accounts: no bank script answered)')
    end

    -- The city account. With no way to make it in the bank, city money is kept here instead.
    if not bankBalance(CITY) then
        pcall(function() exports[BANK_MAKER]:CreateJobAccount({ name = CITY, label = 'City' }, 0) end)
    end
    local city = bankBalance(CITY) ~= nil

    local moved = 0
    local rows = exports.oxmysql:query_async('SELECT name, balance FROM dps_accounts WHERE balance > 0') or {}
    for _, row in ipairs(rows) do
        local balance = math.floor(tonumber(row.balance) or 0)
        if balance > 0 and bankBalance(row.name) then
            -- Take it out here first, in one step, so it can never be in both places.
            local taken = exports.oxmysql:update_async(
                'UPDATE dps_accounts SET balance = balance - ? WHERE name = ? AND balance >= ?',
                { balance, row.name, balance })
            if (tonumber(taken) or 0) > 0 then
                if bankMove(row.name, balance, 'Moved in from dps_core') then
                    moved += 1
                else
                    exports.oxmysql:update_async(
                        'UPDATE dps_accounts SET balance = balance + ? WHERE name = ?', { balance, row.name })
                end
            end
        end
    end

    print(('^2[dps_core]^7 accounts on (job accounts are held by the bank, the city account is %s%s)'):format(
        city and 'in the bank' or 'kept here', moved > 0 and (', %d moved in'):format(moved) or ''))
end)
