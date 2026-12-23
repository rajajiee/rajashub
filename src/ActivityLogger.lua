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
