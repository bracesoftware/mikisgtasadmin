-- events system
local MGSA_PLAYER_EVENTS_CACHE = {
    connection = {},
    alive = {},
    streamed = {},
    waskilled = {},
    afk = {},
    chardead = {},
    inveh = {}
}

local LOADED = false

local function make_event()
    local ev = {
        Handlers = {}
    }

    function ev.add(fn)
        if type(fn) == "function" then
            table.insert(ev.Handlers, fn)
        end
    end

    function ev.remove(fn)
        for i = #ev.Handlers, 1, -1 do
            if ev.Handlers[i] == fn then
                table.remove(ev.Handlers, i)
            end
        end
    end

    function ev.emit(...)
        for i = 1, #ev.Handlers do
            local ok, err = pcall(ev.Handlers[i], ...)
            if not ok then
                print("[MGSA EventErr] " .. tostring(err))
            end
        end
    end

    return ev
end

local MGSA_PLAYER_EVENT_INFO = {
    sampOnPlayerConnect = make_event(),
    sampOnPlayerDisconnect = make_event(),
    sampOnPlayerDeath = make_event(),
    sampOnPlayerFoundOnServer = make_event(),
    sampOnPlayerSpawnAfterDeath = make_event(),
    sampOnPlayerStreamIn = make_event(),
    sampOnPlayerStreamOut = make_event(),
    sampOnPlayerPossiblyPause = make_event(),
    sampOnPlayerResume = make_event(),
    gtasaOnCharDeath = make_event(),
    sampOnPlayerEnterVehicle = make_event(),
    sampOnPlayerExitVehicle = make_event(),
}

local function __get()
    return MGSA_PLAYER_EVENT_INFO
end

local connection = MGSA_PLAYER_EVENTS_CACHE.connection
local alive = MGSA_PLAYER_EVENTS_CACHE.alive
local streamed = MGSA_PLAYER_EVENTS_CACHE.streamed
local waskilled = MGSA_PLAYER_EVENTS_CACHE.waskilled
local afk = MGSA_PLAYER_EVENTS_CACHE.afk
local chardead = MGSA_PLAYER_EVENTS_CACHE.chardead
local inveh = MGSA_PLAYER_EVENTS_CACHE.inveh
local CONNECTIONS_HANDLED = false
local eventfuncs_idx = 1
local EVENTFUNCS = {
    function (id, cc)
        local prev = connection[id]
        if prev == nil then
            connection[id] = cc
        elseif not prev and cc then
            connection[id] = true
            alive[id] = nil
            streamed[id] = nil
            waskilled[id] = nil
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerConnect.emit(id)
            CONNECTIONS_HANDLED = true
        elseif prev and not cc then
            connection[id] = false
            alive[id] = nil
            streamed[id] = nil
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerDisconnect.emit(id)
            CONNECTIONS_HANDLED = true
        end
    end,
    function(id, cc)
        if not cc or not streamed[id] then
            alive[id] = nil
            return
        end
        local ok, health = MGSA_API.sampGetPlayerHealthComplex(id)
        if not ok then
            alive[id] = nil
            return
        end
        local alivenow = health > 0
        local wasalive = alive[id]
        alive[id] = alivenow
        if wasalive == nil then return end

        if wasalive and not alivenow then
            waskilled[id] = true
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerDeath.emit(id)
        elseif not wasalive and alivenow then
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerSpawnAfterDeath.emit(id)
            waskilled[id] = false
        end
    end,
    function(id, cc)
        if not cc then
            streamed[id] = nil
            alive[id] = nil
            return
        end

        local ok, ped = MGSA_API.sampGetCharHandleBySampPlayerId(id)
        local wasstreamed = streamed[id]
        streamed[id] = ok
        if ok and not wasstreamed then
            alive[id] = nil
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerStreamIn.emit(id, ped)
        elseif not ok and wasstreamed then
            alive[id] = nil
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerStreamOut.emit(id)
            if waskilled[id] then
                waskilled[id] = false
                MGSA_PLAYER_EVENT_INFO.sampOnPlayerSpawnAfterDeath.emit(id)
            end
        end
    end,
    function (id,cc)
        if not cc or not streamed[id] then
            afk[id] = nil
            return
        end
        local isafk = MGSA_API.sampIsPlayerPossiblyAwayFromPool(id)
        local prev = afk[id]
        if isafk and not prev then
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerPossiblyPause.emit(id)
            afk[id] = true
        elseif not isafk and prev then
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerResume.emit(id)
            afk[id] = false
        end
    end,
    function (id,cc)
        if not cc or not streamed[id] then
            chardead[id] = nil
            inveh[id] = nil
            return
        end
        local ok, ped = MGSA_API.sampGetCharHandleBySampPlayerId(id)
        if not ok then
            chardead[id] = nil
            inveh[id] = nil
            return
        end
        local isdead = MGSA_API.gtasaIsCharDead(ped)
        local prev = chardead[id]
        if isdead and not prev then
            chardead[id] = true
            MGSA_PLAYER_EVENT_INFO.gtasaOnCharDeath.emit(id)
        elseif not isdead and prev then
            chardead[id] = false
        end
        --
        local isinveh = MGSA_API.gtasaIsCharInAnyVehicle(ped)
        prev = inveh[id]
        if isinveh and not prev then
            inveh[id] = true
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerEnterVehicle.emit(id)
        elseif not isinveh and prev then
            inveh[id] = false
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerExitVehicle.emit(id)
        end
    end
}

local LARGEST_PLAYER_ID = 0
local function __loop()
    if not LOADED then return end
    local maxid = MGSA_API.sampGetLargestPlayerId()
    if maxid > LARGEST_PLAYER_ID then
        LARGEST_PLAYER_ID = maxid
    end
    eventfuncs_idx = eventfuncs_idx + 1
    if eventfuncs_idx > #EVENTFUNCS then
        eventfuncs_idx = 1
    end
    local func = EVENTFUNCS[eventfuncs_idx]
    for id = 0, LARGEST_PLAYER_ID do
        local cc = MGSA_API.sampIsPlayerConnected(id)
        func(id, cc)
    end
    if CONNECTIONS_HANDLED then
        CONNECTIONS_HANDLED = false
        LARGEST_PLAYER_ID = MGSA_API.sampGetLargestPlayerId()
    end
end

local function __load()
    if LOADED then return end
    for id = 0, 1003 do
        local cc = MGSA_API.sampIsPlayerConnected(id)
        connection[id] = cc
        alive[id] = nil
        streamed[id] = nil
        waskilled[id] = nil
        afk[id] = nil
        chardead[id] = nil
        inveh[id] = nil
        if cc then
            local ok, ped = MGSA_API.sampGetCharHandleBySampPlayerId(id)
            streamed[id] = ok
            if ok then
                local valid, health = MGSA_API.sampGetPlayerHealthComplex(id)
                if valid then
                    alive[id] = health > 0
                end
            end
            MGSA_PLAYER_EVENT_INFO.sampOnPlayerFoundOnServer.emit(id)
        end
    end
    LOADED = true
end

return {
    loop = __loop,
    load = __load,
    get = __get
}
