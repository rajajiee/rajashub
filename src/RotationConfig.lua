-- RotationConfig.luau
-- Schema defaults, normalization, and strict validation for Auto Rotasi settings.
-- Integrated with ConfigManager for per-account JSON persistence.

local RotationConfig = {}
RotationConfig.__index = RotationConfig

RotationConfig.DEFAULTS = {
    -- General Settings (always forced OFF on boot)
    rotationEnabled = false,
    rotationWorldName = "",
    rotationDoorID = "",
    rotationWorldList = "",        -- daftar world rotasi (pisah koma). Kosong = pakai rotationWorldName.
    rotationWorldIndex = 1,        -- checkpoint: world ke berapa yang sedang dikerjakan
    rotationWorldIndexAt = 0,      -- checkpoint: kapan (os.time) disimpan; berlaku 6 jam
    rotationBlockID = 4584,
    rotationSeedID = 4585,
    rotationAutoSeedID = true,
    rotationAutoCollect = true,
    rotationAutoWalk = true,

    -- Harvest Settings
    rotationHarvestEnabled = true,
    rotationHarvestDelayMs = 150,
    rotationMaxBlock = 180,

    -- PNB Settings
    rotationPNBEnabled = true,
    rotationPNBDelayMs = 120,
    rotationPNBActionDelayMs = 100,
    rotationPNBWidth = 5,
    rotationPNBDirection = "UP",
    rotationPNBStartX = 3,
    rotationPNBStartY = 1,

    -- Plant Settings
    rotationPlantEnabled = true,
    rotationPlantDelayMs = 120,
    rotationTargetSeed = 40,

    -- Collect Settings
    rotationCollectAfterHarvest = true,
    rotationCollectAfterPNB = true,
    rotationCollectDelayMs = 5,

    -- Safety Settings
    rotationMaxRetries = 5,
    rotationStuckTimeoutSec = 15,
    rotationScanDelayMs = 100,
    rotationStopOnWorldDisconnect = true,
}

local VALID_WIDTHS = { [1] = true, [3] = true, [5] = true }
local VALID_DIRS = { UP = true, DOWN = true }

local function clampNumber(val, minV, maxV, fallback)
    local n = tonumber(val)
    if not n or n ~= n or math.abs(n) == math.huge then
        return fallback
    end
    if minV and n < minV then n = minV end
    if maxV and n > maxV then n = maxV end
    return n
end

local function normalizeBool(val, fallback)
    if type(val) == "boolean" then
        return val
    end
    return fallback
end

local function normalizeWorldName(val)
    if type(val) ~= "string" then
        return ""
    end
    local trimmed = val:gsub("^%s+", ""):gsub("%s+$", "")
    return string.upper(trimmed)
end

-- Daftar world: dipisah koma / titik koma / spasi / baris baru, huruf besar, tanpa duplikat (maks 50).
local function normalizeWorldList(val)
    if type(val) ~= "string" then
        return ""
    end
    local out, seen = {}, {}
    for token in string.gmatch(val, "[^,;%s]+") do
        local name = string.upper(token)
        if not seen[name] and #out < 50 then
            seen[name] = true
            table.insert(out, name)
        end
    end
    return table.concat(out, ",")
end

local function normalizeDoorId(val)
    if type(val) ~= "string" and type(val) ~= "number" then
        return ""
    end
    local s = tostring(val):gsub("^%s+", ""):gsub("%s+$", "")
    return s
end

local function pick(src, key, legacyKey)
    if src[key] ~= nil then
        return src[key]
    end
    if legacyKey and src[legacyKey] ~= nil then
        return src[legacyKey]
    end
    return nil
end

function RotationConfig.normalize(raw)
    local d = RotationConfig.DEFAULTS
    local src = type(raw) == "table" and raw or {}

    local rawWidth = math.floor(clampNumber(pick(src, "rotationPNBWidth", "rotPnbWidth"), 1, 5, d.rotationPNBWidth))
    local width = VALID_WIDTHS[rawWidth] and rawWidth or d.rotationPNBWidth

    local dirVal = pick(src, "rotationPNBDirection", "rotPnbDirection")
    local rawDir = type(dirVal) == "string" and string.upper(dirVal) or d.rotationPNBDirection
    local dir = VALID_DIRS[rawDir] and rawDir or d.rotationPNBDirection

    local autoSeed = normalizeBool(src.rotationAutoSeedID, d.rotationAutoSeedID)
    local blockId = math.floor(clampNumber(pick(src, "rotationBlockID", "rotBlockId"), 0, 999999, d.rotationBlockID))
    local rawSeed = pick(src, "rotationSeedID", "rotSeedId")
    local seedId = math.floor(clampNumber(rawSeed, 0, 999999, d.rotationSeedID))
    if autoSeed and blockId > 0 and rawSeed == nil then
        seedId = blockId + 1
    end

    return {
        rotationEnabled = false,
        rotationWorldName = normalizeWorldName(pick(src, "rotationWorldName", "rotWorldName")),
        rotationDoorID = normalizeDoorId(src.rotationDoorID),
        rotationWorldList = normalizeWorldList(src.rotationWorldList),
        rotationWorldIndex = math.floor(clampNumber(src.rotationWorldIndex, 1, 50, d.rotationWorldIndex)),
        rotationWorldIndexAt = math.floor(clampNumber(src.rotationWorldIndexAt, 0, 4102444800, d.rotationWorldIndexAt)),
        rotationBlockID = blockId,
        rotationSeedID = seedId,
        rotationAutoSeedID = autoSeed,
        rotationAutoCollect = normalizeBool(src.rotationAutoCollect, d.rotationAutoCollect),
        rotationAutoWalk = normalizeBool(src.rotationAutoWalk, d.rotationAutoWalk),

        rotationHarvestEnabled = normalizeBool(pick(src, "rotationHarvestEnabled", "rotAutoHarvest"), d.rotationHarvestEnabled),
        rotationHarvestDelayMs = math.floor(clampNumber(pick(src, "rotationHarvestDelayMs", "rotHarvestDelayMs"), 50, 5000, d.rotationHarvestDelayMs)),
        rotationMaxBlock = math.floor(clampNumber(pick(src, "rotationMaxBlock", "rotMaxBlockThreshold"), 1, 400, d.rotationMaxBlock)),

        rotationPNBEnabled = normalizeBool(pick(src, "rotationPNBEnabled", "rotAutoPnb"), d.rotationPNBEnabled),
        rotationPNBDelayMs = math.floor(clampNumber(pick(src, "rotationPNBDelayMs", "rotPnbDelayMs"), 50, 5000, d.rotationPNBDelayMs)),
        rotationPNBActionDelayMs = math.floor(clampNumber(src.rotationPNBActionDelayMs, 20, 5000, d.rotationPNBActionDelayMs)),
        rotationPNBWidth = width,
        rotationPNBDirection = dir,
        rotationPNBStartX = math.floor(clampNumber(pick(src, "rotationPNBStartX", "rotPnbX"), 0, 500, d.rotationPNBStartX)),
        rotationPNBStartY = math.floor(clampNumber(pick(src, "rotationPNBStartY", "rotPnbY"), 0, 500, d.rotationPNBStartY)),

        rotationPlantEnabled = normalizeBool(pick(src, "rotationPlantEnabled", "rotAutoPlant"), d.rotationPlantEnabled),
        rotationPlantDelayMs = math.floor(clampNumber(pick(src, "rotationPlantDelayMs", "rotPlantDelayMs"), 50, 5000, d.rotationPlantDelayMs)),
        rotationTargetSeed = math.floor(clampNumber(pick(src, "rotationTargetSeed", "rotSeedThreshold"), 1, 400, d.rotationTargetSeed)),

        rotationCollectAfterHarvest = normalizeBool(src.rotationCollectAfterHarvest, d.rotationCollectAfterHarvest),
        rotationCollectAfterPNB = normalizeBool(src.rotationCollectAfterPNB, d.rotationCollectAfterPNB),
        rotationCollectDelayMs = math.floor(clampNumber(src.rotationCollectDelayMs, 0, 500, d.rotationCollectDelayMs)),

        rotationMaxRetries = math.floor(clampNumber(src.rotationMaxRetries, 1, 20, d.rotationMaxRetries)),
        rotationStuckTimeoutSec = clampNumber(src.rotationStuckTimeoutSec, 3, 120, d.rotationStuckTimeoutSec),
        rotationScanDelayMs = math.floor(clampNumber(src.rotationScanDelayMs, 20, 2000, d.rotationScanDelayMs)),
        rotationStopOnWorldDisconnect = normalizeBool(src.rotationStopOnWorldDisconnect, d.rotationStopOnWorldDisconnect),
    }
end

function RotationConfig.validate(tbl)
    if type(tbl) ~= "table" then
        return false, "Rotation configuration must be a table"
    end
    if type(tbl.rotationBlockID) ~= "number" or tbl.rotationBlockID < 0 or tbl.rotationBlockID > 999999 then
        return false, "rotationBlockID out of range (0..999999)"
    end
    if type(tbl.rotationSeedID) ~= "number" or tbl.rotationSeedID < 0 or tbl.rotationSeedID > 999999 then
        return false, "rotationSeedID out of range (0..999999)"
    end
    if type(tbl.rotationHarvestDelayMs) ~= "number" or tbl.rotationHarvestDelayMs < 50 or tbl.rotationHarvestDelayMs > 5000 then
        return false, "rotationHarvestDelayMs out of range (50..5000)"
    end
    if type(tbl.rotationMaxBlock) ~= "number" or tbl.rotationMaxBlock < 1 or tbl.rotationMaxBlock > 400 then
        return false, "rotationMaxBlock out of range (1..400)"
    end
    if type(tbl.rotationPNBDelayMs) ~= "number" or tbl.rotationPNBDelayMs < 50 or tbl.rotationPNBDelayMs > 5000 then
        return false, "rotationPNBDelayMs out of range (50..5000)"
    end
    if type(tbl.rotationPNBActionDelayMs) ~= "number" or tbl.rotationPNBActionDelayMs < 20 or tbl.rotationPNBActionDelayMs > 5000 then
        return false, "rotationPNBActionDelayMs out of range (20..5000)"
    end
    if not VALID_WIDTHS[tbl.rotationPNBWidth] then
        return false, "rotationPNBWidth must be 1, 3, or 5"
    end
    if not VALID_DIRS[tbl.rotationPNBDirection] then
        return false, "rotationPNBDirection must be UP or DOWN"
    end
    if type(tbl.rotationPNBStartX) ~= "number" or tbl.rotationPNBStartX < 0 or tbl.rotationPNBStartX > 500 then
        return false, "rotationPNBStartX out of range (0..500)"
    end
    if type(tbl.rotationPNBStartY) ~= "number" or tbl.rotationPNBStartY < 0 or tbl.rotationPNBStartY > 500 then
        return false, "rotationPNBStartY out of range (0..500)"
    end
    if type(tbl.rotationPlantDelayMs) ~= "number" or tbl.rotationPlantDelayMs < 50 or tbl.rotationPlantDelayMs > 5000 then
        return false, "rotationPlantDelayMs out of range (50..5000)"
    end
    if type(tbl.rotationTargetSeed) ~= "number" or tbl.rotationTargetSeed < 1 or tbl.rotationTargetSeed > 400 then
        return false, "rotationTargetSeed out of range (1..400)"
    end
    if type(tbl.rotationCollectDelayMs) ~= "number" or tbl.rotationCollectDelayMs < 0 or tbl.rotationCollectDelayMs > 500 then
        return false, "rotationCollectDelayMs out of range (0..500)"
    end
    if type(tbl.rotationMaxRetries) ~= "number" or tbl.rotationMaxRetries < 1 or tbl.rotationMaxRetries > 20 then
        return false, "rotationMaxRetries out of range (1..20)"
    end
    if type(tbl.rotationStuckTimeoutSec) ~= "number" or tbl.rotationStuckTimeoutSec < 3 or tbl.rotationStuckTimeoutSec > 120 then
        return false, "rotationStuckTimeoutSec out of range (3..120)"
    end
    if type(tbl.rotationScanDelayMs) ~= "number" or tbl.rotationScanDelayMs < 20 or tbl.rotationScanDelayMs > 2000 then
        return false, "rotationScanDelayMs out of range (20..2000)"
    end
    return true, nil
end

function RotationConfig.new(configManager, adapter)
    local self = setmetatable({}, RotationConfig)
    self.config = configManager
    self.adapter = adapter
    return self
end

function RotationConfig:get(key)
    return self.config:get(key)
end

function RotationConfig:set(key, value)
    return self.config:set(key, value)
end

function RotationConfig:resolveSeedId()
    local blockId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
    local autoSeed = self.config:get("rotationAutoSeedID") == true
    local seedId = math.floor(tonumber(self.config:get("rotationSeedID")) or 0)

    if autoSeed and blockId > 0 then
        if self.adapter and type(self.adapter.inferSeedId) == "function" then
            local inferred = self.adapter:inferSeedId(blockId)
            if inferred then
                return inferred, true
            end
        end
        return blockId + 1, true
    end

    if seedId > 0 then
        return seedId, false
    end

    if blockId > 0 and self.adapter and type(self.adapter.inferSeedId) == "function" then
        local inferred = self.adapter:inferSeedId(blockId)
        if inferred then
            return inferred, true
        end
    end
    return 0, false
end

function RotationConfig:validateLiveSetup()
    local harvestOn = self:get("rotationHarvestEnabled") == true
    local pnbOn = self:get("rotationPNBEnabled") == true
    local plantOn = self:get("rotationPlantEnabled") == true
    if not (harvestOn or pnbOn or plantOn) then
        return false, "Enable at least one mode (Harvest / PNB / Plant)"
    end

    local blockId = math.floor(tonumber(self:get("rotationBlockID")) or 0)
    local seedId = self:resolveSeedId()

    if pnbOn then
        if blockId <= 0 then
            return false, "Block ID is required for Auto PNB"
        end
        if self.adapter and type(self.adapter.isValidBlockId) == "function" then
            local okB, errB = self.adapter:isValidBlockId(blockId)
            if not okB then
                return false, errB or ("Invalid Block ID #" .. tostring(blockId))
            end
        end
    elseif blockId > 0 and self.adapter and type(self.adapter.isValidBlockId) == "function" then
        local okB, errB = self.adapter:isValidBlockId(blockId)
        if not okB then
            return false, errB or ("Invalid Block ID #" .. tostring(blockId))
        end
    end

    if plantOn then
        if seedId <= 0 then
            return false, "Seed ID is required for Auto Plant"
        end
        if self.adapter and type(self.adapter.isValidSeedId) == "function" then
            local okS, errS = self.adapter:isValidSeedId(seedId)
            if not okS then
                return false, errS or ("Invalid Seed ID #" .. tostring(seedId))
            end
        end
    elseif seedId > 0 and self.adapter and type(self.adapter.isValidSeedId) == "function" then
        local okS, errS = self.adapter:isValidSeedId(seedId)
        if not okS then
            return false, errS or ("Invalid Seed ID #" .. tostring(seedId))
        end
    end

    return true, {
        worldName = tostring(self:get("rotationWorldName") or ""),
        doorId = tostring(self:get("rotationDoorID") or ""),
        blockId = blockId,
        seedId = seedId,
    }
end

return RotationConfig
