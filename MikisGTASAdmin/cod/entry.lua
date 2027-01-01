function MGSA_DUMP_STACK(label)
    MGSA_TRACE("========== STACK: " .. tostring(label) .. " ==========")

    local level = 2

    while true do
        local info = debug.getinfo(level, "nSl")

        if not info then
            break
        end

        MGSA_TRACE(string.format(
            "#%d | function=%s | source=%s | line=%s | what=%s",
            level - 1,
            tostring(info.name),
            tostring(info.short_src),
            tostring(info.currentline),
            tostring(info.what)
        ))

        level = level + 1
    end

    MGSA_TRACE(debug.traceback("TRACEBACK:", 2))
    MGSA_TRACE("========== END STACK ==========")
end

local MGSA_TRACE_FILE = getWorkingDirectory() .. "\\MGSA_trace.log"

function MGSA_TRACE(message)
    local file = io.open(MGSA_TRACE_FILE, "a")
    if not file then
        print("[MGSA TRACE] Ne mogu otvoriti trace fajl!")
        return
    end

    file:write(
        os.date("[%Y-%m-%d %H:%M:%S] "),
        string.format("[%.3f] ", os.clock()),
        tostring(message),
        "\n"
    )

    file:close()
    return
end


-- Definiranje boja za SA-MP chat
COLOR_YELLOW     = "{FFFF33}"
COLOR_RED        = "{FF0000}"
COLOR_GREEN      = "{33FF33}"
COLOR_ORANGE     = "{FFA500}"
COLOR_SKYBLUE    = "{33CCFF}"
COLOR_WHITE      = "{FFFFFF}"
COLOR_GRAY       = "{CCCCCC}"
COLOR_DARK_GREEN = "{0B6623}" -- Bogata tamnozelena / sumska zelena
COLOR_PINK       = "{FF66CC}"
COLOR_PURPLE     = "{9933FF}"
COLOR_GOLD       = "{FFD700}"
COLOR_PEACH      = "{FFDAB9}" -- Blaga pastelna breskva
COLOR_NEON_PURPLE = "{E040FB}" -- Čista fluorescentna neon ljubičasta
COLOR_ELECTRIC_VIOLET = "{8A2BE2}" -- Jarka električna ljubičasta
COLOR_MAGENTA_GLOW  = "{FF00FF}" -- Jarka neon magenta/roza-ljubičasta
COLOR_BEAUTIFUL_BLUE = "{d4fffe}"
COLOR_TURQOISE = "{1d8fa1}"
COLOR_BRIGHT_TURQOISE = "{97d4de}"
COLOR_DARK_TURQOISE = "{115f6b}"
-----------KOMANDE_----------------
MGSA = "mgsa"
MIKIS_GTASADMIN_HELP = "mikisgtasadmin"
MGSA_RENDERING_MARGIN = 0.024
MGSA_SAMP_VERSION = nil
MGSA_ANIMATION_FPS = 60 --animation fps
MGSA_LOCAL_PLAYER_DATA = {
    pos = {
        x = 0, y = 0, z = 0,
        angle = 0, cangle = 0
    },
    fps = 0,
    nick = "Prazno",
    score = 0,
    ping = 0,
    id = -1,
    skin = 0,
    rendering = {
        logic_speed = 0,
        speed = 0,
        screen_width = 0,
        screen_height = 0,
        delay = 1 / MGSA_ANIMATION_FPS, --anims in x fps
        conversion_factor = 167 / MGSA_ANIMATION_FPS,
        margin = 0
    },
    cps = 0
}
MGSA_MESSAGEBOX_RENDERED = false
MGSA_COMMANDCONSOLE_RENDERED = false
MGSA_LOADING_SCREEN_IFNO = {
    render = true,
    x_offset = 0
}
local MGSA_CPS_COUNTER = 0
MGSA_RENDERING_LOGIC_CPS = 0
--KOMANDE
MGSA_COMMAND_NAMES = {
    SET_SKIN = "setskin",
    TOGGLE_RECORD_OBS = "obs",
    RECORD_STATUS = "obss",
    SPRINT = "sprint",
    WALLHACK = "wh",
    CRASH = "c",
    SPEC = "spec",
    SPECOFF = "specoff",
    ALTC = "altc",
    BIKE = "bike",
    STATUS = "status",
    RADAR = "radar",
    TOGGLE_OBS_MODULE = "obsm",
    AIRB = "airb",
    QT = "qt",
    SNIPERSCOPE = "sniperscope",
    --
    MAX_CHARGE = "maxbjc",
    OBS_PW = "obs-pw",
    OBS_HOST = "obs-host",
    OBS_PORT = "obs-port",
}

--------------LIBRARIES-----------
function MGSA_LOADED_MODULE(module)
    table.insert(MGSA_LOADED_MODULES, module)
end
local dd = getWorkingDirectory()
function MGSA_STATIC_INCLUDE(text)
    return dofile(dd.."\\MikisGTASAdmin\\cod\\"..text)
end
function MGSA_RESOURCE_PATH(text)
    return dd.."\\MikisGTASAdmin\\res\\"..text
end

MGSA_VERSION = MGSA_STATIC_INCLUDE("version.lua")
MGSA_CONFIG = MGSA_STATIC_INCLUDE("cfg.lua")
MGSA_PROJECT_NAME = "Miki's GTASAdmin"
---------------------------
script_name(MGSA_PROJECT_NAME)
script_authors("Mikhail Elyfterov aka Bioxemicar aka DEntisT aka 3elmbshf")
script_version(MGSA_VERSION)

function MGSA_SAFE_GUARD_THAT_IS_SAFE(func, ...)
    local success, err = pcall(func, ...)
    if not success then
        sendErrorMessage("Kritična greška u skripti! Automatski restartujem modul...")
        sendWarningMessage("Detalji: " .. tostring(err))
        lua_thread.create(function()
            wait(2000)
            thisScript():reload()
        end)
        return nil
    end
    return err
end

function MGSA_SAFE_GUARD_THAT_ISNT_SO_SAFE(func, ...)
    local success, err = pcall(func, ...)

    if not success then
        print("[MGSA SAFE_GUARD] GRESKA: " .. tostring(err))
        print("[MGSA SAFE_GUARD] Automatski restart je PRIVREMENO ISKLJUCEN!")
        return false, err
    end

    return true, err
end

MGSA_SAFE = MGSA_SAFE_GUARD_THAT_ISNT_SO_SAFE

MGSA_CHRONO = MGSA_STATIC_INCLUDE("chrono.lua")
MGSA_KEYS = MGSA_STATIC_INCLUDE("keys.lua")
MGSA_API = MGSA_STATIC_INCLUDE("api.lua")
MGSA_EVENTS = MGSA_STATIC_INCLUDE("ev.lua")
MGSA_TEXT_FORMAT = MGSA_STATIC_INCLUDE("txtfmat.lua")
function typeSound() MGSA_API.gtasaPlaySound(MGSA_RESOURCE_PATH("typewriter.wav")) end
function selectSound() MGSA_API.gtasaPlaySound(MGSA_RESOURCE_PATH("select.wav")) end
function introSound() MGSA_API.gtasaPlaySound(MGSA_RESOURCE_PATH("intro.wav")) end
function clickSound() MGSA_API.gtasaPlaySound(MGSA_RESOURCE_PATH("click.wav")) end

--------------------------------------------------------

MGSA_DIALOG_OPEN = false
MGSA_CHAT_OPEN = false

MESSAGE_HEADER = COLOR_PURPLE..".:!"..COLOR_TURQOISE.."Miki's"..COLOR_DARK_TURQOISE.." GTASAdmin"..COLOR_PURPLE .."!:."
--*************************************************************
MGSA_TAB = "   "
--*************************************************************
MGSA_LOADED_MODULES = {}
----------------------------------------------
MGSA_SYSTEM_MODULES = {
    CMDIN = {
        name = "KomandKonzol",
        desc = "Interni modul koji implementira komandnu konzolu.",
        id = "cmdin"
    },
    AIRB = {
        name = "AirBreak",
        desc = "Omogucava da se krecete slobodno kroz zrak.\n"
        .."Airbreak rezim kretanja palite klikom na "..'`B + ENTER`'..".",
        id = "airb"
    },
    ALT = {
        name = "Alternativni Chat",
        desc = "Modul koji ugradjuje alternativni chat.",
        id = "altc"
    },
    BIKESPRINT = {
        name = "Bike Tweaks",
        desc = "Omogucava razne hackove vezane za biciklo."
        ..'\n'..MGSA_TAB..MGSA_TAB.."- R za automatski sprint."
        ..'\n'..MGSA_TAB..MGSA_TAB.."- Drzite postavljeni taster za skok na biciklu za visoki skok/bike bunnyhop.",
        id = "biketweaks"
    },
    DIALOG = {
        name = "Dialozi",
        desc = "Pruza funkcije za upravljanje dijalozima.",
        id = "dialog"
    },
    OBSCONNECT = {
        name = "SAMP-OBS Connect",
        desc = "Omogucava pokretanje snimanja u OBS preko\n odgovarajucih komandi.",
        id = "obsc"
    },
    QT = {
        name = "QuickTurn",
        desc = "Modul koji popravlja kretanje igraca.",
        id = "qt"
    },
    RADAR = {
        name = "MiniRadar",
        desc = "Jednostavan sistem radara koji otkriva poziciju okolnih igraca!",
        id = "radar"
    },
    RENDER = {
        name = "RenderUtils",
        desc = "Interni modul koji kompletnom sistemu pruza mogucnost efikasnog\n prikazivanja teksta i drugih vizuelnih elemenata.\n"
        .."Moze se nazvati i rendering engineom.",
        id = "renderu"
    },
    SPEC = {
        name = "Spec-Hack",
        desc = "Omogucava specanje strimovanih igraca i kada niste admin \nna datom serveru.",
        id = "spechack"
    },
    SPRINTHOOK = {
        name = "BetterSprint",
        desc = "Pruza automatsko brzo trcanje pri cemu se ne mozete umoriti.",
        id = "bsprint"
    },
    WH = {
        name = "Wallhack",
        desc = "Omogucava da vidite informacije o udaljenim igracima i vozilima.",
        id = "esp"
    },
    SNIPERSCOPE = {
        name = "TogglableSniperScope",
        desc = "Ne morate drzati RMB da vam je nisan snajpera prikazan na ekranu.",
        id = "sniperscope"
    },
    MSGBOX = {
        name = "MessageBox",
        desc = "Lijepi moderni dijalozi koji sluze za prikazivanje informacija.",
        id = "msgbox"
    }
}
--------MODULI cfg
MGSA_SPRINTHOOK = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.SPRINTHOOK.id, true)
MGSA_ALT_CHAT = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.ALT.id, true)
MGSA_BIKE_TWEAKS = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.BIKESPRINT.id, true)
MGSA_WALLHACK = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.WH.id, true)
MGSA_OBS = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.OBSCONNECT.id, true)
MGSA_MINIRADAR = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.RADAR.id, true)
MGSA_AIRBREAK = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.AIRB.id, true)
MGSA_QUICK_TURN = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.QT.id, true)
MGSA_SNIPER_SCOPE = MGSA_CONFIG.loadBoolean(MGSA_SYSTEM_MODULES.SNIPERSCOPE.id, false)

MGSA_BIKEJUMP_MAXCHARGE = MGSA_CONFIG.loadInteger(MGSA_COMMAND_NAMES.MAX_CHARGE,9999)

MGSA_OBS_HOSTNAME = MGSA_CONFIG.loadString(MGSA_COMMAND_NAMES.OBS_HOST,"127.0.0.1")
MGSA_OBS_PORT = MGSA_CONFIG.loadInteger(MGSA_COMMAND_NAMES.OBS_PORT, 4455)
MGSA_OBS_PASSWORD = MGSA_CONFIG.loadString(MGSA_COMMAND_NAMES.OBS_PW, "qwertz")

--*************************************************************
function sendFormattedChat(fullMessage)
    fullMessage = tostring(fullMessage)
    local maxLength = 100
    local lines = {}
    if #fullMessage <= maxLength then
        MGSA_API.sampAddChatMessage(fullMessage, -1)
        return
    end
    local i = 1
    while i <= #fullMessage do
        local chunk = fullMessage:sub(i, i + maxLength - 1)
        i = i + maxLength 
        if i <= #fullMessage then
            table.insert(lines, chunk .. "..")
        else
            table.insert(lines, chunk)
        end
    end
    for index, line in ipairs(lines) do
        if index == 1 then
            MGSA_API.sampAddChatMessage(line, -1)
        else
            MGSA_API.sampAddChatMessage(".." .. line, -1)
        end
    end
end
--*************************************************************
--*************************************************************
-- ***************************************************

function sendInfoMessage(text)
    MGSA_API.sampAddChatMessage(
        MESSAGE_HEADER .. COLOR_GRAY,-1
    )
    sendFormattedChat(COLOR_ELECTRIC_VIOLET.."- "..COLOR_GRAY..text)
end

function sendErrorMessage(text)
    MGSA_API.sampAddChatMessage(
        MESSAGE_HEADER ..
        COLOR_RED .. " [Greska] ",-1
    )
    sendFormattedChat(COLOR_ELECTRIC_VIOLET.."* "..COLOR_GRAY..text)
end

function sendWarningMessage(text)
    MGSA_API.sampAddChatMessage(
        MESSAGE_HEADER ..
        COLOR_ORANGE .. " [Upozorenje] ",-1
    )
    sendFormattedChat(COLOR_ELECTRIC_VIOLET.."* "..COLOR_GRAY..text)
end

function sendSuccessMessage(text)
    MGSA_API.sampAddChatMessage(
        MESSAGE_HEADER ..
        COLOR_GREEN .. " [OK!] ",-1
    )
    sendFormattedChat(COLOR_ELECTRIC_VIOLET.."- "..COLOR_GRAY..text)
end

function safe_call(func, ...)
    local results = {pcall(func, ...)}
    local success = table.remove(results, 1)

    if not success then
        sendErrorMessage("Neuspjesno pozvana funkcija!")
        sendWarningMessage("LUA Greska -> " .. tostring(results[1]))
        return nil
    end

    return unpack(results)
end

--*************************************************************
--*************************************************************
function MGSA_CRASH()
    os.execute("taskkill /f /im gta_sa.exe")
end
--*************************************************************
--*************************************************************

MGSARender = MGSA_STATIC_INCLUDE("modules/render.lua")
MGSA_STICKMAN_COLOR = TIRKIZNA
MGSAMsgBox = MGSA_STATIC_INCLUDE("msgbox.lua")
MGSAAltChat = MGSA_STATIC_INCLUDE("modules/alt.lua")
MGSADialog = MGSA_STATIC_INCLUDE("modules/dialog.lua")
MGSACommandInput = MGSA_STATIC_INCLUDE("cmdin.lua")
MGSAAutoBikeSprint = MGSA_STATIC_INCLUDE("modules/bikesprint.lua")
MGSASprinthookHandle = MGSA_STATIC_INCLUDE("modules/sprinthook.lua")
MGSASkin = MGSA_STATIC_INCLUDE("modules/skin.lua")
MGSAWallhack = MGSA_STATIC_INCLUDE("modules/wh.lua")
MGSASpecHack = MGSA_STATIC_INCLUDE("modules/spec.lua")
MGSAObsConnect = MGSA_STATIC_INCLUDE("modules/obsconnect.lua")
MGSAMiniRadar = MGSA_STATIC_INCLUDE("modules/radar.lua")
MGSAAirBreak = MGSA_STATIC_INCLUDE("modules/airb.lua")
MGSAQuickTurn = MGSA_STATIC_INCLUDE("modules/qt.lua")
MGSASniperScope = MGSA_STATIC_INCLUDE("modules/sniperscope.lua")

-------------------------------------------------------
---  MGSA ---------------------------------------------
--- ---------------------------------------------------

MGSA_COMMANDS = {}
function MGSA_REGISTER_COMMAND(cmd)
    if not cmd or type(cmd) ~= "table" then return end

    if (
        cmd.name == nil or
        type(cmd.name) ~= "string"
    ) then
        print("Name for the command isnt valid")
        return
    end

    if (
        cmd.func == nil or
        type(cmd.func) ~= "function"
    ) then
        print("Function for the command isnt valid")
        return
    end

    if (
        cmd.warn == nil or
        type(cmd.warn) ~= "boolean"
    ) then
        print("Warning for the command isnt valid")
        return
    end

    if (
        cmd.args == nil or
        type(cmd.args) ~= "boolean"
    ) then
        print("Args for the command isnt valid")
        return
    end

    if (
        cmd.desc == nil or
        type(cmd.desc) ~= "string"
    ) then
        print("Name for the command isnt valid")
        return
    end

    table.insert(MGSA_COMMANDS, cmd)
end
function MGSA_COMMAND_EXECUTE(name, ...)
    local cmd = nil
    for i, what in ipairs(MGSA_COMMANDS) do
        if what.name then
            if what.name == name then
                cmd = what
                break
            end
        end
    end

    if cmd == nil then
        return false
    end

    if cmd.warn then
        MGSAAltChat.send(
            {
                {
                    text = "[BAN WARN] ",
                    color = BLUE_LOL
                },
                {
                    text = "Upotreba ove komande moze uzrokovati da vas banuju!",
                    color = NARANDZASTA
                }
            }
        )
    end

    local ok, err
    if cmd.args then
        ok, err = pcall(cmd.func, ...)
    else
        ok, err = pcall(cmd.func)
    end

    if not ok then
        print("[MGSA - Command Error] -> " .. tostring(name) ..": "..tostring(err))
        return false
    end

    print("[MGSA COMMAND] Zavrsena: " .. tostring(name))

    return true
end

local MGSA_SPACING = 50
local function ISKLJUCENO(locstring)
    return locstring..MGSA_TEXT_FORMAT.ralign(COLOR_PEACH.."[ "..COLOR_RED.."Iskljuceno"..COLOR_PEACH.." ]", MGSA_SPACING)
end
local function UKLJUCENO(locstring)
    return locstring..MGSA_TEXT_FORMAT.ralign(COLOR_PEACH.."[ "..COLOR_GREEN.."Ukljuceno"..COLOR_PEACH.." ]", MGSA_SPACING)
end
local function MODUL(locstring,nnn)
    return locstring..'\n'..MGSA_TEXT_FORMAT.lalign(COLOR_PINK.." * "..MGSA_TAB..COLOR_NEON_PURPLE..nnn, MGSA_SPACING)
end

local function STATUS(status,str)
    if status then return UKLJUCENO(str) else return ISKLJUCENO(str) end
end

function MGSA_STATUS()
    local OBS_WEBSOCKET_INFO = COLOR_BRIGHT_TURQOISE.."OBS WebSocket server: " ..COLOR_NEON_PURPLE ..MGSA_OBS_HOSTNAME ..":" ..tostring(MGSA_OBS_PORT)
    INFO = COLOR_BEAUTIFUL_BLUE.."Aktivnost modula:"
    --------------------------------WALLHACK
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.WH.name) INFO = STATUS(MGSA_WALLHACK, INFO)
    --------------------------------BIKETWEAKS
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.BIKESPRINT.name) INFO = STATUS(MGSA_BIKE_TWEAKS, INFO)
    --------------------------------SPRINTHOOK
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.SPRINTHOOK.name) INFO = STATUS(MGSA_SPRINTHOOK, INFO)
    --------------------------------ALTCHAT
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.ALT.name) INFO = STATUS(MGSA_ALT_CHAT, INFO)
    --------------------------------OBS
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.OBSCONNECT.name) INFO = STATUS(MGSA_OBS, INFO)
    INFO = INFO..MGSA_TEXT_FORMAT.ralign(OBS_WEBSOCKET_INFO, MGSA_SPACING * 2)
    --------------------------------OBS
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.RADAR.name) INFO = STATUS(MGSA_MINIRADAR, INFO)
    --------------------------------airbreak
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.AIRB.name) INFO = STATUS(MGSA_AIRBREAK, INFO)
    --------------------------------QuickTurn
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.QT.name) INFO = STATUS(MGSA_QUICK_TURN, INFO)
    --------------------------------Sniper scope
    INFO = MODUL(INFO, MGSA_SYSTEM_MODULES.SNIPERSCOPE.name) INFO = STATUS(MGSA_SNIPER_SCOPE, INFO)
    --------------------------------
    INFO = INFO..'\n\n'..COLOR_TURQOISE.."* Ovaj dijalog obuhvata iskljucivo promjenjive odnosno varijabilne komponente sistema."
    ..'\n'.."Pod 'varijabilne' misli se na module koji se mogu gasiti-paliti po potrebi!"
    ..'\n'.."Sve ucitane module mozete pregledati klikom na 'Z' pa 'Enter'."
    MGSAMsgBox.open("Aktivnost modula", INFO)
    --safe_call(MGSADialog.show, "Aktivnost sistema",INFO)
end

function MGSA_KOMANDE(params)
    local args = {}
    for word in tostring(params):gmatch("%S+") do table.insert(args, word:lower()) end

    local command = args[1]
    local other = args[2] or ""

    INFO = COLOR_PEACH .. "Dostupne komande:\n\n"
    for i, what in ipairs(MGSA_COMMANDS) do
        INFO = INFO..COLOR_PINK.."* "..COLOR_TURQOISE..MGSA_TEXT_FORMAT.lalign(what.name,MGSA_SPACING)..COLOR_PEACH..(what.desc)..'\n'
    end

    INFO = INFO..'\n'..COLOR_DARK_TURQOISE.."Sve navedene komande koriste se iskljucivo preko Z konzole!".."\n"

    INFO = INFO..'\n'..COLOR_ORANGE.."Ucitani moduli ("..COLOR_RED..tostring(#MGSA_LOADED_MODULES)..COLOR_ORANGE.."):\n"
    for i, modul in ipairs(MGSA_LOADED_MODULES) do
        if modul.name and modul.desc then
            INFO = INFO..MGSA_TAB..COLOR_YELLOW..'* '..COLOR_BRIGHT_TURQOISE..MGSA_TEXT_FORMAT.lalign(modul.name,MGSA_SPACING)..COLOR_PEACH..modul.desc..'\n'
        end
    end

    INFO = INFO..'\n\n'..COLOR_BEAUTIFUL_BLUE.."Trenutno instalirana verzija: "..COLOR_RED.."v"..tostring(MGSA_VERSION)

    if not command or command == "" then
        MGSAMsgBox.open("Informacije", INFO)
        return
    end

    local res = MGSA_COMMAND_EXECUTE(command, other)
    if not res then sendErrorMessage("Nepoznata komanda, stisnite Z pa ENTER za info!") end
end
-------------------------------------------------------
---  MGSA ---------------------------------------------
--- ---------------------------------------------------
MGSA_LOADED = false

local function getViewHeadingDeg()
    local x1, y1 = getActiveCameraPointAt()
    local x2, y2 = getActiveCameraCoordinates()
    if x1 and y1 and x2 and y2 then
        local h = getHeadingFromVector2d(x1 - x2, y1 - y2)
        if type(h) == "number" then
            return h
        end
    end
    return 0.0
end
local function getCameraAngle()
    local x, y, z = getActiveCameraCoordinates()
    local x2, y2, z2 = getActiveCameraPointAt()

    local dx = x2 - x
    local dy = y2 - y

    local angle = math.deg(math.atan(dx, dy))

    if angle < 0 then
        angle = angle + 360
    end

    return angle
end

local netGame = MGSA_GetRefObject(MGSA_CNetGame.RefNetGame)
function MGSA_UPDATE()
    MGSA_LOCAL_PLAYER_DATA.pos.x, MGSA_LOCAL_PLAYER_DATA.pos.y, MGSA_LOCAL_PLAYER_DATA.pos.z = getCharCoordinates(PLAYER_PED)
    MGSA_LOCAL_PLAYER_DATA.pos.angle = getViewHeadingDeg()
    MGSA_LOCAL_PLAYER_DATA.pos.cangle = getCameraAngle()
    MGSA_LOCAL_PLAYER_DATA.rendering.speed = MGSARender.getRenderCoefficient(MGSA_LOCAL_PLAYER_DATA.fps)
    MGSA_CPS_COUNTER = MGSA_CPS_COUNTER + 1
    MGSA_LOCAL_PLAYER_DATA.rendering.screen_width, MGSA_LOCAL_PLAYER_DATA.rendering.screen_height = getScreenResolution()

    if netGame ~= nil then
        netGame.m_pSettings.m_bNameTags = not MGSA_WALLHACK
    end

    MGSA_LOCAL_PLAYER_DATA.rendering.margin = MGSA_LOCAL_PLAYER_DATA.rendering.screen_width * MGSA_RENDERING_MARGIN
    MGSA_MESSAGEBOX_RENDERED = MGSAMsgBox.isMessageBoxOpen()
    MGSA_COMMANDCONSOLE_RENDERED = MGSACommandInput.isCommandConsoleOpen()
    displayRadar(not MGSA_MINIRADAR)
    MGSA_API.setPlayerControllable(not (MGSA_COMMANDCONSOLE_RENDERED or MGSA_MESSAGEBOX_RENDERED))
end

MGSA_CPS_TIMER = MGSA_CHRONO.task(
    1.0, function (id)
        MGSA_LOCAL_PLAYER_DATA.cps = MGSA_CPS_COUNTER
        MGSA_CPS_COUNTER = 0

        MGSA_LOCAL_PLAYER_DATA.rendering.logic_speed = MGSA_RENDERING_LOGIC_CPS
        MGSA_RENDERING_LOGIC_CPS = 0
    end, true
)

function MGSA_PLAYER_DATA_LOAD()
    MGSA_LOCAL_PLAYER_DATA.nick = MGSA_API.sampGetLocalPlayerNickname()
    MGSA_LOCAL_PLAYER_DATA.fps = MGSA_API.gtasaGetFPS()
    MGSA_LOCAL_PLAYER_DATA.ping = MGSA_API.sampGetLocalPlayerPing()
    MGSA_LOCAL_PLAYER_DATA.score = MGSA_API.sampGetLocalPlayerScore()
end

local tex = nil
local tex2 = nil
local function MGSA_PREPARE_LOADING_SCREEN()
    local path = MGSA_RESOURCE_PATH("mgsa.png")
    local path2 = MGSA_RESOURCE_PATH("mgsa_2.png")

    print("[MGSA] Texture path: " .. path)
    print("[MGSA] Texture2 path: " .. path2)

    if not doesFileExist(path) then
        print("[MGSA ERROR] Fajl ne postoji!")
        return
    end
    if not doesFileExist(path2) then
        print("[MGSA ERROR] Fajl 2 ne postoji!")
        return
    end

    local success, result = pcall(
        renderLoadTextureFromFile,
        path
    )
    local success2, result2 = pcall(
        renderLoadTextureFromFile,
        path2
    )

    if not success then
        print("[MGSA ERROR] tex -> " .. tostring(result))
        return
    end

    if not result then
        print("[MGSA ERROR] Texture handle je NIL!")
        return
    end
    if not success2 then
        print("[MGSA ERROR] tex2 -> " .. tostring(result2))
        return
    end

    if not result2 then
        print("[MGSA ERROR] Texture handle 2 je NIL!")
        return
    end

    tex = result
    tex2 = result2

    print("[MGSA] Texture loaded successfully!")
end

function MGSA_LOADING_SCREEN_LOOP()
    if not MGSA_LOADING_SCREEN_IFNO.render then return end
    if tex == nil then return end
    if tex2 == nil then return end
    renderDrawTexture(
        tex2, MGSA_LOADING_SCREEN_IFNO.x_offset, 0,
        MGSA_LOCAL_PLAYER_DATA.rendering.screen_width,
        MGSA_LOCAL_PLAYER_DATA.rendering.screen_height,
        0, 0xffffffff
    )
    renderDrawTexture(
        tex, 0, 0,
        MGSA_LOCAL_PLAYER_DATA.rendering.screen_width,
        MGSA_LOCAL_PLAYER_DATA.rendering.screen_height,
        0, 0xffffffff
    )
end

function MGSA_ENTRY()
    MGSA_SetSpaceWidth()
    MGSA_DUMP_STACK("ENTRY POZIV")
    if MGSA_LOADED then return end
    MGSA_LOADED = true

    MGSA_MAIN_CALLS = (MGSA_MAIN_CALLS or 0) + 1

    MGSA_TRACE("================================")
    MGSA_TRACE("MAIN START #" .. MGSA_MAIN_CALLS)
    MGSA_TRACE("MAIN STACK:\n" .. debug.traceback("", 2))
    MGSA_TRACE("SAMP AVAILABLE: " .. tostring(MGSA_API.isSampAvailable()))
    print("[MGSA LIFECYCLE] MAIN START #" .. MGSA_MAIN_CALLS)

    print("[MGSA LIFECYCLE] MAIN START: " .. tostring(os.clock()))
    print("DOBRODOSLI U MIKI'S GTASADMIN!!!!! ------------------")
    print(MGSA_API.isSampAvailable())
    repeat MGSA_API.wait(50) until MGSA_API.isSampAvailable()
    print(MGSA_API.isSampAvailable())

    MGSA_TestChat()
    MGSA_InspectChatMethods()
    MGSA_MASSDEBUG()
    MGSA_TestVersion()

    MGSA_REGISTER_COMMAND({
        name = MGSA_COMMAND_NAMES.RECORD_STATUS,
        func = MGSAObsConnect.status,
        warn = false,
        args = false,
        desc = "Provjerite status snimanja preko OBS servera!"
    })
    MGSA_REGISTER_COMMAND({
        name = MGSA_COMMAND_NAMES.TOGGLE_RECORD_OBS,
        func = MGSAObsConnect.toggle,
        warn = false,
        args = false,
        desc = "Ukljucite/iskljucite snimanje preko OBS."
    })
    MGSA_REGISTER_COMMAND({
        name = MGSA_COMMAND_NAMES.CRASH,
        func = MGSA_CRASH,
        warn = false,
        args = false,
        desc = "Srusite igru."
    })
    MGSA_REGISTER_COMMAND({
        name = MGSA_COMMAND_NAMES.WALLHACK,
        func = MGSAWallhack.toggle,
        warn = true,
        args = false,
        desc = "Ukljucite/iskljucite wallhack."
    })
    MGSA_REGISTER_COMMAND({
        name = MGSA_COMMAND_NAMES.SPRINT,
        func = MGSASprinthookHandle.toggle,
        warn = true,
        args = false,
        desc = "Ukljucite/iskljucite sprint modul-hackove sa sprintovanjem!"
    })
    MGSA_REGISTER_COMMAND({
        name = MGSA_COMMAND_NAMES.SPECOFF,
        func = MGSASpecHack.specoff,
        warn = true,
        args = false,
        desc = "Izadjite iz speca."
    })
    MGSA_REGISTER_COMMAND({
        name = MGSA_COMMAND_NAMES.SPEC,
        func = MGSASpecHack.spec,
        warn = true,
        args = true,
        desc = "Udjite u spec."
    })
    MGSA_REGISTER_COMMAND({
        name = MGSA_COMMAND_NAMES.SET_SKIN,
        func = MGSASkin.set,
        warn = true,
        args = true,
        desc = "Postavite sebi zeljeni skin!"
    })
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.ALTC,
            func = MGSAAltChat.toggle,
            warn = false,
            args = false,
            desc = "Ukljucite/iskljucite alternativni chat."
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.BIKE,
            func = MGSAAutoBikeSprint.toggle,
            warn = true,
            args = false,
            desc = "Ukljucite/iskljucite bike tweaks-hackove sa biciklom!"
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.STATUS,
            func = MGSA_STATUS,
            warn = false,
            args = false,
            desc = "Pregledajte aktivnost promjenjivih modula!"
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.TOGGLE_OBS_MODULE,
            func = MGSAObsConnect.toggleModule,
            warn = false,
            args = false,
            desc = "Ukljucite/iskljucite SAMP-OBS modul."
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.RADAR,
            func = MGSAMiniRadar.toggle,
            warn = false,
            args = false,
            desc = "Ukljucite/iskljucite mini-radar modul."
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.AIRB,
            func = MGSAAirBreak.toggle,
            warn = true,
            args = false,
            desc = "Ukljucite/iskljucite airbreak modul-onemogucava koristenje airbreaka preko tipke "..MGSAAirBreak.getKeyCombination().text.."."
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.QT,
            func = MGSAQuickTurn.toggle,
            warn = true,
            args = false,
            desc = "Ukljucite/iskljucite QuickTurn modul!"
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.MAX_CHARGE,
            func = MGSAAutoBikeSprint.maxbjc,
            warn = true,
            args = true,
            desc = "Podesavate maksimalnu vrijednost napona prilikom skoka na biciklu."
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.SNIPERSCOPE,
            func = MGSASniperScope.toggle,
            warn = false,
            args = false,
            desc = "Ukljucujete/iskljucujete sniper scope modul - sniper scope toggle mode!"
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.OBS_HOST,
            func = MGSAObsConnect.obs_host,
            warn = false,
            args = true,
            desc = "Postavljate host za OBS konekciju!"
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.OBS_PORT,
            func = MGSAObsConnect.obs_port,
            warn = false,
            args = true,
            desc = "Postavljate port za OBS konekciju!"
        }
    )
    MGSA_REGISTER_COMMAND(
        {
            name = MGSA_COMMAND_NAMES.OBS_PW,
            func = MGSAObsConnect.obs_pw,
            warn = false,
            args = true,
            desc = "Postavljate sifru za OBS konekciju!"
        }
    )
    -------------------------
    MGSA_UPDATE()
    MGSA_SAFE(function()
        MGSARender.load()
        MGSADialog.load()
        MGSAAltChat.load()
        MGSAObsConnect.load()
        MGSAWallhack.load()
        MGSAAutoBikeSprint.load()
        MGSASprinthookHandle.load()
        MGSASpecHack.load()
        MGSACommandInput.load()
        MGSAMiniRadar.load()
        MGSAAirBreak.load()
        MGSAQuickTurn.load()
        MGSASniperScope.load()
        MGSAMsgBox.load()
        MGSA_PREPARE_LOADING_SCREEN()
    end)

    local function ll()
        sendInfoMessage(COLOR_ELECTRIC_VIOLET.."v"..MGSA_VERSION..COLOR_GOLD.." by Mikhail Elyfterov")
        sendInfoMessage("Koristite tipku Z pa ENTER za pomoc! "..COLOR_RED.."[konzola]")
        sendSuccessMessage(COLOR_PEACH.."Uspjesno ucitano "..tostring(#MGSA_LOADED_MODULES).." modula i "..tostring(#MGSA_COMMANDS).." komandi!")
        MGSAAltChat.send(
            {{
                text = "Dobrodosli u ",
                color = TURQOISE
            },
            {
                text = MGSA_PROJECT_NAME,
                color = DARK_TURQOISE
            },
            {
                text = " kolekciju esencijalnih skripti!",
                color = BRIGHT_TURQOISE
            }}
        )
        MGSAAltChat.send(
            {
                {
                    text = "Instalirana verzija: ",
                    color = LJUBICASTA
                },
                {
                    text = string.format("v%s", MGSA_VERSION),
                    color = BLUE_AS_SEA
                }
            }
        )
        MGSARender.loadingbar(5)
    end
    MGSA_PLAYER_DATA_LOAD()

    MGSA_CHRONO.task(
        1.0, function (id)
            MGSA_LOCAL_PLAYER_DATA.fps = MGSA_API.gtasaGetFPS()
        end,true
    )
    MGSA_CHRONO.task(
        2.0, function (id)
            MGSA_LOCAL_PLAYER_DATA.score = MGSA_API.sampGetLocalPlayerScore()
            MGSA_LOCAL_PLAYER_DATA.id = MGSA_API.sampGetLocalPlayerId()
        end,true
    )
    MGSA_CHRONO.task(
        1.3, function (id)
            MGSA_LOCAL_PLAYER_DATA.ping = MGSA_API.sampGetLocalPlayerPing()
        end,true
    )
    MGSA_CHRONO.task(
        3.4, function (id)
            MGSA_LOCAL_PLAYER_DATA.skin = MGSA_API.gtasaGetLocalPlayerSkinModel()
        end, true
    )
    MGSA_CHRONO.task(
        11.4, function (id)
            MGSA_LOADING_SCREEN_IFNO.render = false
            MGSARender.fadeOut()
            ll()
            MGSA_EVENTS.load()
        end, false
    )
    local mod = 1
    MGSARender.setFadeAnimationOpacity(100)
    MGSA_CHRONO.task(
        0.8, function (id)
            if not MGSA_LOADING_SCREEN_IFNO.render then
                MGSA_CHRONO.kill(id)
                return
            end
            if mod == 0 then
                MGSARender.fadeIn(0)
                mod = 1
            elseif mod == 1 then
                MGSARender.fadeOut(0)
                mod = 0
            end
        end, true
    )

    local function eh()
        if MGSA_LOADING_SCREEN_IFNO.render then return end
        if MGSA_API.gtasaIsGameMinimized() then return end
        MGSAWallhack.render()
        MGSASprinthookHandle.loop()
        MGSAAutoBikeSprint.loop()
        MGSAWallhack.update()
        MGSASpecHack.update()
        MGSAAltChat.loop()
        MGSAAltChat.update()
        MGSAAutoBikeSprint.bikeJump()
        MGSACommandInput.loop()
        MGSACommandInput.render()
        MGSAMsgBox.loop()
        MGSAMsgBox.render()
        MGSAMiniRadar.loop()
        MGSAAirBreak.loop()
        MGSAQuickTurn.loop()
        MGSASniperScope.loop()
    end

    MGSARender.fadeOut()
    introSound()
    MGSA_SAMP_VERSION = MGSA_API.sampGetClientVersionName()

    while true do
        MGSA_UPDATE()
        --
        wait(0)
        eh()
        MGSARender.loop()
        --
        MGSA_API.loop()
        MGSA_CHRONO.proc()
        MGSA_EVENTS.loop()
        --MGSA_PingAccessTest()
    end
end

local MGSA_TIPS = {
    "Koristite sisteme oprezno!",
    "Klikni `Z` pa `ENTER` da vidis sve dostupne komande!",
    "Redovno kucaj `"..MGSA_COMMAND_NAMES.RECORD_STATUS.."` komandu da vidis status snimanja.",
    "Status modula koji sacinjavaju sistem mozes provjeriti komandom `"..MGSA_COMMAND_NAMES.STATUS.."`.",
    "Sistem radara mozes ugasiti komandom `"..MGSA_COMMAND_NAMES.RADAR.."`.",
    "Mozes obustaviti konekciju sa OBS modulom komandom `"..MGSA_COMMAND_NAMES.TOGGLE_OBS_MODULE.."`.",
    "Mozes obustaviti konekciju sa Sprinthook modulom komandom `"..MGSA_COMMAND_NAMES.SPRINT.."`.",
    "Mozes obustaviti konekciju sa BikeTweaks modulom komandom `"..MGSA_COMMAND_NAMES.BIKE.."`.",
    "Pomocu komande `"..MGSA_COMMAND_NAMES.SET_SKIN.."` mozes postaviti sebi skin.",
    "Pomocu komande `"..MGSA_COMMAND_NAMES.AIRB.."` gasite/palite admin airbreak modul.",
    "Pomocu komande `"..MGSA_COMMAND_NAMES.QT.."` gasite/palite admin QuickTurn modul.",
    "Pomocu komande `"..MGSA_COMMAND_NAMES.SNIPERSCOPE.."` gasite/palite togglable sniperscope modul.",
    "Klikom na "..MGSAAirBreak.getKeyCombination().text.." palis admin airbreak rezim kretanja!"
}

function getRandomTip()
    local randomIndex = math.random(1, #MGSA_TIPS)
    return MGSA_TIPS[randomIndex]
end

MGSA_CHRONO.task(
    20.0, function (id)
        MGSAAltChat.send(
            {
                {
                    text = "Tip: ",
                    color = INDIGO
                },
                {
                    text = getRandomTip(),
                    color = BRIGHT_TURQOISE
                }
            }
        )
    end, true
)

--Ulazna funkcija bracala
function MGSA_ENTRY__()
    MGSA_DUMP_STACK("main()")
    MGSA_ENTRY()
end
