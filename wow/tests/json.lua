-- Minimal JSON decoder for the offline tests only (never shipped in the addon).
-- JSON null decodes to json.null so array positions are kept.
local json = {}
json.null = setmetatable({}, { __tostring = function() return "null" end })

local sub, byte, find = string.sub, string.byte, string.find

local function skip(s, i)
    local _, e = find(s, "^[ \t\r\n]*", i)
    return e + 1
end

local decodeValue

local function decodeString(s, i)
    local parts, j = {}, i + 1
    while true do
        local c = sub(s, j, j)
        if c == '"' then return table.concat(parts), j + 1 end
        if c == "\\" then
            local n = sub(s, j + 1, j + 1)
            local map = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
            if n == "u" then
                local code = tonumber(sub(s, j + 2, j + 5), 16)
                parts[#parts + 1] = code < 128 and string.char(code) or "?"
                j = j + 6
            else
                parts[#parts + 1] = map[n]
                j = j + 2
            end
        else
            local e = find(s, '["\\]', j)
            parts[#parts + 1] = sub(s, j, e - 1)
            j = e
        end
    end
end

function decodeValue(s, i)
    i = skip(s, i)
    local c = sub(s, i, i)
    if c == "{" then
        local obj = {}
        i = skip(s, i + 1)
        if sub(s, i, i) == "}" then return obj, i + 1 end
        while true do
            local key
            key, i = decodeString(s, skip(s, i))
            i = skip(s, i) + 1 -- colon
            obj[key], i = decodeValue(s, i)
            i = skip(s, i)
            local d = sub(s, i, i)
            i = i + 1
            if d == "}" then return obj, i end
        end
    elseif c == "[" then
        local arr, n = {}, 0
        i = skip(s, i + 1)
        if sub(s, i, i) == "]" then arr.n = 0 return arr, i + 1 end
        while true do
            n = n + 1
            arr[n], i = decodeValue(s, i)
            i = skip(s, i)
            local d = sub(s, i, i)
            i = i + 1
            if d == "]" then arr.n = n return arr, i end
        end
    elseif c == '"' then
        return decodeString(s, i)
    elseif sub(s, i, i + 3) == "true" then
        return true, i + 4
    elseif sub(s, i, i + 4) == "false" then
        return false, i + 5
    elseif sub(s, i, i + 3) == "null" then
        return json.null, i + 4
    else
        local _, e = find(s, "^-?[%d%.eE+-]+", i)
        return tonumber(sub(s, i, e)), e + 1
    end
end

function json.decode(s)
    return (decodeValue(s, 1))
end

function json.readFile(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return json.decode(s)
end

return json
