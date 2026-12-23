-- ClientAdapter.luau
-- Verified Growblox Client API bridge. Uses only real APIs observed in Growblox.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local CoreGui = game:GetService("CoreGui")

local ClientAdapter = {}
ClientAdapter.__index = ClientAdapter

ClientAdapter.IDS = {
    MAIN_DOOR = 6,
    BEDROCK = 8,
    GEMS = 112,
}

function ClientAdapter.new(logger, errorHandler)
    local self = setmetatable({}, ClientAdapter)
    self.logger = logger
    self.errorHandler = errorHandler

    self.world = nil
    self.st = nil
    self.net = nil
    self.fishingCfg = nil
    self.mobileCtrl = nil
    self.gemsUI = nil

    self.inputActive = false
    self.inputState = { left = false, right = false, jump = false, down = false }
    self._inputHooked = false
    self._origMobileDir = nil
    self._origMobileJump = nil
    self._origWorldMenuIsDown = nil
    self._blockedNavEdges = {}

    self._alive = true
    self._connections = {}
    self._eventListeners = {
        FishState = {},
        FishCast = {},
        WorldClosed = {},
        InventoryChanged = {},
        CatchMessage = {},
        ConnectionChanged = {},
    }
    self._invChangedConn = nil
    self._origConsole = nil
    self._origBubble = nil
    self._wrappedInvUI = nil

    self:_setupIdentity()
    return self
end

function ClientAdapter:_setupIdentity()
    local setId = (type(setthreadidentity) == "function" and setthreadidentity)
        or (type(setidentity) == "function" and setidentity)
        or (type(setthreadcontext) == "function" and setthreadcontext)
        or nil
    local getId = (type(getthreadidentity) == "function" and getthreadidentity)
        or (type(getidentity) == "function" and getidentity)
        or (type(getthreadcontext) == "function" and getthreadcontext)
        or nil

    self.callAtGameIdentity = function(fn, ...)
        if type(fn) ~= "function" then
            return false, "Invalid function"
        end
        local okPrev, prevId = false, nil
        if getId then
            okPrev, prevId = pcall(getId)
        end
        if setId then
            pcall(setId, 2)
        end
        local r1, r2, r3, r4 = pcall(fn, ...)
        if setId then
            pcall(setId, (okPrev and type(prevId) == "number" and prevId >= 6) and prevId or 8)
        end
        return r1, r2, r3, r4
    end
end

function ClientAdapter:_getGlobalEnv()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    return _G
end

function ClientAdapter:connect()
    if type(filtergc) ~= "function" then
        return false, "Executor missing filtergc"
    end

    local world = filtergc("table", { Keys = { "spliceSeed", "ride", "dropList" } }, true)
    local net = filtergc("table", { Keys = { "call", "move", "CALLS" } }, true)
    local fishingCfg = filtergc("table", { Keys = { "BAITS", "RODS", "WATER_BUCKET" } }, true)
    local mobileCtrl = filtergc("table", { Keys = { "dir", "jumping", "punching", "setScale" } }, true)
    local gemsUI = filtergc("table", { Keys = { "addGems", "setGems" } }, true)

    if not world then
        return false, "Growblox world table not found"
    end

    local st
    if type(debug) == "table" and type(debug.getupvalue) == "function" then
        for _, fn in ipairs({ world.goTo, world.ride, world.backpackNow }) do
            if type(fn) == "function" then
                local ok, u1 = pcall(debug.getupvalue, fn, 1)
                if ok and type(u1) == "table" and rawget(u1, "Items") then
                    st = u1
                    break
                end
            end
        end
    end

    if not st then
        return false, "Growblox MainClient state not found"
    end

    self.world = world
    self.st = st
    self.net = net
    self.fishingCfg = fishingCfg
    self.mobileCtrl = mobileCtrl
    self.gemsUI = gemsUI

    self:_attachEventHub()
    self:_attachInvHooks()
    self:_attachConnectionMonitor()

    return true
end

function ClientAdapter:_attachEventHub()
    local env = self:_getGlobalEnv()
    local hub = env.__RajaSHubEventHub
    if type(hub) ~= "table" then
        hub = {
            registered = false,
            activeAdapter = nil,
        }
        env.__RajaSHubEventHub = hub
    end
    hub.activeAdapter = self

    if not hub.registered and self.world and type(self.world.on) == "function" then
        hub.registered = true
        self.world.on("FishState", function(x, y, state)
            local ad = hub.activeAdapter
            if ad and ad._alive then
                ad:_dispatch("FishState", x, y, state)
            end
        end)
        self.world.on("FishCast", function(userId, x, y, state, baitId)
            local ad = hub.activeAdapter
            if ad and ad._alive then
                ad:_dispatch("FishCast", userId, x, y, state, baitId)
            end
        end)
        self.world.on("WorldClosed", function(reason)
            local ad = hub.activeAdapter
            if ad and ad._alive then
                ad:_dispatch("WorldClosed", reason)
            end
        end)
    end
end

function ClientAdapter:_attachInvHooks()
    if self._invChangedConn then
        pcall(function() self._invChangedConn:Disconnect() end)
        self._invChangedConn = nil
    end

    if self.st and self.st.inv and self.st.inv.changed and self.st.inv.changed.Event then
        self._invChangedConn = self.st.inv.changed.Event:Connect(function()
            if self._alive then
                self:_dispatch("InventoryChanged")
            end
        end)
        table.insert(self._connections, self._invChangedConn)
    end

    local invUI = self.st and self.st.invUI
    if type(invUI) == "table" and self._wrappedInvUI ~= invUI then
        self._wrappedInvUI = invUI
        if type(invUI.console) == "function" then
            local origConsole = invUI.console
            self._origConsole = origConsole
            invUI.console = function(msg, ...)
                if self._alive then
                    self:_dispatch("CatchMessage", "console", tostring(msg or ""))
                end
                return origConsole(msg, ...)
            end
        end
        if type(invUI.bubble) == "function" then
            local origBubble = invUI.bubble
            self._origBubble = origBubble
            invUI.bubble = function(msg, ...)
                if self._alive then
                    self:_dispatch("CatchMessage", "bubble", tostring(msg or ""))
                end
                return origBubble(msg, ...)
            end
        end
    end
end

function ClientAdapter:_attachConnectionMonitor()
    pcall(function()
        local conn = GuiService.ErrorMessageChanged:Connect(function(msg)
            if self._alive then
                self:_dispatch("ConnectionChanged", "GuiError", tostring(msg or ""))
            end
        end)
        table.insert(self._connections, conn)
    end)
end

function ClientAdapter:on(eventName, cb)
    local list = self._eventListeners[eventName]
    if not list or type(cb) ~= "function" then
        return function() end
    end
    table.insert(list, cb)
    return function()
        for i, fn in ipairs(list) do
            if fn == cb then
                table.remove(list, i)
                break
            end
        end
    end
end

function ClientAdapter:_dispatch(eventName, ...)
    local list = self._eventListeners[eventName]
    if not list then return end
    for i = 1, #list do
        local fn = list[i]
        if type(fn) == "function" then
            local ok, err = pcall(fn, ...)
            if not ok and self.logger then
                self.logger:log("WARN", "Event listener error (" .. eventName .. "): " .. tostring(err))
            end
        end
    end
end

function ClientAdapter:isWorldConnected()
    local w = self.world
    if not w or not self.st then
        return false, "Adapter not connected"
    end
    if self:hasRobloxDisconnectPrompt() then
        return false, "Roblox disconnect prompt active"
    end
    local name = tostring(w.name or "")
    if name == "" or type(w.fg) ~= "table" or type(w.bg) ~= "table" then
        return false, "Not inside a world"
    end
    return true, name
end

function ClientAdapter:hasRobloxDisconnectPrompt()
    local ok, errCode = pcall(function()
        return GuiService:GetErrorCode()
    end)
    if ok and errCode and errCode ~= Enum.ConnectionError.OK then
        return true
    end
    local okPrompt, hasPrompt = pcall(function()
        local pg = CoreGui:FindFirstChild("RobloxPromptGui")
        local overlay = pg and pg:FindFirstChild("promptOverlay")
        if overlay and overlay:FindFirstChild("ErrorPrompt") then
            return true
        end
        return false
    end)
    return okPrompt and hasPrompt == true
end

function ClientAdapter:getWorldName()
    return self.world and tostring(self.world.name or "") or ""
end

function ClientAdapter:enterWorld(worldName)
    if type(worldName) ~= "string" or worldName == "" then
        return false, "Target world name empty"
    end
    if not self.world or type(self.world.enter) ~= "function" then
        return false, "world.enter API unavailable"
    end
    local ok, res, msg = self.callAtGameIdentity(self.world.enter, worldName)
    if not ok then
        return false, tostring(res)
    end
    if res == false then
        return false, tostring(msg or "Failed to enter world")
    end
    return true, "Entered " .. worldName
end

function ClientAdapter:isFishingApiReady()
    local w = self.world
    return w ~= nil
        and type(w.fishing) == "table"
        and type(w.fishing.cast) == "function"
        and type(w.fishing.reel) == "function"
        and type(w.fishing.fishing) == "function"
        and type(w.fishing.waterAt) == "function"
        and self.fishingCfg ~= nil
end

function ClientAdapter:getPlayerTile()
    if not self.st then return nil, nil end
    local px = tonumber(self.st.px)
    local py = tonumber(self.st.py)
    if not px or not py then return nil, nil end
    return math.floor(px), math.floor(py - 0.5)
end

function ClientAdapter:getItem(itemId)
    local id = tonumber(itemId)
    if not id or not self.st or type(self.st.Items) ~= "table" then
        return nil
    end
    return self.st.Items[id]
end

function ClientAdapter:getItemName(itemId)
    local it = self:getItem(itemId)
    if it and it.name then
        return tostring(it.name)
    end
    return "Item #" .. tostring(itemId)
end

function ClientAdapter:isInventoryApiAvailable()
    return self.st ~= nil
        and type(self.st.inv) == "table"
        and type(self.st.inv.count) == "function"
        and type(self.st.inv.slots) == "table"
end

function ClientAdapter:isValidBaitId(baitId)
    return type(baitId) == "number"
        and baitId > 0
        and self.fishingCfg ~= nil
        and type(self.fishingCfg.BAITS) == "table"
        and self.fishingCfg.BAITS[baitId] ~= nil
end

function ClientAdapter:getInventoryCountSafe(itemId)
    if not self:isInventoryApiAvailable() then
        return false, nil
    end
    local ok, cnt = pcall(self.st.inv.count, self.st.inv, itemId)
    if ok and type(cnt) == "number" then
        return true, cnt
    end
    return false, nil
end

function ClientAdapter:getInventoryCount(itemId)
    local ok, cnt = self:getInventoryCountSafe(itemId)
    return ok and cnt or 0
end

function ClientAdapter:getEquippedRodId()
    if not self.fishingCfg or not self.st or type(self.st.worn) ~= "table" then
        return nil
    end
    if type(self.fishingCfg.rodOf) == "function" then
        local ok, id = pcall(self.fishingCfg.rodOf, self.st.worn)
        if ok then return id end
    end
    local hand = self.st.worn.hand
    if hand and self.fishingCfg.RODS and self.fishingCfg.RODS[hand] then
        return hand
    end
    return nil
end

function ClientAdapter:getAllRods()
    local list = {}
    if not self.fishingCfg or type(self.fishingCfg.RODS) ~= "table" then
        return list
    end
    local equipped = self:getEquippedRodId()
    for id, meta in pairs(self.fishingCfg.RODS) do
        local cnt = self:getInventoryCount(id)
        table.insert(list, {
            id = id,
            name = self:getItemName(id),
            owned = cnt > 0 or equipped == id,
            equipped = equipped == id,
            count = cnt,
            meta = meta,
        })
    end
    table.sort(list, function(a, b)
        if a.owned ~= b.owned then return a.owned end
        return a.id < b.id
    end)
    return list
end

function ClientAdapter:equipRod(rodId)
    if not rodId or rodId <= 0 then
        return false, "Invalid rod ID"
    end
    local equipped = self:getEquippedRodId()
    if equipped == rodId then
        return true, "Already equipped"
    end
    if self:getInventoryCount(rodId) <= 0 then
        return false, "Rod not in inventory: " .. self:getItemName(rodId)
    end
    if not self.st or not self.st.invUI or type(self.st.invUI.onWear) ~= "function" then
        return false, "invUI.onWear API unavailable"
    end
    local ok, err = self.callAtGameIdentity(self.st.invUI.onWear, rodId)
    if not ok then
        return false, "onWear failed: " .. tostring(err)
    end
    task.wait(0.08)
    if self:getEquippedRodId() == rodId then
        return true, "Equipped " .. self:getItemName(rodId)
    end
    return false, "Failed to equip " .. self:getItemName(rodId)
end

function ClientAdapter:getAllBaits()
    local list = {}
    if not self.fishingCfg or type(self.fishingCfg.BAITS) ~= "table" then
        return list
    end
    local invOk = self:isInventoryApiAvailable()
    for id, meta in pairs(self.fishingCfg.BAITS) do
        local okCnt, cnt = self:getInventoryCountSafe(id)
        table.insert(list, {
            id = id,
            name = self:getItemName(id),
            count = okCnt and cnt or 0,
            known = invOk and okCnt,
            env = meta.env,
            meta = meta,
        })
    end
    table.sort(list, function(a, b)
        if (a.count > 0) ~= (b.count > 0) then
            return a.count > 0
        end
        return a.id < b.id
    end)
    return list
end

function ClientAdapter:selectInventoryItem(itemId)
    if self.st and self.st.inv and type(self.st.inv.select) == "function" then
        pcall(self.st.inv.select, self.st.inv, itemId)
    end
end

function ClientAdapter:waterAt(tx, ty)
    local f = self.world and self.world.fishing
    if not f or type(f.waterAt) ~= "function" then
        return false
    end
    local ok, res = pcall(f.waterAt, tx, ty)
    return ok and res == true
end

function ClientAdapter:envAt(tx, ty)
    local f = self.world and self.world.fishing
    if not f or type(f.envAt) ~= "function" then
        return nil
    end
    local ok, env = pcall(f.envAt, tx, ty)
    return ok and env or nil
end

function ClientAdapter:baitFits(baitId, env)
    if not self.fishingCfg or type(self.fishingCfg.baitFits) ~= "function" then
        return true
    end
    local ok, fits = pcall(self.fishingCfg.baitFits, baitId, env)
    return ok and fits == true
end

function ClientAdapter:findTargetWaterTile(mode, offsetX, offsetY)
    local px, py = self:getPlayerTile()
    if not px or not py then
        return nil, nil, "Player position unavailable"
    end
    local reach = (self.fishingCfg and self.fishingCfg.REACH) or 1

    if mode == "ManualOffset" then
        local tx = px + math.clamp(math.floor(tonumber(offsetX) or 0), -reach, reach)
        local ty = py + math.clamp(math.floor(tonumber(offsetY) or 0), -reach, reach)
        if self:waterAt(tx, ty) then
            return tx, ty, nil
        end
        return nil, nil, string.format("No water at (%d, %d)", tx, ty)
    end

    local facing = (self.st and tonumber(self.st.facing)) or 1
    local candidates = {
        { px + facing, py + 1 },
        { px + facing, py },
        { px, py + 1 },
        { px - facing, py + 1 },
        { px - facing, py },
        { px + facing, py - 1 },
        { px, py },
        { px, py - 1 },
        { px - facing, py - 1 },
    }
    for _, c in ipairs(candidates) do
        if self:waterAt(c[1], c[2]) then
            return c[1], c[2], nil
        end
    end
    return nil, nil, string.format("No water within reach (%d tile) of (%d, %d)", reach, px, py)
end

function ClientAdapter:isActivelyFishing()
    local f = self.world and self.world.fishing
    if not f or type(f.fishing) ~= "function" then
        return false
    end
    local ok, res = pcall(f.fishing)
    return ok and res == true
end

function ClientAdapter:cast(tx, ty, baitId)
    local f = self.world and self.world.fishing
    if not f or type(f.cast) ~= "function" then
        return false, "fishing.cast API unavailable"
    end
    local ok, err = self.callAtGameIdentity(f.cast, tx, ty, baitId)
    if not ok then
        return false, tostring(err)
    end
    return true, nil
end

function ClientAdapter:reel()
    local f = self.world and self.world.fishing
    if not f or type(f.reel) ~= "function" then
        return false, "fishing.reel API unavailable"
    end
    local ok, err = self.callAtGameIdentity(f.reel)
    if not ok then
        return false, tostring(err)
    end
    return true, nil
end

function ClientAdapter:stopFishing()
    local f = self.world and self.world.fishing
    if f and type(f.stop) == "function" then
        self.callAtGameIdentity(f.stop)
    end
end

function ClientAdapter:getSecretFightGui()
    local lp = Players.LocalPlayer
    local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
    return pg and pg:FindFirstChild("SecretFight") or nil
end

function ClientAdapter:getLocalUserId()
    local lp = Players.LocalPlayer
    return lp and lp.UserId or 0
end

function ClientAdapter:getBiteWindowSec(rodId)
    local base = (self.fishingCfg and self.fishingCfg.WINDOW) or 1.3
    local rod = rodId and self.fishingCfg and self.fishingCfg.RODS and self.fishingCfg.RODS[rodId]
    local mult = (rod and rod.window) or 1
    return base * mult
end

-- ============================================================
-- VERIFIED GROWBLOX FARMING / ROTATION ADAPTER METHODS
-- ============================================================

function ClientAdapter:isRotationApiReady()
    local w = self.world
    local st = self.st
    return w ~= nil
        and type(w.fg) == "table"
        and type(w.bg) == "table"
        and type(w.w) == "number"
        and type(w.h) == "number"
        and st ~= nil
        and type(st.Items) == "table"
        and type(st.hit) == "function"
        and type(st.setTile) == "function"
        and self:isInventoryApiAvailable()
end

function ClientAdapter:isCharacterReady()
    if self:hasRobloxDisconnectPrompt() then
        return false, "Roblox disconnect prompt active"
    end
    local connOk, connMsg = self:isWorldConnected()
    if not connOk then
        return false, connMsg
    end
    if not self.st or self.st.dead == true then
        return false, "Character dead or unavailable"
    end
    local px = tonumber(self.st.px)
    local py = tonumber(self.st.py)
    if not px or not py then
        return false, "Character position unavailable"
    end
    return true, nil
end

function ClientAdapter:getWorldDimensions()
    if not self.world then return 0, 0 end
    return tonumber(self.world.w) or 0, tonumber(self.world.h) or 0
end

function ClientAdapter:getPlayerState()
    local st = self.st
    if not st then return nil end
    local px = tonumber(st.px)
    local py = tonumber(st.py)
    if not px or not py then return nil end
    return {
        px = px,
        py = py,
        vx = tonumber(st.vx) or 0,
        vy = tonumber(st.vy) or 0,
        grounded = st.grounded == true,
        dead = st.dead == true,
        facing = tonumber(st.facing) or 1,
        HW = tonumber(st.HW) or 0.3,
        H = tonumber(st.H) or 0.95,
    }
end

function ClientAdapter:getFeetTile()
    local ps = self:getPlayerState()
    if not ps then return nil, nil end
    return math.floor(ps.px), math.floor(ps.py - 0.475)
end

function ClientAdapter:_isSeedItem(it)
    if type(it) ~= "table" then return false end
    if it.seed == true or it.isSeed == true then return true end
    local name = string.lower(tostring(it.name or ""))
    return string.find(name, "seed", 1, true) ~= nil
end

function ClientAdapter:isValidBlockId(blockId)
    local id = tonumber(blockId)
    if not id or id <= 0 then
        return false, "Block ID must be > 0"
    end
    local it = self:getItem(id)
    if not it then
        return false, "Block ID #" .. tostring(id) .. " not found in Items"
    end
    if self:_isSeedItem(it) then
        return false, "Item #" .. tostring(id) .. " (" .. tostring(it.name) .. ") is a seed, not a block"
    end
    if it.hits ~= nil and it.hits <= 0 then
        return false, "Block #" .. tostring(id) .. " (" .. tostring(it.name) .. ") is indestructible"
    end
    return true, nil, it
end

function ClientAdapter:isValidSeedId(seedId)
    local id = tonumber(seedId)
    if not id or id <= 0 then
        return false, "Seed ID must be > 0"
    end
    local it = self:getItem(id)
    if not it then
        return false, "Seed ID #" .. tostring(id) .. " not found in Items"
    end
    if not self:_isSeedItem(it) then
        return false, "Item #" .. tostring(id) .. " (" .. tostring(it.name) .. ") is not a seed"
    end
    return true, nil, it
end

function ClientAdapter:inferSeedId(blockId)
    local id = tonumber(blockId)
    if not id or id <= 0 then return nil end
    local cand = id + 1
    local ok = self:isValidSeedId(cand)
    if ok then
        return cand
    end
    return nil
end

function ClientAdapter:getTileFg(x, y)
    local w = self.world
    if not w or x < 0 or y < 0 or x >= w.w or y >= w.h then return nil end
    local row = w.fg[y]
    return row and (row[x] or 0) or nil
end

function ClientAdapter:getTileBg(x, y)
    local w = self.world
    if not w or x < 0 or y < 0 or x >= w.w or y >= w.h then return nil end
    local row = w.bg[y]
    return row and (row[x] or 0) or nil
end

function ClientAdapter:isSolid(x, y)
    local w = self.world
    if not w then return true end
    if x < 0 or x >= w.w or y >= w.h then return true end
    if y < 0 then return false end
    if self.st and type(self.st.solidAt) == "function" then
        local ok, res = self.callAtGameIdentity(self.st.solidAt, x, y)
        if ok then return res == true end
    end
    local fg = self:getTileFg(x, y)
    local it = fg and fg ~= 0 and self:getItem(fg) or nil
    return it ~= nil and it.solid == true
end

function ClientAdapter:isPlatform(x, y)
    local fg = self:getTileFg(x, y)
    if not fg or fg == 0 then return false end
    local it = self:getItem(fg)
    return it ~= nil and it.platform == true
end

function ClientAdapter:isHazard(x, y)
    local fg = self:getTileFg(x, y)
    if not fg or fg == 0 then return false end
    local it = self:getItem(fg)
    return it ~= nil and (it.hurts == true or it.deadly == true or it.laser == true)
end

function ClientAdapter:isProtectedTile(x, y)
    local w = self.world
    if not w then return true end
    if w.spawn and x == w.spawn.X and y == w.spawn.Y then
        return true
    end
    local fg = self:getTileFg(x, y)
    if fg == ClientAdapter.IDS.BEDROCK or fg == ClientAdapter.IDS.MAIN_DOOR then
        return true
    end
    local it = fg and fg ~= 0 and self:getItem(fg) or nil
    if it then
        if (it.hits ~= nil and it.hits <= 0) or it.lock or it.area or it.guildLock or it.vend or it.display then
            return true
        end
    end
    if w.areas and type(w.areas.mayBuild) == "function" then
        local ok, may = self.callAtGameIdentity(w.areas.mayBuild, w.lock, x, y)
        if ok and may == false then return true end
    end
    return false
end

function ClientAdapter:canEdit(x, y, isPlace)
    local w = self.world
    if not w or x < 0 or y < 0 or x >= w.w or y >= w.h then return false end
    if w.areas and type(w.areas.canEdit) == "function" then
        local ok, res = self.callAtGameIdentity(w.areas.canEdit, x, y)
        if ok and res == false then return false end
    end
    if type(w.builderOk) == "function" then
        local ok, res = self.callAtGameIdentity(w.builderOk, x, y, isPlace == true)
        if ok and res == false then return false end
    end
    return true
end

function ClientAdapter:getPunchRange()
    if self.st and self.st.invUI and type(self.st.invUI.punchRange) == "function" then
        local ok, r = self.callAtGameIdentity(self.st.invUI.punchRange)
        if ok and type(r) == "number" and r > 0 then return r end
    end
    return 2.5
end

function ClientAdapter:getBuildRange()
    if self.st and self.st.invUI and type(self.st.invUI.buildRange) == "function" then
        local ok, r = self.callAtGameIdentity(self.st.invUI.buildRange)
        if ok and type(r) == "number" and r > 0 then return r end
    end
    return 2.5
end

function ClientAdapter:isWithinReach(tx, ty, range)
    local ps = self:getPlayerState()
    if not ps then return false end
    local r = range or 2.5
    local cy = ps.py - ps.H * 0.5
    return math.abs((tx + 0.5) - ps.px) <= r and math.abs((ty + 0.5) - cy) <= r
end

function ClientAdapter:overlapsPlayer(tx, ty)
    local ps = self:getPlayerState()
    if not ps then return true end
    return (ps.px - ps.HW) < (tx + 1)
        and tx < (ps.px + ps.HW)
        and (ps.py - ps.H) < (ty + 1)
        and ty < ps.py
end

function ClientAdapter:waitActionReady()
    local w = self.world
    if not w then return end
    local actAt = tonumber(w.actAt) or 0
    local now = os.clock()
    if actAt > now then
        task.wait(math.min(actAt - now + 0.01, 0.5))
    end
end

function ClientAdapter:hitTile(x, y)
    if not self.st or type(self.st.hit) ~= "function" then
        return false, "st.hit API unavailable"
    end
    self:waitActionReady()
    local ok, res = self.callAtGameIdentity(self.st.hit, x, y, true)
    if not ok then
        return false, tostring(res)
    end
    if res == false then
        return false, "Server rejected hit"
    end
    return true, nil
end

function ClientAdapter:placeTile(layer, x, y, id)
    if not self.st or type(self.st.setTile) ~= "function" then
        return false, "st.setTile API unavailable"
    end
    self:waitActionReady()
    local ok, res, reason = self.callAtGameIdentity(self.st.setTile, layer, x, y, id, false, false)
    if not ok then
        return false, tostring(res)
    end
    if res == false then
        return false, tostring(reason or "Server rejected setTile")
    end
    if id ~= 0 and self.st.inv and type(self.st.inv.remove) == "function" then
        pcall(function() self.st.inv:remove(id, 1) end)
    end
    return true, nil
end

function ClientAdapter:plantSeed(seedId, x, y)
    if self.st and type(self.st.plantSeed) == "function" then
        self:waitActionReady()
        local ok, res, reason = self.callAtGameIdentity(self.st.plantSeed, seedId, x, y)
        if not ok then
            return false, tostring(res)
        end
        if res == false then
            return false, tostring(reason or "Server rejected plantSeed")
        end
        return true, nil
    end
    return self:placeTile("fg", x, y, seedId)
end

function ClientAdapter:getTrees()
    if self.st and type(self.st.trees) == "table" then
        return self.st.trees
    end
    return nil
end

function ClientAdapter:getTreeAt(x, y)
    local w = self.world
    local st = self.st
    if not w or not st or type(st.trees) ~= "table" then return nil end
    return st.trees[y * w.w + x]
end

function ClientAdapter:isTreeRipe(x, y)
    local fg = self:getTileFg(x, y)
    local t = self:getTreeAt(x, y)
    if not fg or not t then
        return false
    end
    if type(t) == "table" and t.ripe == true then
        return true
    end
    if self.st and type(self.st.treeRipe) == "function" then
        local ok, ripe = pcall(self.st.treeRipe, fg, t)
        return ok and ripe == true
    end
    return false
end

function ClientAdapter:getDrops()
    if not self.world or type(self.world.dropList) ~= "function" then
        return {}
    end
    local ok, list = pcall(self.world.dropList)
    if ok and type(list) == "table" then
        return list
    end
    return {}
end

function ClientAdapter:isSeedItem(itemId)
    local it = self:getItem(itemId)
    return self:_isSeedItem(it)
end

function ClientAdapter:getDropCategory(itemId)
    local id = tonumber(itemId) or 0
    if id <= 0 then
        return "INVALID"
    end
    local gemsId = (self.st and tonumber(self.st.GEMS)) or ClientAdapter.IDS.GEMS
    if id == gemsId then
        return "GEMS"
    end
    if self:isSeedItem(id) then
        return "SEED"
    end
    return "BLOCK"
end

function ClientAdapter:getPickupRange()
    if self.st and type(self.st.RANGE) == "number" and self.st.RANGE > 0 then
        return self.st.RANGE
    end
    return 2.5
end

function ClientAdapter:takeDrop(dropObj, amount)
    if type(dropObj) ~= "table" or dropObj.uid == nil then
        return false, 0, "Invalid drop object"
    end
    local want = math.clamp(math.floor(tonumber(amount or dropObj.n) or 0), 0, 65535)
    if want <= 0 then
        return false, 0, "Invalid drop count"
    end
    if self.world and type(self.world.takeDrop) == "function" then
        local ok, taken = self.callAtGameIdentity(self.world.takeDrop, dropObj.uid, want)
        if not ok or type(taken) ~= "number" or taken <= 0 then
            return false, 0, "Drop pickup rejected or out of range"
        end
        if dropObj.id == ClientAdapter.IDS.GEMS then
            if self.gemsUI and type(self.gemsUI.addGems) == "function" then
                self.callAtGameIdentity(self.gemsUI.addGems, taken)
            end
        elseif self.st and self.st.inv and type(self.st.inv.add) == "function" then
            self.callAtGameIdentity(self.st.inv.add, self.st.inv, dropObj.id, taken)
        end
        local remaining = math.max(0, (tonumber(dropObj.n) or 0) - taken)
        dropObj.n = remaining
        -- Notify Growblox's own drop handler so collected sprites are removed/updated visually
        if self.world and type(self.world.dropTaken) == "function" then
            self.callAtGameIdentity(self.world.dropTaken, dropObj.uid, remaining)
        elseif remaining > 0 and self.st and type(self.st.setDropCount) == "function" then
            self.callAtGameIdentity(self.st.setDropCount, dropObj, remaining)
        end
        return true, taken, nil
    elseif self.st and type(self.st.takeDrop) == "function" then
        local ok, res = self.callAtGameIdentity(self.st.takeDrop, dropObj.uid)
        if ok and res ~= false then
            return true, want, nil
        end
        return false, 0, "st.takeDrop rejected"
    end
    return false, 0, "takeDrop API unavailable"
end

function ClientAdapter:diagnoseDropApi()
    local found = {}
    local function scan(label, tbl)
        if type(tbl) ~= "table" then return end
        for k, v in pairs(tbl) do
            if type(k) == "string" and type(v) == "function"
                and string.find(string.lower(k), "drop", 1, true) then
                table.insert(found, label .. "." .. k)
            end
        end
    end
    scan("world", self.world)
    scan("st", self.st)
    scan("st.invUI", self.st and self.st.invUI)
    scan("net", self.net)
    if self.net and type(self.net.CALLS) == "table" then
        for k, v in pairs(self.net.CALLS) do
            if string.find(string.lower(tostring(k)), "drop", 1, true) then
                table.insert(found, "net.CALLS." .. tostring(k) .. " = " .. tostring(v))
            end
        end
    end
    return found
end

-- Buang permanen. Nama API trash Growblox belum pasti, jadi beberapa kandidat dicoba
-- dan hasilnya dicek dari jumlah inventory.
function ClientAdapter:trashItem(itemId, amount, remoteName)
    local st, net = self.st, self.net
    local invUI = st and st.invUI
    local fns = {}
    for _, owner in ipairs({ self.world, st, invUI }) do
        for _, name in ipairs({ "trashItem", "trash" }) do
            if type(owner) == "table" and type(owner[name]) == "function" then
                fns[#fns + 1] = function() return owner[name](itemId, amount) end
            end
        end
    end
    if type(remoteName) == "string" and remoteName ~= "" and net and type(net.call) == "function" then
        table.insert(fns, 1, function() return net.call(remoteName, itemId, amount) end)
    end
    if #fns == 0 then return false, 0, "API trash tidak ditemukan (isi Nama Remote Trash)" end
    local before = self:getInventoryCount(itemId)
    for _, fn in ipairs(fns) do
        local ok, res = self.callAtGameIdentity(fn)
        if ok and res ~= false then
            local deadline = os.clock() + 1.2
            while os.clock() < deadline do
                local removed = before - self:getInventoryCount(itemId)
                if removed > 0 then return true, removed, nil end
                task.wait(0.1)
            end
        end
    end
    return false, 0, "Inventory tidak berkurang"
end

-- Returns: ok, removedCount, methodLabelOrError
function ClientAdapter:dropItem(itemId, amount, remoteName)
    local id = math.floor(tonumber(itemId) or 0)
    local n = math.floor(tonumber(amount) or 0)
    if id <= 0 or n <= 0 then
        return false, 0, "Invalid item/amount"
    end

    local w, st, net = self.world, self.st, self.net
    local invUI = st and st.invUI
    local candidates = {}
    local function add(label, fn)
        local c = { label = label, fn = fn }
        if label == self._dropMethod then
            table.insert(candidates, 1, c)
        else
            table.insert(candidates, c)
        end
    end

    if w and type(w.dropItem) == "function" then add("world.dropItem", function() return w.dropItem(id, n) end) end
    if w and type(w.drop) == "function" then add("world.drop", function() return w.drop(id, n) end) end
    if st and type(st.dropItem) == "function" then add("st.dropItem", function() return st.dropItem(id, n) end) end
    if type(invUI) == "table" then
        for _, name in ipairs({ "dropItem", "drop", "onDrop" }) do
            if type(invUI[name]) == "function" then
                add("st.invUI." .. name, function() return invUI[name](id, n) end)
            end
        end
    end
    if type(remoteName) == "string" and remoteName ~= "" and net and type(net.call) == "function" then
        add("net.call:" .. remoteName, function() return net.call(remoteName, id, n) end)
    end

    if #candidates == 0 then
        return false, 0, "Drop API tidak ditemukan (tekan SCAN DROP API)"
    end

    local before = self:getInventoryCount(id)
    local lastErr = "Inventory tidak berkurang"
    for _, c in ipairs(candidates) do
        local ok, res = self.callAtGameIdentity(c.fn)
        if ok and res ~= false then
            local deadline = os.clock() + 1.2
            while os.clock() < deadline do
                local now = self:getInventoryCount(id)
                if now < before then
                    self._dropMethod = c.label
                    return true, before - now, c.label
                end
                task.wait(0.06)
            end
            lastErr = c.label .. ": tidak ada efek di inventory"
        else
            lastErr = c.label .. ": " .. tostring(res)
        end
    end
    return false, 0, lastErr
end

function ClientAdapter:_ensureInputHooks()
    if self._inputHooked then
        return
    end
    local mob = self.mobileCtrl
    local wm = self.st and self.st.WorldMenu

    if mob and type(mob.dir) == "function" and type(mob.jumping) == "function" then
        self._origMobileDir = mob.dir
        self._origMobileJump = mob.jumping
        mob.dir = function()
            if self.inputActive then
                local d = 0
                if self.inputState.left then d = d - 1 end
                if self.inputState.right then d = d + 1 end
                return d
            end
            return self._origMobileDir()
        end
        mob.jumping = function()
            if self.inputActive and self.inputState.jump then
                return true
            end
            return self._origMobileJump()
        end
    end

    if wm and type(wm.isDown) == "function" then
        self._origWorldMenuIsDown = wm.isDown
        wm.isDown = function(settingsTbl, keyName, ...)
            if self.inputActive then
                if keyName == "keyLeft" then return self.inputState.left end
                if keyName == "keyRight" then return self.inputState.right end
                if keyName == "keyJump" then return self.inputState.jump end
                if keyName == "keyDown" then return self.inputState.down end
            end
            return self._origWorldMenuIsDown(settingsTbl, keyName, ...)
        end
    end

    self._inputHooked = true
end

function ClientAdapter:setInput(left, right, jump, down)
    self:_ensureInputHooks()
    self.inputActive = true
    self.inputState.left = (left == true)
    self.inputState.right = (right == true)
    self.inputState.jump = (jump == true)
    self.inputState.down = (down == true)
end

function ClientAdapter:releaseInput()
    self.inputActive = false
    self.inputState.left = false
    self.inputState.right = false
    self.inputState.jump = false
    self.inputState.down = false
end

function ClientAdapter:_navIsOpen(x, y)
    local w, h = self:getWorldDimensions()
    if x < 0 or x >= w or y >= h then return false end
    if y < 0 then return true end
    return not self:isSolid(x, y) and not self:isHazard(x, y)
end

function ClientAdapter:_navHasSupport(x, y)
    local w, h = self:getWorldDimensions()
    if x < 0 or x >= w or y < 0 or y + 1 >= h then return false end
    if self:isHazard(x, y + 1) then return false end
    return self:isSolid(x, y + 1) or self:isPlatform(x, y + 1)
end

function ClientAdapter:_navNeighbors(x, y)
    local list = {}
    local _, h = self:getWorldDimensions()
    for _, dx in ipairs({ -1, 1 }) do
        local nx = x + dx
        if self:_navIsOpen(nx, y) and self:_navHasSupport(nx, y) then
            table.insert(list, { x = nx, y = y, kind = "WALK", cost = 1 })
        end
        if self:_navIsOpen(x, y - 1) and self:_navIsOpen(nx, y - 1) and self:_navHasSupport(nx, y - 1) then
            table.insert(list, { x = nx, y = y - 1, kind = "JUMP_UP", cost = 1.6 })
        end
        if self:_navIsOpen(x, y - 1) and self:_navIsOpen(x, y - 2) and self:_navIsOpen(nx, y - 2) and self:_navHasSupport(nx, y - 2) then
            table.insert(list, { x = nx, y = y - 2, kind = "JUMP_HIGH", cost = 2.2 })
        end
        if self:_navIsOpen(nx, y) and not self:_navHasSupport(nx, y) then
            for dy = 1, 8 do
                local fy = y + dy
                if fy >= h or not self:_navIsOpen(nx, fy) then break end
                if self:_navHasSupport(nx, fy) then
                    table.insert(list, { x = nx, y = fy, kind = "FALL", cost = 1.1 + dy * 0.25 })
                    break
                end
            end
        end
    end
    if self:isPlatform(x, y - 1) and self:_navIsOpen(x, y - 2) and self:_navHasSupport(x, y - 2) then
        table.insert(list, { x = x, y = y - 2, kind = "PLATFORM_UP", cost = 1.7 })
    end
    for _, dx in ipairs({ -1, 1 }) do
        local nx = x + dx
        if self:_navIsOpen(nx, y) and self:_navIsOpen(nx, y - 1) and self:_navIsOpen(nx, y - 2)
            and self:_navIsOpen(x, y - 2) and self:_navHasSupport(x, y - 2) then
            table.insert(list, { x = x, y = y - 2, kind = "SHELF_CLIMB", outX = nx, cost = 2.8 })
        end
        if self:_navIsOpen(nx, y) and self:_navIsOpen(nx, y + 1) and self:_navIsOpen(nx, y + 2)
            and self:_navIsOpen(x, y + 2) and self:_navHasSupport(x, y + 2) then
            table.insert(list, { x = x, y = y + 2, kind = "SHELF_DROP", outX = nx, cost = 2.0 })
        end
    end
    if self:isPlatform(x, y + 1) and self:_navIsOpen(x, y + 1) then
        for dy = 1, 6 do
            local fy = y + dy
            if fy >= h or not self:_navIsOpen(x, fy) then break end
            if self:_navHasSupport(x, fy) then
                table.insert(list, { x = x, y = fy, kind = "DROP_DOWN", cost = 1.2 + dy * 0.2 })
                break
            end
        end
    end
    return list
end

function ClientAdapter:_findPath(targetX, targetY, reach)
    local sx, sy = self:getFeetTile()
    if not sx or not sy then
        return nil, "Player position unavailable"
    end
    local w, h = self:getWorldDimensions()
    if w <= 0 or h <= 0 then
        return nil, "World dimensions invalid"
    end
    if not self:_navIsOpen(sx, sy) then
        return nil, "Start tile blocked"
    end

    local R = (reach and reach < 0.95) and math.max(0.1, reach) or math.max(0.6, (reach or 2.5) - 0.35)
    local function key(x, y) return y * w + x end
    local function isGoal(x, y)
        local dx = targetX - x
        local dy = targetY - y
        return math.sqrt(dx * dx + dy * dy) <= R
    end

    if isGoal(sx, sy) then
        return {}
    end

    local now = os.clock()
    local openList = { { x = sx, y = sy, g = 0, f = math.abs(targetX - sx) + math.abs(targetY - sy) } }
    local gScore = { [key(sx, sy)] = 0 }
    local cameFrom = {}
    local closed = {}
    local maxNodes = 4500
    local expanded = 0

    while #openList > 0 and expanded < maxNodes do
        table.sort(openList, function(a, b) return a.f < b.f end)
        local cur = table.remove(openList, 1)
        local ck = key(cur.x, cur.y)
        if not closed[ck] then
            closed[ck] = true
            expanded = expanded + 1

            if isGoal(cur.x, cur.y) then
                local path = {}
                local k = ck
                while k and k ~= key(sx, sy) do
                    local py = math.floor(k / w)
                    local px = k % w
                    local edge = cameFrom[k]
                    table.insert(path, 1, { x = px, y = py, kind = edge and edge.kind or "WALK", outX = edge and edge.outX or nil })
                    k = edge and edge.prev or nil
                end
                return path
            end

            for _, nb in ipairs(self:_navNeighbors(cur.x, cur.y)) do
                local nk = key(nb.x, nb.y)
                local edgeId = tostring(ck) .. "->" .. tostring(nk)
                local blockedUntil = self._blockedNavEdges[edgeId]
                if not closed[nk] and (not blockedUntil or blockedUntil < now) then
                    local ng = cur.g + nb.cost
                    if gScore[nk] == nil or ng < gScore[nk] then
                        gScore[nk] = ng
                        cameFrom[nk] = { prev = ck, kind = nb.kind, outX = nb.outX }
                        local hCost = math.abs(targetX - nb.x) + math.abs(targetY - nb.y)
                        table.insert(openList, { x = nb.x, y = nb.y, g = ng, f = ng + hCost })
                    end
                end
            end
        end
    end

    return nil, "No walkable path to (" .. tostring(targetX) .. "," .. tostring(targetY) .. ")"
end

function ClientAdapter:walkTo(targetX, targetY, reach, shouldContinue)
    local r = reach or self:getBuildRange()
    if self:isWithinReach(targetX, targetY, r) then
        return true
    end
    if not self.mobileCtrl and not (self.st and self.st.WorldMenu) then
        return false, "Movement input API unavailable"
    end

    local path, pathErr = self:_findPath(targetX, targetY, r)
    if not path then
        return false, pathErr or "Path not found"
    end

    for _, step in ipairs(path) do
        if shouldContinue and not shouldContinue() then
            self:releaseInput()
            return false, "Cancelled"
        end
        if self:isWithinReach(targetX, targetY, r) then
            self:releaseInput()
            return true
        end

        local deadline = os.clock() + 1.5
        local reachedStep = false
        while os.clock() < deadline do
            if shouldContinue and not shouldContinue() then
                self:releaseInput()
                return false, "Cancelled"
            end
            local ps = self:getPlayerState()
            if not ps or ps.dead then
                self:releaseInput()
                return false, "Character unavailable or dead"
            end
            if self:isWithinReach(targetX, targetY, r) then
                self:releaseInput()
                return true
            end
            local dx = (step.x + 0.5) - ps.px
            local dy = (step.y + 1.0) - ps.py
            if math.abs(dx) <= 0.35 and math.abs(dy) <= 0.65 then
                reachedStep = true
                break
            end
            local left, right, jump, down
            if (step.kind == "SHELF_CLIMB" or step.kind == "SHELF_DROP") and step.outX then
                local needClear
                if step.kind == "SHELF_CLIMB" then
                    needClear = ps.py > step.y + 0.85
                else
                    needClear = ps.py < step.y - 0.15
                end
                if needClear then
                    local outDx = (step.outX + 0.5) - ps.px
                    left = outDx < -0.15
                    right = outDx > 0.15
                    jump = (step.kind == "SHELF_CLIMB")
                    down = (step.kind == "SHELF_DROP")
                else
                    left = dx < -0.15
                    right = dx > 0.15
                    jump = false
                    down = false
                end
            else
                left = dx < -0.15
                right = dx > 0.15
                jump = (step.kind == "JUMP_UP" or step.kind == "JUMP_HIGH" or step.kind == "PLATFORM_UP")
                down = (step.kind == "DROP_DOWN")
            end
            self:setInput(left, right, jump, down)
            task.wait(0.04)
        end
        self:releaseInput()

        if not reachedStep then
            local sx, sy = self:getFeetTile()
            local w = select(1, self:getWorldDimensions())
            if sx and sy and w > 0 then
                self._blockedNavEdges[tostring(sy * w + sx) .. "->" .. tostring(step.y * w + step.x)] = os.clock() + 8
            end
            return false, "Walk step timed out"
        end
    end

    self:releaseInput()
    if self:isWithinReach(targetX, targetY, r) then
        return true
    end
    return false, "Target still out of reach after walk"
end

function ClientAdapter:findPath(targetX, targetY, reach, shouldContinue)
    local tx = math.floor(tonumber(targetX) or -1)
    local ty = math.floor(tonumber(targetY) or -1)
    local w, h = self:getWorldDimensions()
    if w <= 0 or h <= 0 or tx < 0 or tx >= w or ty < 0 or ty >= h then
        return false, "Target out of world bounds"
    end
    local r = reach or self:getBuildRange()
    if self:isWithinReach(tx, ty, r) then
        return true, nil
    end
    return self:walkTo(tx, ty, r, shouldContinue)
end

function ClientAdapter:cleanup()
    self._alive = false
    self:releaseInput()

    if self._origMobileDir and self.mobileCtrl then
        self.mobileCtrl.dir = self._origMobileDir
        self._origMobileDir = nil
    end
    if self._origMobileJump and self.mobileCtrl then
        self.mobileCtrl.jumping = self._origMobileJump
        self._origMobileJump = nil
    end
    if self._origWorldMenuIsDown and self.st and self.st.WorldMenu then
        self.st.WorldMenu.isDown = self._origWorldMenuIsDown
        self._origWorldMenuIsDown = nil
    end
    self._inputHooked = false

    for _, conn in ipairs(self._connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(self._connections)

    if self._wrappedInvUI then
        if self._origConsole then
            self._wrappedInvUI.console = self._origConsole
        end
        if self._origBubble then
            self._wrappedInvUI.bubble = self._origBubble
        end
        self._wrappedInvUI = nil
    end

    local env = self:_getGlobalEnv()
    if type(env.__RajaSHubEventHub) == "table" and env.__RajaSHubEventHub.activeAdapter == self then
        env.__RajaSHubEventHub.activeAdapter = nil
    end
end

return ClientAdapter
