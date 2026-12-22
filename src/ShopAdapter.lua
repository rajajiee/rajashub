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
