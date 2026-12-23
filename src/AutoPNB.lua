-- AutoPNB.luau
-- Standalone + Rotation-Integrated Auto PNB Controller using Custom Grid Farm
-- (separate PUT GRID & BREAK GRID) and real server-verified Auto Magnet Collect.

local AutoPNB = {}
AutoPNB.__index = AutoPNB

function AutoPNB.new(deps)
    local self = setmetatable({}, AutoPNB)
    self.adapter = deps.adapter
    self.gridConfig = deps.gridConfig
    self.autoMagnet = deps.autoMagnet
    self.rotation = deps.rotation
    self.config = deps.config
    self.account = deps.account
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler

    self.running = false
    self.paused = false
    self._runToken = 0
    self._consecutiveErrors = 0

    self.state = "IDLE"          -- IDLE | INITIALIZING | PUT | BREAK | COLLECT | WAITING | PAUSED | ERROR | STOPPED
    self.putStatus = "Idle"
    self.breakStatus = "Idle"
    self.activity = "Idle"
    self.lastError = "None"
    self.activeTile = nil        -- { dx, dy, wx, wy, action = "PUT" | "BREAK" }
    self.startedAt = 0
    self.stoppedDurationSec = 0

    self.stats = {
        totalPlaced = 0,
        totalBroken = 0,
        totalCycles = 0,
    }

    self.bankStatus = "Idle"
    self.bankStats = { banked = 0, trips = 0 }
    self._bankBusy = false
    self._bankRequested = false
    self._bankNextTryAt = 0

    self.takeStatus = "Idle"
    self.takeStats = { taken = 0, trips = 0 }
    self._takeBusy = false
    self._takeRequested = false
    self._takeNextTryAt = 0

    self._listeners = {}
    self._unsubs = {}
    return self
end

function AutoPNB:subscribeMonitor(cb)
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

function AutoPNB:_emit()
    for _, fn in ipairs(self._listeners) do
        pcall(fn)
    end
end

function AutoPNB:_log(level, msg)
    if self.logger then
        self.logger:log(level, msg)
    end
end

function AutoPNB:_bindEvents()
    self:_unbindEvents()
    table.insert(self._unsubs, self.adapter:on("WorldClosed", function(reason)
        if not self.running then return end
        self:stop("World disconnected: " .. tostring(reason or "Closed"))
    end))
    table.insert(self._unsubs, self.adapter:on("ConnectionChanged", function(kind, msg)
        if not self.running then return end
        self:stop("Connection lost (" .. tostring(kind) .. "): " .. tostring(msg))
    end))
end

function AutoPNB:_unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
end

function AutoPNB:_isTokenValid(token)
    return self.running and self._runToken == token
end

function AutoPNB:getActiveTile()
    return self.activeTile
end

function AutoPNB:getRuntimeSec()
    if self.running and self.startedAt > 0 then
        return math.max(0, os.clock() - self.startedAt)
    end
    return self.stoppedDurationSec or 0
end

function AutoPNB:_getLayerForBlock(blockId)
    local meta = self.adapter:getItem(blockId)
    if meta and (meta.bg == true or meta.background == true) then
        return "bg"
    end
    return "fg"
end

function AutoPNB:_getTileId(layer, x, y)
    if layer == "bg" then
        return self.adapter:getTileBg(x, y) or 0
    end
    return self.adapter:getTileFg(x, y) or 0
end

function AutoPNB:_getAnchorTile()
    if self.gridConfig:get("pnbUseStartPos") == true then
        local sx = math.floor(tonumber(self.gridConfig:get("pnbStartX")) or 0)
        local sy = math.floor(tonumber(self.gridConfig:get("pnbStartY")) or 0)
        if sx > 0 or sy > 0 then
            return sx, sy, true
        end
    end
    local fx, fy = self.adapter:getFeetTile()
    return fx, fy, false
end

-- Returns resolved tiles + validity info for UI preview and execution.
function AutoPNB:previewTiles(mode)
    local isBreak = (string.upper(tostring(mode)) == "BREAK")
    local fx, fy = self:_getAnchorTile()
    local w, h = self.adapter:getWorldDimensions()
    local range = isBreak and self.adapter:getPunchRange() or self.adapter:getBuildRange()

    local rawOffsets
    if self.gridConfig:get("pnbUseCustomGrid") == true then
        rawOffsets = self.gridConfig:getSelectedOffsets(isBreak and "BREAK" or "PUT", fx, fy, false)
    else
        local pat = self.gridConfig:buildDirectionPattern(
            self.gridConfig:get("pnbDirection"),
            self.gridConfig:get("pnbWidth"),
            self.gridConfig:get("pnbHeight")
        )
        rawOffsets = {}
        for k in pairs(pat) do
            local dx, dy = k:match("^(-?%d+),(-?%d+)$")
            if dx and dy then
                local ndx, ndy = tonumber(dx), tonumber(dy)
                table.insert(rawOffsets, {
                    dx = ndx, dy = ndy, key = k,
                    wx = fx and (fx + ndx) or nil,
                    wy = fy and (fy + ndy) or nil,
                })
            end
        end
        table.sort(rawOffsets, function(a, b)
            if a.dy ~= b.dy then return a.dy < b.dy end
            return a.dx < b.dx
        end)
    end

    local out = {}
    local validCount = 0
    local invalidCount = 0

    for _, o in ipairs(rawOffsets) do
        local entry = {
            dx = o.dx,
            dy = o.dy,
            key = o.key,
            wx = o.wx,
            wy = o.wy,
            valid = false,
            reason = nil,
        }
        if not fx or not fy then
            entry.reason = "Character position unavailable"
        elseif w <= 0 or h <= 0 then
            entry.reason = "World not loaded"
        elseif o.wx < 0 or o.wx >= w or o.wy < 0 or o.wy >= h then
            entry.reason = "Out of world bounds"
        elseif self.adapter:isProtectedTile(o.wx, o.wy) then
            entry.reason = "Protected tile"
        elseif not self.adapter:canEdit(o.wx, o.wy, not isBreak) then
            entry.reason = "Cannot edit tile"
        elseif not isBreak and self.adapter:overlapsPlayer(o.wx, o.wy) then
            entry.reason = "Overlaps character"
        elseif not self.adapter:isWithinReach(o.wx, o.wy, range) then
            entry.reason = string.format("Out of reach (max %.1f)", range)
        else
            entry.valid = true
        end

        if entry.valid then
            validCount = validCount + 1
        else
            invalidCount = invalidCount + 1
        end
        table.insert(out, entry)
    end

    return out, validCount, invalidCount
end

function AutoPNB:validateSetup()
    if not self.adapter:isRotationApiReady() then
        local okConn = self.adapter:connect()
        if not okConn or not self.adapter:isRotationApiReady() then
            return false, "Growblox world/tile/inventory API unavailable"
        end
    end

    local connOk, connMsg = self.adapter:isWorldConnected()
    if not connOk then
        return false, "World disconnected: " .. tostring(connMsg)
    end

    local charOk, charErr = self.adapter:isCharacterReady()
    if not charOk then
        return false, "Character unavailable: " .. tostring(charErr)
    end

    local blockId = self.gridConfig:resolveBlockAndSeed()
    if blockId <= 0 then
        return false, "Invalid Block ID (must be > 0)"
    end
    local okB, errB = self.adapter:isValidBlockId(blockId)
    if not okB then
        return false, tostring(errB or ("Invalid Block ID #" .. tostring(blockId)))
    end

    local putTiles, putValid = self:previewTiles("PUT")
    local breakTiles, breakValid = self:previewTiles("BREAK")
    if #putTiles == 0 and #breakTiles == 0 then
        return false, "No tiles selected in PUT GRID or BREAK GRID"
    end
    if #putTiles > 0 and putValid == 0 then
        return false, "All selected PUT GRID tiles are invalid or out of reach"
    end
    if #breakTiles > 0 and breakValid == 0 then
        return false, "All selected BREAK GRID tiles are invalid or out of reach"
    end

    return true, {
        blockId = blockId,
        putCount = #putTiles,
        putValid = putValid,
        breakCount = #breakTiles,
        breakValid = breakValid,
    }
end

function AutoPNB:start()
    if self.running then
        if self.paused then
            return self:resume()
        end
        return false, "Auto PNB already running"
    end

    if self.rotation and self.rotation.running then
        local msg = "Stop Auto Rotasi first to avoid dual-loop conflict"
        self.lastError = msg
        self:_log("WARN", "AUTO PNB: " .. msg)
        self:_emit()
        return false, msg
    end

    if self.dirtFarm and self.dirtFarm.running then
        local msg = "Stop Auto DirtFarm first to avoid dual-loop conflict"
        self.lastError = msg
        self:_log("WARN", "AUTO PNB: " .. msg)
        self:_emit()
        return false, msg
    end

    self.state = "INITIALIZING"
    self.activity = "Validating world, inventory, and grids..."
    self:_emit()

    local okVal, valOrErr = self:validateSetup()
    if not okVal then
        self.state = "ERROR"
        self.lastError = tostring(valOrErr)
        self.activity = self.lastError
        self:_log("ERROR", "AUTO PNB INIT FAILED: " .. self.lastError)
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.PNB_INVALID_GRID, self.lastError, { suppressLog = true })
        end
        self:_emit()
        return false, self.lastError
    end

    self._runToken = self._runToken + 1
    local token = self._runToken
    self.running = true
    self.paused = false
    self._consecutiveErrors = 0
    self.lastError = "None"
    self.putStatus = "Ready"
    self.breakStatus = "Ready"
    self.activeTile = nil
    self.startedAt = os.clock()
    self.stoppedDurationSec = 0
    self.config:set("pnbEnabled", true)

    self:_bindEvents()
    if self.autoMagnet then self.autoMagnet:startAuto("PNB") end
    self:_log("INIT", string.format("AUTO PNB STARTED | Block #%d | PUT valid=%d/%d | BREAK valid=%d/%d",
        valOrErr.blockId, valOrErr.putValid, valOrErr.putCount, valOrErr.breakValid, valOrErr.breakCount))

    task.spawn(function()
        self:_runLoop(token)
    end)

    self:_emit()
    return true
end

function AutoPNB:stop(reason)
    self._runToken = self._runToken + 1
    if self.running and self.startedAt > 0 then
        self.stoppedDurationSec = math.max(0, os.clock() - self.startedAt)
    end
    self.running = false
    self.paused = false
    self.activeTile = nil
    self.putStatus = "Stopped"
    self.breakStatus = "Stopped"
    self.state = "STOPPED"
    self.activity = reason or "Stopped by user"
    self.config:set("pnbEnabled", false)
    self._bankRequested = false
    self._takeRequested = false
    if self.autoMagnet then
        self.autoMagnet.suspended = false
        self.autoMagnet:cancel()
        self.autoMagnet:stopAuto("PNB")
    end
    self:_unbindEvents()
    self:_log("STOP", "AUTO PNB STOPPED: " .. tostring(self.activity))
    self:_emit()
    return true
end

function AutoPNB:pause()
    if not self.running or self.paused then
        return false
    end
    self.paused = true
    self.activeTile = nil
    self.state = "PAUSED"
    self.activity = "Paused by user"
    self:_log("PAUSE", "AUTO PNB PAUSED")
    self:_emit()
    return true
end

function AutoPNB:resume()
    if not self.running or not self.paused then
        return false
    end
    local charOk, charErr = self.adapter:isCharacterReady()
    if not charOk then
        self.lastError = tostring(charErr)
        self:_log("ERROR", "AUTO PNB RESUME FAILED: " .. self.lastError)
        return false, charErr
    end
    self.paused = false
    self.state = "INITIALIZING"
    self.activity = "Resuming..."
    self:_log("RESUME", "AUTO PNB RESUMED")
    self:_emit()
    return true
end

function AutoPNB:resetStats()
    self.stats.totalPlaced = 0
    self.stats.totalBroken = 0
    self.stats.totalCycles = 0
    self.lastError = "None"
    self.putStatus = "Idle"
    self.breakStatus = "Idle"
    self.activeTile = nil
    self.stoppedDurationSec = 0
    if self.running then
        self.startedAt = os.clock()
    else
        self.startedAt = 0
    end
    if self.autoMagnet then
        self.autoMagnet:resetStats()
    end
    self:_emit()
end

function AutoPNB:_runStepPut(blockId, layer, shouldContinue)
    local placeDelaySec = math.max(0.03, (tonumber(self.gridConfig:get("pnbPlaceDelayMs")) or 120) / 1000)
    local putTiles = self:previewTiles("PUT")
    if #putTiles == 0 then
        self.putStatus = "No PUT tiles"
        return 0, false
    end

    self.state = "PUT"
    local placedCount = 0
    local hadFailure = false

    for _, t in ipairs(putTiles) do
        if not shouldContinue() then
            return placedCount, false
        end
        if self.adapter:getInventoryCount(blockId) <= 0 then
            self.putStatus = "Out of blocks"
            break
        end
        if not t.valid then
            self:_log("WARN", string.format("PUT skipped (%d,%d): %s", t.wx or 0, t.wy or 0, tostring(t.reason)))
        else
            local curId = self:_getTileId(layer, t.wx, t.wy)
            if curId == 0 then
                self.activeTile = { dx = t.dx, dy = t.dy, wx = t.wx, wy = t.wy, action = "PUT" }
                self.putStatus = string.format("Placing (%d,%d)", t.wx, t.wy)
                self.activity = string.format("PUT (%d,%d) [rel %d,%d]", t.wx, t.wy, t.dx, t.dy)
                self:_emit()

                local okPlace, errPlace = self.adapter:placeTile(layer, t.wx, t.wy, blockId)
                if not okPlace then
                    hadFailure = true
                    self.lastError = "PUT failed: " .. tostring(errPlace)
                    self:_log("ERROR", string.format("PUT FAILED (%d,%d): %s", t.wx, t.wy, tostring(errPlace)))
                    if self.errorHandler then
                        self.errorHandler:report(self.errorHandler.CODES.PNB_PUT_FAILED, self.lastError, { critical = false, suppressLog = true })
                    end
                else
                    task.wait(placeDelaySec)
                    local afterId = self:_getTileId(layer, t.wx, t.wy)
                    if afterId ~= 0 then
                        placedCount = placedCount + 1
                        self.stats.totalPlaced = self.stats.totalPlaced + 1
                        self._consecutiveErrors = 0
                    end
                end
            end
        end
    end

    self.activeTile = nil
    if placedCount > 0 then
        self.putStatus = string.format("Placed %d", placedCount)
    elseif not hadFailure then
        self.putStatus = "Done"
    end
    self:_emit()
    return placedCount, hadFailure
end

function AutoPNB:_runStepBreak(layer, shouldContinue)
    local breakDelaySec = math.max(0.02, (tonumber(self.gridConfig:get("pnbBreakDelayMs")) or 100) / 1000)
    local maxHits = math.clamp(math.floor(tonumber(self.gridConfig:get("pnbMaxHitsPerTile")) or 20), 1, 50)
    local collectAfterBreak = (self.gridConfig:get("pnbCollectAfterBreak") == true)
        and (self.gridConfig:get("magnetCollectAfterBreak") == true)
        and (self.gridConfig:get("magnetEnabled") == true)

    local breakTiles = self:previewTiles("BREAK")
    if #breakTiles == 0 then
        self.breakStatus = "No BREAK tiles"
        return 0, false
    end

    self.state = "BREAK"
    local brokenCount = 0
    local hadFailure = false

    for _, t in ipairs(breakTiles) do
        if not shouldContinue() then
            return brokenCount, false
        end
        if not t.valid then
            self:_log("WARN", string.format("BREAK skipped (%d,%d): %s", t.wx or 0, t.wy or 0, tostring(t.reason)))
        else
            local curId = self:_getTileId(layer, t.wx, t.wy)
            if curId ~= 0 then
                self.activeTile = { dx = t.dx, dy = t.dy, wx = t.wx, wy = t.wy, action = "BREAK" }
                for hitTry = 1, maxHits do
                    if not shouldContinue() then
                        self.activeTile = nil
                        return brokenCount, false
                    end
                    curId = self:_getTileId(layer, t.wx, t.wy)
                    if curId == 0 then
                        break
                    end
                    self.breakStatus = string.format("Breaking (%d,%d) [%d]", t.wx, t.wy, hitTry)
                    self.activity = string.format("BREAK (%d,%d) [rel %d,%d] hit %d", t.wx, t.wy, t.dx, t.dy, hitTry)
                    self:_emit()

                    local okHit, errHit = self.adapter:hitTile(t.wx, t.wy)
                    if not okHit then
                        hadFailure = true
                        self.lastError = "BREAK failed: " .. tostring(errHit)
                        self:_log("ERROR", string.format("BREAK FAILED (%d,%d): %s", t.wx, t.wy, tostring(errHit)))
                        if self.errorHandler then
                            self.errorHandler:report(self.errorHandler.CODES.PNB_BREAK_FAILED, self.lastError, { critical = false, suppressLog = true })
                        end
                        break
                    end

                    task.wait(breakDelaySec)
                    if self:_getTileId(layer, t.wx, t.wy) == 0 then
                        brokenCount = brokenCount + 1
                        self.stats.totalBroken = self.stats.totalBroken + 1
                        self._consecutiveErrors = 0
                        if collectAfterBreak and self.autoMagnet and not self.autoMagnet:isAutoActive() then
                            self.autoMagnet:collect({
                                reason = "AFTER_BREAK",
                                shouldContinue = shouldContinue,
                                maxStacks = 18,
                            })
                        end
                        break
                    end
                end
            end
        end
    end

    self.activeTile = nil
    if brokenCount > 0 then
        self.breakStatus = string.format("Broken %d", brokenCount)
    elseif not hadFailure then
        self.breakStatus = "Done"
    end
    self:_emit()
    return brokenCount, hadFailure
end

function AutoPNB:_hasAnyExistingBreakBlock(layer)
    local breakTiles = self:previewTiles("BREAK")
    for _, t in ipairs(breakTiles) do
        if t.valid and self:_getTileId(layer, t.wx, t.wy) ~= 0 then
            return true
        end
    end
    return false
end

function AutoPNB:bankNow()
    if self._bankBusy then
        return false, "Bank trip sedang berjalan"
    end
    if self.running then
        self._bankRequested = true
        self.bankStatus = "Diminta (menunggu akhir siklus)"
        self:_emit()
        return true
    end
    task.spawn(function()
        local okConn = self.adapter:isWorldConnected()
        if not okConn then
            self.bankStatus = "World tidak terhubung"
            self:_emit()
            return
        end
        self:_runBankTrip(function() return true end)
    end)
    return true
end

function AutoPNB:_runBankTrip(shouldContinue)
    if self._bankBusy then return false end

    local _, seedId = self.gridConfig:resolveBlockAndSeed()
    if seedId <= 0 then
        self.bankStatus = "Seed ID belum valid"
        self:_emit()
        return false
    end

    local keep = math.max(0, math.floor(tonumber(self.gridConfig:get("bankKeepSeed")) or 0))
    if self.adapter:getInventoryCount(seedId) - keep <= 0 then
        self.bankStatus = "Tidak ada seed untuk dibank"
        self:_emit()
        return false
    end

    local bx = math.floor(tonumber(self.gridConfig:get("bankX")) or 0)
    local by = math.floor(tonumber(self.gridConfig:get("bankY")) or 0)
    local w, h = self.adapter:getWorldDimensions()
    if bx < 0 or bx >= w or by < 0 or by >= h then
        self.bankStatus = string.format("Koordinat bank (%d,%d) di luar world", bx, by)
        self:_emit()
        return false
    end

    local homeX, homeY = self.adapter:getFeetTile()
    if not homeX or not homeY then
        self.bankStatus = "Posisi karakter tidak tersedia"
        self:_emit()
        return false
    end

    self._bankBusy = true
    local prevState = self.state
    self.state = "BANK"
    self.activity = "Auto Bank Seed"

    local magnet = self.autoMagnet
    if magnet then
        magnet.suspended = true
        local t0 = os.clock()
        while magnet._collecting and (os.clock() - t0) < 2 do
            task.wait(0.03)
        end
    end

    local droppedTotal = 0
    local okRun, runResult = pcall(function()
        self.bankStatus = string.format("Jalan ke bank (%d,%d)", bx, by)
        self:_emit()
        local okWalk, walkErr = self.adapter:findPath(bx, by, 0.55, shouldContinue)
        if not okWalk then
            self.bankStatus = "Gagal ke bank: " .. tostring(walkErr)
            self.lastError = self.bankStatus
            return false
        end
        task.wait(0.15)

        local stackSize = math.max(1, math.floor(tonumber(self.gridConfig:get("bankStackSize")) or 200))
        local delaySec = math.max(0.1, (tonumber(self.gridConfig:get("bankDropDelayMs")) or 350) / 1000)
        local remote = self.gridConfig:get("bankDropRemote")

        for _ = 1, 30 do
            if not shouldContinue() then return false end
            local cnt = self.adapter:getInventoryCount(seedId)
            local amt = math.min(cnt - keep, stackSize)
            if amt <= 0 then break end

            self.bankStatus = string.format("Drop %d seed...", amt)
            self:_emit()
            local okD, removed, info = self.adapter:dropItem(seedId, amt, remote)
            if not okD then
                self.bankStatus = "Drop gagal"
                self.lastError = "BANK: " .. tostring(info)
                self:_log("ERROR", "AUTO BANK drop gagal: " .. tostring(info))
                return false
            end
            droppedTotal = droppedTotal + (tonumber(removed) or 0)
            task.wait(delaySec)
        end
        return true
    end)

    if not okRun then
        self.lastError = "BANK error: " .. tostring(runResult)
        self.bankStatus = "Error"
        self:_log("ERROR", self.lastError)
    end

    -- Return to the original farming tile even if the drop attempt failed.
    local okReturn, returnErr = pcall(function()
        local fx, fy = self.adapter:getFeetTile()
        if fx ~= homeX or fy ~= homeY then
            self.bankStatus = "Kembali ke farm..."
            self:_emit()
            local okBack, backErr = self.adapter:findPath(homeX, homeY, 0.55, shouldContinue)
            if not okBack then
                self:_log("WARN", "AUTO BANK: gagal kembali ke farm: " .. tostring(backErr))
            end
        end
    end)
    if not okReturn then
        self:_log("WARN", "AUTO BANK return error: " .. tostring(returnErr))
    end
    pcall(function() self.adapter:releaseInput() end)

    if magnet then magnet.suspended = false end
    self._bankBusy = false
    self.state = prevState

    if droppedTotal > 0 then
        self.bankStats.banked = self.bankStats.banked + droppedTotal
        self.bankStats.trips = self.bankStats.trips + 1
        self.bankStatus = string.format("Selesai: %d seed dibank", droppedTotal)
        self:_log("SUCCESS", string.format("AUTO BANK: %d seed dijatuhkan di (%d,%d)", droppedTotal, bx, by))
    elseif self.bankStatus == "Idle" then
        self.bankStatus = "Tidak ada seed yang dijatuhkan"
    end
    self:_emit()
    return okRun and runResult == true and droppedTotal > 0
end

function AutoPNB:takeNow()
    if self._bankBusy or self._takeBusy then
        return false, "Trip lain sedang berjalan"
    end
    if self.running then
        self._takeRequested = true
        self.takeStatus = "Diminta (menunggu akhir siklus)"
        self:_emit()
        return true
    end
    task.spawn(function()
        if not self.adapter:isWorldConnected() then
            self.takeStatus = "World tidak terhubung"
            self:_emit()
            return
        end
        self:_runTakeTrip(function() return true end)
    end)
    return true
end

function AutoPNB:_runTakeTrip(shouldContinue)
    if self._takeBusy or self._bankBusy then return false end

    local blockId = self.gridConfig:resolveBlockAndSeed()
    if blockId <= 0 then
        self.takeStatus = "Block ID belum valid"
        self:_emit()
        return false
    end

    local tx = math.floor(tonumber(self.gridConfig:get("takeX")) or 0)
    local ty = math.floor(tonumber(self.gridConfig:get("takeY")) or 0)
    if tx == 0 and ty == 0 then
        self.takeStatus = "Koordinat ambil belum diatur"
        self:_emit()
        return false
    end
    local w, h = self.adapter:getWorldDimensions()
    if tx < 0 or tx >= w or ty < 0 or ty >= h then
        self.takeStatus = string.format("Koordinat (%d,%d) di luar world", tx, ty)
        self:_emit()
        return false
    end

    local homeX, homeY = self.adapter:getFeetTile()
    if not homeX or not homeY then
        self.takeStatus = "Posisi karakter tidak tersedia"
        self:_emit()
        return false
    end

    self._takeBusy = true
    local prevState = self.state
    self.state = "TAKE"
    self.activity = "Auto Take Block"

    local magnet = self.autoMagnet
    if magnet then
        magnet.suspended = true
        local t0 = os.clock()
        while magnet._collecting and (os.clock() - t0) < 2 do
            task.wait(0.03)
        end
    end

    local takenTotal = 0
    local okRun, runResult = pcall(function()
        self.takeStatus = string.format("Jalan ke block (%d,%d)", tx, ty)
        self:_emit()
        local okWalk, walkErr = self.adapter:findPath(tx, ty, 0.55, shouldContinue)
        if not okWalk then
            okWalk, walkErr = self.adapter:findPath(tx, ty, 2.0, shouldContinue)
        end
        if not okWalk then
            self.takeStatus = "Gagal ke block: " .. tostring(walkErr)
            self.lastError = self.takeStatus
            return false
        end
        task.wait(0.15)

        local ps = self.adapter:getPlayerState()
        if not ps then
            self.takeStatus = "Posisi karakter tidak tersedia"
            return false
        end
        local anchorX, anchorY = ps.px, ps.py
        local radius = tonumber(self.gridConfig:get("takeRadius")) or 6.0
        local waitSec = tonumber(self.gridConfig:get("takeWaitSec")) or 6.0
        local pickRange = self.adapter:getPickupRange() - 0.15

        local deadline = os.clock() + waitSec
        local idleSince = os.clock()
        local skip, fails = {}, {}
        self.takeStatus = "Mencari block..."
        self:_emit()

        while shouldContinue() do
            local now = os.clock()
            local ps2 = self.adapter:getPlayerState()
            if not ps2 or ps2.dead then break end

            local best, pending = nil, false
            for _, d in ipairs(self.adapter:getDrops()) do
                if type(d) == "table" and d.uid ~= nil and not skip[d.uid]
                    and (tonumber(d.id) or 0) == blockId then
                    local amt = math.floor(tonumber(d.n) or 0)
                    local dx = tonumber(d.x or d.X)
                    local dy = tonumber(d.y or d.Y)
                    if amt > 0 and dx and dy
                        and math.max(math.abs(dx - anchorX), math.abs(dy - anchorY)) <= radius then
                        local age = (type(d.born) == "number") and (now - d.born) or 99
                        if age >= 0 and age < 1.02 then
                            pending = true
                        else
                            local dist = math.max(math.abs(dx - ps2.px), math.abs(dy - ps2.py))
                            if not best or dist < best.dist then
                                best = { drop = d, amt = amt, dist = dist, dx = dx, dy = dy }
                            end
                        end
                    end
                end
            end

            if best then
                local uid = best.drop.uid
                local reachable = true
                if best.dist > pickRange then
                    self.takeStatus = "Mendekati block..."
                    self:_emit()
                    local okW = self.adapter:findPath(
                        math.floor(best.dx), math.floor(best.dy - 0.475), 2.0, shouldContinue)
                    if not okW then
                        reachable = false
                        skip[uid] = true
                    end
                end
                if reachable then
                    local okCall, okTake, took = pcall(self.adapter.takeDrop, self.adapter, best.drop, best.amt)
                    if okCall and okTake and (tonumber(took) or 0) > 0 then
                        takenTotal = takenTotal + took
                        idleSince = os.clock()
                        self.takeStatus = string.format("Diambil %d block", takenTotal)
                        self:_emit()
                    else
                        fails[uid] = (fails[uid] or 0) + 1
                        if fails[uid] >= 3 then skip[uid] = true end
                        task.wait(0.1)
                    end
                end
            elseif pending then
                deadline = math.max(deadline, now + 1.3)
                task.wait(0.1)
            elseif takenTotal > 0 and (now - idleSince) > 0.8 then
                break
            elseif takenTotal == 0 and now >= deadline then
                break
            else
                task.wait(0.1)
            end
        end

        if takenTotal == 0 then
            self.takeStatus = string.format("Tidak ada block #%d di sekitar (%d,%d)", blockId, tx, ty)
            self.lastError = self.takeStatus
        end
        return takenTotal > 0
    end)

    if not okRun then
        self.lastError = "TAKE error: " .. tostring(runResult)
        self.takeStatus = "Error"
        self:_log("ERROR", self.lastError)
    end

    -- Kembali ke posisi PNB
    local fx, fy = self.adapter:getFeetTile()
    if fx ~= homeX or fy ~= homeY then
        self.takeStatus = "Kembali ke posisi PNB..."
        self:_emit()
        local okBack, backErr = self.adapter:findPath(homeX, homeY, 0.55, shouldContinue)
        if not okBack then
            self:_log("WARN", "AUTO TAKE: gagal kembali ke posisi PNB: " .. tostring(backErr))
        end
    end
    self.adapter:releaseInput()

    if magnet then magnet.suspended = false end
    self._takeBusy = false
    self.state = prevState

    if takenTotal > 0 then
        self.takeStats.taken = self.takeStats.taken + takenTotal
        self.takeStats.trips = self.takeStats.trips + 1
        self.takeStatus = string.format("Selesai: %d block diambil", takenTotal)
        self:_log("SUCCESS", string.format("AUTO TAKE: %d block diambil dari (%d,%d)", takenTotal, tx, ty))
    else
        self:_log("WARN", "AUTO TAKE: " .. tostring(self.takeStatus))
    end
    self:_emit()
    return okRun and runResult == true and takenTotal > 0
end

function AutoPNB:_runLoop(token)
    local function shouldContinue()
        return self:_isTokenValid(token) and not self.paused
    end

    while self:_isTokenValid(token) do
        local okCycle, errCycle = pcall(function()
            if self.paused then
                task.wait(0.12)
                return
            end

            -- STEP 1: Health & API validation
            local connOk, connMsg = self.adapter:isWorldConnected()
            if not connOk then
                self:stop("World disconnected: " .. tostring(connMsg))
                return
            end
            local charOk, charErr = self.adapter:isCharacterReady()
            if not charOk then
                self:stop("Character disconnected: " .. tostring(charErr))
                return
            end

            local blockId = self.gridConfig:resolveBlockAndSeed()
            if blockId <= 0 then
                self:stop("Invalid Block ID")
                return
            end
            local layer = self:_getLayerForBlock(blockId)

            local blockCount = self.adapter:getInventoryCount(blockId)
            local hasBreakable = self:_hasAnyExistingBreakBlock(layer)

            -- AUTO TAKE BLOCK
            local wantTake = self._takeRequested
            if not wantTake and self.gridConfig:get("takeEnabled") == true
                and blockCount <= (tonumber(self.gridConfig:get("takeMinBlocks")) or 0)
                and not hasBreakable
                and os.clock() >= self._takeNextTryAt then
                wantTake = true
            end
            if wantTake then
                self._takeRequested = false
                local takeOk = self:_runTakeTrip(shouldContinue)
                if not takeOk then
                    self._takeNextTryAt = os.clock() + 15
                end
                if not shouldContinue() then return end
                blockCount = self.adapter:getInventoryCount(blockId)
                hasBreakable = self:_hasAnyExistingBreakBlock(layer)
            end

            if blockCount <= 0 and not hasBreakable then
                if self.autoMagnet and self.gridConfig:get("magnetEnabled") == true and self.gridConfig:get("pnbCollectAfterPNB") == true then
                    self.state = "COLLECT"
                    self.activity = "Final Auto Magnet sweep..."
                    self:_emit()
                    self.autoMagnet:collect({ reason = "FINAL", shouldContinue = shouldContinue })
                end
                blockCount = self.adapter:getInventoryCount(blockId)
                if blockCount <= 0 and not self:_hasAnyExistingBreakBlock(layer) then
                    local blockName = self.adapter:getItemName(blockId)
                    self:stop(string.format("Inventory empty: %s (#%d) = 0. Ubah Block ID di FARM SETTINGS", blockName, blockId))
                    return
                end
            end

            -- STEP 2: PUT BLOCK (only PUT GRID tiles)
            local placed, putErr = 0, false
            if blockCount > 0 then
                placed, putErr = self:_runStepPut(blockId, layer, shouldContinue)
                if not shouldContinue() then return end
            else
                self.putStatus = "Skipped (0 blocks)"
            end

            -- STEP 3: BREAK BLOCK (only BREAK GRID tiles)
            local broken, breakErr = self:_runStepBreak(layer, shouldContinue)
            if not shouldContinue() then return end

            -- STEP 4: AUTO MAGNET COLLECT (zero walking)
            local doPostPnbCollect = (self.gridConfig:get("pnbCollectAfterPNB") == true)
                and (self.gridConfig:get("magnetCollectAfterPNB") == true)
                and (self.gridConfig:get("magnetEnabled") == true)
            if doPostPnbCollect and self.autoMagnet and not self.autoMagnet:isAutoActive() then
                self.state = "COLLECT"
                self.activity = "Auto Magnet collecting drops..."
                self:_emit()
                self.autoMagnet:collect({
                    reason = "AFTER_PNB",
                    shouldContinue = shouldContinue,
                })
            end

            -- AUTO BANK SEED
            local wantBank = self._bankRequested
            if not wantBank and self.gridConfig:get("bankEnabled") == true
                and os.clock() >= self._bankNextTryAt then
                local _, bankSeedId = self.gridConfig:resolveBlockAndSeed()
                local bankSeedCnt = bankSeedId > 0 and self.adapter:getInventoryCount(bankSeedId) or 0
                local threshold = tonumber(self.gridConfig:get("bankSeedThreshold")) or 200
                wantBank = bankSeedCnt >= threshold
            end
            if wantBank then
                self._bankRequested = false
                local bankOk = self:_runBankTrip(shouldContinue)
                if not bankOk then
                    self._bankNextTryAt = os.clock() + 15
                end
                if not shouldContinue() then return end
            end

            self.stats.totalCycles = self.stats.totalCycles + 1

            if putErr or breakErr then
                self._consecutiveErrors = self._consecutiveErrors + 1
                if self._consecutiveErrors >= 5 then
                    self:stop("Too many consecutive PUT/BREAK failures: " .. tostring(self.lastError))
                    return
                end
            elseif placed == 0 and broken == 0 then
                self._consecutiveErrors = self._consecutiveErrors + 1
                if self._consecutiveErrors >= 4 then
                    self:stop("PNB stuck: no blocks placed or broken in 4 cycles")
                    return
                end
                task.wait(0.25)
            end

            -- STEP 5: REPEAT CHECK
            if self.gridConfig:get("pnbAutoRepeat") ~= true then
                self:stop(string.format("Completed 1 PNB cycle (Placed: %d, Broken: %d)", placed, broken))
                return
            end

            local scanDelay = math.max(0.03, (tonumber(self.gridConfig:get("magnetScanDelayMs")) or 80) / 1000)
            self.state = "WAITING"
            self.activity = string.format("Cycle #%d done (+%d put, +%d break)", self.stats.totalCycles, placed, broken)
            self:_emit()
            task.wait(scanDelay)
        end)

        if not okCycle then
            self._consecutiveErrors = self._consecutiveErrors + 1
            self.lastError = tostring(errCycle)
            self:_log("ERROR", "AUTO PNB WORKER ERROR: " .. self.lastError)
            if self._consecutiveErrors >= 3 then
                self:stop("Fatal worker error: " .. self.lastError)
                return
            end
            task.wait(0.5)
        end
    end
end

function AutoPNB:getLiveSnapshot()
    local fx, fy = self:_getAnchorTile()
    local blockId, seedId = self.gridConfig:resolveBlockAndSeed()
    local bCnt = blockId > 0 and self.adapter:getInventoryCount(blockId) or 0
    local sCnt = seedId > 0 and self.adapter:getInventoryCount(seedId) or 0
    local putSel = self.gridConfig:countSelected("PUT")
    local breakSel = self.gridConfig:countSelected("BREAK")
    local magSnap = self.autoMagnet and self.autoMagnet:getLiveSnapshot() or {
        magnetStatus = "OFF",
        collectedSeeds = 0,
        collectedBlocks = 0,
        collectedGems = 0,
        totalCollected = 0,
        pickupSuccess = 0,
        pickupFailed = 0,
        pickupOutOfRange = 0,
    }

    local statusFlag = "OFF"
    if self.running then
        statusFlag = self.paused and "PAUSED" or "ON"
    end

    local posText = (fx and fy) and string.format("%d, %d", fx, fy) or "-, -"
    local gridPosText = self.activeTile
        and string.format("(%d,%d) [rel %d,%d] %s", self.activeTile.wx, self.activeTile.wy, self.activeTile.dx, self.activeTile.dy, self.activeTile.action)
        or posText

    local blockName = blockId > 0 and self.adapter:getItemName(blockId) or "None"
    local seedName = seedId > 0 and self.adapter:getItemName(seedId) or "None"

    return {
        pnbStatus = statusFlag,
        state = self.state,
        putStatus = self.putStatus,
        breakStatus = self.breakStatus,
        gridSelectionStatus = string.format("PUT: %d | BREAK: %d", putSel, breakSel),
        currentGridPos = gridPosText,
        charPos = posText,
        totalPlaced = self.stats.totalPlaced,
        totalBroken = self.stats.totalBroken,
        totalCycles = self.stats.totalCycles,
        putSelectedCount = putSel,
        breakSelectedCount = breakSel,
        currentInventory = string.format("Blk: %d | Seed: %d", bCnt, sCnt),
        activeBlockLabel = string.format("Block: %s (#%d) [x%d]  •  Seed: %s (#%d) [x%d]", blockName, blockId, bCnt, seedName, seedId, sCnt),
        activeBlockCount = bCnt,
        activity = self.activity,
        lastError = self.lastError,
        runtimeSec = self:getRuntimeSec(),
        bankStatus = self.bankStatus,
        bankSeedText = string.format("%d / %d", sCnt, tonumber(self.gridConfig:get("bankSeedThreshold")) or 200),
        bankTotal = string.format("%d seed (%d trip)", self.bankStats.banked, self.bankStats.trips),

        takeStatus = self.takeStatus,
        takeBlockText = string.format("%d (min %d)", bCnt, tonumber(self.gridConfig:get("takeMinBlocks")) or 0),
        takeTotal = string.format("%d block (%d trip)", self.takeStats.taken, self.takeStats.trips),

        magnetStatus = magSnap.magnetStatus,
        collectedSeeds = magSnap.collectedSeeds,
        collectedBlocks = magSnap.collectedBlocks,
        collectedGems = magSnap.collectedGems,
        totalCollected = magSnap.totalCollected,
        pickupSuccess = magSnap.pickupSuccess,
        pickupFailed = magSnap.pickupFailed,
        pickupOutOfRange = magSnap.pickupOutOfRange,
    }
end

function AutoPNB:cleanup()
    self:stop("Module cleanup")
end

return AutoPNB
