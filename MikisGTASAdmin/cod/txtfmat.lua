local alignment = {
    left = 1,
    right = 2,
    center = 3,
}

local function __align(text, where, count)
    text = string.sub(text, 1, count)
    local remaining = count - #text
    if where == alignment.right then
        return string.rep(" ", remaining) .. text
    elseif where == alignment.center then
        local left = math.floor(remaining / 2)
        local right = remaining - left

        return string.rep(" ", left) .. text .. string.rep(" ", right)
    end
    return text .. string.rep(" ", remaining)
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