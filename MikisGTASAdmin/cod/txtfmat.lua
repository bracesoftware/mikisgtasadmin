local alignment = {
    left = 1,
    right = 2,
    center = 3,
}

local function __align(text, where, count)
    local width = renderGetFontDrawTextLength(MGSA_FONT, text)
    local remaining = math.max(0, count - width)
    if where == alignment.right then
        return string.rep(" ", math.floor(remaining / renderGetFontDrawTextLength(MGSA_FONT, " ")))..text
    elseif where == alignment.center then
        local spaceWidth = renderGetFontDrawTextLength(MGSA_FONT, " ")
        local left = math.floor(remaining / spaceWidth / 2)
        local right = math.floor(remaining / spaceWidth) - left
        return string.rep(" ", left)..text..string.rep(" ", right)
    end
    return text..string.rep(" ", math.floor(remaining / renderGetFontDrawTextLength(MGSA_FONT, " ")))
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