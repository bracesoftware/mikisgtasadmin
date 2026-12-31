
local MAX_LINES = 14
local MESSAGE_HISTORY = {}
local MGSA_ALT_INTERVAL = 10
local loaded = false

local CONNECTION_HISTORY = {}
local CONNECTION_MAX_LINES = 36

local function sendc__(format)
    if not loaded then return end
    local newformat = {}
    table.insert(newformat, {
        text = os.date("[%H:%M:%S] "),
        color = SVIJETLO_SIVA
    })
    for _, part in ipairs(format) do
        table.insert(newformat, part)
    end

    if #CONNECTION_HISTORY >= CONNECTION_MAX_LINES then
        table.remove(CONNECTION_HISTORY, 1)
    end

    table.insert(CONNECTION_HISTORY, {
        format = newformat,
        x_offset = 30
    })
end

local function __load()
    if MGSA_FONTS_FAILED then
        return
    end
    MGSA_LOADED_MODULE(MGSA_SYSTEM_MODULES.ALT)
    loaded = true

    local ev = MGSA_EVENTS.get()
    ev.sampOnPlayerEnterVehicle.add(
        function (id)
            sendc__(
                {
                    {
                        text = "(Ulaz u vozilo) ",
                        color = CIJAN
                    },
                    {
                        text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                        color = BRIGHT_TURQOISE
                    },
                    {
                        text = string.format(" (%d)", id),
                        color = SIVA
                    }
                }
            )
        end
    )
    ev.sampOnPlayerExitVehicle.add(
        function (id)
            sendc__(
                {
                    {
                        text = "(Izlaz iz vozila) ",
                        color = MGSA_SPECIAL_COLORS.VEHICLE_EXIT
                    },
                    {
                        text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                        color = BRIGHT_TURQOISE
                    },
                    {
                        text = string.format(" (%d)", id),
                        color = SIVA
                    }
                }
            )
        end
    )
    ev.gtasaOnCharDeath.add(
        function (id)
            sendc__(
                {
                    {
                        text = "GTA ",
                        color = NARANDZASTA
                    },
                    {
                        text = "| CharDeath | ",
                        color = MGSA_SPECIAL_COLORS.CHAR_DEATH
                    },
                    {
                        text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                        color = BRIGHT_TURQOISE
                    },
                    {
                        text = string.format(" (%d)", id),
                        color = SIVA
                    }
                }
            )
        end
    )
    ev.sampOnPlayerConnect.add(function (id)
        sendc__(
            {
                {
                    text = "[CONNECT] ",
                    color = ZELENA
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNickname(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)
    ev.sampOnPlayerFoundOnServer.add(function (id)
        sendc__(
            {
                {
                    text = "[FOUND] ",
                    color = KORALJNA
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNickname(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)

    ev.sampOnPlayerDisconnect.add(function (id)
        sendc__(
            {
                {
                    text = "[DISCONNECT] ",
                    color = CRVENA
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)

    ev.sampOnPlayerDeath.add(function (id)
        sendc__(
            {
                {
                    text = "(Smrt) ",
                    color = NARANDZASTA
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)

    ev.sampOnPlayerSpawnAfterDeath.add(function (id)
        sendc__(
            {
                {
                    text = "(Moguc spawn) ",
                    color = YELLOW
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)

    ev.sampOnPlayerStreamIn.add(function (id)
        sendc__(
            {
                {
                    text = "[STREAM-IN] ",
                    color = CVEKLA_BAJO
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)
    ev.sampOnPlayerStreamOut.add(function (id)
        sendc__(
            {
                {
                    text = "[STREAM-OUT] ",
                    color = INDIGO
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)

    ev.sampOnPlayerPossiblyPause.add(function (id)
        sendc__(
            {
                {
                    text = "(Moguc AFK) ",
                    color = SIVA
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)
    ev.sampOnPlayerResume.add(function (id)
        sendc__(
            {
                {
                    text = "(Resume) ",
                    color = STRONG_LIME
                },
                {
                    text = string.format("%s", MGSA_API.sampGetPlayerNicknameFromPool(id)),
                    color = BRIGHT_TURQOISE
                },
                {
                    text = string.format(" (%d)", id),
                    color = SIVA
                }
            }
        )
    end)
end

local function send____(format)
    if not loaded then return end
    local newformat = {}
    table.insert(newformat, {
        text = os.date("[%H:%M:%S] "),
        color = SVIJETLO_SIVA
    })
    for _, part in ipairs(format) do
        table.insert(newformat, part)
    end

    if #MESSAGE_HISTORY >= MAX_LINES then
        table.remove(MESSAGE_HISTORY, 1)
    end

    table.insert(MESSAGE_HISTORY, {
        format = newformat,
        x_offset = 30,
        time = MGSA_ALT_INTERVAL * 500
    })
end

local function __send(format)
    send____(format)
end

local function __err(text)
    __send({
        { text = "[", color = TURQOISE },
        { text = "Greska", color = CVEKLA_BAJO },
        { text = "]  ", color = TURQOISE },
        { text = text, color = SVIJETLO_SIVA },
    })
end

MGSA_ALT_CHAT_CLEAR = 0

local function __loop()
    if MGSA_API.gtasaIsGameMinimized() then return end
    if not loaded then return end
    if not MGSA_ALT_CHAT then return end
    local font = MGSA_FONT_SMALL
    local h = renderGetFontDrawHeight(font)
    local x = MGSA_LOCAL_PLAYER_DATA.rendering.margin
    local y = math.ceil(MGSA_LOCAL_PLAYER_DATA.rendering.screen_height * 0.48)
    for i,format in ipairs(MESSAGE_HISTORY) do
        y = y + h
        MGSARender.renderComplexLabel(font, x + format.x_offset,y,format.format,MGSA_RENDER_ALIGNMENT_LEFT)
    end
    x = (MGSA_LOCAL_PLAYER_DATA.rendering.screen_width - MGSA_LOCAL_PLAYER_DATA.rendering.margin)
    y = math.ceil(MGSA_LOCAL_PLAYER_DATA.rendering.screen_height * 0.42)
    for i, ff in ipairs(CONNECTION_HISTORY) do
        y = y + h
        MGSARender.renderComplexLabel(font, x - ff.x_offset,y,ff.format,MGSA_RENDER_ALIGNMENT_RIGHT)
    end
end

local MGSA_ALT_CHAT_MATH_RENDERING = MGSA_CHRONO.task(
    MGSA_LOCAL_PLAYER_DATA.rendering.delay, function (id)
        for _, msg in ipairs(MESSAGE_HISTORY) do
            if not (msg.x_offset <= 0) then
                msg.x_offset = msg.x_offset - MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
            end
            if msg.x_offset < 0 then msg.x_offset = 0 end
        end

        for _, msg in ipairs(CONNECTION_HISTORY) do
            if not (msg.x_offset <= 0) then
                msg.x_offset = msg.x_offset - MGSA_LOCAL_PLAYER_DATA.rendering.conversion_factor
            end
            if msg.x_offset < 0 then msg.x_offset = 0 end
        end
    end, true
)

local MGSA_ALT_CHAT_MATH = MGSA_CHRONO.task(
    0.001, function (id)
        for _, msg in ipairs(MESSAGE_HISTORY) do
            if msg.time > 0 then msg.time = msg.time - 1 end
        end
    end, true
)

local function __toggle()
    MGSA_ALT_CHAT = not MGSA_ALT_CHAT
    MGSA_CONFIG.saveBoolean(MGSA_SYSTEM_MODULES.ALT.id, MGSA_ALT_CHAT)
    __send(
        {
            {
                text = "Alternativni chat ",
                color = SVIJETLO_SIVA
            },
            {
                text = MGSA_ALT_CHAT and "ukljucen" or "iskljucen",
                color = MGSA_ALT_CHAT and ZELENA or CRVENA
            },
            {
                text = ".", color = SVIJETLO_SIVA
            }
        }
    )
end

local function __update()
    for i = #MESSAGE_HISTORY, 1, -1 do
        --print("MESSAGE_HISTORY["..tostring(i).."].time -> "..tostring(MESSAGE_HISTORY[i].time))
        if MESSAGE_HISTORY[i].time <= 0 then
            table.remove(MESSAGE_HISTORY, i)
        end
    end
end

return {
    load = __load,
    loop = __loop,
    update = __update,
    toggle = __toggle,
    send = __send,
    err = __err,
}