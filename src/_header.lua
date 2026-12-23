-- RajaSHub.lua (generated from modular source)
-- Build with: node rajashub/build.mjs
-- Tabs: AUTO FISHING | AUTO BUYSHOP | AUTO ROTASI | AUTO PNB (Custom Grid Farm + Auto Magnet) | AUTO DIRTFARM

local __MODULES = {}
local __CACHE = {}
local function __require(name)
    if __CACHE[name] ~= nil then return __CACHE[name] end
    local factory = __MODULES[name]
    assert(type(factory) == 'function', 'Missing module: ' .. tostring(name))
    local res = factory()
    __CACHE[name] = res
    return res
end
