-- loader-local.lua: jalankan dari file lokal (tanpa GitHub).
-- Salin dist/RajaSHub.lua ke workspace executor sebagai RajaSHub/main.lua
local PATH = "RajaSHub/main.lua"
assert(type(isfile) == "function" and type(readfile) == "function", "Executor tidak punya isfile/readfile.")
assert(isfile(PATH), "File " .. PATH .. " belum ada di workspace executor.")
local chunk, problem = loadstring(readfile(PATH), "RajaSHub")
assert(chunk, problem)
return chunk()
