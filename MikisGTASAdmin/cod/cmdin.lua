local active = false
local inputText = ""
local render = false

local POS = {
    x = 0, y = 0
}
local WIDTH = 500
local HEIGHT = 145
local MGSA_COMMAND_CONSOLE_OPEN = false
local COLORS = {
    background = WINDOW_BACKGROUND_COL,
    header = BLACK_TURQOISE,
    border = TURQOISE,
    title = TURQOISE,
    text = 0xFFFFFFFF,
    placeholder = BRIGHT_TURQOISE,
    input = 0xFF20202B,
    inputBorder = DARK_TURQOISE,
    footer = WINDOW_TEXT_COL
}
local ANIMATION_ID = nil
local CONSOLE_RENDER_INF = {
    border_thickness = 2
}
local CONSOLE_INFO = {
    timer = nil,
    pos = {
        x = 0,
        y = 0
    },
    opacity = 0,
    delay = 0.0000001,
    max_y_offset = 50,
    max_opacity = 100,
    clipboard = {},
    clipboard_idx = 0
}

local PLACEHOLDER = "Unesite komandu ili pritisnite `ENTER` za pomoc!"

local function __isOpen()
    return active
end

local function __open()
    if MGSA_MESSAGEBOX_RENDERED then
        MGSAAltChat.err("Prvo zatvorite prikazanu poruku!")
        return false
    end
    if active then return false end

    inputText = ""
    active = true
    render = true

    MGSAAltChat.send(
        {
            {
                text = "[KONZOLA] ",
                color = TIRKIZNA
            },
            {
                text = "Konzola uspjesno otvorena!",
                color = SIVA
            }
        }
    )

    if CONSOLE_INFO.timer ~= nil then
        MGSA_CHRONO.kill(CONSOLE_INFO.timer)
        CONSOLE_INFO.timer = nil
    end

    if ANIMATION_ID ~= nil then
        MGSARender.killShiningAnimation(ANIMATION_ID)
        ANIMATION_ID = nil
    end

    CONSOLE_INFO.opacity = 0
    CONSOLE_INFO.pos.y = CONSOLE_INFO.max_y_offset
    CONSOLE_INFO.delay = MGSA_LOCAL_PLAYER_DATA.rendering.delay

    CONSOLE_INFO.timer = MGSA_CHRONO.task(
        CONSOLE_INFO.delay, function (id)
            if CONSOLE_INFO.opacity >= 100 or CONSOLE_INFO.pos.y <= 0 then
                CONSOLE_INFO.opacity = CONSOLE_INFO.max_opacity
                CONSOLE_INFO.pos.y = 0
                MGSA_CHRONO.kill(CONSOLE_INFO.timer)
                CONSOLE_INFO.timer = nil
                ANIMATION_ID = MGSARender.renderShiningAnimation(
                    POS.x + CONSOLE_RENDER_INF.border_thickness,
                    POS.y + CONSOLE_RENDER_INF.border_thickness,
                    WIDTH - CONSOLE_RENDER_INF.border_thickness * 2,
                    HEIGHT - CONSOLE_RENDER_INF.border_thickness * 2
                )
                return
            end
            CONSOLE_INFO.opacity = CONSOLE_INFO.opacity + math.floor(CONSOLE_INFO.max_opacity / CONSOLE_INFO.max_y_offset) * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
            CONSOLE_INFO.pos.y = CONSOLE_INFO.pos.y - MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        end, true
    )

    CONSOLE_INFO.clipboard_idx = #CONSOLE_INFO.clipboard

    return true
end

local function __close()
    if not active then return false end

    active = false
    inputText = ""

    MGSAAltChat.send(
        {
            {
                text = "[KONZOLA] ",
                color = TIRKIZNA
            },
            {
                text = "Konzola zatvorena!",
                color = SIVA
            }
        }
    )

    if CONSOLE_INFO.timer ~= nil then
        MGSA_CHRONO.kill(CONSOLE_INFO.timer)
        CONSOLE_INFO.timer = nil
    end

    if ANIMATION_ID ~= nil then
        MGSARender.killShiningAnimation(ANIMATION_ID)
        ANIMATION_ID = nil
    end

    CONSOLE_INFO.timer = MGSA_CHRONO.task(
        CONSOLE_INFO.delay, function (id)
            if CONSOLE_INFO.opacity <= 0 then
                MGSA_CHRONO.kill(CONSOLE_INFO.timer)
                CONSOLE_INFO.timer = nil
                render = false
                return
            end
            CONSOLE_INFO.opacity = CONSOLE_INFO.opacity - math.floor(CONSOLE_INFO.max_opacity / CONSOLE_INFO.max_y_offset) * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
            CONSOLE_INFO.pos.y = CONSOLE_INFO.pos.y + MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        end, true
    )

    return true
end

local function __execute()
    if not active then return false end

    if inputText ~= CONSOLE_INFO.clipboard[#CONSOLE_INFO.clipboard] then
        if #CONSOLE_INFO.clipboard > 15 then
            table.remove(CONSOLE_INFO.clipboard, 1)
        end
        table.insert(CONSOLE_INFO.clipboard, inputText)
    end
    local command = inputText

    __close()

    if type(MGSA_KOMANDE) ~= "function" then
        print("[MGSA INPUT] MGSA_KOMANDE nije dostupna!")
        return false
    end

    local s, err = pcall(MGSA_KOMANDE, command)

    if not s then
        print("[MGSA INPUT] Greska: " .. tostring(err))
        return false
    end

    return true
end

local SPECIAL_SYMBOLS = {
    [0xBD] = { "-", "_" },   -- - / _
    [0xBB] = { "=", "+" },   -- = / +
    [0xBF] = { "/", "?" },   -- / / ?
    [0xBE] = { ".", ">" },   -- . / >
    [0xBC] = { ",", "<" },   -- , / <
    [0xBA] = { ";", ":" },   -- ; / :
    [0xDE] = { "'", "\"" },  -- ' / "
    [0xDB] = { "[", "{" },   -- [ / {
    [0xDD] = { "]", "}" },   -- ] / }
    [0xDC] = { "\\", "|" },  -- \ / |
    [0xC0] = { "`", "~" },   -- ` / ~
}

local SHIFT_NUMBERS = {
    [0x30] = ")",
    [0x31] = "!",
    [0x32] = "@",
    [0x33] = "#",
    [0x34] = "$",
    [0x35] = "%",
    [0x36] = "^",
    [0x37] = "&",
    [0x38] = "*",
    [0x39] = "(",
}


local function __loop()
    if not active then
        if (
            wasKeyPressed(MGSA_KEY_Z)
            and not MGSA_API.isSampChatOpened()
            and not MGSA_API.isSampDialogOnScreen()
            and not MGSADialog.isPendingDialog()
        ) then
            __open()
        end
        return
    end

    if wasKeyPressed(MGSA_KEY_ENTER) then
        selectSound()
        __execute()
        return
    end

    if MGSA_API.isSampDialogOnScreen() then
        __close()--if somewhy somehow dialog opens while the console is open then close the console
        return
    end

    if wasKeyPressed(MGSA_KEY_ESC) then
        selectSound()
        __close()
        return
    end

    if wasKeyPressed(MGSA_KEY_BACKSPACE) then
        typeSound()
        inputText = inputText:sub(1, -2)
    end

    if wasKeyPressed(MGSA_KEY_UP) then
        typeSound()
        if #CONSOLE_INFO.clipboard < 1 then return end
        inputText = CONSOLE_INFO.clipboard[CONSOLE_INFO.clipboard_idx]
        CONSOLE_INFO.clipboard_idx = CONSOLE_INFO.clipboard_idx - 1
        if CONSOLE_INFO.clipboard_idx < 1 then
            CONSOLE_INFO.clipboard_idx = #CONSOLE_INFO.clipboard
        end
    end
    if wasKeyPressed(MGSA_KEY_DOWN) then
        typeSound()
        if #CONSOLE_INFO.clipboard < 1 then return end
        inputText = CONSOLE_INFO.clipboard[CONSOLE_INFO.clipboard_idx]
        CONSOLE_INFO.clipboard_idx = CONSOLE_INFO.clipboard_idx + 1
        if CONSOLE_INFO.clipboard_idx > #CONSOLE_INFO.clipboard then
            CONSOLE_INFO.clipboard_idx = 1
        end
    end

    local shift = isKeyDown(MGSA_KEY_SHIFT) or isKeyDown(MGSA_KEY_LSHIFT) or isKeyDown(MGSA_KEY_RSHIFT)

    for i = 0, 9 do
        local key = 0x30 + i
        local kk = wasKeyPressed(key)
        if kk and shift then
            inputText = inputText..tostring(SHIFT_NUMBERS[key])
            typeSound()
        end
        if kk and not shift then
            inputText = inputText..tostring(i)
            typeSound()
        end
    end

    for i, k in pairs(SPECIAL_SYMBOLS) do
        if wasKeyPressed(i) then
            typeSound()
            inputText = inputText..(shift and k[2] or k[1])
        end
    end

    for i = 0, 25 do
        local key = 0x41 + i
        if wasKeyPressed(key) then
            local shift = isKeyDown(0x10) or isKeyDown(0xA0) or isKeyDown(0xA1)
            local char = string.char(65 + i)
            if not shift then
                char = char:lower()
            end
            inputText = inputText..char
            typeSound()
        end
    end

    if wasKeyPressed(MGSA_KEY_SPACE) then
        inputText = inputText .. " "
        typeSound()
    end

end

local function __isCommandConsoleOpen() return MGSA_COMMAND_CONSOLE_OPEN end

local function __render()
    MGSA_COMMAND_CONSOLE_OPEN = render and active
    if not render then return end

    local x = math.floor((MGSA_LOCAL_PLAYER_DATA.rendering.screen_width - WIDTH) * 0.5) + CONSOLE_INFO.pos.x
    local y = math.floor((MGSA_LOCAL_PLAYER_DATA.rendering.screen_height - HEIGHT) * 0.5) + CONSOLE_INFO.pos.y
    POS.x = x
    POS.y = y
    renderDrawBoxWithBorder(
        x, y,
        WIDTH, HEIGHT,
        MGSARender.setColorOpacity(COLORS.background, CONSOLE_INFO.opacity - 25),
        CONSOLE_RENDER_INF.border_thickness,
        MGSARender.setColorOpacity(MGSA_STICKMAN_COLOR, CONSOLE_INFO.opacity - 10)--COLORS.border
    )

    renderDrawBox(
        x + 2, y + 2,
        WIDTH - 4, 32,
        MGSARender.setColorOpacity(COLORS.header, CONSOLE_INFO.opacity)
    )
    renderFontDrawText(
        MGSA_FONT_BOLD,
        MGSA_PROJECT_NAME,
        x + 16, y + 11,
        MGSARender.setColorOpacity(COLORS.title, CONSOLE_INFO.opacity)
    )
    renderFontDrawText(
        MGSA_FONT,
        "Unesite komandu:",
        x + 18, y + 47,
        MGSARender.setColorOpacity(COLORS.footer, CONSOLE_INFO.opacity)
    )
    renderDrawBoxWithBorder(
        x + 16, y + 68,
        WIDTH - 32, 36,
        MGSARender.setColorOpacity(COLORS.input, CONSOLE_INFO.opacity),
        1,
        MGSARender.setColorOpacity(COLORS.inputBorder, CONSOLE_INFO.opacity)
    )

    local displayText = inputText
    local textColor = MGSARender.setColorOpacity(COLORS.text, CONSOLE_INFO.opacity)

    if inputText == "" then
        displayText = PLACEHOLDER
        textColor = MGSARender.setColorOpacity(COLORS.placeholder, CONSOLE_INFO.opacity)
    end

    if displayText:len() > 48 then
        displayText = displayText:sub(-48)
    end

    if math.floor(os.clock() * 2) % 2 == 0 then
        if inputText ~= "" then displayText = displayText .. "_" end
    end

    renderFontDrawText(
        MGSA_FONT,
        displayText,
        x + 27, y + 80,
        textColor
    )

    renderFontDrawText(
        MGSA_FONT,
        "ENTER - izvrsi",
        x + 18, y + 119,
        MGSARender.setColorOpacity(COLORS.footer, CONSOLE_INFO.opacity)
    )

    renderFontDrawText(
        MGSA_FONT,
        "ESC - odustani",
        x + WIDTH - 150, y + 119,
        MGSARender.setColorOpacity(COLORS.footer, CONSOLE_INFO.opacity)
    )
end

local function __load()
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.CMDIN)
    return true
end

return {
    load = __load,
    render = __render,
    isCommandConsoleOpen = __isCommandConsoleOpen,
    isOpen = __isOpen,
    loop = __loop
}
