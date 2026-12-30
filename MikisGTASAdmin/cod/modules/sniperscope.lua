
local function __toggle()
    MGSARender.loading(2)
    MGSA_SNIPER_SCOPE = not MGSA_SNIPER_SCOPE
    MGSA_CONFIG.saveBoolean(MGSA_SYSTEM_MODULES.SNIPERSCOPE.id, MGSA_SNIPER_SCOPE)
    sendWarningMessage("Promijenjen status modula toggle sniper scope!")
    MGSAAltChat.send(
        {
            {
                text = "Sniper Scope ",
                color = SVIJETLO_SIVA
            },
            {
                text = MGSA_SNIPER_SCOPE and "ukljucen" or "iskljucen",
                color = MGSA_SNIPER_SCOPE and ZELENA or CRVENA
            },
            {
                text = ".", color = SVIJETLO_SIVA
            }
        }
    )
end
----------------------------------------------------------------------
local function __load()
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.SNIPERSCOPE)
end
-------------------------------------------------------------------------
------------------------------------------------------------------------

local toggleScope = false
local wasRmbPressed = false
local function __loop()
    if not MGSA_SNIPER_SCOPE then return end
    if isCharOnFoot(PLAYER_PED) then
        local cc = getCurrentCharWeapon(PLAYER_PED)
        if cc == 34 then
            local rmb = isKeyDown(MGSA_KEY_RMB)
            if rmb and not wasRmbPressed then
                toggleScope = not toggleScope
                MGSAAltChat.send({
                    {
                        text = "Nisan snajpera ",
                        color = SVIJETLO_SIVA
                    },
                    {
                        text = toggleScope and "otvoren" or "zatvoren",
                        color = toggleScope and BRIGHT_TURQOISE or TURQOISE
                    },
                    {
                        text = "!", color = SVIJETLO_SIVA
                    }
                })
                wasRmbPressed = true
            elseif not rmb then
                wasRmbPressed = false
            end
            if toggleScope then
                setGameKeyState(6, 1)
            end
        else
            toggleScope = false
            wasRmbPressed = false
        end
    else
        toggleScope = false
        wasRmbPressed = false
    end
end


return {
    load = __load,
    loop = __loop,
    toggle = __toggle
}