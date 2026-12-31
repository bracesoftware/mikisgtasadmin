local alignment = {
    left = 1,
    right = 2,
    center = 3,
}

local function __visibleLength(text)
    return #text:gsub("{%x%x%x%x%x%x}", "")
end

local function __align(text, where, count)
    local length = __visibleLength(text)
    local remaining = math.max(0, count - length)
    if where == alignment.right then
        return string.rep(" ", remaining)..text
    elseif where == alignment.center then
        local left = math.floor(remaining / 2)
        local right = remaining - left
        return string.rep(" ", left)..text..string.rep(" ", right)
    end
    return text..string.rep(" ", remaining)
end

local function __ralign(text, c)
    return __align(text, alignment.right, c)
end
local function __calign(text, c)
    return __align(text, alignment.center, c)
end
local function __lalign(text, c)
    return __align(text, alignment.left, c)
end

return {
    align = __align,
    ralign = __ralign,
    calign = __calign,
    lalign = __lalign,

    alignment = alignment
}