
local MGSA_SPECA = false
local MGSA_SPEC_TARGET = nil

local function __load()
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.SPEC)
end

local function stopSpec()
    if not MGSA_SPECA then
        sendErrorMessage("Vi niste u specu.")
        return
    end

    restoreCameraJumpcut()

    MGSA_SPECA = false
    MGSA_SPEC_TARGET = nil

    sendWarningMessage("Izasli ste iz speca.")
    MGSAAltChat.send({
        { text = "[", color = KORALJNA },
        { text = " Spec ugasen. ", color = SVIJETLO_SIVA },
        { text = "]", color = KORALJNA },
    })
end

local function startSpec(targetId)
    if not MGSA_API.sampIsPlayerConnected(targetId) then
        sendErrorMessage("Taj igrac nije povezan na server!")
        return
    end

    local result, ped = MGSA_API.sampGetCharHandleBySampPlayerId(targetId)

    if not result or not doesCharExist(ped) then
        sendErrorMessage("Igrac nije u vasoj stream zoni!")
        return
    end

    if isCharInAnyCar(ped) then
        local veh = storeCarCharIsInNoSave(ped)

        cameraSetLerpFov(70.0, 70.0, 1000, true)

        attachCameraToVehicle(
            veh,
            0.0, -5.0, 2.0,
            0.0, 0.0, 0.0,
            0.0, 2
        )
    else
        attachCameraToChar(
            ped,
            0.0, -3.0, 1.0,
            0.0, 0.0, 0.0,
            0.0, 2
        )
    end

    MGSA_SPECA = true
    MGSA_SPEC_TARGET = targetId

    sendInfoMessage("Poceli ste sa specom igraca " .. targetId .. "!")
    MGSAAltChat.send({
        { text = "[", color = MGSA_SPECIAL_COLORS.VEHICLE_EXIT },
        { text = " Spec pokrenut. ", color = SVIJETLO_SIVA },
        { text = "]", color = MGSA_SPECIAL_COLORS.VEHICLE_EXIT },
    })
end

local function __spec(arg)
    if not arg or arg == "" then
        sendWarningMessage("Koristi: spec [ID igraca]")
        return
    end

    local targetId = tonumber(arg)

    if not targetId or targetId < 0 or targetId > 1004 or targetId % 1 ~= 0 then
        sendErrorMessage("Unijeli ste nevazeci ID.")
        return
    end

    startSpec(targetId)
end

local function __specoff()
    stopSpec()
end

local function __update()
    if not MGSA_SPECA or not MGSA_SPEC_TARGET then
        return
    end

    if not MGSA_API.sampIsPlayerConnected(MGSA_SPEC_TARGET) then
        stopSpec()
        sendWarningMessage("Igrac kojeg ste pratili je napustio server.")
        return
    end

    local result, ped = MGSA_API.sampGetCharHandleBySampPlayerId(MGSA_SPEC_TARGET)

    if not result or not ped or not doesCharExist(ped) or ped == 0 then
        sendWarningMessage("Ped pointer vise nije validan, spec ugasen.")
        stopSpec()
        return
    end

    if isCharInAnyCar(ped) then
        local veh = storeCarCharIsInNoSave(ped)
        if not veh or veh == 0 or not doesVehicleExist(veh) then
            stopSpec()
            sendWarningMessage("Vehicle pointer vise nije validan, spec ugasen.")
            return
        end

        attachCameraToVehicle(
            veh,
            0.0, -5.0, 2.0,
            0.0, 0.0, 0.0,
            0.0, 2
        )
    else
        attachCameraToChar(
            ped,
            0.0, -3.0, 1.0,
            0.0, 0.0, 0.0,
            0.0, 2
        )
    end
end

return {
    load = __load,
    spec = __spec,
    specoff = __specoff,
    update = __update
}
