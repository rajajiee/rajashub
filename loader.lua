-- RajaSHub loader v2.5.0. DIBUAT OTOMATIS oleh build.mjs dari loader.template.lua.
-- Cara pakai di executor:
--   loadstring(game:HttpGet("<BASE>loader.lua"))()
local BASE = "https://raw.githubusercontent.com/rajajiee/rajashub/main/"
local RELEASE = "1975bacd54f1cf30ff57"
local FILE = { path = "releases/1975bacd54f1cf30ff57/main.lua", size = 544694, sum = 4107397014 }

-- Adler-32, harus sama persis dengan versi di build.mjs.
local function adler32(text)
    local a, b = 1, 0
    for i = 1, #text, 4096 do
        local bytes = { text:byte(i, math.min(i + 4095, #text)) }
        for j = 1, #bytes do
            a = (a + bytes[j]) % 65521
            b = (b + a) % 65521
        end
    end
    return b * 65536 + a
end
local function valid(text)
    return type(text) == "string" and #text == FILE.size and adler32(text) == FILE.sum
end

local DIR = "RajaSHub/cache/" .. RELEASE
local CACHED = DIR .. "/main.lua"
local canCache = type(isfile) == "function" and type(readfile) == "function"
    and type(writefile) == "function" and type(makefolder) == "function" and type(isfolder) == "function"

local source
if canCache and isfile(CACHED) then
    local text = readfile(CACHED)
    if valid(text) then source = text end
end
if not source then
    local ok, text = pcall(function() return game:HttpGet(BASE .. FILE.path) end)
    assert(ok, "Download gagal: " .. tostring(text))
    assert(valid(text), "File hasil download tidak cocok (rusak atau belum ter-update). Coba lagi sebentar.")
    source = text
    if canCache then
        pcall(function()
            for _, f in ipairs({ "RajaSHub", "RajaSHub/cache", DIR }) do
                if not isfolder(f) then makefolder(f) end
            end
            writefile(CACHED, text)
        end)
    end
end

local chunk, problem = loadstring(source, "RajaSHub")
assert(chunk, problem)
return chunk()
