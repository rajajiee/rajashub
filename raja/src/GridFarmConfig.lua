-- GridFarmConfig.luau
-- Defaults, normalization, validation, coordinate conversion, and preset management
-- for Custom Grid Farm (separate PUT GRID & BREAK GRID), Auto PNB, and Auto Magnet Collect.

local GridFarmConfig = {}
GridFarmConfig.__index = GridFarmConfig

local DEFAULT_PUT_GRID = {
    ["-2,-1"] = true,
    ["-1,-1"] = true,
    ["0,-1"] = true,
    ["1,-1"] = true,
    ["2,-1"] = true,
}

local DEFAULT_BREAK_GRID = {
    ["-2,-1"] = true,
    ["-1,-1"] = true,
    ["0,-1"] = true,
    ["1,-1"] = true,
    ["2,-1"] = true,
}

local function cloneBoolMap(tbl)
    local out = {}
    if type(tbl) ~= "table" then
        return out
    end
    for k, v in pairs(tbl) do
        if type(k) == "string" and v == true then
            local dx, dy = k:match("^(-?%d+),(-?%d+)$")
            if dx and dy then
                local nx = math.floor(tonumber(dx))
                local ny = math.floor(tonumber(dy))
                if not (nx == 0 and ny == 0) then
                    out[string.format("%d,%d", nx, ny)] = true
                end
            end
        end
    end
    return out
end

local function clonePresets(rawPresets)
    local out = {}
    if type(rawPresets) == "table" then
        for name, p in pairs(rawPresets) do
            if type(name) == "string" and name ~= "" and type(p) == "table" then
                local w = math.clamp(math.floor(tonumber(p.width) or 5), 1, 11)
                local h = math.clamp(math.floor(tonumber(p.height) or 5), 1, 11)
                out[name] = {
                    width = w,
                    height = h,
                    putGrid = cloneBoolMap(p.putGrid),
                    breakGrid = cloneBoolMap(p.breakGrid),
                }
            end
        end
    end
    return out
end

GridFarmConfig.BUILTIN_PRESETS = {
    ["5x1 Above"] = {
        width = 5,
        height = 5,
        putGrid = { ["-2,-1"] = true, ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true, ["2,-1"] = true },
        breakGrid = { ["-2,-1"] = true, ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true, ["2,-1"] = true },
    },
    ["3x1 Above"] = {
        width = 5,
        height = 5,
        putGrid = { ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true },
        breakGrid = { ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true },
    },
    ["5x1 Below"] = {
        width = 5,
        height = 5,
        putGrid = { ["-2,1"] = true, ["-1,1"] = true, ["1,1"] = true, ["2,1"] = true },
        breakGrid = { ["-2,1"] = true, ["-1,1"] = true, ["1,1"] = true, ["2,1"] = true },
    },
    ["3x2 Sides"] = {
        width = 5,
        height = 5,
        putGrid = { ["-1,-1"] = true, ["-1,0"] = true, ["1,-1"] = true, ["1,0"] = true },
        breakGrid = { ["-1,-1"] = true, ["-1,0"] = true, ["1,-1"] = true, ["1,0"] = true },
    },
    ["Cross Around"] = {
        width = 3,
        height = 3,
        putGrid = { ["0,-1"] = true, ["-1,0"] = true, ["1,0"] = true, ["0,1"] = true },
        breakGrid = { ["0,-1"] = true, ["-1,0"] = true, ["1,0"] = true, ["0,1"] = true },
    },
}

GridFarmConfig.DEFAULTS = {
    -- Auto PNB Master & Execution (runtime flag always forced OFF on boot)
    pnbEnabled = false,
    pnbUseCustomGrid = true,
    pnbPlaceDelayMs = 120,
    pnbBreakDelayMs = 100,
    pnbWidth = 5,
    pnbHeight = 5,
    pnbDirection = "UP",
    pnbStartX = 0,
    pnbStartY = 0,
    pnbUseStartPos = false,
    pnbAutoRepeat = true,
    pnbCollectAfterPNB = true,
    pnbCollectAfterBreak = true,
    pnbMaxHitsPerTile = 20,

    -- Custom Grid Farm (strictly separate PUT and BREAK maps keyed by relative "dx,dy")
    gridWidth = 5,
    gridHeight = 5,
    pnbPutGrid = cloneBoolMap(DEFAULT_PUT_GRID),
    pnbBreakGrid = cloneBoolMap(DEFAULT_BREAK_GRID),
    pnbGridPresets = {},
    pnbActivePreset = "5x1 Above",

    -- Auto Magnet Collect Settings (real API only; no walk, no fake magnet)
    magnetEnabled = true,
    magnetCollectSeed = true,
    magnetCollectBlock = true,
    magnetCollectGems = true,
    magnetCollectAfterBreak = true,
    magnetCollectAfterPNB = true,
    magnetCollectDelayMs = 0,
    magnetCollectRadius = 5.0,
    magnetScanDelayMs = 40,
    magnetMaxRetries = 2,
    magnetAutoRetry = true,
    magnetContinuous = true,
    magnetParallel = true,
    magnetParallelBatch = 8,
    magnetProbeEarly = false,

    -- Auto Bank Seed
    bankEnabled = false,
    bankSeedThreshold = 200,
    bankX = 0,
    bankY = 0,
    bankKeepSeed = 0,
    bankStackSize = 200,
    bankDropDelayMs = 350,
    bankDropRemote = "",
    -- Auto Take Block
    takeEnabled = false,
    takeX = 0,
    takeY = 0,
    takeMinBlocks = 0,
    takeRadius = 6.0,
    takeWaitSec = 6.0,
}

local VALID_DIRS = { UP = true, DOWN = true, LEFT = true, RIGHT = true, CUSTOM = true }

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

function GridFarmConfig.makeKey(dx, dy)
    return string.format("%d,%d", math.floor(tonumber(dx) or 0), math.floor(tonumber(dy) or 0))
end

function GridFarmConfig.parseKey(key)
    if type(key) ~= "string" then
        return nil, nil
    end
    local dx, dy = key:match("^(-?%d+),(-?%d+)$")
    if not dx or not dy then
        return nil, nil
    end
    return math.floor(tonumber(dx)), math.floor(tonumber(dy))
end

function GridFarmConfig.getCenter(width, height)
    local w = math.max(1, math.floor(tonumber(width) or 5))
    local h = math.max(1, math.floor(tonumber(height) or 5))
    return math.floor(w / 2), math.floor(h / 2)
end

function GridFarmConfig.getRelativeBounds(width, height)
    local w = math.max(1, math.floor(tonumber(width) or 5))
    local h = math.max(1, math.floor(tonumber(height) or 5))
    local cx, cy = GridFarmConfig.getCenter(w, h)
    return -cx, (w - 1) - cx, -cy, (h - 1) - cy
end

function GridFarmConfig.isInBounds(dx, dy, width, height)
    local minDx, maxDx, minDy, maxDy = GridFarmConfig.getRelativeBounds(width, height)
    return dx >= minDx and dx <= maxDx and dy >= minDy and dy <= maxDy
end

function GridFarmConfig.deepClone(val)
    if type(val) ~= "table" then
        return val
    end
    local out = {}
    for k, v in pairs(val) do
        out[k] = GridFarmConfig.deepClone(v)
    end
    return out
end

function GridFarmConfig.normalize(raw)
    local d = GridFarmConfig.DEFAULTS
    local src = type(raw) == "table" and raw or {}

    local rawDir = type(src.pnbDirection) == "string" and string.upper(src.pnbDirection) or d.pnbDirection
    local dir = VALID_DIRS[rawDir] and rawDir or d.pnbDirection

    local gW = math.floor(clampNumber(src.gridWidth, 1, 11, d.gridWidth))
    local gH = math.floor(clampNumber(src.gridHeight, 1, 11, d.gridHeight))

    local putGrid = (type(src.pnbPutGrid) == "table") and cloneBoolMap(src.pnbPutGrid) or cloneBoolMap(DEFAULT_PUT_GRID)
    local breakGrid = (type(src.pnbBreakGrid) == "table") and cloneBoolMap(src.pnbBreakGrid) or cloneBoolMap(DEFAULT_BREAK_GRID)

    return {
        pnbEnabled = false,
        pnbUseCustomGrid = normalizeBool(src.pnbUseCustomGrid, d.pnbUseCustomGrid),
        pnbPlaceDelayMs = math.floor(clampNumber(src.pnbPlaceDelayMs, 30, 5000, d.pnbPlaceDelayMs)),
        pnbBreakDelayMs = math.floor(clampNumber(src.pnbBreakDelayMs, 20, 5000, d.pnbBreakDelayMs)),
        pnbWidth = math.floor(clampNumber(src.pnbWidth, 1, 11, d.pnbWidth)),
        pnbHeight = math.floor(clampNumber(src.pnbHeight, 1, 11, d.pnbHeight)),
        pnbDirection = dir,
        pnbStartX = math.floor(clampNumber(src.pnbStartX, 0, 500, d.pnbStartX)),
        pnbStartY = math.floor(clampNumber(src.pnbStartY, 0, 500, d.pnbStartY)),
        pnbUseStartPos = normalizeBool(src.pnbUseStartPos, d.pnbUseStartPos),
        pnbAutoRepeat = normalizeBool(src.pnbAutoRepeat, d.pnbAutoRepeat),
        pnbCollectAfterPNB = normalizeBool(src.pnbCollectAfterPNB, d.pnbCollectAfterPNB),
        pnbCollectAfterBreak = normalizeBool(src.pnbCollectAfterBreak, d.pnbCollectAfterBreak),
        pnbMaxHitsPerTile = math.floor(clampNumber(src.pnbMaxHitsPerTile, 1, 50, d.pnbMaxHitsPerTile)),

        gridWidth = gW,
        gridHeight = gH,
        pnbPutGrid = putGrid,
        pnbBreakGrid = breakGrid,
        pnbGridPresets = clonePresets(src.pnbGridPresets),
        pnbActivePreset = type(src.pnbActivePreset) == "string" and src.pnbActivePreset or d.pnbActivePreset,

        magnetEnabled = normalizeBool(src.magnetEnabled, d.magnetEnabled),
        magnetCollectSeed = normalizeBool(src.magnetCollectSeed, d.magnetCollectSeed),
        magnetCollectBlock = normalizeBool(src.magnetCollectBlock, d.magnetCollectBlock),
        magnetCollectGems = normalizeBool(src.magnetCollectGems, d.magnetCollectGems),
        magnetCollectAfterBreak = normalizeBool(src.magnetCollectAfterBreak, d.magnetCollectAfterBreak),
        magnetCollectAfterPNB = normalizeBool(src.magnetCollectAfterPNB, d.magnetCollectAfterPNB),
        magnetCollectDelayMs = math.floor(clampNumber(src.magnetCollectDelayMs, 0, 2000, d.magnetCollectDelayMs)),
        magnetCollectRadius = clampNumber(src.magnetCollectRadius, 1.0, 100.0, d.magnetCollectRadius),
        magnetScanDelayMs = math.floor(clampNumber(src.magnetScanDelayMs, 20, 2000, d.magnetScanDelayMs)),
        magnetMaxRetries = math.floor(clampNumber(src.magnetMaxRetries, 0, 10, d.magnetMaxRetries)),
        magnetAutoRetry = normalizeBool(src.magnetAutoRetry, d.magnetAutoRetry),
        magnetContinuous = normalizeBool(src.magnetContinuous, d.magnetContinuous),
        magnetParallel = normalizeBool(src.magnetParallel, d.magnetParallel),
        magnetParallelBatch = math.floor(clampNumber(src.magnetParallelBatch, 1, 30, d.magnetParallelBatch)),
        magnetProbeEarly = normalizeBool(src.magnetProbeEarly, d.magnetProbeEarly),

        bankEnabled = normalizeBool(src.bankEnabled, d.bankEnabled),
        bankSeedThreshold = math.floor(clampNumber(src.bankSeedThreshold, 1, 9999, d.bankSeedThreshold)),
        bankX = math.floor(clampNumber(src.bankX, 0, 500, d.bankX)),
        bankY = math.floor(clampNumber(src.bankY, 0, 500, d.bankY)),
        bankKeepSeed = math.floor(clampNumber(src.bankKeepSeed, 0, 9999, d.bankKeepSeed)),
        bankStackSize = math.floor(clampNumber(src.bankStackSize, 1, 9999, d.bankStackSize)),
        bankDropDelayMs = math.floor(clampNumber(src.bankDropDelayMs, 100, 5000, d.bankDropDelayMs)),
        bankDropRemote = type(src.bankDropRemote) == "string" and src.bankDropRemote or d.bankDropRemote,
        takeEnabled = normalizeBool(src.takeEnabled, d.takeEnabled),
        takeX = math.floor(clampNumber(src.takeX, 0, 500, d.takeX)),
        takeY = math.floor(clampNumber(src.takeY, 0, 500, d.takeY)),
        takeMinBlocks = math.floor(clampNumber(src.takeMinBlocks, 0, 9999, d.takeMinBlocks)),
        takeRadius = clampNumber(src.takeRadius, 1.0, 30.0, d.takeRadius),
        takeWaitSec = clampNumber(src.takeWaitSec, 1.0, 30.0, d.takeWaitSec),
    }
end

function GridFarmConfig.validate(tbl)
    if type(tbl) ~= "table" then
        return false, "Grid farm configuration must be a table"
    end
    if type(tbl.gridWidth) ~= "number" or tbl.gridWidth < 1 or tbl.gridWidth > 11 then
        return false, "gridWidth out of range (1..11)"
    end
    if type(tbl.gridHeight) ~= "number" or tbl.gridHeight < 1 or tbl.gridHeight > 11 then
        return false, "gridHeight out of range (1..11)"
    end
    if type(tbl.pnbPutGrid) ~= "table" then
        return false, "pnbPutGrid must be a table"
    end
    if type(tbl.pnbBreakGrid) ~= "table" then
        return false, "pnbBreakGrid must be a table"
    end
    if type(tbl.pnbGridPresets) ~= "table" then
        return false, "pnbGridPresets must be a table"
    end
    if type(tbl.pnbPlaceDelayMs) ~= "number" or tbl.pnbPlaceDelayMs < 30 or tbl.pnbPlaceDelayMs > 5000 then
        return false, "pnbPlaceDelayMs out of range (30..5000)"
    end
    if type(tbl.pnbBreakDelayMs) ~= "number" or tbl.pnbBreakDelayMs < 20 or tbl.pnbBreakDelayMs > 5000 then
        return false, "pnbBreakDelayMs out of range (20..5000)"
    end
    if not VALID_DIRS[tbl.pnbDirection] then
        return false, "pnbDirection invalid"
    end
    if type(tbl.magnetCollectRadius) ~= "number" or tbl.magnetCollectRadius < 1.0 or tbl.magnetCollectRadius > 100.0 then
        return false, "magnetCollectRadius out of range (1..100)"
    end
    if type(tbl.magnetCollectDelayMs) ~= "number" or tbl.magnetCollectDelayMs < 0 or tbl.magnetCollectDelayMs > 2000 then
        return false, "magnetCollectDelayMs out of range (0..2000)"
    end
    if type(tbl.magnetScanDelayMs) ~= "number" or tbl.magnetScanDelayMs < 20 or tbl.magnetScanDelayMs > 2000 then
        return false, "magnetScanDelayMs out of range (20..2000)"
    end
    if type(tbl.magnetMaxRetries) ~= "number" or tbl.magnetMaxRetries < 0 or tbl.magnetMaxRetries > 10 then
        return false, "magnetMaxRetries out of range (0..10)"
    end
    return true, nil
end

function GridFarmConfig.new(configManager, adapter)
    local self = setmetatable({}, GridFarmConfig)
    self.config = configManager
    self.adapter = adapter
    return self
end

function GridFarmConfig:get(key)
    return self.config:get(key)
end

function GridFarmConfig:set(key, value)
    return self.config:set(key, value)
end

function GridFarmConfig:getDimensions()
    local w = math.floor(tonumber(self.config:get("gridWidth")) or 5)
    local h = math.floor(tonumber(self.config:get("gridHeight")) or 5)
    return math.clamp(w, 1, 11), math.clamp(h, 1, 11)
end

function GridFarmConfig:setDimensions(w, h)
    local nw = math.clamp(math.floor(tonumber(w) or 5), 1, 11)
    local nh = math.clamp(math.floor(tonumber(h) or 5), 1, 11)
    self.config:set("gridWidth", nw)
    self.config:set("gridHeight", nh)
    self.config:set("pnbWidth", nw)
    self.config:set("pnbHeight", nh)
    return nw, nh
end

function GridFarmConfig:_gridKeyForMode(mode)
    return (string.upper(tostring(mode)) == "BREAK") and "pnbBreakGrid" or "pnbPutGrid"
end

function GridFarmConfig:getGridMap(mode)
    local key = self:_gridKeyForMode(mode)
    return cloneBoolMap(self.config:get(key))
end

function GridFarmConfig:setGridMap(mode, map)
    local key = self:_gridKeyForMode(mode)
    return self.config:set(key, cloneBoolMap(map))
end

function GridFarmConfig:isTileSelected(mode, dx, dy)
    local map = self:getGridMap(mode)
    return map[GridFarmConfig.makeKey(dx, dy)] == true
end

function GridFarmConfig:toggleTile(mode, dx, dy)
    local rx = math.floor(tonumber(dx) or 0)
    local ry = math.floor(tonumber(dy) or 0)
    if rx == 0 and ry == 0 then
        return false, "Character tile (ME) cannot be selected"
    end
    local w, h = self:getDimensions()
    if not GridFarmConfig.isInBounds(rx, ry, w, h) then
        return false, "Tile outside current grid dimensions"
    end
    local map = self:getGridMap(mode)
    local k = GridFarmConfig.makeKey(rx, ry)
    local nextState = not (map[k] == true)
    if nextState then
        map[k] = true
    else
        map[k] = nil
    end
    self:setGridMap(mode, map)
    return true, nextState
end

function GridFarmConfig:selectAll(mode)
    local w, h = self:getDimensions()
    local minDx, maxDx, minDy, maxDy = GridFarmConfig.getRelativeBounds(w, h)
    local map = {}
    for dy = minDy, maxDy do
        for dx = minDx, maxDx do
            if not (dx == 0 and dy == 0) then
                map[GridFarmConfig.makeKey(dx, dy)] = true
            end
        end
    end
    self:setGridMap(mode, map)
    return self:countSelected(mode)
end

function GridFarmConfig:clearGrid(mode)
    self:setGridMap(mode, {})
    return 0
end

function GridFarmConfig:resetDefaultGrid(mode)
    if string.upper(tostring(mode)) == "BREAK" then
        self:setGridMap("BREAK", cloneBoolMap(DEFAULT_BREAK_GRID))
    elseif string.upper(tostring(mode)) == "PUT" then
        self:setGridMap("PUT", cloneBoolMap(DEFAULT_PUT_GRID))
    else
        self:setDimensions(5, 5)
        self:setGridMap("PUT", cloneBoolMap(DEFAULT_PUT_GRID))
        self:setGridMap("BREAK", cloneBoolMap(DEFAULT_BREAK_GRID))
    end
end

function GridFarmConfig:countSelected(mode)
    local map = self:getGridMap(mode)
    local w, h = self:getDimensions()
    local n = 0
    for k, v in pairs(map) do
        if v == true then
            local dx, dy = GridFarmConfig.parseKey(k)
            if dx and dy and not (dx == 0 and dy == 0) and GridFarmConfig.isInBounds(dx, dy, w, h) then
                n = n + 1
            end
        end
    end
    return n
end

-- Returns sorted list of { dx, dy, key, wx, wy } relative to anchor (or live feet tile).
function GridFarmConfig:getSelectedOffsets(mode, anchorX, anchorY, includeOutOfGrid)
    local map = self:getGridMap(mode)
    local w, h = self:getDimensions()
    local out = {}
    for k, v in pairs(map) do
        if v == true then
            local dx, dy = GridFarmConfig.parseKey(k)
            if dx and dy and not (dx == 0 and dy == 0) then
                if includeOutOfGrid or GridFarmConfig.isInBounds(dx, dy, w, h) then
                    table.insert(out, {
                        dx = dx,
                        dy = dy,
                        key = k,
                        wx = anchorX and (anchorX + dx) or nil,
                        wy = anchorY and (anchorY + dy) or nil,
                    })
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.dy ~= b.dy then return a.dy < b.dy end
        return a.dx < b.dx
    end)
    return out
end

function GridFarmConfig:buildDirectionPattern(dir, width, height)
    local d = string.upper(tostring(dir or "UP"))
    local w = math.clamp(math.floor(tonumber(width) or 5), 1, 11)
    local h = math.clamp(math.floor(tonumber(height) or 1), 1, 11)
    local map = {}
    if d == "UP" or d == "DOWN" then
        local half = math.floor(w / 2)
        for dx = -half, w - 1 - half do
            for step = 1, math.max(1, math.min(h, 3)) do
                local dy = (d == "DOWN") and step or -step
                if not (dx == 0 and dy == 0) then
                    map[GridFarmConfig.makeKey(dx, dy)] = true
                end
            end
        end
    elseif d == "LEFT" or d == "RIGHT" then
        local half = math.floor(h / 2)
        for dy = -half, h - 1 - half do
            for step = 1, math.max(1, math.min(w, 3)) do
                local dx = (d == "LEFT") and -step or step
                if not (dx == 0 and dy == 0) then
                    map[GridFarmConfig.makeKey(dx, dy)] = true
                end
            end
        end
    end
    return map
end

function GridFarmConfig:getPresetNames()
    local names = {}
    local seen = {}
    for name in pairs(GridFarmConfig.BUILTIN_PRESETS) do
        seen[name] = true
        table.insert(names, name)
    end
    local custom = self.config:get("pnbGridPresets") or {}
    for name in pairs(custom) do
        if not seen[name] then
            seen[name] = true
            table.insert(names, name)
        end
    end
    table.sort(names)
    return names
end

function GridFarmConfig:savePreset(name)
    local clean = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if clean == "" then
        return false, "Preset name cannot be empty"
    end
    local w, h = self:getDimensions()
    local presets = clonePresets(self.config:get("pnbGridPresets"))
    presets[clean] = {
        width = w,
        height = h,
        putGrid = self:getGridMap("PUT"),
        breakGrid = self:getGridMap("BREAK"),
    }
    self.config:set("pnbGridPresets", presets)
    self.config:set("pnbActivePreset", clean)
    self.config:save()
    return true, "Saved preset: " .. clean
end

function GridFarmConfig:loadPreset(name)
    local clean = tostring(name or "")
    local custom = self.config:get("pnbGridPresets") or {}
    local p = custom[clean] or GridFarmConfig.BUILTIN_PRESETS[clean]
    if not p then
        return false, "Preset not found: " .. clean
    end
    self:setDimensions(p.width or 5, p.height or 5)
    self:setGridMap("PUT", cloneBoolMap(p.putGrid))
    self:setGridMap("BREAK", cloneBoolMap(p.breakGrid))
    self.config:set("pnbActivePreset", clean)
    return true, "Loaded preset: " .. clean
end

function GridFarmConfig:deletePreset(name)
    local clean = tostring(name or "")
    local presets = clonePresets(self.config:get("pnbGridPresets"))
    if not presets[clean] then
        return false, "Only custom saved presets can be deleted"
    end
    presets[clean] = nil
    self.config:set("pnbGridPresets", presets)
    self.config:save()
    return true, "Deleted preset: " .. clean
end

function GridFarmConfig:resolveBlockAndSeed()
    local blockId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
    local autoSeed = self.config:get("rotationAutoSeedID") == true
    local seedId = math.floor(tonumber(self.config:get("rotationSeedID")) or 0)
    if autoSeed and blockId > 0 then
        if self.adapter and type(self.adapter.inferSeedId) == "function" then
            local inferred = self.adapter:inferSeedId(blockId)
            if inferred then
                return blockId, inferred, true
            end
        end
        return blockId, blockId + 1, true
    end
    return blockId, seedId, false
end

return GridFarmConfig
