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
