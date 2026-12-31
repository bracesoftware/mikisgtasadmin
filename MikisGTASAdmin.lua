--Miki's GTASAdmin
-- Collection of essential scripts
MGSA_MOONLOADER = require("moonloader")
MGSA_MEMORY = require("memory")
MGSA_FFI = require("ffi")
MGSA_BIT = rawget(_G, "bit")
if not MGSA_BIT then
    local ok, res = pcall(require, "bit")
    if ok then
        MGSA_BIT = res
    end
end
MGSA_BASE64 = require("base64")
MGSA_WEBSOCKET = require("websocket")

--API MODULES

if (
    not MGSA_MOONLOADER or
    not MGSA_MEMORY or
    not MGSA_FFI or
    not MGSA_BIT or
    not MGSA_BASE64 or
    not MGSA_WEBSOCKET
) then
    print("Neki od modula nije ucitan!")
end

local MGSA_GITHUB = {
    BASE_URL = "https://mikisgtasadmin.zukanoviceltarik.workers.dev/",--"https://bracesoftware.github.io/mikisgtasadmin/",
    VERSION = "version.lua",
    MANIFEST = "manifest.lua",
    UPDATE = "update.lua"
}
local MGSA_ROOT = getWorkingDirectory() .. "\\MikisGTASAdmin\\"
local MGSA_FILES = nil

------------------------------------------

local function MGSA_Download(url, pp)
    local path = pp:gsub("/", "\\")
    local folder = path:match("^(.*)\\[^\\]+$")

    if folder then
        createDirectory(folder)
    end

    print("[MGSA] DOWNLOAD URL: " .. url)
    print("[MGSA] DOWNLOAD PATH: " .. path)

    local finished = false
    local success = false

    os.remove(path)

    downloadUrlToFile(url, path, function(id, status)
        print("MGSA Download -> id -> "..tostring(id))
        print("MGSA Download -> status -> "..tostring(status))
        if status == 6 then
            finished = true
            success = true
        elseif status < 0 then
            finished = true
            success = false
        end
    end)

    local timeout = os.clock() + 90

    while not finished and os.clock() < timeout do
        wait(100)
    end

    if not finished then
        print("[MGSA] DOWNLOAD TIMEOUT: " .. path)
        return false
    end

    if not success then
        print("[MGSA] DOWNLOAD FAILED: " .. path)
        return false
    end

    local fileTimeout = os.clock() + 5

    while not doesFileExist(path) and os.clock() < fileTimeout do
        wait(100)
    end

    if not doesFileExist(path) then
        print("[MGSA] FAJL NIJE KREIRAN: " .. path)
        return false
    end

    return true
end

------------------------------------------

function main()
    local updater = MGSA_Download(
        MGSA_GITHUB.BASE_URL.."MikisGTASAdmin/"..MGSA_GITHUB.UPDATE,
        MGSA_ROOT..MGSA_GITHUB.UPDATE
    )
    if updater then
        dofile(MGSA_ROOT..MGSA_GITHUB.UPDATE)
    else
        print("Nije moguce skinuti updater!")
    end

    local ok, res = pcall(MGSA_Update,MGSA_GITHUB,MGSA_ROOT,MGSA_Download)
    if not ok or not res then
        print("[MGSA] UPDATE NIJE ZAVRSEN! ENTRY SE NECE POKRENUTI -> "..tostring(res))
        return
    end

    local entry = MGSA_ROOT .. "cod/entry.lua"
    print("Pokusavamo otvoriti: " .. entry)
    if doesFileExist(entry) then
        local chunk, loadErr = loadfile(entry)
        if not chunk then
            print("[MGSA] LOADFILE ERROR: " .. tostring(loadErr))
            return
        end

        local crashLog = io.open(getWorkingDirectory() .. "\\mgsa_crash.txt", "w")
        debug.sethook(function(event)
            if not crashLog then return end
            local info = debug.getinfo(2, "Sl")
            if info then
                crashLog:write(event .. " " .. tostring(info.short_src) .. ":" .. tostring(info.currentline) .. "\n")
                crashLog:flush()
            end
        end, "c")

        local okEntry, runErr = xpcall(chunk, function(err)
            return debug.traceback(tostring(err), 2)
        end)

        debug.sethook()
        if crashLog then crashLog:close() end

        if not okEntry then
            print("[MGSA] ENTRY TRACEBACK:\n" .. tostring(runErr))
            return
        end

        print("[MGSA] GTASADMIN UCITAN!")
        if type(MGSA_ENTRY__) == "function" then
            MGSA_ENTRY__()
        end
    else
        print("[MGSA] ULAZNI ENTRY FAJL NIJE DOSTUPAN!")
    end
end