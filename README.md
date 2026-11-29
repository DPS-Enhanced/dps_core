# dps_core

The DPS service layer, for Qbox servers on FiveM for GTAV Enhanced.

## What it is for

A DPS resource often needs something another script provides: a dispatch board, vehicle keys, the
inventory, fuel. If each resource names that script itself, then changing the script means
changing every resource.

`dps_core` is the one place that names them. A resource asks `dps_core`, and `dps_core` asks
whichever script is underneath.

```lua
-- Instead of naming an MDT, a keys script, an inventory and a fuel script:
exports.dps_core:Dispatch({ code = '10-31', type = 'Store robbery', priority = 2, coords = coords })
exports.dps_core:GiveKeys(source, vehicle)
exports.dps_core:AddItem(source, 'water', 2)
local fuel = exports.dps_core:GetFuel(vehicle)
```

It is not a framework. The framework is [Qbox](https://github.com/Qbox-project). This sits on top.

## What is underneath today

| Service | Script underneath | If that script is not running |
|---|---|---|
| Dispatch | [sd-phone](https://github.com/Samuels-Development/sd-phone), its MDT call board | The call is dropped. `Dispatch` returns `nil`. |
| Vehicle keys | [qbx_vehiclekeys](https://github.com/Qbox-project/qbx_vehiclekeys) | Returns `false` |
| Items | [ox_inventory](https://github.com/overextended/ox_inventory) | Returns `false`, or `0` for a count |
| Fuel | [ox_fuel](https://github.com/overextended/ox_fuel) | Still works. Fuel is a number kept on the vehicle. |
| Injuries | [dps_medical](https://github.com/DPS-Enhanced/dps_medical), or the Qbox `qbx_medical` it is a port of | Returns `nil` |

Every service is optional. A resource never breaks because a server chose not to run one.

## Install

1. Put this folder in your server's `resources`.
2. `ensure dps_core` after `qbx_core`, and before the DPS resources that use it.
3. Look for this line in the console. It tells you which services have a script behind them:

```
[dps_core] v0.2.0 ready: dispatch on (sd-phone), keys on (qbx_vehiclekeys), items on (ox_inventory), fuel on (ox_fuel), injuries on (qbx_medical)
```

Needs `ox_lib` and `qbx_core`.

## The calls

### Server

| Call | Returns | What it does |
|---|---|---|
| `Dispatch(call)` | call id, or `nil` | Raises a call on the dispatch board |
| `CleanText(text, limit?)` | text, or `nil` | Cuts text down to plain characters, the way `Dispatch` does |
| `GiveKeys(source, vehicle, quiet?)` | `true` or `false` | Gives a player the keys to a vehicle |
| `RemoveKeys(source, vehicle, quiet?)` | `true` or `false` | Takes them away |
| `HasKeys(source, vehicle)` | `true` or `false` | Does the player hold the keys? |
| `AddItem(source, item, count?, metadata?)` | `true` or `false` | Gives an item. `false` if they cannot carry it. |
| `RemoveItem(source, item, count?, metadata?)` | `true` or `false` | Takes an item |
| `CountItem(source, item)` | a number | How many they hold |
| `GetFuel(vehicle)` | 0 to 100 | A vehicle's fuel |
| `SetFuel(vehicle, amount)` | `true` or `false` | Sets it |
| `GetInjuries(source)` | a table, or `nil` | What is wrong with a player. Read only. |
| `Report(kind, data?)` | `true` or `false` | Says that something happened. See "Reports". |
| `RecentReports(kind?, limit?)` | a list | The latest reports, newest last |
| `Services()` | a table | Which services have a script behind them |

`vehicle` is always the vehicle entity.

**Reports.** A resource says what happened, once, and does not care who listens:

```lua
exports.dps_core:Report('police.fine', { officer = 'ABC12345', citizen = 'XYZ98765', amount = 250, reason = 'Speeding' })
```

Anything that wants to know listens on the server:

```lua
AddEventHandler('dps_core:report', function(report)
    -- report.kind  'police.fine'
    -- report.at    when, as os.time()
    -- report.from  the resource that reported it
    -- report.data  the details
end)
```

- `kind` is `area.event` in lower case. Anything else is refused.
- `data` is a flat table of text, numbers, true or false, and positions. Text is cleaned the way
  `Dispatch` cleans it. Anything else is dropped. At most 24 fields.
- It is a plain server event. **A player's game cannot fire it.**
- The last 200 reports are kept in memory, for a script that starts late. A restart clears them.
  Nothing is written to the database: a script that wants a lasting record listens and keeps its
  own.
- `Report` is for a server script, about something it has already checked and done.

**A dispatch call:**

| Field | Meaning |
|---|---|
| `code` | A short code for the board, for example `'10-31'` |
| `type` | What happened, in a few words |
| `priority` | 1 is the most urgent |
| `location` | Street or place name |
| `coords` | Where it is. A vector or a plain table. |
| `suspect`, `weapon` | Optional detail |
| `domain` | `'ems'` for the medical board. Anything else goes to the police board. |

`Dispatch` is for alerts a server script decides on by itself. If a client asked for the alert,
check it in your own script first: who is asking, how often, and where they really are.

**Text is cleaned for you.** Every text field is cut down to letters, digits, spaces and plain
punctuation, and to a set length, before it reaches the board. Text on a call often began in a
player's game, such as a street name or a typed message, and ends on a dispatcher's screen. Use
`CleanText` when you show the same words somewhere else too.

### Client

| Call | Returns | What it does |
|---|---|---|
| `HasKeys(vehicle)` | `true` or `false` | Does this player hold the keys? |
| `GetFuel(vehicle)` | 0 to 100 | A vehicle's fuel |
| `SetFuel(vehicle, amount)` | `true` or `false` | Sets it, for a vehicle this player controls |

| `GetInjuries()` | a table, or `nil` | What is wrong with this player |

Keys, items and dispatch can only be changed from the server, on purpose.

**What `GetInjuries` returns:**

```lua
{
    state = 'alive',          -- 'alive', 'laststand' or 'dead'
    bleed = 2,                -- 0 is none, 4 is heavy
    parts = { LLEG = 3 },     -- body part -> how bad, 1 is sore, 4 is severe. Unhurt parts are absent.
    count = 1,                -- how many parts are hurt
}
```

Body parts: `HEAD`, `NECK`, `SPINE`, `UPPER_BODY`, `LOWER_BODY`, `LARM`, `LHAND`, `LFINGER`, `LLEG`,
`LFOOT`, `RARM`, `RHAND`, `RFINGER`, `RLEG`, `RFOOT`.

A client script that draws injuries can listen and not keep asking:

```lua
AddEventHandler('dps_core:injuriesChanged', function(injuries)
    -- the same table as above, for this player
end)
```

## Change what is underneath

Open `server/main.lua`. The table at the top, `PROVIDER`, names the script for each service.
