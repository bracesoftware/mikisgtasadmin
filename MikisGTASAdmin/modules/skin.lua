
function __294387(param)
    local skin = tonumber(param)

    if not skin or skin < 0 or skin > 311 or skin % 1 ~= 0 then
        sendWarningMessage("Koristi: setskin [0-311]")
        return
    end

    if isCharInAnyCar(PLAYER_PED) then
        sendErrorMessage("Izadji iz vozila prije promjene skina!")
        return
    end

    if isCharDead(PLAYER_PED) then
        sendErrorMessage("Ne mozes mijenjati skin dok si mrtav!")
        return
    end

    setPlayerModel(PLAYER_HANDLE, skin)

    sendSuccessMessage("Postavljen skin ID: " .. skin)
end

return {
    set = __294387
}