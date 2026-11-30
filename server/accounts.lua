-- dps_core: accounts.
--
-- One place for money that belongs to a department or a business and not to a person: the
-- police account that fines are paid into, a hospital's, a city's.
--
-- A resource says exports.dps_core:AccountAdd('police', 250, 'Fine') and never names a banking
-- script. Today the balance is kept here, in one small table. If a server later runs a banking
-- script, only this file changes and every resource carries on.
--
-- The trusted path, like Dispatch: for a server script, about money it has already checked and
-- taken. Nothing here is reachable from a player's game.
--
-- It needs oxmysql. Without it every call returns false (or nil) and does nothing else.

local MAX_AMOUNT <const> = 10000000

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

    local ok = pcall(function()
        exports.oxmysql:update_async(
            'INSERT INTO dps_accounts (name, balance) VALUES (?, ?) ON DUPLICATE KEY UPDATE balance = balance + VALUES(balance)',
            { name, amount }
        )
    end)
    if not ok then return false end

    record(name, amount, plainReason(reason), by, GetInvokingResource() or 'dps_core')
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

    local ok, changed = pcall(function()
        return exports.oxmysql:update_async(
            'UPDATE dps_accounts SET balance = balance - ? WHERE name = ? AND balance >= ?',
            { amount, name, amount }
        )
    end)
    if not ok or (tonumber(changed) or 0) < 1 then return false end

    record(name, -amount, plainReason(reason), by, GetInvokingResource() or 'dps_core')
    return true
end)

---What an account holds.
---@param name string
---@return integer? balance 0 for an account that does not exist yet. nil with no database.
exports('AccountBalance', function(name)
    name = accountName(name)
    if not name or not hasDatabase() then return nil end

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

    if ok then
        print('^2[dps_core]^7 accounts on (kept in dps_accounts)')
    else
        print(('^1[dps_core]^7 accounts off: the tables could not be made: %s'):format(problem))
    end
end)
