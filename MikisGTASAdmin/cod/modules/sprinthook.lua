local n = 0
local KEY_JUMP = 14
local KEY_SPRINT = 16
local function __toggle()
    MGSA_SPRINTHOOK = not MGSA_SPRINTHOOK
    MGSA_CONFIG.saveBoolean(MGSA_SYSTEM_MODULES.SPRINTHOOK.id, MGSA_SPRINTHOOK)
    sendInfoMessage("Promijenjen status sprinthook-a!")
    MGSAAltChat.send(
        {
            {
                text = "Sprinthook modul ",
                color = SVIJETLO_SIVA
            },
            {
                text = MGSA_SPRINTHOOK and "omogucen" or "onemogucen",
                color = MGSA_SPRINTHOOK and ZELENA or CRVENA
            },
            {
                text = ".", color = SVIJETLO_SIVA
            }
        }
    )
end

local function __load()
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.SPRINTHOOK)
end

local function allowbunnyhop()
    if isCharOnFoot(PLAYER_PED) then
        if isButtonPressed(PLAYER_HANDLE, KEY_JUMP) then
            setGameKeyState(KEY_SPRINT, 0)
        end
    end
end

local function __loop()
    if not MGSA_SPRINTHOOK then
        setPlayerNeverGetsTired(PLAYER_HANDLE, false)
        return
    end

    --allowing bh on anti bh servers
    allowbunnyhop()
    --infrun
    setPlayerNeverGetsTired(PLAYER_HANDLE, true)
    --sprinthook
    if isCharOnFoot(PLAYER_PED) then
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