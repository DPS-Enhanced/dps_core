-- dps_core: the way out.
--
-- A screen that takes the keyboard can fail and leave the player unable to move, type or open
-- the pause menu. This file is the way out that does not depend on that screen working.
--
--   F10, or /unstick      gives the keyboard and the mouse back, and unfreezes the player
--
-- /unstick can be typed in the F8 console, which works even while a screen holds the keyboard.
--
-- Keyboard focus belongs to the script that took it. One script cannot take it off another. So
-- this does two things: it drops its own, and it fires 'dps_core:unstick' so every DPS screen
-- drops theirs. A DPS script that ever takes the keyboard must listen for that event.

---@param name string a function of ox_lib that closes one of its screens
local function closeLibScreen(name)
    local close = lib[name]
    if type(close) ~= 'function' then return end

    -- One screen failing to close must not stop the rest.
    pcall(close)
end

local function unstick()
    -- Every DPS screen that holds the keyboard lets go of it.
    TriggerEvent('dps_core:unstick')

    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)

    -- The ox_lib screens most scripts use.
    closeLibScreen('hideContext')
    closeLibScreen('hideMenu')
    closeLibScreen('hideRadial')
    closeLibScreen('closeInputDialog')
    closeLibScreen('closeAlertDialog')
    closeLibScreen('hideTextUI')

    local ped = PlayerPedId()
    if ped ~= 0 then
        FreezeEntityPosition(ped, false)
        SetPlayerControl(PlayerId(), true, 0)
    end

    CoreLog('dps_core', 'unstick was used: keyboard and mouse given back')
end

RegisterCommand('unstick', unstick, false)
RegisterKeyMapping('unstick', 'Unstick: give the keyboard back and unfreeze', 'keyboard', 'F10')

---Lets another DPS script free the player the same way, for example when its own screen fails.
exports('Unstick', unstick)

-- The Esc guard. While any screen holds the keyboard, Esc belongs to that screen and never
-- opens the pause menu behind it. It is held for half a second after the screen closes, so the
-- Esc press that closed it does not fall through to the game.
--
-- This checks ten times a second, and runs every frame only while a screen holds the keyboard.
local PAUSE_CONTROLS <const> = { 199, 200, 322 }
local HOLD_MS <const> = 500

CreateThread(function()
    local holdUntil = 0

    while true do
        local now = GetGameTimer()
        if IsNuiFocused() then holdUntil = now + HOLD_MS end

        if now < holdUntil then
            for i = 1, #PAUSE_CONTROLS do
                DisableControlAction(0, PAUSE_CONTROLS[i], true)
            end
            Wait(0)
        else
            Wait(100)
        end
    end
end)
