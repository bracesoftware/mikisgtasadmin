-- events system
local MGSA_PLAYER_EVENTS_CACHE = {
    connection = {}
}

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
    onPlayerConnect = make_event(),
    onPlayerDisconnect = make_event()
}

local function __get()
    return MGSA_PLAYER_EVENT_INFO
end

local function __loop()
    local cache = MGSA_PLAYER_EVENTS_CACHE.connection
    local maxid = MGSA_API.sampGetLargestPlayerId()

    for id = 0, maxid do
        local prev = cache[id]
        local connected = MGSA_API.sampIsPlayerConnected(id)

        if prev == nil then
            cache[id] = connected
        elseif not prev and connected then
            cache[id] = true
            MGSA_PLAYER_EVENT_INFO.onPlayerConnect.emit(id)
        elseif prev and not connected then
            cache[id] = false
            MGSA_PLAYER_EVENT_INFO.onPlayerDisconnect.emit(id)
        end
    end
end

local function __load()
    local cache = MGSA_PLAYER_EVENTS_CACHE.connection
    for id = 0, 1003 do
        cache[id] = MGSA_API.sampIsPlayerConnected(id)
    end
end

return {
    loop = __loop,
    load = __load,
    get = __get
}
