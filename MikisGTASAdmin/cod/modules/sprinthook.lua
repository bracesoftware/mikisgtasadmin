local n = 0
local KEY_JUMP = 14
local KEY_SPRINT = 16
local DISABLE_SPRINT = false
local ENABLE_SPRINT_TASK = nil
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
    if isButtonPressed(PLAYER_HANDLE, KEY_JUMP) then
        DISABLE_SPRINT = true
        if ENABLE_SPRINT_TASK ~= nil then
            MGSA_CHRONO.kill(ENABLE_SPRINT_TASK)
            ENABLE_SPRINT_TASK = nil
        end
        ENABLE_SPRINT_TASK = MGSA_CHRONO.task(
            1.0, function (id)
                DISABLE_SPRINT = false
                ENABLE_SPRINT_TASK = nil
            end, false
        )
    end
    if DISABLE_SPRINT then
        setGameKeyState(KEY_SPRINT, 0)
    end
end

local function __loop()
    if not MGSA_SPRINTHOOK then
        setPlayerNeverGetsTired(PLAYER_HANDLE, false)
        return
    end
    if not isCharOnFoot(PLAYER_PED) then
        return
    end

    --allowing bh on anti bh servers
    allowbunnyhop()
    --infrun
    setPlayerNeverGetsTired(PLAYER_HANDLE, true)
    --sprinthook
    if isButtonPressed(PLAYER_HANDLE, KEY_SPRINT) then
        local c = os.clock()
        if c >= n then
            setGameKeyState(KEY_SPRINT, 255)
            n = c + 0.04
        else
            setGameKeyState(KEY_SPRINT, 0)
        end
    end
end

return {
    loop = __loop,
    load = __load,
    toggle = __toggle
}