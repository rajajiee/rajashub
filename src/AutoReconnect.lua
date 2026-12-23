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
