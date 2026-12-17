local FAST_TURN_RATE = 15.0

local function __toggle()
    MGSARender.loading(2)
    MGSA_QUICK_TURN = not MGSA_QUICK_TURN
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

local func1 = MGSA_MEMORY.getfloat
local func2 = MGSA_MEMORY.setfloat
local OLD_RATE = 0
local function __loop()
    local pp = getCharPointer(PLAYER_PED)
    if pp ~= 0 then
        local currentRate = func1(pp + 0x560, false)
        OLD_RATE = currentRate
        if currentRate < FAST_TURN_RATE then
            func2(pp + 0x560, MGSA_QUICK_TURN and FAST_TURN_RATE or OLD_RATE, false)
        end
    end
end

local function __load()
    MGSA_LOADED_MODULE({
        name = "QuickTurn",
        desc = "Modul koji popravlja kretanje igraca."
    })
end

return {
    loop = __loop,
    toggle = __toggle,
    load = __load
}