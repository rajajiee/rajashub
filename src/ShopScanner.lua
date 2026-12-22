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
