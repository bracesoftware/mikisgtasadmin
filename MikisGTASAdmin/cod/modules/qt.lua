local FAST_TURN_RATE = 15.0
local SLOW_TURN_RATE = 8.0
local function __toggle()
    MGSARender.loading(2)
    MGSA_QUICK_TURN = not MGSA_QUICK_TURN
    MGSA_CONFIG.saveBoolean(MGSA_SYSTEM_MODULES.QT.id, MGSA_QUICK_TURN)
    sendWarningMessage("QuickTurn modul je izmijenjen!")
    if MGSA_QUICK_TURN then
        MGSAAltChat.send(
            {{
                text = "QuickTurn modul ",
                color = BIJELA
            },
            {
                text = "omogucen!",
                color = ZELENA
            }}
        )
        return
    end
    MGSAAltChat.send(
        {{
            text = "QuickTurn modul ",
            color = BIJELA
        },
        {
            text = "onemogucen!",
            color = CRVENA
        }}
    )
end

local ff = MGSA_MEMORY.setfloat

local function __loop()
    local pp = getCharPointer(PLAYER_PED)
    if pp ~= 0 then
        ff(pp + 0x560, MGSA_QUICK_TURN and FAST_TURN_RATE or SLOW_TURN_RATE, false)
    end
end

local function __load()
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.QT)
end

return {
    loop = __loop,
    toggle = __toggle,
    load = __load
}