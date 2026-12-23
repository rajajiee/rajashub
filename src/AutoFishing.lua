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
