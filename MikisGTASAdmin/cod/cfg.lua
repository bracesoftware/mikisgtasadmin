local settingsPath = getWorkingDirectory() .. '\\settings\\'

os.execute('mkdir "' .. settingsPath .. '" 2>nul')

local function getPath(n)
    return settingsPath..n..'.cfg'
end

local function saveValue(name, value)
    local f = io.open(getPath(name), 'w')
    if not f then return false end
    f:write(tostring(value))
    f:close()
    return true
end

local function loadValue(name, default)
    local f = io.open(getPath(name), 'r')
    if not f then return default end
    local value = f:read('*a')
    f:close()
    if value == nil or value == '' then
        return default
    end
    return value
end

local function __saveBoolean(name, value)
    return saveValue(name, value and 'true' or 'false')
end

local function __loadBoolean(name, default)
    local value = loadValue(name, default == nil and 'false' or (default and 'true' or 'false'))
    return value == 'true'
end

local function __saveInteger(name, value)
    return saveValue(name, math.floor(value))
end

local function __loadInteger(name, default)
    local value = tonumber(loadValue(name, default or 0))
    return value and math.floor(value) or (default or 0)
end

local function __saveNumber(name, value)
    return saveValue(name, value)
end

local function __loadNumber(name, default)
    return tonumber(loadValue(name, default or 0)) or (default or 0)
end

local function __saveString(name, value)
    return saveValue(name, value)
end

local function __loadString(name, default)
    return loadValue(name, default or '')
end

return {
    saveInteger = __saveInteger,
    loadInteger = __loadInteger,
    saveBoolean = __saveBoolean,
    loadBoolean = __loadBoolean,
    saveNumber = __saveNumber,
    loadNumber = __loadNumber,
    saveString = __saveString,
    loadString = __loadString,
}