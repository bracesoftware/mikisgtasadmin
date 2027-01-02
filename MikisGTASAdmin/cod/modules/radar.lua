
local function __toggle()
    MGSARender.loading(2)
    MGSA_MINIRADAR = not MGSA_MINIRADAR
    MGSA_CONFIG.saveBoolean(MGSA_SYSTEM_MODULES.RADAR.id, MGSA_MINIRADAR)
    MGSAAltChat.send(
        {
            {
                text = "Radar modul ",
                color = SVIJETLO_SIVA
            },
            {
                text = MGSA_MINIRADAR and "omogucen" or "onemogucen",
                color = MGSA_MINIRADAR and ZELENA or CRVENA
            },
            {
                text = ".", color = SVIJETLO_SIVA
            }
        }
    )
end

----------------------------------------------------------

local radar = {
    x = 45,
    y = nil,
    width = 240,
    height = 240,
    range = 250.0,
    dotSize = 8
}

local function getRadarRect()
    local w = radar.width
    local h = radar.height
    local x = MGSA_LOCAL_PLAYER_DATA.rendering.margin
    local y = radar.y or (MGSA_LOCAL_PLAYER_DATA.rendering.screen_height - h - 45)

    if x + w > MGSA_LOCAL_PLAYER_DATA.rendering.screen_width then
        x = math.max(10, MGSA_LOCAL_PLAYER_DATA.rendering.screen_width - w - 10)
    end
    if y + h > MGSA_LOCAL_PLAYER_DATA.rendering.screen_height then
        y = math.max(10, MGSA_LOCAL_PLAYER_DATA.rendering.screen_height - h - 10)
    end

    return x, y, w, h
end

local function worldToRadarRelative(wx, wy, myx, myy, cx, cy, radiusPx)
    local dx = (wx - myx) / radar.range
    local dy = (wy - myy) / radar.range
    local sx = cx + dx * radiusPx
    local sy = cy - dy * radiusPx
    return sx, sy
end

local function worldToRadarRelativeComplex(wx, wy, myx, myy, cx, cy, radiusPx)
    local dx = (wx - myx) / radar.range
    local dy = (wy - myy) / radar.range
    local rr = radiusPx + 15
    local sx = dx * rr
    local sy = -dy * rr

    local distance = math.sqrt(sx * sx + sy * sy)
    local maxRadius = rr - radar.dotSize
    local outside = distance > maxRadius

    if outside and distance > 0 then
        local scale = maxRadius / distance
        sx = sx * scale
        sy = sy * scale
    end

    return cx + sx, cy + sy, outside
end
local function worldToRadarRelativeForPoints(a,b,c,d,e,f,g)
    local x,y,o = worldToRadarRelativeComplex(a,b,c,d,e,f,g)
    return x,y
end

local function drawVisionCone(cx, cy, h, radiusPx, fovDeg, segments, opacity)
    radiusPx = radiusPx or 34
    fovDeg = fovDeg or 65
    segments = segments or 14

    local radCenter = math.rad(h)
    local halfFov = math.rad(fovDeg * 0.5)
    local startAngle = radCenter - halfFov
    local stepAngle = (halfFov * 2) / segments

    local col = MGSARender.setColorOpacity(MGSA_STICKMAN_COLOR,opacity)

    for i = 0, segments - 1 do
        local a1 = startAngle + i * stepAngle
        local a2 = a1 + stepAngle

        local x1 = cx + (-math.sin(a1)) * radiusPx
        local y1 = cy - (math.cos(a1)) * radiusPx

        local x2 = cx + (-math.sin(a2)) * radiusPx
        local y2 = cy - (math.cos(a2)) * radiusPx

        local mx = (x1 + x2) * 0.5
        local my = (y1 + y2) * 0.5
        for s = 2, 10, 2 do
            local t = s / 10
            local px = cx + (mx - cx) * t
            local py = cy + (my - cy) * t
            renderDrawBox(px - 1.5, py - 1.5, 3, 3, col)
        end
    end
end

local function drawPlayerId(id, sx, sy, col)
    if not id or id < 0 then return end
    renderFontDrawText(MGSA_FONT_SMALL, tostring(id), math.floor(sx + 6), math.floor(sy - 6), col)
end

local function __load()
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.RADAR)
end

local function canFitIntoRadar(sx,sy,rx,ry,rw,rh)
    return sx >= rx and sx <= (rx + rw) and sy >= ry and sy <= (ry + rh)
end

MGSA_PICKUP_DATA = {
    MODEL_BITMAPS = MGSA_API.sampGetPickupModelBitmaps(),
    POOL = nil,
    TIMER = nil
}

MGSA_PICKUP_DATA.TIMER = MGSA_CHRONO.task(
    1.0, function (id)
        MGSA_PICKUP_DATA.POOL = MGSA_API.sampGetPickupPool()
    end, true
)

local OPACITY_RANGE = 35
local ICON_OPACITY = 0
local MODE = 0
MGSA_CHRONO.task(0.01, function (id)
    if MODE == 0 then
        ICON_OPACITY = ICON_OPACITY + 1
    else
        ICON_OPACITY = ICON_OPACITY - 1
    end
    if ICON_OPACITY > 100 then
        ICON_OPACITY = 100
        MODE = 1
    elseif ICON_OPACITY < OPACITY_RANGE then
        MODE = 0
        ICON_OPACITY = OPACITY_RANGE
    end
end, true)
local MGSA_LOL = MGSA_TAB..MGSA_TAB..MGSA_TAB..MGSA_TAB

local PLAYER_CACHE = {}
local MAX_PLAYER_ID = 0

MGSA_CHRONO.task(
    0.05, function()
        MAX_PLAYER_ID = MGSA_API.sampGetLargestPlayerId()
        local cache = {}
        for id = 0, MAX_PLAYER_ID do
            if MGSA_API.sampIsPlayerConnected(id) then
                local ok, ped = MGSA_API.sampGetCharHandleBySampPlayerId(id)
                if ok and ped and ped ~= -1 and ped ~= PLAYER_PED and doesCharExist(ped) then
                    local x, y = getCharCoordinates(ped)
                    local okk, color = MGSA_API.sampGetPlayerColor(id)
                    cache[#cache + 1] = {
                        id = id,
                        x = x,
                        y = y,
                        color = okk and color or 0xffffffff
                    }
                end
            end
        end
        PLAYER_CACHE = cache
    end, true
)

local function drawRadar()
    local rx, ry, rw, rh = getRadarRect()
    local cx = rx + rw * 0.5
    local cy = ry + rh * 0.5
    local radiusPx = math.min(rw, rh) * 0.46

    local tx = rx + radar.width + 15
    local ty = ry + 10
    local yoff = 14

    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty,
        {
            {
                text = "Nickname: ",
                color = TURQOISE
            },
            {
                text = string.format("%s", MGSA_LOCAL_PLAYER_DATA.nick),
                color = BRIGHT_TURQOISE
            },
            {
                text = string.format(" (%d)",MGSA_LOCAL_PLAYER_DATA.id),
                color = SVIJETLO_SIVA
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty + yoff,
        {
            {
                text = "Ping: ",
                color = TURQOISE
            },
            {
                text = string.format("%d ms"..MGSA_TAB, MGSA_LOCAL_PLAYER_DATA.ping),
                color = MGSA_GET_PING_COLOR(MGSA_LOCAL_PLAYER_DATA.ping)
            },
            {
                text = "FPS: ",
                color = TURQOISE
            },
            {
                text = string.format("%d"..MGSA_TAB, MGSA_LOCAL_PLAYER_DATA.fps),
                color = BRIGHT_TURQOISE
            },
            {
                text = "Level: ",
                color = TURQOISE
            },
            {
                text = string.format("%d"..MGSA_TAB, MGSA_LOCAL_PLAYER_DATA.score),
                color = BRIGHT_TURQOISE
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty + yoff * 2,
        {
            {
                text = "Pozicija: "..MGSA_LOL,
                color = TURQOISE
            },
            {
                text = "Model skina: ",
                color = TURQOISE
            },
            {
                text = string.format("%d", MGSA_LOCAL_PLAYER_DATA.skin),
                color = BRIGHT_TURQOISE
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty + yoff * 3,
        {
            {
                text = string.format(MGSA_TAB..MGSA_TAB.."X: %.3f", MGSA_LOCAL_PLAYER_DATA.pos.x),
                color = LIMETA
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty + yoff * 4,
        {
            {
                text = string.format(MGSA_TAB..MGSA_TAB.."Y: %.3f", MGSA_LOCAL_PLAYER_DATA.pos.y),
                color = NICE_PURPLE
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty + yoff * 5,
        {
            {
                text = string.format(MGSA_TAB..MGSA_TAB.."Z: %.3f", MGSA_LOCAL_PLAYER_DATA.pos.z),
                color = STRONG_LIME
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty + yoff * 6,
        {
            {
                text = string.format(MGSA_TAB..MGSA_TAB.."CAngle: %.3f", math.rad(MGSA_LOCAL_PLAYER_DATA.pos.cangle)),
                color = NARANDZASTA
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty + yoff * 7,
        {
            {
                text = "Brzina izvrsavanja: ",
                color = TURQOISE
            },
            {
                text = string.format("%d cps", MGSA_LOCAL_PLAYER_DATA.cps),
                color = BRIGHT_TURQOISE
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    MGSARender.renderComplexLabel(
        MGSA_FONT, tx,ty + yoff * 8,
        {
            {
                text = "Rendering logika: ",
                color = TURQOISE
            },
            {
                text = string.format("%d fps", MGSA_LOCAL_PLAYER_DATA.rendering.logic_speed),
                color = BRIGHT_TURQOISE
            }
        },
        MGSA_RENDER_ALIGNMENT_LEFT
    )
    if type(MGSA_SAMP_VERSION) == "string" then
        MGSARender.renderComplexLabel(
            MGSA_FONT, tx,ty + yoff * 9,
            {
                {
                    text = "Verzija klijenta: ",
                    color = TURQOISE
                },
                {
                    text = MGSA_SAMP_VERSION,
                    color = DARK_TURQOISE
                }
            },
            MGSA_RENDER_ALIGNMENT_LEFT
        )
    end

    renderDrawBox(rx - 2, ry - 2, rw + 4, rh + 4, 0xE610141A)
    renderDrawBox(rx, ry, rw, rh, 0xB3161C24)

    renderDrawBox(rx + rw * 0.5, ry, 1, rh, 0x26FFFFFF)
    renderDrawBox(rx, ry + rh * 0.5, rw, 1, 0x26FFFFFF)

    for i = 1, 5 do
        MGSARender.drawCircle(cx, cy, i * 21, 0x26FFFFFF, 28)
    end

    if MGSA_PICKUP_DATA.POOL ~= nil then
        for i, p in ipairs(MGSA_PICKUP_DATA.POOL) do
            if MGSA_PICKUP_DATA.MODEL_BITMAPS[p.model] then
                local pm = MGSA_PICKUP_DATA.MODEL_BITMAPS[p.model]
                local sx, sy = worldToRadarRelative(p.x, p.y, MGSA_LOCAL_PLAYER_DATA.pos.x, MGSA_LOCAL_PLAYER_DATA.pos.y, cx, cy, radiusPx)
                if canFitIntoRadar(sx,sy,rx,ry,rw,rh) then
                    local cc = MGSARender.setColorOpacity(pm.color, ICON_OPACITY)
                    MGSARender.drawBitmapCentered(pm.bitmap, sx, sy, cc, 2)
                end
            end
        end
    end

    local half = radar.dotSize * 0.5
    local result, x, y, z = getTargetBlipCoordinates()
    if result then
        local sx,sy = worldToRadarRelativeForPoints(x,y,MGSA_LOCAL_PLAYER_DATA.pos.x,MGSA_LOCAL_PLAYER_DATA.pos.y,cx,cy,radiusPx)
        if canFitIntoRadar(sx,sy,rx,ry,rw,rh) then
            renderDrawBox(sx - half - 1, sy - half - 1, radar.dotSize + 2, radar.dotSize + 2, BLACK_TURQOISE)
            renderDrawBox(sx - half, sy - half, radar.dotSize, radar.dotSize, MGSA_STICKMAN_COLOR)
        end
    end

    x, y = MGSA_API.sampGetCheckpointCoordinates()
    if x ~= nil and y ~= nil then
        local sx, sy = worldToRadarRelativeForPoints(
            x, y,
            MGSA_LOCAL_PLAYER_DATA.pos.x,
            MGSA_LOCAL_PLAYER_DATA.pos.y,
            cx, cy, radiusPx
        )
        if canFitIntoRadar(sx, sy, rx, ry, rw, rh) then
            local innerSize = math.floor(radar.dotSize)
            local x0 = math.floor(sx - innerSize * 0.5)
            local y0 = math.floor(sy - innerSize * 0.5)
            local x1 = x0 + innerSize
            local y1 = y0 + innerSize

            renderDrawBox(x0 - 1, y0 - 1, innerSize + 2, innerSize + 2, MGSA_STICKMAN_COLOR)
            renderDrawBox(x0, y0, innerSize, innerSize, CRVENA)

            local pad = 1
            local w = 1.0
            renderDrawLine(x0 + pad, y0 + pad, x1 - pad, y1 - pad, w, MGSA_STICKMAN_COLOR)
            renderDrawLine(x1 - pad, y0 + pad, x0 + pad, y1 - pad, w, MGSA_STICKMAN_COLOR)
        end
    end

    for i = 1, #PLAYER_CACHE do
        local p = PLAYER_CACHE[i]
        if p ~= nil then
            local sx, sy = worldToRadarRelative(p.x, p.y, MGSA_LOCAL_PLAYER_DATA.pos.x, MGSA_LOCAL_PLAYER_DATA.pos.y, cx, cy, radiusPx)
            if canFitIntoRadar(sx, sy, rx, ry, rw, rh) then
                renderDrawBox(sx - half - 1, sy - half - 1, radar.dotSize + 2, radar.dotSize + 2, 0xE6000000)
                renderDrawBox(sx - half, sy - half, radar.dotSize, radar.dotSize, p.color)
                drawPlayerId(p.id, sx, sy, 0xffffffff)
            end
        end
    end

    drawVisionCone(cx, cy, MGSA_LOCAL_PLAYER_DATA.pos.angle, 36, 65, 16, ICON_OPACITY - 20)
    renderDrawBox(cx - half - 1, cy - half - 1, radar.dotSize + 2, radar.dotSize + 2, 0xFF000000)
    renderDrawBox(cx - half, cy - half, radar.dotSize, radar.dotSize, MGSA_STICKMAN_COLOR)
end

local function __loop()
    if not MGSA_MINIRADAR then return end
    drawRadar()
end

return {
    toggle = __toggle,
    loop = __loop,
    load = __load
}