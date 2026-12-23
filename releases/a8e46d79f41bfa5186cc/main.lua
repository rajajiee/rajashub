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

__MODULES["AccountManager"] = function()
-- AccountManager.luau
-- Identifies the active Roblox account username using verified Players.LocalPlayer API.

local Players = game:GetService("Players")

local AccountManager = {}
AccountManager.__index = AccountManager

function AccountManager.new()
    local self = setmetatable({}, AccountManager)
    self.username = "Unknown"
    self.displayName = "Unknown"
    self.userId = 0
    self:refresh()
    return self
end

function AccountManager:refresh()
    local lp = Players.LocalPlayer
    if lp then
        local name = tostring(lp.Name or "")
        if name ~= "" then
            self.username = name
        end
        self.displayName = tostring(lp.DisplayName or self.username)
        self.userId = tonumber(lp.UserId) or 0
        return true, self.username
    end
    return false, "LocalPlayer unavailable"
end

function AccountManager:getUsername()
    self:refresh()
    return self.username
end

function AccountManager:getSafeKey()
    local raw = self:getUsername()
    local sanitized = raw:gsub("[^%w_%-]", "_")
    if sanitized == "" then
        sanitized = "Unknown"
    end
    return sanitized
end

function AccountManager:getUserId()
    self:refresh()
    return self.userId
end

return AccountManager
end

__MODULES["ActivityLogger"] = function()
-- ActivityLogger.luau
-- Timestamped ring-buffered activity logger with subscriber notifications.

local ActivityLogger = {}
ActivityLogger.__index = ActivityLogger

ActivityLogger.MAX_ENTRIES = 200

function ActivityLogger.new()
    local self = setmetatable({}, ActivityLogger)
    self._entries = {}
    self._listeners = {}
    return self
end

local function formatTimestamp(ts)
    local ok, dt = pcall(os.date, "%H:%M:%S", ts or os.time())
    if ok and type(dt) == "string" then
        return dt
    end
    return string.format("%.1f", os.clock())
end

function ActivityLogger:log(status, message)
    local entry = {
        time = formatTimestamp(os.time()),
        status = tostring(status or "INFO"),
        message = tostring(message or ""),
        clock = os.clock(),
    }
    table.insert(self._entries, entry)
    if #self._entries > ActivityLogger.MAX_ENTRIES then
        table.remove(self._entries, 1)
    end
    for _, cb in ipairs(self._listeners) do
        pcall(cb, "add", entry, self._entries)
    end
    return entry
end

function ActivityLogger:clear()
    table.clear(self._entries)
    for _, cb in ipairs(self._listeners) do
        pcall(cb, "clear", nil, self._entries)
    end
end

function ActivityLogger:getEntries()
    return self._entries
end

function ActivityLogger:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

return ActivityLogger
end

__MODULES["PurchaseLogger"] = function()
-- PurchaseLogger.luau
-- Dedicated timestamped ring-buffered logger for Auto BuyShop transactions.

local PurchaseLogger = {}
PurchaseLogger.__index = PurchaseLogger

PurchaseLogger.MAX_ENTRIES = 200

function PurchaseLogger.new()
    local self = setmetatable({}, PurchaseLogger)
    self._entries = {}
    self._listeners = {}
    return self
end

local function formatTimestamp(ts)
    local ok, dt = pcall(os.date, "%H:%M:%S", ts or os.time())
    if ok and type(dt) == "string" then
        return dt
    end
    return string.format("%.1f", os.clock())
end

function PurchaseLogger:log(status, itemName, itemId, priceText, message)
    local entry = {
        time = formatTimestamp(os.time()),
        status = tostring(status or "INFO"),
        itemName = tostring(itemName or "-"),
        itemId = tonumber(itemId) or 0,
        priceText = tostring(priceText or "-"),
        message = tostring(message or ""),
        clock = os.clock(),
    }
    table.insert(self._entries, entry)
    if #self._entries > PurchaseLogger.MAX_ENTRIES then
        table.remove(self._entries, 1)
    end
    for _, cb in ipairs(self._listeners) do
        pcall(cb, "add", entry, self._entries)
    end
    return entry
end

function PurchaseLogger:clear()
    table.clear(self._entries)
    for _, cb in ipairs(self._listeners) do
        pcall(cb, "clear", nil, self._entries)
    end
end

function PurchaseLogger:getEntries()
    return self._entries
end

function PurchaseLogger:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

return PurchaseLogger
end

__MODULES["ErrorHandler"] = function()
-- ErrorHandler.luau
-- Centralized error classification, counter tracking, bounded retry support, and logging.

local ErrorHandler = {}
ErrorHandler.__index = ErrorHandler

ErrorHandler.CODES = {
    FISHING_ROD_UNAVAILABLE = "Fishing Rod Unavailable",
    BAIT_UNAVAILABLE = "Bait Unavailable",
    CASTING_FAILED = "Casting Failed",
    BITE_DETECTION_TIMEOUT = "Bite Detection Timeout",
    HOOKING_FAILED = "Hooking Failed",
    REELING_FAILED = "Reeling Failed",
    CONNECTION_LOST = "Connection Lost",
    CONFIGURATION_MISSING = "Configuration Missing",
    INVALID_CONFIGURATION = "Invalid Configuration",
    API_UNAVAILABLE = "API Unavailable",
    RUNTIME_ERROR = "Runtime Error",
    UNEXPECTED_STATE_TRANSITION = "Unexpected State Transition",
    SHOP_API_UNAVAILABLE = "Shop API Unavailable",
    PURCHASE_FAILED = "Purchase Failed",
    ROTATION_WORLD_UNAVAILABLE = "Rotation World Unavailable",
    ROTATION_INVENTORY_UNAVAILABLE = "Rotation Inventory Unavailable",
    ROTATION_API_UNAVAILABLE = "Rotation API Unavailable",
    ROTATION_PATHFIND_FAILED = "Rotation Pathfind Failed",
    ROTATION_HARVEST_FAILED = "Rotation Harvest Failed",
    ROTATION_PNB_FAILED = "Rotation PNB Failed",
    ROTATION_PLANT_FAILED = "Rotation Plant Failed",
    ROTATION_COLLECT_FAILED = "Rotation Collect Failed",
    ROTATION_STUCK = "Rotation Stuck",
    ROTATION_INVALID_BLOCK = "Rotation Invalid Block ID",
    ROTATION_INVALID_SEED = "Rotation Invalid Seed ID",
    ROTATION_TILE_NOT_FOUND = "Rotation Tile Not Found",
    ROTATION_PROCESS_FAILED = "Rotation Process Failed",
    ROTATION_CHARACTER_DISCONNECTED = "Rotation Character Disconnected",
    ROTATION_WORKER_ERROR = "Rotation Worker Error",
    PNB_INVALID_GRID = "PNB Invalid Grid Configuration",
    PNB_INVALID_TILE = "PNB Invalid Tile Selection",
    PNB_BLOCK_UNAVAILABLE = "PNB Block Unavailable",
    PNB_PUT_FAILED = "PNB Put Failed",
    PNB_BREAK_FAILED = "PNB Break Failed",
    PNB_STUCK = "PNB Stuck",
    MAGNET_PICKUP_FAILED = "Magnet Pickup Failed",
    MAGNET_INVALID_UID = "Magnet Invalid Drop UID",
    MAGNET_API_UNAVAILABLE = "Magnet API Unavailable",
}

ErrorHandler.CRITICAL_CODES = {
    [ErrorHandler.CODES.FISHING_ROD_UNAVAILABLE] = true,
    [ErrorHandler.CODES.BAIT_UNAVAILABLE] = true,
    [ErrorHandler.CODES.API_UNAVAILABLE] = true,
}

function ErrorHandler.new(logger)
    local self = setmetatable({}, ErrorHandler)
    self.logger = logger
    self.errorCount = 0
    self.lastError = nil
    self.consecutiveFailures = {}
    self._listeners = {}
    return self
end

function ErrorHandler:reset()
    self.errorCount = 0
    self.lastError = nil
    table.clear(self.consecutiveFailures)
    self:_emit()
end

function ErrorHandler:resetStreak(code)
    if code then
        self.consecutiveFailures[code] = 0
    else
        table.clear(self.consecutiveFailures)
    end
end

function ErrorHandler:report(code, detail, opts)
    opts = opts or {}
    local normalizedCode = tostring(code or ErrorHandler.CODES.RUNTIME_ERROR)
    local msg = detail and (normalizedCode .. ": " .. tostring(detail)) or normalizedCode

    self.errorCount = self.errorCount + 1
    self.consecutiveFailures[normalizedCode] = (self.consecutiveFailures[normalizedCode] or 0) + 1
    local isCritical
    if opts.critical ~= nil then
        isCritical = (opts.critical == true)
    else
        isCritical = (ErrorHandler.CRITICAL_CODES[normalizedCode] == true)
    end
    self.lastError = {
        code = normalizedCode,
        detail = tostring(detail or ""),
        message = msg,
        critical = isCritical,
        streak = self.consecutiveFailures[normalizedCode],
        at = os.clock(),
    }

    if self.logger and not opts.suppressLog then
        self.logger:log("ERROR", "Error Detected - " .. msg)
    end
    self:_emit()
    return self.lastError
end

function ErrorHandler:canRetry(code, maxRetries)
    local streak = self.consecutiveFailures[code] or 0
    return streak <= (maxRetries or 2)
end

function ErrorHandler:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
end

function ErrorHandler:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb, self.errorCount, self.lastError)
    end
end

return ErrorHandler
end

__MODULES["StateManager"] = function()
-- StateManager.luau
-- Validated 15-state Smart Fishing State Machine with transition logging and timeouts.

local StateManager = {}
StateManager.__index = StateManager

StateManager.STATES = {
    IDLE = "IDLE",
    INITIALIZING = "INITIALIZING",
    CHECK_EQUIPMENT = "CHECK_EQUIPMENT",
    CHECK_BAIT = "CHECK_BAIT",
    CASTING = "CASTING",
    WAITING_FOR_BITE = "WAITING_FOR_BITE",
    BITE_DETECTED = "BITE_DETECTED",
    HOOKING = "HOOKING",
    REELING = "REELING",
    CHECK_RESULT = "CHECK_RESULT",
    RESETTING = "RESETTING",
    PAUSED = "PAUSED",
    RECONNECTING = "RECONNECTING",
    ERROR = "ERROR",
    STOPPED = "STOPPED",
}

local S = StateManager.STATES

StateManager.VALID_TRANSITIONS = {
    [S.IDLE] = {
        [S.INITIALIZING] = true,
        [S.STOPPED] = true,
        [S.ERROR] = true,
    },
    [S.INITIALIZING] = {
        [S.CHECK_EQUIPMENT] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.CHECK_EQUIPMENT] = {
        [S.CHECK_BAIT] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.CHECK_BAIT] = {
        [S.CASTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.CASTING] = {
        [S.WAITING_FOR_BITE] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.WAITING_FOR_BITE] = {
        [S.BITE_DETECTED] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.BITE_DETECTED] = {
        [S.HOOKING] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.HOOKING] = {
        [S.REELING] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.REELING] = {
        [S.CHECK_RESULT] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.CHECK_RESULT] = {
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.RESETTING] = {
        [S.CHECK_EQUIPMENT] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.PAUSED] = {
        [S.CHECK_EQUIPMENT] = true,
        [S.INITIALIZING] = true,
        [S.RECONNECTING] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
        [S.ERROR] = true,
    },
    [S.RECONNECTING] = {
        [S.INITIALIZING] = true,
        [S.CHECK_EQUIPMENT] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.ERROR] = {
        [S.RESETTING] = true,
        [S.INITIALIZING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.STOPPED] = {
        [S.IDLE] = true,
        [S.INITIALIZING] = true,
    },
}

function StateManager.new(logger, errorHandler)
    local self = setmetatable({}, StateManager)
    self.logger = logger
    self.errorHandler = errorHandler
    self.current = S.IDLE
    self.previous = nil
    self.enteredAt = os.clock()
    self.activity = "Idle"
    self.history = {}
    self._listeners = {}
    return self
end

function StateManager:getState()
    return self.current
end

function StateManager:getActivity()
    return self.activity
end

function StateManager:setActivity(text)
    self.activity = tostring(text or "")
    self:_emit()
end

function StateManager:elapsedInState()
    return os.clock() - self.enteredAt
end

function StateManager:canTransition(nextState)
    if nextState == self.current then
        return true
    end
    local allowed = StateManager.VALID_TRANSITIONS[self.current]
    return allowed ~= nil and allowed[nextState] == true
end

function StateManager:transition(nextState, activityText, force)
    if not StateManager.STATES[nextState] then
        if self.errorHandler then
            self.errorHandler:report(
                self.errorHandler.CODES.UNEXPECTED_STATE_TRANSITION,
                "Unknown state: " .. tostring(nextState)
            )
        end
        return false
    end

    if nextState == self.current then
        if activityText then
            self.activity = tostring(activityText)
            self:_emit()
        end
        return true
    end

    if not force and not self:canTransition(nextState) then
        if self.errorHandler then
            self.errorHandler:report(
                self.errorHandler.CODES.UNEXPECTED_STATE_TRANSITION,
                tostring(self.current) .. " -> " .. tostring(nextState)
            )
        end
        return false
    end

    self.previous = self.current
    self.current = nextState
    self.enteredAt = os.clock()
    if activityText ~= nil then
        self.activity = tostring(activityText)
    else
        self.activity = nextState
    end

    table.insert(self.history, {
        from = self.previous,
        to = self.current,
        at = self.enteredAt,
        activity = self.activity,
    })
    if #self.history > 100 then
        table.remove(self.history, 1)
    end

    if self.logger then
        self.logger:log("STATE", string.format("%s -> %s (%s)", self.previous, self.current, self.activity))
    end
    self:_emit()
    return true
end

function StateManager:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
end

function StateManager:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb, self.current, self.activity, self.previous)
    end
end

return StateManager
end

__MODULES["RotationConfig"] = function()
-- RotationConfig.luau
-- Schema defaults, normalization, and strict validation for Auto Rotasi settings.
-- Integrated with ConfigManager for per-account JSON persistence.

local RotationConfig = {}
RotationConfig.__index = RotationConfig

RotationConfig.DEFAULTS = {
    -- General Settings (always forced OFF on boot)
    rotationEnabled = false,
    rotationWorldName = "",
    rotationDoorID = "",
    rotationWorldList = "",        -- daftar world rotasi (pisah koma). Kosong = pakai rotationWorldName.
    rotationWorldIndex = 1,        -- checkpoint: world ke berapa yang sedang dikerjakan
    rotationWorldIndexAt = 0,      -- checkpoint: kapan (os.time) disimpan; berlaku 6 jam
    rotationBlockID = 4584,
    rotationSeedID = 4585,
    rotationAutoSeedID = true,
    rotationAutoCollect = true,
    rotationAutoWalk = true,

    -- Harvest Settings
    rotationHarvestEnabled = true,
    rotationHarvestDelayMs = 150,
    rotationMaxBlock = 180,

    -- PNB Settings
    rotationPNBEnabled = true,
    rotationPNBDelayMs = 120,
    rotationPNBActionDelayMs = 100,
    rotationPNBWidth = 5,
    rotationPNBDirection = "UP",
    rotationPNBStartX = 3,
    rotationPNBStartY = 1,

    -- Plant Settings
    rotationPlantEnabled = true,
    rotationPlantDelayMs = 120,
    rotationTargetSeed = 40,

    -- Collect Settings
    rotationCollectAfterHarvest = true,
    rotationCollectAfterPNB = true,
    rotationCollectDelayMs = 5,

    -- Safety Settings
    rotationMaxRetries = 5,
    rotationStuckTimeoutSec = 15,
    rotationScanDelayMs = 100,
    rotationStopOnWorldDisconnect = true,
}

local VALID_WIDTHS = { [1] = true, [3] = true, [5] = true }
local VALID_DIRS = { UP = true, DOWN = true }

local function clampNumber(val, minV, maxV, fallback)
    local n = tonumber(val)
    if not n or n ~= n or math.abs(n) == math.huge then
        return fallback
    end
    if minV and n < minV then n = minV end
    if maxV and n > maxV then n = maxV end
    return n
end

local function normalizeBool(val, fallback)
    if type(val) == "boolean" then
        return val
    end
    return fallback
end

local function normalizeWorldName(val)
    if type(val) ~= "string" then
        return ""
    end
    local trimmed = val:gsub("^%s+", ""):gsub("%s+$", "")
    return string.upper(trimmed)
end

-- Daftar world: dipisah koma / titik koma / spasi / baris baru, huruf besar, tanpa duplikat (maks 50).
local function normalizeWorldList(val)
    if type(val) ~= "string" then
        return ""
    end
    local out, seen = {}, {}
    for token in string.gmatch(val, "[^,;%s]+") do
        local name = string.upper(token)
        if not seen[name] and #out < 50 then
            seen[name] = true
            table.insert(out, name)
        end
    end
    return table.concat(out, ",")
end

local function normalizeDoorId(val)
    if type(val) ~= "string" and type(val) ~= "number" then
        return ""
    end
    local s = tostring(val):gsub("^%s+", ""):gsub("%s+$", "")
    return s
end

local function pick(src, key, legacyKey)
    if src[key] ~= nil then
        return src[key]
    end
    if legacyKey and src[legacyKey] ~= nil then
        return src[legacyKey]
    end
    return nil
end

function RotationConfig.normalize(raw)
    local d = RotationConfig.DEFAULTS
    local src = type(raw) == "table" and raw or {}

    local rawWidth = math.floor(clampNumber(pick(src, "rotationPNBWidth", "rotPnbWidth"), 1, 5, d.rotationPNBWidth))
    local width = VALID_WIDTHS[rawWidth] and rawWidth or d.rotationPNBWidth

    local dirVal = pick(src, "rotationPNBDirection", "rotPnbDirection")
    local rawDir = type(dirVal) == "string" and string.upper(dirVal) or d.rotationPNBDirection
    local dir = VALID_DIRS[rawDir] and rawDir or d.rotationPNBDirection

    local autoSeed = normalizeBool(src.rotationAutoSeedID, d.rotationAutoSeedID)
    local blockId = math.floor(clampNumber(pick(src, "rotationBlockID", "rotBlockId"), 0, 999999, d.rotationBlockID))
    local rawSeed = pick(src, "rotationSeedID", "rotSeedId")
    local seedId = math.floor(clampNumber(rawSeed, 0, 999999, d.rotationSeedID))
    if autoSeed and blockId > 0 and rawSeed == nil then
        seedId = blockId + 1
    end

    return {
        rotationEnabled = false,
        rotationWorldName = normalizeWorldName(pick(src, "rotationWorldName", "rotWorldName")),
        rotationDoorID = normalizeDoorId(src.rotationDoorID),
        rotationWorldList = normalizeWorldList(src.rotationWorldList),
        rotationWorldIndex = math.floor(clampNumber(src.rotationWorldIndex, 1, 50, d.rotationWorldIndex)),
        rotationWorldIndexAt = math.floor(clampNumber(src.rotationWorldIndexAt, 0, 4102444800, d.rotationWorldIndexAt)),
        rotationBlockID = blockId,
        rotationSeedID = seedId,
        rotationAutoSeedID = autoSeed,
        rotationAutoCollect = normalizeBool(src.rotationAutoCollect, d.rotationAutoCollect),
        rotationAutoWalk = normalizeBool(src.rotationAutoWalk, d.rotationAutoWalk),

        rotationHarvestEnabled = normalizeBool(pick(src, "rotationHarvestEnabled", "rotAutoHarvest"), d.rotationHarvestEnabled),
        rotationHarvestDelayMs = math.floor(clampNumber(pick(src, "rotationHarvestDelayMs", "rotHarvestDelayMs"), 50, 5000, d.rotationHarvestDelayMs)),
        rotationMaxBlock = math.floor(clampNumber(pick(src, "rotationMaxBlock", "rotMaxBlockThreshold"), 1, 400, d.rotationMaxBlock)),

        rotationPNBEnabled = normalizeBool(pick(src, "rotationPNBEnabled", "rotAutoPnb"), d.rotationPNBEnabled),
        rotationPNBDelayMs = math.floor(clampNumber(pick(src, "rotationPNBDelayMs", "rotPnbDelayMs"), 50, 5000, d.rotationPNBDelayMs)),
        rotationPNBActionDelayMs = math.floor(clampNumber(src.rotationPNBActionDelayMs, 20, 5000, d.rotationPNBActionDelayMs)),
        rotationPNBWidth = width,
        rotationPNBDirection = dir,
        rotationPNBStartX = math.floor(clampNumber(pick(src, "rotationPNBStartX", "rotPnbX"), 0, 500, d.rotationPNBStartX)),
        rotationPNBStartY = math.floor(clampNumber(pick(src, "rotationPNBStartY", "rotPnbY"), 0, 500, d.rotationPNBStartY)),

        rotationPlantEnabled = normalizeBool(pick(src, "rotationPlantEnabled", "rotAutoPlant"), d.rotationPlantEnabled),
        rotationPlantDelayMs = math.floor(clampNumber(pick(src, "rotationPlantDelayMs", "rotPlantDelayMs"), 50, 5000, d.rotationPlantDelayMs)),
        rotationTargetSeed = math.floor(clampNumber(pick(src, "rotationTargetSeed", "rotSeedThreshold"), 1, 400, d.rotationTargetSeed)),

        rotationCollectAfterHarvest = normalizeBool(src.rotationCollectAfterHarvest, d.rotationCollectAfterHarvest),
        rotationCollectAfterPNB = normalizeBool(src.rotationCollectAfterPNB, d.rotationCollectAfterPNB),
        rotationCollectDelayMs = math.floor(clampNumber(src.rotationCollectDelayMs, 0, 500, d.rotationCollectDelayMs)),

        rotationMaxRetries = math.floor(clampNumber(src.rotationMaxRetries, 1, 20, d.rotationMaxRetries)),
        rotationStuckTimeoutSec = clampNumber(src.rotationStuckTimeoutSec, 3, 120, d.rotationStuckTimeoutSec),
        rotationScanDelayMs = math.floor(clampNumber(src.rotationScanDelayMs, 20, 2000, d.rotationScanDelayMs)),
        rotationStopOnWorldDisconnect = normalizeBool(src.rotationStopOnWorldDisconnect, d.rotationStopOnWorldDisconnect),
    }
end

function RotationConfig.validate(tbl)
    if type(tbl) ~= "table" then
        return false, "Rotation configuration must be a table"
    end
    if type(tbl.rotationBlockID) ~= "number" or tbl.rotationBlockID < 0 or tbl.rotationBlockID > 999999 then
        return false, "rotationBlockID out of range (0..999999)"
    end
    if type(tbl.rotationSeedID) ~= "number" or tbl.rotationSeedID < 0 or tbl.rotationSeedID > 999999 then
        return false, "rotationSeedID out of range (0..999999)"
    end
    if type(tbl.rotationHarvestDelayMs) ~= "number" or tbl.rotationHarvestDelayMs < 50 or tbl.rotationHarvestDelayMs > 5000 then
        return false, "rotationHarvestDelayMs out of range (50..5000)"
    end
    if type(tbl.rotationMaxBlock) ~= "number" or tbl.rotationMaxBlock < 1 or tbl.rotationMaxBlock > 400 then
        return false, "rotationMaxBlock out of range (1..400)"
    end
    if type(tbl.rotationPNBDelayMs) ~= "number" or tbl.rotationPNBDelayMs < 50 or tbl.rotationPNBDelayMs > 5000 then
        return false, "rotationPNBDelayMs out of range (50..5000)"
    end
    if type(tbl.rotationPNBActionDelayMs) ~= "number" or tbl.rotationPNBActionDelayMs < 20 or tbl.rotationPNBActionDelayMs > 5000 then
        return false, "rotationPNBActionDelayMs out of range (20..5000)"
    end
    if not VALID_WIDTHS[tbl.rotationPNBWidth] then
        return false, "rotationPNBWidth must be 1, 3, or 5"
    end
    if not VALID_DIRS[tbl.rotationPNBDirection] then
        return false, "rotationPNBDirection must be UP or DOWN"
    end
    if type(tbl.rotationPNBStartX) ~= "number" or tbl.rotationPNBStartX < 0 or tbl.rotationPNBStartX > 500 then
        return false, "rotationPNBStartX out of range (0..500)"
    end
    if type(tbl.rotationPNBStartY) ~= "number" or tbl.rotationPNBStartY < 0 or tbl.rotationPNBStartY > 500 then
        return false, "rotationPNBStartY out of range (0..500)"
    end
    if type(tbl.rotationPlantDelayMs) ~= "number" or tbl.rotationPlantDelayMs < 50 or tbl.rotationPlantDelayMs > 5000 then
        return false, "rotationPlantDelayMs out of range (50..5000)"
    end
    if type(tbl.rotationTargetSeed) ~= "number" or tbl.rotationTargetSeed < 1 or tbl.rotationTargetSeed > 400 then
        return false, "rotationTargetSeed out of range (1..400)"
    end
    if type(tbl.rotationCollectDelayMs) ~= "number" or tbl.rotationCollectDelayMs < 0 or tbl.rotationCollectDelayMs > 500 then
        return false, "rotationCollectDelayMs out of range (0..500)"
    end
    if type(tbl.rotationMaxRetries) ~= "number" or tbl.rotationMaxRetries < 1 or tbl.rotationMaxRetries > 20 then
        return false, "rotationMaxRetries out of range (1..20)"
    end
    if type(tbl.rotationStuckTimeoutSec) ~= "number" or tbl.rotationStuckTimeoutSec < 3 or tbl.rotationStuckTimeoutSec > 120 then
        return false, "rotationStuckTimeoutSec out of range (3..120)"
    end
    if type(tbl.rotationScanDelayMs) ~= "number" or tbl.rotationScanDelayMs < 20 or tbl.rotationScanDelayMs > 2000 then
        return false, "rotationScanDelayMs out of range (20..2000)"
    end
    return true, nil
end

function RotationConfig.new(configManager, adapter)
    local self = setmetatable({}, RotationConfig)
    self.config = configManager
    self.adapter = adapter
    return self
end

function RotationConfig:get(key)
    return self.config:get(key)
end

function RotationConfig:set(key, value)
    return self.config:set(key, value)
end

function RotationConfig:resolveSeedId()
    local blockId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
    local autoSeed = self.config:get("rotationAutoSeedID") == true
    local seedId = math.floor(tonumber(self.config:get("rotationSeedID")) or 0)

    if autoSeed and blockId > 0 then
        if self.adapter and type(self.adapter.inferSeedId) == "function" then
            local inferred = self.adapter:inferSeedId(blockId)
            if inferred then
                return inferred, true
            end
        end
        return blockId + 1, true
    end

    if seedId > 0 then
        return seedId, false
    end

    if blockId > 0 and self.adapter and type(self.adapter.inferSeedId) == "function" then
        local inferred = self.adapter:inferSeedId(blockId)
        if inferred then
            return inferred, true
        end
    end
    return 0, false
end

function RotationConfig:validateLiveSetup()
    local harvestOn = self:get("rotationHarvestEnabled") == true
    local pnbOn = self:get("rotationPNBEnabled") == true
    local plantOn = self:get("rotationPlantEnabled") == true
    if not (harvestOn or pnbOn or plantOn) then
        return false, "Enable at least one mode (Harvest / PNB / Plant)"
    end

    local blockId = math.floor(tonumber(self:get("rotationBlockID")) or 0)
    local seedId = self:resolveSeedId()

    if pnbOn then
        if blockId <= 0 then
            return false, "Block ID is required for Auto PNB"
        end
        if self.adapter and type(self.adapter.isValidBlockId) == "function" then
            local okB, errB = self.adapter:isValidBlockId(blockId)
            if not okB then
                return false, errB or ("Invalid Block ID #" .. tostring(blockId))
            end
        end
    elseif blockId > 0 and self.adapter and type(self.adapter.isValidBlockId) == "function" then
        local okB, errB = self.adapter:isValidBlockId(blockId)
        if not okB then
            return false, errB or ("Invalid Block ID #" .. tostring(blockId))
        end
    end

    if plantOn then
        if seedId <= 0 then
            return false, "Seed ID is required for Auto Plant"
        end
        if self.adapter and type(self.adapter.isValidSeedId) == "function" then
            local okS, errS = self.adapter:isValidSeedId(seedId)
            if not okS then
                return false, errS or ("Invalid Seed ID #" .. tostring(seedId))
            end
        end
    elseif seedId > 0 and self.adapter and type(self.adapter.isValidSeedId) == "function" then
        local okS, errS = self.adapter:isValidSeedId(seedId)
        if not okS then
            return false, errS or ("Invalid Seed ID #" .. tostring(seedId))
        end
    end

    return true, {
        worldName = tostring(self:get("rotationWorldName") or ""),
        doorId = tostring(self:get("rotationDoorID") or ""),
        blockId = blockId,
        seedId = seedId,
    }
end

return RotationConfig
end

__MODULES["GridFarmConfig"] = function()
-- GridFarmConfig.luau
-- Defaults, normalization, validation, coordinate conversion, and preset management
-- for Custom Grid Farm (separate PUT GRID & BREAK GRID), Auto PNB, and Auto Magnet Collect.

local GridFarmConfig = {}
GridFarmConfig.__index = GridFarmConfig

local DEFAULT_PUT_GRID = {
    ["-2,-1"] = true,
    ["-1,-1"] = true,
    ["0,-1"] = true,
    ["1,-1"] = true,
    ["2,-1"] = true,
}

local DEFAULT_BREAK_GRID = {
    ["-2,-1"] = true,
    ["-1,-1"] = true,
    ["0,-1"] = true,
    ["1,-1"] = true,
    ["2,-1"] = true,
}

local function cloneBoolMap(tbl)
    local out = {}
    if type(tbl) ~= "table" then
        return out
    end
    for k, v in pairs(tbl) do
        if type(k) == "string" and v == true then
            local dx, dy = k:match("^(-?%d+),(-?%d+)$")
            if dx and dy then
                local nx = math.floor(tonumber(dx))
                local ny = math.floor(tonumber(dy))
                if not (nx == 0 and ny == 0) then
                    out[string.format("%d,%d", nx, ny)] = true
                end
            end
        end
    end
    return out
end

local function clonePresets(rawPresets)
    local out = {}
    if type(rawPresets) == "table" then
        for name, p in pairs(rawPresets) do
            if type(name) == "string" and name ~= "" and type(p) == "table" then
                local w = math.clamp(math.floor(tonumber(p.width) or 5), 1, 11)
                local h = math.clamp(math.floor(tonumber(p.height) or 5), 1, 11)
                out[name] = {
                    width = w,
                    height = h,
                    putGrid = cloneBoolMap(p.putGrid),
                    breakGrid = cloneBoolMap(p.breakGrid),
                }
            end
        end
    end
    return out
end

GridFarmConfig.BUILTIN_PRESETS = {
    ["5x1 Above"] = {
        width = 5,
        height = 5,
        putGrid = { ["-2,-1"] = true, ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true, ["2,-1"] = true },
        breakGrid = { ["-2,-1"] = true, ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true, ["2,-1"] = true },
    },
    ["3x1 Above"] = {
        width = 5,
        height = 5,
        putGrid = { ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true },
        breakGrid = { ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true },
    },
    ["5x1 Below"] = {
        width = 5,
        height = 5,
        putGrid = { ["-2,1"] = true, ["-1,1"] = true, ["1,1"] = true, ["2,1"] = true },
        breakGrid = { ["-2,1"] = true, ["-1,1"] = true, ["1,1"] = true, ["2,1"] = true },
    },
    ["3x2 Sides"] = {
        width = 5,
        height = 5,
        putGrid = { ["-1,-1"] = true, ["-1,0"] = true, ["1,-1"] = true, ["1,0"] = true },
        breakGrid = { ["-1,-1"] = true, ["-1,0"] = true, ["1,-1"] = true, ["1,0"] = true },
    },
    ["Cross Around"] = {
        width = 3,
        height = 3,
        putGrid = { ["0,-1"] = true, ["-1,0"] = true, ["1,0"] = true, ["0,1"] = true },
        breakGrid = { ["0,-1"] = true, ["-1,0"] = true, ["1,0"] = true, ["0,1"] = true },
    },
}

GridFarmConfig.DEFAULTS = {
    -- Auto PNB Master & Execution (runtime flag always forced OFF on boot)
    pnbEnabled = false,
    pnbUseCustomGrid = true,
    pnbPlaceDelayMs = 120,
    pnbBreakDelayMs = 100,
    pnbWidth = 5,
    pnbHeight = 5,
    pnbDirection = "UP",
    pnbStartX = 0,
    pnbStartY = 0,
    pnbUseStartPos = false,
    pnbAutoRepeat = true,
    pnbCollectAfterPNB = true,
    pnbCollectAfterBreak = true,
    pnbMaxHitsPerTile = 20,

    -- Custom Grid Farm (strictly separate PUT and BREAK maps keyed by relative "dx,dy")
    gridWidth = 5,
    gridHeight = 5,
    pnbPutGrid = cloneBoolMap(DEFAULT_PUT_GRID),
    pnbBreakGrid = cloneBoolMap(DEFAULT_BREAK_GRID),
    pnbGridPresets = {},
    pnbActivePreset = "5x1 Above",

    -- Auto Magnet Collect Settings (real API only; no walk, no fake magnet)
    magnetEnabled = true,
    magnetCollectSeed = true,
    magnetCollectBlock = true,
    magnetCollectGems = true,
    magnetCollectAfterBreak = true,
    magnetCollectAfterPNB = true,
    magnetCollectDelayMs = 0,
    magnetCollectRadius = 5.0,
    magnetScanDelayMs = 40,
    magnetMaxRetries = 2,
    magnetAutoRetry = true,
    magnetContinuous = true,
    magnetParallel = true,
    magnetParallelBatch = 8,
    magnetProbeEarly = false,

    -- Auto Bank Seed
    bankEnabled = false,
    bankSeedThreshold = 200,
    bankX = 0,
    bankY = 0,
    bankKeepSeed = 0,
    bankStackSize = 200,
    bankDropDelayMs = 350,
    bankDropRemote = "",
    -- Auto Take Block
    takeEnabled = false,
    takeX = 0,
    takeY = 0,
    takeMinBlocks = 0,
    takeRadius = 6.0,
    takeWaitSec = 6.0,
}

local VALID_DIRS = { UP = true, DOWN = true, LEFT = true, RIGHT = true, CUSTOM = true }

local function clampNumber(val, minV, maxV, fallback)
    local n = tonumber(val)
    if not n or n ~= n or math.abs(n) == math.huge then
        return fallback
    end
    if minV and n < minV then n = minV end
    if maxV and n > maxV then n = maxV end
    return n
end

local function normalizeBool(val, fallback)
    if type(val) == "boolean" then
        return val
    end
    return fallback
end

function GridFarmConfig.makeKey(dx, dy)
    return string.format("%d,%d", math.floor(tonumber(dx) or 0), math.floor(tonumber(dy) or 0))
end

function GridFarmConfig.parseKey(key)
    if type(key) ~= "string" then
        return nil, nil
    end
    local dx, dy = key:match("^(-?%d+),(-?%d+)$")
    if not dx or not dy then
        return nil, nil
    end
    return math.floor(tonumber(dx)), math.floor(tonumber(dy))
end

function GridFarmConfig.getCenter(width, height)
    local w = math.max(1, math.floor(tonumber(width) or 5))
    local h = math.max(1, math.floor(tonumber(height) or 5))
    return math.floor(w / 2), math.floor(h / 2)
end

function GridFarmConfig.getRelativeBounds(width, height)
    local w = math.max(1, math.floor(tonumber(width) or 5))
    local h = math.max(1, math.floor(tonumber(height) or 5))
    local cx, cy = GridFarmConfig.getCenter(w, h)
    return -cx, (w - 1) - cx, -cy, (h - 1) - cy
end

function GridFarmConfig.isInBounds(dx, dy, width, height)
    local minDx, maxDx, minDy, maxDy = GridFarmConfig.getRelativeBounds(width, height)
    return dx >= minDx and dx <= maxDx and dy >= minDy and dy <= maxDy
end

function GridFarmConfig.deepClone(val)
    if type(val) ~= "table" then
        return val
    end
    local out = {}
    for k, v in pairs(val) do
        out[k] = GridFarmConfig.deepClone(v)
    end
    return out
end

function GridFarmConfig.normalize(raw)
    local d = GridFarmConfig.DEFAULTS
    local src = type(raw) == "table" and raw or {}

    local rawDir = type(src.pnbDirection) == "string" and string.upper(src.pnbDirection) or d.pnbDirection
    local dir = VALID_DIRS[rawDir] and rawDir or d.pnbDirection

    local gW = math.floor(clampNumber(src.gridWidth, 1, 11, d.gridWidth))
    local gH = math.floor(clampNumber(src.gridHeight, 1, 11, d.gridHeight))

    local putGrid = (type(src.pnbPutGrid) == "table") and cloneBoolMap(src.pnbPutGrid) or cloneBoolMap(DEFAULT_PUT_GRID)
    local breakGrid = (type(src.pnbBreakGrid) == "table") and cloneBoolMap(src.pnbBreakGrid) or cloneBoolMap(DEFAULT_BREAK_GRID)

    return {
        pnbEnabled = false,
        pnbUseCustomGrid = normalizeBool(src.pnbUseCustomGrid, d.pnbUseCustomGrid),
        pnbPlaceDelayMs = math.floor(clampNumber(src.pnbPlaceDelayMs, 30, 5000, d.pnbPlaceDelayMs)),
        pnbBreakDelayMs = math.floor(clampNumber(src.pnbBreakDelayMs, 20, 5000, d.pnbBreakDelayMs)),
        pnbWidth = math.floor(clampNumber(src.pnbWidth, 1, 11, d.pnbWidth)),
        pnbHeight = math.floor(clampNumber(src.pnbHeight, 1, 11, d.pnbHeight)),
        pnbDirection = dir,
        pnbStartX = math.floor(clampNumber(src.pnbStartX, 0, 500, d.pnbStartX)),
        pnbStartY = math.floor(clampNumber(src.pnbStartY, 0, 500, d.pnbStartY)),
        pnbUseStartPos = normalizeBool(src.pnbUseStartPos, d.pnbUseStartPos),
        pnbAutoRepeat = normalizeBool(src.pnbAutoRepeat, d.pnbAutoRepeat),
        pnbCollectAfterPNB = normalizeBool(src.pnbCollectAfterPNB, d.pnbCollectAfterPNB),
        pnbCollectAfterBreak = normalizeBool(src.pnbCollectAfterBreak, d.pnbCollectAfterBreak),
        pnbMaxHitsPerTile = math.floor(clampNumber(src.pnbMaxHitsPerTile, 1, 50, d.pnbMaxHitsPerTile)),

        gridWidth = gW,
        gridHeight = gH,
        pnbPutGrid = putGrid,
        pnbBreakGrid = breakGrid,
        pnbGridPresets = clonePresets(src.pnbGridPresets),
        pnbActivePreset = type(src.pnbActivePreset) == "string" and src.pnbActivePreset or d.pnbActivePreset,

        magnetEnabled = normalizeBool(src.magnetEnabled, d.magnetEnabled),
        magnetCollectSeed = normalizeBool(src.magnetCollectSeed, d.magnetCollectSeed),
        magnetCollectBlock = normalizeBool(src.magnetCollectBlock, d.magnetCollectBlock),
        magnetCollectGems = normalizeBool(src.magnetCollectGems, d.magnetCollectGems),
        magnetCollectAfterBreak = normalizeBool(src.magnetCollectAfterBreak, d.magnetCollectAfterBreak),
        magnetCollectAfterPNB = normalizeBool(src.magnetCollectAfterPNB, d.magnetCollectAfterPNB),
        magnetCollectDelayMs = math.floor(clampNumber(src.magnetCollectDelayMs, 0, 2000, d.magnetCollectDelayMs)),
        magnetCollectRadius = clampNumber(src.magnetCollectRadius, 1.0, 100.0, d.magnetCollectRadius),
        magnetScanDelayMs = math.floor(clampNumber(src.magnetScanDelayMs, 20, 2000, d.magnetScanDelayMs)),
        magnetMaxRetries = math.floor(clampNumber(src.magnetMaxRetries, 0, 10, d.magnetMaxRetries)),
        magnetAutoRetry = normalizeBool(src.magnetAutoRetry, d.magnetAutoRetry),
        magnetContinuous = normalizeBool(src.magnetContinuous, d.magnetContinuous),
        magnetParallel = normalizeBool(src.magnetParallel, d.magnetParallel),
        magnetParallelBatch = math.floor(clampNumber(src.magnetParallelBatch, 1, 30, d.magnetParallelBatch)),
        magnetProbeEarly = normalizeBool(src.magnetProbeEarly, d.magnetProbeEarly),

        bankEnabled = normalizeBool(src.bankEnabled, d.bankEnabled),
        bankSeedThreshold = math.floor(clampNumber(src.bankSeedThreshold, 1, 9999, d.bankSeedThreshold)),
        bankX = math.floor(clampNumber(src.bankX, 0, 500, d.bankX)),
        bankY = math.floor(clampNumber(src.bankY, 0, 500, d.bankY)),
        bankKeepSeed = math.floor(clampNumber(src.bankKeepSeed, 0, 9999, d.bankKeepSeed)),
        bankStackSize = math.floor(clampNumber(src.bankStackSize, 1, 9999, d.bankStackSize)),
        bankDropDelayMs = math.floor(clampNumber(src.bankDropDelayMs, 100, 5000, d.bankDropDelayMs)),
        bankDropRemote = type(src.bankDropRemote) == "string" and src.bankDropRemote or d.bankDropRemote,
        takeEnabled = normalizeBool(src.takeEnabled, d.takeEnabled),
        takeX = math.floor(clampNumber(src.takeX, 0, 500, d.takeX)),
        takeY = math.floor(clampNumber(src.takeY, 0, 500, d.takeY)),
        takeMinBlocks = math.floor(clampNumber(src.takeMinBlocks, 0, 9999, d.takeMinBlocks)),
        takeRadius = clampNumber(src.takeRadius, 1.0, 30.0, d.takeRadius),
        takeWaitSec = clampNumber(src.takeWaitSec, 1.0, 30.0, d.takeWaitSec),
    }
end

function GridFarmConfig.validate(tbl)
    if type(tbl) ~= "table" then
        return false, "Grid farm configuration must be a table"
    end
    if type(tbl.gridWidth) ~= "number" or tbl.gridWidth < 1 or tbl.gridWidth > 11 then
        return false, "gridWidth out of range (1..11)"
    end
    if type(tbl.gridHeight) ~= "number" or tbl.gridHeight < 1 or tbl.gridHeight > 11 then
        return false, "gridHeight out of range (1..11)"
    end
    if type(tbl.pnbPutGrid) ~= "table" then
        return false, "pnbPutGrid must be a table"
    end
    if type(tbl.pnbBreakGrid) ~= "table" then
        return false, "pnbBreakGrid must be a table"
    end
    if type(tbl.pnbGridPresets) ~= "table" then
        return false, "pnbGridPresets must be a table"
    end
    if type(tbl.pnbPlaceDelayMs) ~= "number" or tbl.pnbPlaceDelayMs < 30 or tbl.pnbPlaceDelayMs > 5000 then
        return false, "pnbPlaceDelayMs out of range (30..5000)"
    end
    if type(tbl.pnbBreakDelayMs) ~= "number" or tbl.pnbBreakDelayMs < 20 or tbl.pnbBreakDelayMs > 5000 then
        return false, "pnbBreakDelayMs out of range (20..5000)"
    end
    if not VALID_DIRS[tbl.pnbDirection] then
        return false, "pnbDirection invalid"
    end
    if type(tbl.magnetCollectRadius) ~= "number" or tbl.magnetCollectRadius < 1.0 or tbl.magnetCollectRadius > 100.0 then
        return false, "magnetCollectRadius out of range (1..100)"
    end
    if type(tbl.magnetCollectDelayMs) ~= "number" or tbl.magnetCollectDelayMs < 0 or tbl.magnetCollectDelayMs > 2000 then
        return false, "magnetCollectDelayMs out of range (0..2000)"
    end
    if type(tbl.magnetScanDelayMs) ~= "number" or tbl.magnetScanDelayMs < 20 or tbl.magnetScanDelayMs > 2000 then
        return false, "magnetScanDelayMs out of range (20..2000)"
    end
    if type(tbl.magnetMaxRetries) ~= "number" or tbl.magnetMaxRetries < 0 or tbl.magnetMaxRetries > 10 then
        return false, "magnetMaxRetries out of range (0..10)"
    end
    return true, nil
end

function GridFarmConfig.new(configManager, adapter)
    local self = setmetatable({}, GridFarmConfig)
    self.config = configManager
    self.adapter = adapter
    return self
end

function GridFarmConfig:get(key)
    return self.config:get(key)
end

function GridFarmConfig:set(key, value)
    return self.config:set(key, value)
end

function GridFarmConfig:getDimensions()
    local w = math.floor(tonumber(self.config:get("gridWidth")) or 5)
    local h = math.floor(tonumber(self.config:get("gridHeight")) or 5)
    return math.clamp(w, 1, 11), math.clamp(h, 1, 11)
end

function GridFarmConfig:setDimensions(w, h)
    local nw = math.clamp(math.floor(tonumber(w) or 5), 1, 11)
    local nh = math.clamp(math.floor(tonumber(h) or 5), 1, 11)
    self.config:set("gridWidth", nw)
    self.config:set("gridHeight", nh)
    self.config:set("pnbWidth", nw)
    self.config:set("pnbHeight", nh)
    return nw, nh
end

function GridFarmConfig:_gridKeyForMode(mode)
    return (string.upper(tostring(mode)) == "BREAK") and "pnbBreakGrid" or "pnbPutGrid"
end

function GridFarmConfig:getGridMap(mode)
    local key = self:_gridKeyForMode(mode)
    return cloneBoolMap(self.config:get(key))
end

function GridFarmConfig:setGridMap(mode, map)
    local key = self:_gridKeyForMode(mode)
    return self.config:set(key, cloneBoolMap(map))
end

function GridFarmConfig:isTileSelected(mode, dx, dy)
    local map = self:getGridMap(mode)
    return map[GridFarmConfig.makeKey(dx, dy)] == true
end

function GridFarmConfig:toggleTile(mode, dx, dy)
    local rx = math.floor(tonumber(dx) or 0)
    local ry = math.floor(tonumber(dy) or 0)
    if rx == 0 and ry == 0 then
        return false, "Character tile (ME) cannot be selected"
    end
    local w, h = self:getDimensions()
    if not GridFarmConfig.isInBounds(rx, ry, w, h) then
        return false, "Tile outside current grid dimensions"
    end
    local map = self:getGridMap(mode)
    local k = GridFarmConfig.makeKey(rx, ry)
    local nextState = not (map[k] == true)
    if nextState then
        map[k] = true
    else
        map[k] = nil
    end
    self:setGridMap(mode, map)
    return true, nextState
end

function GridFarmConfig:selectAll(mode)
    local w, h = self:getDimensions()
    local minDx, maxDx, minDy, maxDy = GridFarmConfig.getRelativeBounds(w, h)
    local map = {}
    for dy = minDy, maxDy do
        for dx = minDx, maxDx do
            if not (dx == 0 and dy == 0) then
                map[GridFarmConfig.makeKey(dx, dy)] = true
            end
        end
    end
    self:setGridMap(mode, map)
    return self:countSelected(mode)
end

function GridFarmConfig:clearGrid(mode)
    self:setGridMap(mode, {})
    return 0
end

function GridFarmConfig:resetDefaultGrid(mode)
    if string.upper(tostring(mode)) == "BREAK" then
        self:setGridMap("BREAK", cloneBoolMap(DEFAULT_BREAK_GRID))
    elseif string.upper(tostring(mode)) == "PUT" then
        self:setGridMap("PUT", cloneBoolMap(DEFAULT_PUT_GRID))
    else
        self:setDimensions(5, 5)
        self:setGridMap("PUT", cloneBoolMap(DEFAULT_PUT_GRID))
        self:setGridMap("BREAK", cloneBoolMap(DEFAULT_BREAK_GRID))
    end
end

function GridFarmConfig:countSelected(mode)
    local map = self:getGridMap(mode)
    local w, h = self:getDimensions()
    local n = 0
    for k, v in pairs(map) do
        if v == true then
            local dx, dy = GridFarmConfig.parseKey(k)
            if dx and dy and not (dx == 0 and dy == 0) and GridFarmConfig.isInBounds(dx, dy, w, h) then
                n = n + 1
            end
        end
    end
    return n
end

-- Returns sorted list of { dx, dy, key, wx, wy } relative to anchor (or live feet tile).
function GridFarmConfig:getSelectedOffsets(mode, anchorX, anchorY, includeOutOfGrid)
    local map = self:getGridMap(mode)
    local w, h = self:getDimensions()
    local out = {}
    for k, v in pairs(map) do
        if v == true then
            local dx, dy = GridFarmConfig.parseKey(k)
            if dx and dy and not (dx == 0 and dy == 0) then
                if includeOutOfGrid or GridFarmConfig.isInBounds(dx, dy, w, h) then
                    table.insert(out, {
                        dx = dx,
                        dy = dy,
                        key = k,
                        wx = anchorX and (anchorX + dx) or nil,
                        wy = anchorY and (anchorY + dy) or nil,
                    })
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.dy ~= b.dy then return a.dy < b.dy end
        return a.dx < b.dx
    end)
    return out
end

function GridFarmConfig:buildDirectionPattern(dir, width, height)
    local d = string.upper(tostring(dir or "UP"))
    local w = math.clamp(math.floor(tonumber(width) or 5), 1, 11)
    local h = math.clamp(math.floor(tonumber(height) or 1), 1, 11)
    local map = {}
    if d == "UP" or d == "DOWN" then
        local half = math.floor(w / 2)
        for dx = -half, w - 1 - half do
            for step = 1, math.max(1, math.min(h, 3)) do
                local dy = (d == "DOWN") and step or -step
                if not (dx == 0 and dy == 0) then
                    map[GridFarmConfig.makeKey(dx, dy)] = true
                end
            end
        end
    elseif d == "LEFT" or d == "RIGHT" then
        local half = math.floor(h / 2)
        for dy = -half, h - 1 - half do
            for step = 1, math.max(1, math.min(w, 3)) do
                local dx = (d == "LEFT") and -step or step
                if not (dx == 0 and dy == 0) then
                    map[GridFarmConfig.makeKey(dx, dy)] = true
                end
            end
        end
    end
    return map
end

function GridFarmConfig:getPresetNames()
    local names = {}
    local seen = {}
    for name in pairs(GridFarmConfig.BUILTIN_PRESETS) do
        seen[name] = true
        table.insert(names, name)
    end
    local custom = self.config:get("pnbGridPresets") or {}
    for name in pairs(custom) do
        if not seen[name] then
            seen[name] = true
            table.insert(names, name)
        end
    end
    table.sort(names)
    return names
end

function GridFarmConfig:savePreset(name)
    local clean = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if clean == "" then
        return false, "Preset name cannot be empty"
    end
    local w, h = self:getDimensions()
    local presets = clonePresets(self.config:get("pnbGridPresets"))
    presets[clean] = {
        width = w,
        height = h,
        putGrid = self:getGridMap("PUT"),
        breakGrid = self:getGridMap("BREAK"),
    }
    self.config:set("pnbGridPresets", presets)
    self.config:set("pnbActivePreset", clean)
    self.config:save()
    return true, "Saved preset: " .. clean
end

function GridFarmConfig:loadPreset(name)
    local clean = tostring(name or "")
    local custom = self.config:get("pnbGridPresets") or {}
    local p = custom[clean] or GridFarmConfig.BUILTIN_PRESETS[clean]
    if not p then
        return false, "Preset not found: " .. clean
    end
    self:setDimensions(p.width or 5, p.height or 5)
    self:setGridMap("PUT", cloneBoolMap(p.putGrid))
    self:setGridMap("BREAK", cloneBoolMap(p.breakGrid))
    self.config:set("pnbActivePreset", clean)
    return true, "Loaded preset: " .. clean
end

function GridFarmConfig:deletePreset(name)
    local clean = tostring(name or "")
    local presets = clonePresets(self.config:get("pnbGridPresets"))
    if not presets[clean] then
        return false, "Only custom saved presets can be deleted"
    end
    presets[clean] = nil
    self.config:set("pnbGridPresets", presets)
    self.config:save()
    return true, "Deleted preset: " .. clean
end

function GridFarmConfig:resolveBlockAndSeed()
    local blockId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
    local autoSeed = self.config:get("rotationAutoSeedID") == true
    local seedId = math.floor(tonumber(self.config:get("rotationSeedID")) or 0)
    if autoSeed and blockId > 0 then
        if self.adapter and type(self.adapter.inferSeedId) == "function" then
            local inferred = self.adapter:inferSeedId(blockId)
            if inferred then
                return blockId, inferred, true
            end
        end
        return blockId, blockId + 1, true
    end
    return blockId, seedId, false
end

return GridFarmConfig
end

__MODULES["ConfigManager"] = function()
-- ConfigManager.luau
-- Per-account JSON configuration storage under AccountConfig/<Username>.json
-- with strict schema validation, non-destructive error handling, and account isolation.

local HttpService = game:GetService("HttpService")
local RotationConfig = __require("RotationConfig")
local GridFarmConfig = __require("GridFarmConfig")

local ConfigManager = {}
ConfigManager.__index = ConfigManager

ConfigManager.FOLDER = "AccountConfig"

ConfigManager.DEFAULTS = {
    -- Fishing Settings
    selectedRodId = 0,
    selectedBaitId = 0,
    secondaryBaitId = 0,
    preferredBaitOrder = { 2914, 3012, 3014, 3016, 3018, 3020, 4246, 4248, 3098, 3218, 3432, 5528, 5526 },
    targetMode = "AutoNearest",
    targetOffsetX = 1,
    targetOffsetY = 1,
    autoEquipRod = true,

    -- Fishing Automation Settings
    autoFishingEnabled = false,
    autoCast = true,
    autoHook = true,
    autoReel = true,
    autoBait = true,
    autoSelectBait = false,
    autoSwitchBait = false,
    stopWhenSelectedBaitUnavailable = true,
    autoReconnect = true,

    -- Fishing Delay & Bite/Reel Preferences
    castingDelaySec = 0.65,
    biteTimeoutSec = 20.0,
    reelDelayMs = 60,
    autoSecretFight = true,
    resetDelaySec = 0.40,

    -- Fishing Session Preferences
    maxAttempts = 0,
    stopOnBaitEmpty = true,
    stopOnCriticalError = true,
    reconnectDelaySec = 3.0,
    maxReconnectAttempts = 5,
    lastWorldName = "",

    -- Auto BuyShop Configuration
    autoBuyShopEnabled = false,
    selectedShopItems = {},
    fastPurchaseMode = false,
    instantBuy = true,
    purchaseDelaySec = 0.25,
    autoRetry = true,
    maxPurchaseRetries = 3,
    autoSkipUnavailable = true,
    autoRefreshShop = false,
    shopCategoryFilter = "ALL",
    shopAvailableOnly = false,

    -- Auto Rotasi Configuration (merged from RotationConfig)
    rotationEnabled = RotationConfig.DEFAULTS.rotationEnabled,
    rotationWorldName = RotationConfig.DEFAULTS.rotationWorldName,
    rotationDoorID = RotationConfig.DEFAULTS.rotationDoorID,
    rotationWorldList = RotationConfig.DEFAULTS.rotationWorldList,
    rotationWorldIndex = RotationConfig.DEFAULTS.rotationWorldIndex,
    rotationWorldIndexAt = RotationConfig.DEFAULTS.rotationWorldIndexAt,
    rotationBlockID = RotationConfig.DEFAULTS.rotationBlockID,
    rotationSeedID = RotationConfig.DEFAULTS.rotationSeedID,
    rotationAutoSeedID = RotationConfig.DEFAULTS.rotationAutoSeedID,
    rotationAutoCollect = RotationConfig.DEFAULTS.rotationAutoCollect,
    rotationAutoWalk = RotationConfig.DEFAULTS.rotationAutoWalk,

    rotationHarvestEnabled = RotationConfig.DEFAULTS.rotationHarvestEnabled,
    rotationHarvestDelayMs = RotationConfig.DEFAULTS.rotationHarvestDelayMs,
    rotationMaxBlock = RotationConfig.DEFAULTS.rotationMaxBlock,

    rotationPNBEnabled = RotationConfig.DEFAULTS.rotationPNBEnabled,
    rotationPNBDelayMs = RotationConfig.DEFAULTS.rotationPNBDelayMs,
    rotationPNBActionDelayMs = RotationConfig.DEFAULTS.rotationPNBActionDelayMs,
    rotationPNBWidth = RotationConfig.DEFAULTS.rotationPNBWidth,
    rotationPNBDirection = RotationConfig.DEFAULTS.rotationPNBDirection,
    rotationPNBStartX = RotationConfig.DEFAULTS.rotationPNBStartX,
    rotationPNBStartY = RotationConfig.DEFAULTS.rotationPNBStartY,

    rotationPlantEnabled = RotationConfig.DEFAULTS.rotationPlantEnabled,
    rotationPlantDelayMs = RotationConfig.DEFAULTS.rotationPlantDelayMs,
    rotationTargetSeed = RotationConfig.DEFAULTS.rotationTargetSeed,

    rotationCollectAfterHarvest = RotationConfig.DEFAULTS.rotationCollectAfterHarvest,
    rotationCollectAfterPNB = RotationConfig.DEFAULTS.rotationCollectAfterPNB,
    rotationCollectDelayMs = RotationConfig.DEFAULTS.rotationCollectDelayMs,

    rotationMaxRetries = RotationConfig.DEFAULTS.rotationMaxRetries,
    rotationStuckTimeoutSec = RotationConfig.DEFAULTS.rotationStuckTimeoutSec,
    rotationScanDelayMs = RotationConfig.DEFAULTS.rotationScanDelayMs,
    rotationStopOnWorldDisconnect = RotationConfig.DEFAULTS.rotationStopOnWorldDisconnect,

    -- Auto DirtFarm Configuration
    dirtEnabled = false,
    dirtX0 = 0,
    dirtX1 = 0,
    dirtTopY = 1,
    dirtFloors = 28,
    dirtBlockId = 0,
    dirtHitDelayMs = 200,
    dirtDigBg = true,
    dirtPunchGap = 2,
    dirtFillGaps = true,
    dirtFinalSweep = true,
    dirtPlatforms = false,
    dirtPlatformId = 0,
    dirtStorageWorld = "",
    dirtTrash = false,
    dirtTrashIds = "",
    dirtTrashKeep = 100,
    dirtTrashRemote = "",
    dirtSeedId = 0,
    dirtSeedCount = 24,
    dirtWorlds = "",
    dirtAuto = true,
    dirtReturnX = 37,

    -- GUI Preferences
    guiPosX = -1,
    guiPosY = -1,
    guiMinimized = false,
    guiOpacity = 0.92,
}

for k, v in pairs(GridFarmConfig.DEFAULTS) do
    ConfigManager.DEFAULTS[k] = GridFarmConfig.deepClone(v)
end

local function clampNumber(val, minV, maxV, fallback)
    local n = tonumber(val)
    if not n or n ~= n or math.abs(n) == math.huge then
        return fallback
    end
    if minV and n < minV then n = minV end
    if maxV and n > maxV then n = maxV end
    return n
end

local function normalizeBool(val, fallback)
    if type(val) == "boolean" then
        return val
    end
    return fallback
end

local function normalizeBaitOrder(val, fallback)
    local src = type(val) == "table" and val or fallback
    local out = {}
    local seen = {}
    for _, v in ipairs(src) do
        local id = math.floor(tonumber(v) or 0)
        if id > 0 and not seen[id] then
            seen[id] = true
            table.insert(out, id)
        end
    end
    return out
end

local function normalizeSelectedShopItems(val)
    local out = {}
    if type(val) ~= "table" then
        return out
    end
    for k, v in pairs(val) do
        if type(k) == "string" and k ~= "" and v == true then
            out[k] = true
        elseif type(k) == "number" and type(v) == "string" and v ~= "" then
            out[v] = true
        end
    end
    return out
end

function ConfigManager.new(accountManager, logger, errorHandler)
    local self = setmetatable({}, ConfigManager)
    self.account = accountManager
    self.logger = logger
    self.errorHandler = errorHandler
    self.data = self:normalize(ConfigManager.DEFAULTS)
    self.status = "Default (Not Loaded)"
    self._listeners = {}
    return self
end

function ConfigManager:hasFileAPI()
    return type(writefile) == "function"
        and type(readfile) == "function"
        and type(isfile) == "function"
end

function ConfigManager:getFilePath(usernameOverride)
    local key = usernameOverride
        and tostring(usernameOverride):gsub("[^%w_%-]", "_")
        or self.account:getSafeKey()
    return ConfigManager.FOLDER .. "/" .. key .. ".json"
end

function ConfigManager:normalize(raw)
    local d = ConfigManager.DEFAULTS
    local src = type(raw) == "table" and raw or {}

    local targetMode = (src.targetMode == "ManualOffset") and "ManualOffset" or "AutoNearest"
    local catFilter = (type(src.shopCategoryFilter) == "string" and src.shopCategoryFilter ~= "")
        and src.shopCategoryFilter or d.shopCategoryFilter

    local rotNorm = RotationConfig.normalize(src)

    local out = {
        selectedRodId = math.floor(clampNumber(src.selectedRodId, 0, 999999, d.selectedRodId)),
        selectedBaitId = math.floor(clampNumber(src.selectedBaitId, 0, 999999, d.selectedBaitId)),
        secondaryBaitId = math.floor(clampNumber(src.secondaryBaitId, 0, 999999, d.secondaryBaitId)),
        preferredBaitOrder = normalizeBaitOrder(src.preferredBaitOrder, d.preferredBaitOrder),
        targetMode = targetMode,
        targetOffsetX = math.floor(clampNumber(src.targetOffsetX, -1, 1, d.targetOffsetX)),
        targetOffsetY = math.floor(clampNumber(src.targetOffsetY, -1, 1, d.targetOffsetY)),
        autoEquipRod = normalizeBool(src.autoEquipRod, d.autoEquipRod),

        autoFishingEnabled = false,
        autoCast = normalizeBool(src.autoCast, d.autoCast),
        autoHook = normalizeBool(src.autoHook, d.autoHook),
        autoReel = normalizeBool(src.autoReel, d.autoReel),
        autoBait = normalizeBool(src.autoBait, d.autoBait),
        autoSelectBait = normalizeBool(src.autoSelectBait, d.autoSelectBait),
        autoSwitchBait = normalizeBool(src.autoSwitchBait, d.autoSwitchBait),
        stopWhenSelectedBaitUnavailable = normalizeBool(src.stopWhenSelectedBaitUnavailable, d.stopWhenSelectedBaitUnavailable),
        autoReconnect = normalizeBool(src.autoReconnect, d.autoReconnect),

        castingDelaySec = clampNumber(src.castingDelaySec, 0.2, 10.0, d.castingDelaySec),
        biteTimeoutSec = clampNumber(src.biteTimeoutSec, 6.0, 45.0, d.biteTimeoutSec),
        reelDelayMs = math.floor(clampNumber(src.reelDelayMs, 0, 1000, d.reelDelayMs)),
        autoSecretFight = normalizeBool(src.autoSecretFight, d.autoSecretFight),
        resetDelaySec = clampNumber(src.resetDelaySec, 0.1, 10.0, d.resetDelaySec),

        maxAttempts = math.floor(clampNumber(src.maxAttempts, 0, 100000, d.maxAttempts)),
        stopOnBaitEmpty = normalizeBool(src.stopOnBaitEmpty, d.stopOnBaitEmpty),
        stopOnCriticalError = normalizeBool(src.stopOnCriticalError, d.stopOnCriticalError),
        reconnectDelaySec = clampNumber(src.reconnectDelaySec, 1.0, 30.0, d.reconnectDelaySec),
        maxReconnectAttempts = math.floor(clampNumber(src.maxReconnectAttempts, 1, 20, d.maxReconnectAttempts)),
        lastWorldName = type(src.lastWorldName) == "string" and src.lastWorldName or d.lastWorldName,

        -- BuyShop (always starts OFF safely on boot)
        autoBuyShopEnabled = false,
        selectedShopItems = normalizeSelectedShopItems(src.selectedShopItems),
        fastPurchaseMode = normalizeBool(src.fastPurchaseMode, d.fastPurchaseMode),
        instantBuy = normalizeBool(src.instantBuy, d.instantBuy),
        purchaseDelaySec = clampNumber(src.purchaseDelaySec, 0.08, 10.0, d.purchaseDelaySec),
        autoRetry = normalizeBool(src.autoRetry, d.autoRetry),
        maxPurchaseRetries = math.floor(clampNumber(src.maxPurchaseRetries, 0, 10, d.maxPurchaseRetries)),
        autoSkipUnavailable = normalizeBool(src.autoSkipUnavailable, d.autoSkipUnavailable),
        autoRefreshShop = normalizeBool(src.autoRefreshShop, d.autoRefreshShop),
        shopCategoryFilter = catFilter,
        shopAvailableOnly = normalizeBool(src.shopAvailableOnly, d.shopAvailableOnly),

        -- Auto DirtFarm (always starts OFF safely on boot)
        dirtEnabled = false,
        dirtX0 = math.floor(clampNumber(src.dirtX0, 0, 1000, d.dirtX0)),
        dirtX1 = math.floor(clampNumber(src.dirtX1, 0, 1000, d.dirtX1)),
        dirtTopY = math.floor(clampNumber(src.dirtTopY, 1, 1000, d.dirtTopY)),
        dirtFloors = math.floor(clampNumber(src.dirtFloors, 1, 200, d.dirtFloors)),
        dirtBlockId = math.floor(clampNumber(src.dirtBlockId, 0, 999999, d.dirtBlockId)),
        dirtHitDelayMs = math.floor(clampNumber(src.dirtHitDelayMs, 50, 3000, d.dirtHitDelayMs)),
        dirtPunchGap = math.floor(clampNumber(src.dirtPunchGap, 1, 2, d.dirtPunchGap)),
        dirtDigBg = normalizeBool(src.dirtDigBg, d.dirtDigBg),
        dirtFillGaps = normalizeBool(src.dirtFillGaps, d.dirtFillGaps),
        dirtFinalSweep = normalizeBool(src.dirtFinalSweep, d.dirtFinalSweep),
        dirtPlatforms = normalizeBool(src.dirtPlatforms, d.dirtPlatforms),
        dirtPlatformId = math.floor(clampNumber(src.dirtPlatformId, 0, 999999, d.dirtPlatformId)),
        dirtStorageWorld = tostring(src.dirtStorageWorld or ""),
        dirtTrash = normalizeBool(src.dirtTrash, d.dirtTrash),
        dirtTrashIds = tostring(src.dirtTrashIds or ""),
        dirtTrashKeep = math.floor(clampNumber(src.dirtTrashKeep, 0, 195, d.dirtTrashKeep)),
        dirtTrashRemote = tostring(src.dirtTrashRemote or ""),
        dirtSeedId = math.floor(clampNumber(src.dirtSeedId, 0, 999999, d.dirtSeedId)),
        dirtSeedCount = math.floor(clampNumber(src.dirtSeedCount, 1, 200, d.dirtSeedCount)),
        dirtWorlds = tostring(src.dirtWorlds or ""),
        dirtAuto = normalizeBool(src.dirtAuto, d.dirtAuto),
        dirtReturnX = math.floor(clampNumber(src.dirtReturnX, 0, 1000, d.dirtReturnX)),

        guiPosX = clampNumber(src.guiPosX, -1, 10000, d.guiPosX),
        guiPosY = clampNumber(src.guiPosY, -1, 10000, d.guiPosY),
        guiMinimized = normalizeBool(src.guiMinimized, d.guiMinimized),
        guiOpacity = clampNumber(src.guiOpacity, 0.4, 1.0, d.guiOpacity),
    }

    for k, v in pairs(rotNorm) do
        out[k] = v
    end

    local gridNorm = GridFarmConfig.normalize(src)
    for k, v in pairs(gridNorm) do
        out[k] = v
    end

    return out
end

function ConfigManager:validate(tbl)
    if type(tbl) ~= "table" then
        return false, "Configuration must be a table"
    end
    if type(tbl.castingDelaySec) ~= "number" or tbl.castingDelaySec < 0.2 or tbl.castingDelaySec > 10.0 then
        return false, "castingDelaySec out of range (0.2..10.0)"
    end
    if type(tbl.biteTimeoutSec) ~= "number" or tbl.biteTimeoutSec < 6.0 or tbl.biteTimeoutSec > 45.0 then
        return false, "biteTimeoutSec out of range (6.0..45.0)"
    end
    if type(tbl.reelDelayMs) ~= "number" or tbl.reelDelayMs < 0 or tbl.reelDelayMs > 1000 then
        return false, "reelDelayMs out of range (0..1000)"
    end
    if type(tbl.preferredBaitOrder) ~= "table" then
        return false, "preferredBaitOrder must be an array"
    end
    if type(tbl.selectedShopItems) ~= "table" then
        return false, "selectedShopItems must be a table"
    end
    if type(tbl.purchaseDelaySec) ~= "number" or tbl.purchaseDelaySec < 0.08 or tbl.purchaseDelaySec > 10.0 then
        return false, "purchaseDelaySec out of range (0.08..10.0)"
    end
    local okRot, errRot = RotationConfig.validate(tbl)
    if not okRot then
        return false, errRot
    end
    local okGrid, errGrid = GridFarmConfig.validate(tbl)
    if not okGrid then
        return false, errGrid
    end
    return true, nil
end

function ConfigManager:get(key)
    return self.data[key]
end

function ConfigManager:set(key, value)
    if ConfigManager.DEFAULTS[key] == nil then
        return false, "Unknown config key: " .. tostring(key)
    end
    local candidate = table.clone(self.data)
    if type(value) == "table" and (key == "pnbPutGrid" or key == "pnbBreakGrid" or key == "pnbGridPresets") then
        candidate[key] = GridFarmConfig.deepClone(value)
    else
        candidate[key] = value
    end
    local normalized = self:normalize(candidate)
    -- Preserve active runtime flags when mutating unrelated settings
    normalized.autoFishingEnabled = self.data.autoFishingEnabled
    normalized.autoBuyShopEnabled = self.data.autoBuyShopEnabled
    normalized.rotationEnabled = self.data.rotationEnabled
    normalized.pnbEnabled = self.data.pnbEnabled
    normalized.dirtEnabled = self.data.dirtEnabled
    if key == "autoFishingEnabled" or key == "autoBuyShopEnabled" or key == "rotationEnabled" or key == "pnbEnabled" or key == "dirtEnabled" then
        normalized[key] = (value == true)
    end

    local ok, err = self:validate(normalized)
    if not ok then
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, err)
        end
        return false, err
    end
    self.data = normalized
    self:_emit("change", key, self.data[key])
    return true
end

function ConfigManager:setShopItemSelected(itemKey, selected, autoSave)
    if type(itemKey) ~= "string" or itemKey == "" then
        return false
    end
    local nextMap = table.clone(self.data.selectedShopItems or {})
    if selected then
        nextMap[itemKey] = true
    else
        nextMap[itemKey] = nil
    end
    local ok = self:set("selectedShopItems", nextMap)
    if ok and autoSave then
        self:save()
    end
    return ok
end

function ConfigManager:setManyShopItemsSelected(keyList, selected, autoSave)
    local nextMap = table.clone(self.data.selectedShopItems or {})
    for _, itemKey in ipairs(keyList or {}) do
        if type(itemKey) == "string" and itemKey ~= "" then
            if selected then
                nextMap[itemKey] = true
            else
                nextMap[itemKey] = nil
            end
        end
    end
    local ok = self:set("selectedShopItems", nextMap)
    if ok and autoSave then
        self:save()
    end
    return ok
end

function ConfigManager:load(usernameOverride)
    local path = self:getFilePath(usernameOverride)
    if not self:hasFileAPI() then
        self.status = "File API Unavailable (Defaults)"
        return false, "Executor does not support file APIs"
    end

    local okExists, exists = pcall(isfile, path)
    if not (okExists and exists) then
        self.data = self:normalize(ConfigManager.DEFAULTS)
        self.status = "New Account Default (" .. path .. ")"
        if self.logger then
            self.logger:log("CONFIG", "No existing config for " .. self.account:getUsername() .. "; using defaults")
        end
        self:_emit("reload")
        return false, "Configuration file missing; defaults initialized"
    end

    local okRead, raw = pcall(readfile, path)
    if not okRead or type(raw) ~= "string" or raw == "" then
        self.status = "Read Error (Preserved Current)"
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, "Failed to read " .. path)
        end
        return false, "Failed to read configuration file"
    end

    local okDec, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
    if not okDec or type(decoded) ~= "table" then
        self.status = "Corrupt JSON (Preserved Current)"
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, "Corrupt JSON in " .. path)
        end
        return false, "Invalid JSON format"
    end

    local normalized = self:normalize(decoded)
    local valid, err = self:validate(normalized)
    if not valid then
        self.status = "Validation Failed"
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, err)
        end
        return false, err
    end

    self.data = normalized
    self.status = "Loaded (" .. path .. ")"
    if self.logger then
        self.logger:log("CONFIG", "Loaded account config: " .. path)
    end
    self:_emit("reload")
    return true, self.status
end

function ConfigManager:save(usernameOverride)
    if not self:hasFileAPI() then
        self.status = "Save Unavailable (No File API)"
        return false, "Executor does not support writefile/readfile"
    end

    local okValid, errValid = self:validate(self.data)
    if not okValid then
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, errValid)
        end
        return false, errValid
    end

    if type(makefolder) == "function" then
        local existsOk, exists = false, false
        if type(isfolder) == "function" then
            existsOk, exists = pcall(isfolder, ConfigManager.FOLDER)
        end
        if not (existsOk and exists) then
            local mkOk, mkErr = pcall(makefolder, ConfigManager.FOLDER)
            if not mkOk then
                self.status = "Folder Error"
                return false, "makefolder failed: " .. tostring(mkErr)
            end
        end
    end

    local path = self:getFilePath(usernameOverride)
    local serializable = table.clone(self.data)
    serializable.autoFishingEnabled = false
    serializable.autoBuyShopEnabled = false
    serializable.rotationEnabled = false
    serializable.pnbEnabled = false
    serializable.dirtEnabled = false
    serializable._account = usernameOverride or self.account:getUsername()
    serializable._userId = self.account:getUserId()
    serializable._savedAt = os.time()

    local okEnc, jsonStr = pcall(HttpService.JSONEncode, HttpService, serializable)
    if not okEnc or type(jsonStr) ~= "string" then
        return false, "JSONEncode failed: " .. tostring(jsonStr)
    end

    local okWrite, writeErr = pcall(writefile, path, jsonStr)
    if not okWrite then
        self.status = "Write Failed"
        return false, "writefile failed: " .. tostring(writeErr)
    end

    self.status = "Saved (" .. path .. ")"
    if self.logger then
        self.logger:log("CONFIG", "Saved account config: " .. path)
    end
    self:_emit("status", self.status)
    return true, self.status
end

function ConfigManager:reset(saveAfter)
    self.data = self:normalize(ConfigManager.DEFAULTS)
    self.status = "Reset to Defaults"
    if self.logger then
        self.logger:log("CONFIG", "Account configuration reset to defaults")
    end
    self:_emit("reload")
    if saveAfter then
        return self:save()
    end
    return true, self.status
end

function ConfigManager:getStatus()
    return self.status
end

function ConfigManager:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
end

function ConfigManager:_emit(kind, key, val)
    for _, cb in ipairs(self._listeners) do
        pcall(cb, kind, key, val, self.data)
    end
end

return ConfigManager
end

__MODULES["ClientAdapter"] = function()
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
end

__MODULES["ShopAdapter"] = function()
-- ShopAdapter.luau
-- Verified Growblox Shop API bridge using live Store, WlShop, Net, BuyItem hook,
-- ReplicatedStorage attributes (StorePrices, WlShop), and workspace stock attributes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local ShopAdapter = {}
ShopAdapter.__index = ShopAdapter

function ShopAdapter.new(clientAdapter, errorHandler)
    local self = setmetatable({}, ShopAdapter)
    self.client = clientAdapter
    self.errorHandler = errorHandler

    self.store = nil
    self.wlShop = nil
    self.net = nil
    self.buyHook = nil

    self._cachedGems = nil
    self._lastGemsAt = 0
    self._gemsInFlight = false
    self._alive = true
    self._connections = {}
    self._listeners = {}
    self._watchedStockKeys = {}
    return self
end

function ShopAdapter:_findShared()
    local renvShared = (type(getrenv) == "function" and getrenv().shared) or shared
    if type(renvShared) ~= "table" then
        return nil
    end
    for _, v in pairs(renvShared) do
        if type(v) == "table" and v.Store and v.Net then
            return v
        end
    end
    return nil
end

function ShopAdapter:connect()
    if type(filtergc) == "function" then
        self.store = filtergc("table", { Keys = { "OFFERS", "TABS", "TOKEN_OFFERS", "byKey" } }, true)
        self.wlShop = filtergc("table", { Keys = { "ATTRIBUTE", "DENOMS", "PREFIX" } }, true)
        self.net = filtergc("table", { Keys = { "call", "move", "CALLS" } }, true)
        self.buyHook = filtergc("function", { Constants = { "BuyItem" } }, true)
    end

    if not self.store or not self.net then
        local sh = self:_findShared()
        if sh then
            if not self.store and sh.Store then
                local ok, mod = pcall(require, sh.Store)
                if ok and type(mod) == "table" then
                    self.store = mod
                end
            end
            if not self.net and sh.Net then
                local ok, mod = pcall(require, sh.Net)
                if ok and type(mod) == "table" then
                    self.net = mod
                end
            end
            if not self.wlShop and sh.WlShop then
                local ok, mod = pcall(require, sh.WlShop)
                if ok and type(mod) == "table" then
                    self.wlShop = mod
                end
            end
        end
    end

    if not self.net and self.client and self.client.net then
        self.net = self.client.net
    end

    self:_bindAttributeWatchers()

    if not self:isShopApiReady() then
        return false, "Growblox Store/BuyItem API not found"
    end
    return true
end

function ShopAdapter:_bindAttributeWatchers()
    for _, c in ipairs(self._connections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(self._connections)
    table.clear(self._watchedStockKeys)

    table.insert(self._connections, ReplicatedStorage:GetAttributeChangedSignal("StorePrices"):Connect(function()
        if self._alive then
            self:_emit("ShopChanged", "StorePrices")
        end
    end))

    if self.wlShop and self.wlShop.ATTRIBUTE then
        table.insert(self._connections, ReplicatedStorage:GetAttributeChangedSignal(self.wlShop.ATTRIBUTE):Connect(function()
            if self._alive then
                self:_emit("ShopChanged", "WlShop")
            end
        end))
    end
end

function ShopAdapter:watchStockKeys(keys)
    for _, key in ipairs(keys or {}) do
        if type(key) == "string" and key ~= "" and not self._watchedStockKeys[key] then
            self._watchedStockKeys[key] = true
            local attrName = "StockLeft_" .. key
            table.insert(self._connections, workspace:GetAttributeChangedSignal(attrName):Connect(function()
                if self._alive then
                    self:_emit("StockChanged", key)
                end
            end))
        end
    end
end

function ShopAdapter:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function ShopAdapter:_emit(kind, ...)
    for _, fn in ipairs(self._listeners) do
        pcall(fn, kind, ...)
    end
end

function ShopAdapter:isShopApiReady()
    local hasStore = self.store ~= nil and type(self.store.OFFERS) == "table"
    local hasBuy = self.buyHook ~= nil
        or (self.net ~= nil and type(self.net.call) == "function")
        or (self.client and self.client.world and type(self.client.world.call) == "function")
    return hasStore and hasBuy
end

function ShopAdapter:getServerTime()
    local ok, t = pcall(function()
        return workspace:GetServerTimeNow()
    end)
    if ok and type(t) == "number" and t > 0 then
        return t
    end
    return os.time()
end

function ShopAdapter:getStoreTabs()
    local tabs = {}
    if not self.store or type(self.store.TABS) ~= "table" then
        return tabs
    end
    for _, t in ipairs(self.store.TABS) do
        if type(t) == "table" and type(t.key) == "string" then
            local cleanLabel = tostring(t.label or t.key):gsub("\n", " ")
            table.insert(tabs, { key = t.key, label = cleanLabel })
        end
    end
    if type(self.store.TOKEN_TAB) == "string" then
        table.insert(tabs, { key = self.store.TOKEN_TAB, label = "GROWTOKENS" })
    end
    table.insert(tabs, { key = "donate", label = "DONATE" })
    return tabs
end

function ShopAdapter:getWlShopOffers()
    if not self.wlShop or type(self.wlShop.offers) ~= "function" then
        return {}
    end
    local itemsDb = self.client and self.client.st and self.client.st.Items
    if type(itemsDb) ~= "table" then
        return {}
    end
    local rawAttr = ReplicatedStorage:GetAttribute(self.wlShop.ATTRIBUTE or "WlShop")
    if type(rawAttr) ~= "string" or rawAttr == "" or rawAttr == "[]" then
        return {}
    end
    local okDec, decoded = pcall(HttpService.JSONDecode, HttpService, rawAttr)
    if not okDec or type(decoded) ~= "table" then
        return {}
    end
    local tabKeys = (self.store and self.store.TABS and type(self.wlShop.tabKeys) == "function")
        and self.wlShop.tabKeys(self.store.TABS)
        or { "limiteds" }
    local okOff, offers = pcall(self.wlShop.offers, itemsDb, decoded, nil, self:getServerTime(), tabKeys)
    if okOff and type(offers) == "table" then
        return offers
    end
    return {}
end

function ShopAdapter:getEffectivePrice(offer)
    if type(offer) ~= "table" then
        return 0, false
    end
    if offer.upgrade and self.store and type(self.store.backpackNext) == "function" then
        local inv = self.client and self.client.st and self.client.st.inv
        local cap = inv and tonumber(inv.capacity) or nil
        if cap then
            local ok, nextPrice = pcall(self.store.backpackNext, cap)
            if ok then
                if nextPrice == nil then
                    return 0, true
                end
                if type(nextPrice) == "number" then
                    return nextPrice, false
                end
            end
        end
    end
    if offer.robux then
        return tonumber(offer.robux) or 0, false
    end
    return tonumber(offer.price) or 0, false
end

function ShopAdapter:getStockInfo(offer)
    if type(offer) ~= "table" then
        return nil, nil
    end
    if offer.locks then
        return offer.left, nil
    end
    if offer.stock then
        local attr = workspace:GetAttribute("StockLeft_" .. tostring(offer.key))
        return attr, tonumber(offer.stock)
    end
    return nil, nil
end

function ShopAdapter:getUntilRestockText()
    if self.store and type(self.store.untilRestock) == "function" then
        local ok, txt = pcall(self.store.untilRestock, self:getServerTime())
        if ok and type(txt) == "string" then
            return txt
        end
    end
    return "?"
end

function ShopAdapter:isOnSale(offer, now)
    local t = now or self:getServerTime()
    if offer.dates and self.store and type(self.store.onSale) == "function" then
        local ok, res = pcall(self.store.onSale, offer, t)
        if ok and res == false then
            return false, "Not on sale"
        end
    end
    if offer.month then
        local okDt, dt = pcall(os.date, "!*t", math.floor(t))
        if okDt and type(dt) == "table" and dt.month ~= offer.month then
            return false, "Off-season"
        end
    end
    if offer.ends and t >= offer.ends then
        return false, "Expired"
    end
    return true, nil
end

function ShopAdapter:getGems(forceRefresh)
    local now = os.clock()
    if not forceRefresh and self._cachedGems ~= nil and (now - self._lastGemsAt) < 10.0 then
        return self._cachedGems, true
    end
    if self._gemsInFlight then
        return self._cachedGems or 0, (self._cachedGems ~= nil)
    end
    local net = self.net or (self.client and self.client.net)
    if net and type(net.call) == "function" then
        self._gemsInFlight = true
        local ok, res = pcall(net.call, "GetGems")
        self._gemsInFlight = false
        if ok and type(res) == "number" then
            self._cachedGems = res
            self._lastGemsAt = os.clock()
            return res, true
        end
    end
    return self._cachedGems or 0, (self._cachedGems ~= nil)
end

function ShopAdapter:getGrowtokens()
    if not self.store or not self.client or not self.client:isInventoryApiAvailable() then
        return 0
    end
    local normalId = tonumber(self.store.GROWTOKEN) or 1486
    local megaId = tonumber(self.store.MEGA_GROWTOKEN) or 6802
    return self.client:getInventoryCount(normalId) + 100 * self.client:getInventoryCount(megaId)
end

function ShopAdapter:getWorldLockWorth()
    if not self.wlShop or type(self.wlShop.DENOMS) ~= "table" or not self.client or not self.client:isInventoryApiAvailable() then
        return 0
    end
    local total = 0
    for _, d in ipairs(self.wlShop.DENOMS) do
        total = total + self.client:getInventoryCount(d[1]) * d[2]
    end
    return total
end

function ShopAdapter:getBalanceForCurrency(currency, forceRefresh)
    if currency == "Gems" then
        return self:getGems(forceRefresh)
    elseif currency == "Tokens" then
        return self:getGrowtokens(), true
    elseif currency == "WL" then
        return self:getWorldLockWorth(), true
    end
    return 0, false
end

function ShopAdapter:buyOffer(offerKey)
    if type(offerKey) ~= "string" or offerKey == "" then
        return false, "Invalid offer key", nil
    end

    if not self.buyHook and type(filtergc) == "function" then
        self.buyHook = filtergc("function", { Constants = { "BuyItem" } }, true)
    end

    if type(self.buyHook) == "function" and self.client and type(self.client.callAtGameIdentity) == "function" then
        local okCall, success, errOrNil, newGems = self.client.callAtGameIdentity(self.buyHook, offerKey)
        if not okCall then
            return false, tostring(success), nil
        end
        if success then
            if type(newGems) == "number" then
                self._cachedGems = newGems
                self._lastGemsAt = os.clock()
            end
            return true, "Purchased", { gems = newGems }
        end
        return false, tostring(errOrNil or "Purchase rejected by server"), nil
    end

    local net = self.net or (self.client and self.client.net)
    if net and type(net.call) == "function" then
        local okCall, success, res = pcall(net.call, "BuyItem", offerKey)
        if not okCall then
            return false, tostring(success), nil
        end
        if success and type(res) == "table" then
            local st = self.client and self.client.st
            if st and st.inv then
                for _, rem in ipairs(res.remove or {}) do
                    pcall(st.inv.remove, st.inv, rem[1], rem[2])
                end
                for _, add in ipairs(res.items or {}) do
                    pcall(st.inv.add, st.inv, add[1], add[2])
                end
                if type(res.slots) == "number" then
                    st.inv.capacity = res.slots
                    if st.inv.changed then
                        pcall(function() st.inv.changed:Fire() end)
                    end
                end
            end
            if type(res.gems) == "number" then
                self._cachedGems = res.gems
                self._lastGemsAt = os.clock()
                if st and st.chat and type(st.chat.setGems) == "function" then
                    pcall(st.chat.setGems, res.gems)
                end
            end
            return true, "Purchased", res
        end
        return false, tostring(res or "Purchase rejected by server"), nil
    end

    return false, "Shop BuyItem API unavailable", nil
end

function ShopAdapter:cleanup()
    self._alive = false
    for _, c in ipairs(self._connections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(self._connections)
    table.clear(self._listeners)
end

return ShopAdapter
end

__MODULES["ShopScanner"] = function()
-- ShopScanner.luau
-- Scans live Growblox Shop offers, categories, Item IDs, prices, and stock availability.

local ShopScanner = {}
ShopScanner.__index = ShopScanner

function ShopScanner.new(shopAdapter, purchaseLogger)
    local self = setmetatable({}, ShopScanner)
    self.adapter = shopAdapter
    self.logger = purchaseLogger

    self.items = {}
    self.byKey = {}
    self.categories = { { key = "ALL", label = "All Categories" } }
    self.apiReady = false
    self.lastError = nil
    self.lastScanAt = 0
    self._listeners = {}
    return self
end

function ShopScanner:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function ShopScanner:_emit()
    for _, fn in ipairs(self._listeners) do
        pcall(fn, self.items, self.categories, self.apiReady)
    end
end

function ShopScanner:_buildItemRecord(raw, isToken)
    local key = tostring(raw.key or "")
    if key == "" then
        return nil
    end

    local now = self.adapter:getServerTime()
    local itemId = tonumber(raw.icon)
    if (not itemId or itemId <= 0) and type(raw.items) == "table" and type(raw.items[1]) == "table" then
        itemId = tonumber(raw.items[1][1])
    end
    itemId = itemId or 0

    local currency = "Gems"
    if raw.robux then
        currency = "Robux"
    elseif isToken or raw.token then
        currency = "Tokens"
    elseif raw.locks then
        currency = "WL"
    end

    local price, maxed = self.adapter:getEffectivePrice(raw)
    local stockLeft, stockMax = self.adapter:getStockInfo(raw)
    local onSale, saleReason = self.adapter:isOnSale(raw, now)
    local autoBuyable = (raw.robux == nil) and (raw.gacha ~= true)

    local stockText = "Unlimited"
    if raw.stock then
        if stockLeft == -1 then
            stockText = "Dec Only"
        elseif stockLeft == 0 then
            stockText = string.format("0/%d (%s)", stockMax or raw.stock, self.adapter:getUntilRestockText())
        elseif type(stockLeft) == "number" then
            stockText = string.format("%d/%d", stockLeft, stockMax or raw.stock)
        else
            stockText = string.format("?/%d", stockMax or raw.stock)
        end
    elseif raw.locks then
        stockText = stockLeft and string.format("%d left", stockLeft) or "Timed"
    end

    local available = false
    local statusText = "Unavailable"
    if not autoBuyable then
        statusText = raw.robux and "Robux Only" or "Gacha"
    elseif maxed then
        statusText = "Maxed"
    elseif not onSale then
        statusText = saleReason or "Not On Sale"
    elseif stockLeft == -1 then
        statusText = "Off-Season"
    elseif type(stockLeft) == "number" and stockLeft <= 0 then
        statusText = "Out of Stock"
    else
        available = true
        statusText = "Available"
    end

    return {
        key = key,
        name = tostring(raw.name or key),
        itemId = itemId,
        category = tostring(raw.tab or "other"),
        currency = currency,
        price = price,
        stockLeft = stockLeft,
        stockMax = stockMax,
        stockText = stockText,
        autoBuyable = autoBuyable,
        available = available,
        statusText = statusText,
        lastTxStatus = "-",
        blurb = tostring(raw.blurb or ""),
        hasStockAttr = (raw.stock ~= nil),
        raw = raw,
    }
end

function ShopScanner:scan()
    if not self.adapter:isShopApiReady() then
        self.apiReady = false
        self.lastError = "Shop API unavailable"
        table.clear(self.items)
        table.clear(self.byKey)
        self.categories = { { key = "ALL", label = "All Categories" } }
        self:_emit()
        return false, self.lastError, self.items
    end

    local store = self.adapter.store
    local newItems = {}
    local newByKey = {}
    local stockWatchKeys = {}
    local seenCat = { ALL = true }
    local cats = { { key = "ALL", label = "All Categories" } }

    for _, t in ipairs(self.adapter:getStoreTabs()) do
        if not seenCat[t.key] then
            seenCat[t.key] = true
            table.insert(cats, { key = t.key, label = t.label })
        end
    end

    local function ingest(raw, isToken)
        local rec = self:_buildItemRecord(raw, isToken)
        if not rec then return end
        local prev = self.byKey[rec.key]
        if prev and prev.lastTxStatus then
            rec.lastTxStatus = prev.lastTxStatus
        end
        newByKey[rec.key] = rec
        table.insert(newItems, rec)
        if rec.hasStockAttr then
            table.insert(stockWatchKeys, rec.key)
        end
        if not seenCat[rec.category] then
            seenCat[rec.category] = true
            table.insert(cats, { key = rec.category, label = string.upper(rec.category) })
        end
    end

    for _, offer in ipairs(store.OFFERS or {}) do
        ingest(offer, false)
    end
    for _, offer in ipairs(store.TOKEN_OFFERS or {}) do
        ingest(offer, true)
    end
    for _, offer in ipairs(self.adapter:getWlShopOffers()) do
        ingest(offer, false)
    end

    self.items = newItems
    self.byKey = newByKey
    self.categories = cats
    self.apiReady = true
    self.lastError = nil
    self.lastScanAt = os.clock()

    self.adapter:watchStockKeys(stockWatchKeys)
    self:_emit()
    return true, nil, self.items
end

function ShopScanner:refreshDynamicStates()
    if not self.apiReady then
        return self:scan()
    end
    for _, rec in ipairs(self.items) do
        local updated = self:_buildItemRecord(rec.raw, rec.currency == "Tokens")
        if updated then
            rec.price = updated.price
            rec.stockLeft = updated.stockLeft
            rec.stockMax = updated.stockMax
            rec.stockText = updated.stockText
            rec.available = updated.available
            rec.statusText = updated.statusText
        end
    end
    self.lastScanAt = os.clock()
    self:_emit()
    return true, nil, self.items
end

function ShopScanner:refreshItem(key)
    local rec = self.byKey[key]
    if not rec then return end
    local u = self:_buildItemRecord(rec.raw, rec.currency == "Tokens")
    if u then
        rec.price, rec.stockLeft, rec.stockMax = u.price, u.stockLeft, u.stockMax
        rec.stockText, rec.available, rec.statusText = u.stockText, u.available, u.statusText
    end
end

function ShopScanner:getItems()
    return self.items
end

function ShopScanner:getItem(key)
    return self.byKey[key]
end

function ShopScanner:getCategories()
    return self.categories
end

return ShopScanner
end

__MODULES["PurchaseManager"] = function()
-- PurchaseManager.luau
-- Sequential transaction queue manager with strict single-flight transaction lock,
-- duplicate purchase protection, balance/stock validation, and bounded retries.

local PurchaseManager = {}
PurchaseManager.__index = PurchaseManager

local function formatComma(n)
    local num = math.floor(tonumber(n) or 0)
    local str = tostring(num)
    while true do
        local updated, k = string.gsub(str, "^(-?%d+)(%d%d%d)", "%1,%2")
        str = updated
        if k == 0 then
            break
        end
    end
    return str
end

local function isNonRetryableError(msg)
    local l = string.lower(tostring(msg or ""))
    return string.find(l, "enough", 1, true) ~= nil
        or string.find(l, "afford", 1, true) ~= nil
        or string.find(l, "sold out", 1, true) ~= nil
        or string.find(l, "out of stock", 1, true) ~= nil
        or string.find(l, "december", 1, true) ~= nil
        or string.find(l, "backpack", 1, true) ~= nil
        or string.find(l, "full", 1, true) ~= nil
        or string.find(l, "max", 1, true) ~= nil
        or string.find(l, "limit", 1, true) ~= nil
        or string.find(l, "not on sale", 1, true) ~= nil
        or string.find(l, "no such", 1, true) ~= nil
end

function PurchaseManager.new(shopAdapter, shopScanner, config, purchaseLogger, errorHandler)
    local self = setmetatable({}, PurchaseManager)
    self.adapter = shopAdapter
    self.scanner = shopScanner
    self.config = config
    self.logger = purchaseLogger
    self.errorHandler = errorHandler

    self._txLock = false
    self._activeKey = nil
    self._txSeq = 0

    self.stats = {
        purchased = 0,
        failed = 0,
        skipped = 0,
        spentGems = 0,
        spentTokens = 0,
        spentWL = 0,
    }
    return self
end

function PurchaseManager:isLocked()
    return self._txLock == true
end

function PurchaseManager:resetStats()
    self.stats.purchased = 0
    self.stats.failed = 0
    self.stats.skipped = 0
    self.stats.spentGems = 0
    self.stats.spentTokens = 0
    self.stats.spentWL = 0
end

function PurchaseManager:_recordSpend(currency, amount)
    if currency == "Gems" then
        self.stats.spentGems = self.stats.spentGems + amount
    elseif currency == "Tokens" then
        self.stats.spentTokens = self.stats.spentTokens + amount
    elseif currency == "WL" then
        self.stats.spentWL = self.stats.spentWL + amount
    end
end

function PurchaseManager:executePurchase(item, shouldContinue)
    if type(item) ~= "table" or type(item.key) ~= "string" then
        self.stats.skipped = self.stats.skipped + 1
        return "SKIPPED", "Invalid item record"
    end

    local priceText = string.format("%s %s", formatComma(item.price), tostring(item.currency))

    if self._txLock then
        return "LOCKED", "Transaction already in progress"
    end

    self.scanner:refreshItem(item.key)
    local fresh = self.scanner:getItem(item.key) or item

    if not fresh.autoBuyable or not fresh.available then
        fresh.lastTxStatus = fresh.statusText
        self.stats.skipped = self.stats.skipped + 1
        self.logger:log("SKIPPED", fresh.name, fresh.itemId, priceText, fresh.statusText)
        return "SKIPPED", fresh.statusText
    end

    if type(fresh.price) ~= "number" or fresh.price <= 0 then
        fresh.lastTxStatus = "Invalid price"
        self.stats.skipped = self.stats.skipped + 1
        self.logger:log("SKIPPED", fresh.name, fresh.itemId, priceText, "Invalid price")
        return "SKIPPED", "Invalid price"
    end

    local balance, balKnown = self.adapter:getBalanceForCurrency(fresh.currency, false)
    if balKnown and balance < fresh.price then
        balance, balKnown = self.adapter:getBalanceForCurrency(fresh.currency, true)
    end
    if balKnown and balance < fresh.price then
        local msg = string.format("Insufficient %s (%s < %s)", fresh.currency, formatComma(balance), formatComma(fresh.price))
        if fresh.lastTxStatus ~= "No " .. fresh.currency then
            fresh.lastTxStatus = "No " .. fresh.currency
            self.stats.skipped = self.stats.skipped + 1
            self.logger:log("SKIPPED", fresh.name, fresh.itemId, priceText, msg)
        end
        return "SKIPPED", msg
    end

    local autoRetry = self.config:get("autoRetry") == true
    local maxRetries = autoRetry and (tonumber(self.config:get("maxPurchaseRetries")) or 3) or 0
    local totalAttempts = 1 + math.max(0, maxRetries)

    local lastErr = "Purchase failed"
    for attempt = 1, totalAttempts do
        if shouldContinue and not shouldContinue() then
            return "CANCELLED", "Cancelled"
        end
        if self._txLock then
            return "LOCKED", "Transaction lock busy"
        end

        self._txLock = true
        self._activeKey = fresh.key
        self._txSeq = self._txSeq + 1

        local okCall, okBuy, msgBuy = pcall(self.adapter.buyOffer, self.adapter, fresh.key)

        self._txLock = false
        self._activeKey = nil

        if not okCall then
            lastErr = tostring(okBuy)
        elseif okBuy then
            self.stats.purchased = self.stats.purchased + 1
            self:_recordSpend(fresh.currency, fresh.price)
            fresh.lastTxStatus = "Bought"
            self.logger:log("SUCCESS", fresh.name, fresh.itemId, priceText, "Purchased successfully")
            self.scanner:refreshItem(fresh.key)
            return "SUCCESS", "Purchased " .. fresh.name
        else
            lastErr = tostring(msgBuy or "Rejected")
        end

        if isNonRetryableError(lastErr) or attempt >= totalAttempts then
            break
        end

        self.logger:log("RETRY", fresh.name, fresh.itemId, priceText,
            string.format("Retry %d/%d after error: %s", attempt, maxRetries, lastErr))
        task.wait(self.config:get("instantBuy") and 0 or 0.35)
    end

    fresh.lastTxStatus = "Failed"
    self.stats.failed = self.stats.failed + 1
    self.logger:log("FAILED", fresh.name, fresh.itemId, priceText, lastErr)
    if self.errorHandler then
        self.errorHandler:report(self.errorHandler.CODES.PURCHASE_FAILED,
            string.format("%s (#%d): %s", fresh.name, fresh.itemId, lastErr), { critical = false })
    end
    self.scanner:refreshItem(fresh.key)
    return "FAILED", lastErr
end

return PurchaseManager
end

__MODULES["AutoBuyShop"] = function()
-- AutoBuyShop.luau
-- Independent Automated Purchase Controller for Growblox Shop.
-- Supports sequential purchasing, Fast Purchase Mode, pause/resume/stop, and live monitor.

local AutoBuyShop = {}
AutoBuyShop.__index = AutoBuyShop

local function formatComma(n)
    local num = math.floor(tonumber(n) or 0)
    local str = tostring(num)
    while true do
        local updated, k = string.gsub(str, "^(-?%d+)(%d%d%d)", "%1,%2")
        str = updated
        if k == 0 then
            break
        end
    end
    return str
end

function AutoBuyShop.new(deps)
    local self = setmetatable({}, AutoBuyShop)
    self.adapter = deps.adapter
    self.scanner = deps.scanner
    self.purchaseManager = deps.purchaseManager
    self.config = deps.config
    self.account = deps.account
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler

    self.running = false
    self.paused = false
    self._runToken = 0

    self.currentItemName = "-"
    self.currentItemId = 0
    self.purchaseStatus = "Idle"

    self._monitorListeners = {}
    self._adapterUnsub = nil
    return self
end

function AutoBuyShop:subscribeMonitor(cb)
    if type(cb) == "function" then
        table.insert(self._monitorListeners, cb)
    end
end

function AutoBuyShop:_emitMonitor()
    for _, cb in ipairs(self._monitorListeners) do
        pcall(cb)
    end
end

function AutoBuyShop:bindEvents()
    if self._adapterUnsub then
        pcall(self._adapterUnsub)
        self._adapterUnsub = nil
    end
    self._adapterUnsub = self.adapter:subscribe(function(kind)
        if kind == "ShopChanged" or kind == "StockChanged" then
            if self.config:get("autoRefreshShop") == true or kind == "StockChanged" then
                self.scanner:refreshDynamicStates()
                self:_emitMonitor()
            end
        end
    end)
end

function AutoBuyShop:unbindEvents()
    if self._adapterUnsub then
        pcall(self._adapterUnsub)
        self._adapterUnsub = nil
    end
end

function AutoBuyShop:refreshShop()
    local ok, err = self.scanner:scan()
    if not ok then
        self.purchaseStatus = tostring(err or "Shop API unavailable")
        self.logger:log("ERROR", "-", 0, "-", self.purchaseStatus)
    else
        self.adapter:getGems(true)
        self.logger:log("INFO", "Shop List", 0, "-", string.format("Refreshed %d shop items", #self.scanner:getItems()))
    end
    self:_emitMonitor()
    return ok, err
end

function AutoBuyShop:getSelectedQueue()
    local selectedMap = self.config:get("selectedShopItems") or {}
    local queue = {}
    for _, item in ipairs(self.scanner:getItems()) do
        if selectedMap[item.key] == true then
            table.insert(queue, item)
        end
    end
    return queue
end

function AutoBuyShop:getSelectedCount()
    local selectedMap = self.config:get("selectedShopItems") or {}
    local cnt = 0
    for _, v in pairs(selectedMap) do
        if v == true then
            cnt = cnt + 1
        end
    end
    return cnt
end

function AutoBuyShop:start()
    if self.running then
        if self.paused then
            return self:resume()
        end
        return false, "Auto BuyShop already running"
    end

    if not self.adapter:isShopApiReady() then
        local okConn, errConn = self.adapter:connect()
        if not okConn then
            self.purchaseStatus = "Shop API Unavailable"
            self.logger:log("ERROR", "-", 0, "-", tostring(errConn))
            self:_emitMonitor()
            return false, errConn
        end
    end

    if #self.scanner:getItems() == 0 then
        self.scanner:scan()
    end

    if self:getSelectedCount() == 0 then
        self.purchaseStatus = "No shop items selected"
        self.logger:log("INFO", "-", 0, "-", "Select at least 1 shop item before starting")
        self:_emitMonitor()
        return false, "No shop items selected"
    end

    self._runToken = self._runToken + 1
    local token = self._runToken
    self.running = true
    self.paused = false
    self.purchaseStatus = "Running"
    self.config:set("autoBuyShopEnabled", true)
    self.logger:log("INIT", "Auto BuyShop", 0, "-",
        string.format("Started for %s (%d selected)", self.account:getUsername(), self:getSelectedCount()))

    task.spawn(function()
        self:_runLoop(token)
    end)

    self:_emitMonitor()
    return true
end

function AutoBuyShop:stop(reason)
    self._runToken = self._runToken + 1
    self.running = false
    self.paused = false
    self.config:set("autoBuyShopEnabled", false)
    self.currentItemName = "-"
    self.currentItemId = 0
    self.purchaseStatus = reason or "Stopped"
    self.logger:log("STOP", "Auto BuyShop", 0, "-", self.purchaseStatus)
    self:_emitMonitor()
    return true
end

function AutoBuyShop:pause()
    if not self.running or self.paused then
        return false
    end
    self.paused = true
    self.purchaseStatus = "Paused"
    self.logger:log("PAUSE", "Auto BuyShop", 0, "-", "Paused by user")
    self:_emitMonitor()
    return true
end

function AutoBuyShop:resume()
    if not self.running or not self.paused then
        return false
    end
    self.paused = false
    self.purchaseStatus = "Resumed"
    self.logger:log("RESUME", "Auto BuyShop", 0, "-", "Resumed by user")
    self:_emitMonitor()
    return true
end

function AutoBuyShop:_isTokenValid(token)
    return self.running and self._runToken == token
end

function AutoBuyShop:_getStepDelay()
    if self.config:get("instantBuy") == true then
        return 0 -- task.wait(0) tetap memberi 1 frame agar game tidak freeze
    end
    if self.config:get("fastPurchaseMode") == true then
        return 0.08
    end
    return math.max(0.08, tonumber(self.config:get("purchaseDelaySec")) or 0.25)
end

function AutoBuyShop:_runLoop(token)
    local function shouldContinue()
        return self:_isTokenValid(token) and not self.paused
    end

    local cooldown = {} -- item gagal / saldo kurang tidak dicoba terus-menerus
    local lastUiRefresh = 0

    while self:_isTokenValid(token) do
        if self.paused then
            task.wait(0.12)
            continue
        end

        if os.clock() - lastUiRefresh >= 0.5 then
            lastUiRefresh = os.clock()
            self.scanner:refreshDynamicStates()
        end

        local queue = self:getSelectedQueue()
        if #queue == 0 then
            self:stop("No selected items")
            return
        end

        local bought = 0

        for _, item in ipairs(queue) do
            if not shouldContinue() then break end
            if os.clock() < (cooldown[item.key] or 0) then continue end

            self.scanner:refreshItem(item.key)
            local fresh = self.scanner:getItem(item.key) or item
            self.currentItemName = fresh.name
            self.currentItemId = fresh.itemId

            if not fresh.autoBuyable or not fresh.available then
                if self.config:get("autoSkipUnavailable") ~= true then
                    self.purchaseStatus = "Waiting: " .. fresh.name .. " (" .. fresh.statusText .. ")"
                    break
                end
                if fresh.lastTxStatus ~= fresh.statusText then -- log sekali saja
                    fresh.lastTxStatus = fresh.statusText
                    self.purchaseManager.stats.skipped += 1
                    self.logger:log("SKIPPED", fresh.name, fresh.itemId,
                        string.format("%s %s", formatComma(fresh.price), fresh.currency), fresh.statusText)
                end
                continue
            end

            local outcome, msg = self.purchaseManager:executePurchase(fresh, shouldContinue)
            if outcome == "CANCELLED" then break end

            if outcome == "SUCCESS" then
                bought += 1
                self.purchaseStatus = "Bought " .. fresh.name
            else
                cooldown[item.key] = os.clock() + (self.config:get("instantBuy") and 0 or 1)
                self.purchaseStatus = outcome .. ": " .. tostring(msg)
            end

            self:_emitMonitor()
            task.wait(self:_getStepDelay())
        end

        if bought == 0 then
            self:_emitMonitor()
            task.wait(self.config:get("instantBuy") and 0 or 0.1)
        end
    end
end

function AutoBuyShop:getLiveSnapshot()
    local gems, gemsKnown = self.adapter:getGems(false)
    local tokens = self.adapter:getGrowtokens()
    local wls = self.adapter:getWorldLockWorth()
    local currencyText = string.format("%s Gems | %s Tok | %s WL",
        gemsKnown and formatComma(gems) or "?",
        formatComma(tokens),
        formatComma(wls))

    local s = self.purchaseManager.stats
    local spendParts = {}
    if s.spentGems > 0 or (s.spentTokens == 0 and s.spentWL == 0) then
        table.insert(spendParts, formatComma(s.spentGems) .. " Gems")
    end
    if s.spentTokens > 0 then
        table.insert(spendParts, formatComma(s.spentTokens) .. " Tok")
    end
    if s.spentWL > 0 then
        table.insert(spendParts, formatComma(s.spentWL) .. " WL")
    end

    local statusFlag = "OFF"
    if self.running then
        statusFlag = self.paused and "PAUSED" or "ON"
    end

    return {
        autoBuyShopStatus = statusFlag,
        currentItem = self.currentItemName,
        currentItemId = self.currentItemId,
        purchaseStatus = self.purchaseStatus,
        totalSelected = self:getSelectedCount(),
        totalPurchased = s.purchased,
        totalFailed = s.failed,
        totalSkipped = s.skipped,
        currentCurrency = currencyText,
        totalSpending = table.concat(spendParts, " | "),
    }
end

function AutoBuyShop:cleanup()
    self:unbindEvents()
    self:stop("Module cleanup")
end

return AutoBuyShop
end

__MODULES["AutoBait"] = function()
-- AutoBait.luau
-- Manages bait selection, preference priority, inventory validation, and switching.

local AutoBait = {}
AutoBait.__index = AutoBait

function AutoBait.new(adapter, config, logger, errorHandler)
    local self = setmetatable({}, AutoBait)
    self.adapter = adapter
    self.config = config
    self.logger = logger
    self.errorHandler = errorHandler
    self.lastStatusText = "Unknown"
    self.lastBaitId = nil
    self.lastCount = nil
    self.lastNotification = nil
    return self
end

function AutoBait:getAvailableList()
    return self.adapter:getAllBaits()
end

function AutoBait:_tryCandidate(baitId, waterEnv)
    if type(baitId) ~= "number" or baitId <= 0 then
        return nil, 0, "Invalid bait ID"
    end
    if not self.adapter:isValidBaitId(baitId) then
        return nil, 0, "Unsupported bait ID: " .. tostring(baitId)
    end
    local okCnt, cnt = self.adapter:getInventoryCountSafe(baitId)
    if not okCnt then
        return nil, nil, "Inventory API unavailable"
    end
    local name = self.adapter:getItemName(baitId)
    if cnt <= 0 then
        return nil, 0, name .. " unavailable (0)"
    end
    if waterEnv ~= nil and not self.adapter:baitFits(baitId, waterEnv) then
        return nil, cnt, string.format("%s incompatible with %s water", name, tostring(waterEnv))
    end
    return baitId, cnt, nil
end

function AutoBait:resolveBait(waterEnv)
    if not self.adapter:isInventoryApiAvailable() then
        self.lastBaitId = nil
        self.lastCount = nil
        self.lastStatusText = "Unknown"
        self.lastNotification = "Inventory API unavailable: bait quantity Unknown."
        return nil, nil, "Inventory API unavailable (Bait status Unknown)"
    end

    local primaryId = tonumber(self.config:get("selectedBaitId")) or 0
    local secondaryId = tonumber(self.config:get("secondaryBaitId")) or 0
    local autoBaitEnabled = self.config:get("autoBait") == true
    local autoSelect = self.config:get("autoSelectBait") == true
    local autoSwitch = self.config:get("autoSwitchBait") == true
    local order = self.config:get("preferredBaitOrder") or {}

    if primaryId > 0 then
        local okId, cnt, err = self:_tryCandidate(primaryId, waterEnv)
        if okId then
            self.lastBaitId = okId
            self.lastCount = cnt
            self.lastStatusText = string.format("%s (%d)", self.adapter:getItemName(okId), cnt)
            self.lastNotification = nil
            if autoBaitEnabled then
                self.adapter:selectInventoryItem(okId)
            end
            return okId, cnt, nil
        end

        if not (autoSelect and autoSwitch) then
            self.lastBaitId = primaryId
            self.lastCount = cnt or 0
            self.lastStatusText = string.format("%s (Unavailable)", self.adapter:getItemName(primaryId))
            self.lastNotification = err
            return nil, cnt or 0, err
        end
    elseif not autoSelect then
        self.lastBaitId = nil
        self.lastCount = 0
        self.lastStatusText = "Unavailable (None Selected)"
        self.lastNotification = "No bait selected and Auto Select Bait is OFF."
        return nil, 0, "No bait selected and Auto Select Bait is OFF"
    end

    local candidates = {}
    local seen = {}
    if secondaryId > 0 then
        seen[secondaryId] = true
        table.insert(candidates, secondaryId)
    end
    for _, id in ipairs(order) do
        if type(id) == "number" and id > 0 and not seen[id] and id ~= primaryId then
            seen[id] = true
            table.insert(candidates, id)
        end
    end

    for _, cid in ipairs(candidates) do
        local okId, cnt = self:_tryCandidate(cid, waterEnv)
        if okId then
            local name = self.adapter:getItemName(okId)
            self.lastBaitId = okId
            self.lastCount = cnt
            self.lastStatusText = string.format("%s (%d)", name, cnt)
            if primaryId > 0 and primaryId ~= okId then
                local msg = string.format("Switched bait from %s to %s (%d)", self.adapter:getItemName(primaryId), name, cnt)
                self.lastNotification = msg
                if self.logger then
                    self.logger:log("BAIT", msg)
                end
            else
                self.lastNotification = nil
            end
            if autoBaitEnabled then
                self.adapter:selectInventoryItem(okId)
            end
            return okId, cnt, nil
        end
    end

    self.lastBaitId = primaryId > 0 and primaryId or nil
    self.lastCount = 0
    self.lastStatusText = "Unavailable (0)"
    self.lastNotification = "No configured preferred bait available in inventory."
    return nil, 0, "Configured primary/secondary/preferred baits unavailable"
end

function AutoBait:getSelectionInfo()
    local invOk = self.adapter:isInventoryApiAvailable()
    local selectedId = tonumber(self.config:get("selectedBaitId")) or 0
    local autoSelect = self.config:get("autoSelectBait") == true

    if not invOk then
        local selName = selectedId > 0
            and (self.adapter:isValidBaitId(selectedId) and self.adapter:getItemName(selectedId) or ("Invalid #" .. tostring(selectedId)))
            or (autoSelect and "Auto (Preference Order)" or "None")
        return {
            invAvailable = false,
            selectedId = selectedId,
            selectedName = selName,
            quantityText = "Unknown",
            statusText = "Unknown",
            available = false,
            notification = "Inventory API unavailable: quantity cannot be verified.",
        }
    end

    if selectedId > 0 then
        if not self.adapter:isValidBaitId(selectedId) then
            return {
                invAvailable = true,
                selectedId = selectedId,
                selectedName = "Unsupported #" .. tostring(selectedId),
                quantityText = "0",
                statusText = "Unavailable",
                available = false,
                notification = "Configured bait ID is not supported by Fishing.BAITS.",
            }
        end
        local name = self.adapter:getItemName(selectedId)
        local okCnt, cnt = self.adapter:getInventoryCountSafe(selectedId)
        if not okCnt then
            return {
                invAvailable = false,
                selectedId = selectedId,
                selectedName = name,
                quantityText = "Unknown",
                statusText = "Unknown",
                available = false,
                notification = "Failed to read inventory count.",
            }
        end
        local avail = cnt > 0
        return {
            invAvailable = true,
            selectedId = selectedId,
            selectedName = string.format("%s (#%d)", name, selectedId),
            quantityText = tostring(cnt),
            statusText = avail and "Available" or "Unavailable",
            available = avail,
            notification = (not avail) and (name .. " is out of stock (0).") or self.lastNotification,
        }
    end

    if not autoSelect then
        return {
            invAvailable = true,
            selectedId = 0,
            selectedName = "None Selected",
            quantityText = "0",
            statusText = "Unavailable",
            available = false,
            notification = "Select a bait or enable Auto Select Bait.",
        }
    end

    local secondaryId = tonumber(self.config:get("secondaryBaitId")) or 0
    local order = self.config:get("preferredBaitOrder") or {}
    local candidates = {}
    local seen = {}
    if secondaryId > 0 then
        seen[secondaryId] = true
        table.insert(candidates, secondaryId)
    end
    for _, id in ipairs(order) do
        if type(id) == "number" and id > 0 and not seen[id] then
            seen[id] = true
            table.insert(candidates, id)
        end
    end

    local totalPref = 0
    local firstAvailName, firstAvailId, firstAvailCnt = nil, nil, 0
    for _, id in ipairs(candidates) do
        if self.adapter:isValidBaitId(id) then
            local okCnt, cnt = self.adapter:getInventoryCountSafe(id)
            if okCnt and cnt > 0 then
                totalPref = totalPref + cnt
                if not firstAvailId then
                    firstAvailId = id
                    firstAvailName = self.adapter:getItemName(id)
                    firstAvailCnt = cnt
                end
            end
        end
    end

    if firstAvailId then
        return {
            invAvailable = true,
            selectedId = 0,
            selectedName = string.format("Auto -> %s (#%d)", firstAvailName, firstAvailId),
            quantityText = string.format("%d (Pref Total %d)", firstAvailCnt, totalPref),
            statusText = "Available",
            available = true,
            notification = self.lastNotification,
        }
    end

    return {
        invAvailable = true,
        selectedId = 0,
        selectedName = "Auto (No Pref Available)",
        quantityText = "0",
        statusText = "Unavailable",
        available = false,
        notification = "No bait from Secondary/Preferred Order available.",
    }
end

function AutoBait:getStatusSummary()
    local info = self:getSelectionInfo()
    if not info.invAvailable then
        return "Unknown (No Inventory API)", nil
    end
    if info.available then
        return string.format("%s (%s)", info.selectedName, info.quantityText), tonumber(info.quantityText) or 1
    end
    return string.format("%s (%s)", info.statusText, info.quantityText), 0
end

return AutoBait
end

__MODULES["AutoCast"] = function()
-- AutoCast.luau
-- Validates rod, bait, and water target, then performs a single non-overlapping cast.

local AutoCast = {}
AutoCast.__index = AutoCast

function AutoCast.new(adapter, stateManager, logger, errorHandler)
    local self = setmetatable({}, AutoCast)
    self.adapter = adapter
    self.state = stateManager
    self.logger = logger
    self.errorHandler = errorHandler

    self.activeCast = nil
    self.lastCastTime = 0
    return self
end

function AutoCast:isCastingActive()
    return self.adapter:isActivelyFishing()
end

function AutoCast:execute(tx, ty, baitId, rodId, shouldContinue)
    if self:isCastingActive() then
        return false, "Previous cast still active"
    end

    if not rodId then
        return false, "Fishing rod not equipped"
    end
    if not baitId or self.adapter:getInventoryCount(baitId) <= 0 then
        return false, "Bait unavailable"
    end
    if not self.adapter:waterAt(tx, ty) then
        return false, string.format("Target tile (%d,%d) is not water", tx, ty)
    end

    self.logger:log("CAST", string.format("Casting Started at (%d, %d) with %s", tx, ty, self.adapter:getItemName(baitId)))
    self.state:setActivity(string.format("Casting to (%d, %d)...", tx, ty))

    local okCast, errCast = self.adapter:cast(tx, ty, baitId)
    if not okCast then
        return false, errCast or "Cast call failed"
    end

    local deadline = os.clock() + 3.0
    local confirmed = false
    while os.clock() < deadline do
        if shouldContinue and not shouldContinue() then
            return false, "Cancelled"
        end
        if self.adapter:isActivelyFishing() then
            confirmed = true
            break
        end
        task.wait(0.05)
    end

    if not confirmed then
        return false, "Server did not confirm cast"
    end

    self.lastCastTime = os.clock()
    self.activeCast = {
        x = tx,
        y = ty,
        baitId = baitId,
        rodId = rodId,
        castAt = self.lastCastTime,
    }
    return true, self.activeCast
end

function AutoCast:clear()
    self.activeCast = nil
end

return AutoCast
end

__MODULES["AutoHook"] = function()
-- AutoHook.luau
-- Event-driven bite detector using Growblox's real FishState / FishCast events.

local AutoHook = {}
AutoHook.__index = AutoHook

function AutoHook.new(adapter, logger, errorHandler)
    local self = setmetatable({}, AutoHook)
    self.adapter = adapter
    self.logger = logger
    self.errorHandler = errorHandler

    self.statusText = "Idle"
    self._cycleId = 0
    self._listening = false
    self._targetX = nil
    self._targetY = nil
    self._biteDetected = false
    self._biteProcessed = false
    self._castEnded = false
    self._biteAt = 0
    self._unsubs = {}
    return self
end

function AutoHook:bindEvents()
    self:unbindEvents()
    local localUserId = self.adapter:getLocalUserId()

    table.insert(self._unsubs, self.adapter:on("FishState", function(x, y, state)
        if not self._listening then return end
        if x ~= self._targetX or y ~= self._targetY then return end

        if state == 1 then
            if not self._biteDetected and not self._biteProcessed then
                self._biteDetected = true
                self._biteAt = os.clock()
                self.statusText = "BITE DETECTED"
                self.logger:log("BITE", string.format("Bite Detected at (%d, %d) [FishState=1]", x, y))
            end
        else
            self._castEnded = true
        end
    end))

    table.insert(self._unsubs, self.adapter:on("FishCast", function(userId, x, y, state)
        if not self._listening then return end
        if userId ~= localUserId then return end
        if x ~= self._targetX or y ~= self._targetY then return end

        if state == 1 then
            if not self._biteDetected and not self._biteProcessed then
                self._biteDetected = true
                self._biteAt = os.clock()
                self.statusText = "BITE DETECTED"
                self.logger:log("BITE", string.format("Bite Detected at (%d, %d) [FishCast=1]", x, y))
            end
        elseif state == 2 then
            self._castEnded = true
        end
    end))
end

function AutoHook:unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
    self._listening = false
end

function AutoHook:waitForBite(cycleId, tx, ty, timeoutSec, shouldContinue)
    self._cycleId = cycleId
    self._targetX = tx
    self._targetY = ty
    self._biteDetected = false
    self._biteProcessed = false
    self._castEnded = false
    self._biteAt = 0
    self._listening = true
    self.statusText = "Listening (FishState)"

    local deadline = os.clock() + (timeoutSec or 20)
    while os.clock() < deadline do
        if shouldContinue and not shouldContinue() then
            self._listening = false
            self.statusText = "Cancelled"
            return false, "Cancelled"
        end

        if self._biteDetected then
            self._listening = false
            return true, "BITE_DETECTED"
        end

        if self._castEnded or not self.adapter:isActivelyFishing() then
            self._listening = false
            self.statusText = "Cast Ended"
            return false, "Cast ended before bite"
        end

        task.wait(0.03)
    end

    self._listening = false
    self.statusText = "Timeout"
    return false, "Timeout"
end

function AutoHook:consumeBite(cycleId)
    if self._cycleId ~= cycleId or not self._biteDetected or self._biteProcessed then
        return false
    end
    self._biteProcessed = true
    self.statusText = "Hooked"
    return true
end

function AutoHook:resetStatus(text)
    self._listening = false
    self._biteDetected = false
    self._biteProcessed = false
    self._castEnded = false
    self.statusText = text or "Idle"
end

return AutoHook
end

__MODULES["AutoReel"] = function()
-- AutoReel.luau
-- Executes single-shot reel upon bite confirmation, handles optional SecretFight UI.

local AutoReel = {}
AutoReel.__index = AutoReel

function AutoReel.new(adapter, config, logger, errorHandler)
    local self = setmetatable({}, AutoReel)
    self.adapter = adapter
    self.config = config
    self.logger = logger
    self.errorHandler = errorHandler

    self._reeledCycle = -1
    self._lastCatchMsg = nil
    self._lastCatchKind = nil
    self._unsubCatch = nil
    return self
end

function AutoReel:bindEvents()
    self:unbindEvents()
    self._unsubCatch = self.adapter:on("CatchMessage", function(channel, msg)
        if msg == "" then return end
        local lower = string.lower(msg)
        if string.find(lower, "fishing", 1, true)
            or string.find(lower, "caught", 1, true)
            or string.find(lower, "broke free", 1, true)
            or string.find(lower, "nothing", 1, true)
            or string.find(lower, "got away", 1, true)
            or string.find(lower, "missed", 1, true)
            or string.find(lower, "lost", 1, true)
            or string.find(lower, "secret", 1, true) then
            self._lastCatchMsg = msg
            self._lastCatchKind = channel
        end
    end)
end

function AutoReel:unbindEvents()
    if self._unsubCatch then
        pcall(self._unsubCatch)
        self._unsubCatch = nil
    end
end

function AutoReel:_releaseInput()
    if type(mouse1release) == "function" then
        pcall(mouse1release)
    end
    pcall(function()
        local vim = game:GetService("VirtualInputManager")
        vim:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    end)
end

function AutoReel:_holdInput(holding)
    if type(mouse1press) == "function" and type(mouse1release) == "function" then
        if holding then
            pcall(mouse1press)
        else
            pcall(mouse1release)
        end
        return true
    end
    local ok = pcall(function()
        local vim = game:GetService("VirtualInputManager")
        vim:SendMouseButtonEvent(0, 0, 0, holding, game, 0)
    end)
    return ok
end

function AutoReel:_handleSecretFight(fightGui, shouldContinue)
    self.logger:log("REEL", "Secret Fish Fight detected; tracking minigame")
    local holding = false
    local deadline = os.clock() + 40

    while os.clock() < deadline do
        if shouldContinue and not shouldContinue() then
            break
        end
        if not fightGui or not fightGui.Parent then
            break
        end

        if self.config:get("autoSecretFight") == true then
            local track = fightGui:FindFirstChild("Track", true)
            local zone = track and track:FindFirstChild("Zone")
            local monster = track and track:FindFirstChild("Monster")
            if zone and monster then
                local zoneCenter = zone.Position.X.Offset + (zone.Size.X.Offset * 0.5)
                local monsterX = monster.Position.X.Offset
                local wantHold = monsterX > (zoneCenter - 10)
                if wantHold ~= holding then
                    holding = wantHold
                    self:_holdInput(holding)
                end
            end
        end

        task.wait(0.03)
    end

    if holding then
        self:_releaseInput()
    end
end

function AutoReel:execute(cycleId, castAt, shouldContinue)
    if self._reeledCycle == cycleId then
        return false, false, "Duplicate reel prevented"
    end
    self._reeledCycle = cycleId
    self._lastCatchMsg = nil
    self._lastCatchKind = nil

    local sinceCast = os.clock() - (castAt or 0)
    if sinceCast < 0.36 then
        task.wait(0.36 - sinceCast)
    end

    local reelDelayMs = tonumber(self.config:get("reelDelayMs")) or 0
    if reelDelayMs > 0 then
        task.wait(reelDelayMs / 1000)
    end

    if shouldContinue and not shouldContinue() then
        return false, false, "Cancelled"
    end

    self.logger:log("REEL", "Reeling Started")
    local okReel, errReel = self.adapter:reel()
    if not okReel then
        return false, false, errReel or "Reel call failed"
    end

    local deadline = os.clock() + 10.0
    while os.clock() < deadline do
        if shouldContinue and not shouldContinue() then
            return false, false, "Cancelled"
        end
        local fightGui = self.adapter:getSecretFightGui()
        if fightGui then
            self:_handleSecretFight(fightGui, shouldContinue)
            task.wait(0.3)
        end
        if not self.adapter:isActivelyFishing() and not self.adapter:getSecretFightGui() then
            break
        end
        task.wait(0.05)
    end

    if not self._lastCatchMsg then
        task.wait(0.15)
    end

    if self.adapter:isActivelyFishing() then
        return false, false, "Reel timed out while cast remained active"
    end

    local msg = self._lastCatchMsg or "Fishing cycle finished"
    local cleanMsg = msg:gsub("``", ""):gsub("`.", "")
    local lower = string.lower(cleanMsg)

    local failed = (self._lastCatchKind == "bubble" and not string.find(lower, "caught", 1, true))
        or string.find(lower, "broke free", 1, true) ~= nil
        or string.find(lower, "nothing", 1, true) ~= nil
        or string.find(lower, "got away", 1, true) ~= nil
        or string.find(lower, "missed", 1, true) ~= nil
        or string.find(lower, "couldn't reach", 1, true) ~= nil
        or string.find(lower, "lost your bait", 1, true) ~= nil

    return true, not failed, cleanMsg
end

return AutoReel
end

__MODULES["AutoReconnect"] = function()
-- AutoReconnect.luau
-- Monitors world & Roblox connection health and safely recovers world sessions.

local AutoReconnect = {}
AutoReconnect.__index = AutoReconnect

function AutoReconnect.new(adapter, config, account, logger, errorHandler)
    local self = setmetatable({}, AutoReconnect)
    self.adapter = adapter
    self.config = config
    self.account = account
    self.logger = logger
    self.errorHandler = errorHandler

    self.statusText = "Connected"
    self.lastWorldName = ""
    self.worldClosedFlag = false
    self._unsubs = {}
    return self
end

function AutoReconnect:bindEvents()
    self:unbindEvents()

    table.insert(self._unsubs, self.adapter:on("WorldClosed", function(reason)
        self.worldClosedFlag = true
        self.statusText = "World Closed"
        self.logger:log("WARN", "Connection Lost (WorldClosed): " .. tostring(reason or "No reason"))
    end))

    table.insert(self._unsubs, self.adapter:on("ConnectionChanged", function(kind, msg)
        self.statusText = "Disconnected (" .. tostring(kind) .. ")"
        self.logger:log("ERROR", "Connection Lost (" .. tostring(kind) .. "): " .. tostring(msg))
    end))
end

function AutoReconnect:unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
end

function AutoReconnect:checkConnection()
    if self.adapter:hasRobloxDisconnectPrompt() then
        self.statusText = "Roblox Disconnect"
        return false, "Roblox server disconnect prompt active (requires manual rejoin)"
    end

    local ok, worldOrReason = self.adapter:isWorldConnected()
    if ok then
        self.worldClosedFlag = false
        if worldOrReason ~= "" and worldOrReason ~= self.lastWorldName then
            self.lastWorldName = worldOrReason
            if self.config:get("lastWorldName") ~= worldOrReason then
                self.config:set("lastWorldName", worldOrReason)
            end
        end
        self.statusText = "Connected (" .. worldOrReason .. ")"
        return true, worldOrReason
    end

    self.statusText = "Disconnected (" .. tostring(worldOrReason) .. ")"
    return false, worldOrReason
end

function AutoReconnect:recover(shouldContinue)
    if self.config:get("autoReconnect") ~= true then
        return false, "Auto Reconnect is disabled"
    end

    if self.adapter:hasRobloxDisconnectPrompt() then
        return false, "Roblox server connection lost; cannot recover in-place without Teleport/rejoin"
    end

    local targetWorld = self.lastWorldName
    if targetWorld == "" then
        targetWorld = tostring(self.config:get("lastWorldName") or "")
    end
    if targetWorld == "" then
        return false, "No previous world name recorded to reconnect"
    end

    local maxAttempts = tonumber(self.config:get("maxReconnectAttempts")) or 5
    local delaySec = tonumber(self.config:get("reconnectDelaySec")) or 3.0

    for attempt = 1, maxAttempts do
        if shouldContinue and not shouldContinue() then
            return false, "Cancelled"
        end

        self.statusText = string.format("Reconnecting (%d/%d)...", attempt, maxAttempts)
        self.logger:log("RECONNECT", string.format("Reconnecting to %s (attempt %d/%d)", targetWorld, attempt, maxAttempts))

        local ok, msg = self.adapter:enterWorld(targetWorld)
        if ok then
            local settleDeadline = os.clock() + 5.0
            while os.clock() < settleDeadline do
                if shouldContinue and not shouldContinue() then
                    return false, "Cancelled"
                end
                local connOk = self.adapter:isWorldConnected()
                if connOk and self.adapter:isFishingApiReady() then
                    self.account:refresh()
                    self.worldClosedFlag = false
                    self.statusText = "Connected (" .. targetWorld .. ")"
                    self.logger:log("RECONNECT", "Session recovered in " .. targetWorld .. " for " .. self.account:getUsername())
                    return true, targetWorld
                end
                task.wait(0.2)
            end
        else
            self.logger:log("WARN", "Reconnect attempt failed: " .. tostring(msg))
        end

        task.wait(delaySec)
    end

    self.statusText = "Reconnect Failed"
    return false, "Exhausted reconnect attempts for " .. targetWorld
end

return AutoReconnect
end

__MODULES["AutoFishing"] = function()
-- AutoFishing.luau
-- Main Fishing Controller orchestrating the 15-state Smart State Machine.

local AutoFishing = {}
AutoFishing.__index = AutoFishing

function AutoFishing.new(deps)
    local self = setmetatable({}, AutoFishing)
    self.adapter = deps.adapter
    self.state = deps.state
    self.config = deps.config
    self.account = deps.account
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler
    self.autoCast = deps.autoCast
    self.autoHook = deps.autoHook
    self.autoReel = deps.autoReel
    self.autoBait = deps.autoBait
    self.autoReconnect = deps.autoReconnect

    self.running = false
    self.paused = false
    self._runToken = 0
    self._cycleId = 0

    self.stats = {
        sessionStartedAt = nil,
        accumulatedSec = 0,
        attempts = 0,
        successes = 0,
        failures = 0,
    }

    self._monitorListeners = {}
    return self
end

function AutoFishing:subscribeMonitor(cb)
    if type(cb) == "function" then
        table.insert(self._monitorListeners, cb)
    end
end

function AutoFishing:_emitMonitor()
    for _, cb in ipairs(self._monitorListeners) do
        pcall(cb)
    end
end

function AutoFishing:getSessionDurationSec()
    local total = self.stats.accumulatedSec
    if self.running and not self.paused and self.stats.sessionStartedAt then
        total = total + (os.clock() - self.stats.sessionStartedAt)
    end
    return math.max(0, math.floor(total))
end

function AutoFishing:validateDependencies()
    local warnings = {}
    local autoCast = self.config:get("autoCast") == true
    local autoHook = self.config:get("autoHook") == true
    local autoReel = self.config:get("autoReel") == true
    local autoBait = self.config:get("autoBait") == true
    local autoSelectBait = self.config:get("autoSelectBait") == true
    local autoSwitchBait = self.config:get("autoSwitchBait") == true
    local selectedBaitId = tonumber(self.config:get("selectedBaitId")) or 0

    if not autoCast then
        table.insert(warnings, "Auto Cast is OFF: script will wait for manual cast before detecting bites.")
    end
    if autoReel and not autoHook then
        table.insert(warnings, "Auto Reel requires Auto Hook (bite detection) to trigger automatically.")
    end
    if autoHook and not autoReel then
        table.insert(warnings, "Auto Hook is ON without Auto Reel: bite will be detected & logged, manual reel needed.")
    end
    if not autoBait then
        table.insert(warnings, "Auto Bait is OFF: inventory bait auto-selection before cast is disabled.")
    end
    if selectedBaitId == 0 and not autoSelectBait then
        table.insert(warnings, "No bait selected in Section G and Auto Select Bait is OFF.")
    end
    if autoSwitchBait and not autoSelectBait then
        table.insert(warnings, "Automatic Bait Switching requires Auto Select Bait ON.")
    end
    return warnings
end

function AutoFishing:syncAccountIfChanged()
    local prev = self._trackedUsername
    local cur = self.account:getUsername()
    if prev and prev ~= cur then
        self.logger:log("CONFIG", string.format("Account changed (%s -> %s); loading account config", prev, cur))
        self.config:load(cur)
        self._trackedUsername = cur
        self:_emitMonitor()
        return true
    end
    self._trackedUsername = cur
    return false
end

function AutoFishing:start()
    if self.running then
        if self.paused then
            return self:resume()
        end
        return false, "Auto Fishing already running"
    end

    self._runToken = self._runToken + 1
    local token = self._runToken
    self.running = true
    self.paused = false
    self.config:set("autoFishingEnabled", true)
    self.stats.sessionStartedAt = os.clock()

    local S = self.state.STATES
    self.state:transition(S.INITIALIZING, "Initializing Auto Fishing...", true)
    self.logger:log("INIT", "Fishing Initialized for account " .. self.account:getUsername())

    self.autoHook:bindEvents()
    self.autoReel:bindEvents()
    self.autoReconnect:bindEvents()

    task.spawn(function()
        self:_runLoop(token)
    end)

    self:_emitMonitor()
    return true
end

function AutoFishing:stop(reason)
    if not self.running and self.state:getState() == self.state.STATES.STOPPED then
        return true
    end

    self._runToken = self._runToken + 1
    if self.running and not self.paused and self.stats.sessionStartedAt then
        self.stats.accumulatedSec = self.stats.accumulatedSec + (os.clock() - self.stats.sessionStartedAt)
        self.stats.sessionStartedAt = nil
    end

    self.running = false
    self.paused = false
    self.config:set("autoFishingEnabled", false)

    self.autoHook:unbindEvents()
    self.autoReel:unbindEvents()
    self.autoReconnect:unbindEvents()
    self.autoCast:clear()
    self.autoHook:resetStatus("Stopped")

    if self.adapter:isActivelyFishing() then
        self.adapter:stopFishing()
    end

    local S = self.state.STATES
    self.state:transition(S.STOPPED, reason or "Stopped by user", true)
    self.logger:log("STOP", reason or "Auto Fishing stopped safely")
    self:_emitMonitor()
    return true
end

function AutoFishing:pause()
    if not self.running or self.paused then
        return false
    end
    self.paused = true
    if self.stats.sessionStartedAt then
        self.stats.accumulatedSec = self.stats.accumulatedSec + (os.clock() - self.stats.sessionStartedAt)
        self.stats.sessionStartedAt = nil
    end
    if self.adapter:isActivelyFishing() then
        self.adapter:stopFishing()
    end
    self.autoHook:resetStatus("Paused")
    self.state:transition(self.state.STATES.PAUSED, "Paused by user", true)
    self.logger:log("PAUSE", "Fishing paused")
    self:_emitMonitor()
    return true
end

function AutoFishing:resume()
    if not self.running or not self.paused then
        return false
    end
    local connOk, connReason = self.autoReconnect:checkConnection()
    if not connOk and self.config:get("autoReconnect") ~= true then
        self.errorHandler:report(self.errorHandler.CODES.CONNECTION_LOST, connReason)
        return false, connReason
    end
    self.paused = false
    self.stats.sessionStartedAt = os.clock()
    self.state:transition(self.state.STATES.CHECK_EQUIPMENT, "Resuming fishing...", true)
    self.logger:log("RESUME", "Fishing resumed")
    self:_emitMonitor()
    return true
end

function AutoFishing:resetSession()
    local wasRunning = self.running
    if wasRunning then
        self:stop("Session Reset")
    end
    self.stats.accumulatedSec = 0
    self.stats.sessionStartedAt = nil
    self.stats.attempts = 0
    self.stats.successes = 0
    self.stats.failures = 0
    self.errorHandler:reset()
    self.autoCast:clear()
    self.autoHook:resetStatus("Idle")
    self.state:transition(self.state.STATES.IDLE, "Session reset", true)
    self.logger:log("RESET", "Session counters and state reset")
    self:_emitMonitor()
    return true
end

function AutoFishing:_isTokenValid(token)
    return self.running and self._runToken == token
end

function AutoFishing:_handleError(token, code, detail, isCritical)
    local S = self.state.STATES
    local err = self.errorHandler:report(code, detail, { critical = isCritical })
    self.state:transition(S.ERROR, err.message, true)

    if err.critical and self.config:get("stopOnCriticalError") == true then
        self:stop("Critical Error: " .. err.message)
        return false
    end

    if not self.errorHandler:canRetry(code, 3) then
        self:stop("Max retries exceeded: " .. err.message)
        return false
    end

    task.wait(1.0)
    if not self:_isTokenValid(token) then
        return false
    end
    self.state:transition(S.RESETTING, "Recovering from error...", true)
    return true
end

function AutoFishing:_runLoop(token)
    local S = self.state.STATES
    local EC = self.errorHandler.CODES

    local function shouldContinue()
        return self:_isTokenValid(token) and not self.paused
    end

    if not self.adapter:isFishingApiReady() then
        local okConn = self.adapter:connect()
        if not okConn or not self.adapter:isFishingApiReady() then
            self:_handleError(token, EC.API_UNAVAILABLE, "Growblox Fishing API not found", true)
            return
        end
    end

    while self:_isTokenValid(token) do
        local okStep, errStep = pcall(function()
            if self.paused then
                task.wait(0.1)
                return
            end

            local maxAtt = tonumber(self.config:get("maxAttempts")) or 0
            if maxAtt > 0 and self.stats.attempts >= maxAtt then
                self:stop(string.format("Completed target %d attempts", maxAtt))
                return
            end

            local connOk, connMsg = self.autoReconnect:checkConnection()
            if not connOk then
                self.errorHandler:report(EC.CONNECTION_LOST, connMsg)
                if self.adapter:isActivelyFishing() then
                    self.adapter:stopFishing()
                end
                self.state:transition(S.RECONNECTING, "Recovering connection...", true)
                local recOk, recMsg = self.autoReconnect:recover(shouldContinue)
                if not recOk then
                    self:_handleError(token, EC.CONNECTION_LOST, recMsg, true)
                    return
                end
                self.state:transition(S.INITIALIZING, "Re-verifying session...", true)
                task.wait(0.4)
                if not self:_isTokenValid(token) then return end
            end

            if not self.state:transition(S.CHECK_EQUIPMENT, "Checking fishing rod & water...") then
                return
            end

            local desiredRod = tonumber(self.config:get("selectedRodId")) or 0
            local currentRod = self.adapter:getEquippedRodId()

            if desiredRod > 0 and currentRod ~= desiredRod then
                if self.config:get("autoEquipRod") == true then
                    local eqOk, eqErr = self.adapter:equipRod(desiredRod)
                    if not eqOk then
                        self:_handleError(token, EC.FISHING_ROD_UNAVAILABLE, eqErr, true)
                        return
                    end
                    currentRod = self.adapter:getEquippedRodId()
                else
                    self:_handleError(token, EC.FISHING_ROD_UNAVAILABLE, "Selected rod is not equipped", true)
                    return
                end
            elseif not currentRod and self.config:get("autoEquipRod") == true then
                for _, rod in ipairs(self.adapter:getAllRods()) do
                    if rod.owned then
                        local eqOk = self.adapter:equipRod(rod.id)
                        if eqOk then
                            currentRod = rod.id
                            break
                        end
                    end
                end
            end

            if not currentRod then
                self:_handleError(token, EC.FISHING_ROD_UNAVAILABLE, "No fishing rod equipped or owned", true)
                return
            end

            local tx, ty, waterErr = self.adapter:findTargetWaterTile(
                self.config:get("targetMode"),
                self.config:get("targetOffsetX"),
                self.config:get("targetOffsetY")
            )
            if not tx then
                self:_handleError(token, EC.CASTING_FAILED, waterErr, false)
                return
            end

            local waterEnv = self.adapter:envAt(tx, ty)
            self.logger:log("EQUIP", string.format("Equipment Checked: %s | Water (%d,%d) env=%s",
                self.adapter:getItemName(currentRod), tx, ty, tostring(waterEnv or "normal")))

            if not shouldContinue() then return end

            self:syncAccountIfChanged()
            self.state:transition(S.CHECK_BAIT, "Checking bait availability...")
            local baitId, baitCount, baitErr = self.autoBait:resolveBait(waterEnv)
            self:_emitMonitor()
            if not baitId then
                self.logger:log("BAIT", "Bait Unavailable: " .. tostring(baitErr))
                if baitCount == nil then
                    self:_handleError(token, EC.API_UNAVAILABLE, baitErr, true)
                elseif self.config:get("stopWhenSelectedBaitUnavailable") == true then
                    self.errorHandler:report(EC.BAIT_UNAVAILABLE, baitErr, { critical = false })
                    self:pause()
                    self.state:setActivity("Paused (Bait Unavailable): " .. tostring(baitErr))
                else
                    local isCrit = self.config:get("stopOnBaitEmpty") == true
                    self:_handleError(token, EC.BAIT_UNAVAILABLE, baitErr, isCrit)
                end
                return
            end

            if not shouldContinue() then return end

            self._cycleId = self._cycleId + 1
            local cycleId = self._cycleId
            self.state:transition(S.CASTING, "Casting line...")

            local castAt = os.clock()
            if self.config:get("autoCast") == true then
                local castDelay = tonumber(self.config:get("castingDelaySec")) or 0.65
                if castDelay > 0 then
                    task.wait(castDelay)
                end
                if not shouldContinue() then return end

                local castOk, castRes = self.autoCast:execute(tx, ty, baitId, currentRod, shouldContinue)
                if not castOk then
                    if castRes == "Cancelled" or not shouldContinue() then return end
                    self:_handleError(token, EC.CASTING_FAILED, castRes, false)
                    return
                end
                castAt = castRes.castAt
                self.errorHandler:resetStreak(EC.CASTING_FAILED)
            else
                self.state:setActivity("Waiting for manual cast...")
                while not self.adapter:isActivelyFishing() do
                    if not shouldContinue() then return end
                    task.wait(0.1)
                end
                castAt = os.clock()
            end

            self.stats.attempts = self.stats.attempts + 1
            self:_emitMonitor()

            if not shouldContinue() then return end

            self.state:transition(S.WAITING_FOR_BITE, string.format("Waiting for bite at (%d,%d)...", tx, ty))
            self.logger:log("WAIT", string.format("Waiting For Bite at (%d, %d)", tx, ty))

            if self.config:get("autoHook") ~= true then
                self.autoHook.statusText = "Auto Hook Disabled"
                self.state:setActivity("Auto Hook disabled; awaiting manual reel...")
                while self.adapter:isActivelyFishing() do
                    if not shouldContinue() then return end
                    task.wait(0.1)
                end
                self.state:transition(S.RESETTING, "Manual cycle finished")
                return
            end

            local biteTimeout = tonumber(self.config:get("biteTimeoutSec")) or 20
            local biteOk, biteReason = self.autoHook:waitForBite(cycleId, tx, ty, biteTimeout, shouldContinue)
            if not biteOk then
                if biteReason == "Cancelled" or not shouldContinue() then return end
                self.stats.failures = self.stats.failures + 1
                if self.adapter:isActivelyFishing() then
                    self.adapter:stopFishing()
                end
                self:_handleError(token, EC.BITE_DETECTION_TIMEOUT, biteReason, false)
                return
            end
            self.errorHandler:resetStreak(EC.BITE_DETECTION_TIMEOUT)

            self.state:transition(S.BITE_DETECTED, "Bite detected!")

            self.state:transition(S.HOOKING, "Hooking fish...")
            self.logger:log("HOOK", "Hooking Started")
            if not self.autoHook:consumeBite(cycleId) then
                self:_handleError(token, EC.HOOKING_FAILED, "Duplicate or stale bite ignored", false)
                return
            end

            if self.config:get("autoReel") ~= true then
                self.state:setActivity("Bite hooked; Auto Reel is OFF")
                while self.adapter:isActivelyFishing() do
                    if not shouldContinue() then return end
                    task.wait(0.1)
                end
                self.state:transition(S.RESETTING, "Manual reel finished")
                return
            end

            self.state:transition(S.REELING, "Reeling catch...")
            local reelRan, catchSuccess, resultMsg = self.autoReel:execute(cycleId, castAt, shouldContinue)
            if not reelRan then
                if resultMsg == "Cancelled" or not shouldContinue() then return end
                self.stats.failures = self.stats.failures + 1
                self:_handleError(token, EC.REELING_FAILED, resultMsg, false)
                return
            end
            self.errorHandler:resetStreak(EC.REELING_FAILED)

            self.state:transition(S.CHECK_RESULT, "Checking catch result...")
            if catchSuccess then
                self.stats.successes = self.stats.successes + 1
                self.logger:log("SUCCESS", "Fishing Completed - " .. tostring(resultMsg))
            else
                self.stats.failures = self.stats.failures + 1
                self.logger:log("FAIL", "Fishing Completed (Miss/Escape) - " .. tostring(resultMsg))
            end
            self:_emitMonitor()

            self.state:transition(S.RESETTING, "Resetting for next cast...")
            self.autoCast:clear()
            self.autoHook:resetStatus("Idle")
            local resetDelay = tonumber(self.config:get("resetDelaySec")) or 0.40
            if resetDelay > 0 then
                task.wait(resetDelay)
            end
        end)

        if not okStep then
            self:_handleError(token, EC.RUNTIME_ERROR, tostring(errStep), false)
        end
    end
end

function AutoFishing:getLiveSnapshot()
    local connOk, connDesc = self.autoReconnect:checkConnection()
    local rodId = self.adapter:getEquippedRodId()
    local rodText = rodId and string.format("%s (#%d)", self.adapter:getItemName(rodId), rodId) or "Unavailable"
    local baitText = self.autoBait:getStatusSummary()

    local statusText = "OFF"
    if self.running then
        statusText = self.paused and "PAUSED" or "ON"
    end

    return {
        autoFishingStatus = statusText,
        currentState = self.state:getState(),
        currentActivity = self.state:getActivity(),
        biteStatus = self.autoHook.statusText,
        rodStatus = rodText,
        baitStatus = baitText,
        connectionStatus = connOk and ("Connected (" .. tostring(connDesc) .. ")") or ("Disconnected: " .. tostring(connDesc)),
        sessionDurationSec = self:getSessionDurationSec(),
        totalAttempts = self.stats.attempts,
        successfulSessions = self.stats.successes,
        failedSessions = self.stats.failures,
        errorCounter = self.errorHandler.errorCount,
    }
end

function AutoFishing:cleanup()
    self:stop("Module cleanup")
end

return AutoFishing
end

__MODULES["RotationStateManager"] = function()
-- RotationStateManager.luau
-- Validated Rotation State Machine (HARVEST, PNB, PLANT + lifecycle states).

local RotationStateManager = {}
RotationStateManager.__index = RotationStateManager

RotationStateManager.STATES = {
    IDLE = "IDLE",
    INITIALIZING = "INITIALIZING",
    HARVEST = "HARVEST",
    PNB = "PNB",
    PLANT = "PLANT",
    WAITING = "WAITING",
    PAUSED = "PAUSED",
    ERROR = "ERROR",
    STOPPED = "STOPPED",
}

local S = RotationStateManager.STATES

RotationStateManager.VALID_TRANSITIONS = {
    [S.IDLE] = {
        [S.INITIALIZING] = true,
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.INITIALIZING] = {
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.HARVEST] = {
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.PNB] = {
        [S.PLANT] = true,
        [S.HARVEST] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.PLANT] = {
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.WAITING] = {
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.PAUSED] = {
        [S.INITIALIZING] = true,
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.ERROR] = {
        [S.INITIALIZING] = true,
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.STOPPED] = {
        [S.IDLE] = true,
        [S.INITIALIZING] = true,
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
    },
}

function RotationStateManager.new(logger, errorHandler)
    local self = setmetatable({}, RotationStateManager)
    self.logger = logger
    self.errorHandler = errorHandler
    self.current = S.IDLE
    self.previous = nil
    self.lastOperationalState = nil
    self.activity = "Idle"
    self.enteredAt = os.clock()
    self._listeners = {}
    return self
end

function RotationStateManager:getState()
    return self.current
end

function RotationStateManager:getActivity()
    return self.activity
end

function RotationStateManager:setActivity(text)
    self.activity = tostring(text or "")
    self:_emit()
end

function RotationStateManager:canTransition(nextState)
    if nextState == self.current then
        return true
    end
    local allowed = RotationStateManager.VALID_TRANSITIONS[self.current]
    return allowed ~= nil and allowed[nextState] == true
end

function RotationStateManager:transition(nextState, activityText, force)
    if not RotationStateManager.STATES[nextState] then
        if self.errorHandler then
            self.errorHandler:report(
                self.errorHandler.CODES.UNEXPECTED_STATE_TRANSITION,
                "Unknown rotation state: " .. tostring(nextState),
                { suppressLog = true }
            )
        end
        return false
    end

    if nextState == self.current then
        if activityText ~= nil then
            self.activity = tostring(activityText)
            self:_emit()
        end
        return true
    end

    if not force and not self:canTransition(nextState) then
        if self.errorHandler then
            self.errorHandler:report(
                self.errorHandler.CODES.UNEXPECTED_STATE_TRANSITION,
                "Rotation " .. tostring(self.current) .. " -> " .. tostring(nextState),
                { suppressLog = true }
            )
        end
        return false
    end

    self.previous = self.current
    self.current = nextState
    self.enteredAt = os.clock()
    if nextState == S.HARVEST or nextState == S.PNB or nextState == S.PLANT then
        self.lastOperationalState = nextState
    end
    self.activity = activityText ~= nil and tostring(activityText) or nextState

    if self.logger then
        self.logger:log("STATE", string.format("STATE CHANGED: %s -> %s (%s)", tostring(self.previous), tostring(self.current), self.activity))
    end
    self:_emit()
    return true
end

function RotationStateManager:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function RotationStateManager:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb, self.current, self.activity, self.previous)
    end
end

return RotationStateManager
end

__MODULES["RotationMonitor"] = function()
-- RotationMonitor.luau
-- Dedicated telemetry and live snapshot aggregator for Auto Rotasi.

local RotationMonitor = {}
RotationMonitor.__index = RotationMonitor

function RotationMonitor.new(adapter, rotConfig, rotState)
    local self = setmetatable({}, RotationMonitor)
    self.adapter = adapter
    self.rotConfig = rotConfig
    self.rotState = rotState

    self.running = false
    self.paused = false
    self.startedAt = 0
    self.stoppedDurationSec = 0
    self.harvestedCount = 0
    self.plantedCount = 0
    self.pnbCount = 0
    self.collectedCount = 0
    self.readyPlants = 0
    self.emptyPlantTiles = 0
    self.worldObjects = 0
    self.movementStatus = "Idle"
    self.connectStatus = "Checking..."
    self.lastError = "None"
    self._listeners = {}

    self._cachedBlockCount = 0
    self._cachedSeedCount = 0
    self._lastInvPollAt = 0
    self._lastWorldPollAt = 0
    return self
end

function RotationMonitor:setStatusFlags(running, paused)
    local wasRunning = self.running
    self.running = (running == true)
    self.paused = (paused == true)
    if self.running and not wasRunning then
        self.startedAt = os.clock()
        self.stoppedDurationSec = 0
    elseif not self.running and wasRunning and self.startedAt > 0 then
        self.stoppedDurationSec = math.max(0, os.clock() - self.startedAt)
    end
    self:_emit()
end

function RotationMonitor:getRuntimeSec()
    if self.running and self.startedAt > 0 then
        return math.max(0, os.clock() - self.startedAt)
    end
    return self.stoppedDurationSec or 0
end

function RotationMonitor:setMovementStatus(text)
    self.movementStatus = tostring(text or "Idle")
    self:_emit()
end

function RotationMonitor:setConnectStatus(text)
    self.connectStatus = tostring(text or "-")
    self:_emit()
end

function RotationMonitor:setWorldScanCounts(readyCount, emptyCount, dropCount)
    if readyCount ~= nil then self.readyPlants = math.max(0, math.floor(tonumber(readyCount) or 0)) end
    if emptyCount ~= nil then self.emptyPlantTiles = math.max(0, math.floor(tonumber(emptyCount) or 0)) end
    if dropCount ~= nil then self.worldObjects = math.max(0, math.floor(tonumber(dropCount) or 0)) end
    self._lastWorldPollAt = os.clock()
end

function RotationMonitor:recordHarvest(n)
    self.harvestedCount = self.harvestedCount + (tonumber(n) or 1)
    self._lastInvPollAt = 0
    self:_emit()
end

function RotationMonitor:recordPlant(n)
    self.plantedCount = self.plantedCount + (tonumber(n) or 1)
    self._lastInvPollAt = 0
    self:_emit()
end

function RotationMonitor:recordPnb(n)
    self.pnbCount = self.pnbCount + (tonumber(n) or 1)
    self._lastInvPollAt = 0
    self:_emit()
end

function RotationMonitor:recordCollected(n)
    self.collectedCount = self.collectedCount + (tonumber(n) or 1)
    self._lastInvPollAt = 0
    self:_emit()
end

function RotationMonitor:setLastError(errMsg)
    local s = tostring(errMsg or "None")
    self.lastError = (s ~= "") and s or "None"
    self:_emit()
end

function RotationMonitor:resetStats()
    self.harvestedCount = 0
    self.plantedCount = 0
    self.pnbCount = 0
    self.collectedCount = 0
    self.readyPlants = 0
    self.emptyPlantTiles = 0
    self.worldObjects = 0
    self.stoppedDurationSec = 0
    if self.running then
        self.startedAt = os.clock()
    else
        self.startedAt = 0
    end
    self.movementStatus = "Idle"
    self.lastError = "None"
    self._lastInvPollAt = 0
    self._lastWorldPollAt = 0
    self:_emit()
end

function RotationMonitor:invalidateInventoryCache()
    self._lastInvPollAt = 0
end

function RotationMonitor:getCounts(forceRefresh)
    local now = os.clock()
    if not forceRefresh and (now - self._lastInvPollAt) < 0.45 then
        return self._cachedBlockCount, self._cachedSeedCount
    end
    local blockId = math.floor(tonumber(self.rotConfig:get("rotationBlockID")) or 0)
    local seedId = self.rotConfig:resolveSeedId()
    local bCnt = blockId > 0 and self.adapter:getInventoryCount(blockId) or 0
    local sCnt = seedId > 0 and self.adapter:getInventoryCount(seedId) or 0
    self._cachedBlockCount = bCnt
    self._cachedSeedCount = sCnt
    self._lastInvPollAt = now
    return bCnt, sCnt
end

function RotationMonitor:getLiveSnapshot()
    local statusText = "OFF"
    if self.running then
        statusText = self.paused and "PAUSED" or "ON"
    end
    local worldName = self.adapter:getWorldName()
    if worldName == "" then
        worldName = "-"
    end
    local connOk, connDesc = self.adapter:isWorldConnected()
    local connLabel = connOk and ("Connected (" .. worldName .. ")") or ("Disconnected: " .. tostring(connDesc))
    local fx, fy = self.adapter:getFeetTile()
    local posLabel = (fx and fy) and string.format("%d, %d", fx, fy) or "-, -"

    local blockCnt, seedCnt = self:getCounts(false)
    local now = os.clock()
    if (now - self._lastWorldPollAt) >= 1.5 then
        self.worldObjects = #(self.adapter:getDrops())
        self._lastWorldPollAt = now
    end

    return {
        rotationStatus = statusText,
        currentState = self.rotState:getState(),
        currentActivity = self.rotState:getActivity(),
        currentWorld = worldName,
        connectStatus = connLabel,
        movementStatus = self.movementStatus,
        playerPos = posLabel,
        playerX = fx or 0,
        playerY = fy or 0,
        currentBlockCount = blockCnt,
        currentSeedCount = seedCnt,
        readyPlants = self.readyPlants,
        emptyPlantTiles = self.emptyPlantTiles,
        worldObjects = self.worldObjects,
        harvestedCount = self.harvestedCount,
        pnbCount = self.pnbCount,
        plantedCount = self.plantedCount,
        collectedCount = self.collectedCount,
        runtimeSec = self:getRuntimeSec(),
        lastError = self.lastError,
    }
end

function RotationMonitor:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function RotationMonitor:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb)
    end
end

return RotationMonitor
end

__MODULES["AutoMagnet"] = function()
-- AutoMagnet.luau
-- Real, server-verified drop collector for Seed, Block, and Gems.
-- Strictly NO Auto Walk, NO Pathfinding, NO character movement, NO teleport,
-- and NO fake magnet visuals. Uses only Growblox's real world.takeDrop(uid, want) API.

local RunService = game:GetService("RunService")

local AutoMagnet = {}
AutoMagnet.__index = AutoMagnet

function AutoMagnet.new(deps)
    local self = setmetatable({}, AutoMagnet)
    self.adapter = deps.adapter
    self.config = deps.config
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler

    self._collecting = false
    self._cancelToken = 0
    self._lastWorld = ""

    self._pickedUids = {}     -- uid -> expiryClock
    self._retryState = {}     -- uid -> { attempts, nextTryAt, expiresAt, lastErr }

    self.status = "Idle"
    self.lastAction = "-"
    self.lastError = "None"
    self.stats = {
        collectedSeeds = 0,
        collectedBlocks = 0,
        collectedGems = 0,
        totalCollected = 0,
        pickupSuccess = 0,
        pickupFailed = 0,
        pickupOutOfRange = 0,
    }
    self._listeners = {}
    self._autoRunning = false
    self._autoToken = 0
    self._autoOwners = {}
    self._catCache = {}
    self._connAt = 0
    self._connOk = false
    self._hbConn = nil
    self._earlyBlocked = false
    self._earlyOk = 0
    self._earlyFail = 0
    self.suspended = false
    return self
end

function AutoMagnet:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function AutoMagnet:_emit()
    for _, fn in ipairs(self._listeners) do
        pcall(fn)
    end
end

function AutoMagnet:_log(level, msg)
    if self.logger then
        self.logger:log(level, msg)
    end
end

function AutoMagnet:resetCaches()
    table.clear(self._pickedUids)
    table.clear(self._retryState)
end

function AutoMagnet:resetStats()
    self:resetCaches()
    self.stats.collectedSeeds = 0
    self.stats.collectedBlocks = 0
    self.stats.collectedGems = 0
    self.stats.totalCollected = 0
    self.stats.pickupSuccess = 0
    self.stats.pickupFailed = 0
    self.stats.pickupOutOfRange = 0
    self.status = "Idle"
    self.lastAction = "-"
    self.lastError = "None"
    self:_emit()
end

function AutoMagnet:cancel()
    self._cancelToken = self._cancelToken + 1
    self.status = "Cancelled"
    self:_emit()
end

function AutoMagnet:_pruneCaches(now)
    local curWorld = self.adapter and self.adapter:getWorldName() or ""
    if curWorld ~= self._lastWorld then
        self._lastWorld = curWorld
        self:resetCaches()
        return
    end
    for uid, exp in pairs(self._pickedUids) do
        if now >= exp then
            self._pickedUids[uid] = nil
        end
    end
    for uid, st in pairs(self._retryState) do
        if st.expiresAt and now >= st.expiresAt then
            self._retryState[uid] = nil
        end
    end
end

function AutoMagnet:classifyDrop(itemId)
    local id = tonumber(itemId) or 0
    if id <= 0 then
        return "INVALID"
    end
    local cached = self._catCache[id]
    if cached then
        return cached
    end
    local cat
    if self.adapter and type(self.adapter.getDropCategory) == "function" then
        cat = self.adapter:getDropCategory(id)
    elseif id == 112 then
        cat = "GEMS"
    elseif self.adapter and type(self.adapter.isSeedItem) == "function" and self.adapter:isSeedItem(id) then
        cat = "SEED"
    else
        cat = "BLOCK"
    end
    self._catCache[id] = cat
    return cat
end

function AutoMagnet:isCategoryAllowed(cat)
    if cat == "SEED" then
        return self.config:get("magnetCollectSeed") == true
    elseif cat == "BLOCK" then
        return self.config:get("magnetCollectBlock") == true
    elseif cat == "GEMS" then
        return self.config:get("magnetCollectGems") == true
    end
    return false
end

function AutoMagnet:isDropApiReady()
    return self.adapter ~= nil
        and self.adapter.world ~= nil
        and type(self.adapter.world.dropList) == "function"
        and (type(self.adapter.world.takeDrop) == "function"
            or (self.adapter.st ~= nil and type(self.adapter.st.takeDrop) == "function"))
end

-- Executes a single non-walking pickup sweep over live world drops.
-- opts: { force, reason, shouldContinue, maxStacks, radiusOverride }
function AutoMagnet:collect(opts)
    opts = opts or {}
    local result = {
        pickedStacks = 0,
        pickedAmount = 0,
        seeds = 0,
        blocks = 0,
        gems = 0,
        failed = 0,
        outOfRange = 0,
    }

    if self.suspended then
        return result
    end

    if not opts.force and self.config:get("magnetEnabled") ~= true then
        self.status = "OFF"
        return result
    end

    if self._collecting then
        return result
    end

    if not self:isDropApiReady() then
        self.lastError = "Drop pickup API unavailable"
        self.status = "API Unavailable"
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.MAGNET_API_UNAVAILABLE, self.lastError, { critical = false, suppressLog = true })
        end
        self:_log("WARN", "MAGNET: " .. self.lastError)
        self:_emit()
        return result
    end

    local nowC = os.clock()
    if (nowC - self._connAt) > 0.5 then
        self._connOk = (self.adapter:isWorldConnected() == true)
        self._connAt = nowC
    end
    if not self._connOk then
        return result
    end

    local ps = self.adapter:getPlayerState()
    if not ps or ps.dead then
        return result
    end

    local myToken = self._cancelToken
    local extContinue = opts.shouldContinue
    local function canContinue()
        if self._cancelToken ~= myToken then return false end
        if extContinue and not extContinue() then return false end
        return true
    end

    self._collecting = true
    self.status = "COLLECTING"
    self:_emit()

    local okSweep, errSweep = pcall(function()
        local now = os.clock()
        self:_pruneCaches(now)

        local drops = self.adapter:getDrops()
        if type(drops) ~= "table" or #drops == 0 then
            return
        end

        local configuredRadius = tonumber(opts.radiusOverride) or tonumber(self.config:get("magnetCollectRadius")) or 5.0
        local serverRange = (self.adapter and self.adapter.getPickupRange) and self.adapter:getPickupRange() or 2.5
        -- Respect Growblox's real server axis pickup distance (touchesDrop uses math.abs).
        local effectiveRadius = math.min(configuredRadius, serverRange + 0.15)
        local maxStacks = tonumber(opts.maxStacks) or 60
        local delaySec = math.max(0, (tonumber(self.config:get("magnetCollectDelayMs")) or 25) / 1000)
        local autoRetry = self.config:get("magnetAutoRetry") == true
        local maxRetries = autoRetry and math.max(0, math.floor(tonumber(self.config:get("magnetMaxRetries")) or 2)) or 0

        local candidates = {}
        local seenInPass = {}

        for _, d in ipairs(drops) do
            if type(d) == "table" then
                local uid = d.uid
                local itemId = tonumber(d.id) or 0
                local dx = tonumber(d.x or d.X)
                local dy = tonumber(d.y or d.Y)
                local amt = math.floor(tonumber(d.n) or 0)

                if uid == nil or amt <= 0 or not dx or not dy then
                    if uid == nil then
                        self:_log("WARN", "MAGNET: Skipped drop with invalid UID")
                    end
                elseif not seenInPass[uid] then
                    seenInPass[uid] = true
                    local pickedExp = self._pickedUids[uid]
                    local cat = self:classifyDrop(itemId)

                    if (not pickedExp or now >= pickedExp) and self:isCategoryAllowed(cat) then
                        local absDx = math.abs(dx - ps.px)
                        local absDy = math.abs(dy - ps.py)
                        local axisDist = math.max(absDx, absDy)
                        local euclidDist = math.sqrt(absDx * absDx + absDy * absDy)
                        if axisDist <= effectiveRadius then
                            -- Wait for Growblox's PICKUP_DELAY (~1s) without burning retry count
                            local ready = (d.armed ~= false)
                            if type(d.born) == "number" then
                                local age = now - d.born
                                if age >= 0 and age < 1.02 then
                                    ready = false
                                end
                            end
                            local isArmed = ready
                            local early = false
                            if not ready and self.config:get("magnetProbeEarly") == true and not self._earlyBlocked then
                                isArmed = true
                                early = true
                            end
                            if isArmed then
                                local rState = self._retryState[uid]
                                if not rState or (now >= (rState.nextTryAt or 0) and (rState.attempts or 0) <= maxRetries) then
                                    table.insert(candidates, {
                                        drop = d,
                                        uid = uid,
                                        itemId = itemId,
                                        cat = cat,
                                        amt = amt,
                                        dist = euclidDist,
                                        early = early,
                                    })
                                end
                            end
                        else
                            result.outOfRange = result.outOfRange + 1
                        end
                    end
                end
            end
        end

        -- Show the latest sweep's out-of-range drop count rather than accumulating duplicates across cycles
        self.stats.pickupOutOfRange = result.outOfRange

        if #candidates == 0 then
            return
        end

        table.sort(candidates, function(a, b)
            return a.dist < b.dist
        end)

        local function handleOne(c)
            local okCall, okTake, taken, errMsg = pcall(self.adapter.takeDrop, self.adapter, c.drop, c.amt)
            if not okCall then
                okTake, taken, errMsg = false, 0, tostring(okTake)
            end
            local takenNum = tonumber(taken) or 0

            if okTake and takenNum > 0 then
                if c.early then self._earlyOk = self._earlyOk + 1 end
                result.pickedStacks = result.pickedStacks + 1
                result.pickedAmount = result.pickedAmount + takenNum
                self.stats.totalCollected = self.stats.totalCollected + takenNum
                self.stats.pickupSuccess = self.stats.pickupSuccess + 1

                if c.cat == "SEED" then
                    result.seeds = result.seeds + takenNum
                    self.stats.collectedSeeds = self.stats.collectedSeeds + takenNum
                elseif c.cat == "GEMS" then
                    result.gems = result.gems + takenNum
                    self.stats.collectedGems = self.stats.collectedGems + takenNum
                else
                    result.blocks = result.blocks + takenNum
                    self.stats.collectedBlocks = self.stats.collectedBlocks + takenNum
                end

                if (tonumber(c.drop.n) or 0) <= 0 then
                    self._pickedUids[c.uid] = os.clock() + 12.0
                end
                self._retryState[c.uid] = nil

                local itemName = (c.cat == "GEMS") and "Gems" or self.adapter:getItemName(c.itemId)
                self.lastAction = string.format("+%d %s (d=%.1f)", takenNum, itemName, c.dist)
                self.lastError = "None"
            else
                if c.early then
                    self._earlyFail = self._earlyFail + 1
                    self._retryState[c.uid] = {
                        attempts = 0,
                        nextTryAt = os.clock() + 1.0,
                        expiresAt = os.clock() + 15.0,
                        lastErr = "early",
                    }
                    if self._earlyOk == 0 and self._earlyFail >= 5 then
                        self._earlyBlocked = true
                        self:_log("INFO", "MAGNET: server menolak pickup sebelum delay; probe dimatikan")
                    end
                    return
                end
                result.failed = result.failed + 1
                self.stats.pickupFailed = self.stats.pickupFailed + 1
                local errStr = tostring(errMsg or "Rejected / out of range")
                self.lastError = string.format("UID %s (d=%.1f): %s", tostring(c.uid), c.dist, errStr)

                local prev = self._retryState[c.uid] or { attempts = 0 }
                local attempts = prev.attempts + 1
                local backoff = math.min(0.6, 0.06 + attempts * 0.08)
                self._retryState[c.uid] = {
                    attempts = attempts,
                    nextTryAt = os.clock() + backoff,
                    expiresAt = os.clock() + 15.0,
                    lastErr = errStr,
                }
                if attempts > maxRetries then
                    self._pickedUids[c.uid] = os.clock() + 4.0
                end
                if self.errorHandler then
                    self.errorHandler:report(self.errorHandler.CODES.MAGNET_PICKUP_FAILED, self.lastError, { critical = false, suppressLog = true })
                end
            end
        end

        local parallel = self.config:get("magnetParallel") == true
        local batch = parallel and math.clamp(math.floor(tonumber(self.config:get("magnetParallelBatch")) or 8), 1, 30) or 1

        local i = 1
        while i <= #candidates do
            if result.pickedStacks >= maxStacks or not canContinue() then
                break
            end
            local last = math.min(i + batch - 1, #candidates)
            local pending = 0
            for k = i, last do
                pending = pending + 1
                local candidate = candidates[k]
                task.spawn(function()
                    pcall(handleOne, candidate)
                    pending = pending - 1
                end)
            end
            local t0 = os.clock()
            while pending > 0 and (os.clock() - t0) < 2.0 do
                task.wait()
            end
            i = last + 1
            if delaySec > 0 and i <= #candidates then
                task.wait(delaySec)
            end
        end

        if result.pickedStacks > 0 then
            self:_log("SUCCESS", string.format("MAGNET [%s]: +%d Seeds, +%d Blocks, +%d Gems (%d stacks)",
                tostring(opts.reason or "COLLECT"), result.seeds, result.blocks, result.gems, result.pickedStacks))
        elseif result.outOfRange > 0 then
            self.lastAction = string.format("%d drop(s) outside range (%.1f/%.1f)", result.outOfRange, effectiveRadius, serverRange)
        end
    end)

    self._collecting = false
    if not okSweep then
        self.lastError = tostring(errSweep)
        self.status = "Error"
        self:_log("ERROR", "MAGNET error: " .. tostring(errSweep))
    else
        self.status = (self.config:get("magnetEnabled") == true) and "READY" or "OFF"
    end
    self:_emit()
    return result
end

function AutoMagnet:isAutoActive()
    return self._autoRunning == true
        and self.config:get("magnetContinuous") == true
        and self.config:get("magnetEnabled") == true
end

function AutoMagnet:startAuto(owner)
    self._autoOwners[owner or "default"] = true
    if self._autoRunning then return end
    self._autoRunning = true
    self._autoToken = self._autoToken + 1
    local token = self._autoToken

    if self._hbConn then
        self._hbConn:Disconnect()
        self._hbConn = nil
    end

    self._hbConn = RunService.Heartbeat:Connect(function()
        if not self._autoRunning or self._autoToken ~= token then
            return
        end
        if self._collecting then
            return
        end
        if self.config:get("magnetEnabled") ~= true or self.config:get("magnetContinuous") ~= true then
            return
        end
        local ok, drops = pcall(self.adapter.getDrops, self.adapter)
        if ok and type(drops) == "table" and #drops > 0 then
            task.spawn(function()
                pcall(self.collect, self, { reason = "AUTO", maxStacks = 80 })
            end)
        end
    end)
end

function AutoMagnet:stopAuto(owner)
    self._autoOwners[owner or "default"] = nil
    if next(self._autoOwners) == nil then
        self._autoRunning = false
        self._autoToken = self._autoToken + 1
        if self._hbConn then
            self._hbConn:Disconnect()
            self._hbConn = nil
        end
    end
end

function AutoMagnet:getLiveSnapshot()
    local statusText = "OFF"
    if self._collecting then
        statusText = "COLLECTING"
    elseif self.config:get("magnetEnabled") == true then
        statusText = "ON"
    end
    return {
        magnetStatus = statusText,
        collectedSeeds = self.stats.collectedSeeds,
        collectedBlocks = self.stats.collectedBlocks,
        collectedGems = self.stats.collectedGems,
        totalCollected = self.stats.totalCollected,
        pickupSuccess = self.stats.pickupSuccess,
        pickupFailed = self.stats.pickupFailed,
        pickupOutOfRange = self.stats.pickupOutOfRange,
        lastMagnetAction = self.lastAction,
        lastMagnetError = self.lastError,
        serverPickupRange = (self.adapter and self.adapter.getPickupRange) and self.adapter:getPickupRange() or 2.5,
    }
end

return AutoMagnet
end

__MODULES["AutoRotation"] = function()
-- AutoRotation.luau
-- Independent Automated Farm Rotation Controller (HARVEST -> PNB -> PLANT -> HARVEST).
-- Uses only verified Growblox ClientAdapter APIs and safe walk/jump pathfinding.

local AutoRotation = {}
AutoRotation.__index = AutoRotation

function AutoRotation.new(deps)
    local self = setmetatable({}, AutoRotation)
    self.adapter = deps.adapter
    self.inventoryAdapter = deps.inventoryAdapter or deps.adapter
    self.worldAdapter = deps.worldAdapter or deps.adapter
    self.rotConfig = deps.rotConfig
    self.gridConfig = deps.gridConfig
    self.autoMagnet = deps.autoMagnet
    self.rotState = deps.rotState
    self.monitor = deps.monitor
    self.config = deps.config
    self.account = deps.account
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler

    self.running = false
    self.paused = false
    self._runToken = 0
    self._consecutiveErrors = 0
    self._harvestEnd = false
    self._pnbEnd = false
    self._lastMoveTargetKey = ""

    -- Multi-world rotation (mengikuti Hansel): daftar world dikerjakan berurutan.
    self._worldIndex = 1
    self._skipWorldRequested = false
    self._failedVisits = 0
    self._progressTick = 0
    self._lapStartTick = 0
    self._harvestedTiles = {}   -- tile bekas panen di world ini (di-replant lebih dulu)
    self._justPnb = false       -- selesai PNB -> replant dulu sebelum panen lagi

    self._plantSlotCacheWorld = ""
    self._plantSlotCacheW = 0
    self._plantSlotCacheH = 0
    self._plantSlotCacheAt = 0
    self._plantSlotCache = {}

    self._unsubs = {}
    return self
end

function AutoRotation:_bindEvents()
    self:_unbindEvents()
    table.insert(self._unsubs, self.adapter:on("WorldClosed", function(reason)
        if not self.running then return end
        local msg = "WorldClosed: " .. tostring(reason or "Disconnected")
        self:_log("WARN", msg)
        self.monitor:setLastError(msg)
        self.monitor:setConnectStatus("Disconnected")
        self:_invalidatePlantCache()
        if self.rotConfig:get("rotationStopOnWorldDisconnect") == true then
            self:stop("World disconnected: " .. tostring(reason or "Closed"))
        end
    end))
    table.insert(self._unsubs, self.adapter:on("ConnectionChanged", function(kind, msg)
        if not self.running then return end
        local detail = tostring(kind) .. ": " .. tostring(msg)
        self:_log("ERROR", "CONNECTION LOST - " .. detail)
        self.monitor:setLastError(detail)
        self.monitor:setConnectStatus("Disconnected")
        if self.rotConfig:get("rotationStopOnWorldDisconnect") == true then
            self:stop("Connection lost: " .. detail)
        end
    end))
    table.insert(self._unsubs, self.adapter:on("InventoryChanged", function()
        self.monitor:invalidateInventoryCache()
    end))
end

function AutoRotation:_unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
end

function AutoRotation:_log(status, message)
    if self.logger then
        self.logger:log(status, message)
    end
end

function AutoRotation:_invalidatePlantCache()
    self._plantSlotCacheAt = 0
    table.clear(self._plantSlotCache)
end

function AutoRotation:_isTokenValid(token)
    return self.running and self._runToken == token
end

function AutoRotation:_getMaxRetries()
    return math.max(1, math.floor(tonumber(self.rotConfig:get("rotationMaxRetries")) or 3))
end

function AutoRotation:_reportError(code, detail, isFatal)
    self._consecutiveErrors = self._consecutiveErrors + 1
    local msg = detail and (tostring(code) .. ": " .. tostring(detail)) or tostring(code)
    self.monitor:setLastError(msg)
    self:_log("ERROR", msg)
    if self.errorHandler then
        self.errorHandler:report(code, detail, { critical = isFatal == true, suppressLog = true })
    end
    local maxErr = self:_getMaxRetries()
    if not isFatal and self._consecutiveErrors >= maxErr then
        local list = self:_getWorldList()
        if #list > 1 and self._failedVisits < #list then
            -- Hansel: error beruntun tidak langsung menghentikan rotasi; lewati world ini, coba world berikutnya.
            self._failedVisits = self._failedVisits + 1
            self._consecutiveErrors = 0
            self._skipWorldRequested = true
            self:_log("WARN", string.format("Terlalu banyak error di %s; lanjut ke world berikutnya (%d/%d)",
                tostring(self:_targetWorld()), self._failedVisits, #list))
            return true
        end
    end
    if isFatal or self._consecutiveErrors >= maxErr then
        local reason = isFatal and msg or ("Repeated errors (" .. tostring(self._consecutiveErrors) .. "/" .. tostring(maxErr) .. "): " .. msg)
        self:stop(reason)
        return false
    end
    return true
end

-- Daftar world rotasi. Kosong -> pakai rotationWorldName (satu world). Keduanya kosong -> world sekarang.
function AutoRotation:_getWorldList()
    local list, seen = {}, {}
    local raw = tostring(self.rotConfig:get("rotationWorldList") or "")
    for token in string.gmatch(raw, "[^,;%s]+") do
        local name = string.upper(token)
        if not seen[name] then
            seen[name] = true
            table.insert(list, name)
        end
    end
    if #list == 0 then
        local single = tostring(self.rotConfig:get("rotationWorldName") or "")
        if single ~= "" then
            table.insert(list, string.upper(single))
        end
    end
    return list
end

function AutoRotation:_targetWorld()
    local list = self:_getWorldList()
    if #list == 0 then
        return ""
    end
    if self._worldIndex < 1 or self._worldIndex > #list then
        self._worldIndex = 1
    end
    return list[self._worldIndex]
end

-- Checkpoint: world ke berapa. Tersimpan di config, berlaku 6 jam; STOP manual menghapusnya.
function AutoRotation:_saveWorldIndex(clear)
    pcall(function()
        self.config:set("rotationWorldIndex", clear and 1 or self._worldIndex)
        self.config:set("rotationWorldIndexAt", clear and 0 or os.time())
    end)
end

function AutoRotation:_markProgress()
    self._progressTick = self._progressTick + 1
    self._consecutiveErrors = 0
    self._failedVisits = 0
end

function AutoRotation:_resetWorldVisitState()
    self._harvestEnd = false
    self._pnbEnd = false
    self._justPnb = false
    self._harvestedTiles = {}
    self:_invalidatePlantCache()
end

-- Pindah ke world berikutnya di daftar. Satu putaran penuh tanpa kemajuan = tunggu sebentar
-- (pohon belum mateng) sebelum memutar lagi. Return true kalau memang pindah.
function AutoRotation:_advanceWorld(reason)
    local list = self:_getWorldList()
    if #list <= 1 then
        return false
    end
    local nextIndex = self._worldIndex + 1
    local wrapped = false
    if nextIndex > #list then
        nextIndex = 1
        wrapped = true
    end
    self._worldIndex = nextIndex
    self:_resetWorldVisitState()
    self:_saveWorldIndex(false)
    self:_log("INFO", string.format("ROTASI -> world %d/%d: %s (%s)", nextIndex, #list, list[nextIndex], tostring(reason or "")))

    if wrapped then
        if self._progressTick == self._lapStartTick then
            self.rotState:setActivity("Satu putaran world tanpa hasil; menunggu pohon mateng...")
            local shouldContinue = self:_makeContinueFn()
            local untilAt = os.clock() + 20
            while os.clock() < untilAt and shouldContinue() do
                task.wait(0.5)
            end
        end
        self._lapStartTick = self._progressTick
    end
    return true
end

function AutoRotation:subscribeMonitor(callback)
    if self.monitor and type(self.monitor.subscribe) == "function" then
        return self.monitor:subscribe(callback)
    end
    return function() end
end

function AutoRotation:getLiveSnapshot()
    if self.monitor then
        return self.monitor:getLiveSnapshot()
    end
    return {
        rotationStatus = self.running and (self.paused and "PAUSED" or "ON") or "OFF",
        currentState = self.rotState:getState(),
        currentActivity = self.rotState:getActivity(),
        currentWorld = self.adapter:getWorldName(),
        connectStatus = "-",
        movementStatus = "Idle",
        playerPos = "-, -",
        currentBlockCount = 0,
        currentSeedCount = 0,
        readyPlants = 0,
        emptyPlantTiles = 0,
        worldObjects = 0,
        harvestedCount = 0,
        pnbCount = 0,
        plantedCount = 0,
        collectedCount = 0,
        runtimeSec = 0,
        lastError = "None",
    }
end

function AutoRotation:start()
    if self.running then
        if self.paused then
            return self:resume()
        end
        return false, "Auto Rotasi already running"
    end

    if self.dirtFarm and self.dirtFarm.running then
        local msg = "Stop Auto DirtFarm first to avoid dual-loop conflict"
        self:_log("WARN", msg)
        return false, msg
    end

    local S = self.rotState.STATES
    self.rotState:transition(S.INITIALIZING, "Checking Growblox Rotation APIs...", true)

    if not self.adapter:isRotationApiReady() then
        local okConn = self.adapter:connect()
        if not okConn or not self.adapter:isRotationApiReady() then
            local err = "Growblox Rotation API unavailable"
            self.monitor:setLastError(err)
            self:_log("ERROR", err)
            self.rotState:transition(S.ERROR, err, true)
            if self.errorHandler then
                self.errorHandler:report(self.errorHandler.CODES.ROTATION_API_UNAVAILABLE, err, { suppressLog = true })
            end
            return false, err
        end
    end

    local okCfg, cfgOrErr = self.rotConfig:validateLiveSetup()
    if not okCfg then
        self.monitor:setLastError(cfgOrErr)
        self:_log("ERROR", tostring(cfgOrErr))
        self.rotState:transition(S.ERROR, tostring(cfgOrErr), true)
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, cfgOrErr, { suppressLog = true })
        end
        return false, cfgOrErr
    end

    self._runToken = self._runToken + 1
    local token = self._runToken
    self.running = true
    self.paused = false
    self._consecutiveErrors = 0
    self._failedVisits = 0
    self._skipWorldRequested = false
    self._lastMoveTargetKey = ""
    self:_resetWorldVisitState()
    self._progressTick = 0
    self._lapStartTick = 0

    -- Lanjut dari world terakhir kalau checkpoint masih baru (6 jam), seperti Resume rotation Hansel.
    self._worldIndex = 1
    local worlds = self:_getWorldList()
    if #worlds > 1 then
        local savedIndex = math.floor(tonumber(self.rotConfig:get("rotationWorldIndex")) or 1)
        local savedAt = tonumber(self.rotConfig:get("rotationWorldIndexAt")) or 0
        if savedIndex >= 1 and savedIndex <= #worlds and savedAt > 0 and (os.time() - savedAt) < 6 * 3600 then
            self._worldIndex = savedIndex
            self:_log("INFO", string.format("Resume rotasi dari world %d/%d: %s", savedIndex, #worlds, worlds[savedIndex]))
        end
    end
    self.monitor:setLastError("None")
    self.monitor:setMovementStatus("Idle")
    self.config:set("rotationEnabled", true)
    self.monitor:setStatusFlags(true, false)

    self:_bindEvents()
    if self.autoMagnet then self.autoMagnet:startAuto("ROT") end
    self:_log("INIT", "AUTO ROTASI STARTED")

    task.spawn(function()
        self:_runLoop(token)
    end)

    return true
end

function AutoRotation:stop(reason)
    if not self.running and self.rotState:getState() == self.rotState.STATES.STOPPED then
        return true
    end
    self._runToken = self._runToken + 1
    self.running = false
    self.paused = false
    self._lastMoveTargetKey = ""
    if reason == nil or string.find(string.lower(tostring(reason)), "stopped via", 1, true) then
        self:_saveWorldIndex(true) -- STOP manual: checkpoint dihapus
    end
    self.adapter:releaseInput()
    self:_unbindEvents()
    if self.autoMagnet then self.autoMagnet:stopAuto("ROT") end
    self.config:set("rotationEnabled", false)
    self.monitor:setMovementStatus("Stopped")
    self.monitor:setStatusFlags(false, false)
    self.rotState:transition(self.rotState.STATES.STOPPED, reason or "Stopped by user", true)
    self:_log("STOP", "AUTO ROTASI STOPPED: " .. tostring(reason or "User stop"))
    return true
end

function AutoRotation:pause()
    if not self.running or self.paused then
        return false
    end
    self.paused = true
    self.adapter:releaseInput()
    self.monitor:setMovementStatus("Paused")
    self.monitor:setStatusFlags(true, true)
    self.rotState:transition(self.rotState.STATES.PAUSED, "Paused by user", true)
    self:_log("PAUSE", "AUTO ROTASI PAUSED")
    return true
end

function AutoRotation:resume()
    if not self.running or not self.paused then
        return false
    end
    local charOk, charErr = self.adapter:isCharacterReady()
    if not charOk then
        self.monitor:setLastError(charErr)
        self:_log("ERROR", "Cannot resume: " .. tostring(charErr))
        return false, charErr
    end
    self.paused = false
    self.monitor:setMovementStatus("Resuming...")
    self.monitor:setStatusFlags(true, false)
    local S = self.rotState.STATES
    local target = self.rotState.lastOperationalState or S.HARVEST
    self.rotState:transition(target, "Resumed in " .. target, true)
    self:_log("RESUME", "AUTO ROTASI RESUMED")
    return true
end

function AutoRotation:reset()
    local wasRunning = self.running
    if wasRunning then
        self:stop("Reset requested by user")
    end
    self._consecutiveErrors = 0
    self._failedVisits = 0
    self._skipWorldRequested = false
    self._worldIndex = 1
    self._lastMoveTargetKey = ""
    self:_resetWorldVisitState()
    self:_saveWorldIndex(true)
    self.monitor:resetStats()
    self.rotState:transition(self.rotState.STATES.IDLE, "Reset complete (Idle)", true)
    self:_log("RESET", "AUTO ROTASI STATUS RESET")
    return true
end

function AutoRotation:_makeContinueFn()
    local token = self._runToken
    return function()
        if token == 0 then
            return true
        end
        return self:_isTokenValid(token) and not self.paused
    end
end

function AutoRotation:_walkToTile(tx, ty, reach, label, shouldContinue)
    local EC = self.errorHandler.CODES
    if self.adapter:isWithinReach(tx, ty, reach) then
        self.monitor:setMovementStatus("In Reach")
        return true, nil
    end

    if self.rotConfig:get("rotationAutoWalk") ~= true then
        self.monitor:setMovementStatus("Auto Walk OFF")
        return false, "Target out of reach (Auto Walk OFF)"
    end

    local tKey = tostring(tx) .. "," .. tostring(ty)
    self._lastMoveTargetKey = tKey
    self.monitor:setMovementStatus(string.format("%s -> (%d,%d)", tostring(label or "Walk"), tx, ty))

    local okWalk, walkErr = self.adapter:findPath(tx, ty, reach, shouldContinue)
    if not okWalk then
        self.monitor:setMovementStatus("Path Failed")
        if walkErr ~= "Cancelled" and self.errorHandler then
            self.errorHandler:report(EC.ROTATION_PATHFIND_FAILED, tostring(walkErr), { suppressLog = true })
        end
        return false, walkErr
    end

    self.monitor:setMovementStatus("Arrived")
    return true, nil
end

function AutoRotation:_ensureWorldAndChar(token, shouldContinue)
    local EC = self.errorHandler.CODES
    if not self.adapter:isRotationApiReady() then
        self:_reportError(EC.ROTATION_API_UNAVAILABLE, "World/Tile/Inventory API missing", true)
        return false
    end

    local targetWorld = self:_targetWorld()
    local curWorld = self.adapter:getWorldName()
    local connOk, connMsg = self.adapter:isWorldConnected()
    self.monitor:setConnectStatus(connOk and ("Connected (" .. curWorld .. ")") or ("Disconnected: " .. tostring(connMsg)))

    if not connOk or (targetWorld ~= "" and string.upper(curWorld) ~= string.upper(targetWorld)) then
        if targetWorld == "" then
            self:_reportError(EC.ROTATION_WORLD_UNAVAILABLE, connMsg or "Not inside a world", false)
            task.wait(1.5)
            return false
        end

        local doorId = tostring(self.rotConfig:get("rotationDoorID") or "")
        if doorId ~= "" then
            self:_log("WARN", string.format("Entering %s (Door ID '%s' stored; Growblox world.enter takes world name only)", targetWorld, doorId))
        else
            self:_log("INFO", "Entering target world: " .. targetWorld)
        end

        self.rotState:setActivity("Entering world " .. targetWorld .. "...")
        local okEnter, enterMsg = self.adapter:enterWorld(targetWorld)
        if not okEnter then
            self:_reportError(EC.ROTATION_WORLD_UNAVAILABLE, enterMsg, false)
            task.wait(2.0)
            return false
        end

        local deadline = os.clock() + 8.0
        local settled = false
        while os.clock() < deadline do
            if not shouldContinue() then return false end
            local cOk = self.adapter:isWorldConnected()
            if cOk and string.upper(self.adapter:getWorldName()) == string.upper(targetWorld) and self.adapter:isRotationApiReady() then
                settled = true
                break
            end
            task.wait(0.25)
        end
        if not settled then
            self:_reportError(EC.ROTATION_WORLD_UNAVAILABLE, "Timed out entering " .. targetWorld, false)
            return false
        end
        self:_resetWorldVisitState()
        self:_saveWorldIndex(false)
        self.monitor:setConnectStatus("Connected (" .. self.adapter:getWorldName() .. ")")
    end

    if not self.adapter.st or not self.adapter.st.inv or type(self.adapter.st.inv.count) ~= "function" then
        self:_reportError(EC.ROTATION_INVENTORY_UNAVAILABLE, "Inventory count API unavailable", true)
        return false
    end

    local charOk, charErr = self.adapter:isCharacterReady()
    if not charOk then
        self:_reportError(EC.ROTATION_CHARACTER_DISCONNECTED, charErr, false)
        task.wait(1.0)
        return false
    end

    if token and not self:_isTokenValid(token) then
        return false
    end
    return true
end

function AutoRotation:_jitterDelaySec(baseMs)
    local base = tonumber(baseMs) or 120
    local jitter = math.random(0, 25)
    return math.max(0.03, (base + jitter) / 1000)
end

function AutoRotation:collectObjects(opts)
    opts = opts or {}
    if self.rotConfig:get("rotationAutoCollect") ~= true and not opts.force then
        return 0
    end
    if not self.adapter:isRotationApiReady() then
        return 0
    end

    -- When Auto Magnet is enabled, delegate to zero-walk, filtered, server-verified magnet collector
    if self.autoMagnet and self.config:get("magnetEnabled") == true then
        local shouldContinue = opts.shouldContinue or self:_makeContinueFn()
        local res = self.autoMagnet:collect({
            force = opts.force,
            reason = opts.reason or "ROTATION",
            shouldContinue = shouldContinue,
            maxStacks = opts.limit or 35,
        })
        if res and (res.pickedAmount or 0) > 0 then
            self.monitor:recordCollected(res.pickedAmount)
        end
        return res and res.pickedStacks or 0
    end

    local EC = self.errorHandler and self.errorHandler.CODES
    local shouldContinue = opts.shouldContinue or self:_makeContinueFn()
    local maxRadius = tonumber(opts.maxRadius) or 4.5
    local limit = tonumber(opts.limit) or 35
    local delaySec = math.max(0, (tonumber(self.rotConfig:get("rotationCollectDelayMs")) or 5) / 1000)

    local okCall, dropsOrErr = pcall(function()
        return self.adapter:getDrops()
    end)
    if not okCall or type(dropsOrErr) ~= "table" then
        if self.errorHandler and EC then
            self.errorHandler:report(EC.ROTATION_COLLECT_FAILED, tostring(dropsOrErr), { suppressLog = true })
        end
        return 0
    end

    local drops = dropsOrErr
    self.monitor:setWorldScanCounts(nil, nil, #drops)
    if #drops == 0 then
        return 0
    end

    local collected = 0
    local seenUid = {}

    for _, d in ipairs(drops) do
        if collected >= limit or not shouldContinue() then
            break
        end
        local uid = d and d.uid
        local dx = d and tonumber(d.x or d.X)
        local dy = d and tonumber(d.y or d.Y)
        local amt = d and (tonumber(d.n) or 0) or 0

        if uid ~= nil and not seenUid[uid] and dx and dy and amt > 0 then
            seenUid[uid] = true
            local ps = self.adapter:getPlayerState()
            if not ps then
                break
            end
            local dist = math.sqrt((dx - ps.px) ^ 2 + (dy - ps.py) ^ 2)
            if dist <= maxRadius then
                if dist > 2.1 and self.rotConfig:get("rotationAutoWalk") == true then
                    self:_walkToTile(math.floor(dx), math.floor(dy), 2.0, "Collect", shouldContinue)
                end
                local okTake, took, takenCount = pcall(function()
                    return self.adapter:takeDrop(d, amt)
                end)
                if okTake and took and (tonumber(takenCount) or 0) > 0 then
                    collected = collected + 1
                    self.monitor:recordCollected(takenCount)
                end
                if delaySec > 0 then
                    task.wait(delaySec)
                end
            end
        end
    end

    if collected > 0 then
        self:_log("INFO", string.format("AUTO COLLECT: Picked %d drop stack(s)", collected))
    end
    return collected
end

function AutoRotation:_findRipeTrees(seedId)
    local list = {}
    local trees = self.adapter:getTrees()
    local w, h = self.adapter:getWorldDimensions()
    if not trees or w <= 0 or h <= 0 then
        self.monitor:setWorldScanCounts(0, nil, nil)
        return list
    end

    -- Full-world scan across all valid tiles (0..w-1, 0..h-1)
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local tree = trees[y * w + x]
            if tree ~= nil then
                local fg = self.adapter:getTileFg(x, y) or 0
                if (seedId <= 0 or fg == seedId) and self.adapter:isTreeRipe(x, y) then
                    table.insert(list, { x = x, y = y })
                end
            end
        end
    end

    if #list > 1 then
        -- Zigzag dari atas (seperti Hansel): baris genap kiri->kanan, baris ganjil kanan->kiri.
        table.sort(list, function(a, b)
            if a.y ~= b.y then return a.y < b.y end
            if a.y % 2 == 0 then return a.x < b.x end
            return a.x > b.x
        end)
    end
    self.monitor:setWorldScanCounts(#list, nil, nil)
    return list
end

function AutoRotation:_getPlantableSlots(shouldContinue)
    local worldName = self.adapter:getWorldName()
    local w, h = self.adapter:getWorldDimensions()
    local now = os.clock()
    local scanInterval = math.max(0.5, (tonumber(self.rotConfig:get("rotationScanDelayMs")) or 100) / 1000 * 10)

    if self._plantSlotCacheWorld ~= worldName
        or self._plantSlotCacheW ~= w
        or self._plantSlotCacheH ~= h
        or (now - self._plantSlotCacheAt) > math.max(4.0, scanInterval) then
        local slots = {}
        if w > 0 and h > 2 then
            local minX = (w >= 4) and 1 or 0
            local maxX = (w >= 4) and (w - 2) or (w - 1)
            for y = 1, h - 2 do
                for x = minX, maxX do
                    local belowFg = self.adapter:getTileFg(x, y + 1) or 0
                    -- Growtopia/Growblox base rule: empty fg above non-empty even foreground block supporting plants
                    if belowFg > 0 and (belowFg % 2 == 0)
                        and (self.adapter:isPlatform(x, y + 1) or self.adapter:isSolid(x, y + 1))
                        and not self.adapter:isHazard(x, y + 1)
                        and not self.adapter:isProtectedTile(x, y)
                        and self.adapter:canEdit(x, y, true) then
                        table.insert(slots, { x = x, y = y })
                    end
                end
                if y % 15 == 0 then
                    task.wait()
                    if shouldContinue and not shouldContinue() then
                        return {}
                    end
                end
            end
        end
        self._plantSlotCacheWorld = worldName
        self._plantSlotCacheW = w
        self._plantSlotCacheH = h
        self._plantSlotCacheAt = os.clock()
        self._plantSlotCache = slots
    end

    local empty = {}
    for _, s in ipairs(self._plantSlotCache) do
        if (self.adapter:getTileFg(s.x, s.y) or 0) == 0 and not self.adapter:getTreeAt(s.x, s.y) then
            table.insert(empty, s)
        end
    end
    self.monitor:setWorldScanCounts(nil, #empty, nil)
    return empty
end

function AutoRotation:harvest(shouldContinue)
    shouldContinue = shouldContinue or self:_makeContinueFn()
    local EC = self.errorHandler.CODES
    local blockId = math.floor(tonumber(self.rotConfig:get("rotationBlockID")) or 0)
    local seedId = self.rotConfig:resolveSeedId()
    local maxBlock = tonumber(self.rotConfig:get("rotationMaxBlock")) or 180
    local targetSeed = tonumber(self.rotConfig:get("rotationTargetSeed")) or 40
    local pnbOn = self.rotConfig:get("rotationPNBEnabled") == true
    local plantOn = self.rotConfig:get("rotationPlantEnabled") == true
    local collectAfterHarvest = self.rotConfig:get("rotationCollectAfterHarvest") == true

    self:_log("INFO", "HARVEST STARTED")
    local ripe = self:_findRipeTrees(seedId)
    if #ripe == 0 then
        self._harvestEnd = true
        self.rotState:setActivity("No ripe trees found")
        self:_log("INFO", "HARVEST COMPLETED (0 ripe)")
        return true
    end

    local range = self.adapter:getPunchRange()
    for _, tree in ipairs(ripe) do
        if not shouldContinue() then return false end

        local blockCnt, seedCnt = self.monitor:getCounts(true)
        if pnbOn and blockId > 0 and blockCnt >= maxBlock then
            self:_log("INFO", string.format("BLOCK THRESHOLD REACHED (%d/%d)", blockCnt, maxBlock))
            self.rotState:setActivity(string.format("Blocks %d >= %d; switching to PNB", blockCnt, maxBlock))
            return true
        end
        if plantOn and seedId > 0 and seedCnt >= targetSeed and #self:_getPlantableSlots(shouldContinue) > 0 then
            self.rotState:setActivity(string.format("Seeds %d >= %d; switching to PLANT", seedCnt, targetSeed))
            return true
        end

        if self.adapter:isTreeRipe(tree.x, tree.y) then
            self.rotState:setActivity(string.format("Harvesting (%d, %d)...", tree.x, tree.y))
            local okWalk, walkErr = self:_walkToTile(tree.x, tree.y, range, "Harvest", shouldContinue)
            if not okWalk then
                if walkErr == "Cancelled" then return false end
                self:_log("WARN", string.format("Skipped tree (%d,%d): %s", tree.x, tree.y, tostring(walkErr)))
                continue
            end

            local okHit, hitErr = self.adapter:hitTile(tree.x, tree.y)
            if not okHit then
                if not self:_reportError(EC.ROTATION_HARVEST_FAILED, "Harvest hit failed: " .. tostring(hitErr), false) then
                    return false
                end
                continue -- lewati pohon ini, lanjut yang lain
            end
            task.wait(self:_jitterDelaySec(self.rotConfig:get("rotationHarvestDelayMs")))

            if not self.adapter:isTreeRipe(tree.x, tree.y) then
                self.monitor:recordHarvest(1)
                self:_markProgress()
                if #self._harvestedTiles < 3000 then
                    table.insert(self._harvestedTiles, { x = tree.x, y = tree.y })
                end
                if collectAfterHarvest then
                    self:collectObjects({ maxRadius = 3.5, limit = 12, shouldContinue = shouldContinue })
                end
            end
        end
    end

    if collectAfterHarvest then
        self:collectObjects({ maxRadius = 4.5, limit = 30, shouldContinue = shouldContinue })
    end
    self._harvestEnd = (#self:_findRipeTrees(seedId) == 0)
    self:_log("INFO", "HARVEST COMPLETED")
    return true
end

function AutoRotation:_ensurePnbPosition(shouldContinue)
    local targetX = math.floor(tonumber(self.rotConfig:get("rotationPNBStartX")) or 3)
    local targetY = math.floor(tonumber(self.rotConfig:get("rotationPNBStartY")) or 1)
    local w, h = self.adapter:getWorldDimensions()
    if targetX < 0 or targetX >= w or targetY < 0 or targetY >= h then
        return false, string.format("PNB start tile (%d,%d) out of world bounds", targetX, targetY)
    end
    local fx, fy = self.adapter:getFeetTile()
    if fx == targetX and fy == targetY then
        return true, nil
    end
    self.rotState:setActivity(string.format("Walking to PNB pos (%d, %d)...", targetX, targetY))
    return self:_walkToTile(targetX, targetY, 0.55, "PNB Pos", shouldContinue)
end

function AutoRotation:_getPnbTiles(mode)
    local fx, fy = self.adapter:getFeetTile()
    if not fx or not fy then
        return {}, "Player feet tile unavailable"
    end

    local w, h = self.adapter:getWorldDimensions()
    local isBreak = (string.upper(tostring(mode or "")) == "BREAK")
    local range = isBreak and self.adapter:getPunchRange() or self.adapter:getBuildRange()

    -- If Custom Grid Farm is enabled and configured, resolve strictly from PUT or BREAK grid
    if self.gridConfig and self.config:get("pnbUseCustomGrid") == true then
        local gridMode = isBreak and "BREAK" or "PUT"
        local offsets = self.gridConfig:getSelectedOffsets(gridMode, fx, fy, false)
        if #offsets > 0 then
            local customTargets = {}
            for _, o in ipairs(offsets) do
                local tx, ty = o.wx, o.wy
                if tx and ty and tx >= 0 and tx < w and ty >= 0 and ty < h then
                    if not self.adapter:isProtectedTile(tx, ty)
                        and self.adapter:canEdit(tx, ty, not isBreak)
                        and (isBreak or not self.adapter:overlapsPlayer(tx, ty))
                        and self.adapter:isWithinReach(tx, ty, range) then
                        table.insert(customTargets, { x = tx, y = ty })
                    end
                end
            end
            if #customTargets == 0 then
                return {}, string.format("No valid custom %s tiles near (%d,%d)", gridMode, fx, fy)
            end
            return customTargets, nil
        end
    end

    local width = tonumber(self.rotConfig:get("rotationPNBWidth")) or 5
    local dir = string.upper(tostring(self.rotConfig:get("rotationPNBDirection") or "UP"))
    local ty = (dir == "DOWN") and (fy + 1) or (fy - 1)

    local offsets
    if width == 5 then
        offsets = { -2, -1, 0, 1, 2 }
    elseif width == 3 then
        offsets = { -1, 0, 1 }
    else
        offsets = { 0 }
    end

    local legacyRange = math.min(self.adapter:getBuildRange(), self.adapter:getPunchRange())
    local targets = {}

    for _, dx in ipairs(offsets) do
        local tx = fx + dx
        if tx >= 0 and tx < w and ty >= 0 and ty < h then
            if not self.adapter:isProtectedTile(tx, ty)
                and self.adapter:canEdit(tx, ty, true)
                and not self.adapter:overlapsPlayer(tx, ty)
                and self.adapter:isWithinReach(tx, ty, legacyRange) then
                if not (dir == "DOWN" and dx == 0 and self.adapter:isSolid(tx, ty) and not self.adapter:isPlatform(tx, ty)) then
                    table.insert(targets, { x = tx, y = ty })
                end
            end
        end
    end

    if #targets == 0 then
        return {}, string.format("No valid PNB tiles (%s width=%d) near (%d,%d)", dir, width, fx, fy)
    end
    return targets, nil
end

function AutoRotation:pnb(shouldContinue)
    shouldContinue = shouldContinue or self:_makeContinueFn()
    local EC = self.errorHandler.CODES
    local blockId = math.floor(tonumber(self.rotConfig:get("rotationBlockID")) or 0)
    local seedId = self.rotConfig:resolveSeedId()
    local targetSeed = tonumber(self.rotConfig:get("rotationTargetSeed")) or 40
    local plantOn = self.rotConfig:get("rotationPlantEnabled") == true
    local collectAfterPnb = self.rotConfig:get("rotationCollectAfterPNB") == true
    local stuckTimeout = tonumber(self.rotConfig:get("rotationStuckTimeoutSec")) or 15

    self:_log("INFO", "PNB STARTED")
    local okPos, posErr = self:_ensurePnbPosition(shouldContinue)
    if not okPos then
        if posErr ~= "Cancelled" then
            self:_reportError(EC.ROTATION_PNB_FAILED, posErr, false)
        end
        return false
    end

    local itemMeta = self.adapter:getItem(blockId)
    local layer = (itemMeta and (itemMeta.bg == true or itemMeta.background == true)) and "bg" or "fg"
    local putTiles, putErr = self:_getPnbTiles("PUT")
    local breakTiles, breakErr = self:_getPnbTiles("BREAK")
    if #putTiles == 0 and #breakTiles == 0 then
        self:_reportError(EC.ROTATION_TILE_NOT_FOUND, putErr or breakErr, false)
        task.wait(0.8)
        return false
    end

    local blockCnt, seedCnt = self.monitor:getCounts(true)
    if blockCnt <= 0 then
        if self._harvestEnd then
            self._pnbEnd = true
        end
        self.rotState:setActivity("No blocks in inventory for PNB")
        return true
    end

    local lastInvBlocks, lastInvSeeds = blockCnt, seedCnt
    local lastProgressAt = os.clock()

    while shouldContinue() do
        local curBlocks, curSeeds = self.monitor:getCounts(true)
        if curBlocks ~= lastInvBlocks or curSeeds ~= lastInvSeeds then
            lastInvBlocks, lastInvSeeds = curBlocks, curSeeds
            lastProgressAt = os.clock()
        elseif (os.clock() - lastProgressAt) >= stuckTimeout then
            self:_reportError(EC.ROTATION_STUCK, string.format("PNB inventory unchanged for %.0fs", stuckTimeout), false)
            return false
        end

        if curBlocks <= 0 then
            break
        end
        if plantOn and seedId > 0 and curSeeds >= targetSeed and #self:_getPlantableSlots(shouldContinue) > 0 then
            break
        end

        local okStepPos, stepPosErr = self:_ensurePnbPosition(shouldContinue)
        if not okStepPos then
            if stepPosErr ~= "Cancelled" then
                self:_reportError(EC.ROTATION_PNB_FAILED, stepPosErr, false)
            end
            return false
        end

        -- Place blocks across configured PUT tiles checking fg/bg layer
        local placedAny = false
        for _, t in ipairs(putTiles) do
            if not shouldContinue() then return false end
            if self.adapter:getInventoryCount(blockId) <= 0 then
                break
            end
            local curId = (layer == "bg") and (self.adapter:getTileBg(t.x, t.y) or 0) or (self.adapter:getTileFg(t.x, t.y) or 0)
            if curId == 0 then
                self.rotState:setActivity(string.format("PNB Placing (%d, %d)...", t.x, t.y))
                local okPlace, placeErr = self.adapter:placeTile(layer, t.x, t.y, blockId)
                if not okPlace then
                    self:_reportError(EC.ROTATION_PNB_FAILED, "PNB place failed: " .. tostring(placeErr), false)
                    return false
                end
                placedAny = true
                task.wait(self:_jitterDelaySec(self.rotConfig:get("rotationPNBDelayMs")))
            end
        end

        -- Break all placed/target blocks in BREAK tiles
        for _, t in ipairs(breakTiles) do
            if not shouldContinue() then return false end
            for hitTry = 1, 20 do
                if not shouldContinue() then return false end
                local curId = (layer == "bg") and (self.adapter:getTileBg(t.x, t.y) or 0) or (self.adapter:getTileFg(t.x, t.y) or 0)
                if curId == 0 then
                    break
                end
                self.rotState:setActivity(string.format("PNB Breaking (%d, %d) [%d]...", t.x, t.y, hitTry))
                local okHit, hitErr = self.adapter:hitTile(t.x, t.y)
                if not okHit then
                    self:_reportError(EC.ROTATION_PNB_FAILED, "PNB break failed: " .. tostring(hitErr), false)
                    return false
                end
                task.wait(self:_jitterDelaySec(self.rotConfig:get("rotationPNBActionDelayMs")))
                local afterId = (layer == "bg") and (self.adapter:getTileBg(t.x, t.y) or 0) or (self.adapter:getTileFg(t.x, t.y) or 0)
                if afterId == 0 then
                    self.monitor:recordPnb(1)
                    self:_markProgress()
                    lastProgressAt = os.clock()
                    break
                end
            end
        end

        if collectAfterPnb then
            self:collectObjects({ maxRadius = 3.2, limit = 30, shouldContinue = shouldContinue })
        end

        local newBlockCnt, newSeedCnt = self.monitor:getCounts(true)
        if plantOn and seedId > 0 and newSeedCnt >= targetSeed and #self:_getPlantableSlots(shouldContinue) > 0 then
            break
        end
        if not placedAny and newBlockCnt <= 0 then
            break
        end
    end

    local finalBlocks = self.monitor:getCounts(true)
    if finalBlocks <= 0 and self._harvestEnd then
        self._pnbEnd = true
    end

    self._justPnb = true -- Hansel: habis PNB langsung replant, baru panen lagi
    self:_log("INFO", "PNB COMPLETED")
    return true
end

-- Urutan replant (Hansel): 1) tile bekas panen, 2) baris di atas posisi sekarang, 3) sisanya;
-- di tiap kelompok urut baris dari atas, zigzag. Supaya farm tidak bolong-bolong.
function AutoRotation:_orderPlantSlots(slots)
    if #slots <= 1 then
        return slots
    end
    local harvested = {}
    for _, t in ipairs(self._harvestedTiles) do
        harvested[tostring(t.y) .. ":" .. tostring(t.x)] = true
    end
    local _, py = self.adapter:getFeetTile()
    local ranked = {}
    for _, s in ipairs(slots) do
        local group = 3
        if harvested[tostring(s.y) .. ":" .. tostring(s.x)] then
            group = 1
        elseif py and s.y < py then
            group = 2
        end
        table.insert(ranked, { slot = s, group = group })
    end
    table.sort(ranked, function(a, b)
        if a.group ~= b.group then return a.group < b.group end
        if a.slot.y ~= b.slot.y then return a.slot.y < b.slot.y end
        if a.slot.y % 2 == 0 then return a.slot.x < b.slot.x end
        return a.slot.x > b.slot.x
    end)
    local out = {}
    for i, e in ipairs(ranked) do
        out[i] = e.slot
    end
    return out
end

function AutoRotation:plant(shouldContinue)
    shouldContinue = shouldContinue or self:_makeContinueFn()
    local EC = self.errorHandler.CODES
    local seedId = self.rotConfig:resolveSeedId()

    self:_log("INFO", "PLANT STARTED")
    local _, seedCnt = self.monitor:getCounts(true)
    if seedCnt <= 0 then
        self.rotState:setActivity("No seeds available to plant")
        self:_log("INFO", "PLANT COMPLETED (0 seeds)")
        return true
    end

    local slots = self:_orderPlantSlots(self:_getPlantableSlots(shouldContinue))
    if #slots == 0 then
        self.rotState:setActivity("NO VALID TILE")
        self:_log("WARN", "NO VALID TILE available for planting")
        return true
    end

    local range = self.adapter:getBuildRange()
    for _, slot in ipairs(slots) do
        if not shouldContinue() then return false end
        if self.adapter:getInventoryCount(seedId) <= 0 then
            break
        end
        -- Re-verify fg and tree state directly before planting to avoid double-planting
        if (self.adapter:getTileFg(slot.x, slot.y) or 0) == 0 and not self.adapter:getTreeAt(slot.x, slot.y) then
            self.rotState:setActivity(string.format("Planting (%d, %d)...", slot.x, slot.y))
            local okWalk, walkErr = self:_walkToTile(slot.x, slot.y, range, "Plant", shouldContinue)
            if not okWalk then
                if walkErr == "Cancelled" then return false end
                self:_log("WARN", string.format("Skipped plant slot (%d,%d): %s", slot.x, slot.y, tostring(walkErr)))
                continue
            end

            local okPlant, plantErr = self.adapter:plantSeed(seedId, slot.x, slot.y)
            if not okPlant then
                if not self:_reportError(EC.ROTATION_PLANT_FAILED, "Plant failed: " .. tostring(plantErr), false) then
                    return false
                end
                self:_invalidatePlantCache()
                continue
            end
            task.wait(self:_jitterDelaySec(self.rotConfig:get("rotationPlantDelayMs")))

            local fgAfter = self.adapter:getTileFg(slot.x, slot.y) or 0
            local treeAfter = self.adapter:getTreeAt(slot.x, slot.y)
            if fgAfter ~= 0 or treeAfter ~= nil then
                self.monitor:recordPlant(1)
                self:_markProgress()
            end
        end
    end

    self:_log("INFO", "PLANT COMPLETED")
    return true
end

function AutoRotation:_chooseNextState(seedId, blockId, shouldContinue)
    local S = self.rotState.STATES
    local harvestOn = self.rotConfig:get("rotationHarvestEnabled") == true
    local pnbOn = self.rotConfig:get("rotationPNBEnabled") == true
    local plantOn = self.rotConfig:get("rotationPlantEnabled") == true

    local blockCnt, seedCnt = self.monitor:getCounts(true)
    local maxBlock = tonumber(self.rotConfig:get("rotationMaxBlock")) or 180
    local targetSeed = tonumber(self.rotConfig:get("rotationTargetSeed")) or 40

    if pnbOn and blockId > 0 and blockCnt >= maxBlock then
        return S.PNB, "Block threshold reached (" .. tostring(blockCnt) .. ")"
    end

    if self._justPnb then
        self._justPnb = false
        if plantOn and seedId > 0 and seedCnt > 0 and #self:_getPlantableSlots(shouldContinue) > 0 then
            return S.PLANT, "Replant after PNB (" .. tostring(seedCnt) .. " seeds)"
        end
    end

    if plantOn and seedId > 0 and seedCnt >= targetSeed and #self:_getPlantableSlots(shouldContinue) > 0 then
        return S.PLANT, "Seed threshold reached (" .. tostring(seedCnt) .. ")"
    end

    local ripe = harvestOn and self:_findRipeTrees(seedId) or {}
    if harvestOn and not self._harvestEnd and #ripe > 0 then
        return S.HARVEST, "Ripe trees detected (" .. tostring(#ripe) .. ")"
    end

    if pnbOn and not self._pnbEnd and blockId > 0 and blockCnt > 0 then
        return S.PNB, "Breaking remaining blocks (" .. tostring(blockCnt) .. ")"
    end

    if plantOn and seedId > 0 and seedCnt > 0 and #self:_getPlantableSlots(shouldContinue) > 0 then
        return S.PLANT, "Planting available seeds (" .. tostring(seedCnt) .. ")"
    end

    if harvestOn and #ripe > 0 then
        self._harvestEnd = false
        self._pnbEnd = false
        return S.HARVEST, "Starting new cycle (HARVEST)"
    end

    self._harvestEnd = false
    self._pnbEnd = false
    return S.WAITING, "Waiting for ripe trees / blocks / seeds"
end

function AutoRotation:_runLoop(token)
    local S = self.rotState.STATES
    local EC = self.errorHandler.CODES

    local function shouldContinue()
        return self:_isTokenValid(token) and not self.paused
    end

    local firstIteration = true

    while self:_isTokenValid(token) do
        local okStep, errStep = pcall(function()
            if self.paused then
                task.wait(0.15)
                return
            end

            if self._skipWorldRequested then
                self._skipWorldRequested = false
                self:_advanceWorld("error")
            end

            if not self:_ensureWorldAndChar(token, shouldContinue) then
                return
            end

            local okCfg, cfgOrErr = self.rotConfig:validateLiveSetup()
            if not okCfg then
                self:_reportError(EC.INVALID_CONFIGURATION, cfgOrErr, true)
                return
            end

            local blockId = cfgOrErr.blockId
            local seedId = cfgOrErr.seedId
            local curState = self.rotState:getState()

            if firstIteration then
                firstIteration = false
                -- Mulai dari tahap yang memang dibutuhkan (mis. blok sudah >= target -> PNB dulu).
                local chosen, chosenReason = self:_chooseNextState(seedId, blockId, shouldContinue)
                if chosen ~= S.WAITING then
                    curState = chosen
                elseif self.rotConfig:get("rotationHarvestEnabled") == true then
                    curState = S.HARVEST
                elseif self.rotConfig:get("rotationPNBEnabled") == true then
                    curState = S.PNB
                else
                    curState = S.PLANT
                end
                self.rotState:transition(curState, chosenReason or ("Executing " .. curState .. "..."), true)
            else
                local nextState, reason = self:_chooseNextState(seedId, blockId, shouldContinue)
                if nextState ~= curState then
                    self.rotState:transition(nextState, reason)
                else
                    self.rotState:setActivity(reason)
                end
                curState = self.rotState:getState()
            end

            if curState == S.HARVEST then
                if self.rotConfig:get("rotationHarvestEnabled") == true then
                    self:harvest(shouldContinue)
                else
                    self.rotState:transition(S.WAITING, "Harvest disabled")
                end
            elseif curState == S.PNB then
                if self.rotConfig:get("rotationPNBEnabled") == true then
                    self:pnb(shouldContinue)
                else
                    self.rotState:transition(S.WAITING, "PNB disabled")
                end
            elseif curState == S.PLANT then
                if self.rotConfig:get("rotationPlantEnabled") == true then
                    self:plant(shouldContinue)
                else
                    self.rotState:transition(S.WAITING, "Plant disabled")
                end
            else
                -- Tidak ada kerjaan di world ini: kalau ada beberapa world, pindah ke berikutnya.
                if not self:_advanceWorld("tidak ada pekerjaan") then
                    self:collectObjects({ maxRadius = 4.5, limit = 15, shouldContinue = shouldContinue })
                    task.wait(1.0)
                end
            end

            local scanDelay = math.max(0.05, (tonumber(self.rotConfig:get("rotationScanDelayMs")) or 100) / 1000)
            task.wait(scanDelay)
        end)

        if not okStep then
            self:_reportError(EC.ROTATION_WORKER_ERROR, tostring(errStep), false)
            task.wait(1.0)
        end
    end
end

function AutoRotation:cleanup()
    self:stop("Module cleanup")
end

return AutoRotation
end

__MODULES["AutoPNB"] = function()
-- AutoPNB.luau
-- Standalone + Rotation-Integrated Auto PNB Controller using Custom Grid Farm
-- (separate PUT GRID & BREAK GRID) and real server-verified Auto Magnet Collect.

local AutoPNB = {}
AutoPNB.__index = AutoPNB

function AutoPNB.new(deps)
    local self = setmetatable({}, AutoPNB)
    self.adapter = deps.adapter
    self.gridConfig = deps.gridConfig
    self.autoMagnet = deps.autoMagnet
    self.rotation = deps.rotation
    self.config = deps.config
    self.account = deps.account
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler

    self.running = false
    self.paused = false
    self._runToken = 0
    self._consecutiveErrors = 0

    self.state = "IDLE"          -- IDLE | INITIALIZING | PUT | BREAK | COLLECT | WAITING | PAUSED | ERROR | STOPPED
    self.putStatus = "Idle"
    self.breakStatus = "Idle"
    self.activity = "Idle"
    self.lastError = "None"
    self.activeTile = nil        -- { dx, dy, wx, wy, action = "PUT" | "BREAK" }
    self.startedAt = 0
    self.stoppedDurationSec = 0

    self.stats = {
        totalPlaced = 0,
        totalBroken = 0,
        totalCycles = 0,
    }

    self.bankStatus = "Idle"
    self.bankStats = { banked = 0, trips = 0 }
    self._bankBusy = false
    self._bankRequested = false
    self._bankNextTryAt = 0

    self.takeStatus = "Idle"
    self.takeStats = { taken = 0, trips = 0 }
    self._takeBusy = false
    self._takeRequested = false
    self._takeNextTryAt = 0

    self._listeners = {}
    self._unsubs = {}
    return self
end

function AutoPNB:subscribeMonitor(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function AutoPNB:_emit()
    for _, fn in ipairs(self._listeners) do
        pcall(fn)
    end
end

function AutoPNB:_log(level, msg)
    if self.logger then
        self.logger:log(level, msg)
    end
end

function AutoPNB:_bindEvents()
    self:_unbindEvents()
    table.insert(self._unsubs, self.adapter:on("WorldClosed", function(reason)
        if not self.running then return end
        self:stop("World disconnected: " .. tostring(reason or "Closed"))
    end))
    table.insert(self._unsubs, self.adapter:on("ConnectionChanged", function(kind, msg)
        if not self.running then return end
        self:stop("Connection lost (" .. tostring(kind) .. "): " .. tostring(msg))
    end))
end

function AutoPNB:_unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
end

function AutoPNB:_isTokenValid(token)
    return self.running and self._runToken == token
end

function AutoPNB:getActiveTile()
    return self.activeTile
end

function AutoPNB:getRuntimeSec()
    if self.running and self.startedAt > 0 then
        return math.max(0, os.clock() - self.startedAt)
    end
    return self.stoppedDurationSec or 0
end

function AutoPNB:_getLayerForBlock(blockId)
    local meta = self.adapter:getItem(blockId)
    if meta and (meta.bg == true or meta.background == true) then
        return "bg"
    end
    return "fg"
end

function AutoPNB:_getTileId(layer, x, y)
    if layer == "bg" then
        return self.adapter:getTileBg(x, y) or 0
    end
    return self.adapter:getTileFg(x, y) or 0
end

function AutoPNB:_getAnchorTile()
    if self.gridConfig:get("pnbUseStartPos") == true then
        local sx = math.floor(tonumber(self.gridConfig:get("pnbStartX")) or 0)
        local sy = math.floor(tonumber(self.gridConfig:get("pnbStartY")) or 0)
        if sx > 0 or sy > 0 then
            return sx, sy, true
        end
    end
    local fx, fy = self.adapter:getFeetTile()
    return fx, fy, false
end

-- Returns resolved tiles + validity info for UI preview and execution.
function AutoPNB:previewTiles(mode)
    local isBreak = (string.upper(tostring(mode)) == "BREAK")
    local fx, fy = self:_getAnchorTile()
    local w, h = self.adapter:getWorldDimensions()
    local range = isBreak and self.adapter:getPunchRange() or self.adapter:getBuildRange()

    local rawOffsets
    if self.gridConfig:get("pnbUseCustomGrid") == true then
        rawOffsets = self.gridConfig:getSelectedOffsets(isBreak and "BREAK" or "PUT", fx, fy, false)
    else
        local pat = self.gridConfig:buildDirectionPattern(
            self.gridConfig:get("pnbDirection"),
            self.gridConfig:get("pnbWidth"),
            self.gridConfig:get("pnbHeight")
        )
        rawOffsets = {}
        for k in pairs(pat) do
            local dx, dy = k:match("^(-?%d+),(-?%d+)$")
            if dx and dy then
                local ndx, ndy = tonumber(dx), tonumber(dy)
                table.insert(rawOffsets, {
                    dx = ndx, dy = ndy, key = k,
                    wx = fx and (fx + ndx) or nil,
                    wy = fy and (fy + ndy) or nil,
                })
            end
        end
        table.sort(rawOffsets, function(a, b)
            if a.dy ~= b.dy then return a.dy < b.dy end
            return a.dx < b.dx
        end)
    end

    local out = {}
    local validCount = 0
    local invalidCount = 0

    for _, o in ipairs(rawOffsets) do
        local entry = {
            dx = o.dx,
            dy = o.dy,
            key = o.key,
            wx = o.wx,
            wy = o.wy,
            valid = false,
            reason = nil,
        }
        if not fx or not fy then
            entry.reason = "Character position unavailable"
        elseif w <= 0 or h <= 0 then
            entry.reason = "World not loaded"
        elseif o.wx < 0 or o.wx >= w or o.wy < 0 or o.wy >= h then
            entry.reason = "Out of world bounds"
        elseif self.adapter:isProtectedTile(o.wx, o.wy) then
            entry.reason = "Protected tile"
        elseif not self.adapter:canEdit(o.wx, o.wy, not isBreak) then
            entry.reason = "Cannot edit tile"
        elseif not isBreak and self.adapter:overlapsPlayer(o.wx, o.wy) then
            entry.reason = "Overlaps character"
        elseif not self.adapter:isWithinReach(o.wx, o.wy, range) then
            entry.reason = string.format("Out of reach (max %.1f)", range)
        else
            entry.valid = true
        end

        if entry.valid then
            validCount = validCount + 1
        else
            invalidCount = invalidCount + 1
        end
        table.insert(out, entry)
    end

    return out, validCount, invalidCount
end

function AutoPNB:validateSetup()
    if not self.adapter:isRotationApiReady() then
        local okConn = self.adapter:connect()
        if not okConn or not self.adapter:isRotationApiReady() then
            return false, "Growblox world/tile/inventory API unavailable"
        end
    end

    local connOk, connMsg = self.adapter:isWorldConnected()
    if not connOk then
        return false, "World disconnected: " .. tostring(connMsg)
    end

    local charOk, charErr = self.adapter:isCharacterReady()
    if not charOk then
        return false, "Character unavailable: " .. tostring(charErr)
    end

    local blockId = self.gridConfig:resolveBlockAndSeed()
    if blockId <= 0 then
        return false, "Invalid Block ID (must be > 0)"
    end
    local okB, errB = self.adapter:isValidBlockId(blockId)
    if not okB then
        return false, tostring(errB or ("Invalid Block ID #" .. tostring(blockId)))
    end

    local putTiles, putValid = self:previewTiles("PUT")
    local breakTiles, breakValid = self:previewTiles("BREAK")
    if #putTiles == 0 and #breakTiles == 0 then
        return false, "No tiles selected in PUT GRID or BREAK GRID"
    end
    if #putTiles > 0 and putValid == 0 then
        return false, "All selected PUT GRID tiles are invalid or out of reach"
    end
    if #breakTiles > 0 and breakValid == 0 then
        return false, "All selected BREAK GRID tiles are invalid or out of reach"
    end

    return true, {
        blockId = blockId,
        putCount = #putTiles,
        putValid = putValid,
        breakCount = #breakTiles,
        breakValid = breakValid,
    }
end

function AutoPNB:start()
    if self.running then
        if self.paused then
            return self:resume()
        end
        return false, "Auto PNB already running"
    end

    if self.rotation and self.rotation.running then
        local msg = "Stop Auto Rotasi first to avoid dual-loop conflict"
        self.lastError = msg
        self:_log("WARN", "AUTO PNB: " .. msg)
        self:_emit()
        return false, msg
    end

    if self.dirtFarm and self.dirtFarm.running then
        local msg = "Stop Auto DirtFarm first to avoid dual-loop conflict"
        self.lastError = msg
        self:_log("WARN", "AUTO PNB: " .. msg)
        self:_emit()
        return false, msg
    end

    self.state = "INITIALIZING"
    self.activity = "Validating world, inventory, and grids..."
    self:_emit()

    local okVal, valOrErr = self:validateSetup()
    if not okVal then
        self.state = "ERROR"
        self.lastError = tostring(valOrErr)
        self.activity = self.lastError
        self:_log("ERROR", "AUTO PNB INIT FAILED: " .. self.lastError)
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.PNB_INVALID_GRID, self.lastError, { suppressLog = true })
        end
        self:_emit()
        return false, self.lastError
    end

    self._runToken = self._runToken + 1
    local token = self._runToken
    self.running = true
    self.paused = false
    self._consecutiveErrors = 0
    self.lastError = "None"
    self.putStatus = "Ready"
    self.breakStatus = "Ready"
    self.activeTile = nil
    self.startedAt = os.clock()
    self.stoppedDurationSec = 0
    self.config:set("pnbEnabled", true)

    self:_bindEvents()
    if self.autoMagnet then self.autoMagnet:startAuto("PNB") end
    self:_log("INIT", string.format("AUTO PNB STARTED | Block #%d | PUT valid=%d/%d | BREAK valid=%d/%d",
        valOrErr.blockId, valOrErr.putValid, valOrErr.putCount, valOrErr.breakValid, valOrErr.breakCount))

    task.spawn(function()
        self:_runLoop(token)
    end)

    self:_emit()
    return true
end

function AutoPNB:stop(reason)
    self._runToken = self._runToken + 1
    if self.running and self.startedAt > 0 then
        self.stoppedDurationSec = math.max(0, os.clock() - self.startedAt)
    end
    self.running = false
    self.paused = false
    self.activeTile = nil
    self.putStatus = "Stopped"
    self.breakStatus = "Stopped"
    self.state = "STOPPED"
    self.activity = reason or "Stopped by user"
    self.config:set("pnbEnabled", false)
    self._bankRequested = false
    self._takeRequested = false
    if self.autoMagnet then
        self.autoMagnet.suspended = false
        self.autoMagnet:cancel()
        self.autoMagnet:stopAuto("PNB")
    end
    self:_unbindEvents()
    self:_log("STOP", "AUTO PNB STOPPED: " .. tostring(self.activity))
    self:_emit()
    return true
end

function AutoPNB:pause()
    if not self.running or self.paused then
        return false
    end
    self.paused = true
    self.activeTile = nil
    self.state = "PAUSED"
    self.activity = "Paused by user"
    self:_log("PAUSE", "AUTO PNB PAUSED")
    self:_emit()
    return true
end

function AutoPNB:resume()
    if not self.running or not self.paused then
        return false
    end
    local charOk, charErr = self.adapter:isCharacterReady()
    if not charOk then
        self.lastError = tostring(charErr)
        self:_log("ERROR", "AUTO PNB RESUME FAILED: " .. self.lastError)
        return false, charErr
    end
    self.paused = false
    self.state = "INITIALIZING"
    self.activity = "Resuming..."
    self:_log("RESUME", "AUTO PNB RESUMED")
    self:_emit()
    return true
end

function AutoPNB:resetStats()
    self.stats.totalPlaced = 0
    self.stats.totalBroken = 0
    self.stats.totalCycles = 0
    self.lastError = "None"
    self.putStatus = "Idle"
    self.breakStatus = "Idle"
    self.activeTile = nil
    self.stoppedDurationSec = 0
    if self.running then
        self.startedAt = os.clock()
    else
        self.startedAt = 0
    end
    if self.autoMagnet then
        self.autoMagnet:resetStats()
    end
    self:_emit()
end

function AutoPNB:_runStepPut(blockId, layer, shouldContinue)
    local placeDelaySec = math.max(0.03, (tonumber(self.gridConfig:get("pnbPlaceDelayMs")) or 120) / 1000)
    local putTiles = self:previewTiles("PUT")
    if #putTiles == 0 then
        self.putStatus = "No PUT tiles"
        return 0, false
    end

    self.state = "PUT"
    local placedCount = 0
    local hadFailure = false

    for _, t in ipairs(putTiles) do
        if not shouldContinue() then
            return placedCount, false
        end
        if self.adapter:getInventoryCount(blockId) <= 0 then
            self.putStatus = "Out of blocks"
            break
        end
        if not t.valid then
            self:_log("WARN", string.format("PUT skipped (%d,%d): %s", t.wx or 0, t.wy or 0, tostring(t.reason)))
        else
            local curId = self:_getTileId(layer, t.wx, t.wy)
            if curId == 0 then
                self.activeTile = { dx = t.dx, dy = t.dy, wx = t.wx, wy = t.wy, action = "PUT" }
                self.putStatus = string.format("Placing (%d,%d)", t.wx, t.wy)
                self.activity = string.format("PUT (%d,%d) [rel %d,%d]", t.wx, t.wy, t.dx, t.dy)
                self:_emit()

                local okPlace, errPlace = self.adapter:placeTile(layer, t.wx, t.wy, blockId)
                if not okPlace then
                    hadFailure = true
                    self.lastError = "PUT failed: " .. tostring(errPlace)
                    self:_log("ERROR", string.format("PUT FAILED (%d,%d): %s", t.wx, t.wy, tostring(errPlace)))
                    if self.errorHandler then
                        self.errorHandler:report(self.errorHandler.CODES.PNB_PUT_FAILED, self.lastError, { critical = false, suppressLog = true })
                    end
                else
                    task.wait(placeDelaySec)
                    local afterId = self:_getTileId(layer, t.wx, t.wy)
                    if afterId ~= 0 then
                        placedCount = placedCount + 1
                        self.stats.totalPlaced = self.stats.totalPlaced + 1
                        self._consecutiveErrors = 0
                    end
                end
            end
        end
    end

    self.activeTile = nil
    if placedCount > 0 then
        self.putStatus = string.format("Placed %d", placedCount)
    elseif not hadFailure then
        self.putStatus = "Done"
    end
    self:_emit()
    return placedCount, hadFailure
end

function AutoPNB:_runStepBreak(layer, shouldContinue)
    local breakDelaySec = math.max(0.02, (tonumber(self.gridConfig:get("pnbBreakDelayMs")) or 100) / 1000)
    local maxHits = math.clamp(math.floor(tonumber(self.gridConfig:get("pnbMaxHitsPerTile")) or 20), 1, 50)
    local collectAfterBreak = (self.gridConfig:get("pnbCollectAfterBreak") == true)
        and (self.gridConfig:get("magnetCollectAfterBreak") == true)
        and (self.gridConfig:get("magnetEnabled") == true)

    local breakTiles = self:previewTiles("BREAK")
    if #breakTiles == 0 then
        self.breakStatus = "No BREAK tiles"
        return 0, false
    end

    self.state = "BREAK"
    local brokenCount = 0
    local hadFailure = false

    for _, t in ipairs(breakTiles) do
        if not shouldContinue() then
            return brokenCount, false
        end
        if not t.valid then
            self:_log("WARN", string.format("BREAK skipped (%d,%d): %s", t.wx or 0, t.wy or 0, tostring(t.reason)))
        else
            local curId = self:_getTileId(layer, t.wx, t.wy)
            if curId ~= 0 then
                self.activeTile = { dx = t.dx, dy = t.dy, wx = t.wx, wy = t.wy, action = "BREAK" }
                for hitTry = 1, maxHits do
                    if not shouldContinue() then
                        self.activeTile = nil
                        return brokenCount, false
                    end
                    curId = self:_getTileId(layer, t.wx, t.wy)
                    if curId == 0 then
                        break
                    end
                    self.breakStatus = string.format("Breaking (%d,%d) [%d]", t.wx, t.wy, hitTry)
                    self.activity = string.format("BREAK (%d,%d) [rel %d,%d] hit %d", t.wx, t.wy, t.dx, t.dy, hitTry)
                    self:_emit()

                    local okHit, errHit = self.adapter:hitTile(t.wx, t.wy)
                    if not okHit then
                        hadFailure = true
                        self.lastError = "BREAK failed: " .. tostring(errHit)
                        self:_log("ERROR", string.format("BREAK FAILED (%d,%d): %s", t.wx, t.wy, tostring(errHit)))
                        if self.errorHandler then
                            self.errorHandler:report(self.errorHandler.CODES.PNB_BREAK_FAILED, self.lastError, { critical = false, suppressLog = true })
                        end
                        break
                    end

                    task.wait(breakDelaySec)
                    if self:_getTileId(layer, t.wx, t.wy) == 0 then
                        brokenCount = brokenCount + 1
                        self.stats.totalBroken = self.stats.totalBroken + 1
                        self._consecutiveErrors = 0
                        if collectAfterBreak and self.autoMagnet and not self.autoMagnet:isAutoActive() then
                            self.autoMagnet:collect({
                                reason = "AFTER_BREAK",
                                shouldContinue = shouldContinue,
                                maxStacks = 18,
                            })
                        end
                        break
                    end
                end
            end
        end
    end

    self.activeTile = nil
    if brokenCount > 0 then
        self.breakStatus = string.format("Broken %d", brokenCount)
    elseif not hadFailure then
        self.breakStatus = "Done"
    end
    self:_emit()
    return brokenCount, hadFailure
end

function AutoPNB:_hasAnyExistingBreakBlock(layer)
    local breakTiles = self:previewTiles("BREAK")
    for _, t in ipairs(breakTiles) do
        if t.valid and self:_getTileId(layer, t.wx, t.wy) ~= 0 then
            return true
        end
    end
    return false
end

function AutoPNB:bankNow()
    if self._bankBusy then
        return false, "Bank trip sedang berjalan"
    end
    if self.running then
        self._bankRequested = true
        self.bankStatus = "Diminta (menunggu akhir siklus)"
        self:_emit()
        return true
    end
    task.spawn(function()
        local okConn = self.adapter:isWorldConnected()
        if not okConn then
            self.bankStatus = "World tidak terhubung"
            self:_emit()
            return
        end
        self:_runBankTrip(function() return true end)
    end)
    return true
end

function AutoPNB:_runBankTrip(shouldContinue)
    if self._bankBusy then return false end

    local _, seedId = self.gridConfig:resolveBlockAndSeed()
    if seedId <= 0 then
        self.bankStatus = "Seed ID belum valid"
        self:_emit()
        return false
    end

    local keep = math.max(0, math.floor(tonumber(self.gridConfig:get("bankKeepSeed")) or 0))
    if self.adapter:getInventoryCount(seedId) - keep <= 0 then
        self.bankStatus = "Tidak ada seed untuk dibank"
        self:_emit()
        return false
    end

    local bx = math.floor(tonumber(self.gridConfig:get("bankX")) or 0)
    local by = math.floor(tonumber(self.gridConfig:get("bankY")) or 0)
    local w, h = self.adapter:getWorldDimensions()
    if bx < 0 or bx >= w or by < 0 or by >= h then
        self.bankStatus = string.format("Koordinat bank (%d,%d) di luar world", bx, by)
        self:_emit()
        return false
    end

    local homeX, homeY = self.adapter:getFeetTile()
    if not homeX or not homeY then
        self.bankStatus = "Posisi karakter tidak tersedia"
        self:_emit()
        return false
    end

    self._bankBusy = true
    local prevState = self.state
    self.state = "BANK"
    self.activity = "Auto Bank Seed"

    local magnet = self.autoMagnet
    if magnet then
        magnet.suspended = true
        local t0 = os.clock()
        while magnet._collecting and (os.clock() - t0) < 2 do
            task.wait(0.03)
        end
    end

    local droppedTotal = 0
    local okRun, runResult = pcall(function()
        self.bankStatus = string.format("Jalan ke bank (%d,%d)", bx, by)
        self:_emit()
        local okWalk, walkErr = self.adapter:findPath(bx, by, 0.55, shouldContinue)
        if not okWalk then
            self.bankStatus = "Gagal ke bank: " .. tostring(walkErr)
            self.lastError = self.bankStatus
            return false
        end
        task.wait(0.15)

        local stackSize = math.max(1, math.floor(tonumber(self.gridConfig:get("bankStackSize")) or 200))
        local delaySec = math.max(0.1, (tonumber(self.gridConfig:get("bankDropDelayMs")) or 350) / 1000)
        local remote = self.gridConfig:get("bankDropRemote")

        for _ = 1, 30 do
            if not shouldContinue() then return false end
            local cnt = self.adapter:getInventoryCount(seedId)
            local amt = math.min(cnt - keep, stackSize)
            if amt <= 0 then break end

            self.bankStatus = string.format("Drop %d seed...", amt)
            self:_emit()
            local okD, removed, info = self.adapter:dropItem(seedId, amt, remote)
            if not okD then
                self.bankStatus = "Drop gagal"
                self.lastError = "BANK: " .. tostring(info)
                self:_log("ERROR", "AUTO BANK drop gagal: " .. tostring(info))
                return false
            end
            droppedTotal = droppedTotal + (tonumber(removed) or 0)
            task.wait(delaySec)
        end
        return true
    end)

    if not okRun then
        self.lastError = "BANK error: " .. tostring(runResult)
        self.bankStatus = "Error"
        self:_log("ERROR", self.lastError)
    end

    -- Return to the original farming tile even if the drop attempt failed.
    local okReturn, returnErr = pcall(function()
        local fx, fy = self.adapter:getFeetTile()
        if fx ~= homeX or fy ~= homeY then
            self.bankStatus = "Kembali ke farm..."
            self:_emit()
            local okBack, backErr = self.adapter:findPath(homeX, homeY, 0.55, shouldContinue)
            if not okBack then
                self:_log("WARN", "AUTO BANK: gagal kembali ke farm: " .. tostring(backErr))
            end
        end
    end)
    if not okReturn then
        self:_log("WARN", "AUTO BANK return error: " .. tostring(returnErr))
    end
    pcall(function() self.adapter:releaseInput() end)

    if magnet then magnet.suspended = false end
    self._bankBusy = false
    self.state = prevState

    if droppedTotal > 0 then
        self.bankStats.banked = self.bankStats.banked + droppedTotal
        self.bankStats.trips = self.bankStats.trips + 1
        self.bankStatus = string.format("Selesai: %d seed dibank", droppedTotal)
        self:_log("SUCCESS", string.format("AUTO BANK: %d seed dijatuhkan di (%d,%d)", droppedTotal, bx, by))
    elseif self.bankStatus == "Idle" then
        self.bankStatus = "Tidak ada seed yang dijatuhkan"
    end
    self:_emit()
    return okRun and runResult == true and droppedTotal > 0
end

function AutoPNB:takeNow()
    if self._bankBusy or self._takeBusy then
        return false, "Trip lain sedang berjalan"
    end
    if self.running then
        self._takeRequested = true
        self.takeStatus = "Diminta (menunggu akhir siklus)"
        self:_emit()
        return true
    end
    task.spawn(function()
        if not self.adapter:isWorldConnected() then
            self.takeStatus = "World tidak terhubung"
            self:_emit()
            return
        end
        self:_runTakeTrip(function() return true end)
    end)
    return true
end

function AutoPNB:_runTakeTrip(shouldContinue)
    if self._takeBusy or self._bankBusy then return false end

    local blockId = self.gridConfig:resolveBlockAndSeed()
    if blockId <= 0 then
        self.takeStatus = "Block ID belum valid"
        self:_emit()
        return false
    end

    local tx = math.floor(tonumber(self.gridConfig:get("takeX")) or 0)
    local ty = math.floor(tonumber(self.gridConfig:get("takeY")) or 0)
    if tx == 0 and ty == 0 then
        self.takeStatus = "Koordinat ambil belum diatur"
        self:_emit()
        return false
    end
    local w, h = self.adapter:getWorldDimensions()
    if tx < 0 or tx >= w or ty < 0 or ty >= h then
        self.takeStatus = string.format("Koordinat (%d,%d) di luar world", tx, ty)
        self:_emit()
        return false
    end

    local homeX, homeY = self.adapter:getFeetTile()
    if not homeX or not homeY then
        self.takeStatus = "Posisi karakter tidak tersedia"
        self:_emit()
        return false
    end

    self._takeBusy = true
    local prevState = self.state
    self.state = "TAKE"
    self.activity = "Auto Take Block"

    local magnet = self.autoMagnet
    if magnet then
        magnet.suspended = true
        local t0 = os.clock()
        while magnet._collecting and (os.clock() - t0) < 2 do
            task.wait(0.03)
        end
    end

    local takenTotal = 0
    local okRun, runResult = pcall(function()
        self.takeStatus = string.format("Jalan ke block (%d,%d)", tx, ty)
        self:_emit()
        local okWalk, walkErr = self.adapter:findPath(tx, ty, 0.55, shouldContinue)
        if not okWalk then
            okWalk, walkErr = self.adapter:findPath(tx, ty, 2.0, shouldContinue)
        end
        if not okWalk then
            self.takeStatus = "Gagal ke block: " .. tostring(walkErr)
            self.lastError = self.takeStatus
            return false
        end
        task.wait(0.15)

        local ps = self.adapter:getPlayerState()
        if not ps then
            self.takeStatus = "Posisi karakter tidak tersedia"
            return false
        end
        local anchorX, anchorY = ps.px, ps.py
        local radius = tonumber(self.gridConfig:get("takeRadius")) or 6.0
        local waitSec = tonumber(self.gridConfig:get("takeWaitSec")) or 6.0
        local pickRange = self.adapter:getPickupRange() - 0.15

        local deadline = os.clock() + waitSec
        local idleSince = os.clock()
        local skip, fails = {}, {}
        self.takeStatus = "Mencari block..."
        self:_emit()

        while shouldContinue() do
            local now = os.clock()
            local ps2 = self.adapter:getPlayerState()
            if not ps2 or ps2.dead then break end

            local best, pending = nil, false
            for _, d in ipairs(self.adapter:getDrops()) do
                if type(d) == "table" and d.uid ~= nil and not skip[d.uid]
                    and (tonumber(d.id) or 0) == blockId then
                    local amt = math.floor(tonumber(d.n) or 0)
                    local dx = tonumber(d.x or d.X)
                    local dy = tonumber(d.y or d.Y)
                    if amt > 0 and dx and dy
                        and math.max(math.abs(dx - anchorX), math.abs(dy - anchorY)) <= radius then
                        local age = (type(d.born) == "number") and (now - d.born) or 99
                        if age >= 0 and age < 1.02 then
                            pending = true
                        else
                            local dist = math.max(math.abs(dx - ps2.px), math.abs(dy - ps2.py))
                            if not best or dist < best.dist then
                                best = { drop = d, amt = amt, dist = dist, dx = dx, dy = dy }
                            end
                        end
                    end
                end
            end

            if best then
                local uid = best.drop.uid
                local reachable = true
                if best.dist > pickRange then
                    self.takeStatus = "Mendekati block..."
                    self:_emit()
                    local okW = self.adapter:findPath(
                        math.floor(best.dx), math.floor(best.dy - 0.475), 2.0, shouldContinue)
                    if not okW then
                        reachable = false
                        skip[uid] = true
                    end
                end
                if reachable then
                    local okCall, okTake, took = pcall(self.adapter.takeDrop, self.adapter, best.drop, best.amt)
                    if okCall and okTake and (tonumber(took) or 0) > 0 then
                        takenTotal = takenTotal + took
                        idleSince = os.clock()
                        self.takeStatus = string.format("Diambil %d block", takenTotal)
                        self:_emit()
                    else
                        fails[uid] = (fails[uid] or 0) + 1
                        if fails[uid] >= 3 then skip[uid] = true end
                        task.wait(0.1)
                    end
                end
            elseif pending then
                deadline = math.max(deadline, now + 1.3)
                task.wait(0.1)
            elseif takenTotal > 0 and (now - idleSince) > 0.8 then
                break
            elseif takenTotal == 0 and now >= deadline then
                break
            else
                task.wait(0.1)
            end
        end

        if takenTotal == 0 then
            self.takeStatus = string.format("Tidak ada block #%d di sekitar (%d,%d)", blockId, tx, ty)
            self.lastError = self.takeStatus
        end
        return takenTotal > 0
    end)

    if not okRun then
        self.lastError = "TAKE error: " .. tostring(runResult)
        self.takeStatus = "Error"
        self:_log("ERROR", self.lastError)
    end

    -- Kembali ke posisi PNB
    local fx, fy = self.adapter:getFeetTile()
    if fx ~= homeX or fy ~= homeY then
        self.takeStatus = "Kembali ke posisi PNB..."
        self:_emit()
        local okBack, backErr = self.adapter:findPath(homeX, homeY, 0.55, shouldContinue)
        if not okBack then
            self:_log("WARN", "AUTO TAKE: gagal kembali ke posisi PNB: " .. tostring(backErr))
        end
    end
    self.adapter:releaseInput()

    if magnet then magnet.suspended = false end
    self._takeBusy = false
    self.state = prevState

    if takenTotal > 0 then
        self.takeStats.taken = self.takeStats.taken + takenTotal
        self.takeStats.trips = self.takeStats.trips + 1
        self.takeStatus = string.format("Selesai: %d block diambil", takenTotal)
        self:_log("SUCCESS", string.format("AUTO TAKE: %d block diambil dari (%d,%d)", takenTotal, tx, ty))
    else
        self:_log("WARN", "AUTO TAKE: " .. tostring(self.takeStatus))
    end
    self:_emit()
    return okRun and runResult == true and takenTotal > 0
end

function AutoPNB:_runLoop(token)
    local function shouldContinue()
        return self:_isTokenValid(token) and not self.paused
    end

    while self:_isTokenValid(token) do
        local okCycle, errCycle = pcall(function()
            if self.paused then
                task.wait(0.12)
                return
            end

            -- STEP 1: Health & API validation
            local connOk, connMsg = self.adapter:isWorldConnected()
            if not connOk then
                self:stop("World disconnected: " .. tostring(connMsg))
                return
            end
            local charOk, charErr = self.adapter:isCharacterReady()
            if not charOk then
                self:stop("Character disconnected: " .. tostring(charErr))
                return
            end

            local blockId = self.gridConfig:resolveBlockAndSeed()
            if blockId <= 0 then
                self:stop("Invalid Block ID")
                return
            end
            local layer = self:_getLayerForBlock(blockId)

            local blockCount = self.adapter:getInventoryCount(blockId)
            local hasBreakable = self:_hasAnyExistingBreakBlock(layer)

            -- AUTO TAKE BLOCK
            local wantTake = self._takeRequested
            if not wantTake and self.gridConfig:get("takeEnabled") == true
                and blockCount <= (tonumber(self.gridConfig:get("takeMinBlocks")) or 0)
                and not hasBreakable
                and os.clock() >= self._takeNextTryAt then
                wantTake = true
            end
            if wantTake then
                self._takeRequested = false
                local takeOk = self:_runTakeTrip(shouldContinue)
                if not takeOk then
                    self._takeNextTryAt = os.clock() + 15
                end
                if not shouldContinue() then return end
                blockCount = self.adapter:getInventoryCount(blockId)
                hasBreakable = self:_hasAnyExistingBreakBlock(layer)
            end

            if blockCount <= 0 and not hasBreakable then
                if self.autoMagnet and self.gridConfig:get("magnetEnabled") == true and self.gridConfig:get("pnbCollectAfterPNB") == true then
                    self.state = "COLLECT"
                    self.activity = "Final Auto Magnet sweep..."
                    self:_emit()
                    self.autoMagnet:collect({ reason = "FINAL", shouldContinue = shouldContinue })
                end
                blockCount = self.adapter:getInventoryCount(blockId)
                if blockCount <= 0 and not self:_hasAnyExistingBreakBlock(layer) then
                    local blockName = self.adapter:getItemName(blockId)
                    self:stop(string.format("Inventory empty: %s (#%d) = 0. Ubah Block ID di FARM SETTINGS", blockName, blockId))
                    return
                end
            end

            -- STEP 2: PUT BLOCK (only PUT GRID tiles)
            local placed, putErr = 0, false
            if blockCount > 0 then
                placed, putErr = self:_runStepPut(blockId, layer, shouldContinue)
                if not shouldContinue() then return end
            else
                self.putStatus = "Skipped (0 blocks)"
            end

            -- STEP 3: BREAK BLOCK (only BREAK GRID tiles)
            local broken, breakErr = self:_runStepBreak(layer, shouldContinue)
            if not shouldContinue() then return end

            -- STEP 4: AUTO MAGNET COLLECT (zero walking)
            local doPostPnbCollect = (self.gridConfig:get("pnbCollectAfterPNB") == true)
                and (self.gridConfig:get("magnetCollectAfterPNB") == true)
                and (self.gridConfig:get("magnetEnabled") == true)
            if doPostPnbCollect and self.autoMagnet and not self.autoMagnet:isAutoActive() then
                self.state = "COLLECT"
                self.activity = "Auto Magnet collecting drops..."
                self:_emit()
                self.autoMagnet:collect({
                    reason = "AFTER_PNB",
                    shouldContinue = shouldContinue,
                })
            end

            -- AUTO BANK SEED
            local wantBank = self._bankRequested
            if not wantBank and self.gridConfig:get("bankEnabled") == true
                and os.clock() >= self._bankNextTryAt then
                local _, bankSeedId = self.gridConfig:resolveBlockAndSeed()
                local bankSeedCnt = bankSeedId > 0 and self.adapter:getInventoryCount(bankSeedId) or 0
                local threshold = tonumber(self.gridConfig:get("bankSeedThreshold")) or 200
                wantBank = bankSeedCnt >= threshold
            end
            if wantBank then
                self._bankRequested = false
                local bankOk = self:_runBankTrip(shouldContinue)
                if not bankOk then
                    self._bankNextTryAt = os.clock() + 15
                end
                if not shouldContinue() then return end
            end

            self.stats.totalCycles = self.stats.totalCycles + 1

            if putErr or breakErr then
                self._consecutiveErrors = self._consecutiveErrors + 1
                if self._consecutiveErrors >= 5 then
                    self:stop("Too many consecutive PUT/BREAK failures: " .. tostring(self.lastError))
                    return
                end
            elseif placed == 0 and broken == 0 then
                self._consecutiveErrors = self._consecutiveErrors + 1
                if self._consecutiveErrors >= 4 then
                    self:stop("PNB stuck: no blocks placed or broken in 4 cycles")
                    return
                end
                task.wait(0.25)
            end

            -- STEP 5: REPEAT CHECK
            if self.gridConfig:get("pnbAutoRepeat") ~= true then
                self:stop(string.format("Completed 1 PNB cycle (Placed: %d, Broken: %d)", placed, broken))
                return
            end

            local scanDelay = math.max(0.03, (tonumber(self.gridConfig:get("magnetScanDelayMs")) or 80) / 1000)
            self.state = "WAITING"
            self.activity = string.format("Cycle #%d done (+%d put, +%d break)", self.stats.totalCycles, placed, broken)
            self:_emit()
            task.wait(scanDelay)
        end)

        if not okCycle then
            self._consecutiveErrors = self._consecutiveErrors + 1
            self.lastError = tostring(errCycle)
            self:_log("ERROR", "AUTO PNB WORKER ERROR: " .. self.lastError)
            if self._consecutiveErrors >= 3 then
                self:stop("Fatal worker error: " .. self.lastError)
                return
            end
            task.wait(0.5)
        end
    end
end

function AutoPNB:getLiveSnapshot()
    local fx, fy = self:_getAnchorTile()
    local blockId, seedId = self.gridConfig:resolveBlockAndSeed()
    local bCnt = blockId > 0 and self.adapter:getInventoryCount(blockId) or 0
    local sCnt = seedId > 0 and self.adapter:getInventoryCount(seedId) or 0
    local putSel = self.gridConfig:countSelected("PUT")
    local breakSel = self.gridConfig:countSelected("BREAK")
    local magSnap = self.autoMagnet and self.autoMagnet:getLiveSnapshot() or {
        magnetStatus = "OFF",
        collectedSeeds = 0,
        collectedBlocks = 0,
        collectedGems = 0,
        totalCollected = 0,
        pickupSuccess = 0,
        pickupFailed = 0,
        pickupOutOfRange = 0,
    }

    local statusFlag = "OFF"
    if self.running then
        statusFlag = self.paused and "PAUSED" or "ON"
    end

    local posText = (fx and fy) and string.format("%d, %d", fx, fy) or "-, -"
    local gridPosText = self.activeTile
        and string.format("(%d,%d) [rel %d,%d] %s", self.activeTile.wx, self.activeTile.wy, self.activeTile.dx, self.activeTile.dy, self.activeTile.action)
        or posText

    local blockName = blockId > 0 and self.adapter:getItemName(blockId) or "None"
    local seedName = seedId > 0 and self.adapter:getItemName(seedId) or "None"

    return {
        pnbStatus = statusFlag,
        state = self.state,
        putStatus = self.putStatus,
        breakStatus = self.breakStatus,
        gridSelectionStatus = string.format("PUT: %d | BREAK: %d", putSel, breakSel),
        currentGridPos = gridPosText,
        charPos = posText,
        totalPlaced = self.stats.totalPlaced,
        totalBroken = self.stats.totalBroken,
        totalCycles = self.stats.totalCycles,
        putSelectedCount = putSel,
        breakSelectedCount = breakSel,
        currentInventory = string.format("Blk: %d | Seed: %d", bCnt, sCnt),
        activeBlockLabel = string.format("Block: %s (#%d) [x%d]  •  Seed: %s (#%d) [x%d]", blockName, blockId, bCnt, seedName, seedId, sCnt),
        activeBlockCount = bCnt,
        activity = self.activity,
        lastError = self.lastError,
        runtimeSec = self:getRuntimeSec(),
        bankStatus = self.bankStatus,
        bankSeedText = string.format("%d / %d", sCnt, tonumber(self.gridConfig:get("bankSeedThreshold")) or 200),
        bankTotal = string.format("%d seed (%d trip)", self.bankStats.banked, self.bankStats.trips),

        takeStatus = self.takeStatus,
        takeBlockText = string.format("%d (min %d)", bCnt, tonumber(self.gridConfig:get("takeMinBlocks")) or 0),
        takeTotal = string.format("%d block (%d trip)", self.takeStats.taken, self.takeStats.trips),

        magnetStatus = magSnap.magnetStatus,
        collectedSeeds = magSnap.collectedSeeds,
        collectedBlocks = magSnap.collectedBlocks,
        collectedGems = magSnap.collectedGems,
        totalCollected = magSnap.totalCollected,
        pickupSuccess = magSnap.pickupSuccess,
        pickupFailed = magSnap.pickupFailed,
        pickupOutOfRange = magSnap.pickupOutOfRange,
    }
end

function AutoPNB:cleanup()
    self:stop("Module cleanup")
end

return AutoPNB
end

__MODULES["AutoDirtExtras"] = function()
-- Fitur tambahan Auto DirtFarm: platform samping, ambil dari storage, buang item,
-- panen/tanam seed, dan banyak world.
return function(D)
    local floor = math.floor

    local function splitList(s)
        local out = {}
        for part in string.gmatch(tostring(s or ""), "[^,%s]+") do out[#out + 1] = part end
        return out
    end

    function D:_worldList()
        return splitList(self:_cfg("dirtWorlds"))
    end

    -- ---------- pindah world ----------

    function D:_travel(name, live)
        local a = self.adapter
        if string.upper(a:getWorldName()) == string.upper(name) then return true end
        self._travelling = true
        if self.autoMagnet then self.autoMagnet:stopAuto("DIRT") end
        a:releaseInput()
        self:_set("TRAVEL", "Masuk world " .. name)
        local ok, err = a:enterWorld(name)
        local arrived = false
        if ok then
            local t0 = os.clock()
            while live() and os.clock() - t0 < 12 do
                if string.upper(a:getWorldName()) == string.upper(name) and a:isCharacterReady() then
                    arrived = true
                    break
                end
                task.wait(0.25)
            end
        end
        task.wait(1.0)
        self._travelling = false
        self:_progress()
        if live() and self.autoMagnet then self.autoMagnet:startAuto("DIRT") end
        if arrived then return true end
        return false, "Gagal masuk world " .. name .. ": " .. tostring(err or "timeout")
    end

    -- ---------- platform ----------

    function D:_isPlatformItem(id)
        local it = self.adapter:getItem(id)
        return it ~= nil and it.platform == true
    end

    function D:_platformId()
        local cfg = floor(tonumber(self:_cfg("dirtPlatformId")) or 0)
        if cfg > 0 then return cfg end
        local a = self.adapter
        local items = a.st and a.st.Items
        if type(items) ~= "table" then return 0 end
        for id in pairs(items) do
            if type(id) == "number" and self:_isPlatformItem(id) and a:getInventoryCount(id) > 0 then
                return id
            end
        end
        return 0
    end

    local function sides(P)
        return { { x = P.x0 + 1, stand = P.x0 + 2 }, { x = P.x1 - 1, stand = P.x1 - 2 } }
    end

    function D:_platformsNeeded(P)
        local n = 0
        for k = 1, P.N - 1 do
            for _, s in ipairs(sides(P)) do
                if not self.adapter:isPlatform(s.x, P.ys[k]) then n = n + 1 end
            end
        end
        for y = P.topY - 2, 2, -2 do
            for _, s in ipairs(sides(P)) do
                if not self.adapter:isPlatform(s.x, y) then n = n + 1 end
            end
        end
        return n
    end

    -- Tangga platform di atas lahan, dipasang dari bawah ke atas seperti contoh (sampai y=2).
    -- Gagal = hanya peringatan, farm tetap jalan.
    function D:_placeUpperPlatforms(P, live)
        if self:_cfg("dirtPlatforms") ~= true then return end
        local a = self.adapter
        for _, s in ipairs(sides(P)) do
            for y = P.topY - 2, 2, -2 do
                if not live() then return end
                if not a:isPlatform(s.x, y) then
                    self:_set("PLATFORM", string.format("Pasang platform atas (%d,%d)", s.x, y))
                    local id = self:_platformId()
                    local ok, err = false, "platform habis"
                    if a:getTileFg(s.x, y) ~= 0 then
                        err = "tile terisi"
                    elseif id > 0 and a:getInventoryCount(id) > 0 then
                        ok, err = self:_stand(s.x, y + 1, live)
                        if ok then ok, err = a:placeTile("fg", s.x, y, id) end
                    end
                    if not ok then
                        self:_log("WARN", string.format("Platform atas (%d,%d) dilewati: %s", s.x, y, tostring(err)))
                        break
                    end
                    self:_progress()
                    task.wait(0.2)
                end
            end
        end
    end

    -- Dipanggil sebelum menggali, saat karakter masih di atas.
    function D:_restockPlatforms(P, live)
        if self:_cfg("dirtPlatforms") ~= true then return true end
        local a = self.adapter
        local need = self:_platformsNeeded(P)
        local id = self:_platformId()
        local function missing()
            return need - (id > 0 and a:getInventoryCount(id) or 0)
        end
        if missing() <= 0 then return true end
        local storage = splitList(self:_cfg("dirtStorageWorld"))[1]
        if not storage then
            return false, string.format("Platform kurang %d. Isi inventory atau isi Storage World", missing())
        end

        local farm = a:getWorldName()
        local ok, err = self:_travel(storage, live)
        if not ok then return false, err end

        local failed, deadline = {}, os.clock() + 90
        while live() and missing() > 0 and os.clock() < deadline do
            local target
            for _, d in ipairs(a:getDrops()) do
                local match = (id > 0 and d.id == id) or (id == 0 and self:_isPlatformItem(d.id))
                if match and d.uid ~= nil and (tonumber(d.n) or 0) > 0 and not failed[d.uid] then
                    target = d
                    break
                end
            end
            if not target then break end
            id = target.id
            a:findPath(floor(tonumber(target.x or target.X) or 0), floor(tonumber(target.y or target.Y) or 0), 1.2, live)
            local got = a:takeDrop(target, math.min(tonumber(target.n) or 0, missing()))
            if not got then failed[target.uid] = true end
            self:_progress()
            task.wait(0.3)
        end

        ok, err = self:_travel(farm, live)
        if not ok then return false, err end
        if missing() > 0 then
            return false, string.format("Platform di storage tidak cukup, kurang %d", missing())
        end
        return true
    end

    -- Pasang platform di kolom kiri dan kanan pada baris tanah lantai k.
    function D:_placePlatforms(P, k, live)
        if self:_cfg("dirtPlatforms") ~= true or k >= P.N then return true end
        local a = self.adapter
        local y = P.ys[k]
        for _, s in ipairs(sides(P)) do
            if not a:isPlatform(s.x, y) then
                self:_set("PLATFORM", string.format("Pasang platform (%d,%d)", s.x, y))
                local id = self:_platformId()
                if id <= 0 or a:getInventoryCount(id) <= 0 then return false, "Platform habis" end
                local ok, err = self:_stand(s.stand, y - 1, live)
                if not ok then return false, err end
                ok, err = self:_clearTile(s.x, y, live, { fgOnly = true })
                if not ok then return false, err end
                ok, err = a:placeTile("fg", s.x, y, id)
                if not ok then return false, "Pasang platform gagal: " .. tostring(err) end
                self:_progress()
                task.wait(0.2)
            end
        end
        -- ujung satunya juga dilubangi; lubang turun dibuat oleh _descend
        local edge = (k % 2 == 1) and P.x0 or P.x1
        if a:getTileFg(edge, y) ~= 0 then
            local inner = edge == P.x0 and edge + 1 or edge - 1
            local ok, err = self:_stand(inner, y - 1, live)
            if not ok then return false, err end
            ok, err = self:_clearTile(edge, y, live, { fgOnly = true })
            if not ok then return false, err end
        end
        return true
    end

    -- ---------- lava ----------

    function D:_clearLava(P, k, live)
        local a = self.adapter
        local y = P.ys[k]
        for x = P.x0, P.x1 do
            if a:isHazard(x, y) then
                local stand = x > P.x0 and x - 1 or x + 1
                local ok, err = self:_stand(stand, y - 1, live)
                if not ok then return false, err end
                ok, err = self:_ensureSolid(x, y, live)
                if not ok then return false, err end
            end
        end
        return true
    end

    -- ---------- buang item ----------

    function D:_trash()
        if self:_cfg("dirtTrash") ~= true then return end
        local a = self.adapter
        local remote = self:_cfg("dirtTrashRemote")
        local keep = floor(tonumber(self:_cfg("dirtTrashKeep")) or 100)

        local function throw(id, n)
            if n <= 0 or self._trashBroken then return end
            local ok, _, err = a:trashItem(id, n, remote)
            if not ok then
                self._trashBroken = true
                self:_log("WARN", "Buang item dimatikan untuk sesi ini: " .. tostring(err))
            end
            self:_progress()
        end

        -- sampah: dibuang semua
        for _, s in ipairs(splitList(self:_cfg("dirtTrashIds"))) do
            local id = tonumber(s)
            if id then throw(id, a:getInventoryCount(id)) end
        end
        -- block dirt dan seed: hanya kelebihannya
        for _, id in ipairs({ self:_blockId(), floor(tonumber(self:_cfg("dirtSeedId")) or 0) }) do
            if id > 0 then
                local count = a:getInventoryCount(id)
                if count > 195 then throw(id, count - keep) end
            end
        end
    end

    -- ---------- seed ----------

    function D:_isFarmTree(x, y)
        return (tonumber(self:_cfg("dirtSeedId")) or 0) > 0 and self.adapter:getTreeAt(x, y) ~= nil
    end

    -- Panen pohon matang lalu tanam lagi di baris paling atas. Gagal = hanya peringatan.
    function D:_tendSeeds(P, live)
        local a = self.adapter
        local seed = floor(tonumber(self:_cfg("dirtSeedId")) or 0)
        if seed <= 0 then return end
        local count = floor(tonumber(self:_cfg("dirtSeedCount")) or 24)
        local row = P.ys[1] - 1
        for x = P.x0 + 2, math.min(P.x1 - 2, P.x0 + 1 + count) do
            if not live() then return end
            local ripe = a:isTreeRipe(x, row)
            local empty = a:getTileFg(x, row) == 0 and a:getInventoryCount(seed) > 0 and self:_solidAt(x, row + 1)
            if ripe or empty then
                self:_set("SEED", string.format("%s (%d,%d)", ripe and "Panen" or "Tanam", x, row))
                local ok, err = self:_stand(x - 1, row, live)
                if ok and ripe then
                    ok, err = self:_clearTile(x, row, live, { fgOnly = true })
                    if ok then self:_collect(live) end
                end
                if ok and a:getTileFg(x, row) == 0 and a:getInventoryCount(seed) > 0 then
                    ok, err = a:plantSeed(seed, x, row)
                    task.wait(0.2)
                end
                if not ok then
                    self:_log("WARN", "Seed dilewati: " .. tostring(err))
                    return
                end
                self:_progress()
            end
        end
    end
end
end

__MODULES["AutoDirtFarm"] = function()
local AutoDirtFarm = {}
AutoDirtFarm.__index = AutoDirtFarm

local floor, abs = math.floor, math.abs
__require("AutoDirtExtras")(AutoDirtFarm)

-- Satu lubang turun per lantai, di kolom paling ujung (lantai ganjil kanan, genap kiri)
local function descentCol(P, k)
    if k % 2 == 1 then return P.x1 end
    return P.x0
end

function AutoDirtFarm.new(deps)
    local self = setmetatable({}, AutoDirtFarm)
    self.adapter = deps.adapter
    self.config = deps.config
    self.autoMagnet = deps.autoMagnet
    self.rotation = deps.rotation
    self.autoPNB = deps.autoPNB
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler

    self.running = false
    self.paused = false
    self._runToken = 0
    self.state = "IDLE"
    self.activity = "Idle"
    self.lastError = "None"
    self.floor = 0
    self.totalFloors = 0
    self.plan = nil
    self.startedAt = 0
    self.stoppedDurationSec = 0
    self.stats = { dug = 0, filled = 0, swept = 0 }
    self._detectedBlock = nil
    self._lastProgressAt = os.clock()
    self._consecutiveErrors = 0
    self._listeners = {}
    self._unsubs = {}
    return self
end

-- ---------- util ----------

function AutoDirtFarm:subscribeMonitor(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function AutoDirtFarm:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb)
    end
end

function AutoDirtFarm:_log(status, msg)
    if self.logger then
        self.logger:log(status, msg)
    end
end

function AutoDirtFarm:_set(state, activity)
    self.state = state
    if activity then
        self.activity = activity
    end
    self:_emit()
end

function AutoDirtFarm:_progress()
    self._lastProgressAt = os.clock()
end

function AutoDirtFarm:_isTokenValid(token)
    return self.running and self._runToken == token
end

function AutoDirtFarm:_cfg(key)
    return self.config:get(key)
end

function AutoDirtFarm:_blockId()
    local cfgId = floor(tonumber(self:_cfg("dirtBlockId")) or 0)
    if cfgId > 0 then
        return cfgId
    end
    return self._detectedBlock or 0
end

function AutoDirtFarm:_solidAt(x, y)
    local a = self.adapter
    local id = a:getTileFg(x, y)
    if not id or id == 0 then return false end
    if a:isHazard(x, y) then return false end
    local it = a:getItem(id)
    return it ~= nil and it.solid == true and not a:isSeedItem(id)
end

-- ---------- rencana ----------

function AutoDirtFarm:_buildPlan()
    local a = self.adapter
    local W, H = a:getWorldDimensions()
    if W <= 0 or H <= 0 then
        return nil, "World belum termuat"
    end
    local x0 = floor(tonumber(self:_cfg("dirtX0")) or 0)
    local x1 = floor(tonumber(self:_cfg("dirtX1")) or 0)
    local topY = floor(tonumber(self:_cfg("dirtTopY")) or 1)
    local want = floor(tonumber(self:_cfg("dirtFloors")) or 28)

    local auto = self:_cfg("dirtAuto") == true
    if auto then
        -- selebar world, mulai dari permukaan tanah pertama, sampai bedrock
        x0, x1, want = 0, W - 1, 200
        topY = 1
        for y = 1, H - 1 do
            local n, air = 0, 0
            for x = 0, W - 1 do
                if self:_solidAt(x, y) or a:isPlatform(x, y) then n = n + 1 end
                if (a:getTileFg(x, y - 1) or 0) == 0 then air = air + 1 end
            end
            if n * 2 >= W and air * 2 >= W then
                topY = y
                break
            end
        end
    end

    x0 = math.clamp(x0, 0, W - 1)
    if x1 <= 0 or x1 >= W then x1 = W - 1 end
    if topY < 1 then topY = 1 end
    if x1 - x0 < 4 then
        return nil, "Lebar Dirt Farm minimal 5 kolom (cek X awal / X akhir)"
    end

    local solid = 0
    for x = x0, x1 do
        if self:_solidAt(x, topY) then solid = solid + 1 end
    end
    if solid * 2 < (x1 - x0 + 1) then
        return nil, string.format(
            "Y baris atas (%d) bukan tanah. Berdiri di atas block pertama baris paling atas lalu tekan SET POSISI", topY)
    end

    local ys = {}
    for k = 1, want do
        local y = topY + (k - 1) * 2
        if y > H - 3 then break end
        local prot = 0
        for x = x0, x1 do
            if a:isProtectedTile(x, y) then prot = prot + 1 end
        end
        if prot * 2 > (x1 - x0 + 1) then break end -- bedrock / lock
        ys[#ys + 1] = y
    end
    if #ys == 0 then
        return nil, "Tidak ada baris yang bisa dikerjakan (bedrock / world terkunci / Y terlalu bawah)"
    end

    return { x0 = x0, x1 = x1, topY = topY, ys = ys, N = #ys, want = want, W = W, H = H }
end

function AutoDirtFarm:_floorDone(P, k)
    local a = self.adapter
    local y, cy = P.ys[k], P.ys[k] - 1
    for x = P.x0, P.x1 do
        if (a:getTileFg(x, cy) or 1) ~= 0 and not self:_locked(x, cy) and not (k == 1 and self:_isFarmTree(x, cy)) then return false end
    end
    if self:_cfg("dirtPlatforms") == true and k < P.N then
        if not a:isPlatform(P.x0 + 1, y) or not a:isPlatform(P.x1 - 1, y) then return false end
        if a:getTileFg(P.x0, y) ~= 0 or a:getTileFg(P.x1, y) ~= 0 then return false end
    end
    if k < P.N then
        local dc = descentCol(P, k)
        if (a:getTileFg(dc, y) or 1) ~= 0 or (a:getTileFg(dc, y + 1) or 1) ~= 0 then
            return false
        end
    end
    return true
end

function AutoDirtFarm:_locked(x, y)
    local a = self.adapter
    local id = a:getTileFg(x, y)
    return id ~= nil and id ~= 0 and (a:isProtectedTile(x, y) or not a:canEdit(x, y, false))
end

-- ---------- gerak ----------

function AutoDirtFarm:_waitGrounded(live, maxSec)
    local a = self.adapter
    local t0 = os.clock()
    while live() and os.clock() - t0 < (maxSec or 2) do
        local ps = a:getPlayerState()
        if ps and ps.grounded then return true end
        task.wait(0.05)
    end
    local ps = a:getPlayerState()
    return ps ~= nil and ps.grounded
end

function AutoDirtFarm:_stand(x, y, live)
    local a = self.adapter
    for _ = 1, 4 do
        if not live() then return false, "cancelled" end
        local ps = a:getPlayerState()
        if not ps or ps.dead then return false, "Karakter tidak tersedia" end
        local fx, fy = a:getFeetTile()
        if fx == x and fy == y and ps.grounded then
            a:releaseInput()
            return true
        end
        if ps.grounded then
            a:findPath(x, y, 0.5, live)
        end
        self:_waitGrounded(live, 2.0)
        self:_progress()
    end
    local fx, fy = a:getFeetTile()
    if fx == x and fy == y then return true end
    return false, string.format("Gagal berdiri di (%d,%d); posisi sekarang (%s,%s)",
        x, y, tostring(fx), tostring(fy))
end

-- ---------- aksi tile ----------

-- Pecahkan fg lalu (opsional) background. Background hanya dipecah di bawah permukaan.
function AutoDirtFarm:_clearTile(x, y, live, opts)
    local a = self.adapter
    local delay = math.max(50, tonumber(self:_cfg("dirtHitDelayMs")) or 200) / 1000
    local layers = { "fg" }
    local bgOk = self:_cfg("dirtDigBg") == true
        and not (opts and opts.fgOnly)
        and self.plan ~= nil and y >= self.plan.topY
    if bgOk then layers[2] = "bg" end

    for _, layer in ipairs(layers) do
        local hits, maxHits = 0, nil
        while live() do
            local id = (layer == "fg") and a:getTileFg(x, y) or a:getTileBg(x, y)
            if id == nil then return false, "Tile di luar world" end
            if id == 0 then break end
            if layer == "fg" and a:isProtectedTile(x, y) then
                return false, string.format("Tile (%d,%d) dilindungi / tidak bisa dipecah", x, y)
            end
            if not a:canEdit(x, y, false) then
                return false, string.format("Tile (%d,%d) terkunci", x, y)
            end
            if not a:isWithinReach(x, y, a:getPunchRange() - 0.1) then
                return false, string.format("Tile (%d,%d) di luar jangkauan pukul", x, y)
            end
            local it = a:getItem(id)
            maxHits = maxHits or ((tonumber(it and it.hits) or 4) * 3 + 8)

            local ok, err = a:hitTile(x, y)
            hits = hits + 1
            self:_progress()
            if not ok and hits >= 4 then
                return false, string.format("Pukul (%d,%d) gagal: %s", x, y, tostring(err))
            end
            task.wait(delay)

            local now = (layer == "fg") and a:getTileFg(x, y) or a:getTileBg(x, y)
            if now == 0 then
                if layer == "fg" then
                    self.stats.dug = self.stats.dug + 1
                    if not self._detectedBlock and it and it.solid and not a:isSeedItem(id) then
                        self._detectedBlock = id
                    end
                end
                break
            end
            if hits > maxHits then
                return false, string.format("Tile (%d,%d) tidak pecah setelah %d pukulan", x, y, hits)
            end
        end
    end
    if not live() then return false, "cancelled" end
    return true
end

function AutoDirtFarm:_collect(live)
    local m = self.autoMagnet
    if not m then return end
    pcall(m.collect, m, { force = true, reason = "DIRT", shouldContinue = live, maxStacks = 40 })
end

function AutoDirtFarm:_placeBlock(x, y, live)
    local a = self.adapter
    local id = self:_blockId()
    if id <= 0 then
        return false, "Block ID belum diketahui (isi Block ID di setelan Auto Dirt)"
    end
    local t0 = os.clock()
    while a:getInventoryCount(id) <= 0 do
        if not live() then return false, "cancelled" end
        self:_collect(live)
        if a:getInventoryCount(id) > 0 then break end
        if os.clock() - t0 > 6 then
            return false, string.format("Block %s habis, butuh untuk menambal (%d,%d). Tambah block lalu RESUME",
                a:getItemName(id), x, y)
        end
        task.wait(0.4)
    end
    if not a:isWithinReach(x, y, a:getBuildRange() - 0.1) then
        return false, string.format("Tile tambal (%d,%d) di luar jangkauan", x, y)
    end
    if a:overlapsPlayer(x, y) then
        return false, string.format("Tile tambal (%d,%d) menimpa karakter", x, y)
    end
    local ok, err = a:placeTile("fg", x, y, id)
    if not ok then
        return false, string.format("Pasang block (%d,%d) gagal: %s", x, y, tostring(err))
    end
    self.stats.filled = self.stats.filled + 1
    self:_progress()
    task.wait(0.15)
    return true
end

-- Pastikan tile ini padat & aman (bukan kosong / lava / pohon)
function AutoDirtFarm:_ensureSolid(x, y, live)
    local a = self.adapter
    if self:_solidAt(x, y) or a:isPlatform(x, y) then return true end
    local id = a:getTileFg(x, y)
    if id == nil then return true end
    if id ~= 0 then
        if a:isProtectedTile(x, y) then return true end
        local ok, err = self:_clearTile(x, y, live, { fgOnly = true })
        if not ok then return false, err end
    end
    if self:_cfg("dirtFillGaps") ~= true then
        return false, string.format("Celah di (%d,%d) dan Tambal Celah dimatikan", x, y)
    end
    return self:_placeBlock(x, y, live)
end

-- ---------- lorong ----------

function AutoDirtFarm:_digCorridor(P, k, ax, live)
    local a = self.adapter
    local y = P.ys[k]
    local cy = y - 1
    self:_set("DIG", string.format("Lantai %d/%d: gali lorong y=%d", k, P.N, cy))

    local ok, err = self:_stand(ax, cy, live)
    if not ok then return false, err end

    local order = (k % 2 == 1) and { -1, 1 } or { 1, -1 }
    -- jarak berdiri ke tile yang dipukul (2 = ada satu tile kosong di antaranya)
    local gap = math.clamp(floor(tonumber(self:_cfg("dirtPunchGap")) or 2), 1, 2)

    for _, dir in ipairs(order) do
        local okS, errS = self:_stand(ax, cy, live)
        if not okS then return false, errS end
        local x = ax
        local passedLock = false
        -- segmen di balik area terkunci yang tidak terjangkau dilewati, bukan bikin berhenti
        local function skipSide(why)
            if not passedLock or not live() then return false end
            self:_log("WARN", "Sisi di balik area terkunci dilewati: " .. tostring(why))
            return true
        end
        while live() do
            local nx = x + dir
            if nx < P.x0 or nx > P.x1 then break end

            if self:_locked(nx, cy) then passedLock = true end
            if not self:_locked(nx, y) then
                local s, e = self:_ensureSolid(nx, y, live)
                if not s then
                    if skipSide(e) then break end
                    return false, e
                end
            end
            if not self:_isFarmTree(nx, cy) and not self:_locked(nx, cy) and ((a:getTileFg(nx, cy) or 1) ~= 0
                or (self:_cfg("dirtDigBg") == true and cy >= P.topY and (a:getTileBg(nx, cy) or 0) ~= 0)) then
                -- mundur maksimal sampai titik awal lorong, karena di belakangnya belum tentu kosong
                local sx = nx - dir * gap
                if (sx - ax) * dir < 0 then sx = ax end
                local st, se = self:_stand(sx, cy, live)
                if not st then
                    if skipSide(se) then break end
                    return false, se
                end
                -- posisi di dalam tile bisa membuat jarak sedikit kurang; maju satu tile
                if not a:isWithinReach(nx, cy, a:getPunchRange() - 0.1) then
                    st, se = self:_stand(nx - dir, cy, live)
                    if not st then
                        if skipSide(se) then break end
                        return false, se
                    end
                end
                local c, ce = self:_clearTile(nx, cy, live)
                if not c then return false, ce end
            end

            self:_collect(live)
            x = nx
        end

        -- jalan sampai ujung supaya drop terakhir ikut terambil
        if x ~= ax then
            local st, se = self:_stand(x, cy, live)
            if not st and not skipSide(se) then return false, se end
            self:_collect(live)
        end
    end
    if not live() then return false, "cancelled" end
    return true
end

function AutoDirtFarm:_descend(P, k, live)
    local a = self.adapter
    local y, dc = P.ys[k], descentCol(P, k)
    self:_set("DESCEND", string.format("Turun lantai %d -> %d (kolom %d)", k, k + 1, dc))

    local holeOpen = (a:getTileFg(dc, y) or 1) == 0
    local lowOpen = (a:getTileFg(dc, y + 1) or 1) == 0

    if not holeOpen then
        local ok, err = self:_stand(dc, y - 1, live)
        if not ok then return false, err end
        ok, err = self:_clearTile(dc, y, live)
        if not ok then return false, err end
        self:_waitGrounded(live, 2.5)
    end

    if not lowOpen then
        local ok, err = self:_stand(dc, y, live)
        if not ok then return false, err end
        -- pijakan tempat mendarat harus padat (bukan lava / bolong)
        ok, err = self:_ensureSolid(dc, y + 2, live)
        if not ok then return false, err end
        ok, err = self:_clearTile(dc, y + 1, live)
        if not ok then return false, err end
        self:_waitGrounded(live, 2.5)
    end

    local ok, err = self:_stand(dc, y + 1, live)
    if not ok then return false, err end
    self:_collect(live)
    return true
end

-- ---------- sapu drop ----------

function AutoDirtFarm:_sweepDrops(P, live)
    local a = self.adapter
    local failed = {}
    local deadline = os.clock() + 120
    local yMin, yMax = P.ys[1] - 2, P.ys[P.N] + 2

    while live() and os.clock() < deadline do
        local ps = a:getPlayerState()
        if not ps then break end
        local list = {}
        for _, d in ipairs(a:getDrops()) do
            local dx, dy = tonumber(d.x or d.X), tonumber(d.y or d.Y)
            if d.uid ~= nil and dx and dy and (tonumber(d.n) or 0) > 0 and not failed[d.uid]
                and dx >= P.x0 and dx < P.x1 + 1 and dy >= yMin and dy <= yMax then
                table.insert(list, {
                    d = d, x = floor(dx), y = floor(dy),
                    dist = abs(dx - ps.px) + 2 * abs(dy - ps.py),
                })
            end
        end
        if #list == 0 then break end
        table.sort(list, function(p, q) return p.dist < q.dist end)

        local t = list[1]
        self:_set("SWEEP", string.format("Ambil drop (%d,%d), sisa %d", t.x, t.y, #list))
        if a:isSolid(t.x, t.y) then
            failed[t.d.uid] = true
        else
            a:findPath(t.x, t.y, 1.2, live)
            self:_collect(live)
            task.wait(0.15)
            if (tonumber(t.d.n) or 0) > 0 then
                failed[t.d.uid] = true
            else
                self.stats.swept = self.stats.swept + 1
            end
        end
        self:_progress()
    end
end

function AutoDirtFarm:_countGaps(P)
    local gaps = 0
    for k = 1, P.N do
        local y = P.ys[k]
        local hole = k < P.N and descentCol(P, k) or nil
        local sideOpen = k < P.N and self:_cfg("dirtPlatforms") == true
        for x = P.x0, P.x1 do
            if x ~= hole and not (sideOpen and (x == P.x0 or x == P.x1)) and not self:_solidAt(x, y) and not a:isPlatform(x, y) then
                gaps = gaps + 1
            end
        end
    end
    return gaps
end

-- ---------- loop ----------

-- Hasil: "done" | "retry", err | "fatal", err
function AutoDirtFarm:_work(P, live)
    local a = self.adapter
    local startK = 1
    for k = 1, P.N do
        if self:_floorDone(P, k) then startK = k + 1 else break end
    end
    if startK > P.N then
        self:_tendSeeds(P, live)
        return "done"
    end
    local okR, errR = self:_restockPlatforms(P, live)
    if not okR then return "fatal", errR end
    self:_placeUpperPlatforms(P, live)
    self:_tendSeeds(P, live)
    if startK > 1 then
        self:_log("INFO", string.format("Lanjut dari lantai %d (lantai 1-%d sudah selesai)", startK, startK - 1))
    end

    for k = startK, P.N do
        if not live() then return "retry", "cancelled" end
        self.floor = k
        local ax
        if k == 1 then
            local fx = a:getFeetTile()
            ax = math.clamp(fx or (P.x0 + 1), P.x0, P.x1)
        else
            ax = descentCol(P, k - 1)
        end

        local ok, err = self:_digCorridor(P, k, ax, live)
        if not ok then return "retry", err end
        ok, err = self:_clearLava(P, k, live)
        if not ok then return "retry", err end
        ok, err = self:_placePlatforms(P, k, live)
        if not ok then return "retry", err end
        self:_trash()

        if k < P.N then
            ok, err = self:_descend(P, k, live)
            if not ok then return "retry", err end
        end
        self._consecutiveErrors = 0
        self:_log("SUCCESS", string.format("Lantai %d/%d selesai", k, P.N))
    end
    return "done"
end

function AutoDirtFarm:_runLoop(token)
    local function live()
        return self:_isTokenValid(token) and not self.paused
    end

    while self:_isTokenValid(token) do
        if self.paused then
            task.wait(0.2)
        else
            local okC, why = self.adapter:isCharacterReady()
            if not okC then
                self:_set("WAITING", "Menunggu karakter: " .. tostring(why))
                task.wait(1.0)
            else
                local okRun, status, err = pcall(function()
                    local list = self:_worldList()
                    if #list > 0 then
                        local okT, errT = self:_travel(list[self._worldIndex], live)
                        if not okT then return "retry", errT end
                    end
                    local P, perr = self:_buildPlan()
                    if not P then return "fatal", perr end
                    self.plan = P
                    self.totalFloors = P.N
                    return self:_work(P, live)
                end)

                if not okRun then
                    self._consecutiveErrors = self._consecutiveErrors + 1
                    self.lastError = tostring(status)
                    self:_log("ERROR", "Worker error: " .. tostring(status))
                    if self._consecutiveErrors >= 5 then
                        self:stop("Error berulang: " .. tostring(status))
                        return
                    end
                    task.wait(1.5)
                elseif status == "done" then
                    local P = self.plan
                    if self:_cfg("dirtFinalSweep") == true and P then
                        self:_sweepDrops(P, live)
                    end
                    if P and live() then self:_tendSeeds(P, live) end
                    local backX = floor(tonumber(self:_cfg("dirtReturnX")) or 0)
                    if P and backX > 0 and live() then
                        backX = math.clamp(backX, P.x0, P.x1)
                        self:_set("RETURN", "Kembali ke X=" .. backX)
                        local back, why = self:_stand(backX, P.topY - 1, live)
                        if not back then self:_log("WARN", "Gagal kembali: " .. tostring(why)) end
                    end
                    self:_trash()
                    if not self:_isTokenValid(token) then return end
                    local gaps = P and self:_countGaps(P) or 0
                    self:_log("SUCCESS", string.format("Dirt Farm selesai: %d lantai, %d block pecah, %d ditambal",
                        self.totalFloors, self.stats.dug, self.stats.filled))
                    if self._worldIndex < #self:_worldList() then
                        self._worldIndex = self._worldIndex + 1
                        self.floor = 0
                    else
                        self:stop(string.format("Selesai: %d lantai%s", self.totalFloors,
                            gaps > 0 and string.format(" (%d tile lahan belum padat)", gaps) or ""))
                        return
                    end
                elseif status == "fatal" then
                    self.lastError = tostring(err)
                    self:stop(tostring(err))
                    return
                else -- retry
                    if err ~= "cancelled" and live() then
                        self._consecutiveErrors = self._consecutiveErrors + 1
                        self.lastError = tostring(err)
                        self:_log("WARN", "Dicoba lagi: " .. tostring(err))
                        if self._consecutiveErrors >= 6 then
                            self:stop("Gagal berulang: " .. tostring(err))
                            return
                        end
                        self.adapter:releaseInput()
                        task.wait(1.0)
                    end
                end
            end
        end
    end
end

-- ---------- kontrol ----------

function AutoDirtFarm:_bindEvents()
    self:_unbindEvents()
    table.insert(self._unsubs, self.adapter:on("WorldClosed", function(reason)
        if self.running and not self._travelling then self:stop("World disconnected: " .. tostring(reason or "Closed")) end
    end))
    table.insert(self._unsubs, self.adapter:on("ConnectionChanged", function(kind, msg)
        if self.running and not self._travelling then self:stop("Connection lost (" .. tostring(kind) .. "): " .. tostring(msg)) end
    end))
end

function AutoDirtFarm:_unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
end

function AutoDirtFarm:_fail(msg)
    self.lastError = tostring(msg)
    self.state = "ERROR"
    self.activity = tostring(msg)
    self:_log("ERROR", "AUTO DIRT: " .. tostring(msg))
    self:_emit()
    return false, msg
end

function AutoDirtFarm:start()
    if self.running then
        if self.paused then return self:resume() end
        return false, "Auto Dirt Farm sudah berjalan"
    end
    if self.rotation and self.rotation.running then return self:_fail("Stop Auto Rotasi dulu") end
    if self.autoPNB and self.autoPNB.running then return self:_fail("Stop Auto PNB dulu") end

    local a = self.adapter
    if not a:isRotationApiReady() then
        local okConn = a:connect()
        if not okConn or not a:isRotationApiReady() then
            return self:_fail("API Growblox (world / tile / inventory) belum siap")
        end
    end
    local charOk, charErr = a:isCharacterReady()
    if not charOk then return self:_fail("Karakter belum siap: " .. tostring(charErr)) end

    self._worldIndex, self._trashBroken = 1, false
    local list = self:_worldList()
    if #list > 0 then
        local okT, errT = self:_travel(list[1], function() return true end)
        if self.autoMagnet then self.autoMagnet:stopAuto("DIRT") end
        if not okT then return self:_fail(errT) end
    end
    local P, perr = self:_buildPlan()
    if not P then return self:_fail(perr) end

    self.plan = P
    self.totalFloors = P.N
    self.floor = 0
    self._detectedBlock = nil
    for x = P.x0, P.x1 do
        local id = a:getTileFg(x, P.topY)
        if id and id ~= 0 and self:_solidAt(x, P.topY) then
            self._detectedBlock = id
            break
        end
    end

    self._runToken = self._runToken + 1
    local token = self._runToken
    self.running, self.paused = true, false
    self._consecutiveErrors = 0
    self.lastError = "None"
    self.startedAt = os.clock()
    self.stoppedDurationSec = 0
    self._lastProgressAt = os.clock()
    self.config:set("dirtEnabled", true)
    pcall(self.config.save, self.config) -- simpan posisi & setelan supaya auto resume memakai nilai yang sama

    self:_bindEvents()
    if self.autoMagnet then self.autoMagnet:startAuto("DIRT") end
    self:_set("INITIALIZING", "Mulai")
    self:_log("INIT", string.format("AUTO DIRT FARM START | x %d-%d | y mulai %d | %d lantai%s",
        P.x0, P.x1, P.topY, P.N,
        P.N < P.want and string.format(" (diminta %d, hanya muat %d)", P.want, P.N) or ""))

    task.spawn(function() self:_runLoop(token) end)
    task.spawn(function() -- watchdog macet
        while self:_isTokenValid(token) do
            task.wait(5)
            if self:_isTokenValid(token) and not self.paused and os.clock() - self._lastProgressAt > 90 then
                self:stop("Macet 90 detik tanpa progres. " .. tostring(self.activity))
                return
            end
        end
    end)
    return true
end

function AutoDirtFarm:stop(reason)
    self._runToken = self._runToken + 1
    if self.running and self.startedAt > 0 then
        self.stoppedDurationSec = math.max(0, os.clock() - self.startedAt)
    end
    self.running, self.paused = false, false
    self.adapter:releaseInput()
    self:_unbindEvents()
    if self.autoMagnet then self.autoMagnet:stopAuto("DIRT") end
    self.config:set("dirtEnabled", false)
    self.state = "STOPPED"
    self.activity = reason or "Stopped by user"
    self:_log("STOP", "AUTO DIRT FARM STOPPED: " .. tostring(self.activity))
    self:_emit()
    return true
end

function AutoDirtFarm:pause()
    if not self.running or self.paused then return false end
    self.paused = true
    self.adapter:releaseInput()
    self:_set("PAUSED", "Paused by user")
    self:_log("PAUSE", "AUTO DIRT FARM PAUSED")
    return true
end

function AutoDirtFarm:resume()
    if not self.running or not self.paused then return false end
    local ok, err = self.adapter:isCharacterReady()
    if not ok then return false, err end
    self.paused = false
    self._lastProgressAt = os.clock()
    self:_set("INITIALIZING", "Resuming...")
    self:_log("RESUME", "AUTO DIRT FARM RESUMED")
    return true
end

function AutoDirtFarm:resetStats()
    self.stats.dug, self.stats.filled, self.stats.swept = 0, 0, 0
    self.lastError = "None"
    self.floor = 0
    if self.running then self.startedAt = os.clock() else self.startedAt = 0 end
    self.stoppedDurationSec = 0
    self:_emit()
end

function AutoDirtFarm:getRuntimeSec()
    if self.running and self.startedAt > 0 then
        return math.max(0, os.clock() - self.startedAt)
    end
    return self.stoppedDurationSec or 0
end

function AutoDirtFarm:getLiveSnapshot()
    local a = self.adapter
    local status = "OFF"
    if self.running then status = self.paused and "PAUSED" or "ON" end
    local id = self:_blockId()
    local cnt = id > 0 and a:getInventoryCount(id) or 0
    local P = self.plan
    local fx, fy = a:getFeetTile()
    return {
        dirtStatus = status,
        state = self.state,
        activity = self.activity,
        floorText = string.format("%d / %d", self.floor, self.totalFloors),
        planText = P and string.format("x %d-%d | y %d..%d", P.x0, P.x1, P.topY, P.ys[P.N]) or "-",
        blockText = id > 0 and string.format("%s (#%d) x%d", a:getItemName(id), id, cnt) or "belum diketahui",
        posText = (fx and fy) and string.format("%d, %d", fx, fy) or "-, -",
        dug = self.stats.dug,
        filled = self.stats.filled,
        swept = self.stats.swept,
        runtimeSec = self:getRuntimeSec(),
        lastError = self.lastError,
    }
end

function AutoDirtFarm:cleanup()
    self:stop("Module cleanup")
end

return AutoDirtFarm
end

__MODULES["GUI"] = function()
-- GUI.luau
-- Triple-Tab RajaSHub (Auto Fishing + Auto BuyShop + Auto Rotasi) GUI
-- ("AUTO FISHING" | "AUTO BUYSHOP" | "AUTO ROTASI")
-- Glass Dark styling, single header navigation, responsive scroll pages, and full cleanup.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local GUI = {}
GUI.__index = GUI

local THEME = {
    BgBase = Color3.fromRGB(8, 12, 22),
    BgHeader = Color3.fromRGB(13, 21, 38),
    BgCard = Color3.fromRGB(17, 27, 45),
    BgControl = Color3.fromRGB(10, 18, 32),
    BgHover = Color3.fromRGB(27, 41, 66),
    Border = Color3.fromRGB(65, 105, 151),
    Accent = Color3.fromRGB(57, 210, 255),
    AccentDim = Color3.fromRGB(19, 91, 128),
    Success = Color3.fromRGB(48, 220, 158),
    Warning = Color3.fromRGB(255, 190, 74),
    Danger = Color3.fromRGB(255, 91, 112),
    Text = Color3.fromRGB(240, 245, 255),
    TextSub = Color3.fromRGB(157, 174, 200),
    TextMuted = Color3.fromRGB(106, 124, 154),
}

local LOG_COLORS = {
    ERROR = THEME.Danger,
    FAIL = THEME.Danger,
    FAILED = THEME.Danger,
    WARN = THEME.Warning,
    SKIPPED = THEME.Warning,
    RETRY = THEME.Warning,
    BAIT = THEME.Warning,
    SUCCESS = THEME.Success,
    BITE = Color3.fromRGB(56, 232, 180),
    CAST = THEME.Accent,
    HOOK = Color3.fromRGB(125, 211, 252),
    REEL = Color3.fromRGB(167, 139, 250),
    RECONNECT = THEME.Warning,
    STATE = THEME.Accent,
    CONFIG = Color3.fromRGB(147, 197, 253),
    INIT = THEME.Success,
    STOP = THEME.Warning,
    PAUSE = THEME.Warning,
    RESUME = THEME.Success,
    RESET = THEME.TextSub,
    INFO = THEME.TextSub,
}

local function getGuiParent()
    if type(gethui) == "function" then
        local ok, root = pcall(gethui)
        if ok and root then
            return root
        end
    end
    local lp = Players.LocalPlayer
    return lp and (lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 10))
end

local function mk(className, props, parent)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        inst[k] = v
    end
    if parent then
        inst.Parent = parent
    end
    return inst
end

local function addCorner(inst, radius)
    return mk("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, inst)
end

local function addStroke(inst, color, thickness, transparency)
    return mk("UIStroke", {
        Color = color or THEME.Border,
        Thickness = thickness or 1,
        Transparency = transparency or 0.65,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, inst)
end

local function addGradient(inst, c0, c1, rotation)
    return mk("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, c0),
            ColorSequenceKeypoint.new(1, c1),
        }),
        Rotation = rotation or 90,
    }, inst)
end

local function formatDuration(totalSec)
    local s = math.max(0, math.floor(totalSec or 0))
    local h = math.floor(s / 3600)
    local m = math.floor((s % 3600) / 60)
    local sec = s % 60
    return string.format("%02d:%02d:%02d", h, m, sec)
end

local function formatComma(n)
    local num = math.floor(tonumber(n) or 0)
    local str = tostring(num)
    while true do
        local updated, k = string.gsub(str, "^(-?%d+)(%d%d%d)", "%1,%2")
        str = updated
        if k == 0 then
            break
        end
    end
    return str
end

function GUI.new(deps)
    local self = setmetatable({}, GUI)
    self.fishing = deps.fishing
    self.autoBait = deps.autoBait
    self.adapter = deps.adapter
    self.buyShop = deps.buyShop
    self.shopScanner = deps.shopScanner
    self.shopAdapter = deps.shopAdapter
    self.purchaseLogger = deps.purchaseLogger
    self.rotation = deps.rotation
    self.rotConfig = deps.rotConfig
    self.rotMonitor = deps.rotMonitor
    self.rotationLogger = deps.rotationLogger
    self.autoPNB = deps.autoPNB
    self.gridConfig = deps.gridConfig
    self.autoMagnet = deps.autoMagnet
    self.pnbLogger = deps.pnbLogger
    self.autoDirt = deps.autoDirt
    self.dirtLogger = deps.dirtLogger
    self.config = deps.config
    self.account = deps.account
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler
    self.onClose = deps.onClose

    self.activeTab = "AUTO FISHING"
    self._pnbGridSubTab = "PUT"
    self._pnbGridCells = {}
    self._pnbPreviewActive = false
    self._pnbBuiltDims = ""
    self.screenGui = nil
    self.mainFrame = nil
    self.minimized = false
    self.connections = {}
    self.refreshCallbacks = {}
    self.monitorLabels = {}
    self.shopMonitorLabels = {}
    self.rotMonitorLabels = {}
    self.pnbMonitorLabels = {}
    self.dirtMonitorLabels = {}
    self.dirtLogRows = {}
    self.logRows = {}
    self.shopLogRows = {}
    self.rotLogRows = {}
    self.pnbLogRows = {}
    self._shopRowEntries = {}
    self._unsubs = {}
    self._alive = true
    return self
end

function GUI:_trackConn(conn)
    if conn then
        table.insert(self.connections, conn)
    end
    return conn
end

function GUI:mount()
    local parent = getGuiParent()
    if not parent then
        return false, "No GUI parent available"
    end

    local old = parent:FindFirstChild("RajaSHubGui")
    if old then
        pcall(function() old:Destroy() end)
    end

    local gui = mk("ScreenGui", {
        Name = "RajaSHubGui",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 120,
    }, parent)
    self.screenGui = gui

    local opacity = tonumber(self.config:get("guiOpacity")) or 0.92
    local bgTrans = math.clamp(1 - opacity * 0.88, 0.04, 0.50)

    -- ===== Ukuran landscape (responsif) =====
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local WIN_W = math.floor(math.clamp(vp.X - 24, 560, 780))
    local WIN_H = math.floor(math.clamp(vp.Y - 24, 300, 430))
    self._winW = WIN_W
    self._winH = WIN_H
    local SIDE_W = (WIN_W < 680) and 124 or 164
    local HEAD_H = 46
    local PAGE_POS = UDim2.fromOffset(SIDE_W + 16, HEAD_H + 8)
    local PAGE_SIZE = UDim2.new(1, -(SIDE_W + 24), 1, -(HEAD_H + 14))

    local posX = tonumber(self.config:get("guiPosX")) or -1
    local posY = tonumber(self.config:get("guiPosY")) or -1
    local startPos = (posX >= 0 and posY >= 0)
        and UDim2.fromOffset(posX, posY)
        or UDim2.new(0.5, -math.floor(WIN_W / 2), 0.5, -math.floor(WIN_H / 2))

    local main = mk("Frame", {
        Name = "MainWindow",
        Size = UDim2.fromOffset(WIN_W, WIN_H),
        Position = startPos,
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = bgTrans,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, gui)
    addCorner(main, 14)
    addStroke(main, THEME.Accent, 1.4, 0.55)
    addGradient(main, Color3.fromRGB(12, 19, 34), Color3.fromRGB(5, 8, 16), 120)
    self.mainFrame = main

    -- ===== Header (drag area) =====
    local header = mk("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, HEAD_H),
        BackgroundColor3 = THEME.BgHeader,
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
    }, main)
    addCorner(header, 14)
    addGradient(header, Color3.fromRGB(22, 36, 64), Color3.fromRGB(10, 16, 30), 0)

    mk("Frame", {
        Name = "AccentLine",
        Size = UDim2.new(1, -24, 0, 2),
        Position = UDim2.fromOffset(12, HEAD_H - 2),
        BackgroundColor3 = THEME.Accent,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
    }, header)

    mk("TextLabel", {
        Size = UDim2.fromOffset(220, 18),
        Position = UDim2.fromOffset(14, 6),
        BackgroundTransparency = 1,
        Text = "⚡ RajaSHub  |  GROWBLOX",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBlack,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    mk("TextLabel", {
        Size = UDim2.fromOffset(220, 12),
        Position = UDim2.fromOffset(14, 25),
        BackgroundTransparency = 1,
        Text = "SMART AUTOMATION  •  CONTROL CENTER",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    local closeBtn = mk("TextButton", {
        Size = UDim2.fromOffset(30, 26),
        Position = UDim2.new(1, -40, 0.5, -14),
        BackgroundColor3 = Color3.fromRGB(78, 24, 34),
        Text = "X",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = true,
    }, header)
    addCorner(closeBtn, 8)
    addStroke(closeBtn, THEME.Danger, 1, 0.45)

    local minBtn = mk("TextButton", {
        Size = UDim2.fromOffset(30, 26),
        Position = UDim2.new(1, -74, 0.5, -14),
        BackgroundColor3 = THEME.BgControl,
        Text = "–",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        AutoButtonColor = true,
    }, header)
    addCorner(minBtn, 8)
    addStroke(minBtn, THEME.Border, 1, 0.55)

    -- Badge state (dipakai refreshMonitor lewat self.stateBadge)
    local stateBadge = mk("TextLabel", {
        Size = UDim2.fromOffset(WIN_W < 680 and 150 or 210, 24),
        Position = UDim2.new(1, -(84 + (WIN_W < 680 and 150 or 210)), 0.5, -13),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.2,
        Text = "●  STATE: IDLE",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, header)
    addCorner(stateBadge, 12)
    addStroke(stateBadge, THEME.Accent, 1, 0.6)
    self.stateBadge = stateBadge

    -- ===== Sidebar kiri =====
    local sidebar = mk("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, SIDE_W, 1, -(HEAD_H + 14)),
        Position = UDim2.fromOffset(8, HEAD_H + 8),
        BackgroundColor3 = THEME.BgCard,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
    }, main)
    addCorner(sidebar, 12)
    addStroke(sidebar, THEME.Border, 1.1, 0.6)
    addGradient(sidebar, Color3.fromRGB(20, 32, 56), Color3.fromRGB(10, 16, 30), 90)

    local tabList = mk("ScrollingFrame", {
        Name = "TabList",
        Size = UDim2.new(1, -12, 1, -64),
        Position = UDim2.fromOffset(6, 8),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sidebar)
    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, tabList)

    local footer = mk("Frame", {
        Size = UDim2.new(1, -12, 0, 48),
        Position = UDim2.new(0, 6, 1, -54),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
    }, sidebar)
    addCorner(footer, 9)
    local userLbl = mk("TextLabel", {
        Size = UDim2.new(1, -12, 0, 18),
        Position = UDim2.fromOffset(8, 7),
        BackgroundTransparency = 1,
        Text = "👤 " .. self.account:getUsername(),
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, footer)
    mk("TextLabel", {
        Size = UDim2.new(1, -12, 0, 14),
        Position = UDim2.fromOffset(8, 26),
        BackgroundTransparency = 1,
        Text = "v2.7.0  •  Growblox Edition",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.Gotham,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, footer)
    table.insert(self.refreshCallbacks, function()
        userLbl.Text = "👤 " .. self.account:getUsername()
    end)

    -- ===== Halaman konten kanan =====
    local function createPage(name)
        local page = mk("ScrollingFrame", {
            Name = name,
            Size = PAGE_SIZE,
            Position = PAGE_POS,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 4,
            ScrollBarImageColor3 = THEME.Accent,
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
        }, main)
        mk("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 8),
        }, page)
        mk("UIPadding", {
            PaddingLeft = UDim.new(0, 4),
            PaddingRight = UDim.new(0, 10),
            PaddingTop = UDim.new(0, 2),
            PaddingBottom = UDim.new(0, 10),
        }, page)
        return page
    end

    local pageFishing = createPage("AutoFishingPage")
    local pageBuyShop = createPage("AutoBuyShopPage")
    local pageRotation = createPage("AutoRotationPage")
    local pagePNB = createPage("AutoPNBPage")
    local pageDirt = createPage("AutoDirtFarmPage")
    self.page = pageFishing
    self.pageBuyShop = pageBuyShop
    self.pageRotation = pageRotation
    self.pagePNB = pagePNB
    self.pageDirt = pageDirt

    local TABS = {
        { id = "AUTO FISHING", label = "Auto Fishing", sub = "Pancing otomatis", icon = "🎣", page = pageFishing },
        { id = "AUTO BUYSHOP", label = "Auto BuyShop", sub = "Beli item shop", icon = "🛒", page = pageBuyShop },
        { id = "AUTO ROTASI",  label = "Auto Rotasi",  sub = "Harvest • PNB • Plant", icon = "🔄", page = pageRotation },
        { id = "AUTO PNB",     label = "Auto PNB",     sub = "Grid farm + magnet", icon = "⛏️", page = pagePNB },
        { id = "AUTO DIRTFARM", label = "Auto DirtFarm", sub = "Gali & tambal dirt", icon = "🌍", page = pageDirt },
    }

    self._tabDots = {}
    local tabWidgets = {}

    for i, def in ipairs(TABS) do
        local btn = mk("TextButton", {
            Name = "Tab_" .. def.id,
            LayoutOrder = i,
            Size = UDim2.new(1, 0, 0, 46),
            BackgroundColor3 = THEME.AccentDim,
            BackgroundTransparency = 1,
            Text = "",
            AutoButtonColor = false,
        }, tabList)
        addCorner(btn, 10)
        local stroke = addStroke(btn, THEME.Accent, 1.1, 1)

        local bar = mk("Frame", {
            Size = UDim2.fromOffset(3, 22),
            Position = UDim2.new(0, 0, 0.5, -11),
            BackgroundColor3 = THEME.Accent,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
        }, btn)
        addCorner(bar, 2)

        local iconBox = mk("TextLabel", {
            Size = UDim2.fromOffset(32, 32),
            Position = UDim2.fromOffset(8, 7),
            BackgroundColor3 = THEME.BgBase,
            BackgroundTransparency = 0.2,
            Text = def.icon,
            TextSize = 15,
            Font = Enum.Font.GothamBold,
            TextColor3 = THEME.Text,
        }, btn)
        addCorner(iconBox, 9)

        local title = mk("TextLabel", {
            Size = UDim2.new(1, -66, 0, 16),
            Position = UDim2.fromOffset(46, 7),
            BackgroundTransparency = 1,
            Text = def.label,
            TextColor3 = THEME.TextSub,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, btn)

        local sub = mk("TextLabel", {
            Size = UDim2.new(1, -66, 0, 12),
            Position = UDim2.fromOffset(46, 24),
            BackgroundTransparency = 1,
            Text = def.sub,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, btn)

        local dot = mk("Frame", {
            Size = UDim2.fromOffset(8, 8),
            Position = UDim2.new(1, -16, 0.5, -4),
            BackgroundColor3 = THEME.TextMuted,
            BackgroundTransparency = 0.5,
            BorderSizePixel = 0,
        }, btn)
        addCorner(dot, 4)
        self._tabDots[def.id] = dot

        tabWidgets[def.id] = { btn = btn, stroke = stroke, bar = bar, title = title, def = def }
    end

    local tweenFast = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local function styleTab(id, active)
        local w = tabWidgets[id]
        TweenService:Create(w.btn, tweenFast, { BackgroundTransparency = active and 0.15 or 1 }):Play()
        TweenService:Create(w.stroke, tweenFast, { Transparency = active and 0.35 or 1 }):Play()
        TweenService:Create(w.bar, tweenFast, { BackgroundTransparency = active and 0 or 1 }):Play()
        TweenService:Create(w.title, tweenFast, { TextColor3 = active and THEME.Text or THEME.TextSub }):Play()
    end

    local function applyTab(tabName)
        local changed = (self.activeTab ~= tabName)
        self.activeTab = tabName
        for id, w in pairs(tabWidgets) do
            local isActive = (id == tabName)
            styleTab(id, isActive)
            local page = w.def.page
            if self.minimized then
                page.Visible = false
            elseif isActive then
                if changed or not page.Visible then
                    page.Position = PAGE_POS + UDim2.fromOffset(20, 0)
                    page.Visible = true
                    TweenService:Create(page, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                        Position = PAGE_POS,
                    }):Play()
                end
            else
                page.Visible = false
            end
        end
        if tabName == "AUTO PNB" and type(self._refreshPnbGridUI) == "function" then
            pcall(self._refreshPnbGridUI)
        end
        pcall(self.refreshMonitor, self)
    end
    self.switchTab = applyTab

    for id, w in pairs(tabWidgets) do
        self:_trackConn(w.btn.MouseButton1Click:Connect(function()
            applyTab(id)
        end))
        self:_trackConn(w.btn.MouseEnter:Connect(function()
            if self.activeTab ~= id then
                TweenService:Create(w.btn, tweenFast, { BackgroundTransparency = 0.7 }):Play()
            end
        end))
        self:_trackConn(w.btn.MouseLeave:Connect(function()
            if self.activeTab ~= id then
                TweenService:Create(w.btn, tweenFast, { BackgroundTransparency = 1 }):Play()
            end
        end))
    end

    self:_enableDrag(header, main)

    -- ===== Minimize / Close =====
    self.minimized = self.config:get("guiMinimized") == true
    local function applyMinimized()
        sidebar.Visible = not self.minimized
        if self._resizeHandle then
            self._resizeHandle.Visible = not self.minimized
        end
        if self.minimized then
            for _, w in pairs(tabWidgets) do w.def.page.Visible = false end
            main.Size = UDim2.fromOffset(self._winW, HEAD_H)
        else
            main.Size = UDim2.fromOffset(self._winW, self._winH)
            applyTab(self.activeTab)
        end
        minBtn.Text = self.minimized and "+" or "–"
    end

    -- ===== Resize handle (pojok kanan bawah) =====
    local MIN_W, MIN_H = 560, 280

    local resizeHandle = mk("TextButton", {
        Name = "ResizeHandle",
        Size = UDim2.fromOffset(26, 26),
        Position = UDim2.new(1, -28, 1, -28),
        BackgroundColor3 = THEME.AccentDim,
        BackgroundTransparency = 0.55,
        Text = "◢",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        AutoButtonColor = false,
        ZIndex = 50,
    }, main)
    addCorner(resizeHandle, 8)
    addStroke(resizeHandle, THEME.Accent, 1, 0.5)
    self._resizeHandle = resizeHandle

    local resizing = false
    local rStartMouse, rStartW, rStartH

    local function setHandleActive(active)
        TweenService:Create(resizeHandle, TweenInfo.new(0.15), {
            BackgroundTransparency = active and 0.1 or 0.55,
        }):Play()
    end

    self:_trackConn(resizeHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            resizing = true
            rStartMouse = input.Position
            rStartW, rStartH = self._winW, self._winH
            setHandleActive(true)
        end
    end))

    self:_trackConn(resizeHandle.MouseEnter:Connect(function()
        if not resizing then setHandleActive(true) end
    end))
    self:_trackConn(resizeHandle.MouseLeave:Connect(function()
        if not resizing then setHandleActive(false) end
    end))

    self:_trackConn(UserInputService.InputChanged:Connect(function(input)
        if not resizing or self.minimized then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement
            and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        local cur = workspace.CurrentCamera
        local view = cur and cur.ViewportSize or Vector2.new(1280, 720)
        local abs = main.AbsolutePosition
        local maxW = math.max(MIN_W, view.X - abs.X - 4)
        local maxH = math.max(MIN_H, view.Y - abs.Y - 4)

        local dx = input.Position.X - rStartMouse.X
        local dy = input.Position.Y - rStartMouse.Y
        self._winW = math.floor(math.clamp(rStartW + dx, MIN_W, maxW))
        self._winH = math.floor(math.clamp(rStartH + dy, MIN_H, maxH))
        main.Size = UDim2.fromOffset(self._winW, self._winH)
    end))

    self:_trackConn(UserInputService.InputEnded:Connect(function(input)
        if resizing and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            resizing = false
            setHandleActive(false)
        end
    end))

    applyMinimized()
    if self.minimized then
        for id in pairs(tabWidgets) do styleTab(id, id == self.activeTab) end
    else
        -- pastikan tab awal aktif tampil
        self.activeTab = nil
        applyTab("AUTO FISHING")
    end

    self:_trackConn(minBtn.MouseButton1Click:Connect(function()
        self.minimized = not self.minimized
        self.config:set("guiMinimized", self.minimized)
        applyMinimized()
    end))

    self:_trackConn(closeBtn.MouseButton1Click:Connect(function()
        if type(self.onClose) == "function" then
            self.onClose()
        else
            self:destroy()
        end
    end))

    local function safeBuild(methodName, page, order)
        local fn = self[methodName]
        if type(fn) ~= "function" then return end
        local ok, err = pcall(fn, self, page, order)
        if not ok then
            if self.errorHandler then
                self.errorHandler:report(self.errorHandler.CODES.RUNTIME_ERROR,
                    methodName .. " failed: " .. tostring(err), { critical = false })
            elseif self.logger then
                self.logger:log("ERROR", methodName .. " failed: " .. tostring(err))
            end
        end
    end

    -- Build Auto Fishing sections (A-G)
    safeBuild("_buildSectionA_MainControl", pageFishing, 1)
    safeBuild("_buildSectionB_Automation", pageFishing, 2)
    safeBuild("_buildSectionC_Configuration", pageFishing, 3)
    safeBuild("_buildSectionG_BaitSelection", pageFishing, 4)
    safeBuild("_buildSectionD_AccountConfig", pageFishing, 5)
    safeBuild("_buildSectionE_LiveMonitor", pageFishing, 6)
    safeBuild("_buildSectionF_ActivityLog", pageFishing, 7)

    -- Build Auto BuyShop sections (A-E)
    safeBuild("_buildShopSectionA_MainControl", pageBuyShop, 1)
    safeBuild("_buildShopSectionB_ItemList", pageBuyShop, 2)
    safeBuild("_buildShopSectionC_Settings", pageBuyShop, 3)
    safeBuild("_buildShopSectionD_Monitor", pageBuyShop, 4)
    safeBuild("_buildShopSectionE_PurchaseLog", pageBuyShop, 5)

    -- Build Auto Rotasi sections (A-H)
    safeBuild("_buildRotSectionA_MainControl", pageRotation, 1)
    safeBuild("_buildRotSectionB_WorldSettings", pageRotation, 2)
    safeBuild("_buildRotSectionC_HarvestSettings", pageRotation, 3)
    safeBuild("_buildRotSectionD_PnbSettings", pageRotation, 4)
    safeBuild("_buildRotSectionE_PlantSettings", pageRotation, 5)
    safeBuild("_buildRotSectionF_CollectAndMovement", pageRotation, 6)
    safeBuild("_buildRotSectionG_LiveMonitor", pageRotation, 7)
    safeBuild("_buildRotSectionH_ActivityLog", pageRotation, 8)

    -- Build Auto PNB sections
    safeBuild("_buildPnbSectionA_MainControl", pagePNB, 1)
    safeBuild("_buildPnbSectionB_GridControlPanel", pagePNB, 2)
    safeBuild("_buildPnbSectionC_MagnetSettings", pagePNB, 3)
    safeBuild("_buildPnbSectionD_LiveMonitor", pagePNB, 4)
    safeBuild("_buildPnbSectionE_ActivityLog", pagePNB, 5)

    -- Build Auto DirtFarm sections
    safeBuild("_buildDirtSectionA_MainControl", pageDirt, 1)
    safeBuild("_buildDirtSectionB_Settings", pageDirt, 2)
    safeBuild("_buildDirtSectionC_LiveMonitor", pageDirt, 3)
    safeBuild("_buildDirtSectionD_ActivityLog", pageDirt, 4)

    -- Subscriptions
    self.config:subscribe(function()
        if not self._alive then return end
        self:refreshAllControls()
    end)

    table.insert(self._unsubs, self.adapter:on("InventoryChanged", function()
        if not self._alive then return end
        self:refreshAllControls()
        self:refreshMonitor()
    end))

    table.insert(self._unsubs, self.logger:subscribe(function(kind, entry)
        if not self._alive then return end
        if kind == "clear" then
            self:_clearLogUI()
        elseif kind == "add" and entry then
            self:_appendLogRow(entry)
        end
    end))

    if self.purchaseLogger then
        table.insert(self._unsubs, self.purchaseLogger:subscribe(function(kind, entry)
            if not self._alive then return end
            if kind == "clear" then
                self:_clearShopLogUI()
            elseif kind == "add" and entry then
                self:_appendShopLogRow(entry)
            end
        end))
        for _, entry in ipairs(self.purchaseLogger:getEntries()) do
            self:_appendShopLogRow(entry)
        end
    end

    if self.rotationLogger then
        table.insert(self._unsubs, self.rotationLogger:subscribe(function(kind, entry)
            if not self._alive then return end
            if kind == "clear" then
                self:_clearRotLogUI()
            elseif kind == "add" and entry then
                self:_appendRotLogRow(entry)
            end
        end))
        for _, entry in ipairs(self.rotationLogger:getEntries()) do
            self:_appendRotLogRow(entry)
        end
    end

    if self.pnbLogger then
        table.insert(self._unsubs, self.pnbLogger:subscribe(function(kind, entry)
            if not self._alive then return end
            if kind == "clear" then
                self:_clearPnbLogUI()
            elseif kind == "add" and entry then
                self:_appendPnbLogRow(entry)
            end
        end))
        for _, entry in ipairs(self.pnbLogger:getEntries()) do
            self:_appendPnbLogRow(entry)
        end
    end

    if self.dirtLogger then
        table.insert(self._unsubs, self.dirtLogger:subscribe(function(kind, entry)
            if not self._alive then return end
            if kind == "clear" then
                self:_clearDirtLogUI()
            elseif kind == "add" and entry then
                self:_appendDirtLogRow(entry)
            end
        end))
        for _, entry in ipairs(self.dirtLogger:getEntries()) do
            self:_appendDirtLogRow(entry)
        end
    end

    if self.shopScanner then
        table.insert(self._unsubs, self.shopScanner:subscribe(function()
            if not self._alive then return end
            self:_syncShopListUI()
        end))
    end

    for _, entry in ipairs(self.logger:getEntries()) do
        self:_appendLogRow(entry)
    end

    self:refreshAllControls()
    self:refreshMonitor()

    task.spawn(function()
        while self._alive do
            self:refreshMonitor()
            pcall(self._refreshTabDots, self)
            task.wait(0.25)
        end
    end)

    return true
end

function GUI:_enableDrag(handle, target)
    local dragging = false
    local dragStart, startPos

    self:_trackConn(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
        end
    end))

    self:_trackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            local newX = math.max(0, startPos.X.Offset + delta.X)
            local newY = math.max(0, startPos.Y.Offset + delta.Y)
            if startPos.X.Scale ~= 0 or startPos.Y.Scale ~= 0 then
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            else
                target.Position = UDim2.fromOffset(newX, newY)
            end
        end
    end))

    self:_trackConn(UserInputService.InputEnded:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            local abs = target.AbsolutePosition
            self.config:set("guiPosX", math.floor(abs.X))
            self.config:set("guiPosY", math.floor(abs.Y))
        end
    end))
end

function GUI:_createSection(parent, order, title)
    local card = mk("Frame", {
        Name = "Section_" .. order,
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgCard,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
    }, parent)
    addCorner(card, 12)
    addStroke(card, THEME.Border, 1.1, 0.55)
    addGradient(card, Color3.fromRGB(20, 32, 54), Color3.fromRGB(13, 21, 38), 115)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, card)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 10),
    }, card)

    mk("TextLabel", {
        LayoutOrder = 0,
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, card)

    return card
end

function GUI:_createButton(parent, text, color, onClick)
    local btn = mk("TextButton", {
        Size = UDim2.fromOffset(90, 28),
        BackgroundColor3 = color or THEME.BgControl,
        Text = text,
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        AutoButtonColor = true,
    }, parent)
    addCorner(btn, 6)
    addStroke(btn, THEME.Border, 1, 0.65)
    self:_trackConn(btn.MouseButton1Click:Connect(function()
        pcall(onClick)
    end))
    return btn
end

function GUI:_createToggle(parent, order, label, configKey, onChanged)
    local row = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, 6)

    mk("TextLabel", {
        Size = UDim2.new(1, -60, 1, 0),
        Position = UDim2.fromOffset(8, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local btn = mk("TextButton", {
        Size = UDim2.fromOffset(44, 20),
        Position = UDim2.new(1, -52, 0.5, -10),
        BackgroundColor3 = THEME.BgHover,
        Text = "",
        AutoButtonColor = false,
    }, row)
    addCorner(btn, 10)

    local knob = mk("Frame", {
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = THEME.Text,
        BorderSizePixel = 0,
    }, btn)
    addCorner(knob, 7)

    local function sync()
        local val = self.config:get(configKey) == true
        btn.BackgroundColor3 = val and THEME.Accent or Color3.fromRGB(52, 60, 76)
        knob.Position = val and UDim2.fromOffset(27, 3) or UDim2.fromOffset(3, 3)
    end
    table.insert(self.refreshCallbacks, sync)

    self:_trackConn(btn.MouseButton1Click:Connect(function()
        local nextVal = not (self.config:get(configKey) == true)
        self.config:set(configKey, nextVal)
        if type(onChanged) == "function" then
            onChanged(nextVal)
        end
        sync()
    end))

    sync()
    return row
end

function GUI:_createNumberInput(parent, order, label, configKey, isInt, onChanged)
    local row = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, 6)

    mk("TextLabel", {
        Size = UDim2.new(1, -100, 1, 0),
        Position = UDim2.fromOffset(8, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local box = mk("TextBox", {
        Size = UDim2.fromOffset(82, 22),
        Position = UDim2.new(1, -88, 0.5, -11),
        BackgroundColor3 = THEME.BgBase,
        Text = tostring(self.config:get(configKey)),
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        ClearTextOnFocus = false,
    }, row)
    addCorner(box, 5)
    addStroke(box, THEME.Border, 1, 0.65)

    local function sync()
        if not box:IsFocused() then
            box.Text = tostring(self.config:get(configKey))
        end
    end
    table.insert(self.refreshCallbacks, sync)

    self:_trackConn(box.FocusLost:Connect(function()
        local n = tonumber(box.Text)
        if n then
            if isInt then n = math.floor(n) end
            self.config:set(configKey, n)
            if type(onChanged) == "function" then
                onChanged(self.config:get(configKey))
            end
        end
        box.Text = tostring(self.config:get(configKey))
    end))

    return row
end

function GUI:_createTextInput(parent, order, label, configKey, placeholder, onChanged)
    local row = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, 6)

    mk("TextLabel", {
        Size = UDim2.new(1, -160, 1, 0),
        Position = UDim2.fromOffset(8, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local box = mk("TextBox", {
        Size = UDim2.fromOffset(146, 22),
        Position = UDim2.new(1, -152, 0.5, -11),
        BackgroundColor3 = THEME.BgBase,
        Text = tostring(self.config:get(configKey) or ""),
        PlaceholderText = placeholder or "",
        PlaceholderColor3 = THEME.TextMuted,
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        ClearTextOnFocus = false,
    }, row)
    addCorner(box, 5)
    addStroke(box, THEME.Border, 1, 0.65)

    local function sync()
        if not box:IsFocused() then
            box.Text = tostring(self.config:get(configKey) or "")
        end
    end
    table.insert(self.refreshCallbacks, sync)

    self:_trackConn(box.FocusLost:Connect(function()
        self.config:set(configKey, tostring(box.Text or ""))
        box.Text = tostring(self.config:get(configKey) or "")
        if type(onChanged) == "function" then
            onChanged(box.Text)
        end
    end))

    return row
end

function GUI:_createDropdown(parent, order, label, getOptionsFn, configKey, onPicked)
    local container = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(container, 6)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
    }, container)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, container)

    local header = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, container)

    mk("TextLabel", {
        Size = UDim2.new(0.45, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    local selBtn = mk("TextButton", {
        Size = UDim2.new(0.55, 0, 1, 0),
        Position = UDim2.new(0.45, 0, 0, 0),
        BackgroundColor3 = THEME.BgBase,
        Text = "Select...",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, header)
    addCorner(selBtn, 5)
    addStroke(selBtn, THEME.Border, 1, 0.65)

    local optionsFrame = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = false,
    }, container)
    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
    }, optionsFrame)

    local function syncLabel()
        local cur = self.config:get(configKey)
        local opts = getOptionsFn()
        for _, opt in ipairs(opts) do
            if opt.value == cur then
                selBtn.Text = opt.label .. " v"
                return
            end
        end
        selBtn.Text = tostring(cur) .. " v"
    end
    table.insert(self.refreshCallbacks, syncLabel)

    local function rebuildOptions()
        for _, child in ipairs(optionsFrame:GetChildren()) do
            if child:IsA("TextButton") then
                child:Destroy()
            end
        end
        for idx, opt in ipairs(getOptionsFn()) do
            local optBtn = mk("TextButton", {
                LayoutOrder = idx,
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundColor3 = (opt.value == self.config:get(configKey)) and THEME.AccentDim or THEME.BgBase,
                Text = opt.label,
                TextColor3 = THEME.Text,
                Font = Enum.Font.Gotham,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, optionsFrame)
            addCorner(optBtn, 4)
            mk("UIPadding", { PaddingLeft = UDim.new(0, 8) }, optBtn)
            optBtn.MouseButton1Click:Connect(function()
                self.config:set(configKey, opt.value)
                optionsFrame.Visible = false
                syncLabel()
                if type(onPicked) == "function" then
                    onPicked(opt.value)
                end
            end)
        end
    end

    self:_trackConn(selBtn.MouseButton1Click:Connect(function()
        if not optionsFrame.Visible then
            rebuildOptions()
        end
        optionsFrame.Visible = not optionsFrame.Visible
    end))

    syncLabel()
    return container
end

-- ============================================================
-- TAB 1: AUTO FISHING SECTIONS (A - G)
-- ============================================================

function GUI:_buildSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - MAIN CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "Auto Fishing: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.fishing.running
        masterLabel.Text = isOn and (self.fishing.paused and "Auto Fishing: PAUSED" or "Auto Fishing: ON") or "Auto Fishing: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and THEME.Success or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    self.fishing:subscribeMonitor(syncMaster)

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if self.fishing.running then
            self.fishing:stop("Stopped via ON/OFF toggle")
        else
            self.fishing:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START FISHING", Color3.fromRGB(24, 108, 76), function()
        self.fishing:start()
    end)
    self:_createButton(btnGrid, "STOP FISHING", Color3.fromRGB(132, 38, 44), function()
        self.fishing:stop("Stopped via STOP button")
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(138, 96, 24), function()
        self.fishing:pause()
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(36, 86, 150), function()
        self.fishing:resume()
    end)
    self:_createButton(btnGrid, "RESET SESSION", THEME.BgControl, function()
        self.fishing:resetSession()
    end)

    syncMaster()
end

function GUI:_buildSectionB_Automation(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - AUTOMATION SETTINGS")

    local depLabel = mk("TextLabel", {
        LayoutOrder = 10,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.35,
        Text = "Dependencies: OK",
        TextColor3 = THEME.Success,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(depLabel, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, depLabel)

    local function updateDeps()
        local warnings = self.fishing:validateDependencies()
        if #warnings == 0 then
            depLabel.Text = "Dependencies: All active modules satisfied."
            depLabel.TextColor3 = THEME.Success
        else
            depLabel.Text = "Dependency Notice:\n- " .. table.concat(warnings, "\n- ")
            depLabel.TextColor3 = THEME.Warning
        end
    end
    table.insert(self.refreshCallbacks, updateDeps)

    self:_createToggle(sec, 1, "Auto Cast", "autoCast", updateDeps)
    self:_createToggle(sec, 2, "Auto Hook (FishState Bite Event)", "autoHook", updateDeps)
    self:_createToggle(sec, 3, "Auto Reel", "autoReel", updateDeps)
    self:_createToggle(sec, 4, "Auto Bait", "autoBait", updateDeps)
    self:_createToggle(sec, 5, "Auto Reconnect (World Session)", "autoReconnect", updateDeps)

    updateDeps()
end

function GUI:_buildSectionC_Configuration(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - FISHING CONFIGURATION")

    self:_createDropdown(sec, 1, "Fishing Rod Selection", function()
        local opts = { { value = 0, label = "Auto / Currently Equipped" } }
        for _, r in ipairs(self.adapter:getAllRods()) do
            local tag = r.equipped and " [Equipped]" or (r.owned and " [Owned]" or " [Not Owned]")
            table.insert(opts, { value = r.id, label = string.format("%s (#%d)%s", r.name, r.id, tag) })
        end
        return opts
    end, "selectedRodId")

    self:_createToggle(sec, 2, "Auto Equip Selected Rod", "autoEquipRod")

    self:_createDropdown(sec, 3, "Target Water Mode", function()
        return {
            { value = "AutoNearest", label = "Auto Nearest Water (Reach 1)" },
            { value = "ManualOffset", label = "Manual Tile Offset (-1..1)" },
        }
    end, "targetMode")

    self:_createNumberInput(sec, 5, "Manual Offset X (-1..1)", "targetOffsetX", true)
    self:_createNumberInput(sec, 6, "Manual Offset Y (-1..1)", "targetOffsetY", true)
    self:_createNumberInput(sec, 7, "Casting Delay (sec, 0.2-10)", "castingDelaySec", false)
    self:_createNumberInput(sec, 8, "Bite Timeout (sec, 6-45)", "biteTimeoutSec", false)

    local biteApiRow = mk("TextLabel", {
        LayoutOrder = 9,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.35,
        Text = "  Bite Detection Mode: Event-Driven (world.on FishState / FishCast)",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(biteApiRow, 6)

    self:_createNumberInput(sec, 10, "Reel Delay (ms, 0-1000)", "reelDelayMs", true)
    self:_createToggle(sec, 11, "Auto Secret Fish Fight Assist", "autoSecretFight")
    self:_createNumberInput(sec, 12, "Reset Cycle Delay (sec)", "resetDelaySec", false)
    self:_createNumberInput(sec, 13, "Max Attempts (0 = Unlimited)", "maxAttempts", true)
    self:_createToggle(sec, 14, "Stop On Bait Empty", "stopOnBaitEmpty")
    self:_createToggle(sec, 15, "Stop On Critical Error", "stopOnCriticalError")
    self:_createNumberInput(sec, 16, "Reconnect Delay (sec)", "reconnectDelaySec", false)
end

function GUI:_buildSectionG_BaitSelection(parent, order)
    local sec = self:_createSection(parent, order, "SECTION G - BAIT SELECTION SYSTEM")

    local function getBaitOptions(noneLabel)
        local opts = { { value = 0, label = noneLabel } }
        for _, b in ipairs(self.adapter:getAllBaits()) do
            local envTag = b.env and (" [" .. b.env .. "]") or ""
            local cntTag = b.known and tostring(b.count) or "Unknown"
            table.insert(opts, {
                value = b.id,
                label = string.format("%s (%s)%s", b.name, cntTag, envTag),
            })
        end
        return opts
    end

    self:_createDropdown(sec, 1, "Bait Selection (Primary)", function()
        return getBaitOptions("None (Manual / Preference)")
    end, "selectedBaitId")

    local infoGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, infoGrid)

    local function mkInfoCell(idx, title)
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, infoGrid)
        addCorner(cell, 6)
        mk("TextLabel", {
            Size = UDim2.new(1, -8, 0, 14),
            Position = UDim2.fromOffset(5, 2),
            BackgroundTransparency = 1,
            Text = title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)
        local val = mk("TextLabel", {
            Size = UDim2.new(1, -8, 0, 16),
            Position = UDim2.fromOffset(5, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)
        return val
    end

    local selBaitLbl = mkInfoCell(1, "Selected Bait")
    local baitQtyLbl = mkInfoCell(2, "Bait Quantity")
    local baitStatLbl = mkInfoCell(3, "Bait Status")

    local notifLbl = mk("TextLabel", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.3,
        Text = "",
        TextColor3 = THEME.Warning,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Visible = false,
    }, sec)
    addCorner(notifLbl, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, notifLbl)

    local actionRow = mk("Frame", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
    }, sec)
    local refreshBtn = self:_createButton(actionRow, "Refresh Bait List", THEME.AccentDim, function()
        self:refreshAllControls()
        self:refreshMonitor()
        if self.logger then
            local info = self.autoBait and self.autoBait:getSelectionInfo()
            self.logger:log("BAIT", string.format("Refreshed Bait List: %s | Qty=%s | Status=%s",
                info and info.selectedName or "?",
                info and info.quantityText or "Unknown",
                info and info.statusText or "Unknown"))
        end
    end)
    refreshBtn.Size = UDim2.new(1, 0, 0, 26)

    self:_createToggle(sec, 5, "Auto Select Bait", "autoSelectBait")
    self:_createDropdown(sec, 6, "Secondary Bait", function()
        return getBaitOptions("None")
    end, "secondaryBaitId")
    self:_createToggle(sec, 7, "Automatic Bait Switching", "autoSwitchBait")
    self:_createToggle(sec, 8, "Stop When Selected Bait Unavailable", "stopWhenSelectedBaitUnavailable")

    local orderCard = mk("Frame", {
        LayoutOrder = 9,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, sec)
    addCorner(orderCard, 6)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, orderCard)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, orderCard)

    local orderTop = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
    }, orderCard)
    mk("TextLabel", {
        Size = UDim2.new(1, -170, 1, 0),
        BackgroundTransparency = 1,
        Text = "Preferred Bait Order (Priority)",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, orderTop)

    local addBtn = self:_createButton(orderTop, "+ Add Bait", THEME.AccentDim, function() end)
    addBtn.Size = UDim2.fromOffset(78, 20)
    addBtn.Position = UDim2.new(1, -162, 0, 1)

    local resetOrderBtn = self:_createButton(orderTop, "Reset Order", THEME.BgBase, function()
        self.config:set("preferredBaitOrder", nil)
    end)
    resetOrderBtn.Size = UDim2.fromOffset(78, 20)
    resetOrderBtn.Position = UDim2.new(1, -78, 0, 1)

    local addPicker = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = false,
    }, orderCard)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, addPicker)

    local orderList = mk("ScrollingFrame", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 96),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, orderCard)
    addCorner(orderList, 5)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, orderList)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, orderList)

    local function rebuildOrderList()
        for _, child in ipairs(orderList:GetChildren()) do
            if child:IsA("Frame") or child:IsA("TextLabel") then
                child:Destroy()
            end
        end
        local orderTbl = self.config:get("preferredBaitOrder") or {}
        if #orderTbl == 0 then
            mk("TextLabel", {
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                Text = "Empty preference list. Click '+ Add Bait' to add.",
                TextColor3 = THEME.TextMuted,
                Font = Enum.Font.Gotham,
                TextSize = 10,
            }, orderList)
            return
        end

        for idx, baitId in ipairs(orderTbl) do
            local row = mk("Frame", {
                LayoutOrder = idx,
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundColor3 = THEME.BgCard,
                BackgroundTransparency = 0.2,
            }, orderList)
            addCorner(row, 4)

            local okCnt, cnt = self.adapter:getInventoryCountSafe(baitId)
            local cntStr = okCnt and tostring(cnt) or "Unknown"
            mk("TextLabel", {
                Size = UDim2.new(1, -76, 1, 0),
                Position = UDim2.fromOffset(6, 0),
                BackgroundTransparency = 1,
                Text = string.format("%d. %s (#%d) [%s]", idx, self.adapter:getItemName(baitId), baitId, cntStr),
                TextColor3 = THEME.Text,
                Font = Enum.Font.Gotham,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)

            local upBtn = mk("TextButton", {
                Size = UDim2.fromOffset(20, 18),
                Position = UDim2.new(1, -68, 0.5, -9),
                BackgroundColor3 = THEME.BgControl,
                Text = "^",
                TextColor3 = THEME.TextSub,
                Font = Enum.Font.GothamBold,
                TextSize = 10,
            }, row)
            addCorner(upBtn, 4)
            upBtn.MouseButton1Click:Connect(function()
                if idx > 1 then
                    local nextOrd = table.clone(orderTbl)
                    nextOrd[idx], nextOrd[idx - 1] = nextOrd[idx - 1], nextOrd[idx]
                    self.config:set("preferredBaitOrder", nextOrd)
                end
            end)

            local dnBtn = mk("TextButton", {
                Size = UDim2.fromOffset(20, 18),
                Position = UDim2.new(1, -45, 0.5, -9),
                BackgroundColor3 = THEME.BgControl,
                Text = "v",
                TextColor3 = THEME.TextSub,
                Font = Enum.Font.GothamBold,
                TextSize = 10,
            }, row)
            addCorner(dnBtn, 4)
            dnBtn.MouseButton1Click:Connect(function()
                if idx < #orderTbl then
                    local nextOrd = table.clone(orderTbl)
                    nextOrd[idx], nextOrd[idx + 1] = nextOrd[idx + 1], nextOrd[idx]
                    self.config:set("preferredBaitOrder", nextOrd)
                end
            end)

            local rmBtn = mk("TextButton", {
                Size = UDim2.fromOffset(20, 18),
                Position = UDim2.new(1, -22, 0.5, -9),
                BackgroundColor3 = Color3.fromRGB(95, 32, 38),
                Text = "x",
                TextColor3 = THEME.Text,
                Font = Enum.Font.GothamBold,
                TextSize = 10,
            }, row)
            addCorner(rmBtn, 4)
            rmBtn.MouseButton1Click:Connect(function()
                local nextOrd = table.clone(orderTbl)
                table.remove(nextOrd, idx)
                self.config:set("preferredBaitOrder", nextOrd)
            end)
        end
    end

    self:_trackConn(addBtn.MouseButton1Click:Connect(function()
        if not addPicker.Visible then
            for _, c in ipairs(addPicker:GetChildren()) do
                if c:IsA("TextButton") then c:Destroy() end
            end
            for i, b in ipairs(self.adapter:getAllBaits()) do
                local btn = mk("TextButton", {
                    LayoutOrder = i,
                    Size = UDim2.new(1, 0, 0, 20),
                    BackgroundColor3 = THEME.BgBase,
                    Text = string.format("+ %s (#%d) [%s]", b.name, b.id, b.known and tostring(b.count) or "Unknown"),
                    TextColor3 = THEME.Text,
                    Font = Enum.Font.Gotham,
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, addPicker)
                addCorner(btn, 4)
                mk("UIPadding", { PaddingLeft = UDim.new(0, 6) }, btn)
                btn.MouseButton1Click:Connect(function()
                    local cur = table.clone(self.config:get("preferredBaitOrder") or {})
                    if not table.find(cur, b.id) then
                        table.insert(cur, b.id)
                        self.config:set("preferredBaitOrder", cur)
                    end
                    addPicker.Visible = false
                end)
            end
        end
        addPicker.Visible = not addPicker.Visible
    end))

    local function syncBaitSection()
        if self.autoBait then
            local info = self.autoBait:getSelectionInfo()
            selBaitLbl.Text = info.selectedName
            baitQtyLbl.Text = info.quantityText
            baitStatLbl.Text = info.statusText
            baitStatLbl.TextColor3 = (info.statusText == "Available") and THEME.Success
                or (info.statusText == "Unknown" and THEME.Warning or THEME.Danger)
            if info.notification and info.notification ~= "" then
                notifLbl.Text = "Notice: " .. tostring(info.notification)
                notifLbl.Visible = true
            else
                notifLbl.Visible = false
            end
        end
        rebuildOrderList()
    end

    table.insert(self.refreshCallbacks, syncBaitSection)
    self.fishing:subscribeMonitor(syncBaitSection)
    syncBaitSection()
end

function GUI:_buildSectionD_AccountConfig(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - ACCOUNT CONFIGURATION")

    local userLbl = mk("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.3,
        Text = "  Current Username: " .. self.account:getUsername(),
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(userLbl, 6)

    local statusLbl = mk("TextLabel", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.3,
        Text = "  Config Status: " .. self.config:getStatus(),
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, sec)
    addCorner(statusLbl, 6)

    local function syncAccount()
        userLbl.Text = string.format("  Current Username: %s (ID: %s)", self.account:getUsername(), tostring(self.account:getUserId()))
        statusLbl.Text = "  Config Status: " .. self.config:getStatus()
    end
    table.insert(self.refreshCallbacks, syncAccount)

    local btnRow = mk("Frame", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 26),
        CellPadding = UDim2.fromOffset(6, 0),
    }, btnRow)

    self:_createButton(btnRow, "Load Account Config", THEME.BgControl, function()
        self.config:load()
        syncAccount()
    end)
    self:_createButton(btnRow, "Save Account Config", THEME.AccentDim, function()
        self.config:save()
        syncAccount()
    end)
    self:_createButton(btnRow, "Reset Account Config", Color3.fromRGB(112, 42, 48), function()
        self.config:reset(false)
        syncAccount()
    end)

    syncAccount()
end

function GUI:_buildSectionE_LiveMonitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION E - LIVE MONITOR")

    local grid = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local fields = {
        { key = "autoFishingStatus", title = "Auto Fishing Status" },
        { key = "currentState", title = "Current State" },
        { key = "currentActivity", title = "Current Activity" },
        { key = "biteStatus", title = "Bite Detection Status" },
        { key = "rodStatus", title = "Fishing Rod Status" },
        { key = "baitStatus", title = "Bait Availability" },
        { key = "connectionStatus", title = "Connection Status" },
        { key = "sessionDuration", title = "Session Duration" },
        { key = "totalAttempts", title = "Total Fishing Attempts" },
        { key = "successfulSessions", title = "Successful Sessions" },
        { key = "failedSessions", title = "Failed Sessions" },
        { key = "errorCounter", title = "Error Counter" },
    }

    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.monitorLabels[f.key] = valLbl
    end
end

function GUI:_buildSectionF_ActivityLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION F - ACTIVITY LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Real-time Event & Error Timeline",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        self.logger:clear()
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.logFrame = logFrame
    self._logSeq = 0
end

-- ============================================================
-- TAB 2: AUTO BUYSHOP SECTIONS (A - E)
-- ============================================================

function GUI:_buildShopSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - MAIN CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "Auto BuyShop: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.buyShop and self.buyShop.running
        local isPaused = self.buyShop and self.buyShop.paused
        masterLabel.Text = isOn and (isPaused and "Auto BuyShop: PAUSED" or "Auto BuyShop: ON") or "Auto BuyShop: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and THEME.Success or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    if self.buyShop then
        self.buyShop:subscribeMonitor(syncMaster)
    end

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if not self.buyShop then return end
        if self.buyShop.running then
            self.buyShop:stop("Stopped via ON/OFF toggle")
        else
            self.buyShop:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START BUYING", Color3.fromRGB(24, 108, 76), function()
        if self.buyShop then self.buyShop:start() end
    end)
    self:_createButton(btnGrid, "STOP BUYING", Color3.fromRGB(132, 38, 44), function()
        if self.buyShop then self.buyShop:stop("Stopped via STOP button") end
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(138, 96, 24), function()
        if self.buyShop then self.buyShop:pause() end
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(36, 86, 150), function()
        if self.buyShop then self.buyShop:resume() end
    end)
    self:_createButton(btnGrid, "REFRESH SHOP", THEME.AccentDim, function()
        if self.buyShop then self.buyShop:refreshShop() end
    end)

    syncMaster()
end

function GUI:_buildShopSectionB_ItemList(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - SHOP ITEM LIST")

    local searchRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
    }, sec)
    addCorner(searchRow, 6)

    local searchBox = mk("TextBox", {
        Size = UDim2.new(1, -16, 1, -6),
        Position = UDim2.fromOffset(8, 3),
        BackgroundTransparency = 1,
        Text = "",
        PlaceholderText = "Search item name, key, or ID...",
        PlaceholderColor3 = THEME.TextMuted,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
    }, searchRow)
    self.shopSearchBox = searchBox

    self:_createDropdown(sec, 2, "Category Filter", function()
        if self.shopScanner and self.shopScanner.apiReady then
            local opts = {}
            for _, c in ipairs(self.shopScanner:getCategories()) do
                table.insert(opts, { value = c.key, label = c.label })
            end
            return opts
        end
        return { { value = "ALL", label = "All Categories" } }
    end, "shopCategoryFilter", function()
        self:_applyShopFilters()
    end)

    self:_createToggle(sec, 3, "Filter: Available Items Only", "shopAvailableOnly", function()
        self:_applyShopFilters()
    end)

    local bulkRow = mk("Frame", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
    }, sec)

    local selAllBtn = self:_createButton(bulkRow, "Select All", THEME.AccentDim, function()
        local visibleKeys = self:_getVisibleShopKeys(true)
        self.config:setManyShopItemsSelected(visibleKeys, true, true)
        self:_syncShopCheckboxes()
    end)
    selAllBtn.Size = UDim2.fromOffset(100, 24)
    selAllBtn.Position = UDim2.fromOffset(0, 1)

    local deselAllBtn = self:_createButton(bulkRow, "Deselect All", Color3.fromRGB(95, 32, 38), function()
        local visibleKeys = self:_getVisibleShopKeys(false)
        self.config:setManyShopItemsSelected(visibleKeys, false, true)
        self:_syncShopCheckboxes()
    end)
    deselAllBtn.Size = UDim2.fromOffset(100, 24)
    deselAllBtn.Position = UDim2.fromOffset(106, 1)

    local listCountLbl = mk("TextLabel", {
        Size = UDim2.new(1, -214, 1, 0),
        Position = UDim2.fromOffset(212, 0),
        BackgroundTransparency = 1,
        Text = "0 items",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, bulkRow)
    self.shopListCountLbl = listCountLbl

    local apiBanner = mk("TextLabel", {
        LayoutOrder = 5,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        Text = "Shop API unavailable",
        TextColor3 = THEME.Danger,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextWrapped = true,
        Visible = false,
    }, sec)
    addCorner(apiBanner, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, apiBanner)
    self.shopApiBanner = apiBanner

    local listFrame = mk("ScrollingFrame", {
        LayoutOrder = 6,
        Size = UDim2.new(1, 0, 0, 220),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        ScrollBarThickness = 5,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(listFrame, 6)
    addStroke(listFrame, THEME.Border, 1, 0.72)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
    }, listFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, listFrame)
    self.shopListFrame = listFrame

    self:_trackConn(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        self:_applyShopFilters()
    end))

    table.insert(self.refreshCallbacks, function()
        self:_syncShopCheckboxes()
        self:_applyShopFilters()
    end)

    self:_syncShopListUI()
end

function GUI:_getVisibleShopKeys(onlyAutoBuyable)
    local keys = {}
    for _, entry in ipairs(self._shopRowEntries) do
        if entry.row.Visible then
            if not onlyAutoBuyable or entry.item.autoBuyable then
                table.insert(keys, entry.item.key)
            end
        end
    end
    return keys
end

function GUI:_syncShopCheckboxes()
    local selectedMap = self.config:get("selectedShopItems") or {}
    for _, entry in ipairs(self._shopRowEntries) do
        local isSel = selectedMap[entry.item.key] == true
        entry.checkBtn.Text = isSel and "ON" or ""
        entry.checkBtn.BackgroundColor3 = isSel and THEME.Success or THEME.BgBase
        entry.row.BackgroundColor3 = isSel and Color3.fromRGB(22, 38, 48) or THEME.BgCard
    end
end

function GUI:_applyShopFilters()
    if not self.shopListFrame then return end
    local q = string.lower(self.shopSearchBox and self.shopSearchBox.Text or "")
    local cat = self.config:get("shopCategoryFilter") or "ALL"
    local availOnly = self.config:get("shopAvailableOnly") == true

    local shown = 0
    local total = #self._shopRowEntries
    for _, entry in ipairs(self._shopRowEntries) do
        local it = entry.item
        local matchCat = (cat == "ALL") or (it.category == cat)
        local matchAvail = (not availOnly) or (it.available == true)
        local matchSearch = true
        if q ~= "" then
            matchSearch = string.find(string.lower(it.name), q, 1, true) ~= nil
                or string.find(string.lower(it.key), q, 1, true) ~= nil
                or string.find(tostring(it.itemId), q, 1, true) ~= nil
        end
        local vis = matchCat and matchAvail and matchSearch
        entry.row.Visible = vis
        if vis then
            shown = shown + 1
        end
    end

    if self.shopListCountLbl then
        self.shopListCountLbl.Text = string.format("%d/%d items", shown, total)
    end
end

function GUI:_syncShopListUI()
    if not self.shopListFrame or not self.shopScanner then return end

    if not self.shopScanner.apiReady then
        for _, e in ipairs(self._shopRowEntries) do
            if e.row and e.row.Parent then e.row:Destroy() end
        end
        table.clear(self._shopRowEntries)
        if self.shopApiBanner then
            self.shopApiBanner.Text = "API Unavailable: " .. tostring(self.shopScanner.lastError or "Growblox Shop API not detected")
            self.shopApiBanner.Visible = true
        end
        if self.shopListCountLbl then
            self.shopListCountLbl.Text = "0 items"
        end
        return
    end

    if self.shopApiBanner then
        self.shopApiBanner.Visible = false
    end

    local items = self.shopScanner:getItems()
    local selectedMap = self.config:get("selectedShopItems") or {}

    local sameStructure = (#self._shopRowEntries == #items)
    if sameStructure then
        for i, it in ipairs(items) do
            if self._shopRowEntries[i].item.key ~= it.key then
                sameStructure = false
                break
            end
        end
    end

    if sameStructure then
        for i, it in ipairs(items) do
            local entry = self._shopRowEntries[i]
            entry.item = it
            entry.metaLbl.Text = string.format("#%d | %s %s | Stock: %s | %s",
                it.itemId, formatComma(it.price), it.currency, it.stockText, it.statusText)
            entry.statusLbl.Text = (it.lastTxStatus ~= "-" and it.lastTxStatus) or it.statusText
            entry.statusLbl.TextColor3 = it.available and THEME.Success or THEME.Warning
        end
        self:_syncShopCheckboxes()
        self:_applyShopFilters()
        return
    end

    for _, e in ipairs(self._shopRowEntries) do
        if e.row and e.row.Parent then e.row:Destroy() end
    end
    table.clear(self._shopRowEntries)

    for idx, it in ipairs(items) do
        local isSel = selectedMap[it.key] == true
        local row = mk("Frame", {
            LayoutOrder = idx,
            Size = UDim2.new(1, 0, 0, 42),
            BackgroundColor3 = isSel and Color3.fromRGB(22, 38, 48) or THEME.BgCard,
            BackgroundTransparency = 0.15,
            BorderSizePixel = 0,
        }, self.shopListFrame)
        addCorner(row, 6)

        local checkBtn = mk("TextButton", {
            Size = UDim2.fromOffset(26, 22),
            Position = UDim2.fromOffset(6, 10),
            BackgroundColor3 = isSel and THEME.Success or THEME.BgBase,
            Text = isSel and "ON" or "",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
        }, row)
        addCorner(checkBtn, 4)
        addStroke(checkBtn, THEME.Border, 1, 0.65)

        mk("TextLabel", {
            Size = UDim2.new(1, -118, 0, 18),
            Position = UDim2.fromOffset(38, 4),
            BackgroundTransparency = 1,
            Text = string.format("%s [%s]", it.name, string.upper(it.category)),
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        local metaLbl = mk("TextLabel", {
            Size = UDim2.new(1, -118, 0, 15),
            Position = UDim2.fromOffset(38, 23),
            BackgroundTransparency = 1,
            Text = string.format("#%d | %s %s | Stock: %s | %s",
                it.itemId, formatComma(it.price), it.currency, it.stockText, it.statusText),
            TextColor3 = THEME.TextSub,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        local statusLbl = mk("TextLabel", {
            Size = UDim2.fromOffset(72, 24),
            Position = UDim2.new(1, -78, 0.5, -12),
            BackgroundTransparency = 1,
            Text = (it.lastTxStatus ~= "-" and it.lastTxStatus) or it.statusText,
            TextColor3 = it.available and THEME.Success or THEME.Warning,
            Font = Enum.Font.GothamSemibold,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        local entry = {
            row = row,
            checkBtn = checkBtn,
            metaLbl = metaLbl,
            statusLbl = statusLbl,
            item = it,
        }
        table.insert(self._shopRowEntries, entry)

        checkBtn.MouseButton1Click:Connect(function()
            if not it.autoBuyable then
                return
            end
            local curMap = self.config:get("selectedShopItems") or {}
            local nextSel = not (curMap[it.key] == true)
            self.config:setShopItemSelected(it.key, nextSel, true)
            self:_syncShopCheckboxes()
        end)
    end

    self:_syncShopCheckboxes()
    self:_applyShopFilters()
end

function GUI:_buildShopSectionC_Settings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - BUYSHOP SETTINGS")

    self:_createToggle(sec, 1, "Fast Purchase Mode", "fastPurchaseMode")
    self:_createToggle(sec, 7, "Instant Buy (Tanpa Delay)", "instantBuy")
    self:_createNumberInput(sec, 2, "Purchase Delay (sec, 0.08-10)", "purchaseDelaySec", false)
    self:_createToggle(sec, 3, "Auto Retry Failed Purchase", "autoRetry")
    self:_createNumberInput(sec, 4, "Max Purchase Retries (0-10)", "maxPurchaseRetries", true)
    self:_createToggle(sec, 5, "Auto Skip Unavailable Items", "autoSkipUnavailable")
    self:_createToggle(sec, 6, "Auto Refresh Shop", "autoRefreshShop")
end

function GUI:_buildShopSectionD_Monitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - LIVE MONITOR")

    local grid = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local fields = {
        { key = "autoBuyShopStatus", title = "Auto BuyShop Status" },
        { key = "currentItem", title = "Current Item" },
        { key = "currentItemId", title = "Current Item ID" },
        { key = "purchaseStatus", title = "Purchase Status" },
        { key = "totalSelected", title = "Selected Items" },
        { key = "totalPurchased", title = "Total Purchased" },
        { key = "totalFailed", title = "Total Failed" },
        { key = "totalSkipped", title = "Total Skipped" },
        { key = "currentCurrency", title = "Current Currency" },
        { key = "totalSpending", title = "Total Spending" },
    }

    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.shopMonitorLabels[f.key] = valLbl
    end
end

function GUI:_buildShopSectionE_PurchaseLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION E - PURCHASE LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Shop Transaction History",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        if self.purchaseLogger then
            self.purchaseLogger:clear()
        end
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.shopLogFrame = logFrame
    self._shopLogSeq = 0
end

-- ============================================================
-- TAB 3: AUTO ROTASI SECTIONS (A - H)
-- ============================================================

function GUI:_buildRotSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - MAIN CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "AUTO ROTASI: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.rotation and self.rotation.running
        local isPaused = self.rotation and self.rotation.paused
        masterLabel.Text = isOn and (isPaused and "AUTO ROTASI: PAUSED" or "AUTO ROTASI: ON") or "AUTO ROTASI: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and THEME.Success or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    if self.rotation then
        table.insert(self._unsubs, self.rotation:subscribeMonitor(syncMaster))
    elseif self.rotMonitor then
        table.insert(self._unsubs, self.rotMonitor:subscribe(syncMaster))
    end

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if not self.rotation then return end
        if self.rotation.running then
            self.rotation:stop("Stopped via ON/OFF toggle")
        else
            self.rotation:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START", Color3.fromRGB(24, 108, 76), function()
        if self.rotation then self.rotation:start() end
    end)
    self:_createButton(btnGrid, "STOP", Color3.fromRGB(132, 38, 44), function()
        if self.rotation then self.rotation:stop("Stopped via STOP button") end
    end)
    self:_createButton(btnGrid, "RESET STATUS", THEME.BgControl, function()
        if self.rotation then self.rotation:reset() end
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(138, 96, 24), function()
        if self.rotation then self.rotation:pause() end
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(36, 86, 150), function()
        if self.rotation then self.rotation:resume() end
    end)

    syncMaster()
end

function GUI:_buildRotSectionB_WorldSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - WORLD SETTINGS")

    self:_createTextInput(sec, 1, "World List (A,B,C = Rotate In Order)", "rotationWorldList", "e.g. FARM1,FARM2,FARM3", function()
        self:refreshMonitor()
    end)
    self:_createTextInput(sec, 2, "World Name (Used If List Empty; Empty = Current)", "rotationWorldName", "e.g. MYFARM", function()
        self:refreshMonitor()
    end)
    self:_createTextInput(sec, 3, "Door ID (Optional / Saved)", "rotationDoorID", "e.g. 1234", function()
        self:refreshMonitor()
    end)

    local infoGrid = mk("Frame", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, infoGrid)

    local worldFields = {
        { key = "connectStatus", title = "Connect Status" },
        { key = "worldSectionCurrentWorld", title = "Current World" },
    }
    for idx, f in ipairs(worldFields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, infoGrid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.rotMonitorLabels[f.key] = valLbl
    end
end

function GUI:_buildRotSectionC_HarvestSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - HARVEST SETTINGS")

    local itemPreview = mk("TextLabel", {
        LayoutOrder = 10,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.3,
        Text = "Block / Seed Info: -",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(itemPreview, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, itemPreview)

    local function syncItemPreview()
        local bId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
        local resolvedSId, inferred = self.rotConfig and self.rotConfig:resolveSeedId() or 0, false
        local bName = (bId > 0) and self.adapter:getItemName(bId) or "None"
        local sName = (resolvedSId > 0) and self.adapter:getItemName(resolvedSId) or "None"
        local tag = inferred and " [Auto Block+1]" or ""
        itemPreview.Text = string.format("Block: %s (#%d)  |  Seed: %s (#%d)%s", bName, bId, sName, resolvedSId, tag)
    end
    table.insert(self.refreshCallbacks, syncItemPreview)

    self:_createToggle(sec, 1, "Enable Harvest", "rotationHarvestEnabled")
    self:_createNumberInput(sec, 2, "Block ID", "rotationBlockID", true, function(val)
        if self.config:get("rotationAutoSeedID") == true then
            local inferred = self.adapter:inferSeedId(val) or (math.floor(val) + 1)
            self.config:set("rotationSeedID", inferred)
        end
        syncItemPreview()
    end)
    self:_createNumberInput(sec, 3, "Seed ID", "rotationSeedID", true, syncItemPreview)
    self:_createToggle(sec, 4, "Auto Seed ID (Block ID + 1)", "rotationAutoSeedID", function(isAuto)
        if isAuto then
            local bId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
            if bId > 0 then
                local inferred = self.adapter:inferSeedId(bId) or (bId + 1)
                self.config:set("rotationSeedID", inferred)
            end
        end
        syncItemPreview()
    end)
    self:_createNumberInput(sec, 5, "Maximum Block (1-400)", "rotationMaxBlock", true)
    self:_createNumberInput(sec, 6, "Harvest Delay (ms, 50-5000)", "rotationHarvestDelayMs", true)

    syncItemPreview()
end

function GUI:_buildRotSectionD_PnbSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - PNB SETTINGS")

    self:_createToggle(sec, 1, "Enable PNB", "rotationPNBEnabled")
    self:_createNumberInput(sec, 2, "PNB Place Delay (ms, 50-5000)", "rotationPNBDelayMs", true)
    self:_createNumberInput(sec, 3, "PNB Action Delay (ms, 20-5000)", "rotationPNBActionDelayMs", true)

    self:_createDropdown(sec, 4, "PNB Width", function()
        return {
            { value = 1, label = "1 Tile" },
            { value = 3, label = "3 Tiles" },
            { value = 5, label = "5 Tiles" },
        }
    end, "rotationPNBWidth")

    self:_createDropdown(sec, 5, "PNB Direction", function()
        return {
            { value = "UP", label = "UP (Above Player)" },
            { value = "DOWN", label = "DOWN (Below Player)" },
        }
    end, "rotationPNBDirection")

    self:_createNumberInput(sec, 6, "PNB Start X (0-500)", "rotationPNBStartX", true)
    self:_createNumberInput(sec, 7, "PNB Start Y (0-500)", "rotationPNBStartY", true)
end

function GUI:_buildRotSectionE_PlantSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION E - PLANT SETTINGS")

    self:_createToggle(sec, 1, "Enable Plant", "rotationPlantEnabled")
    self:_createNumberInput(sec, 2, "Target Seed Threshold (1-400)", "rotationTargetSeed", true)
    self:_createNumberInput(sec, 3, "Plant Delay (ms, 50-5000)", "rotationPlantDelayMs", true)
end

function GUI:_buildRotSectionF_CollectAndMovement(parent, order)
    local sec = self:_createSection(parent, order, "SECTION F - COLLECT, MOVEMENT & SAFETY")

    self:_createToggle(sec, 1, "Auto Collect", "rotationAutoCollect")
    self:_createToggle(sec, 2, "Collect After Harvest", "rotationCollectAfterHarvest")
    self:_createToggle(sec, 3, "Collect After PNB", "rotationCollectAfterPNB")
    self:_createNumberInput(sec, 4, "Collect Delay (ms, 0-500)", "rotationCollectDelayMs", true)
    self:_createToggle(sec, 5, "Auto Walk (FindPath A*)", "rotationAutoWalk")
    self:_createNumberInput(sec, 6, "Max Retries (1-20)", "rotationMaxRetries", true)
    self:_createNumberInput(sec, 7, "Stuck Timeout (sec, 3-120)", "rotationStuckTimeoutSec", false)
    self:_createNumberInput(sec, 8, "Scan Delay (ms, 20-2000)", "rotationScanDelayMs", true)
    self:_createToggle(sec, 9, "Stop On World Disconnect", "rotationStopOnWorldDisconnect")

    local statusCell = mk("Frame", {
        LayoutOrder = 10,
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, sec)
    addCorner(statusCell, 6)

    mk("TextLabel", {
        Size = UDim2.new(1, -10, 0, 14),
        Position = UDim2.fromOffset(8, 2),
        BackgroundTransparency = 1,
        Text = "Movement Status",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, statusCell)

    local moveVal = mk("TextLabel", {
        Size = UDim2.new(1, -10, 0, 16),
        Position = UDim2.fromOffset(8, 16),
        BackgroundTransparency = 1,
        Text = "Idle",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, statusCell)
    self.rotMonitorLabels.movementStatus = moveVal
end

function GUI:_buildRotSectionG_LiveMonitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION G - LIVE MONITOR")

    local grid = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local fields = {
        { key = "currentState", title = "Current State" },
        { key = "currentActivity", title = "Current Activity" },
        { key = "currentWorld", title = "Current World" },
        { key = "playerPos", title = "Player Position X/Y" },
        { key = "currentBlockCount", title = "Block Inventory" },
        { key = "currentSeedCount", title = "Seed Inventory" },
        { key = "readyPlants", title = "Ready Plants" },
        { key = "emptyPlantTiles", title = "Empty Plant Tiles" },
        { key = "worldObjects", title = "World Objects" },
        { key = "harvestedCount", title = "Total Harvest" },
        { key = "pnbCount", title = "Total PNB" },
        { key = "plantedCount", title = "Total Plant" },
        { key = "collectedCount", title = "Total Collected" },
        { key = "runtime", title = "Runtime" },
        { key = "lastError", title = "Last Error" },
    }

    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.rotMonitorLabels[f.key] = valLbl
    end
end

function GUI:_buildRotSectionH_ActivityLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION H - ACTIVITY LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Auto Rotasi Event & State Timeline",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        if self.rotationLogger then
            self.rotationLogger:clear()
        end
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.rotLogFrame = logFrame
    self._rotLogSeq = 0
end

-- ============================================================
-- AUTO PNB + CUSTOM GRID FARM + AUTO MAGNET SECTIONS (A-E)
-- ============================================================

local GRID_COLORS = {
    Selected = Color3.fromRGB(36, 198, 122),
    SelectedStroke = Color3.fromRGB(84, 240, 162),
    Unselected = Color3.fromRGB(40, 46, 58),
    UnselectedStroke = Color3.fromRGB(64, 74, 94),
    PlayerME = Color3.fromRGB(38, 132, 245),
    PlayerMEStroke = Color3.fromRGB(110, 186, 255),
    Active = Color3.fromRGB(255, 190, 56),
    ActiveStroke = Color3.fromRGB(255, 224, 130),
    InvalidStroke = Color3.fromRGB(255, 91, 112),
}

function GUI:_buildPnbSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - AUTO PNB CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "AUTO PNB: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.autoPNB and self.autoPNB.running
        local isPaused = self.autoPNB and self.autoPNB.paused
        masterLabel.Text = isOn and (isPaused and "AUTO PNB: PAUSED" or "AUTO PNB: ON") or "AUTO PNB: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and GRID_COLORS.Selected or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    if self.autoPNB then
        table.insert(self._unsubs, self.autoPNB:subscribeMonitor(syncMaster))
    end

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if not self.autoPNB then return end
        if self.autoPNB.running then
            self.autoPNB:stop("Stopped via ON/OFF toggle")
        else
            self.autoPNB:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START PNB", Color3.fromRGB(24, 152, 96), function()
        if self.autoPNB then self.autoPNB:start() end
    end)
    self:_createButton(btnGrid, "STOP PNB", Color3.fromRGB(168, 42, 52), function()
        if self.autoPNB then self.autoPNB:stop("Stopped via STOP PNB button") end
    end)
    self:_createButton(btnGrid, "RESET STATS", THEME.BgControl, function()
        if self.autoPNB then self.autoPNB:resetStats() end
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(148, 102, 24), function()
        if self.autoPNB then self.autoPNB:pause() end
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(38, 102, 186), function()
        if self.autoPNB then self.autoPNB:resume() end
    end)
    self:_createButton(btnGrid, "COLLECT NOW", Color3.fromRGB(24, 118, 146), function()
        if self.autoMagnet then
            task.spawn(function()
                self.autoMagnet:collect({ force = true, reason = "MANUAL" })
                self:refreshMonitor()
            end)
        end
    end)

    -- Compact top status indicator cards
    local indGrid = mk("Frame", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.19, 0, 0, 34),
        CellPadding = UDim2.fromOffset(4, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, indGrid)

    local indicators = {
        { key = "indSelected", title = "Selected" },
        { key = "indPut", title = "PUT Tiles" },
        { key = "indBreak", title = "BREAK Tiles" },
        { key = "indPos", title = "Char Pos" },
        { key = "indState", title = "Farm State" },
    }
    for idx, f in ipairs(indicators) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.2,
            BorderSizePixel = 0,
        }, indGrid)
        addCorner(cell, 6)
        mk("TextLabel", {
            Size = UDim2.new(1, -6, 0, 12),
            Position = UDim2.fromOffset(4, 3),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Center,
        }, cell)
        local v = mk("TextLabel", {
            Size = UDim2.new(1, -6, 0, 16),
            Position = UDim2.fromOffset(3, 15),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)
        self.pnbMonitorLabels[f.key] = v
    end

    local blockBanner = mk("TextLabel", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
        Text = "Block: -",
        TextColor3 = THEME.Warning,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, sec)
    addCorner(blockBanner, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, blockBanner)
    self.pnbMonitorLabels.activeBlockBanner = blockBanner

    syncMaster()
end

function GUI:_buildPnbSectionB_GridControlPanel(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - CUSTOM GRID FARM CONTROL PANEL")

    -- Sub-tabs: PUT GRID | BREAK GRID | FARM SETTINGS
    local subBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, sec)
    addCorner(subBar, 7)
    addStroke(subBar, THEME.Border, 1, 0.72)

    local subTabButtons = {}
    local subDefs = {
        { id = "PUT", label = "PUT GRID" },
        { id = "BREAK", label = "BREAK GRID" },
        { id = "SETTINGS", label = "FARM SETTINGS" },
    }
    for idx, def in ipairs(subDefs) do
        local b = mk("TextButton", {
            Size = UDim2.new(1 / 3, -4, 1, -6),
            Position = UDim2.new((idx - 1) / 3, 3, 0, 3),
            BackgroundColor3 = (def.id == "PUT") and GRID_COLORS.Selected or THEME.BgControl,
            Text = def.label,
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = false,
        }, subBar)
        addCorner(b, 5)
        subTabButtons[def.id] = b
    end

    -- Container for PUT GRID / BREAK GRID interactive editor
    local gridEditor = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = true,
    }, sec)
    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, gridEditor)

    -- Mode Header + Size Selector Row
    local sizeRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
    }, gridEditor)

    local quickSizes = { 3, 5, 7, 9 }
    local sizeBtns = {}
    for i, sz in ipairs(quickSizes) do
        local sb = mk("TextButton", {
            Size = UDim2.fromOffset(40, 24),
            Position = UDim2.fromOffset((i - 1) * 44, 1),
            BackgroundColor3 = THEME.BgControl,
            Text = string.format("%dx%d", sz, sz),
            TextColor3 = THEME.TextSub,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = true,
        }, sizeRow)
        addCorner(sb, 5)
        addStroke(sb, THEME.Border, 1, 0.65)
        sizeBtns[sz] = sb
    end

    mk("TextLabel", {
        Size = UDim2.fromOffset(18, 24),
        Position = UDim2.fromOffset(186, 1),
        BackgroundTransparency = 1,
        Text = "W:",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, sizeRow)

    local customWBox = mk("TextBox", {
        Size = UDim2.fromOffset(36, 22),
        Position = UDim2.fromOffset(206, 2),
        BackgroundColor3 = THEME.BgBase,
        Text = "5",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        ClearTextOnFocus = false,
    }, sizeRow)
    addCorner(customWBox, 5)
    addStroke(customWBox, THEME.Border, 1, 0.65)

    mk("TextLabel", {
        Size = UDim2.fromOffset(18, 24),
        Position = UDim2.fromOffset(248, 1),
        BackgroundTransparency = 1,
        Text = "H:",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, sizeRow)

    local customHBox = mk("TextBox", {
        Size = UDim2.fromOffset(36, 22),
        Position = UDim2.fromOffset(268, 2),
        BackgroundColor3 = THEME.BgBase,
        Text = "5",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        ClearTextOnFocus = false,
    }, sizeRow)
    addCorner(customHBox, 5)
    addStroke(customHBox, THEME.Border, 1, 0.65)

    local applySizeBtn = self:_createButton(sizeRow, "SET SIZE", THEME.AccentDim, function()
        if not self.gridConfig then return end
        local nw = math.clamp(math.floor(tonumber(customWBox.Text) or 5), 1, 11)
        local nh = math.clamp(math.floor(tonumber(customHBox.Text) or 5), 1, 11)
        self.gridConfig:setDimensions(nw, nh)
        if type(self._refreshPnbGridUI) == "function" then
            self._refreshPnbGridUI()
        end
    end)
    applySizeBtn.Size = UDim2.fromOffset(66, 22)
    applySizeBtn.Position = UDim2.fromOffset(310, 2)

    local modeTag = mk("TextLabel", {
        Size = UDim2.new(1, -384, 1, 0),
        Position = UDim2.fromOffset(382, 0),
        BackgroundTransparency = 1,
        Text = "MODE: PUT",
        TextColor3 = GRID_COLORS.Selected,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, sizeRow)

    -- Interactive Grid Canvas Container
    local gridOuter = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 286),
        BackgroundColor3 = Color3.fromRGB(9, 13, 24),
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
    }, gridEditor)
    addCorner(gridOuter, 10)
    addStroke(gridOuter, THEME.Border, 1, 0.65)

    local gridHolder = mk("Frame", {
        Name = "InteractiveGridHolder",
        Size = UDim2.fromOffset(270, 270),
        Position = UDim2.new(0.5, -135, 0.5, -135),
        BackgroundTransparency = 1,
    }, gridOuter)

    -- Color Legend Row
    local legend = mk("TextLabel", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Text = "🟩 Selected   ⬛ Unselected   🟦 ME (Player)   🟨 Active Tile   🟥 Out of Reach",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, gridEditor)
    legend.RichText = false

    -- Control Buttons Row: SELECT ALL | CLEAR | SAVE | RESET | PREVIEW
    local actionRow = mk("Frame", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
    }, gridEditor)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.192, 0, 0, 26),
        CellPadding = UDim2.fromOffset(4, 0),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, actionRow)

    self:_createButton(actionRow, "SELECT ALL", Color3.fromRGB(28, 120, 82), function()
        if self.gridConfig and self._pnbGridSubTab ~= "SETTINGS" then
            self.gridConfig:selectAll(self._pnbGridSubTab)
            self._refreshPnbGridUI()
        end
    end)
    self:_createButton(actionRow, "CLEAR", Color3.fromRGB(96, 48, 56), function()
        if self.gridConfig and self._pnbGridSubTab ~= "SETTINGS" then
            self.gridConfig:clearGrid(self._pnbGridSubTab)
            self._refreshPnbGridUI()
        end
    end)
    self:_createButton(actionRow, "SAVE", Color3.fromRGB(36, 94, 152), function()
        if self.config then
            local ok, msg = self.config:save()
            if self.pnbLogger then
                self.pnbLogger:log(ok and "CONFIG" or "ERROR", "Grid config save: " .. tostring(msg))
            end
        end
        self._refreshPnbGridUI()
    end)
    self:_createButton(actionRow, "RESET", THEME.BgControl, function()
        if self.gridConfig then
            self.gridConfig:resetDefaultGrid(self._pnbGridSubTab ~= "SETTINGS" and self._pnbGridSubTab or "ALL")
            self._refreshPnbGridUI()
        end
    end)
    local previewBtn = self:_createButton(actionRow, "PREVIEW", Color3.fromRGB(118, 86, 26), function()
        self._pnbPreviewActive = not self._pnbPreviewActive
        self._refreshPnbGridUI()
    end)

    -- Preset Management Row
    local presetRow = mk("Frame", {
        LayoutOrder = 5,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, gridEditor)
    addCorner(presetRow, 6)

    local presetIdx = 1
    local presetCycleBtn = mk("TextButton", {
        Size = UDim2.fromOffset(144, 20),
        Position = UDim2.fromOffset(4, 3),
        BackgroundColor3 = THEME.BgBase,
        Text = "Preset: 5x1 Above",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, presetRow)
    addCorner(presetCycleBtn, 4)
    addStroke(presetCycleBtn, THEME.Border, 1, 0.7)

    local presetNameBox = mk("TextBox", {
        Size = UDim2.fromOffset(118, 20),
        Position = UDim2.fromOffset(152, 3),
        BackgroundColor3 = THEME.BgBase,
        Text = "",
        PlaceholderText = "New preset name",
        PlaceholderColor3 = THEME.TextMuted,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        ClearTextOnFocus = false,
    }, presetRow)
    addCorner(presetNameBox, 4)
    addStroke(presetNameBox, THEME.Border, 1, 0.7)

    local loadPresetBtn = self:_createButton(presetRow, "LOAD", THEME.AccentDim, function()
        if not self.gridConfig then return end
        local names = self.gridConfig:getPresetNames()
        local chosen = names[presetIdx] or names[1]
        if chosen then
            local ok, msg = self.gridConfig:loadPreset(chosen)
            if self.pnbLogger then self.pnbLogger:log(ok and "CONFIG" or "WARN", msg) end
            self._refreshPnbGridUI()
        end
    end)
    loadPresetBtn.Size = UDim2.fromOffset(50, 20)
    loadPresetBtn.Position = UDim2.fromOffset(274, 3)

    local savePresetBtn = self:_createButton(presetRow, "SAVE AS", Color3.fromRGB(28, 114, 78), function()
        if not self.gridConfig then return end
        local ok, msg = self.gridConfig:savePreset(presetNameBox.Text)
        if self.pnbLogger then self.pnbLogger:log(ok and "CONFIG" or "WARN", msg) end
        if ok then
            presetNameBox.Text = ""
        end
        self._refreshPnbGridUI()
    end)
    savePresetBtn.Size = UDim2.fromOffset(58, 20)
    savePresetBtn.Position = UDim2.fromOffset(328, 3)

    local delPresetBtn = self:_createButton(presetRow, "DEL", Color3.fromRGB(122, 38, 46), function()
        if not self.gridConfig then return end
        local names = self.gridConfig:getPresetNames()
        local chosen = names[presetIdx]
        if chosen then
            local ok, msg = self.gridConfig:deletePreset(chosen)
            if self.pnbLogger then self.pnbLogger:log(ok and "CONFIG" or "WARN", msg) end
            presetIdx = 1
            self._refreshPnbGridUI()
        end
    end)
    delPresetBtn.Size = UDim2.fromOffset(40, 20)
    delPresetBtn.Position = UDim2.fromOffset(390, 3)

    self:_trackConn(presetCycleBtn.MouseButton1Click:Connect(function()
        if not self.gridConfig then return end
        local names = self.gridConfig:getPresetNames()
        if #names == 0 then return end
        presetIdx = (presetIdx % #names) + 1
        presetCycleBtn.Text = "Preset: " .. names[presetIdx]
    end))

    -- Preview Summary Box
    local previewBox = mk("TextLabel", {
        LayoutOrder = 6,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        Text = "Preview: click tiles to configure PUT / BREAK positions relative to ME.",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, gridEditor)
    addCorner(previewBox, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, previewBox)

    -- Sub-tab 3: FARM SETTINGS Container
    local settingsPanel = mk("Frame", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = false,
    }, sec)
    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 5),
    }, settingsPanel)

    local itemPreview = mk("TextLabel", {
        LayoutOrder = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        Text = "Block / Seed Info: -",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, settingsPanel)
    addCorner(itemPreview, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, itemPreview)

    local function syncPnbItemPreview()
        local bId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
        local sId = math.floor(tonumber(self.config:get("rotationSeedID")) or 0)
        if self.gridConfig then
            bId, sId = self.gridConfig:resolveBlockAndSeed()
        end
        local bName = (bId > 0) and self.adapter:getItemName(bId) or "None"
        local sName = (sId > 0) and self.adapter:getItemName(sId) or "None"
        itemPreview.Text = string.format("Synced w/ Rotation  |  Block: %s (#%d)  |  Seed: %s (#%d)", bName, bId, sName, sId)
    end
    table.insert(self.refreshCallbacks, syncPnbItemPreview)

    self:_createToggle(settingsPanel, 1, "Use Custom Grid (PUT / BREAK Separate)", "pnbUseCustomGrid")
    self:_createToggle(settingsPanel, 2, "Auto Repeat Cycles", "pnbAutoRepeat")
    self:_createNumberInput(settingsPanel, 3, "Block ID (Synced w/ Rotation)", "rotationBlockID", true, function(val)
        if self.config:get("rotationAutoSeedID") == true then
            local inferred = self.adapter:inferSeedId(val) or (math.floor(val) + 1)
            self.config:set("rotationSeedID", inferred)
        end
        syncPnbItemPreview()
    end)
    self:_createNumberInput(settingsPanel, 4, "Seed ID (Synced w/ Rotation)", "rotationSeedID", true, syncPnbItemPreview)
    self:_createToggle(settingsPanel, 5, "Auto Seed ID (Block ID + 1)", "rotationAutoSeedID", function(isAuto)
        if isAuto then
            local bId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
            if bId > 0 then
                self.config:set("rotationSeedID", self.adapter:inferSeedId(bId) or (bId + 1))
            end
        end
        syncPnbItemPreview()
    end)
    self:_createNumberInput(settingsPanel, 6, "PNB Place Delay (ms, 30-5000)", "pnbPlaceDelayMs", true)
    self:_createNumberInput(settingsPanel, 7, "PNB Break Delay (ms, 20-5000)", "pnbBreakDelayMs", true)
    self:_createNumberInput(settingsPanel, 8, "PNB Width (1-11)", "pnbWidth", true)
    self:_createNumberInput(settingsPanel, 9, "PNB Height (1-11)", "pnbHeight", true)
    self:_createDropdown(settingsPanel, 10, "PNB Direction", function()
        return {
            { value = "UP", label = "UP (Above ME)" },
            { value = "DOWN", label = "DOWN (Below ME)" },
            { value = "LEFT", label = "LEFT (Left of ME)" },
            { value = "RIGHT", label = "RIGHT (Right of ME)" },
            { value = "CUSTOM", label = "CUSTOM (Grid Selection)" },
        }
    end, "pnbDirection")
    self:_createToggle(settingsPanel, 11, "Use Fixed Start Position", "pnbUseStartPos")
    self:_createNumberInput(settingsPanel, 12, "Start Position X (0-500)", "pnbStartX", true)
    self:_createNumberInput(settingsPanel, 13, "Start Position Y (0-500)", "pnbStartY", true)
    self:_createToggle(settingsPanel, 14, "Auto Collect After Break", "pnbCollectAfterBreak")
    self:_createToggle(settingsPanel, 15, "Auto Collect After PNB", "pnbCollectAfterPNB")
    self:_createNumberInput(settingsPanel, 16, "Max Hits Per Tile (1-50)", "pnbMaxHitsPerTile", true)

    -- Auto Drop Seed & Auto Take Block (hanya di FARM SETTINGS)
    self:_buildPnbBankControls(settingsPanel, 20)
    self:_buildPnbTakeControls(settingsPanel, 40)

    -- Grid builder & state updater
    local function rebuildGridCells(w, h)
        for _, child in ipairs(gridHolder:GetChildren()) do
            child:Destroy()
        end
        table.clear(self._pnbGridCells)

        local cx = math.floor(w / 2)
        local cy = math.floor(h / 2)
        local maxDim = math.max(w, h)
        local gap = (maxDim >= 9) and 3 or 5
        local avail = 266
        local cellSize = math.floor((avail - gap * (maxDim - 1)) / maxDim)
        cellSize = math.clamp(cellSize, 18, 62)

        local totalW = w * cellSize + (w - 1) * gap
        local totalH = h * cellSize + (h - 1) * gap
        gridHolder.Size = UDim2.fromOffset(totalW, totalH)
        gridHolder.Position = UDim2.new(0.5, -math.floor(totalW / 2), 0.5, -math.floor(totalH / 2))

        for row = 0, h - 1 do
            for col = 0, w - 1 do
                local dx = col - cx
                local dy = row - cy
                local isMe = (dx == 0 and dy == 0)
                local key = string.format("%d,%d", dx, dy)

                local btn = mk("TextButton", {
                    Name = "Tile_" .. key,
                    Size = UDim2.fromOffset(cellSize, cellSize),
                    Position = UDim2.fromOffset(col * (cellSize + gap), row * (cellSize + gap)),
                    BackgroundColor3 = isMe and GRID_COLORS.PlayerME or GRID_COLORS.Unselected,
                    Text = isMe and "ME" or ((cellSize >= 28) and string.format("%d,%d", dx, dy) or ""),
                    TextColor3 = isMe and Color3.fromRGB(255, 255, 255) or THEME.TextSub,
                    Font = isMe and Enum.Font.GothamBlack or Enum.Font.GothamSemibold,
                    TextSize = isMe and math.clamp(math.floor(cellSize * 0.34), 8, 14) or math.clamp(math.floor(cellSize * 0.22), 7, 10),
                    AutoButtonColor = not isMe,
                }, gridHolder)
                addCorner(btn, math.clamp(math.floor(cellSize * 0.16), 4, 8))
                local stroke = addStroke(btn, isMe and GRID_COLORS.PlayerMEStroke or GRID_COLORS.UnselectedStroke, isMe and 1.6 or 1.0, 0.35)

                if not isMe then
                    self:_trackConn(btn.MouseButton1Click:Connect(function()
                        if not self.gridConfig or self._pnbGridSubTab == "SETTINGS" then
                            return
                        end
                        self.gridConfig:toggleTile(self._pnbGridSubTab, dx, dy)
                        if type(self._refreshPnbGridUI) == "function" then
                            self._refreshPnbGridUI()
                        end
                    end))
                end

                self._pnbGridCells[key] = {
                    btn = btn,
                    stroke = stroke,
                    dx = dx,
                    dy = dy,
                    isMe = isMe,
                }
            end
        end
        self._pnbBuiltDims = string.format("%dx%d", w, h)
    end

    local function updateGridVisuals()
        if not self.gridConfig then return end
        local w, h = self.gridConfig:getDimensions()
        local dimKey = string.format("%dx%d", w, h)
        if self._pnbBuiltDims ~= dimKey then
            rebuildGridCells(w, h)
        end

        if not customWBox:IsFocused() then customWBox.Text = tostring(w) end
        if not customHBox:IsFocused() then customHBox.Text = tostring(h) end
        for sz, sb in pairs(sizeBtns) do
            local activeSz = (w == sz and h == sz)
            sb.BackgroundColor3 = activeSz and THEME.AccentDim or THEME.BgControl
            sb.TextColor3 = activeSz and THEME.Text or THEME.TextSub
        end

        local names = self.gridConfig:getPresetNames()
        if #names > 0 then
            if presetIdx > #names then presetIdx = 1 end
            presetCycleBtn.Text = "Preset: " .. tostring(names[presetIdx])
        end

        local isSettings = (self._pnbGridSubTab == "SETTINGS")
        gridEditor.Visible = not isSettings
        settingsPanel.Visible = isSettings

        for id, b in pairs(subTabButtons) do
            local active = (id == self._pnbGridSubTab)
            if active then
                b.BackgroundColor3 = (id == "BREAK") and Color3.fromRGB(206, 134, 38)
                    or (id == "PUT" and GRID_COLORS.Selected or THEME.AccentDim)
                b.TextColor3 = THEME.Text
            else
                b.BackgroundColor3 = THEME.BgControl
                b.TextColor3 = THEME.TextSub
            end
        end

        if isSettings then
            return
        end

        local mode = (self._pnbGridSubTab == "BREAK") and "BREAK" or "PUT"
        modeTag.Text = "MODE: " .. mode
        modeTag.TextColor3 = (mode == "BREAK") and THEME.Warning or GRID_COLORS.Selected
        previewBtn.BackgroundColor3 = self._pnbPreviewActive and THEME.AccentDim or Color3.fromRGB(118, 86, 26)

        local activeTile = self.autoPNB and self.autoPNB:getActiveTile() or nil
        local activeKey = activeTile and string.format("%d,%d", activeTile.dx, activeTile.dy) or nil

        local invalidMap = {}
        local previewEntries, validCount, invalidCount = {}, 0, 0
        if self.autoPNB then
            previewEntries, validCount, invalidCount = self.autoPNB:previewTiles(mode)
            for _, pe in ipairs(previewEntries) do
                if not pe.valid then
                    invalidMap[pe.key] = pe.reason or "Invalid"
                end
            end
        end

        local selMap = self.gridConfig:getGridMap(mode)
        for key, cell in pairs(self._pnbGridCells) do
            if cell.isMe then
                cell.btn.BackgroundColor3 = GRID_COLORS.PlayerME
                cell.stroke.Color = GRID_COLORS.PlayerMEStroke
                cell.stroke.Thickness = 1.6
            elseif activeKey == key then
                cell.btn.BackgroundColor3 = GRID_COLORS.Active
                cell.stroke.Color = GRID_COLORS.ActiveStroke
                cell.stroke.Thickness = 1.8
                cell.btn.TextColor3 = Color3.fromRGB(15, 20, 28)
            elseif selMap[key] == true then
                cell.btn.BackgroundColor3 = GRID_COLORS.Selected
                cell.btn.TextColor3 = Color3.fromRGB(10, 24, 16)
                if invalidMap[key] and (self._pnbPreviewActive or true) then
                    cell.stroke.Color = GRID_COLORS.InvalidStroke
                    cell.stroke.Thickness = 1.6
                else
                    cell.stroke.Color = GRID_COLORS.SelectedStroke
                    cell.stroke.Thickness = 1.2
                end
            else
                cell.btn.BackgroundColor3 = GRID_COLORS.Unselected
                cell.btn.TextColor3 = THEME.TextSub
                cell.stroke.Color = GRID_COLORS.UnselectedStroke
                cell.stroke.Thickness = 1.0
            end
        end

        -- Build readable preview summary
        local fx, fy = self.adapter:getFeetTile()
        local posStr = (fx and fy) and string.format("ME=(%d,%d)", fx, fy) or "ME=(?,?)"
        if #previewEntries == 0 then
            previewBox.Text = string.format("[%s] %s | 0 tiles selected. Click dark gray tiles to select.", mode, posStr)
            previewBox.TextColor3 = THEME.TextMuted
        elseif self._pnbPreviewActive then
            local parts = {}
            for i = 1, math.min(#previewEntries, 12) do
                local pe = previewEntries[i]
                local flag = pe.valid and "OK" or "!"
                local wStr = (pe.wx and pe.wy) and string.format("(%d,%d)", pe.wx, pe.wy) or "(?,?)"
                table.insert(parts, string.format("%s%s[%s]", wStr, flag, pe.key))
            end
            if #previewEntries > 12 then
                table.insert(parts, string.format("...+%d more", #previewEntries - 12))
            end
            previewBox.Text = string.format("[%s PREVIEW] %s | Valid %d/%d | %s",
                mode, posStr, validCount, #previewEntries, table.concat(parts, " "))
            previewBox.TextColor3 = (invalidCount > 0) and THEME.Warning or THEME.Success
        else
            previewBox.Text = string.format("[%s] %s | Selected: %d | Valid in reach: %d | Invalid/Out: %d  (Click PREVIEW for coords)",
                mode, posStr, #previewEntries, validCount, invalidCount)
            previewBox.TextColor3 = (invalidCount > 0) and THEME.Warning or THEME.TextSub
        end
    end

    self._refreshPnbGridUI = updateGridVisuals
    table.insert(self.refreshCallbacks, updateGridVisuals)

    for id, b in pairs(subTabButtons) do
        self:_trackConn(b.MouseButton1Click:Connect(function()
            self._pnbGridSubTab = id
            updateGridVisuals()
        end))
    end
    for sz, sb in pairs(sizeBtns) do
        self:_trackConn(sb.MouseButton1Click:Connect(function()
            if not self.gridConfig then return end
            self.gridConfig:setDimensions(sz, sz)
            updateGridVisuals()
        end))
    end

    syncPnbItemPreview()
    updateGridVisuals()
end

function GUI:_buildPnbSectionC_MagnetSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - AUTO MAGNET COLLECT SETTINGS")

    local note = mk("TextLabel", {
        LayoutOrder = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        Text = "Real API: world.takeDrop(uid, want) • Server-validated range • Zero Walk / Zero Pathfind / No Fake Magnet",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(note, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, note)

    self:_createToggle(sec, 1, "Enable Auto Magnet", "magnetEnabled")
    self:_createToggle(sec, 2, "Auto Collect Seed", "magnetCollectSeed")
    self:_createToggle(sec, 3, "Auto Collect Block", "magnetCollectBlock")
    self:_createToggle(sec, 4, "Auto Collect Gems (ID 112)", "magnetCollectGems")
    self:_createToggle(sec, 5, "Collect After Break", "magnetCollectAfterBreak")
    self:_createToggle(sec, 6, "Collect After PNB", "magnetCollectAfterPNB")
    self:_createNumberInput(sec, 7, "Collect Delay (ms, 0-2000)", "magnetCollectDelayMs", true)
    self:_createNumberInput(sec, 8, "Collect Radius (tiles, 1-100)", "magnetCollectRadius", false)
    self:_createNumberInput(sec, 9, "Scan Delay (ms, 20-2000)", "magnetScanDelayMs", true)
    self:_createNumberInput(sec, 10, "Maximum Collect Retry (0-10)", "magnetMaxRetries", true)
    self:_createToggle(sec, 11, "Auto Retry Failed Pickup", "magnetAutoRetry")
    self:_createToggle(sec, 12, "Continuous Magnet (Background, Cepat)", "magnetContinuous")
    self:_createToggle(sec, 13, "Parallel Pickup", "magnetParallel")
    self:_createNumberInput(sec, 14, "Parallel Batch (1-30)", "magnetParallelBatch", true)
    self:_createToggle(sec, 15, "Probe Early Pickup (tes tanpa delay)", "magnetProbeEarly")
end

function GUI:_createSubHeader(parent, order, title, noteText)
    local box = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(box, 6)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, box)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, box)
    mk("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, box)
    if noteText and noteText ~= "" then
        mk("TextLabel", {
            LayoutOrder = 2,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Text = noteText,
            TextColor3 = THEME.TextSub,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, box)
    end
    return box
end

function GUI:_createStatusCells(parent, order, fields, labelStore)
    local grid = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, parent)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)
    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)
        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)
        labelStore[f.key] = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)
    end
end

-- Dipanggil dari FARM SETTINGS. `base` = LayoutOrder awal di parent.
function GUI:_buildPnbBankControls(parent, base)
    self:_createSubHeader(parent, base, "AUTO DROP SEED (BANK)",
  
        "Saat seed mencapai batas: jalan ke koordinat bank, drop seed, lalu kembali ke posisi farm. Letakkan bank minimal 4 tile dari farm agar Auto Magnet tidak mengambilnya lagi.")

    self:_createToggle(parent, base + 1, "Enable Auto Drop Seed", "bankEnabled")
    self:_createNumberInput(parent, base + 2, "Batas Seed (drop saat >=)", "bankSeedThreshold", true)
    self:_createNumberInput(parent, base + 3, "Koordinat Bank X (0-500)", "bankX", true)
    self:_createNumberInput(parent, base + 4, "Koordinat Bank Y (0-500)", "bankY", true)
    self:_createNumberInput(parent, base + 5, "Sisakan Seed di Inventory", "bankKeepSeed", true)
    self:_createNumberInput(parent, base + 6, "Maks Seed per Drop", "bankStackSize", true)
    self:_createNumberInput(parent, base + 7, "Delay Antar Drop (ms)", "bankDropDelayMs", true)
    self:_createTextInput(parent, base + 8, "Remote Drop (opsional)", "bankDropRemote", "kosongkan jika tidak tahu")

    local btnGrid = mk("Frame", {
        LayoutOrder = base + 9,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, parent)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "SET POSISI BANK", THEME.AccentDim, function()
        local fx, fy = self.adapter:getFeetTile()
        if fx and fy then
            self.config:set("bankX", fx)
            self.config:set("bankY", fy)
            if self.pnbLogger then
                self.pnbLogger:log("CONFIG", string.format("Bank diset ke posisi karakter (%d,%d)", fx, fy))
            end
        end
    end)
    self:_createButton(btnGrid, "BANK NOW", Color3.fromRGB(28, 120, 82), function()
        if self.autoPNB then
            local ok, msg = self.autoPNB:bankNow()
            if not ok and self.pnbLogger then self.pnbLogger:log("WARN", tostring(msg)) end
        end
    end)
    self:_createButton(btnGrid, "SCAN DROP API", Color3.fromRGB(118, 86, 26), function()
        local list = self.adapter:diagnoseDropApi()
        if not self.pnbLogger then return end
        if #list == 0 then
            self.pnbLogger:log("WARN", "Scan drop API: tidak ada fungsi bernama 'drop' ditemukan")
        else
            self.pnbLogger:log("INFO", "Scan drop API: " .. #list .. " kandidat")
            for _, name in ipairs(list) do
                self.pnbLogger:log("INFO", "  " .. name)
            end
        end
    end)

    self:_createStatusCells(parent, base + 10, {
        { key = "bankStatus", title = "Status Bank" },
        { key = "bankSeed", title = "Seed / Batas" },
        { key = "bankTotal", title = "Total Dibank" },
    }, self.pnbMonitorLabels)
end

function GUI:_buildPnbTakeControls(parent, base)
    self:_createSubHeader(parent, base, "AUTO TAKE BLOCK",
        "Saat block habis: jalan ke koordinat block, ambil semua block Block ID di sekitarnya, lalu kembali ke posisi PNB dan lanjut. Berdiri dekat tumpukan block lalu tekan SET POSISI AMBIL.")

    self:_createToggle(parent, base + 1, "Enable Auto Take Block", "takeEnabled")
    self:_createNumberInput(parent, base + 2, "Koordinat Ambil X (0-500)", "takeX", true)
    self:_createNumberInput(parent, base + 3, "Koordinat Ambil Y (0-500)", "takeY", true)
    self:_createNumberInput(parent, base + 4, "Ambil saat Block <=", "takeMinBlocks", true)
    self:_createNumberInput(parent, base + 5, "Radius Cari Block (tile, 1-30)", "takeRadius", false)
    self:_createNumberInput(parent, base + 6, "Maks Tunggu Block (detik)", "takeWaitSec", false)

    local btnGrid = mk("Frame", {
        LayoutOrder = base + 7,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, parent)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "SET POSISI AMBIL", THEME.AccentDim, function()
        local fx, fy = self.adapter:getFeetTile()
        if fx and fy then
            self.config:set("takeX", fx)
            self.config:set("takeY", fy)
            if self.pnbLogger then
                self.pnbLogger:log("CONFIG", string.format("Posisi ambil block diset ke (%d,%d)", fx, fy))
            end
        end
    end)
    self:_createButton(btnGrid, "TAKE NOW", Color3.fromRGB(28, 120, 82), function()
        if self.autoPNB then
            local ok, msg = self.autoPNB:takeNow()
            if not ok and self.pnbLogger then self.pnbLogger:log("WARN", tostring(msg)) end
        end
    end)

    self:_createStatusCells(parent, base + 8, {
        { key = "takeStatus", title = "Status Ambil" },
        { key = "takeBlock", title = "Block / Min" },
        { key = "takeTotal", title = "Total Diambil" },
    }, self.pnbMonitorLabels)
end

function GUI:_buildPnbSectionD_LiveMonitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - AUTO PNB & MAGNET LIVE MONITOR")

    local grid = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local fields = {
        { key = "pnbStatus", title = "Auto PNB Status" },
        { key = "autoMagnetStatus", title = "Auto Magnet Status" },
        { key = "putStatus", title = "PUT Status" },
        { key = "breakStatus", title = "BREAK Status" },
        { key = "gridSelectionStatus", title = "Grid Selection Status" },
        { key = "currentGridPos", title = "Current Grid Position" },
        { key = "totalPlaced", title = "Total Block Placed" },
        { key = "totalBroken", title = "Total Block Broken" },
        { key = "collectedSeeds", title = "Total Seed Collected" },
        { key = "collectedBlocks", title = "Total Block Collected" },
        { key = "collectedGems", title = "Total Gems Collected" },
        { key = "totalItemsCollected", title = "Total Items Collected" },
        { key = "pickupSuccess", title = "Total Successful Pickup" },
        { key = "pickupFailed", title = "Total Failed Pickup" },
        { key = "pickupOutOfRange", title = "Out Of Range Drops" },
        { key = "currentInventory", title = "Current Inventory" },
        { key = "activity", title = "Current Farming Activity" },
        { key = "runtime", title = "Runtime" },
        { key = "lastError", title = "Last Error" },
    }

    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.pnbMonitorLabels[f.key] = valLbl
    end
end

function GUI:_buildPnbSectionE_ActivityLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION E - PNB & MAGNET ACTIVITY LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Auto PNB, Grid & Magnet Collect Log",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        if self.pnbLogger then
            self.pnbLogger:clear()
        end
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.pnbLogFrame = logFrame
    self._pnbLogSeq = 0
end

-- ============================================================
-- LOG ROW HELPERS & MONITOR REFRESH
-- ============================================================

function GUI:_clearLogUI()
    for _, row in ipairs(self.logRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.logRows)
end

-- ============================================================
-- AUTO DIRTFARM SECTIONS (A-D)
-- ============================================================

function GUI:_buildDirtSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - AUTO DIRTFARM CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "AUTO DIRTFARM: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.autoDirt and self.autoDirt.running
        local isPaused = self.autoDirt and self.autoDirt.paused
        masterLabel.Text = isOn and (isPaused and "AUTO DIRTFARM: PAUSED" or "AUTO DIRTFARM: ON") or "AUTO DIRTFARM: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and GRID_COLORS.Selected or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    if self.autoDirt then
        table.insert(self._unsubs, self.autoDirt:subscribeMonitor(syncMaster))
    end

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if not self.autoDirt then return end
        if self.autoDirt.running then
            self.autoDirt:stop("Stopped via ON/OFF toggle")
        else
            self.autoDirt:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START DIRT", Color3.fromRGB(24, 152, 96), function()
        if self.autoDirt then self.autoDirt:start() end
    end)
    self:_createButton(btnGrid, "STOP DIRT", Color3.fromRGB(168, 42, 52), function()
        if self.autoDirt then self.autoDirt:stop("Stopped via STOP DIRT button") end
    end)
    self:_createButton(btnGrid, "RESET STATS", THEME.BgControl, function()
        if self.autoDirt then self.autoDirt:resetStats() end
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(148, 102, 24), function()
        if self.autoDirt then self.autoDirt:pause() end
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(38, 102, 186), function()
        if self.autoDirt then self.autoDirt:resume() end
    end)
    self:_createButton(btnGrid, "COLLECT NOW", Color3.fromRGB(24, 118, 146), function()
        if self.autoMagnet then
            task.spawn(function()
                self.autoMagnet:collect({ force = true, reason = "MANUAL" })
                self:refreshMonitor()
            end)
        end
    end)
end

function GUI:_buildDirtSectionB_Settings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - AREA & PENGATURAN DIRT FARM")

    mk("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = "Berdiri di atas block pertama (kiri) pada baris tanah paling atas, lalu tekan SET POSISI. "
            .. "Pindah ke sisi kanan area lalu tekan SET X AKHIR (atau isi X Akhir = 0 untuk sampai ujung world). "
            .. "Auto Magnet memakai setelan di tab Auto PNB.",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "SET POSISI", THEME.AccentDim, function()
        local fx, fy = self.adapter:getFeetTile()
        if fx and fy then
            self.config:set("dirtX0", fx)
            self.config:set("dirtTopY", fy + 1)
            if self.dirtLogger then
                self.dirtLogger:log("CONFIG", string.format(
                    "Posisi awal diset: X awal=%d, Y baris atas=%d", fx, fy + 1))
            end
        elseif self.dirtLogger then
            self.dirtLogger:log("WARN", "Posisi karakter belum tersedia")
        end
    end)
    self:_createButton(btnGrid, "SET X AKHIR", THEME.AccentDim, function()
        local fx = self.adapter:getFeetTile()
        if fx then
            self.config:set("dirtX1", fx)
            if self.dirtLogger then
                self.dirtLogger:log("CONFIG", string.format("X akhir diset: %d", fx))
            end
        elseif self.dirtLogger then
            self.dirtLogger:log("WARN", "Posisi karakter belum tersedia")
        end
    end)
    self:_createButton(btnGrid, "X AKHIR = UJUNG", THEME.BgControl, function()
        self.config:set("dirtX1", 0)
        if self.dirtLogger then
            self.dirtLogger:log("CONFIG", "X akhir diset ke ujung world")
        end
    end)

    self:_createToggle(sec, 2, "Posisi Otomatis", "dirtAuto")
    self:_createNumberInput(sec, 3, "X Awal", "dirtX0", true)
    self:_createNumberInput(sec, 4, "X Akhir (0 = ujung world)", "dirtX1", true)
    self:_createNumberInput(sec, 5, "Y Baris Atas (tanah)", "dirtTopY", true)
    self:_createNumberInput(sec, 6, "Jumlah Lantai", "dirtFloors", true)
    self:_createNumberInput(sec, 7, "Block ID Dirt (0 = otomatis)", "dirtBlockId", true)
    self:_createNumberInput(sec, 8, "Delay Pukul (ms)", "dirtHitDelayMs", true)
    self:_createToggle(sec, 9, "Pecahkan Background", "dirtDigBg")
    self:_createToggle(sec, 10, "Tambal Celah", "dirtFillGaps")
    self:_createToggle(sec, 11, "Sapu Drop Akhir", "dirtFinalSweep")
    self:_createNumberInput(sec, 12, "Jarak Pukul (1-2 tile)", "dirtPunchGap", true)
    self:_createToggle(sec, 13, "Platform Samping", "dirtPlatforms")
    self:_createNumberInput(sec, 14, "Platform ID (0 = otomatis)", "dirtPlatformId", true)
    self:_createTextInput(sec, 15, "Storage World (platform)", "dirtStorageWorld", "nama world")
    self:_createToggle(sec, 16, "Buang Item", "dirtTrash")
    self:_createTextInput(sec, 17, "ID Sampah (pisah koma)", "dirtTrashIds", "mis. 11,15")
    self:_createNumberInput(sec, 18, "Sisakan Dirt/Seed", "dirtTrashKeep", true)
    self:_createTextInput(sec, 19, "Nama Remote Trash", "dirtTrashRemote", "opsional")
    self:_createNumberInput(sec, 20, "Seed ID (0 = mati)", "dirtSeedId", true)
    self:_createNumberInput(sec, 21, "Jumlah Tile Seed", "dirtSeedCount", true)
    self:_createNumberInput(sec, 23, "Kembali ke X (0 = mati)", "dirtReturnX", true)
    self:_createTextInput(sec, 22, "Daftar World (A,B,C)", "dirtWorlds", "kosong = world ini")
end

function GUI:_buildDirtSectionC_LiveMonitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - AUTO DIRTFARM LIVE MONITOR")

    local fields = {
        { key = "dirtStatus", title = "Dirt Status" },
        { key = "state", title = "State" },
        { key = "floorText", title = "Lantai" },
        { key = "planText", title = "Area (x | y)" },
        { key = "blockText", title = "Block Dirt" },
        { key = "posText", title = "Posisi Karakter" },
        { key = "dug", title = "Block Dipecah" },
        { key = "filled", title = "Celah Ditambal" },
        { key = "swept", title = "Drop Disapu" },
        { key = "runtime", title = "Runtime" },
        { key = "activity", title = "Aktivitas" },
        { key = "lastError", title = "Last Error" },
    }
    self:_createStatusCells(sec, 1, fields, self.dirtMonitorLabels)
end

function GUI:_buildDirtSectionD_ActivityLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - DIRTFARM ACTIVITY LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Auto DirtFarm Log",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        if self.dirtLogger then
            self.dirtLogger:clear()
        end
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.dirtLogFrame = logFrame
    self._dirtLogSeq = 0
end

function GUI:_clearDirtLogUI()
    for _, row in ipairs(self.dirtLogRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.dirtLogRows)
end

function GUI:_appendDirtLogRow(entry)
    if not self.dirtLogFrame or not self.dirtLogFrame.Parent then return end
    self._dirtLogSeq = (self._dirtLogSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._dirtLogSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] [%s] %s", entry.time, entry.status, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.dirtLogFrame)

    table.insert(self.dirtLogRows, lbl)
    if #self.dirtLogRows > 150 then
        local old = table.remove(self.dirtLogRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.dirtLogFrame and self.dirtLogFrame.Parent then
            self.dirtLogFrame.CanvasPosition = Vector2.new(0, math.max(0, self.dirtLogFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_clearPnbLogUI()
    for _, row in ipairs(self.pnbLogRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.pnbLogRows)
end

function GUI:_appendPnbLogRow(entry)
    if not self.pnbLogFrame or not self.pnbLogFrame.Parent then return end
    self._pnbLogSeq = (self._pnbLogSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._pnbLogSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] [%s] %s", entry.time, entry.status, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.pnbLogFrame)

    table.insert(self.pnbLogRows, lbl)
    if #self.pnbLogRows > 150 then
        local old = table.remove(self.pnbLogRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.pnbLogFrame and self.pnbLogFrame.Parent then
            self.pnbLogFrame.CanvasPosition = Vector2.new(0, math.max(0, self.pnbLogFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_appendLogRow(entry)
    if not self.logFrame or not self.logFrame.Parent then return end
    self._logSeq = (self._logSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._logSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] [%s] %s", entry.time, entry.status, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.logFrame)

    table.insert(self.logRows, lbl)
    if #self.logRows > 150 then
        local old = table.remove(self.logRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.logFrame and self.logFrame.Parent then
            self.logFrame.CanvasPosition = Vector2.new(0, math.max(0, self.logFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_clearShopLogUI()
    for _, row in ipairs(self.shopLogRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.shopLogRows)
end

function GUI:_appendShopLogRow(entry)
    if not self.shopLogFrame or not self.shopLogFrame.Parent then return end
    self._shopLogSeq = (self._shopLogSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._shopLogSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] [%s] %s (#%d | %s) - %s",
            entry.time, entry.status, entry.itemName, entry.itemId, entry.priceText, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.shopLogFrame)

    table.insert(self.shopLogRows, lbl)
    if #self.shopLogRows > 150 then
        local old = table.remove(self.shopLogRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.shopLogFrame and self.shopLogFrame.Parent then
            self.shopLogFrame.CanvasPosition = Vector2.new(0, math.max(0, self.shopLogFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_clearRotLogUI()
    for _, row in ipairs(self.rotLogRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.rotLogRows)
end

function GUI:_appendRotLogRow(entry)
    if not self.rotLogFrame or not self.rotLogFrame.Parent then return end
    self._rotLogSeq = (self._rotLogSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._rotLogSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] %s", entry.time, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.rotLogFrame)

    table.insert(self.rotLogRows, lbl)
    if #self.rotLogRows > 150 then
        local old = table.remove(self.rotLogRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.rotLogFrame and self.rotLogFrame.Parent then
            self.rotLogFrame.CanvasPosition = Vector2.new(0, math.max(0, self.rotLogFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_refreshTabDots()
    local flags = {
        ["AUTO FISHING"] = self.fishing and self.fishing.running,
        ["AUTO BUYSHOP"] = self.buyShop and self.buyShop.running,
        ["AUTO ROTASI"] = self.rotation and self.rotation.running,
        ["AUTO PNB"] = self.autoPNB and self.autoPNB.running,
        ["AUTO DIRTFARM"] = self.autoDirt and self.autoDirt.running,
    }
    for id, dot in pairs(self._tabDots or {}) do
        local on = flags[id] == true
        dot.BackgroundColor3 = on and THEME.Success or THEME.TextMuted
        dot.BackgroundTransparency = on and 0 or 0.5
    end
end

function GUI:refreshAllControls()
    for _, fn in ipairs(self.refreshCallbacks) do
        pcall(fn)
    end
end

function GUI:refreshMonitor()
    if not self._alive or not self.mainFrame or not self.mainFrame.Parent then
        return
    end

    if self.activeTab == "AUTO FISHING" then
        local snap = self.fishing:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  STATE: " .. tostring(snap.currentState)
        end

        local m = self.monitorLabels
        if m.autoFishingStatus then
            m.autoFishingStatus.Text = snap.autoFishingStatus
            m.autoFishingStatus.TextColor3 = (snap.autoFishingStatus == "ON") and THEME.Success
                or (snap.autoFishingStatus == "PAUSED" and THEME.Warning or THEME.TextSub)
        end
        if m.currentState then m.currentState.Text = snap.currentState end
        if m.currentActivity then m.currentActivity.Text = snap.currentActivity end
        if m.biteStatus then
            m.biteStatus.Text = snap.biteStatus
            m.biteStatus.TextColor3 = (snap.biteStatus == "BITE DETECTED") and THEME.Success or THEME.Text
        end
        if m.rodStatus then m.rodStatus.Text = snap.rodStatus end
        if m.baitStatus then m.baitStatus.Text = snap.baitStatus end
        if m.connectionStatus then m.connectionStatus.Text = snap.connectionStatus end
        if m.sessionDuration then m.sessionDuration.Text = formatDuration(snap.sessionDurationSec) end
        if m.totalAttempts then m.totalAttempts.Text = tostring(snap.totalAttempts) end
        if m.successfulSessions then m.successfulSessions.Text = tostring(snap.successfulSessions) end
        if m.failedSessions then m.failedSessions.Text = tostring(snap.failedSessions) end
        if m.errorCounter then
            m.errorCounter.Text = tostring(snap.errorCounter)
            m.errorCounter.TextColor3 = (snap.errorCounter > 0) and THEME.Danger or THEME.Success
        end
    elseif self.activeTab == "AUTO BUYSHOP" and self.buyShop then
        local snap = self.buyShop:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  SHOP: " .. tostring(snap.autoBuyShopStatus)
        end

        local sm = self.shopMonitorLabels
        if sm.autoBuyShopStatus then
            sm.autoBuyShopStatus.Text = snap.autoBuyShopStatus
            sm.autoBuyShopStatus.TextColor3 = (snap.autoBuyShopStatus == "ON") and THEME.Success
                or (snap.autoBuyShopStatus == "PAUSED" and THEME.Warning or THEME.TextSub)
        end
        if sm.currentItem then sm.currentItem.Text = snap.currentItem end
        if sm.currentItemId then sm.currentItemId.Text = tostring(snap.currentItemId) end
        if sm.purchaseStatus then sm.purchaseStatus.Text = snap.purchaseStatus end
        if sm.totalSelected then sm.totalSelected.Text = tostring(snap.totalSelected) end
        if sm.totalPurchased then sm.totalPurchased.Text = tostring(snap.totalPurchased) end
        if sm.totalFailed then
            sm.totalFailed.Text = tostring(snap.totalFailed)
            sm.totalFailed.TextColor3 = (snap.totalFailed > 0) and THEME.Danger or THEME.Text
        end
        if sm.totalSkipped then sm.totalSkipped.Text = tostring(snap.totalSkipped) end
        if sm.currentCurrency then sm.currentCurrency.Text = snap.currentCurrency end
        if sm.totalSpending then sm.totalSpending.Text = snap.totalSpending end
    elseif self.activeTab == "AUTO ROTASI" and (self.rotation or self.rotMonitor) then
        local snap = self.rotation and self.rotation:getLiveSnapshot() or self.rotMonitor:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  ROTASI: " .. tostring(snap.currentState)
        end

        local rm = self.rotMonitorLabels
        if rm.connectStatus then
            rm.connectStatus.Text = snap.connectStatus or "-"
            rm.connectStatus.TextColor3 = string.find(tostring(snap.connectStatus), "Connected", 1, true) and THEME.Success or THEME.Danger
        end
        if rm.worldSectionCurrentWorld then rm.worldSectionCurrentWorld.Text = snap.currentWorld or "-" end
        if rm.movementStatus then rm.movementStatus.Text = snap.movementStatus or "Idle" end
        if rm.currentState then
            rm.currentState.Text = snap.currentState
            rm.currentState.TextColor3 = (snap.rotationStatus == "ON") and THEME.Success
                or (snap.rotationStatus == "PAUSED" and THEME.Warning or THEME.Text)
        end
        if rm.currentActivity then rm.currentActivity.Text = snap.currentActivity end
        if rm.currentWorld then rm.currentWorld.Text = snap.currentWorld end
        if rm.playerPos then rm.playerPos.Text = snap.playerPos or "-, -" end
        if rm.currentBlockCount then rm.currentBlockCount.Text = tostring(snap.currentBlockCount) end
        if rm.currentSeedCount then rm.currentSeedCount.Text = tostring(snap.currentSeedCount) end
        if rm.readyPlants then rm.readyPlants.Text = tostring(snap.readyPlants or 0) end
        if rm.emptyPlantTiles then rm.emptyPlantTiles.Text = tostring(snap.emptyPlantTiles or 0) end
        if rm.worldObjects then rm.worldObjects.Text = tostring(snap.worldObjects or 0) end
        if rm.harvestedCount then rm.harvestedCount.Text = tostring(snap.harvestedCount) end
        if rm.pnbCount then rm.pnbCount.Text = tostring(snap.pnbCount) end
        if rm.plantedCount then rm.plantedCount.Text = tostring(snap.plantedCount) end
        if rm.collectedCount then rm.collectedCount.Text = tostring(snap.collectedCount or 0) end
        if rm.runtime then rm.runtime.Text = formatDuration(snap.runtimeSec or 0) end
        if rm.lastError then
            rm.lastError.Text = snap.lastError
            rm.lastError.TextColor3 = (snap.lastError ~= "None") and THEME.Danger or THEME.Success
        end
    elseif self.activeTab == "AUTO PNB" and self.autoPNB then
        local snap = self.autoPNB:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  PNB: " .. tostring(snap.state)
        end

        local pm = self.pnbMonitorLabels
        if pm.indSelected then pm.indSelected.Text = string.format("%d", (snap.putSelectedCount or 0) + (snap.breakSelectedCount or 0)) end
        if pm.indPut then pm.indPut.Text = tostring(snap.putSelectedCount or 0) end
        if pm.indBreak then pm.indBreak.Text = tostring(snap.breakSelectedCount or 0) end
        if pm.indPos then pm.indPos.Text = snap.charPos or "-, -" end
        if pm.indState then
            pm.indState.Text = snap.state or "IDLE"
            pm.indState.TextColor3 = (snap.pnbStatus == "ON") and GRID_COLORS.Selected
                or (snap.pnbStatus == "PAUSED" and THEME.Warning or (snap.state == "ERROR" and THEME.Danger or THEME.Text))
        end
        if pm.activeBlockBanner then
            pm.activeBlockBanner.Text = snap.activeBlockLabel or "Block: -"
            pm.activeBlockBanner.TextColor3 = ((snap.activeBlockCount or 0) > 0) and THEME.Success or THEME.Warning
        end

        if pm.pnbStatus then
            pm.pnbStatus.Text = snap.pnbStatus
            pm.pnbStatus.TextColor3 = (snap.pnbStatus == "ON") and GRID_COLORS.Selected
                or (snap.pnbStatus == "PAUSED" and THEME.Warning or THEME.TextSub)
        end
        if pm.autoMagnetStatus then
            pm.autoMagnetStatus.Text = snap.magnetStatus
            pm.autoMagnetStatus.TextColor3 = (snap.magnetStatus == "COLLECTING") and THEME.Accent
                or (snap.magnetStatus == "ON" and GRID_COLORS.Selected or THEME.TextSub)
        end
        if pm.putStatus then pm.putStatus.Text = snap.putStatus or "-" end
        if pm.breakStatus then pm.breakStatus.Text = snap.breakStatus or "-" end
        if pm.gridSelectionStatus then pm.gridSelectionStatus.Text = snap.gridSelectionStatus or "-" end
        if pm.currentGridPos then pm.currentGridPos.Text = snap.currentGridPos or "-" end
        if pm.totalPlaced then pm.totalPlaced.Text = tostring(snap.totalPlaced or 0) end
        if pm.totalBroken then pm.totalBroken.Text = tostring(snap.totalBroken or 0) end
        if pm.collectedSeeds then pm.collectedSeeds.Text = tostring(snap.collectedSeeds or 0) end
        if pm.collectedBlocks then pm.collectedBlocks.Text = tostring(snap.collectedBlocks or 0) end
        if pm.collectedGems then pm.collectedGems.Text = tostring(snap.collectedGems or 0) end
        if pm.totalItemsCollected then pm.totalItemsCollected.Text = tostring(snap.totalCollected or 0) end
        if pm.pickupSuccess then pm.pickupSuccess.Text = tostring(snap.pickupSuccess or 0) end
        if pm.pickupFailed then
            pm.pickupFailed.Text = tostring(snap.pickupFailed or 0)
            pm.pickupFailed.TextColor3 = ((snap.pickupFailed or 0) > 0) and THEME.Warning or THEME.Text
        end
        if pm.pickupOutOfRange then pm.pickupOutOfRange.Text = tostring(snap.pickupOutOfRange or 0) end
        if pm.bankStatus then pm.bankStatus.Text = snap.bankStatus or "-" end
        if pm.bankSeed then pm.bankSeed.Text = snap.bankSeedText or "-" end
        if pm.bankTotal then pm.bankTotal.Text = snap.bankTotal or "-" end
        if pm.takeStatus then pm.takeStatus.Text = snap.takeStatus or "-" end
        if pm.takeBlock then pm.takeBlock.Text = snap.takeBlockText or "-" end
        if pm.takeTotal then pm.takeTotal.Text = snap.takeTotal or "-" end
        if pm.currentInventory then pm.currentInventory.Text = snap.currentInventory or "-" end
        if pm.activity then pm.activity.Text = snap.activity or "-" end
        if pm.runtime then pm.runtime.Text = formatDuration(snap.runtimeSec or 0) end
        if pm.lastError then
            pm.lastError.Text = snap.lastError or "None"
            pm.lastError.TextColor3 = (snap.lastError and snap.lastError ~= "None") and THEME.Danger or THEME.Success
        end

        if type(self._refreshPnbGridUI) == "function" then
            self._refreshPnbGridUI()
        end
    elseif self.activeTab == "AUTO DIRTFARM" and self.autoDirt then
        local snap = self.autoDirt:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  DIRT: " .. tostring(snap.state)
        end

        local dm = self.dirtMonitorLabels
        if dm.dirtStatus then
            dm.dirtStatus.Text = snap.dirtStatus
            dm.dirtStatus.TextColor3 = (snap.dirtStatus == "ON") and GRID_COLORS.Selected
                or (snap.dirtStatus == "PAUSED" and THEME.Warning or THEME.TextSub)
        end
        if dm.state then
            dm.state.Text = tostring(snap.state)
            dm.state.TextColor3 = (snap.state == "ERROR") and THEME.Danger or THEME.Text
        end
        if dm.floorText then dm.floorText.Text = snap.floorText or "-" end
        if dm.planText then dm.planText.Text = snap.planText or "-" end
        if dm.blockText then dm.blockText.Text = snap.blockText or "-" end
        if dm.posText then dm.posText.Text = snap.posText or "-" end
        if dm.dug then dm.dug.Text = tostring(snap.dug or 0) end
        if dm.filled then dm.filled.Text = tostring(snap.filled or 0) end
        if dm.swept then dm.swept.Text = tostring(snap.swept or 0) end
        if dm.runtime then dm.runtime.Text = formatDuration(snap.runtimeSec or 0) end
        if dm.activity then dm.activity.Text = snap.activity or "-" end
        if dm.lastError then
            dm.lastError.Text = snap.lastError or "None"
            dm.lastError.TextColor3 = (snap.lastError and snap.lastError ~= "None") and THEME.Danger or THEME.Success
        end
    end
end

function GUI:destroy()
    self._alive = false
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)

    for _, conn in ipairs(self.connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(self.connections)

    if self.screenGui then
        pcall(function() self.screenGui:Destroy() end)
        self.screenGui = nil
    end
end

return GUI
end

-- Entry Point
return (function()
-- Main.luau
-- Initialization, Module Registration, Lifecycle Guard, and Main Controller
-- for RajaSHub (Auto Fishing + Auto BuyShop + Auto Rotasi) (Growblox Edition).

local ActivityLogger = __require("ActivityLogger")
local PurchaseLogger = __require("PurchaseLogger")
local ErrorHandler = __require("ErrorHandler")
local StateManager = __require("StateManager")
local AccountManager = __require("AccountManager")
local ConfigManager = __require("ConfigManager")
local ClientAdapter = __require("ClientAdapter")
local ShopAdapter = __require("ShopAdapter")
local ShopScanner = __require("ShopScanner")
local PurchaseManager = __require("PurchaseManager")
local AutoBuyShop = __require("AutoBuyShop")
local AutoBait = __require("AutoBait")
local AutoCast = __require("AutoCast")
local AutoHook = __require("AutoHook")
local AutoReel = __require("AutoReel")
local AutoReconnect = __require("AutoReconnect")
local AutoFishing = __require("AutoFishing")
local RotationConfig = __require("RotationConfig")
local RotationStateManager = __require("RotationStateManager")
local RotationMonitor = __require("RotationMonitor")
local GridFarmConfig = __require("GridFarmConfig")
local AutoMagnet = __require("AutoMagnet")
local AutoRotation = __require("AutoRotation")
local AutoPNB = __require("AutoPNB")
local AutoDirtFarm = __require("AutoDirtFarm")
local GUI = __require("GUI")

local GlobalEnv = _G
if type(getgenv) == "function" then
    local ok, env = pcall(getgenv)
    if ok and type(env) == "table" then
        GlobalEnv = env
    end
end

-- Safely tear down any previous instance before initializing a new one
if type(GlobalEnv.__RajaSHub) == "table" then
    local prev = GlobalEnv.__RajaSHub
    if type(prev.Cleanup) == "function" then
        pcall(prev.Cleanup)
    end
    GlobalEnv.__RajaSHub = nil
    task.wait(0.08)
end

local logger = ActivityLogger.new()
local purchaseLogger = PurchaseLogger.new()
local rotationLogger = ActivityLogger.new()
local pnbLogger = ActivityLogger.new()
local dirtLogger = ActivityLogger.new()
local errorHandler = ErrorHandler.new(logger)
local stateManager = StateManager.new(logger, errorHandler)
local rotationStateManager = RotationStateManager.new(rotationLogger, errorHandler)
local accountManager = AccountManager.new()
local configManager = ConfigManager.new(accountManager, logger, errorHandler)
local adapter = ClientAdapter.new(logger, errorHandler)
local shopAdapter = ShopAdapter.new(adapter, errorHandler)

local okConnect, errConnect = adapter:connect()
if not okConnect then
    errorHandler:report(errorHandler.CODES.API_UNAVAILABLE, errConnect, { critical = true })
else
    logger:log("INIT", "Growblox ClientAdapter connected (" .. accountManager:getUsername() .. ")")
end

local okShopConn, errShopConn = shopAdapter:connect()
if not okShopConn then
    purchaseLogger:log("WARN", "-", 0, "-", "Shop API not ready yet: " .. tostring(errShopConn))
end

-- Load per-account config automatically at startup
configManager:load()

local shopScanner = ShopScanner.new(shopAdapter, purchaseLogger)
if shopAdapter:isShopApiReady() then
    shopScanner:scan()
end

local purchaseManager = PurchaseManager.new(shopAdapter, shopScanner, configManager, purchaseLogger, errorHandler)
local autoBuyShop = AutoBuyShop.new({
    adapter = shopAdapter,
    scanner = shopScanner,
    purchaseManager = purchaseManager,
    config = configManager,
    account = accountManager,
    logger = purchaseLogger,
    errorHandler = errorHandler,
})
autoBuyShop:bindEvents()

local autoBait = AutoBait.new(adapter, configManager, logger, errorHandler)
local autoCast = AutoCast.new(adapter, stateManager, logger, errorHandler)
local autoHook = AutoHook.new(adapter, logger, errorHandler)
local autoReel = AutoReel.new(adapter, configManager, logger, errorHandler)
local autoReconnect = AutoReconnect.new(adapter, configManager, accountManager, logger, errorHandler)

local autoFishing = AutoFishing.new({
    adapter = adapter,
    state = stateManager,
    config = configManager,
    account = accountManager,
    logger = logger,
    errorHandler = errorHandler,
    autoCast = autoCast,
    autoHook = autoHook,
    autoReel = autoReel,
    autoBait = autoBait,
    autoReconnect = autoReconnect,
})

local rotationConfig = RotationConfig.new(configManager, adapter)
local gridConfig = GridFarmConfig.new(configManager, adapter)
local autoMagnet = AutoMagnet.new({
    adapter = adapter,
    config = configManager,
    logger = pnbLogger,
    errorHandler = errorHandler,
})
local rotationMonitor = RotationMonitor.new(adapter, rotationConfig, rotationStateManager)
local autoRotation = AutoRotation.new({
    adapter = adapter,
    inventoryAdapter = adapter,
    worldAdapter = adapter,
    rotConfig = rotationConfig,
    gridConfig = gridConfig,
    autoMagnet = autoMagnet,
    rotState = rotationStateManager,
    monitor = rotationMonitor,
    config = configManager,
    account = accountManager,
    logger = rotationLogger,
    errorHandler = errorHandler,
})
local autoPNB = AutoPNB.new({
    adapter = adapter,
    gridConfig = gridConfig,
    autoMagnet = autoMagnet,
    rotation = autoRotation,
    config = configManager,
    account = accountManager,
    logger = pnbLogger,
    errorHandler = errorHandler,
})

local autoDirt = AutoDirtFarm.new({
    adapter = adapter,
    config = configManager,
    autoMagnet = autoMagnet,
    rotation = autoRotation,
    autoPNB = autoPNB,
    logger = dirtLogger,
    errorHandler = errorHandler,
})
autoPNB.dirtFarm = autoDirt
autoRotation.dirtFarm = autoDirt

local session = {
    Version = "2.7.0",
    Account = accountManager,
    Config = configManager,
    State = stateManager,
    RotationState = rotationStateManager,
    Logger = logger,
    PurchaseLogger = purchaseLogger,
    RotationLogger = rotationLogger,
    PNBLogger = pnbLogger,
    DirtLogger = dirtLogger,
    ErrorHandler = errorHandler,
    Adapter = adapter,
    ShopAdapter = shopAdapter,
    ShopScanner = shopScanner,
    PurchaseManager = purchaseManager,
    BuyShop = autoBuyShop,
    Fishing = autoFishing,
    RotationConfig = rotationConfig,
    GridConfig = gridConfig,
    AutoMagnet = autoMagnet,
    RotationMonitor = rotationMonitor,
    Rotation = autoRotation,
    AutoPNB = autoPNB,
    AutoDirt = autoDirt,
    GUI = nil,
}

function session.Cleanup()
    pcall(function() autoFishing:cleanup() end)
    pcall(function() autoBuyShop:cleanup() end)
    pcall(function() autoDirt:cleanup() end)
    pcall(function() autoPNB:cleanup() end)
    pcall(function() autoMagnet:cancel() end)
    pcall(function() autoMagnet:stopAuto("PNB"); autoMagnet:stopAuto("ROT") end)
    pcall(function() autoRotation:cleanup() end)
    if session.GUI then
        pcall(function() session.GUI:destroy() end)
    end
    pcall(function() shopAdapter:cleanup() end)
    pcall(function() adapter:cleanup() end)
    if GlobalEnv.__RajaSHub == session then
        GlobalEnv.__RajaSHub = nil
    end
end

local gui = GUI.new({
    fishing = autoFishing,
    autoBait = autoBait,
    adapter = adapter,
    buyShop = autoBuyShop,
    shopScanner = shopScanner,
    shopAdapter = shopAdapter,
    purchaseLogger = purchaseLogger,
    rotation = autoRotation,
    rotConfig = rotationConfig,
    rotMonitor = rotationMonitor,
    rotationLogger = rotationLogger,
    autoPNB = autoPNB,
    gridConfig = gridConfig,
    autoMagnet = autoMagnet,
    pnbLogger = pnbLogger,
    autoDirt = autoDirt,
    dirtLogger = dirtLogger,
    config = configManager,
    account = accountManager,
    logger = logger,
    errorHandler = errorHandler,
    onClose = session.Cleanup,
})
session.GUI = gui

GlobalEnv.__RajaSHub = session

local okGui, errGui = gui:mount()
if not okGui then
    errorHandler:report(errorHandler.CODES.RUNTIME_ERROR, "GUI mount failed: " .. tostring(errGui), { critical = true })
else
    logger:log("INIT", "5-Tab GUI mounted (AUTO FISHING | AUTO BUYSHOP | AUTO ROTASI | AUTO PNB | AUTO DIRTFARM)")
end
return session
end)()
