-- Main.luau
-- Initialization, Module Registration, Lifecycle Guard, and Main Controller
-- for RajaSHub (Auto Fishing + Auto BuyShop + Auto Rotasi) (Growblox Edition).

local ActivityLogger = __require("ActivityLogger")
local PurchaseLogger = __require("PurchaseLogger")
local ErrorHandler = __require("ErrorHandler")
local StateManager = __require("StateManager")
local AccountManager = __require("AccountManager")
local ConfigManager = __require("ConfigManager")
local ClientAdapter = __require("ClientAdapter")
local ShopAdapter = __require("ShopAdapter")
local ShopScanner = __require("ShopScanner")
local PurchaseManager = __require("PurchaseManager")
local AutoBuyShop = __require("AutoBuyShop")
local AutoBait = __require("AutoBait")
local AutoCast = __require("AutoCast")
local AutoHook = __require("AutoHook")
local AutoReel = __require("AutoReel")
local AutoReconnect = __require("AutoReconnect")
local AutoFishing = __require("AutoFishing")
local RotationConfig = __require("RotationConfig")
local RotationStateManager = __require("RotationStateManager")
local RotationMonitor = __require("RotationMonitor")
local GridFarmConfig = __require("GridFarmConfig")
local AutoMagnet = __require("AutoMagnet")
local AutoRotation = __require("AutoRotation")
local AutoPNB = __require("AutoPNB")
local AutoDirtFarm = __require("AutoDirtFarm")
local GUI = __require("GUI")

local GlobalEnv = _G
if type(getgenv) == "function" then
    local ok, env = pcall(getgenv)
    if ok and type(env) == "table" then
        GlobalEnv = env
    end
end

-- Safely tear down any previous instance before initializing a new one
if type(GlobalEnv.__RajaSHub) == "table" then
    local prev = GlobalEnv.__RajaSHub
    if type(prev.Cleanup) == "function" then
        pcall(prev.Cleanup)
    end
    GlobalEnv.__RajaSHub = nil
    task.wait(0.08)
end

local logger = ActivityLogger.new()
local purchaseLogger = PurchaseLogger.new()
local rotationLogger = ActivityLogger.new()
local pnbLogger = ActivityLogger.new()
local dirtLogger = ActivityLogger.new()
local errorHandler = ErrorHandler.new(logger)
local stateManager = StateManager.new(logger, errorHandler)
local rotationStateManager = RotationStateManager.new(rotationLogger, errorHandler)
local accountManager = AccountManager.new()
local configManager = ConfigManager.new(accountManager, logger, errorHandler)
local adapter = ClientAdapter.new(logger, errorHandler)
local shopAdapter = ShopAdapter.new(adapter, errorHandler)

local okConnect, errConnect = adapter:connect()
if not okConnect then
    errorHandler:report(errorHandler.CODES.API_UNAVAILABLE, errConnect, { critical = true })
else
    logger:log("INIT", "Growblox ClientAdapter connected (" .. accountManager:getUsername() .. ")")
end

local okShopConn, errShopConn = shopAdapter:connect()
if not okShopConn then
    purchaseLogger:log("WARN", "-", 0, "-", "Shop API not ready yet: " .. tostring(errShopConn))
end

-- Load per-account config automatically at startup
configManager:load()

local shopScanner = ShopScanner.new(shopAdapter, purchaseLogger)
if shopAdapter:isShopApiReady() then
    shopScanner:scan()
end

local purchaseManager = PurchaseManager.new(shopAdapter, shopScanner, configManager, purchaseLogger, errorHandler)
local autoBuyShop = AutoBuyShop.new({
    adapter = shopAdapter,
    scanner = shopScanner,
    purchaseManager = purchaseManager,
    config = configManager,
    account = accountManager,
    logger = purchaseLogger,
    errorHandler = errorHandler,
})
autoBuyShop:bindEvents()

local autoBait = AutoBait.new(adapter, configManager, logger, errorHandler)
local autoCast = AutoCast.new(adapter, stateManager, logger, errorHandler)
local autoHook = AutoHook.new(adapter, logger, errorHandler)
local autoReel = AutoReel.new(adapter, configManager, logger, errorHandler)
local autoReconnect = AutoReconnect.new(adapter, configManager, accountManager, logger, errorHandler)

local autoFishing = AutoFishing.new({
    adapter = adapter,
    state = stateManager,
    config = configManager,
    account = accountManager,
    logger = logger,
    errorHandler = errorHandler,
    autoCast = autoCast,
    autoHook = autoHook,
    autoReel = autoReel,
    autoBait = autoBait,
    autoReconnect = autoReconnect,
})

local rotationConfig = RotationConfig.new(configManager, adapter)
local gridConfig = GridFarmConfig.new(configManager, adapter)
local autoMagnet = AutoMagnet.new({
    adapter = adapter,
    config = configManager,
    logger = pnbLogger,
    errorHandler = errorHandler,
})
local rotationMonitor = RotationMonitor.new(adapter, rotationConfig, rotationStateManager)
local autoRotation = AutoRotation.new({
    adapter = adapter,
    inventoryAdapter = adapter,
    worldAdapter = adapter,
    rotConfig = rotationConfig,
    gridConfig = gridConfig,
    autoMagnet = autoMagnet,
    rotState = rotationStateManager,
    monitor = rotationMonitor,
    config = configManager,
    account = accountManager,
    logger = rotationLogger,
    errorHandler = errorHandler,
})
local autoPNB = AutoPNB.new({
    adapter = adapter,
    gridConfig = gridConfig,
    autoMagnet = autoMagnet,
    rotation = autoRotation,
    config = configManager,
    account = accountManager,
    logger = pnbLogger,
    errorHandler = errorHandler,
})

local autoDirt = AutoDirtFarm.new({
    adapter = adapter,
    config = configManager,
    autoMagnet = autoMagnet,
    rotation = autoRotation,
    autoPNB = autoPNB,
    logger = dirtLogger,
    errorHandler = errorHandler,
})
autoPNB.dirtFarm = autoDirt
autoRotation.dirtFarm = autoDirt

local session = {
    Version = "2.2.0",
    Account = accountManager,
    Config = configManager,
    State = stateManager,
    RotationState = rotationStateManager,
    Logger = logger,
    PurchaseLogger = purchaseLogger,
    RotationLogger = rotationLogger,
    PNBLogger = pnbLogger,
    DirtLogger = dirtLogger,
    ErrorHandler = errorHandler,
    Adapter = adapter,
    ShopAdapter = shopAdapter,
    ShopScanner = shopScanner,
    PurchaseManager = purchaseManager,
    BuyShop = autoBuyShop,
    Fishing = autoFishing,
    RotationConfig = rotationConfig,
    GridConfig = gridConfig,
    AutoMagnet = autoMagnet,
    RotationMonitor = rotationMonitor,
    Rotation = autoRotation,
    AutoPNB = autoPNB,
    AutoDirt = autoDirt,
    GUI = nil,
}

function session.Cleanup()
    pcall(function() autoFishing:cleanup() end)
    pcall(function() autoBuyShop:cleanup() end)
    pcall(function() autoDirt:cleanup() end)
    pcall(function() autoPNB:cleanup() end)
    pcall(function() autoMagnet:cancel() end)
    pcall(function() autoMagnet:stopAuto("PNB"); autoMagnet:stopAuto("ROT") end)
    pcall(function() autoRotation:cleanup() end)
    if session.GUI then
        pcall(function() session.GUI:destroy() end)
    end
    pcall(function() shopAdapter:cleanup() end)
    pcall(function() adapter:cleanup() end)
    if GlobalEnv.__RajaSHub == session then
        GlobalEnv.__RajaSHub = nil
    end
end

local gui = GUI.new({
    fishing = autoFishing,
    autoBait = autoBait,
    adapter = adapter,
    buyShop = autoBuyShop,
    shopScanner = shopScanner,
    shopAdapter = shopAdapter,
    purchaseLogger = purchaseLogger,
    rotation = autoRotation,
    rotConfig = rotationConfig,
    rotMonitor = rotationMonitor,
    rotationLogger = rotationLogger,
    autoPNB = autoPNB,
    gridConfig = gridConfig,
    autoMagnet = autoMagnet,
    pnbLogger = pnbLogger,
    autoDirt = autoDirt,
    dirtLogger = dirtLogger,
    config = configManager,
    account = accountManager,
    logger = logger,
    errorHandler = errorHandler,
    onClose = session.Cleanup,
})
session.GUI = gui

GlobalEnv.__RajaSHub = session

local okGui, errGui = gui:mount()
if not okGui then
    errorHandler:report(errorHandler.CODES.RUNTIME_ERROR, "GUI mount failed: " .. tostring(errGui), { critical = true })
else
    logger:log("INIT", "5-Tab GUI mounted (AUTO FISHING | AUTO BUYSHOP | AUTO ROTASI | AUTO PNB | AUTO DIRTFARM)")
end
return session
