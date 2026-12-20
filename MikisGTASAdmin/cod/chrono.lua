local timers = {}
local nextId = 1

local function __task(delay, callback, repeating)
    assert(type(delay) == "number" and delay >= 0, "NE VALJANI BROJ!! -> "..tostring(delay))
    assert(type(callback) == "function", "NIJE FUNKCIJA")

    local id = nextId
    nextId = nextId + 1

    timers[id] = {
        id = id,
        delay = delay,
        callback = callback,
        repeating = repeating and true or false,
        nextRun = os.clock() + delay
    }

    return id
end

local function __kill(id)
    timers[id] = nil
end

local function __isDeadTask(id)
    return timers[id] == nil
end

local function __proc()
    if MGSA_API.gtasaIsGameMinimized() then return end
    local now = os.clock()

    local dueIds = {}
    for id, T__ in pairs(timers) do
        if now >= T__.nextRun then
            dueIds[#dueIds + 1] = id
        end
    end

    for _, id in ipairs(dueIds) do
        local T__ = timers[id]
        if T__ then
            if T__.repeating then
                T__.nextRun = T__.nextRun + T__.delay
                if T__.nextRun < now then
                    T__.nextRun = now + T__.delay
                end
            else
                timers[id] = nil
            end

            local ok, err = pcall(T__.callback, id)
            if not ok then
                print("[MGSA] Pukao task ".. id.." -> "..err)
                if T__.repeating then
                    timers[id] = nil
                end
            end
        end
    end
end

return {
    task = __task,
    kill = __kill,
    proc = __proc,
    isDead = __isDeadTask
}