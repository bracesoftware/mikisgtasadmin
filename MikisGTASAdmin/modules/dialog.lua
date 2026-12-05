local pending = false

local function __show(title, text)
    sendInfoMessage("Ucitavanje podataka...")
    pending = true
    MGSA_CHRONO.task(
        0.3,
        function (id)
            MGSA_API.sampShowDialog(
                1987324, MESSAGE_HEADER .. " " .. COLOR_ELECTRIC_VIOLET .. title,
                COLOR_GRAY .. text, COLOR_GOLD.."U redu", "",0
            )
            pending = false
        end,
        false
    )
end

local function __load()
    MGSA_LOADED_MODULE({
        name = "Dialozi",
        desc = "Pruza funkcije za upravljanje dijalozima."
    })
end

local function __isPendingDialog()
    return pending
end

return {
    show = __show,
    isPendingDialog = __isPendingDialog,
    load = __load
}