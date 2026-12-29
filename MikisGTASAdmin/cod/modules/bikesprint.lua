
local MIKIGTASADMIN_CANSPRINT = true
local MIKIGTASADMIN_CANSPRINT_OLD = true
local BUTTON_SPRINT = MGSA_KEY_R
local bike = {[481] = true, [509] = true, [510] = true}
local MGSA_CHARGE = 0
local MINIMUM_BIKE_CHARGE = 30
local function __renderBikeCharge()
    if MGSA_CHARGE <= 0 then return end
    if not MGSA_API.gtasaIsCharInAnyVehicle(PLAYER_PED) then return end
    local model = MGSA_API.gtasaGetPlayerVehicleModel()
    local bb = MGSA_API.gtasaIsPlayerInVehicle() and bike[model]
    if not bb then return end
    local v = storeCarCharIsInNoSave(PLAYER_PED)
    if v ~= nil and v ~= 0 then
        local x, y, z = getCarCoordinates(v)
        local sx, sy = convert3DCoordsToScreen(x, y, z)
        if sx and sy then
            MGSARender.renderComplexLabel(
                MGSA_FONT, sx, sy - 20,
                {
                    {
                        text = "Charge za skok: ",
                        color = TURQOISE
                    },
                    {
                        text = string.format("%d", MGSA_CHARGE),
                        color = (function (xx)
                            local col = SIVA
                            if xx > MINIMUM_BIKE_CHARGE then col = GREEN end
                            if xx > 50 then col = YELLOW end
                            if xx > 60 then col = ORANGE end
                            if xx > 70 then col = CRVENA end
                            if xx >= MGSA_BIKEJUMP_MAXCHARGE then col = KORALJNA end
                            return col
                        end)(MGSA_CHARGE)
                    }
                },
                MGSA_RENDER_ALIGNMENT_CENTER
            )
        end
    end
end
local function __bikeCameraTweak()
    --idk bro
end

local function __toggle()
    MGSARender.loading(2)
    MGSA_BIKE_TWEAKS = not MGSA_BIKE_TWEAKS
    MGSA_CONFIG.saveBoolean(MGSA_SYSTEM_MODULES.BIKESPRINT.id, MGSA_BIKE_TWEAKS)
    sendWarningMessage("Bike Tweaks modul je izmijenjen!")
    if MGSA_BIKE_TWEAKS then
        MGSAAltChat.send(
            {{
                text = "Biketweaks modul ",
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
            text = "Biketweaks modul ",
            color = BIJELA
        },
        {
            text = "onemogucen!",
            color = CRVENA
        }}
    )
end

local function __load()
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.BIKESPRINT)
end

local nextPressTime = 0
local isHoldingSprint = false

local function __loop()
    if MGSA_API.gtasaIsGameMinimized() then return end
    if not MGSA_BIKE_TWEAKS then return end
    MIKIGTASADMIN_CANSPRINT = (
        not MGSA_API.isSampChatOpened()
        and not MGSA_API.isSampDialogOnScreen()
        and not MGSACommandInput.isCommandConsoleOpen()
    )

    __renderBikeCharge()

    if MIKIGTASADMIN_CANSPRINT ~= MIKIGTASADMIN_CANSPRINT_OLD then
        if MIKIGTASADMIN_CANSPRINT then
            MGSAAltChat.send(
                {{
                    text = "Automatsko sprintanje sa biciklom ",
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
                    text = "Automatsko sprintanje sa biciklom ",
                    color = BIJELA
                },
                {
                    text = "iskljuceno!",
                    color = CRVENA
                }}
            )
        end
        MIKIGTASADMIN_CANSPRINT_OLD = MIKIGTASADMIN_CANSPRINT
    end

    if MIKIGTASADMIN_CANSPRINT and isKeyDown(BUTTON_SPRINT) then
        if MGSA_API.gtasaIsPlayerInVehicle() then
            local model = MGSA_API.gtasaGetPlayerVehicleModel()
            if bike[model] then
                local c = os.clock()
                if c >= nextPressTime then
                    if isHoldingSprint then
                        setGameKeyState(16, 0)
                        isHoldingSprint = false
                        nextPressTime = c + 0.05
                    else
                        setGameKeyState(16, 255)
                        isHoldingSprint = true
                        nextPressTime = c + 0.05
                    end
                end
                return
            end
        end
    end
    if isHoldingSprint then
        setGameKeyState(16, 0)
        isHoldingSprint = false
    end
end

local function __bikeJump__()
    if MGSA_API.gtasaIsGameMinimized() then return end
    if not MGSA_BIKE_TWEAKS then return end
    if not MIKIGTASADMIN_CANSPRINT then return end
    local model = MGSA_API.gtasaGetPlayerVehicleModel()
    local bb = MGSA_API.gtasaIsPlayerInVehicle() and bike[model]
    if not bb then return end
    local ped = MGSA_API.gtasaGetPlayerPointer()
    if ped == nil or ped == 0 then return end
    local veh = MGSA_API.gtasaGetPlayerVehiclePointer(ped)
    if veh == nil or veh == 0 then return end
    ---------------------
    local lalt = isKeyDown(MGSA_KEY_LALT)
    if lalt then
        if not (getCharHeightAboveGround(PLAYER_PED) >= 1.5) and MGSA_CHARGE < MGSA_BIKEJUMP_MAXCHARGE then
            MGSA_CHARGE = MGSA_CHARGE + 1
        end
    end
    if not lalt and MGSA_CHARGE > MINIMUM_BIKE_CHARGE then
        local rc = MGSA_CHARGE * 0.006 - (MGSA_CHARGE * 0.5) * 0.0001
        writeMemory(veh + 0x4c, 4, representFloatAsInt(rc), false)
        MGSA_CHARGE = 0
        __bikeCameraTweak()
    end
end

local INTERVAL = 1 / 90 --logic at fixed cps
local MGSA_BIKEJUMP_NEXT = os.clock()

local function __bikeJump()
    local now = os.clock()
    if now >= MGSA_BIKEJUMP_NEXT then
        __bikeJump__()
        MGSA_BIKEJUMP_NEXT = MGSA_BIKEJUMP_NEXT + INTERVAL
    end
end

local function maxbjc(param)
    local maxc = tonumber(param)

    if not maxc or maxc < MINIMUM_BIKE_CHARGE or maxc > 99999 or maxc % 1 ~= 0 then
        sendWarningMessage(string.format("Koristi: maxbjc [%d-99999]",MINIMUM_BIKE_CHARGE))
        return
    end
    MGSA_BIKEJUMP_MAXCHARGE = maxc
    MGSA_CONFIG.saveInteger(MGSA_COMMAND_NAMES.MAX_CHARGE, maxc)
    sendSuccessMessage("Postavljen maksimalni napon na biciklu: " .. maxc)
end


return {
    toggle = __toggle,
    bikeJump = __bikeJump,
    loop = __loop,
    load = __load,
    maxbjc = maxbjc
}