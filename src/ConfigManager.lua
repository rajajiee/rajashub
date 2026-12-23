-- ConfigManager.luau
-- Per-account JSON configuration storage under AccountConfig/<Username>.json
-- with strict schema validation, non-destructive error handling, and account isolation.

local HttpService = game:GetService("HttpService")
local RotationConfig = __require("RotationConfig")
local GridFarmConfig = __require("GridFarmConfig")

local ConfigManager = {}
ConfigManager.__index = ConfigManager

ConfigManager.FOLDER = "AccountConfig"

ConfigManager.DEFAULTS = {
    -- Fishing Settings
    selectedRodId = 0,
    selectedBaitId = 0,
    secondaryBaitId = 0,
    preferredBaitOrder = { 2914, 3012, 3014, 3016, 3018, 3020, 4246, 4248, 3098, 3218, 3432, 5528, 5526 },
    targetMode = "AutoNearest",
    targetOffsetX = 1,
    targetOffsetY = 1,
    autoEquipRod = true,

    -- Fishing Automation Settings
    autoFishingEnabled = false,
    autoCast = true,
    autoHook = true,
    autoReel = true,
    autoBait = true,
    autoSelectBait = false,
    autoSwitchBait = false,
    stopWhenSelectedBaitUnavailable = true,
    autoReconnect = true,

    -- Fishing Delay & Bite/Reel Preferences
    castingDelaySec = 0.65,
    biteTimeoutSec = 20.0,
    reelDelayMs = 60,
    autoSecretFight = true,
    resetDelaySec = 0.40,

    -- Fishing Session Preferences
    maxAttempts = 0,
    stopOnBaitEmpty = true,
    stopOnCriticalError = true,
    reconnectDelaySec = 3.0,
    maxReconnectAttempts = 5,
    lastWorldName = "",

    -- Auto BuyShop Configuration
    autoBuyShopEnabled = false,
    selectedShopItems = {},
    fastPurchaseMode = false,
    instantBuy = true,
    purchaseDelaySec = 0.25,
    autoRetry = true,
    maxPurchaseRetries = 3,
    autoSkipUnavailable = true,
    autoRefreshShop = false,
    shopCategoryFilter = "ALL",
    shopAvailableOnly = false,

    -- Auto Rotasi Configuration (merged from RotationConfig)
    rotationEnabled = RotationConfig.DEFAULTS.rotationEnabled,
    rotationWorldName = RotationConfig.DEFAULTS.rotationWorldName,
    rotationDoorID = RotationConfig.DEFAULTS.rotationDoorID,
    rotationWorldList = RotationConfig.DEFAULTS.rotationWorldList,
    rotationWorldIndex = RotationConfig.DEFAULTS.rotationWorldIndex,
    rotationWorldIndexAt = RotationConfig.DEFAULTS.rotationWorldIndexAt,
    rotationBlockID = RotationConfig.DEFAULTS.rotationBlockID,
    rotationSeedID = RotationConfig.DEFAULTS.rotationSeedID,
    rotationAutoSeedID = RotationConfig.DEFAULTS.rotationAutoSeedID,
    rotationAutoCollect = RotationConfig.DEFAULTS.rotationAutoCollect,
    rotationAutoWalk = RotationConfig.DEFAULTS.rotationAutoWalk,

    rotationHarvestEnabled = RotationConfig.DEFAULTS.rotationHarvestEnabled,
    rotationHarvestDelayMs = RotationConfig.DEFAULTS.rotationHarvestDelayMs,
    rotationMaxBlock = RotationConfig.DEFAULTS.rotationMaxBlock,

    rotationPNBEnabled = RotationConfig.DEFAULTS.rotationPNBEnabled,
    rotationPNBDelayMs = RotationConfig.DEFAULTS.rotationPNBDelayMs,
    rotationPNBActionDelayMs = RotationConfig.DEFAULTS.rotationPNBActionDelayMs,
    rotationPNBWidth = RotationConfig.DEFAULTS.rotationPNBWidth,
    rotationPNBDirection = RotationConfig.DEFAULTS.rotationPNBDirection,
    rotationPNBStartX = RotationConfig.DEFAULTS.rotationPNBStartX,
    rotationPNBStartY = RotationConfig.DEFAULTS.rotationPNBStartY,

    rotationPlantEnabled = RotationConfig.DEFAULTS.rotationPlantEnabled,
    rotationPlantDelayMs = RotationConfig.DEFAULTS.rotationPlantDelayMs,
    rotationTargetSeed = RotationConfig.DEFAULTS.rotationTargetSeed,

    rotationCollectAfterHarvest = RotationConfig.DEFAULTS.rotationCollectAfterHarvest,
    rotationCollectAfterPNB = RotationConfig.DEFAULTS.rotationCollectAfterPNB,
    rotationCollectDelayMs = RotationConfig.DEFAULTS.rotationCollectDelayMs,

    rotationMaxRetries = RotationConfig.DEFAULTS.rotationMaxRetries,
    rotationStuckTimeoutSec = RotationConfig.DEFAULTS.rotationStuckTimeoutSec,
    rotationScanDelayMs = RotationConfig.DEFAULTS.rotationScanDelayMs,
    rotationStopOnWorldDisconnect = RotationConfig.DEFAULTS.rotationStopOnWorldDisconnect,

    -- Auto DirtFarm Configuration
    dirtEnabled = false,
    dirtX0 = 0,
    dirtX1 = 0,
    dirtTopY = 1,
    dirtFloors = 28,
    dirtBlockId = 0,
    dirtHitDelayMs = 200,
    dirtDigBg = true,
    dirtPunchGap = 2,
    dirtFillGaps = true,
    dirtFinalSweep = true,
    dirtPlatforms = false,
    dirtPlatformId = 0,
    dirtStorageWorld = "",
    dirtTrash = false,
    dirtTrashIds = "",
    dirtTrashKeep = 100,
    dirtTrashRemote = "",
    dirtSeedId = 0,
    dirtSeedCount = 24,
    dirtWorlds = "",
    dirtAuto = true,
    dirtReturnX = 37,

    -- GUI Preferences
    guiPosX = -1,
    guiPosY = -1,
    guiMinimized = false,
    guiOpacity = 0.92,
}

for k, v in pairs(GridFarmConfig.DEFAULTS) do
    ConfigManager.DEFAULTS[k] = GridFarmConfig.deepClone(v)
end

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

local function normalizeBaitOrder(val, fallback)
    local src = type(val) == "table" and val or fallback
    local out = {}
    local seen = {}
    for _, v in ipairs(src) do
        local id = math.floor(tonumber(v) or 0)
        if id > 0 and not seen[id] then
            seen[id] = true
            table.insert(out, id)
        end
    end
    return out
end

local function normalizeSelectedShopItems(val)
    local out = {}
    if type(val) ~= "table" then
        return out
    end
    for k, v in pairs(val) do
        if type(k) == "string" and k ~= "" and v == true then
            out[k] = true
        elseif type(k) == "number" and type(v) == "string" and v ~= "" then
            out[v] = true
        end
    end
    return out
end

function ConfigManager.new(accountManager, logger, errorHandler)
    local self = setmetatable({}, ConfigManager)
    self.account = accountManager
    self.logger = logger
    self.errorHandler = errorHandler
    self.data = self:normalize(ConfigManager.DEFAULTS)
    self.status = "Default (Not Loaded)"
    self._listeners = {}
    return self
end

function ConfigManager:hasFileAPI()
    return type(writefile) == "function"
        and type(readfile) == "function"
        and type(isfile) == "function"
end

function ConfigManager:getFilePath(usernameOverride)
    local key = usernameOverride
        and tostring(usernameOverride):gsub("[^%w_%-]", "_")
        or self.account:getSafeKey()
    return ConfigManager.FOLDER .. "/" .. key .. ".json"
end

function ConfigManager:normalize(raw)
    local d = ConfigManager.DEFAULTS
    local src = type(raw) == "table" and raw or {}

    local targetMode = (src.targetMode == "ManualOffset") and "ManualOffset" or "AutoNearest"
    local catFilter = (type(src.shopCategoryFilter) == "string" and src.shopCategoryFilter ~= "")
        and src.shopCategoryFilter or d.shopCategoryFilter

    local rotNorm = RotationConfig.normalize(src)

    local out = {
        selectedRodId = math.floor(clampNumber(src.selectedRodId, 0, 999999, d.selectedRodId)),
        selectedBaitId = math.floor(clampNumber(src.selectedBaitId, 0, 999999, d.selectedBaitId)),
        secondaryBaitId = math.floor(clampNumber(src.secondaryBaitId, 0, 999999, d.secondaryBaitId)),
        preferredBaitOrder = normalizeBaitOrder(src.preferredBaitOrder, d.preferredBaitOrder),
        targetMode = targetMode,
        targetOffsetX = math.floor(clampNumber(src.targetOffsetX, -1, 1, d.targetOffsetX)),
        targetOffsetY = math.floor(clampNumber(src.targetOffsetY, -1, 1, d.targetOffsetY)),
        autoEquipRod = normalizeBool(src.autoEquipRod, d.autoEquipRod),

        autoFishingEnabled = false,
        autoCast = normalizeBool(src.autoCast, d.autoCast),
        autoHook = normalizeBool(src.autoHook, d.autoHook),
        autoReel = normalizeBool(src.autoReel, d.autoReel),
        autoBait = normalizeBool(src.autoBait, d.autoBait),
        autoSelectBait = normalizeBool(src.autoSelectBait, d.autoSelectBait),
        autoSwitchBait = normalizeBool(src.autoSwitchBait, d.autoSwitchBait),
        stopWhenSelectedBaitUnavailable = normalizeBool(src.stopWhenSelectedBaitUnavailable, d.stopWhenSelectedBaitUnavailable),
        autoReconnect = normalizeBool(src.autoReconnect, d.autoReconnect),

        castingDelaySec = clampNumber(src.castingDelaySec, 0.2, 10.0, d.castingDelaySec),
        biteTimeoutSec = clampNumber(src.biteTimeoutSec, 6.0, 45.0, d.biteTimeoutSec),
        reelDelayMs = math.floor(clampNumber(src.reelDelayMs, 0, 1000, d.reelDelayMs)),
        autoSecretFight = normalizeBool(src.autoSecretFight, d.autoSecretFight),
        resetDelaySec = clampNumber(src.resetDelaySec, 0.1, 10.0, d.resetDelaySec),

        maxAttempts = math.floor(clampNumber(src.maxAttempts, 0, 100000, d.maxAttempts)),
        stopOnBaitEmpty = normalizeBool(src.stopOnBaitEmpty, d.stopOnBaitEmpty),
        stopOnCriticalError = normalizeBool(src.stopOnCriticalError, d.stopOnCriticalError),
        reconnectDelaySec = clampNumber(src.reconnectDelaySec, 1.0, 30.0, d.reconnectDelaySec),
        maxReconnectAttempts = math.floor(clampNumber(src.maxReconnectAttempts, 1, 20, d.maxReconnectAttempts)),
        lastWorldName = type(src.lastWorldName) == "string" and src.lastWorldName or d.lastWorldName,

        -- BuyShop (always starts OFF safely on boot)
        autoBuyShopEnabled = false,
        selectedShopItems = normalizeSelectedShopItems(src.selectedShopItems),
        fastPurchaseMode = normalizeBool(src.fastPurchaseMode, d.fastPurchaseMode),
        instantBuy = normalizeBool(src.instantBuy, d.instantBuy),
        purchaseDelaySec = clampNumber(src.purchaseDelaySec, 0.08, 10.0, d.purchaseDelaySec),
        autoRetry = normalizeBool(src.autoRetry, d.autoRetry),
        maxPurchaseRetries = math.floor(clampNumber(src.maxPurchaseRetries, 0, 10, d.maxPurchaseRetries)),
        autoSkipUnavailable = normalizeBool(src.autoSkipUnavailable, d.autoSkipUnavailable),
        autoRefreshShop = normalizeBool(src.autoRefreshShop, d.autoRefreshShop),
        shopCategoryFilter = catFilter,
        shopAvailableOnly = normalizeBool(src.shopAvailableOnly, d.shopAvailableOnly),

        -- Auto DirtFarm (always starts OFF safely on boot)
        dirtEnabled = false,
        dirtX0 = math.floor(clampNumber(src.dirtX0, 0, 1000, d.dirtX0)),
        dirtX1 = math.floor(clampNumber(src.dirtX1, 0, 1000, d.dirtX1)),
        dirtTopY = math.floor(clampNumber(src.dirtTopY, 1, 1000, d.dirtTopY)),
        dirtFloors = math.floor(clampNumber(src.dirtFloors, 1, 200, d.dirtFloors)),
        dirtBlockId = math.floor(clampNumber(src.dirtBlockId, 0, 999999, d.dirtBlockId)),
        dirtHitDelayMs = math.floor(clampNumber(src.dirtHitDelayMs, 50, 3000, d.dirtHitDelayMs)),
        dirtPunchGap = math.floor(clampNumber(src.dirtPunchGap, 1, 2, d.dirtPunchGap)),
        dirtDigBg = normalizeBool(src.dirtDigBg, d.dirtDigBg),
        dirtFillGaps = normalizeBool(src.dirtFillGaps, d.dirtFillGaps),
        dirtFinalSweep = normalizeBool(src.dirtFinalSweep, d.dirtFinalSweep),
        dirtPlatforms = normalizeBool(src.dirtPlatforms, d.dirtPlatforms),
        dirtPlatformId = math.floor(clampNumber(src.dirtPlatformId, 0, 999999, d.dirtPlatformId)),
        dirtStorageWorld = tostring(src.dirtStorageWorld or ""),
        dirtTrash = normalizeBool(src.dirtTrash, d.dirtTrash),
        dirtTrashIds = tostring(src.dirtTrashIds or ""),
        dirtTrashKeep = math.floor(clampNumber(src.dirtTrashKeep, 0, 195, d.dirtTrashKeep)),
        dirtTrashRemote = tostring(src.dirtTrashRemote or ""),
        dirtSeedId = math.floor(clampNumber(src.dirtSeedId, 0, 999999, d.dirtSeedId)),
        dirtSeedCount = math.floor(clampNumber(src.dirtSeedCount, 1, 200, d.dirtSeedCount)),
        dirtWorlds = tostring(src.dirtWorlds or ""),
        dirtAuto = normalizeBool(src.dirtAuto, d.dirtAuto),
        dirtReturnX = math.floor(clampNumber(src.dirtReturnX, 0, 1000, d.dirtReturnX)),

        guiPosX = clampNumber(src.guiPosX, -1, 10000, d.guiPosX),
        guiPosY = clampNumber(src.guiPosY, -1, 10000, d.guiPosY),
        guiMinimized = normalizeBool(src.guiMinimized, d.guiMinimized),
        guiOpacity = clampNumber(src.guiOpacity, 0.4, 1.0, d.guiOpacity),
    }

    for k, v in pairs(rotNorm) do
        out[k] = v
    end

    local gridNorm = GridFarmConfig.normalize(src)
    for k, v in pairs(gridNorm) do
        out[k] = v
    end

    return out
end

function ConfigManager:validate(tbl)
    if type(tbl) ~= "table" then
        return false, "Configuration must be a table"
    end
    if type(tbl.castingDelaySec) ~= "number" or tbl.castingDelaySec < 0.2 or tbl.castingDelaySec > 10.0 then
        return false, "castingDelaySec out of range (0.2..10.0)"
    end
    if type(tbl.biteTimeoutSec) ~= "number" or tbl.biteTimeoutSec < 6.0 or tbl.biteTimeoutSec > 45.0 then
        return false, "biteTimeoutSec out of range (6.0..45.0)"
    end
    if type(tbl.reelDelayMs) ~= "number" or tbl.reelDelayMs < 0 or tbl.reelDelayMs > 1000 then
        return false, "reelDelayMs out of range (0..1000)"
    end
    if type(tbl.preferredBaitOrder) ~= "table" then
        return false, "preferredBaitOrder must be an array"
    end
    if type(tbl.selectedShopItems) ~= "table" then
        return false, "selectedShopItems must be a table"
    end
    if type(tbl.purchaseDelaySec) ~= "number" or tbl.purchaseDelaySec < 0.08 or tbl.purchaseDelaySec > 10.0 then
        return false, "purchaseDelaySec out of range (0.08..10.0)"
    end
    local okRot, errRot = RotationConfig.validate(tbl)
    if not okRot then
        return false, errRot
    end
    local okGrid, errGrid = GridFarmConfig.validate(tbl)
    if not okGrid then
        return false, errGrid
    end
    return true, nil
end

function ConfigManager:get(key)
    return self.data[key]
end

function ConfigManager:set(key, value)
    if ConfigManager.DEFAULTS[key] == nil then
        return false, "Unknown config key: " .. tostring(key)
    end
    local candidate = table.clone(self.data)
    if type(value) == "table" and (key == "pnbPutGrid" or key == "pnbBreakGrid" or key == "pnbGridPresets") then
        candidate[key] = GridFarmConfig.deepClone(value)
    else
        candidate[key] = value
    end
    local normalized = self:normalize(candidate)
    -- Preserve active runtime flags when mutating unrelated settings
    normalized.autoFishingEnabled = self.data.autoFishingEnabled
    normalized.autoBuyShopEnabled = self.data.autoBuyShopEnabled
    normalized.rotationEnabled = self.data.rotationEnabled
    normalized.pnbEnabled = self.data.pnbEnabled
    normalized.dirtEnabled = self.data.dirtEnabled
    if key == "autoFishingEnabled" or key == "autoBuyShopEnabled" or key == "rotationEnabled" or key == "pnbEnabled" or key == "dirtEnabled" then
        normalized[key] = (value == true)
    end

    local ok, err = self:validate(normalized)
    if not ok then
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, err)
        end
        return false, err
    end
    self.data = normalized
    self:_emit("change", key, self.data[key])
    return true
end

function ConfigManager:setShopItemSelected(itemKey, selected, autoSave)
    if type(itemKey) ~= "string" or itemKey == "" then
        return false
    end
    local nextMap = table.clone(self.data.selectedShopItems or {})
    if selected then
        nextMap[itemKey] = true
    else
        nextMap[itemKey] = nil
    end
    local ok = self:set("selectedShopItems", nextMap)
    if ok and autoSave then
        self:save()
    end
    return ok
end

function ConfigManager:setManyShopItemsSelected(keyList, selected, autoSave)
    local nextMap = table.clone(self.data.selectedShopItems or {})
    for _, itemKey in ipairs(keyList or {}) do
        if type(itemKey) == "string" and itemKey ~= "" then
            if selected then
                nextMap[itemKey] = true
            else
                nextMap[itemKey] = nil
            end
        end
    end
    local ok = self:set("selectedShopItems", nextMap)
    if ok and autoSave then
        self:save()
    end
    return ok
end

function ConfigManager:load(usernameOverride)
    local path = self:getFilePath(usernameOverride)
    if not self:hasFileAPI() then
        self.status = "File API Unavailable (Defaults)"
        return false, "Executor does not support file APIs"
    end

    local okExists, exists = pcall(isfile, path)
    if not (okExists and exists) then
        self.data = self:normalize(ConfigManager.DEFAULTS)
        self.status = "New Account Default (" .. path .. ")"
        if self.logger then
            self.logger:log("CONFIG", "No existing config for " .. self.account:getUsername() .. "; using defaults")
        end
        self:_emit("reload")
        return false, "Configuration file missing; defaults initialized"
    end

    local okRead, raw = pcall(readfile, path)
    if not okRead or type(raw) ~= "string" or raw == "" then
        self.status = "Read Error (Preserved Current)"
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, "Failed to read " .. path)
        end
        return false, "Failed to read configuration file"
    end

    local okDec, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
    if not okDec or type(decoded) ~= "table" then
        self.status = "Corrupt JSON (Preserved Current)"
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, "Corrupt JSON in " .. path)
        end
        return false, "Invalid JSON format"
    end

    local normalized = self:normalize(decoded)
    local valid, err = self:validate(normalized)
    if not valid then
        self.status = "Validation Failed"
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, err)
        end
        return false, err
    end

    self.data = normalized
    self.status = "Loaded (" .. path .. ")"
    if self.logger then
        self.logger:log("CONFIG", "Loaded account config: " .. path)
    end
    self:_emit("reload")
    return true, self.status
end

function ConfigManager:save(usernameOverride)
    if not self:hasFileAPI() then
        self.status = "Save Unavailable (No File API)"
        return false, "Executor does not support writefile/readfile"
    end

    local okValid, errValid = self:validate(self.data)
    if not okValid then
        if self.errorHandler then
            self.errorHandler:report(self.errorHandler.CODES.INVALID_CONFIGURATION, errValid)
        end
        return false, errValid
    end

    if type(makefolder) == "function" then
        local existsOk, exists = false, false
        if type(isfolder) == "function" then
            existsOk, exists = pcall(isfolder, ConfigManager.FOLDER)
        end
        if not (existsOk and exists) then
            local mkOk, mkErr = pcall(makefolder, ConfigManager.FOLDER)
            if not mkOk then
                self.status = "Folder Error"
                return false, "makefolder failed: " .. tostring(mkErr)
            end
        end
    end

    local path = self:getFilePath(usernameOverride)
    local serializable = table.clone(self.data)
    serializable.autoFishingEnabled = false
    serializable.autoBuyShopEnabled = false
    serializable.rotationEnabled = false
    serializable.pnbEnabled = false
    serializable.dirtEnabled = false
    serializable._account = usernameOverride or self.account:getUsername()
    serializable._userId = self.account:getUserId()
    serializable._savedAt = os.time()

    local okEnc, jsonStr = pcall(HttpService.JSONEncode, HttpService, serializable)
    if not okEnc or type(jsonStr) ~= "string" then
        return false, "JSONEncode failed: " .. tostring(jsonStr)
    end

    local okWrite, writeErr = pcall(writefile, path, jsonStr)
    if not okWrite then
        self.status = "Write Failed"
        return false, "writefile failed: " .. tostring(writeErr)
    end

    self.status = "Saved (" .. path .. ")"
    if self.logger then
        self.logger:log("CONFIG", "Saved account config: " .. path)
    end
    self:_emit("status", self.status)
    return true, self.status
end

function ConfigManager:reset(saveAfter)
    self.data = self:normalize(ConfigManager.DEFAULTS)
    self.status = "Reset to Defaults"
    if self.logger then
        self.logger:log("CONFIG", "Account configuration reset to defaults")
    end
    self:_emit("reload")
    if saveAfter then
        return self:save()
    end
    return true, self.status
end

function ConfigManager:getStatus()
    return self.status
end

function ConfigManager:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
end

function ConfigManager:_emit(kind, key, val)
    for _, cb in ipairs(self._listeners) do
        pcall(cb, kind, key, val, self.data)
    end
end

return ConfigManager
