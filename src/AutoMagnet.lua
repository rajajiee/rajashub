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
