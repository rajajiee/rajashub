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
