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
