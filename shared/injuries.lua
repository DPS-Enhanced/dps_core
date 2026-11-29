-- dps_core, the injuries service. Loaded on both sides.
--
-- The medical script keeps what is wrong with a player on the player itself, as state values.
-- This file is the one place that knows their names. Everything else asks GetInjuries and gets
-- the same plain table back, whichever medical script is underneath.

---The body parts a medical script can report, in a fixed order.
local PARTS <const> = {
    'HEAD', 'NECK', 'SPINE', 'UPPER_BODY', 'LOWER_BODY',
    'LARM', 'LHAND', 'LFINGER', 'LLEG', 'LFOOT',
    'RARM', 'RHAND', 'RFINGER', 'RLEG', 'RFOOT',
}

local STATE <const> = { [1] = 'alive', [2] = 'laststand', [3] = 'dead' }

local PART_KEY <const> = 'qbx_medical:injuries:'
local BLEED_KEY <const> = 'qbx_medical:bleedLevel'
local DEATH_KEY <const> = 'qbx_medical:deathState'

---Every state name the service reads, so a client can watch them for changes.
InjuryStateKeys = { BLEED_KEY, DEATH_KEY }
for i = 1, #PARTS do InjuryStateKeys[#InjuryStateKeys + 1] = PART_KEY .. PARTS[i] end

---@class DpsInjuries
---@field state 'alive' | 'laststand' | 'dead'
---@field bleed integer 0 (none) to 4 (heavy)
---@field parts table<string, integer> body part -> how bad, 1 (sore) to 4 (severe). Unhurt parts are absent.
---@field count integer how many parts are hurt

---@param state table a player's state bag
---@return DpsInjuries
function ReadInjuries(state)
    local parts, count = {}, 0

    for i = 1, #PARTS do
        local injury = state[PART_KEY .. PARTS[i]]
        local severity = type(injury) == 'table' and tonumber(injury.severity) or nil

        if severity and severity >= 1 then
            parts[PARTS[i]] = math.min(4, math.floor(severity))
            count += 1
        end
    end

    return {
        state = STATE[state[DEATH_KEY]] or 'alive',
        bleed = math.max(0, math.min(4, math.floor(tonumber(state[BLEED_KEY]) or 0))),
        parts = parts,
        count = count,
    }
end
