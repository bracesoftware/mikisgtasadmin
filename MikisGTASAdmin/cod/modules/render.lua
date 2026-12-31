-- Osnovne boje (ARGB format - 100% neprozirno)
BIJELA        = 0xFFFFFFFF
CRNA          = 0xFF000000
CRVENA        = 0xFFFF0000
ZELENA        = 0xFF00FF00
PLAVA         = 0xFF0000FF
ZUTA          = 0xFFFFFF00
CIJAN         = 0xFF00FFFF
MAGENTA       = 0xFFFF00FF
YELLOW = ZUTA
GREEN = ZELENA

BLUE_LOL = 0xff2596be
BLUE_AS_SEA = 0xff08679f
CLOUDY_BLUE_OLD = 0xffd4fffe
CLOUDY_BLUE = 0xff93f5f0
-- Nijanse sive
SVIJETLO_SIVA = 0xFFD3D3D3
SIVA          = 0xFF808080
TAMNO_SIVA    = 0xFFA9A9A9
UGLJEN_SIVA   = 0xFF36454F
BEAUTIFUL_PURPLE = 0xff9F2B68
WINDOW_BACKGROUND_COL = 0xF014141C
WINDOW_TEXT_COL = 0xFFAAAAAA
WINDOW_BACKGROUND_COL_DARKER = 0xff0a0a0d
EGGPLANT_PURPLE = 0xff483248
NICE_PURPLE = 0xff4C02F2

-- Nijanse crvene i narandžaste
TAMNO_CRVENA  = 0xFF8B0000
GRIMIZNA      = 0xFFDC143C
KORALJNA      = 0xFFFF7F50
NARANDZASTA   = 0xFFFFA500
VENA = 0xff260A04
ZLATNA        = 0xFFFFD700
ORANGE = NARANDZASTA
GOLD = ZLATNA

-- Nijanse zelene
LIMETA        = 0xFF32CD32
TAMNO_ZELENA  = 0xFF006400
MASLINASTA    = 0xFF808000
TIRKIZNA      = 0xFF40E0D0
DARK_GREEN = TAMNO_ZELENA
STRONG_LIME = 0xffccff00
CVEKLA_BAJO = 0xff6b0639
-- Nijanse plave i ljubičaste
NEBESKO_PLAVA = 0xFF87CEEB
KRALJEVSKA    = 0xFF4169E1
TAMNO_PLAVA   = 0xFF00008B
LJUBICASTA    = 0xFF800080
INDIGO        = 0xFF4B0082
ROZA          = 0xFFFFC0CB

-- Zemljani tonovi
SMEDJA        = 0xFFA52A2A
COKOLADNA     = 0xFFD2691E
BEZ           = 0xFFF5F5DC

-- Posebne (Prozirnost)
POTPUNO_PROZIRNA = 0x00000000
POLUPROZIRNA_CRNA = 0x80000000

DUH_PLAVA = 0xFFD8EEF0
LIGHT_GRAY = 0xffbabfbf

TURQOISE = 0xff1d8fa1
BRIGHT_TURQOISE = 0xff97d4de
BLACK_TURQOISE = 0xff011214
DARK_TURQOISE = 0xff115f6b

MGSA_SPECIAL_COLORS = {
    CHAR_DEATH = 0xff768fb8,
    VEHICLE_EXIT = 0xff00c3ff
}

MGSA_API.registerFontFile(MGSA_RESOURCE_PATH("font.ttf"))
local FONT_NAME = "Arial"
local font_flag = {
    NONE = 0,
    BOLD = 1,
    ITALICS = 2,
    BORDER = 4,
    SHADOW = 8
}

local function __getFontFlags()
    return font_flag
end

MGSA_FONT = renderCreateFont(FONT_NAME, 10, font_flag.BORDER)
MGSA_FONT_BOLD = renderCreateFont(FONT_NAME, 10, font_flag.BORDER + font_flag.BOLD)
MGSA_FONT_SMALL = renderCreateFont(FONT_NAME, 8, font_flag.BORDER)

MGSA_FONTS_FAILED = (not MGSA_FONT) or (not MGSA_FONT_BOLD) or (not MGSA_FONT_SMALL)

local function __setColorOpacity(color, intensity)
    if intensity < 0 then intensity = 0 end
    if intensity > 100 then intensity = 100 end
    intensity = math.max(0, math.min(100, intensity))
    local alpha = math.floor((intensity / 100) * 255)
    return (alpha * 0x1000000) + (color % 0x1000000)
end

local function __getRenderCoefficient(fps)
    if fps <= 0 then return 1 end
    local res = 167 / fps
    if res <= 0 then return 1 end
    return res
end

---------------------------------
local band = MGSA_BIT.band
local lshift = MGSA_BIT.lshift
local function __drawBitmap(bitmap, x, y, color, boxSize)
    boxSize = boxSize or 1

    for row = 1, #bitmap do
        local bits = bitmap[row]
        local col = 0

        while col < 8 do
            if band(bits, lshift(1, 7 - col)) == 0 then
                col = col + 1
            else
                local start = col

                repeat
                    col = col + 1
                until col >= 8 or band(bits, lshift(1, 7 - col)) == 0

                renderDrawBox(
                    x + start * boxSize,
                    y + (row - 1) * boxSize,
                    (col - start) * boxSize,
                    boxSize,
                    color
                )
            end
        end
    end
end

local function __drawBitmapCentered(bm, x,y,col,size)
    x = x - 4 * size
    y = y - (#bm * 0.5) * size
    __drawBitmap(bm,x,y,col,size)
end

local function __drawCircleWithThickness(x, y, radius, color, segments, thickness)
    segments = segments or 48

    for i = 0, segments - 1 do
        local a1 = (i / segments) * math.pi * 2
        local a2 = ((i + 1) / segments) * math.pi * 2
        local x1 = x + math.cos(a1) * radius
        local y1 = y + math.sin(a1) * radius
        local x2 = x + math.cos(a2) * radius
        local y2 = y + math.sin(a2) * radius
        renderDrawLine(x1, y1, x2, y2, thickness, color)
    end
end

local function __drawCircle(x,y,r,c,s)
    __drawCircleWithThickness(x,y,r,c,s,1.5)
end

local function __drawCirclePartWithThickness(x, y, radius, color, segments, thickness, max_angle, angle)
    segments = segments or 48
    local maxa = math.rad(max_angle)
    local angular_offset = math.rad(angle)
    for i = 0, segments - 1 do
        local a1 = (i / segments) * math.pi * 2
        local a2 = ((i + 1) / segments) * math.pi * 2
        if a1 >= maxa then return end
        if a2 > maxa then a2 = maxa end
        local x1 = x + math.cos(a1 + angular_offset) * radius
        local y1 = y + math.sin(a1 + angular_offset) * radius
        local x2 = x + math.cos(a2 + angular_offset) * radius
        local y2 = y + math.sin(a2 + angular_offset) * radius
        renderDrawLine(x1, y1, x2, y2, thickness, color)
    end
end
-----------------------

MGSA_RENDER_ALIGNMENT_LEFT = 0
MGSA_RENDER_ALIGNMENT_CENTER = 1
MGSA_RENDER_ALIGNMENT_RIGHT = 2

local function __renderCenteredText(font, text, x, y, color)
    local width = renderGetFontDrawTextLength(font, text)
    renderFontDrawText(
        font,
        text,
        x - width * 0.5,
        y,
        color
    )
end

local function __renderBar(font, value, maxValue, cx, cy, width, height, fillColor, backgroundColor, textColor,extraText)
    local ratio = math.min(math.max(value / maxValue, 0), 1)
    local startX = cx - (width * 0.5) 
    local startY = cy - (height * 0.5)
    local borderOffset = 1.6

    renderDrawBox(
        startX - borderOffset,
        startY - borderOffset,
        width + 2 * borderOffset,
        height + 2 * borderOffset,
        CRNA
    )
    renderDrawBox(startX, startY, width, height, backgroundColor)

    local fillWidth = width * ratio
    if fillWidth > 0 then
        renderDrawBox(startX, startY, fillWidth, height, fillColor)
    end

    local percentText = string.format("%.0f"..extraText, ratio * 100)
    local fontHeight = renderGetFontDrawHeight(font)
    __renderCenteredText(font, percentText, cx, cy - (fontHeight * 0.5), textColor)
end

local MGSA_BAR_HEIGHT_MULTIPLIER = 0.5
local MGSA_BAR_WIDTH_MULTIPLIER = 6

local function __renderHealthBar(font, hp, x, y)
    local h = renderGetFontDrawHeight(font)

    __renderBar(
        font, hp, 100.0,
        x, y + (h * 0.5), h * MGSA_BAR_WIDTH_MULTIPLIER, h * MGSA_BAR_HEIGHT_MULTIPLIER,
        TAMNO_CRVENA, VENA, BIJELA,""
    )
end

local function __renderArmorBar(font, armor, x, y)
    local h = renderGetFontDrawHeight(font)

    __renderBar(
        font, armor, 100.0,
        x, y + (h * 0.5), h * MGSA_BAR_WIDTH_MULTIPLIER, h * MGSA_BAR_HEIGHT_MULTIPLIER,
        BIJELA, SIVA, SVIJETLO_SIVA,""
    )
end

local function __renderVehicleHealthBar(font, hp, x, y)
    local h = renderGetFontDrawHeight(font)

    __renderBar(
        font, hp, 1000.0,
        x, y + (h * 0.5), h * MGSA_BAR_WIDTH_MULTIPLIER, h * MGSA_BAR_HEIGHT_MULTIPLIER,
        BEAUTIFUL_PURPLE, EGGPLANT_PURPLE, BIJELA,""
    )
end

function MGSA_GET_PING_COLOR(ping)
    if ping < 40 then return CLOUDY_BLUE
    elseif ping < 70 then return GREEN
    elseif ping < 140 then return YELLOW
    elseif ping < 200 then return ORANGE
    else return CRVENA
    end
end

-------------------------------------
local __PADDINGTEST__ = MGSA_TAB..MGSA_TAB..MGSA_TAB..MGSA_TAB..MGSA_TAB..MGSA_TAB..MGSA_TAB
local CACHED_FONT_PADDINGS = {}
local function getFontPadding(font)
    if CACHED_FONT_PADDINGS[font] == nil then
        CACHED_FONT_PADDINGS[font] = renderGetFontDrawTextLength(font, __PADDINGTEST__)
    end
    return CACHED_FONT_PADDINGS[font]
end
local function __renderComplexLabel(font, x, y, parts, alignment)
    local padding = getFontPadding(font)
    local totalWidth = 0

    for _, part in ipairs(parts) do
        if (
            part.abar ~= nil or
            part.hbar ~= nil or
            part.vbar ~= nil
        ) then
            totalWidth = totalWidth + padding
        else
            totalWidth = totalWidth + renderGetFontDrawTextLength(font, part.text)
        end
    end

    local currentX = 0
    if alignment == MGSA_RENDER_ALIGNMENT_CENTER then
        currentX = x - (totalWidth * 0.5)
    elseif alignment == MGSA_RENDER_ALIGNMENT_LEFT then
        currentX = x
    elseif alignment == MGSA_RENDER_ALIGNMENT_RIGHT then
        currentX = x - totalWidth
    end

    for _, part in ipairs(parts) do
        if part.hbar ~= nil then
            __renderHealthBar(font, tonumber(part.hbar) or 0, currentX + (padding * 0.5), y)
            currentX = currentX + padding
        elseif part.abar ~= nil then
            __renderArmorBar(font, tonumber(part.abar) or 0, currentX + (padding * 0.5), y)
            currentX = currentX + padding
        elseif part.vbar ~= nil then
            __renderVehicleHealthBar(font, tonumber(part.vbar) or 0, currentX + (padding * 0.5), y)
            currentX = currentX + padding
        else
            renderFontDrawText(font, part.text, currentX, y, part.color)
            currentX = currentX + renderGetFontDrawTextLength(font, part.text)
        end
    end
end
local function __getComplexLabelLength(font, parts)
    local padding = getFontPadding(font)
    local total = 0
    for _, part in ipairs(parts) do
        if (
            part.abar ~= nil or
            part.hbar ~= nil or
            part.vbar ~= nil
        ) then
            total = total + padding
        else
            total = total + renderGetFontDrawTextLength(font, part.text)
        end
    end
    return total
end
local function hexToArgb(hex, defaultAlpha)
    local alpha = defaultAlpha or 0xFF
    if #hex == 8 then
        alpha = tonumber(hex:sub(1, 2), 16)
        hex = hex:sub(3, 8)
    end
    local rgb = tonumber(hex, 16)
    if not rgb then return nil end
    return (alpha * 0x1000000) + rgb
end

local function __parseComplexText(rawText, defaultColor, opacity)
    defaultColor = defaultColor or 0xFFFFFFFF
    rawText = tostring(rawText or ""):gsub("\r\n", "\n")
    local lines = {}
    local currentLine = {}
    local currentColor = defaultColor
    local function pushSegment(text, color)
        if text ~= "" then
            table.insert(currentLine, { text = text, color = __setColorOpacity(color, opacity) })
        end
    end
    local function flushLine()
        if #currentLine == 0 then
            table.insert(currentLine, { text = "", color = __setColorOpacity(currentColor, opacity) })
        end
        table.insert(lines, currentLine)
        currentLine = {}
    end
    local i = 1
    local len = #rawText
    while i <= len do
        local nlPos = rawText:find("\n", i, true)
        local tagStart, tagEnd, hexTag = rawText:find("{(%x%x%x%x%x%x)}", i)
        if not tagStart then
            tagStart, tagEnd, hexTag = rawText:find("{(%x%x%x%x%x%x%x%x)}", i)
        end
        if nlPos and (not tagStart or nlPos < tagStart) then
            pushSegment(rawText:sub(i, nlPos - 1), currentColor)
            flushLine()
            i = nlPos + 1
        elseif tagStart then
            if tagStart > i then
                pushSegment(rawText:sub(i, tagStart - 1), currentColor)
            end
            local parsedColor = hexToArgb(hexTag)
            if parsedColor then
                currentColor = parsedColor
            else
                pushSegment(rawText:sub(tagStart, tagEnd), currentColor)
            end
            i = tagEnd + 1
        else
            pushSegment(rawText:sub(i), currentColor)
            break
        end
    end

    flushLine()
    return lines
end


local function __load()
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.RENDER)
end

-------------------------------------- funny
local RENDER_ELEMENTS_GENINF = {
    border_thickness = 1.5
}
local LOADING_SCREEN_INFO = {
    x = 0, y = 0,
    opacity = 0,
    timer = nil,
    pos = {
        x = 0, y = 0
    },
    max_opacity = 100,
    delay = 0.0000001,
    max_y_offset = 34,
    render = false,
    angle = 0,
    dim = {
        height = 100,
        width = 350
    },
    timer2 = nil,
    arc = {
        avglen = 160,
        mode = 1,
        max_offset = 100,
        len = 0
    }, anim = nil,
    fading_out = false
}

local LOADING_BAR_INFO = {
    x = 0, y = 0,
    opacity = 0,
    timer = nil,
    timer2 = nil,
    pos = {
        x = 0, y = 0
    },
    max_opacity = 100,
    delay = 0.0000001,
    max_y_offset = 34,
    render = false,
    dim = {
        height = 100,
        width = 350
    },
    bar_info = {
        avglen = 120,
        mode = 1,
        max_offset = 80,
        len = 0,
        start_x = 0,
        temp = 300
    }, anim = nil,
    fading_out = false
}

local FADE_ANIMATION_INFO = {
    active = false,
    opacity = 0,
    mode = 0
}
---------------------------------------------------------------
local MGSA_SHINING_ANIMATIONS = {}
local MGSA_SHINING_ANIM_ANGLE = 78
local MGSA_SHINING_ANIM_TAN = math.tan(math.rad(MGSA_SHINING_ANIM_ANGLE))
local ANIM_ID = 1

local function __clipLineToBox(x1, y1, x2, y2, bx, by, bw, bh)
    local dx = x2 - x1
    local dy = y2 - y1
    local t0, t1 = 0.0, 1.0

    local minX, maxX = bx, bx + bw
    local minY, maxY = by, by + bh

    local p = { -dx, dx, -dy, dy }
    local q = { x1 - minX, maxX - x1, y1 - minY, maxY - y1 }

    for i = 1, 4 do
        if p[i] == 0 then
            if q[i] < 0 then
                return nil
            end
        else
            local r = q[i] / p[i]
            if p[i] < 0 then
                if r > t1 then return nil end
                if r > t0 then t0 = r end
            else
                if r < t0 then return nil end
                if r < t1 then t1 = r end
            end
        end
    end

    if t0 > t1 then return nil end

    return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end


local function __renderShiningAnimationComplex(x, y, w, h, lc, ss, v)
    if w <= 0 or h <= 0 or lc <= 0 or ss <= 0 or v <= 0 then
        return nil
    end
    local dySpan = h
    local dxSpan = dySpan / MGSA_SHINING_ANIM_TAN
    local totalTravel = w + math.abs(dxSpan) + (lc * ss) + 20

    local id = ANIM_ID
    ANIM_ID = ANIM_ID + 1
    MGSA_SHINING_ANIMATIONS[id] = {
        x = x,
        y = y,
        w = w,
        h = h,
        dxSpan = dxSpan,
        dySpan = dySpan,
        offset = -(lc * ss),
        maxOffset = totalTravel,
        speed = v,
        lc = lc,
        spacing = ss
    }
    return id
end

local function __renderShiningAnimation(x, y, w, h)
    return __renderShiningAnimationComplex(x,y,w,h, 8, 18, 3.5)
end

local function __killShiningAnimation(id)
    if id == nil then return end
    local anim = MGSA_SHINING_ANIMATIONS[id]
    if anim ~= nil then
        anim.killop = 100
    end
end


local function __renderDrawLinePoints(point1, point2, thickness, col)
    renderDrawLine(
        point1.x, point1.y,
        point2.x, point2.y,
        thickness, col
    )
end
-----------------------------------------------------------------
local function FADE_OUT_(handle)
    if handle.timer ~= nil then
        MGSA_CHRONO.kill(handle.timer)
        handle.timer = nil
    end

    if handle.timer2 ~= nil then
        MGSA_CHRONO.kill(handle.timer2)
        handle.timer2 = nil
    end

    if handle.anim ~= nil then
        __killShiningAnimation(handle.anim)
        handle.anim = nil
    end

    handle.fading_out = true

    handle.timer = MGSA_CHRONO.task(
        handle.delay, function (id)
            if handle.opacity <= 0 then
                MGSA_CHRONO.kill(handle.timer)
                handle.timer = nil
                handle.render = false
                handle.fading_out = false
                return
            end
            handle.opacity = handle.opacity - math.floor(handle.max_opacity / handle.max_y_offset) * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
            handle.pos.y = handle.pos.y + 1 * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        end, true
    )
end


--Duration is in secondz
local function FADE_IN_(duration, handle)
    if handle.timer ~= nil then
        MGSA_CHRONO.kill(handle.timer)
        handle.timer = nil
    end
    if handle.timer2 ~= nil then
        MGSA_CHRONO.kill(handle.timer2)
        handle.timer2 = nil
    end
    handle.timer2 = MGSA_CHRONO.task(
        duration, function (id)
            FADE_OUT_(handle)
        end,false
    )
    if not handle.render or handle.fading_out then
        handle.opacity = 0
        handle.fading_out = false
        handle.pos.y = handle.max_y_offset
        handle.render = true
        handle.delay = MGSA_LOCAL_PLAYER_DATA.rendering.delay

        if handle.anim ~= nil then
            __killShiningAnimation(handle.anim)
            handle.anim = nil
        end

        handle.timer = MGSA_CHRONO.task(
            handle.delay, function (id)
                if handle.opacity >= 100 or handle.pos.y <= 0 then
                    handle.opacity = handle.max_opacity
                    handle.pos.y = 0
                    MGSA_CHRONO.kill(handle.timer)
                    handle.timer = nil
                    handle.anim = __renderShiningAnimation(
                        handle.x + RENDER_ELEMENTS_GENINF.border_thickness,
                        handle.y + RENDER_ELEMENTS_GENINF.border_thickness,
                        handle.dim.width - RENDER_ELEMENTS_GENINF.border_thickness * 2,
                        handle.dim.height - RENDER_ELEMENTS_GENINF.border_thickness * 2
                    )
                    return
                end
                handle.opacity = handle.opacity + math.floor(handle.max_opacity / handle.max_y_offset) * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
                handle.pos.y = handle.pos.y - MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
            end, true
        )
    end
end

local function __loading(time)
    FADE_IN_(time, LOADING_SCREEN_INFO)
end

local function __loadingbar(time)
    FADE_IN_(time, LOADING_BAR_INFO)
end

------------------------------------------------------------loop
local function __loop()
    if MGSA_API.gtasaIsGameMinimized() then return end
    --oscillating loading bar
    if LOADING_BAR_INFO.render then
        local x = math.floor((MGSA_LOCAL_PLAYER_DATA.rendering.screen_width - LOADING_BAR_INFO.dim.width) * 0.5) + LOADING_BAR_INFO.pos.x
        local y = math.floor((MGSA_LOCAL_PLAYER_DATA.rendering.screen_height - LOADING_BAR_INFO.dim.height) * 0.5) + LOADING_BAR_INFO.pos.y
        LOADING_BAR_INFO.x = x
        LOADING_BAR_INFO.y = y
        renderDrawBoxWithBorder(
            x, y,
            LOADING_BAR_INFO.dim.width, LOADING_BAR_INFO.dim.height,
            __setColorOpacity(WINDOW_BACKGROUND_COL, LOADING_BAR_INFO.opacity - 25),
            RENDER_ELEMENTS_GENINF.border_thickness,
            __setColorOpacity(MGSA_STICKMAN_COLOR, LOADING_BAR_INFO.opacity - 10)
        )

        local cx = MGSA_LOCAL_PLAYER_DATA.rendering.screen_width * 0.5 + LOADING_BAR_INFO.pos.x
        local cy = MGSA_LOCAL_PLAYER_DATA.rendering.screen_height * 0.5 + LOADING_BAR_INFO.pos.y

        __renderCenteredText(
            MGSA_FONT,
            "Ucitavanje, molimo pricekajte...",
            cx,cy - 25,__setColorOpacity(WINDOW_TEXT_COL, LOADING_BAR_INFO.opacity)
        )

        __renderCenteredText(
            MGSA_FONT,
            "Nemojte gasiti program!",cx,cy - 11,
            __setColorOpacity(WINDOW_TEXT_COL, LOADING_BAR_INFO.opacity)
        )

        local bcy = cy + 18
        local start_x = cx - LOADING_BAR_INFO.bar_info.temp * 0.5
        local stop_x = cx + LOADING_BAR_INFO.bar_info.temp * 0.5
        renderDrawLine(
            start_x, bcy,
            stop_x, bcy,
            3, __setColorOpacity(WINDOW_BACKGROUND_COL_DARKER, LOADING_BAR_INFO.opacity)
        )

        if (
            LOADING_BAR_INFO.bar_info.start_x < start_x or
            LOADING_BAR_INFO.bar_info.start_x > stop_x
        ) then
            LOADING_BAR_INFO.bar_info.start_x = start_x
        end

        local stop_x2 = LOADING_BAR_INFO.bar_info.start_x + LOADING_BAR_INFO.bar_info.len
        local remaining = 0
        if stop_x2 > stop_x then
            remaining = stop_x2 - stop_x
            stop_x2 = stop_x
        end

        renderDrawLine(
            LOADING_BAR_INFO.bar_info.start_x, bcy,
            stop_x2, bcy, 3,
            __setColorOpacity(MGSA_STICKMAN_COLOR, LOADING_BAR_INFO.opacity)
        )
        if remaining > 0 then
            renderDrawLine(
                start_x, bcy,
                start_x + remaining, bcy, 3,
                __setColorOpacity(MGSA_STICKMAN_COLOR, LOADING_BAR_INFO.opacity)
            )
        end
    end
    --rotating circle segment
    if LOADING_SCREEN_INFO.render then
        local x = math.floor((MGSA_LOCAL_PLAYER_DATA.rendering.screen_width - LOADING_SCREEN_INFO.dim.width) * 0.5) + LOADING_SCREEN_INFO.pos.x
        local y = math.floor((MGSA_LOCAL_PLAYER_DATA.rendering.screen_height - LOADING_SCREEN_INFO.dim.height) * 0.5) + LOADING_SCREEN_INFO.pos.y
        LOADING_SCREEN_INFO.x = x
        LOADING_SCREEN_INFO.y = y
        renderDrawBoxWithBorder(
            x, y,
            LOADING_SCREEN_INFO.dim.width, LOADING_SCREEN_INFO.dim.height,
            __setColorOpacity(WINDOW_BACKGROUND_COL, LOADING_SCREEN_INFO.opacity - 25),
            RENDER_ELEMENTS_GENINF.border_thickness,
            __setColorOpacity(MGSA_STICKMAN_COLOR, LOADING_SCREEN_INFO.opacity - 10)
        )

        local cx = MGSA_LOCAL_PLAYER_DATA.rendering.screen_width * 0.5 + LOADING_SCREEN_INFO.pos.x
        local cy = MGSA_LOCAL_PLAYER_DATA.rendering.screen_height * 0.5 + LOADING_SCREEN_INFO.pos.y

        __renderCenteredText(
            MGSA_FONT,
            "Ucitavanje, molimo pricekajte...",
            cx,cy + 16,__setColorOpacity(WINDOW_TEXT_COL, LOADING_SCREEN_INFO.opacity)
        )

        __drawCirclePartWithThickness(
            cx,cy - 16,20, __setColorOpacity(MGSA_STICKMAN_COLOR, LOADING_SCREEN_INFO.opacity),
            32,4.0,LOADING_SCREEN_INFO.arc.len,LOADING_SCREEN_INFO.angle
        )
    end
    --MAIN
    MGSA_LOADING_SCREEN_LOOP()
    --fade animation
    if FADE_ANIMATION_INFO.active then
        renderDrawBox(
            0,
            0,
            MGSA_LOCAL_PLAYER_DATA.rendering.screen_width,
            MGSA_LOCAL_PLAYER_DATA.rendering.screen_height,
            __setColorOpacity(CRNA, FADE_ANIMATION_INFO.opacity)
        )
    end
    --shining anim
    for id, anim in pairs(MGSA_SHINING_ANIMATIONS) do
        local baseint = 85
        if anim.killop ~= nil then
            baseint = math.max(0, math.min(85, anim.killop))
        end

        for k = 0, anim.lc - 1 do
            local off = anim.offset - (k * anim.spacing)
            local x1 = anim.x + off
            local y1 = anim.y
            local x2 = x1 - anim.dxSpan
            local y2 = anim.y + anim.dySpan
            local cx1, cy1, cx2, cy2 = __clipLineToBox(
                x1, y1, x2, y2,
                anim.x, anim.y, anim.w, anim.h
            )
            if cx1 ~= nil then
                local int = baseint - (k * 18)
                if int < 0 then
                    int = 0
                end
                renderDrawLine(
                    cx1, cy1,
                    cx2, cy2,
                    2.0,
                    __setColorOpacity(SVIJETLO_SIVA, int)
                )
            end
        end
    end
end

local function __math()
    MGSA_RENDERING_LOGIC_CPS = MGSA_RENDERING_LOGIC_CPS + 1
    --loading screen
    if MGSA_LOADING_SCREEN_IFNO.render then
        MGSA_LOADING_SCREEN_IFNO.x_offset = MGSA_LOADING_SCREEN_IFNO.x_offset + 0.0001 * MGSA_LOCAL_PLAYER_DATA.rendering.screen_width
    end
    --shining anim
    for id, anim in pairs(MGSA_SHINING_ANIMATIONS) do
        if anim ~= nil then
            anim.offset = anim.offset + (anim.speed * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor)
            if anim.killop ~= nil then
                anim.killop = anim.killop - (8 * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor)
                if anim.killop <= 0 then
                    MGSA_SHINING_ANIMATIONS[id] = nil
                end
            elseif anim.offset > anim.maxOffset then
                MGSA_SHINING_ANIMATIONS[id] = nil
            end
        end
    end
    --line
    if LOADING_BAR_INFO.render then
        if LOADING_BAR_INFO.bar_info.len < LOADING_BAR_INFO.bar_info.avglen - LOADING_BAR_INFO.bar_info.max_offset then
            LOADING_BAR_INFO.bar_info.len = LOADING_BAR_INFO.bar_info.avglen - LOADING_BAR_INFO.bar_info.max_offset
        end
        if LOADING_BAR_INFO.bar_info.len > LOADING_BAR_INFO.bar_info.avglen + LOADING_BAR_INFO.bar_info.max_offset then
            LOADING_BAR_INFO.bar_info.len = LOADING_BAR_INFO.bar_info.avglen + LOADING_BAR_INFO.bar_info.max_offset
        end
        if LOADING_BAR_INFO.bar_info.mode == 0 then
            LOADING_BAR_INFO.bar_info.len = LOADING_BAR_INFO.bar_info.len - MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        else
            LOADING_BAR_INFO.bar_info.len = LOADING_BAR_INFO.bar_info.len + MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        end

        if LOADING_BAR_INFO.bar_info.len >= LOADING_BAR_INFO.bar_info.avglen + LOADING_BAR_INFO.bar_info.max_offset then
            LOADING_BAR_INFO.bar_info.mode = 0
        elseif LOADING_BAR_INFO.bar_info.len <= LOADING_BAR_INFO.bar_info.avglen - LOADING_BAR_INFO.bar_info.max_offset then
            LOADING_BAR_INFO.bar_info.mode = 1
        end

        LOADING_BAR_INFO.bar_info.start_x = LOADING_BAR_INFO.bar_info.start_x + 4 * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
    end
    --rotating circle
    if LOADING_SCREEN_INFO.render then
        LOADING_SCREEN_INFO.angle = LOADING_SCREEN_INFO.angle + 5 * MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        if LOADING_SCREEN_INFO.angle > 360 then
            LOADING_SCREEN_INFO.angle = 360 - LOADING_SCREEN_INFO.angle
        end

        if LOADING_SCREEN_INFO.arc.len < LOADING_SCREEN_INFO.arc.avglen - LOADING_SCREEN_INFO.arc.max_offset then
            LOADING_SCREEN_INFO.arc.len = LOADING_SCREEN_INFO.arc.avglen - LOADING_SCREEN_INFO.arc.max_offset
        end

        if LOADING_SCREEN_INFO.arc.len > LOADING_SCREEN_INFO.arc.avglen + LOADING_SCREEN_INFO.arc.max_offset then
            LOADING_SCREEN_INFO.arc.len = LOADING_SCREEN_INFO.arc.avglen + LOADING_SCREEN_INFO.arc.max_offset
        end

        if LOADING_SCREEN_INFO.arc.mode == 0 then
            LOADING_SCREEN_INFO.arc.len = LOADING_SCREEN_INFO.arc.len - MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        else
            LOADING_SCREEN_INFO.arc.len = LOADING_SCREEN_INFO.arc.len + MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
        end

        if LOADING_SCREEN_INFO.arc.len >= LOADING_SCREEN_INFO.arc.avglen + LOADING_SCREEN_INFO.arc.max_offset then
            LOADING_SCREEN_INFO.arc.mode = 0
        elseif LOADING_SCREEN_INFO.arc.len <= LOADING_SCREEN_INFO.arc.avglen - LOADING_SCREEN_INFO.arc.max_offset then
            LOADING_SCREEN_INFO.arc.mode = 1
        end
    end
    --fade animation
    if FADE_ANIMATION_INFO.active then
        if FADE_ANIMATION_INFO.mode == 0 then
            FADE_ANIMATION_INFO.opacity = FADE_ANIMATION_INFO.opacity - 1
            if FADE_ANIMATION_INFO.opacity <= 0 then
                FADE_ANIMATION_INFO.opacity = 0
                FADE_ANIMATION_INFO.active = false
            end
        elseif FADE_ANIMATION_INFO.mode == 1 then
            FADE_ANIMATION_INFO.opacity = FADE_ANIMATION_INFO.opacity + 1
            if FADE_ANIMATION_INFO.opacity >= 100 then
                FADE_ANIMATION_INFO.opacity = 100
                FADE_ANIMATION_INFO.active = false
            end
        end
    end
end

local function __setFadeAnimationOpacity(x)
    FADE_ANIMATION_INFO.opacity = x
end

local function __fadein(xx)
    FADE_ANIMATION_INFO.active = true
    FADE_ANIMATION_INFO.mode = 1
    if xx == nil then FADE_ANIMATION_INFO.opacity = 0 end
end

local function __fadeout(xx)
    FADE_ANIMATION_INFO.active = true
    FADE_ANIMATION_INFO.mode = 0
    if xx == nil then FADE_ANIMATION_INFO.opacity = 100 end
end

MGSA_RENDER_LOOP = MGSA_CHRONO.task(
    MGSA_LOCAL_PLAYER_DATA.rendering.delay, function (id)
        __math()
    end, true
)

return {
    setColorOpacity = __setColorOpacity,
    renderCenteredText = __renderCenteredText,
    drawCirclePartWithThickness = __drawCirclePartWithThickness,
    loop = __loop,
    loadingbar = __loadingbar,
    loading = __loading,
    drawBitmap = __drawBitmap,
    drawBitmapCentered = __drawBitmapCentered,
    drawCircleWithThickness = __drawCircleWithThickness,
    renderBar = __renderBar,
    renderHealthBar = __renderHealthBar,
    renderVehicleHealthBar = __renderVehicleHealthBar,
    renderArmorBar = __renderArmorBar,
    renderComplexLabel = __renderComplexLabel,
    load = __load,
    drawCircle = __drawCircle,
    getRenderCoefficient = __getRenderCoefficient,
    renderShiningAnimation = __renderShiningAnimation,
    killShiningAnimation = __killShiningAnimation,
    fadeIn = __fadein,
    fadeOut = __fadeout,
    setFadeAnimationOpacity = __setFadeAnimationOpacity,
    parseComplexText = __parseComplexText,
    getFontFlags = __getFontFlags,
    getComplexLabelLength = __getComplexLabelLength,
}