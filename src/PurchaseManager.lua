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
