local alignment = {
    left = 1,
    right = 2,
    center = 3,
}

local function __stripColors(text)
    return (text:gsub("{%x%x%x%x%x%x}", ""))
end

local function __textWidth(text)
    return renderGetFontDrawTextLength(
        MGSA_FONT,
        __stripColors(text)
    )
end

local spaceWidth = 0
local delimiter = "\t"

function MGSA_SetSpaceWidth()
    spaceWidth = __textWidth(" ")
end

local function __padding(width)
    if not spaceWidth or spaceWidth <= 0 then
        return ""
    end
    return string.rep(
        delimiter, math.max(
            0,
            math.floor(width / spaceWidth + 0.5)
        )
    )
end

local function __align(text, where, count)
    text = tostring(text or "")
    count = __textWidth(string.rep(delimiter, count))
    local width = __textWidth(text)
    local remaining = math.max(0, count - width)
    if remaining <= 0 then
        return text
    end
    if where == alignment.right then
        return __padding(remaining) .. text
    elseif where == alignment.center then
        local left = remaining / 2
        local right = remaining - left
        return __padding(left)..text..__padding(right)
    end
    return text..__padding(remaining)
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