local alignment = {
    left = 1,
    right = 2,
    center = 3,
}

local function __align(text, where, count)
    text = tostring(text or "")
    count = tonumber(count) or 0

    local tabWidth = renderGetFontDrawTextLength(MGSA_FONT, "\t")
    if not tabWidth or tabWidth <= 0 then
        return text
    end

    local width = renderGetFontDrawTextLength(MGSA_FONT, text)
    local remaining = math.max(0, count - width)
    local tabs = math.floor(remaining / tabWidth)

    if where == alignment.right then
        return string.rep("\t", tabs) .. text
    elseif where == alignment.center then
        local left = math.floor(tabs / 2)
        local right = tabs - left
        return string.rep("\t", left) .. text .. string.rep("\t", right)
    end

    return text .. string.rep("\t", tabs)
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
