-- RotationMonitor.luau
-- Dedicated telemetry and live snapshot aggregator for Auto Rotasi.

local RotationMonitor = {}
RotationMonitor.__index = RotationMonitor

function RotationMonitor.new(adapter, rotConfig, rotState)
    local self = setmetatable({}, RotationMonitor)
    self.adapter = adapter
    self.rotConfig = rotConfig
    self.rotState = rotState

    self.running = false
    self.paused = false
    self.startedAt = 0
    self.stoppedDurationSec = 0
    self.harvestedCount = 0
    self.plantedCount = 0
    self.pnbCount = 0
    self.collectedCount = 0
    self.readyPlants = 0
    self.emptyPlantTiles = 0
    self.worldObjects = 0
    self.movementStatus = "Idle"
    self.connectStatus = "Checking..."
    self.lastError = "None"
    self._listeners = {}

    self._cachedBlockCount = 0
    self._cachedSeedCount = 0
    self._lastInvPollAt = 0
    self._lastWorldPollAt = 0
    return self
end

function RotationMonitor:setStatusFlags(running, paused)
    local wasRunning = self.running
    self.running = (running == true)
    self.paused = (paused == true)
    if self.running and not wasRunning then
        self.startedAt = os.clock()
        self.stoppedDurationSec = 0
    elseif not self.running and wasRunning and self.startedAt > 0 then
        self.stoppedDurationSec = math.max(0, os.clock() - self.startedAt)
    end
    self:_emit()
end

function RotationMonitor:getRuntimeSec()
    if self.running and self.startedAt > 0 then
        return math.max(0, os.clock() - self.startedAt)
    end
    return self.stoppedDurationSec or 0
end

function RotationMonitor:setMovementStatus(text)
    self.movementStatus = tostring(text or "Idle")
    self:_emit()
end

function RotationMonitor:setConnectStatus(text)
    self.connectStatus = tostring(text or "-")
    self:_emit()
end

function RotationMonitor:setWorldScanCounts(readyCount, emptyCount, dropCount)
    if readyCount ~= nil then self.readyPlants = math.max(0, math.floor(tonumber(readyCount) or 0)) end
    if emptyCount ~= nil then self.emptyPlantTiles = math.max(0, math.floor(tonumber(emptyCount) or 0)) end
    if dropCount ~= nil then self.worldObjects = math.max(0, math.floor(tonumber(dropCount) or 0)) end
    self._lastWorldPollAt = os.clock()
end

function RotationMonitor:recordHarvest(n)
    self.harvestedCount = self.harvestedCount + (tonumber(n) or 1)
    self._lastInvPollAt = 0
    self:_emit()
end

function RotationMonitor:recordPlant(n)
    self.plantedCount = self.plantedCount + (tonumber(n) or 1)
    self._lastInvPollAt = 0
    self:_emit()
end

function RotationMonitor:recordPnb(n)
    self.pnbCount = self.pnbCount + (tonumber(n) or 1)
    self._lastInvPollAt = 0
    self:_emit()
end

function RotationMonitor:recordCollected(n)
    self.collectedCount = self.collectedCount + (tonumber(n) or 1)
    self._lastInvPollAt = 0
    self:_emit()
end

function RotationMonitor:setLastError(errMsg)
    local s = tostring(errMsg or "None")
    self.lastError = (s ~= "") and s or "None"
    self:_emit()
end

function RotationMonitor:resetStats()
    self.harvestedCount = 0
    self.plantedCount = 0
    self.pnbCount = 0
    self.collectedCount = 0
    self.readyPlants = 0
    self.emptyPlantTiles = 0
    self.worldObjects = 0
    self.stoppedDurationSec = 0
    if self.running then
        self.startedAt = os.clock()
    else
        self.startedAt = 0
    end
    self.movementStatus = "Idle"
    self.lastError = "None"
    self._lastInvPollAt = 0
    self._lastWorldPollAt = 0
    self:_emit()
end

function RotationMonitor:invalidateInventoryCache()
    self._lastInvPollAt = 0
end

function RotationMonitor:getCounts(forceRefresh)
    local now = os.clock()
    if not forceRefresh and (now - self._lastInvPollAt) < 0.45 then
        return self._cachedBlockCount, self._cachedSeedCount
    end
    local blockId = math.floor(tonumber(self.rotConfig:get("rotationBlockID")) or 0)
    local seedId = self.rotConfig:resolveSeedId()
    local bCnt = blockId > 0 and self.adapter:getInventoryCount(blockId) or 0
    local sCnt = seedId > 0 and self.adapter:getInventoryCount(seedId) or 0
    self._cachedBlockCount = bCnt
    self._cachedSeedCount = sCnt
    self._lastInvPollAt = now
    return bCnt, sCnt
end

function RotationMonitor:getLiveSnapshot()
    local statusText = "OFF"
    if self.running then
        statusText = self.paused and "PAUSED" or "ON"
    end
    local worldName = self.adapter:getWorldName()
    if worldName == "" then
        worldName = "-"
    end
    local connOk, connDesc = self.adapter:isWorldConnected()
    local connLabel = connOk and ("Connected (" .. worldName .. ")") or ("Disconnected: " .. tostring(connDesc))
    local fx, fy = self.adapter:getFeetTile()
    local posLabel = (fx and fy) and string.format("%d, %d", fx, fy) or "-, -"

    local blockCnt, seedCnt = self:getCounts(false)
    local now = os.clock()
    if (now - self._lastWorldPollAt) >= 1.5 then
        self.worldObjects = #(self.adapter:getDrops())
        self._lastWorldPollAt = now
    end

    return {
        rotationStatus = statusText,
        currentState = self.rotState:getState(),
        currentActivity = self.rotState:getActivity(),
        currentWorld = worldName,
        connectStatus = connLabel,
        movementStatus = self.movementStatus,
        playerPos = posLabel,
        playerX = fx or 0,
        playerY = fy or 0,
        currentBlockCount = blockCnt,
        currentSeedCount = seedCnt,
        readyPlants = self.readyPlants,
        emptyPlantTiles = self.emptyPlantTiles,
        worldObjects = self.worldObjects,
        harvestedCount = self.harvestedCount,
        pnbCount = self.pnbCount,
        plantedCount = self.plantedCount,
        collectedCount = self.collectedCount,
        runtimeSec = self:getRuntimeSec(),
        lastError = self.lastError,
    }
end

function RotationMonitor:subscribe(cb)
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

function RotationMonitor:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb)
    end
end

return RotationMonitor
