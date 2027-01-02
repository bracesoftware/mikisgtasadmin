--provjerava validnost pointera
local function __0(pointer)
    return pointer ~= nil and pointer ~= MGSA_FFI.NULL
end
--vraca verziju
local function __1()
    if not MGSA_SAMP_API or
       type(MGSA_SAMP_API.GetSAMPVersion) ~= "function" then
        return nil
    end

    local ok, version = pcall(MGSA_SAMP_API.GetSAMPVersion)

    if not ok then
        return nil
    end

    return version
end
--validan pointer, rf argument oznacava ref func
local function __2(rf)
    if type(rf) ~= "function" then
        return nil
    end

    local ok, pointer = pcall(rf)

    if not ok or not __0(pointer) then
        return nil
    end

    if __1() == 3 then
        local derefOk, object = pcall(function()
            return pointer[0]
        end)

        if not derefOk or not __0(object) then
            return nil
        end

        return object
    end

    return pointer
end
--Salje SAMP poruku u chat.
function MGSA_SAMPMSG(text)
    local chat = __2(MGSA_CChat.RefChat)
    print("MGSA_SAMPMSG: "..text)
    text = "{1d8fa1}[Miki's GTASAdmin]: {97d4de}"..text
    pcall(function (t)
        chat:AddEntry(8, t, "", 0xffffffff,0xffffffff)
    end, text)

end
local MGSA_CODE_DIR = "cod"
local MGSA_RESOURCE_DIR = "res"
--Pokrece azuriranje kompletnog sistema!
local function FINALIZE_UPDATE(githubinf,roooooot,downfunc,VERSION_ON_SERVER)
    local mainfile = "MikisGTASAdmin.lua"
    local tempFile = roooooot ..MGSA_CODE_DIR.."/".. mainfile .. ".tmp"
    local mainPath = getWorkingDirectory() .. "\\" .. mainfile

    local ah = downfunc(
        githubinf.BASE_URL .. mainfile,
        tempFile
    )

    local entryUpdated = false

    if ah then
        os.remove(mainPath)

        local renamed = os.rename(tempFile, mainPath)

        if renamed then
            MGSA_SAMPMSG("Uspjesno azuriran boot fajl.")
            entryUpdated = true
        else
            MGSA_SAMPMSG("Nije moguce zamijeniti glavni fajl.")
        end
    else
        MGSA_SAMPMSG("Nije uspesno azuriran glavni fajl.")
    end

    MGSA_SAMPMSG("Update modula uspjesno zavrsen!")
    if entryUpdated then
        local file = io.open(roooooot .. MGSA_CODE_DIR.."/"..githubinf.VERSION, 'w')
        if file then
            file:write("return '"..VERSION_ON_SERVER.."'")
            file:close()
            MGSA_SAMPMSG("Uspjesno zapisana informacija o verziji: "..VERSION_ON_SERVER)
        end
    end
    MGSA_SAMPMSG("Ukoliko primecujete probleme, ponovno pokrenite GTA-SAMP!")
end
function MGSA_Update(githubinf,roooooot,downfunc)
    createDirectory(roooooot)
    createDirectory(roooooot..MGSA_CODE_DIR.."/")
    createDirectory(roooooot..MGSA_RESOURCE_DIR.."/")
    local ok
    local result

    local APICORE_FILE = "apicore.lua"
    local APICORE_DEST = roooooot.."/"..APICORE_FILE
    MGSA_SAMP_API = nil
    local apidownloaded = downfunc(
        githubinf.BASE_URL.."MikisGTASAdmin/"..APICORE_FILE,
        APICORE_DEST
    )

    if not apidownloaded then
        print("JEBEM TE U GUZICU!!!")
        return true
    end

    ok, MGSA_SAMP_API = pcall(dofile,APICORE_DEST)
    if not ok then
        print("FINALIZACIJA UPDATEA! API GRESKA!!!!!")
        FINALIZE_UPDATE(githubinf,roooooot,downfunc,"nil")
        return false
    end

    local lmaoxd = MGSA_SAMP_API.GetSAMPVersionIdentifier()

    MGSA_CNetGame = MGSA_SAMP_API.require("CNetGame", true)
    MGSA_CInput = MGSA_SAMP_API.require("CInput", true)
    MGSA_CRemotePlayer = MGSA_SAMP_API.require("CRemotePlayer", true)
    MGSA_CPed = MGSA_SAMP_API.require("CPed", true)
    MGSA_CPlayerPool = MGSA_SAMP_API.require("CPlayerPool", true)
    MGSA_CChat = MGSA_SAMP_API.require("CChat", true)
    MGSA_CDialog = MGSA_SAMP_API.require("CDialog", true)
    MGSA_UUID = MGSA_SAMP_API.require("uuid")
    MGSA_SHA = MGSA_SAMP_API.require("sha")
    MGSA_CGame = MGSA_SAMP_API.require("CGame", true)

    print("[MGSA] PROVJERAVAM AZURIRANJA...")
    MGSA_SAMPMSG("Provjeravam azuriranja...")
    MGSA_SAMPMSG("Detektirana SAMP verzija: "..lmaoxd)

    local VERSION_NOW = "-"
    local VERSION_ON_SERVER = "--"

    ok, result = pcall(dofile, roooooot ..MGSA_CODE_DIR.."/".. githubinf.VERSION)
    if ok and type(result) == "string" then
        VERSION_NOW = result
    end

    print("Trenutna verzija: v"..VERSION_NOW)
    print("SKIDAM INFORMACIJE O NAJNOVIJOJ VERZIJI")
    MGSA_SAMPMSG("Skidam informacije o novom azuriranju!")
    MGSA_SAMPMSG("Preuzeto: monoliticni SAMP API")
    local tmpver = roooooot ..MGSA_CODE_DIR.."/".. githubinf.VERSION .. ".tmp"
    local ver = downfunc(
        githubinf.BASE_URL.."MikisGTASAdmin/".. MGSA_CODE_DIR.."/"..githubinf.VERSION,
        tmpver
    )

    if not ver then
        MGSA_SAMPMSG("Nije moguce preuzeti informacije o verziji!")
        return false
    end

    ok, result = pcall(dofile, tmpver)
    if ok and type(result) == "string" then
        VERSION_ON_SERVER = result
    end

    os.remove(tmpver)

    if VERSION_ON_SERVER == VERSION_NOW then
        MGSA_SAMPMSG("Nema novih azuriranja!")
        return true
    end

    MGSA_SAMPMSG("Novi update: " .. VERSION_ON_SERVER)
    MGSA_SAMPMSG("Pokrecem azuriranje...")

    MGSA_SAMPMSG("Skidanje manifesta...")
    local manifest = downfunc(
        githubinf.BASE_URL.."MikisGTASAdmin/"..MGSA_CODE_DIR.."/"..githubinf.MANIFEST,
        roooooot ..MGSA_CODE_DIR.."/".. githubinf.MANIFEST
    )

    if not manifest then
        MGSA_SAMPMSG("Nije moguce preuzeti manifest!")
        return false
    end

    ok, result = pcall(dofile, roooooot ..MGSA_CODE_DIR.."/".. githubinf.MANIFEST)

    if not ok or type(result) ~= "table" then
        MGSA_SAMPMSG("Nije moguce preuzeti azuriranje: manifest ne postoji!")
        return false
    end

    local AUTOUPDATE_FILE_NAME = "autoupdate.lua"
    local autoupdateFile = downfunc(
        githubinf.BASE_URL.."MikisGTASAdmin/"..MGSA_CODE_DIR.."/"..AUTOUPDATE_FILE_NAME,
        roooooot..MGSA_CODE_DIR.."/"..AUTOUPDATE_FILE_NAME
    )
    if not autoupdateFile then
        MGSA_SAMPMSG("Nije moguce preuzeti informacije o mogucnosti azuriranja!")
        return false
    end
    local kk
    ok, kk = pcall(dofile, roooooot .. MGSA_CODE_DIR.."/"..AUTOUPDATE_FILE_NAME)
    if not ok or type(kk) ~= "boolean" then
        MGSA_SAMPMSG("Preuzete nevaljane informacije sa servera!")
        MGSA_SAMPMSG("Pokusajte pokrenuti igru ponovo...")
        return false
    end
    if not kk then
        MGSA_SAMPMSG("Trenutno je automatsko azuriranje onemoguceno!")
        return true
    else
        MGSA_SAMPMSG("Automatsko azuriranje je ukljuceno!")
    end

    MGSA_FILES = result

    for _, file in ipairs(MGSA_FILES) do

        local rrr = file:gsub(
            "^MikisGTASAdmin/", ""
        )

        local dd = rrr:match("^(.*)/[^/]+$")

        if dd then
            local cc = roooooot

            for folder in dd:gmatch("[^/]+") do
                cc = cc .. folder .. "\\"
                createDirectory(cc)
            end
        end

        local d = roooooot..rrr:gsub("/", "\\")

        local tt = d .. ".tmp"

        MGSA_SAMPMSG("Skidanje: " .. rrr)


        if not downfunc(
            githubinf.BASE_URL..file:gsub("/","\\"),
            tt
        ) then
            os.remove(tt)

            MGSA_SAMPMSG("Greska: " .. rrr)
            return false
        end

        local check = io.open(tt, "rb")

        if not check then
            MGSA_SAMPMSG("Fajl nije pronadjen: " .. tt)
            return false
        end

        local size = check:seek("end")
        check:close()

        if not size or size == 0 then
            os.remove(tt)

            MGSA_SAMPMSG("Prazan fajl: " .. rrr)
            return false
        end

        os.remove(d)
        local rr, ee = os.rename(tt,d)

        if not rr then
            print("[MGSA] RENAME ERROR: " .. tostring(ee))
            print("[MGSA] TEMP: " .. tt)
            print("[MGSA] DEST: " .. d)
            MGSA_SAMPMSG("Greska: "..tostring(ee)..'->'..tt..'->'..d)
            return false
        end

        MGSA_SAMPMSG("Instalirano: " .. rrr)
    end

    FINALIZE_UPDATE(githubinf,roooooot,downfunc,VERSION_ON_SERVER)
    return true
end