local active = false
local render = false
local messageBoxText = {}
local messageBoxTitle = ""
local POS = {
    x = 0, y = 0
}
local WIDTH = 800
local HEIGHT = 400
local MGSA_MESSAGEBOX_OPEN = false
local originalText = ""
local MGSA_DISPLAYTEXT_CACHE = {}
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
local SHININGANIMATION_HOST_TASK_ID = nil
local MESSAGEBOX_RENDER_INF = {
    border_thickness = 2,
    font_height = 0,
    longest = 0
}
local MESSAGEBOX_INFO = {
    timer = nil,
    pos = {
        x = 0,
        y = 0
    },
    opacity = 0,
    delay = 0.0000001,
    max_y_offset = 50,
    max_opacity = 100
}

local function __load()
    MESSAGEBOX_RENDER_INF.font_height = renderGetFontDrawHeight(MGSA_FONT_SMALL)
end

local function __isOpen()
    return active
end

local function __close()
    if not active then
        return
    end
    active = false
    MGSA_CHRONO.task(0.2, function ()
        MGSA_API.setPlayerControllable(true)
    end, false)

    if MESSAGEBOX_INFO.timer ~= nil then
        MGSA_CHRONO.kill(MESSAGEBOX_INFO.timer)
        MESSAGEBOX_INFO.timer = nil
    end

    if ANIMATION_ID ~= nil then
        MGSARender.killShiningAnimation(ANIMATION_ID)
        ANIMATION_ID = nil
    end

    if SHININGANIMATION_HOST_TASK_ID ~= nil then
        MGSA_CHRONO.kill(SHININGANIMATION_HOST_TASK_ID)
        SHININGANIMATION_HOST_TASK_ID = nil
    end

    MESSAGEBOX_INFO.timer = MGSA_CHRONO.task(
        MESSAGEBOX_INFO.delay, function (id)
            if MESSAGEBOX_INFO.opacity <= 0 then
                MGSA_CHRONO.kill(MESSAGEBOX_INFO.timer)
                MESSAGEBOX_INFO.timer = nil
                render = false
                return
            end
            MESSAGEBOX_INFO.opacity = MESSAGEBOX_INFO.opacity - math.floor(MESSAGEBOX_INFO.max_opacity / MESSAGEBOX_INFO.max_y_offset) * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
            MESSAGEBOX_INFO.pos.y = MESSAGEBOX_INFO.pos.y + MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        end, true
    )
end

local function getText(op)
    if MGSA_DISPLAYTEXT_CACHE[op] ~= nil then
        return MGSA_DISPLAYTEXT_CACHE[op]
    end
    local text = MGSARender.parseComplexText(originalText, BIJELA, op)
    MGSA_DISPLAYTEXT_CACHE[op] = text
    return text
end

local function __open(title, text)
    if active then
        __close()
    end
    active = true
    render = true
    MGSA_DISPLAYTEXT_CACHE = {}
    originalText = text
    messageBoxText = getText(0)
    MESSAGEBOX_RENDER_INF.longest = 0
    for i, p in pairs(messageBoxText) do
        local len = MGSARender.getComplexLabelLength(MGSA_FONT_SMALL, p)
        if len > MESSAGEBOX_RENDER_INF.longest then
            MESSAGEBOX_RENDER_INF.longest = len
        end
    end
    WIDTH = 60 + MESSAGEBOX_RENDER_INF.longest
    messageBoxTitle = title
    MGSA_API.setPlayerControllable(false)

    if MESSAGEBOX_INFO.timer ~= nil then
        MGSA_CHRONO.kill(MESSAGEBOX_INFO.timer)
        MESSAGEBOX_INFO.timer = nil
    end

    if ANIMATION_ID ~= nil then
        MGSARender.killShiningAnimation(ANIMATION_ID)
        ANIMATION_ID = nil
    end

    if SHININGANIMATION_HOST_TASK_ID ~= nil then
        MGSA_CHRONO.kill(SHININGANIMATION_HOST_TASK_ID)
        SHININGANIMATION_HOST_TASK_ID = nil
    end

    MESSAGEBOX_INFO.opacity = 0
    MESSAGEBOX_INFO.pos.y = MESSAGEBOX_INFO.max_y_offset
    MESSAGEBOX_INFO.delay = MGSA_LOCAL_PLAYER_DATA.rendering.delay

    MESSAGEBOX_INFO.timer = MGSA_CHRONO.task(
        MESSAGEBOX_INFO.delay, function (id)
            if MESSAGEBOX_INFO.opacity >= 100 or MESSAGEBOX_INFO.pos.y <= 0 then
                MESSAGEBOX_INFO.opacity = MESSAGEBOX_INFO.max_opacity
                MESSAGEBOX_INFO.pos.y = 0
                MGSA_CHRONO.kill(MESSAGEBOX_INFO.timer)
                MESSAGEBOX_INFO.timer = nil
                SHININGANIMATION_HOST_TASK_ID = MGSA_CHRONO.task(
                    0.5, function (id)
                        ANIMATION_ID = MGSARender.renderShiningAnimation(
                            POS.x + MESSAGEBOX_RENDER_INF.border_thickness,
                            POS.y + MESSAGEBOX_RENDER_INF.border_thickness,
                            WIDTH - MESSAGEBOX_RENDER_INF.border_thickness * 2,
                            HEIGHT - MESSAGEBOX_RENDER_INF.border_thickness * 2
                        )
                    end, false
                )
                return
            end
            MESSAGEBOX_INFO.opacity = MESSAGEBOX_INFO.opacity + math.floor(MESSAGEBOX_INFO.max_opacity / MESSAGEBOX_INFO.max_y_offset) * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
            MESSAGEBOX_INFO.pos.y = MESSAGEBOX_INFO.pos.y - MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        end, true
    )
end

local function __loop()
    if not render then return end
    if wasKeyPressed(MGSA_KEY_SPACE) then
        selectSound()
        __close()
        return
    end

    if MGSA_API.isSampDialogOnScreen() then
        __close()--if somewhy somehow dialog opens while the console is open then close the console
        return
    end
end

local function __isMessageBoxOpen() return MGSA_MESSAGEBOX_OPEN end

local function __render()
    MGSA_MESSAGEBOX_OPEN = render and active
    --if MGSA_COMMANDCONSOLE_RENDERED then return end
    --if MGSA_API.gtasaIsGameMinimized() then return end
    if not render then return end

    local tt = getText(MESSAGEBOX_INFO.opacity)
    HEIGHT = (#tt * MESSAGEBOX_RENDER_INF.font_height) + 65

    local x = math.floor((MGSA_LOCAL_PLAYER_DATA.rendering.screen_width - WIDTH) * 0.5) - MESSAGEBOX_INFO.pos.x
    local y = math.floor((MGSA_LOCAL_PLAYER_DATA.rendering.screen_height - HEIGHT) * 0.5) - MESSAGEBOX_INFO.pos.y
    POS.x = x
    POS.y = y
    renderDrawBox(--glavni box
        x, y,
        WIDTH, HEIGHT,
        MGSARender.setColorOpacity(COLORS.background, MESSAGEBOX_INFO.opacity - 25)
    )

    renderDrawBoxWithBorder(--box za naslov
        x, y,
        WIDTH, 26,
        MGSARender.setColorOpacity(COLORS.header, MESSAGEBOX_INFO.opacity),
        MESSAGEBOX_RENDER_INF.border_thickness,
        MGSARender.setColorOpacity(MGSA_STICKMAN_COLOR, MESSAGEBOX_INFO.opacity)
    )
    renderFontDrawText(--naslov
        MGSA_FONT_BOLD,
        MGSA_PROJECT_NAME,
        x + 12, y + 3,
        MGSARender.setColorOpacity(COLORS.title, MESSAGEBOX_INFO.opacity)
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, x + WIDTH - 10, y + 3,
        {
            {
                text = messageBoxTitle,
                color = MGSARender.setColorOpacity(DARK_TURQOISE, MESSAGEBOX_INFO.opacity)
            }
        },
        MGSA_RENDER_ALIGNMENT_RIGHT
    )
    for i, line in pairs(tt) do
        MGSARender.renderComplexLabel(
            MGSA_FONT_SMALL, x + 18, y + 25 + (i * MESSAGEBOX_RENDER_INF.font_height),
            line,
            MGSA_RENDER_ALIGNMENT_LEFT
        )
    end
    MGSARender.renderComplexLabel(
        MGSA_FONT_SMALL, x + WIDTH - 10, y + HEIGHT - 20,
        {
            {
                text = "Pritisnite `SPACE` da zatvorite prozor.",
                color = MGSARender.setColorOpacity(COLORS.title, MESSAGEBOX_INFO.opacity)
            }
        },
        MGSA_RENDER_ALIGNMENT_RIGHT
    )
end

return {
    render = __render,
    isMessageBoxOpen = __isMessageBoxOpen,
    isOpen = __isOpen,
    loop = __loop,
    open = __open,
    close = __close,
    load = __load,
}
