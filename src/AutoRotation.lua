-- AutoRotation.luau
-- Independent Automated Farm Rotation Controller (HARVEST -> PNB -> PLANT -> HARVEST).
-- Uses only verified Growblox ClientAdapter APIs and safe walk/jump pathfinding.

local AutoRotation = {}
AutoRotation.__index = AutoRotation

function AutoRotation.new(deps)
    local self = setmetatable({}, AutoRotation)
    self.adapter = deps.adapter
    self.inventoryAdapter = deps.inventoryAdapter or deps.adapter
    self.worldAdapter = deps.worldAdapter or deps.adapter
    self.rotConfig = deps.rotConfig
    self.gridConfig = deps.gridConfig
    self.autoMagnet = deps.autoMagnet
    self.rotState = deps.rotState
    self.monitor = deps.monitor
    self.config = deps.config
    self.account = deps.account
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler

    self.running = false
    self.paused = false
    self._runToken = 0
    self._consecutiveErrors = 0
    self._harvestEnd = false
    self._pnbEnd = false
    self._lastMoveTargetKey = ""

    -- Multi-world rotation (mengikuti Hansel): daftar world dikerjakan berurutan.
    self._worldIndex = 1
    self._skipWorldRequested = false
    self._failedVisits = 0
    self._progressTick = 0
    self._lapStartTick = 0
    self._harvestedTiles = {}   -- tile bekas panen di world ini (di-replant lebih dulu)
    self._justPnb = false       -- selesai PNB -> replant dulu sebelum panen lagi

    self._plantSlotCacheWorld = ""
    self._plantSlotCacheW = 0
    self._plantSlotCacheH = 0
    self._plantSlotCacheAt = 0
    self._plantSlotCache = {}

    self._unsubs = {}
    return self
end

function AutoRotation:_bindEvents()
    self:_unbindEvents()
    table.insert(self._unsubs, self.adapter:on("WorldClosed", function(reason)
        if not self.running then return end
        local msg = "WorldClosed: " .. tostring(reason or "Disconnected")
        self:_log("WARN", msg)
        self.monitor:setLastError(msg)
        self.monitor:setConnectStatus("Disconnected")
        self:_invalidatePlantCache()
        if self.rotConfig:get("rotationStopOnWorldDisconnect") == true then
            self:stop("World disconnected: " .. tostring(reason or "Closed"))
        end
    end))
    table.insert(self._unsubs, self.adapter:on("ConnectionChanged", function(kind, msg)
        if not self.running then return end
        local detail = tostring(kind) .. ": " .. tostring(msg)
        self:_log("ERROR", "CONNECTION LOST - " .. detail)
        self.monitor:setLastError(detail)
        self.monitor:setConnectStatus("Disconnected")
        if self.rotConfig:get("rotationStopOnWorldDisconnect") == true then
            self:stop("Connection lost: " .. detail)
        end
    end))
    table.insert(self._unsubs, self.adapter:on("InventoryChanged", function()
        self.monitor:invalidateInventoryCache()
    end))
end

function AutoRotation:_unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
end

function AutoRotation:_log(status, message)
    if self.logger then
        self.logger:log(status, message)
    end
end

function AutoRotation:_invalidatePlantCache()
    self._plantSlotCacheAt = 0
    table.clear(self._plantSlotCache)
end

function AutoRotation:_isTokenValid(token)
    return self.running and self._runToken == token
end

function AutoRotation:_getMaxRetries()
    return math.max(1, math.floor(tonumber(self.rotConfig:get("rotationMaxRetries")) or 3))
end

function AutoRotation:_reportError(code, detail, isFatal)
    self._consecutiveErrors = self._consecutiveErrors + 1
    local msg = detail and (tostring(code) .. ": " .. tostring(detail)) or tostring(code)
    self.monitor:setLastError(msg)
    self:_log("ERROR", msg)
    if self.errorHandler then
        self.errorHandler:report(code, detail, { critical = isFatal == true, suppressLog = true })
    end
    local maxErr = self:_getMaxRetries()
    if not isFatal and self._consecutiveErrors >= maxErr then
        local list = self:_getWorldList()
        if #list > 1 and self._failedVisits < #list then
            -- Hansel: error beruntun tidak langsung menghentikan rotasi; lewati world ini, coba world berikutnya.
            self._failedVisits = self._failedVisits + 1
            self._consecutiveErrors = 0
            self._skipWorldRequested = true
            self:_log("WARN", string.format("Terlalu banyak error di %s; lanjut ke world berikutnya (%d/%d)",
                tostring(self:_targetWorld()), self._failedVisits, #list))
            return true
        end
    end
    if isFatal or self._consecutiveErrors >= maxErr then
        local reason = isFatal and msg or ("Repeated errors (" .. tostring(self._consecutiveErrors) .. "/" .. tostring(maxErr) .. "): " .. msg)
        self:stop(reason)
        return false
    end
    return true
end

-- Daftar world rotasi. Kosong -> pakai rotationWorldName (satu world). Keduanya kosong -> world sekarang.
function AutoRotation:_getWorldList()
    local list, seen = {}, {}
    local raw = tostring(self.rotConfig:get("rotationWorldList") or "")
    for token in string.gmatch(raw, "[^,;%s]+") do
        local name = string.upper(token)
        if not seen[name] then
            seen[name] = true
            table.insert(list, name)
        end
    end
    if #list == 0 then
        local single = tostring(self.rotConfig:get("rotationWorldName") or "")
        if single ~= "" then
            table.insert(list, string.upper(single))
        end
    end
    return list
end

function AutoRotation:_targetWorld()
    local list = self:_getWorldList()
    if #list == 0 then
        return ""
    end
    if self._worldIndex < 1 or self._worldIndex > #list then
        self._worldIndex = 1
    end
    return list[self._worldIndex]
end

-- Checkpoint: world ke berapa. Tersimpan di config, berlaku 6 jam; STOP manual menghapusnya.
function AutoRotation:_saveWorldIndex(clear)
    pcall(function()
        self.config:set("rotationWorldIndex", clear and 1 or self._worldIndex)
        self.config:set("rotationWorldIndexAt", clear and 0 or os.time())
    end)
end

function AutoRotation:_markProgress()
    self._progressTick = self._progressTick + 1
    self._consecutiveErrors = 0
    self._failedVisits = 0
end

function AutoRotation:_resetWorldVisitState()
    self._harvestEnd = false
    self._pnbEnd = false
    self._justPnb = false
    self._harvestedTiles = {}
    self:_invalidatePlantCache()
end

-- Pindah ke world berikutnya di daftar. Satu putaran penuh tanpa kemajuan = tunggu sebentar
-- (pohon belum mateng) sebelum memutar lagi. Return true kalau memang pindah.
function AutoRotation:_advanceWorld(reason)
    local list = self:_getWorldList()
    if #list <= 1 then
        return false
    end
    local nextIndex = self._worldIndex + 1
    local wrapped = false
    if nextIndex > #list then
        nextIndex = 1
        wrapped = true
    end
    self._worldIndex = nextIndex
    self:_resetWorldVisitState()
    self:_saveWorldIndex(false)
    self:_log("INFO", string.format("ROTASI -> world %d/%d: %s (%s)", nextIndex, #list, list[nextIndex], tostring(reason or "")))

    if wrapped then
        if self._progressTick == self._lapStartTick then
            self.rotState:setActivity("Satu putaran world tanpa hasil; menunggu pohon mateng...")
            local shouldContinue = self:_makeContinueFn()
            local untilAt = os.clock() + 20
            while os.clock() < untilAt and shouldContinue() do
                task.wait(0.5)
            end
        end
        self._lapStartTick = self._progressTick
    end
    return true
end

function AutoRotation:subscribeMonitor(callback)
    if self.monitor and type(self.monitor.subscribe) == "function" then
        return self.monitor:subscribe(callback)
    end
    return function() end
end

function AutoRotation:getLiveSnapshot()
    if self.monitor then
        return self.monitor:getLiveSnapshot()
    end
    return {
        rotationStatus = self.running and (self.paused and "PAUSED" or "ON") or "OFF",
        currentState = self.rotState:getState(),
        currentActivity = self.rotState:getActivity(),
        currentWorld = self.adapter:getWorldName(),
        connectStatus = "-",
        movementStatus = "Idle",
        playerPos = "-, -",
        currentBlockCount = 0,
        currentSeedCount = 0,
        readyPlants = 0,
        emptyPlantTiles = 0,
        worldObjects = 0,
        harvestedCount = 0,
        pnbCount = 0,
        plantedCount = 0,
        collectedCount = 0,
        runtimeSec = 0,
        lastError = "None",
    }
end

function AutoRotation:start()
    if self.running then
        if self.paused then
            return self:resume()
        end
        return false, "Auto Rotasi already running"
    end

    if self.dirtFarm and self.dirtFarm.running then
        local msg = "Stop Auto DirtFarm first to avoid dual-loop conflict"
        self:_log("WARN", msg)
        return false, msg
    end

    local S = self.rotState.STATES
    self.rotState:transition(S.INITIALIZING, "Checking Growblox Rotation APIs...", true)

    if not self.adapter:isRotationApiReady() then
        local okConn = self.adapter:connect()
        if not okConn or not self.adapter:isRotationApiReady() then
            local err = "Growblox Rotation API unavailable"
            self.monitor:setLastError(err)
            self:_log("ERROR", err)
            self.rotState:transition(S.ERROR, err, true)
            if self.errorHandler then
                self.errorHandler:report(self.errorHandler.CODES.ROTATION_API_UNAVAILABLE, err, { suppressLog = true })
            end
            return false, err
        end
    end

    local okCfg, cfgOrErr = self.rotConfig:validateLiveSetup()
    if not okCfg then
        self.monitor:setLastError(cfgOrErr)
        self:_log("ERROR", tostring(cfgOrErr))
        self.rotState:transition(S.ERROR, tostring(cfgOrErr), true)
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, cfgOrErr, { suppressLog = true })
        end
        return false, cfgOrErr
    end

    self._runToken = self._runToken + 1
    local token = self._runToken
    self.running = true
    self.paused = false
    self._consecutiveErrors = 0
    self._failedVisits = 0
    self._skipWorldRequested = false
    self._lastMoveTargetKey = ""
    self:_resetWorldVisitState()
    self._progressTick = 0
    self._lapStartTick = 0

    -- Lanjut dari world terakhir kalau checkpoint masih baru (6 jam), seperti Resume rotation Hansel.
    self._worldIndex = 1
    local worlds = self:_getWorldList()
    if #worlds > 1 then
        local savedIndex = math.floor(tonumber(self.rotConfig:get("rotationWorldIndex")) or 1)
        local savedAt = tonumber(self.rotConfig:get("rotationWorldIndexAt")) or 0
        if savedIndex >= 1 and savedIndex <= #worlds and savedAt > 0 and (os.time() - savedAt) < 6 * 3600 then
            self._worldIndex = savedIndex
            self:_log("INFO", string.format("Resume rotasi dari world %d/%d: %s", savedIndex, #worlds, worlds[savedIndex]))
        end
    end
    self.monitor:setLastError("None")
    self.monitor:setMovementStatus("Idle")
    self.config:set("rotationEnabled", true)
    self.monitor:setStatusFlags(true, false)

    self:_bindEvents()
    if self.autoMagnet then self.autoMagnet:startAuto("ROT") end
    self:_log("INIT", "AUTO ROTASI STARTED")

    task.spawn(function()
        self:_runLoop(token)
    end)

    return true
end

function AutoRotation:stop(reason)
    if not self.running and self.rotState:getState() == self.rotState.STATES.STOPPED then
        return true
    end
    self._runToken = self._runToken + 1
    self.running = false
    self.paused = false
    self._lastMoveTargetKey = ""
    if reason == nil or string.find(string.lower(tostring(reason)), "stopped via", 1, true) then
        self:_saveWorldIndex(true) -- STOP manual: checkpoint dihapus
    end
    self.adapter:releaseInput()
    self:_unbindEvents()
    if self.autoMagnet then self.autoMagnet:stopAuto("ROT") end
    self.config:set("rotationEnabled", false)
    self.monitor:setMovementStatus("Stopped")
    self.monitor:setStatusFlags(false, false)
    self.rotState:transition(self.rotState.STATES.STOPPED, reason or "Stopped by user", true)
    self:_log("STOP", "AUTO ROTASI STOPPED: " .. tostring(reason or "User stop"))
    return true
end

function AutoRotation:pause()
    if not self.running or self.paused then
        return false
    end
    self.paused = true
    self.adapter:releaseInput()
    self.monitor:setMovementStatus("Paused")
    self.monitor:setStatusFlags(true, true)
    self.rotState:transition(self.rotState.STATES.PAUSED, "Paused by user", true)
    self:_log("PAUSE", "AUTO ROTASI PAUSED")
    return true
end

function AutoRotation:resume()
    if not self.running or not self.paused then
        return false
    end
    local charOk, charErr = self.adapter:isCharacterReady()
    if not charOk then
        self.monitor:setLastError(charErr)
        self:_log("ERROR", "Cannot resume: " .. tostring(charErr))
        return false, charErr
    end
    self.paused = false
    self.monitor:setMovementStatus("Resuming...")
    self.monitor:setStatusFlags(true, false)
    local S = self.rotState.STATES
    local target = self.rotState.lastOperationalState or S.HARVEST
    self.rotState:transition(target, "Resumed in " .. target, true)
    self:_log("RESUME", "AUTO ROTASI RESUMED")
    return true
end

function AutoRotation:reset()
    local wasRunning = self.running
    if wasRunning then
        self:stop("Reset requested by user")
    end
    self._consecutiveErrors = 0
    self._failedVisits = 0
    self._skipWorldRequested = false
    self._worldIndex = 1
    self._lastMoveTargetKey = ""
    self:_resetWorldVisitState()
    self:_saveWorldIndex(true)
    self.monitor:resetStats()
    self.rotState:transition(self.rotState.STATES.IDLE, "Reset complete (Idle)", true)
    self:_log("RESET", "AUTO ROTASI STATUS RESET")
    return true
end

function AutoRotation:_makeContinueFn()
    local token = self._runToken
    return function()
        if token == 0 then
            return true
        end
        return self:_isTokenValid(token) and not self.paused
    end
end

function AutoRotation:_walkToTile(tx, ty, reach, label, shouldContinue)
    local EC = self.errorHandler.CODES
    if self.adapter:isWithinReach(tx, ty, reach) then
        self.monitor:setMovementStatus("In Reach")
        return true, nil
    end

    if self.rotConfig:get("rotationAutoWalk") ~= true then
        self.monitor:setMovementStatus("Auto Walk OFF")
        return false, "Target out of reach (Auto Walk OFF)"
    end

    local tKey = tostring(tx) .. "," .. tostring(ty)
    self._lastMoveTargetKey = tKey
    self.monitor:setMovementStatus(string.format("%s -> (%d,%d)", tostring(label or "Walk"), tx, ty))

    local okWalk, walkErr = self.adapter:findPath(tx, ty, reach, shouldContinue)
    if not okWalk then
        self.monitor:setMovementStatus("Path Failed")
        if walkErr ~= "Cancelled" and self.errorHandler then
            self.errorHandler:report(EC.ROTATION_PATHFIND_FAILED, tostring(walkErr), { suppressLog = true })
        end
        return false, walkErr
    end

    self.monitor:setMovementStatus("Arrived")
    return true, nil
end

function AutoRotation:_ensureWorldAndChar(token, shouldContinue)
    local EC = self.errorHandler.CODES
    if not self.adapter:isRotationApiReady() then
        self:_reportError(EC.ROTATION_API_UNAVAILABLE, "World/Tile/Inventory API missing", true)
        return false
    end

    local targetWorld = self:_targetWorld()
    local curWorld = self.adapter:getWorldName()
    local connOk, connMsg = self.adapter:isWorldConnected()
    self.monitor:setConnectStatus(connOk and ("Connected (" .. curWorld .. ")") or ("Disconnected: " .. tostring(connMsg)))

    if not connOk or (targetWorld ~= "" and string.upper(curWorld) ~= string.upper(targetWorld)) then
        if targetWorld == "" then
            self:_reportError(EC.ROTATION_WORLD_UNAVAILABLE, connMsg or "Not inside a world", false)
            task.wait(1.5)
            return false
        end

        local doorId = tostring(self.rotConfig:get("rotationDoorID") or "")
        if doorId ~= "" then
            self:_log("WARN", string.format("Entering %s (Door ID '%s' stored; Growblox world.enter takes world name only)", targetWorld, doorId))
        else
            self:_log("INFO", "Entering target world: " .. targetWorld)
        end

        self.rotState:setActivity("Entering world " .. targetWorld .. "...")
        local okEnter, enterMsg = self.adapter:enterWorld(targetWorld)
        if not okEnter then
            self:_reportError(EC.ROTATION_WORLD_UNAVAILABLE, enterMsg, false)
            task.wait(2.0)
            return false
        end

        local deadline = os.clock() + 8.0
        local settled = false
        while os.clock() < deadline do
            if not shouldContinue() then return false end
            local cOk = self.adapter:isWorldConnected()
            if cOk and string.upper(self.adapter:getWorldName()) == string.upper(targetWorld) and self.adapter:isRotationApiReady() then
                settled = true
                break
            end
            task.wait(0.25)
        end
        if not settled then
            self:_reportError(EC.ROTATION_WORLD_UNAVAILABLE, "Timed out entering " .. targetWorld, false)
            return false
        end
        self:_resetWorldVisitState()
        self:_saveWorldIndex(false)
        self.monitor:setConnectStatus("Connected (" .. self.adapter:getWorldName() .. ")")
    end

    if not self.adapter.st or not self.adapter.st.inv or type(self.adapter.st.inv.count) ~= "function" then
        self:_reportError(EC.ROTATION_INVENTORY_UNAVAILABLE, "Inventory count API unavailable", true)
        return false
    end

    local charOk, charErr = self.adapter:isCharacterReady()
    if not charOk then
        self:_reportError(EC.ROTATION_CHARACTER_DISCONNECTED, charErr, false)
        task.wait(1.0)
        return false
    end

    if token and not self:_isTokenValid(token) then
        return false
    end
    return true
end

function AutoRotation:_jitterDelaySec(baseMs)
    local base = tonumber(baseMs) or 120
    local jitter = math.random(0, 25)
    return math.max(0.03, (base + jitter) / 1000)
end

function AutoRotation:collectObjects(opts)
    opts = opts or {}
    if self.rotConfig:get("rotationAutoCollect") ~= true and not opts.force then
        return 0
    end
    if not self.adapter:isRotationApiReady() then
        return 0
    end

    -- When Auto Magnet is enabled, delegate to zero-walk, filtered, server-verified magnet collector
    if self.autoMagnet and self.config:get("magnetEnabled") == true then
        local shouldContinue = opts.shouldContinue or self:_makeContinueFn()
        local res = self.autoMagnet:collect({
            force = opts.force,
            reason = opts.reason or "ROTATION",
            shouldContinue = shouldContinue,
            maxStacks = opts.limit or 35,
        })
        if res and (res.pickedAmount or 0) > 0 then
            self.monitor:recordCollected(res.pickedAmount)
        end
        return res and res.pickedStacks or 0
    end

    local EC = self.errorHandler and self.errorHandler.CODES
    local shouldContinue = opts.shouldContinue or self:_makeContinueFn()
    local maxRadius = tonumber(opts.maxRadius) or 4.5
    local limit = tonumber(opts.limit) or 35
    local delaySec = math.max(0, (tonumber(self.rotConfig:get("rotationCollectDelayMs")) or 5) / 1000)

    local okCall, dropsOrErr = pcall(function()
        return self.adapter:getDrops()
    end)
    if not okCall or type(dropsOrErr) ~= "table" then
        if self.errorHandler and EC then
            self.errorHandler:report(EC.ROTATION_COLLECT_FAILED, tostring(dropsOrErr), { suppressLog = true })
        end
        return 0
    end

    local drops = dropsOrErr
    self.monitor:setWorldScanCounts(nil, nil, #drops)
    if #drops == 0 then
        return 0
    end

    local collected = 0
    local seenUid = {}

    for _, d in ipairs(drops) do
        if collected >= limit or not shouldContinue() then
            break
        end
        local uid = d and d.uid
        local dx = d and tonumber(d.x or d.X)
        local dy = d and tonumber(d.y or d.Y)
        local amt = d and (tonumber(d.n) or 0) or 0

        if uid ~= nil and not seenUid[uid] and dx and dy and amt > 0 then
            seenUid[uid] = true
            local ps = self.adapter:getPlayerState()
            if not ps then
                break
            end
            local dist = math.sqrt((dx - ps.px) ^ 2 + (dy - ps.py) ^ 2)
            if dist <= maxRadius then
                if dist > 2.1 and self.rotConfig:get("rotationAutoWalk") == true then
                    self:_walkToTile(math.floor(dx), math.floor(dy), 2.0, "Collect", shouldContinue)
                end
                local okTake, took, takenCount = pcall(function()
                    return self.adapter:takeDrop(d, amt)
                end)
                if okTake and took and (tonumber(takenCount) or 0) > 0 then
                    collected = collected + 1
                    self.monitor:recordCollected(takenCount)
                end
                if delaySec > 0 then
                    task.wait(delaySec)
                end
            end
        end
    end

    if collected > 0 then
        self:_log("INFO", string.format("AUTO COLLECT: Picked %d drop stack(s)", collected))
    end
    return collected
end

function AutoRotation:_findRipeTrees(seedId)
    local list = {}
    local trees = self.adapter:getTrees()
    local w, h = self.adapter:getWorldDimensions()
    if not trees or w <= 0 or h <= 0 then
        self.monitor:setWorldScanCounts(0, nil, nil)
        return list
    end

    -- Full-world scan across all valid tiles (0..w-1, 0..h-1)
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local tree = trees[y * w + x]
            if tree ~= nil then
                local fg = self.adapter:getTileFg(x, y) or 0
                if (seedId <= 0 or fg == seedId) and self.adapter:isTreeRipe(x, y) then
                    table.insert(list, { x = x, y = y })
                end
            end
        end
    end

    if #list > 1 then
        -- Zigzag dari atas (seperti Hansel): baris genap kiri->kanan, baris ganjil kanan->kiri.
        table.sort(list, function(a, b)
            if a.y ~= b.y then return a.y < b.y end
            if a.y % 2 == 0 then return a.x < b.x end
            return a.x > b.x
        end)
    end
    self.monitor:setWorldScanCounts(#list, nil, nil)
    return list
end

function AutoRotation:_getPlantableSlots(shouldContinue)
    local worldName = self.adapter:getWorldName()
    local w, h = self.adapter:getWorldDimensions()
    local now = os.clock()
    local scanInterval = math.max(0.5, (tonumber(self.rotConfig:get("rotationScanDelayMs")) or 100) / 1000 * 10)

    if self._plantSlotCacheWorld ~= worldName
        or self._plantSlotCacheW ~= w
        or self._plantSlotCacheH ~= h
        or (now - self._plantSlotCacheAt) > math.max(4.0, scanInterval) then
        local slots = {}
        if w > 0 and h > 2 then
            local minX = (w >= 4) and 1 or 0
            local maxX = (w >= 4) and (w - 2) or (w - 1)
            for y = 1, h - 2 do
                for x = minX, maxX do
                    local belowFg = self.adapter:getTileFg(x, y + 1) or 0
                    -- Growtopia/Growblox base rule: empty fg above non-empty even foreground block supporting plants
                    if belowFg > 0 and (belowFg % 2 == 0)
                        and (self.adapter:isPlatform(x, y + 1) or self.adapter:isSolid(x, y + 1))
                        and not self.adapter:isHazard(x, y + 1)
                        and not self.adapter:isProtectedTile(x, y)
                        and self.adapter:canEdit(x, y, true) then
                        table.insert(slots, { x = x, y = y })
                    end
                end
                if y % 15 == 0 then
                    task.wait()
                    if shouldContinue and not shouldContinue() then
                        return {}
                    end
                end
            end
        end
        self._plantSlotCacheWorld = worldName
        self._plantSlotCacheW = w
        self._plantSlotCacheH = h
        self._plantSlotCacheAt = os.clock()
        self._plantSlotCache = slots
    end

    local empty = {}
    for _, s in ipairs(self._plantSlotCache) do
        if (self.adapter:getTileFg(s.x, s.y) or 0) == 0 and not self.adapter:getTreeAt(s.x, s.y) then
            table.insert(empty, s)
        end
    end
    self.monitor:setWorldScanCounts(nil, #empty, nil)
    return empty
end

function AutoRotation:harvest(shouldContinue)
    shouldContinue = shouldContinue or self:_makeContinueFn()
    local EC = self.errorHandler.CODES
    local blockId = math.floor(tonumber(self.rotConfig:get("rotationBlockID")) or 0)
    local seedId = self.rotConfig:resolveSeedId()
    local maxBlock = tonumber(self.rotConfig:get("rotationMaxBlock")) or 180
    local targetSeed = tonumber(self.rotConfig:get("rotationTargetSeed")) or 40
    local pnbOn = self.rotConfig:get("rotationPNBEnabled") == true
    local plantOn = self.rotConfig:get("rotationPlantEnabled") == true
    local collectAfterHarvest = self.rotConfig:get("rotationCollectAfterHarvest") == true

    self:_log("INFO", "HARVEST STARTED")
    local ripe = self:_findRipeTrees(seedId)
    if #ripe == 0 then
        self._harvestEnd = true
        self.rotState:setActivity("No ripe trees found")
        self:_log("INFO", "HARVEST COMPLETED (0 ripe)")
        return true
    end

    local range = self.adapter:getPunchRange()
    for _, tree in ipairs(ripe) do
        if not shouldContinue() then return false end

        local blockCnt, seedCnt = self.monitor:getCounts(true)
        if pnbOn and blockId > 0 and blockCnt >= maxBlock then
            self:_log("INFO", string.format("BLOCK THRESHOLD REACHED (%d/%d)", blockCnt, maxBlock))
            self.rotState:setActivity(string.format("Blocks %d >= %d; switching to PNB", blockCnt, maxBlock))
            return true
        end
        if plantOn and seedId > 0 and seedCnt >= targetSeed and #self:_getPlantableSlots(shouldContinue) > 0 then
            self.rotState:setActivity(string.format("Seeds %d >= %d; switching to PLANT", seedCnt, targetSeed))
            return true
        end

        if self.adapter:isTreeRipe(tree.x, tree.y) then
            self.rotState:setActivity(string.format("Harvesting (%d, %d)...", tree.x, tree.y))
            local okWalk, walkErr = self:_walkToTile(tree.x, tree.y, range, "Harvest", shouldContinue)
            if not okWalk then
                if walkErr == "Cancelled" then return false end
                self:_log("WARN", string.format("Skipped tree (%d,%d): %s", tree.x, tree.y, tostring(walkErr)))
                continue
            end

            local okHit, hitErr = self.adapter:hitTile(tree.x, tree.y)
            if not okHit then
                if not self:_reportError(EC.ROTATION_HARVEST_FAILED, "Harvest hit failed: " .. tostring(hitErr), false) then
                    return false
                end
                continue -- lewati pohon ini, lanjut yang lain
            end
            task.wait(self:_jitterDelaySec(self.rotConfig:get("rotationHarvestDelayMs")))

            if not self.adapter:isTreeRipe(tree.x, tree.y) then
                self.monitor:recordHarvest(1)
                self:_markProgress()
                if #self._harvestedTiles < 3000 then
                    table.insert(self._harvestedTiles, { x = tree.x, y = tree.y })
                end
                if collectAfterHarvest then
                    self:collectObjects({ maxRadius = 3.5, limit = 12, shouldContinue = shouldContinue })
                end
            end
        end
    end

    if collectAfterHarvest then
        self:collectObjects({ maxRadius = 4.5, limit = 30, shouldContinue = shouldContinue })
    end
    self._harvestEnd = (#self:_findRipeTrees(seedId) == 0)
    self:_log("INFO", "HARVEST COMPLETED")
    return true
end

function AutoRotation:_ensurePnbPosition(shouldContinue)
    local targetX = math.floor(tonumber(self.rotConfig:get("rotationPNBStartX")) or 3)
    local targetY = math.floor(tonumber(self.rotConfig:get("rotationPNBStartY")) or 1)
    local w, h = self.adapter:getWorldDimensions()
    if targetX < 0 or targetX >= w or targetY < 0 or targetY >= h then
        return false, string.format("PNB start tile (%d,%d) out of world bounds", targetX, targetY)
    end
    local fx, fy = self.adapter:getFeetTile()
    if fx == targetX and fy == targetY then
        return true, nil
    end
    self.rotState:setActivity(string.format("Walking to PNB pos (%d, %d)...", targetX, targetY))
    return self:_walkToTile(targetX, targetY, 0.55, "PNB Pos", shouldContinue)
end

function AutoRotation:_getPnbTiles(mode)
    local fx, fy = self.adapter:getFeetTile()
    if not fx or not fy then
        return {}, "Player feet tile unavailable"
    end

    local w, h = self.adapter:getWorldDimensions()
    local isBreak = (string.upper(tostring(mode or "")) == "BREAK")
    local range = isBreak and self.adapter:getPunchRange() or self.adapter:getBuildRange()

    -- If Custom Grid Farm is enabled and configured, resolve strictly from PUT or BREAK grid
    if self.gridConfig and self.config:get("pnbUseCustomGrid") == true then
        local gridMode = isBreak and "BREAK" or "PUT"
        local offsets = self.gridConfig:getSelectedOffsets(gridMode, fx, fy, false)
        if #offsets > 0 then
            local customTargets = {}
            for _, o in ipairs(offsets) do
                local tx, ty = o.wx, o.wy
                if tx and ty and tx >= 0 and tx < w and ty >= 0 and ty < h then
                    if not self.adapter:isProtectedTile(tx, ty)
                        and self.adapter:canEdit(tx, ty, not isBreak)
                        and (isBreak or not self.adapter:overlapsPlayer(tx, ty))
                        and self.adapter:isWithinReach(tx, ty, range) then
                        table.insert(customTargets, { x = tx, y = ty })
                    end
                end
            end
            if #customTargets == 0 then
                return {}, string.format("No valid custom %s tiles near (%d,%d)", gridMode, fx, fy)
            end
            return customTargets, nil
        end
    end

    local width = tonumber(self.rotConfig:get("rotationPNBWidth")) or 5
    local dir = string.upper(tostring(self.rotConfig:get("rotationPNBDirection") or "UP"))
    local ty = (dir == "DOWN") and (fy + 1) or (fy - 1)

    local offsets
    if width == 5 then
        offsets = { -2, -1, 0, 1, 2 }
    elseif width == 3 then
        offsets = { -1, 0, 1 }
    else
        offsets = { 0 }
    end

    local legacyRange = math.min(self.adapter:getBuildRange(), self.adapter:getPunchRange())
    local targets = {}

    for _, dx in ipairs(offsets) do
        local tx = fx + dx
        if tx >= 0 and tx < w and ty >= 0 and ty < h then
            if not self.adapter:isProtectedTile(tx, ty)
                and self.adapter:canEdit(tx, ty, true)
                and not self.adapter:overlapsPlayer(tx, ty)
                and self.adapter:isWithinReach(tx, ty, legacyRange) then
                if not (dir == "DOWN" and dx == 0 and self.adapter:isSolid(tx, ty) and not self.adapter:isPlatform(tx, ty)) then
                    table.insert(targets, { x = tx, y = ty })
                end
            end
        end
    end

    if #targets == 0 then
        return {}, string.format("No valid PNB tiles (%s width=%d) near (%d,%d)", dir, width, fx, fy)
    end
    return targets, nil
end

function AutoRotation:pnb(shouldContinue)
    shouldContinue = shouldContinue or self:_makeContinueFn()
    local EC = self.errorHandler.CODES
    local blockId = math.floor(tonumber(self.rotConfig:get("rotationBlockID")) or 0)
    local seedId = self.rotConfig:resolveSeedId()
    local targetSeed = tonumber(self.rotConfig:get("rotationTargetSeed")) or 40
    local plantOn = self.rotConfig:get("rotationPlantEnabled") == true
    local collectAfterPnb = self.rotConfig:get("rotationCollectAfterPNB") == true
    local stuckTimeout = tonumber(self.rotConfig:get("rotationStuckTimeoutSec")) or 15

    self:_log("INFO", "PNB STARTED")
    local okPos, posErr = self:_ensurePnbPosition(shouldContinue)
    if not okPos then
        if posErr ~= "Cancelled" then
            self:_reportError(EC.ROTATION_PNB_FAILED, posErr, false)
        end
        return false
    end

    local itemMeta = self.adapter:getItem(blockId)
    local layer = (itemMeta and (itemMeta.bg == true or itemMeta.background == true)) and "bg" or "fg"
    local putTiles, putErr = self:_getPnbTiles("PUT")
    local breakTiles, breakErr = self:_getPnbTiles("BREAK")
    if #putTiles == 0 and #breakTiles == 0 then
        self:_reportError(EC.ROTATION_TILE_NOT_FOUND, putErr or breakErr, false)
        task.wait(0.8)
        return false
    end

    local blockCnt, seedCnt = self.monitor:getCounts(true)
    if blockCnt <= 0 then
        if self._harvestEnd then
            self._pnbEnd = true
        end
        self.rotState:setActivity("No blocks in inventory for PNB")
        return true
    end

    local lastInvBlocks, lastInvSeeds = blockCnt, seedCnt
    local lastProgressAt = os.clock()

    while shouldContinue() do
        local curBlocks, curSeeds = self.monitor:getCounts(true)
        if curBlocks ~= lastInvBlocks or curSeeds ~= lastInvSeeds then
            lastInvBlocks, lastInvSeeds = curBlocks, curSeeds
            lastProgressAt = os.clock()
        elseif (os.clock() - lastProgressAt) >= stuckTimeout then
            self:_reportError(EC.ROTATION_STUCK, string.format("PNB inventory unchanged for %.0fs", stuckTimeout), false)
            return false
        end

        if curBlocks <= 0 then
            break
        end
        if plantOn and seedId > 0 and curSeeds >= targetSeed and #self:_getPlantableSlots(shouldContinue) > 0 then
            break
        end

        local okStepPos, stepPosErr = self:_ensurePnbPosition(shouldContinue)
        if not okStepPos then
            if stepPosErr ~= "Cancelled" then
                self:_reportError(EC.ROTATION_PNB_FAILED, stepPosErr, false)
            end
            return false
        end

        -- Place blocks across configured PUT tiles checking fg/bg layer
        local placedAny = false
        for _, t in ipairs(putTiles) do
            if not shouldContinue() then return false end
            if self.adapter:getInventoryCount(blockId) <= 0 then
                break
            end
            local curId = (layer == "bg") and (self.adapter:getTileBg(t.x, t.y) or 0) or (self.adapter:getTileFg(t.x, t.y) or 0)
            if curId == 0 then
                self.rotState:setActivity(string.format("PNB Placing (%d, %d)...", t.x, t.y))
                local okPlace, placeErr = self.adapter:placeTile(layer, t.x, t.y, blockId)
                if not okPlace then
                    self:_reportError(EC.ROTATION_PNB_FAILED, "PNB place failed: " .. tostring(placeErr), false)
                    return false
                end
                placedAny = true
                task.wait(self:_jitterDelaySec(self.rotConfig:get("rotationPNBDelayMs")))
            end
        end

        -- Break all placed/target blocks in BREAK tiles
        for _, t in ipairs(breakTiles) do
            if not shouldContinue() then return false end
            for hitTry = 1, 20 do
                if not shouldContinue() then return false end
                local curId = (layer == "bg") and (self.adapter:getTileBg(t.x, t.y) or 0) or (self.adapter:getTileFg(t.x, t.y) or 0)
                if curId == 0 then
                    break
                end
                self.rotState:setActivity(string.format("PNB Breaking (%d, %d) [%d]...", t.x, t.y, hitTry))
                local okHit, hitErr = self.adapter:hitTile(t.x, t.y)
                if not okHit then
                    self:_reportError(EC.ROTATION_PNB_FAILED, "PNB break failed: " .. tostring(hitErr), false)
                    return false
                end
                task.wait(self:_jitterDelaySec(self.rotConfig:get("rotationPNBActionDelayMs")))
                local afterId = (layer == "bg") and (self.adapter:getTileBg(t.x, t.y) or 0) or (self.adapter:getTileFg(t.x, t.y) or 0)
                if afterId == 0 then
                    self.monitor:recordPnb(1)
                    self:_markProgress()
                    lastProgressAt = os.clock()
                    break
                end
            end
        end

        if collectAfterPnb then
            self:collectObjects({ maxRadius = 3.2, limit = 30, shouldContinue = shouldContinue })
        end

        local newBlockCnt, newSeedCnt = self.monitor:getCounts(true)
        if plantOn and seedId > 0 and newSeedCnt >= targetSeed and #self:_getPlantableSlots(shouldContinue) > 0 then
            break
        end
        if not placedAny and newBlockCnt <= 0 then
            break
        end
    end

    local finalBlocks = self.monitor:getCounts(true)
    if finalBlocks <= 0 and self._harvestEnd then
        self._pnbEnd = true
    end

    self._justPnb = true -- Hansel: habis PNB langsung replant, baru panen lagi
    self:_log("INFO", "PNB COMPLETED")
    return true
end

-- Urutan replant (Hansel): 1) tile bekas panen, 2) baris di atas posisi sekarang, 3) sisanya;
-- di tiap kelompok urut baris dari atas, zigzag. Supaya farm tidak bolong-bolong.
function AutoRotation:_orderPlantSlots(slots)
    if #slots <= 1 then
        return slots
    end
    local harvested = {}
    for _, t in ipairs(self._harvestedTiles) do
        harvested[tostring(t.y) .. ":" .. tostring(t.x)] = true
    end
    local _, py = self.adapter:getFeetTile()
    local ranked = {}
    for _, s in ipairs(slots) do
        local group = 3
        if harvested[tostring(s.y) .. ":" .. tostring(s.x)] then
            group = 1
        elseif py and s.y < py then
            group = 2
        end
        table.insert(ranked, { slot = s, group = group })
    end
    table.sort(ranked, function(a, b)
        if a.group ~= b.group then return a.group < b.group end
        if a.slot.y ~= b.slot.y then return a.slot.y < b.slot.y end
        if a.slot.y % 2 == 0 then return a.slot.x < b.slot.x end
        return a.slot.x > b.slot.x
    end)
    local out = {}
    for i, e in ipairs(ranked) do
        out[i] = e.slot
    end
    return out
end

function AutoRotation:plant(shouldContinue)
    shouldContinue = shouldContinue or self:_makeContinueFn()
    local EC = self.errorHandler.CODES
    local seedId = self.rotConfig:resolveSeedId()

    self:_log("INFO", "PLANT STARTED")
    local _, seedCnt = self.monitor:getCounts(true)
    if seedCnt <= 0 then
        self.rotState:setActivity("No seeds available to plant")
        self:_log("INFO", "PLANT COMPLETED (0 seeds)")
        return true
    end

    local slots = self:_orderPlantSlots(self:_getPlantableSlots(shouldContinue))
    if #slots == 0 then
        self.rotState:setActivity("NO VALID TILE")
        self:_log("WARN", "NO VALID TILE available for planting")
        return true
    end

    local range = self.adapter:getBuildRange()
    for _, slot in ipairs(slots) do
        if not shouldContinue() then return false end
        if self.adapter:getInventoryCount(seedId) <= 0 then
            break
        end
        -- Re-verify fg and tree state directly before planting to avoid double-planting
        if (self.adapter:getTileFg(slot.x, slot.y) or 0) == 0 and not self.adapter:getTreeAt(slot.x, slot.y) then
            self.rotState:setActivity(string.format("Planting (%d, %d)...", slot.x, slot.y))
            local okWalk, walkErr = self:_walkToTile(slot.x, slot.y, range, "Plant", shouldContinue)
            if not okWalk then
                if walkErr == "Cancelled" then return false end
                self:_log("WARN", string.format("Skipped plant slot (%d,%d): %s", slot.x, slot.y, tostring(walkErr)))
                continue
            end

            local okPlant, plantErr = self.adapter:plantSeed(seedId, slot.x, slot.y)
            if not okPlant then
                if not self:_reportError(EC.ROTATION_PLANT_FAILED, "Plant failed: " .. tostring(plantErr), false) then
                    return false
                end
                self:_invalidatePlantCache()
                continue
            end
            task.wait(self:_jitterDelaySec(self.rotConfig:get("rotationPlantDelayMs")))

            local fgAfter = self.adapter:getTileFg(slot.x, slot.y) or 0
            local treeAfter = self.adapter:getTreeAt(slot.x, slot.y)
            if fgAfter ~= 0 or treeAfter ~= nil then
                self.monitor:recordPlant(1)
                self:_markProgress()
            end
        end
    end

    self:_log("INFO", "PLANT COMPLETED")
    return true
end

function AutoRotation:_chooseNextState(seedId, blockId, shouldContinue)
    local S = self.rotState.STATES
    local harvestOn = self.rotConfig:get("rotationHarvestEnabled") == true
    local pnbOn = self.rotConfig:get("rotationPNBEnabled") == true
    local plantOn = self.rotConfig:get("rotationPlantEnabled") == true

    local blockCnt, seedCnt = self.monitor:getCounts(true)
    local maxBlock = tonumber(self.rotConfig:get("rotationMaxBlock")) or 180
    local targetSeed = tonumber(self.rotConfig:get("rotationTargetSeed")) or 40

    if pnbOn and blockId > 0 and blockCnt >= maxBlock then
        return S.PNB, "Block threshold reached (" .. tostring(blockCnt) .. ")"
    end

    if self._justPnb then
        self._justPnb = false
        if plantOn and seedId > 0 and seedCnt > 0 and #self:_getPlantableSlots(shouldContinue) > 0 then
            return S.PLANT, "Replant after PNB (" .. tostring(seedCnt) .. " seeds)"
        end
    end

    if plantOn and seedId > 0 and seedCnt >= targetSeed and #self:_getPlantableSlots(shouldContinue) > 0 then
        return S.PLANT, "Seed threshold reached (" .. tostring(seedCnt) .. ")"
    end

    local ripe = harvestOn and self:_findRipeTrees(seedId) or {}
    if harvestOn and not self._harvestEnd and #ripe > 0 then
        return S.HARVEST, "Ripe trees detected (" .. tostring(#ripe) .. ")"
    end

    if pnbOn and not self._pnbEnd and blockId > 0 and blockCnt > 0 then
        return S.PNB, "Breaking remaining blocks (" .. tostring(blockCnt) .. ")"
    end

    if plantOn and seedId > 0 and seedCnt > 0 and #self:_getPlantableSlots(shouldContinue) > 0 then
        return S.PLANT, "Planting available seeds (" .. tostring(seedCnt) .. ")"
    end

    if harvestOn and #ripe > 0 then
        self._harvestEnd = false
        self._pnbEnd = false
        return S.HARVEST, "Starting new cycle (HARVEST)"
    end

    self._harvestEnd = false
    self._pnbEnd = false
    return S.WAITING, "Waiting for ripe trees / blocks / seeds"
end

function AutoRotation:_runLoop(token)
    local S = self.rotState.STATES
    local EC = self.errorHandler.CODES

    local function shouldContinue()
        return self:_isTokenValid(token) and not self.paused
    end

    local firstIteration = true

    while self:_isTokenValid(token) do
        local okStep, errStep = pcall(function()
            if self.paused then
                task.wait(0.15)
                return
            end

            if self._skipWorldRequested then
                self._skipWorldRequested = false
                self:_advanceWorld("error")
            end

            if not self:_ensureWorldAndChar(token, shouldContinue) then
                return
            end

            local okCfg, cfgOrErr = self.rotConfig:validateLiveSetup()
            if not okCfg then
                self:_reportError(EC.INVALID_CONFIGURATION, cfgOrErr, true)
                return
            end

            local blockId = cfgOrErr.blockId
            local seedId = cfgOrErr.seedId
            local curState = self.rotState:getState()

            if firstIteration then
                firstIteration = false
                -- Mulai dari tahap yang memang dibutuhkan (mis. blok sudah >= target -> PNB dulu).
                local chosen, chosenReason = self:_chooseNextState(seedId, blockId, shouldContinue)
                if chosen ~= S.WAITING then
                    curState = chosen
                elseif self.rotConfig:get("rotationHarvestEnabled") == true then
                    curState = S.HARVEST
                elseif self.rotConfig:get("rotationPNBEnabled") == true then
                    curState = S.PNB
                else
                    curState = S.PLANT
                end
                self.rotState:transition(curState, chosenReason or ("Executing " .. curState .. "..."), true)
            else
                local nextState, reason = self:_chooseNextState(seedId, blockId, shouldContinue)
                if nextState ~= curState then
                    self.rotState:transition(nextState, reason)
                else
                    self.rotState:setActivity(reason)
                end
                curState = self.rotState:getState()
            end

            if curState == S.HARVEST then
                if self.rotConfig:get("rotationHarvestEnabled") == true then
                    self:harvest(shouldContinue)
                else
                    self.rotState:transition(S.WAITING, "Harvest disabled")
                end
            elseif curState == S.PNB then
                if self.rotConfig:get("rotationPNBEnabled") == true then
                    self:pnb(shouldContinue)
                else
                    self.rotState:transition(S.WAITING, "PNB disabled")
                end
            elseif curState == S.PLANT then
                if self.rotConfig:get("rotationPlantEnabled") == true then
                    self:plant(shouldContinue)
                else
                    self.rotState:transition(S.WAITING, "Plant disabled")
                end
            else
                -- Tidak ada kerjaan di world ini: kalau ada beberapa world, pindah ke berikutnya.
                if not self:_advanceWorld("tidak ada pekerjaan") then
                    self:collectObjects({ maxRadius = 4.5, limit = 15, shouldContinue = shouldContinue })
                    task.wait(1.0)
                end
            end

            local scanDelay = math.max(0.05, (tonumber(self.rotConfig:get("rotationScanDelayMs")) or 100) / 1000)
            task.wait(scanDelay)
        end)

        if not okStep then
            self:_reportError(EC.ROTATION_WORKER_ERROR, tostring(errStep), false)
            task.wait(1.0)
        end
    end
end

function AutoRotation:cleanup()
    self:stop("Module cleanup")
end

return AutoRotation
