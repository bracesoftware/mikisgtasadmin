local n = 0

local function __toggle()
    MGSA_SPRINTHOOK = not MGSA_SPRINTHOOK
    sendInfoMessage("Promijenjen status sprinthook-a!")
    if MGSA_SPRINTHOOK then
        MGSAAltChat.send(
            {{
                text = "Brzo trcanje ",
                color = BIJELA
            },
            {
                text = "ukljuceno!",
                color = ZELENA
            }}
        )
    else
        MGSAAltChat.send(
            {{
                text = "Brzo trcanje ",
                color = BIJELA
            },
            {
                text = "iskljuceno!",
                color = ZELENA
            }}
        )
    end
end

local function __load()
    MGSA_LOADED_MODULE(
        {
            name = "Sprinthook",
            desc = "Pruza automatsko brzo trcanje pri cemu se ne mozete umoriti."
        }
    )
end

local function __loop()
    if MGSA_API.gtasaIsGameMinimized() then return end
    if not MGSA_SPRINTHOOK then
        setPlayerNeverGetsTired(PLAYER_HANDLE, false)
        return
    end

    setPlayerNeverGetsTired(PLAYER_HANDLE, true)

    if MGSA_SPRINTHOOK and isCharOnFoot(PLAYER_PED) then
        if isButtonPressed(PLAYER_HANDLE, 16) then
            local c = os.clock()
            if c >= n then
                setGameKeyState(16, 255)
                n = c + 0.04
            else
                setGameKeyState(16, 0)
            end
        end
    end
end

return {
    loop = __loop,
    load = __load,
    toggle = __toggle
}