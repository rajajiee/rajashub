-- GUI.luau
-- Triple-Tab RajaSHub (Auto Fishing + Auto BuyShop + Auto Rotasi) GUI
-- ("AUTO FISHING" | "AUTO BUYSHOP" | "AUTO ROTASI")
-- Glass Dark styling, single header navigation, responsive scroll pages, and full cleanup.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local GUI = {}
GUI.__index = GUI

local THEME = {
    BgBase = Color3.fromRGB(8, 12, 22),
    BgHeader = Color3.fromRGB(13, 21, 38),
    BgCard = Color3.fromRGB(17, 27, 45),
    BgControl = Color3.fromRGB(10, 18, 32),
    BgHover = Color3.fromRGB(27, 41, 66),
    Border = Color3.fromRGB(65, 105, 151),
    Accent = Color3.fromRGB(57, 210, 255),
    AccentDim = Color3.fromRGB(19, 91, 128),
    Success = Color3.fromRGB(48, 220, 158),
    Warning = Color3.fromRGB(255, 190, 74),
    Danger = Color3.fromRGB(255, 91, 112),
    Text = Color3.fromRGB(240, 245, 255),
    TextSub = Color3.fromRGB(157, 174, 200),
    TextMuted = Color3.fromRGB(106, 124, 154),
}

local LOG_COLORS = {
    ERROR = THEME.Danger,
    FAIL = THEME.Danger,
    FAILED = THEME.Danger,
    WARN = THEME.Warning,
    SKIPPED = THEME.Warning,
    RETRY = THEME.Warning,
    BAIT = THEME.Warning,
    SUCCESS = THEME.Success,
    BITE = Color3.fromRGB(56, 232, 180),
    CAST = THEME.Accent,
    HOOK = Color3.fromRGB(125, 211, 252),
    REEL = Color3.fromRGB(167, 139, 250),
    RECONNECT = THEME.Warning,
    STATE = THEME.Accent,
    CONFIG = Color3.fromRGB(147, 197, 253),
    INIT = THEME.Success,
    STOP = THEME.Warning,
    PAUSE = THEME.Warning,
    RESUME = THEME.Success,
    RESET = THEME.TextSub,
    INFO = THEME.TextSub,
}

local function getGuiParent()
    if type(gethui) == "function" then
        local ok, root = pcall(gethui)
        if ok and root then
            return root
        end
    end
    local lp = Players.LocalPlayer
    return lp and (lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 10))
end

local function mk(className, props, parent)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        inst[k] = v
    end
    if parent then
        inst.Parent = parent
    end
    return inst
end

local function addCorner(inst, radius)
    return mk("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, inst)
end

local function addStroke(inst, color, thickness, transparency)
    return mk("UIStroke", {
        Color = color or THEME.Border,
        Thickness = thickness or 1,
        Transparency = transparency or 0.65,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, inst)
end

local function addGradient(inst, c0, c1, rotation)
    return mk("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, c0),
            ColorSequenceKeypoint.new(1, c1),
        }),
        Rotation = rotation or 90,
    }, inst)
end

local function formatDuration(totalSec)
    local s = math.max(0, math.floor(totalSec or 0))
    local h = math.floor(s / 3600)
    local m = math.floor((s % 3600) / 60)
    local sec = s % 60
    return string.format("%02d:%02d:%02d", h, m, sec)
end

local function formatComma(n)
    local num = math.floor(tonumber(n) or 0)
    local str = tostring(num)
    while true do
        local updated, k = string.gsub(str, "^(-?%d+)(%d%d%d)", "%1,%2")
        str = updated
        if k == 0 then
            break
        end
    end
    return str
end

function GUI.new(deps)
    local self = setmetatable({}, GUI)
    self.fishing = deps.fishing
    self.autoBait = deps.autoBait
    self.adapter = deps.adapter
    self.buyShop = deps.buyShop
    self.shopScanner = deps.shopScanner
    self.shopAdapter = deps.shopAdapter
    self.purchaseLogger = deps.purchaseLogger
    self.rotation = deps.rotation
    self.rotConfig = deps.rotConfig
    self.rotMonitor = deps.rotMonitor
    self.rotationLogger = deps.rotationLogger
    self.autoPNB = deps.autoPNB
    self.gridConfig = deps.gridConfig
    self.autoMagnet = deps.autoMagnet
    self.pnbLogger = deps.pnbLogger
    self.autoDirt = deps.autoDirt
    self.dirtLogger = deps.dirtLogger
    self.config = deps.config
    self.account = deps.account
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler
    self.onClose = deps.onClose

    self.activeTab = "AUTO FISHING"
    self._pnbGridSubTab = "PUT"
    self._pnbGridCells = {}
    self._pnbPreviewActive = false
    self._pnbBuiltDims = ""
    self.screenGui = nil
    self.mainFrame = nil
    self.minimized = false
    self.connections = {}
    self.refreshCallbacks = {}
    self.monitorLabels = {}
    self.shopMonitorLabels = {}
    self.rotMonitorLabels = {}
    self.pnbMonitorLabels = {}
    self.dirtMonitorLabels = {}
    self.dirtLogRows = {}
    self.logRows = {}
    self.shopLogRows = {}
    self.rotLogRows = {}
    self.pnbLogRows = {}
    self._shopRowEntries = {}
    self._unsubs = {}
    self._alive = true
    return self
end

function GUI:_trackConn(conn)
    if conn then
        table.insert(self.connections, conn)
    end
    return conn
end

function GUI:mount()
    local parent = getGuiParent()
    if not parent then
        return false, "No GUI parent available"
    end

    local old = parent:FindFirstChild("RajaSHubGui")
    if old then
        pcall(function() old:Destroy() end)
    end

    local gui = mk("ScreenGui", {
        Name = "RajaSHubGui",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 120,
    }, parent)
    self.screenGui = gui

    local opacity = tonumber(self.config:get("guiOpacity")) or 0.92
    local bgTrans = math.clamp(1 - opacity * 0.88, 0.04, 0.50)

    -- ===== Ukuran landscape (responsif) =====
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local WIN_W = math.floor(math.clamp(vp.X - 24, 560, 780))
    local WIN_H = math.floor(math.clamp(vp.Y - 24, 300, 430))
    self._winW = WIN_W
    self._winH = WIN_H
    local SIDE_W = (WIN_W < 680) and 124 or 164
    local HEAD_H = 46
    local PAGE_POS = UDim2.fromOffset(SIDE_W + 16, HEAD_H + 8)
    local PAGE_SIZE = UDim2.new(1, -(SIDE_W + 24), 1, -(HEAD_H + 14))

    local posX = tonumber(self.config:get("guiPosX")) or -1
    local posY = tonumber(self.config:get("guiPosY")) or -1
    local startPos = (posX >= 0 and posY >= 0)
        and UDim2.fromOffset(posX, posY)
        or UDim2.new(0.5, -math.floor(WIN_W / 2), 0.5, -math.floor(WIN_H / 2))

    local main = mk("Frame", {
        Name = "MainWindow",
        Size = UDim2.fromOffset(WIN_W, WIN_H),
        Position = startPos,
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = bgTrans,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, gui)
    addCorner(main, 14)
    addStroke(main, THEME.Accent, 1.4, 0.55)
    addGradient(main, Color3.fromRGB(12, 19, 34), Color3.fromRGB(5, 8, 16), 120)
    self.mainFrame = main

    -- ===== Header (drag area) =====
    local header = mk("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, HEAD_H),
        BackgroundColor3 = THEME.BgHeader,
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
    }, main)
    addCorner(header, 14)
    addGradient(header, Color3.fromRGB(22, 36, 64), Color3.fromRGB(10, 16, 30), 0)

    mk("Frame", {
        Name = "AccentLine",
        Size = UDim2.new(1, -24, 0, 2),
        Position = UDim2.fromOffset(12, HEAD_H - 2),
        BackgroundColor3 = THEME.Accent,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
    }, header)

    mk("TextLabel", {
        Size = UDim2.fromOffset(220, 18),
        Position = UDim2.fromOffset(14, 6),
        BackgroundTransparency = 1,
        Text = "⚡ RajaSHub  |  GROWBLOX",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBlack,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    mk("TextLabel", {
        Size = UDim2.fromOffset(220, 12),
        Position = UDim2.fromOffset(14, 25),
        BackgroundTransparency = 1,
        Text = "SMART AUTOMATION  •  CONTROL CENTER",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    local closeBtn = mk("TextButton", {
        Size = UDim2.fromOffset(30, 26),
        Position = UDim2.new(1, -40, 0.5, -14),
        BackgroundColor3 = Color3.fromRGB(78, 24, 34),
        Text = "X",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = true,
    }, header)
    addCorner(closeBtn, 8)
    addStroke(closeBtn, THEME.Danger, 1, 0.45)

    local minBtn = mk("TextButton", {
        Size = UDim2.fromOffset(30, 26),
        Position = UDim2.new(1, -74, 0.5, -14),
        BackgroundColor3 = THEME.BgControl,
        Text = "–",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        AutoButtonColor = true,
    }, header)
    addCorner(minBtn, 8)
    addStroke(minBtn, THEME.Border, 1, 0.55)

    -- Badge state (dipakai refreshMonitor lewat self.stateBadge)
    local stateBadge = mk("TextLabel", {
        Size = UDim2.fromOffset(WIN_W < 680 and 150 or 210, 24),
        Position = UDim2.new(1, -(84 + (WIN_W < 680 and 150 or 210)), 0.5, -13),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.2,
        Text = "●  STATE: IDLE",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, header)
    addCorner(stateBadge, 12)
    addStroke(stateBadge, THEME.Accent, 1, 0.6)
    self.stateBadge = stateBadge

    -- ===== Sidebar kiri =====
    local sidebar = mk("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, SIDE_W, 1, -(HEAD_H + 14)),
        Position = UDim2.fromOffset(8, HEAD_H + 8),
        BackgroundColor3 = THEME.BgCard,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
    }, main)
    addCorner(sidebar, 12)
    addStroke(sidebar, THEME.Border, 1.1, 0.6)
    addGradient(sidebar, Color3.fromRGB(20, 32, 56), Color3.fromRGB(10, 16, 30), 90)

    local tabList = mk("ScrollingFrame", {
        Name = "TabList",
        Size = UDim2.new(1, -12, 1, -64),
        Position = UDim2.fromOffset(6, 8),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sidebar)
    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, tabList)

    local footer = mk("Frame", {
        Size = UDim2.new(1, -12, 0, 48),
        Position = UDim2.new(0, 6, 1, -54),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
    }, sidebar)
    addCorner(footer, 9)
    local userLbl = mk("TextLabel", {
        Size = UDim2.new(1, -12, 0, 18),
        Position = UDim2.fromOffset(8, 7),
        BackgroundTransparency = 1,
        Text = "👤 " .. self.account:getUsername(),
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, footer)
    mk("TextLabel", {
        Size = UDim2.new(1, -12, 0, 14),
        Position = UDim2.fromOffset(8, 26),
        BackgroundTransparency = 1,
        Text = "v2.7.0  •  Growblox Edition",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.Gotham,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, footer)
    table.insert(self.refreshCallbacks, function()
        userLbl.Text = "👤 " .. self.account:getUsername()
    end)

    -- ===== Halaman konten kanan =====
    local function createPage(name)
        local page = mk("ScrollingFrame", {
            Name = name,
            Size = PAGE_SIZE,
            Position = PAGE_POS,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 4,
            ScrollBarImageColor3 = THEME.Accent,
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
        }, main)
        mk("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 8),
        }, page)
        mk("UIPadding", {
            PaddingLeft = UDim.new(0, 4),
            PaddingRight = UDim.new(0, 10),
            PaddingTop = UDim.new(0, 2),
            PaddingBottom = UDim.new(0, 10),
        }, page)
        return page
    end

    local pageFishing = createPage("AutoFishingPage")
    local pageBuyShop = createPage("AutoBuyShopPage")
    local pageRotation = createPage("AutoRotationPage")
    local pagePNB = createPage("AutoPNBPage")
    local pageDirt = createPage("AutoDirtFarmPage")
    self.page = pageFishing
    self.pageBuyShop = pageBuyShop
    self.pageRotation = pageRotation
    self.pagePNB = pagePNB
    self.pageDirt = pageDirt

    local TABS = {
        { id = "AUTO FISHING", label = "Auto Fishing", sub = "Pancing otomatis", icon = "🎣", page = pageFishing },
        { id = "AUTO BUYSHOP", label = "Auto BuyShop", sub = "Beli item shop", icon = "🛒", page = pageBuyShop },
        { id = "AUTO ROTASI",  label = "Auto Rotasi",  sub = "Harvest • PNB • Plant", icon = "🔄", page = pageRotation },
        { id = "AUTO PNB",     label = "Auto PNB",     sub = "Grid farm + magnet", icon = "⛏️", page = pagePNB },
        { id = "AUTO DIRTFARM", label = "Auto DirtFarm", sub = "Gali & tambal dirt", icon = "🌍", page = pageDirt },
    }

    self._tabDots = {}
    local tabWidgets = {}

    for i, def in ipairs(TABS) do
        local btn = mk("TextButton", {
            Name = "Tab_" .. def.id,
            LayoutOrder = i,
            Size = UDim2.new(1, 0, 0, 46),
            BackgroundColor3 = THEME.AccentDim,
            BackgroundTransparency = 1,
            Text = "",
            AutoButtonColor = false,
        }, tabList)
        addCorner(btn, 10)
        local stroke = addStroke(btn, THEME.Accent, 1.1, 1)

        local bar = mk("Frame", {
            Size = UDim2.fromOffset(3, 22),
            Position = UDim2.new(0, 0, 0.5, -11),
            BackgroundColor3 = THEME.Accent,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
        }, btn)
        addCorner(bar, 2)

        local iconBox = mk("TextLabel", {
            Size = UDim2.fromOffset(32, 32),
            Position = UDim2.fromOffset(8, 7),
            BackgroundColor3 = THEME.BgBase,
            BackgroundTransparency = 0.2,
            Text = def.icon,
            TextSize = 15,
            Font = Enum.Font.GothamBold,
            TextColor3 = THEME.Text,
        }, btn)
        addCorner(iconBox, 9)

        local title = mk("TextLabel", {
            Size = UDim2.new(1, -66, 0, 16),
            Position = UDim2.fromOffset(46, 7),
            BackgroundTransparency = 1,
            Text = def.label,
            TextColor3 = THEME.TextSub,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, btn)

        local sub = mk("TextLabel", {
            Size = UDim2.new(1, -66, 0, 12),
            Position = UDim2.fromOffset(46, 24),
            BackgroundTransparency = 1,
            Text = def.sub,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, btn)

        local dot = mk("Frame", {
            Size = UDim2.fromOffset(8, 8),
            Position = UDim2.new(1, -16, 0.5, -4),
            BackgroundColor3 = THEME.TextMuted,
            BackgroundTransparency = 0.5,
            BorderSizePixel = 0,
        }, btn)
        addCorner(dot, 4)
        self._tabDots[def.id] = dot

        tabWidgets[def.id] = { btn = btn, stroke = stroke, bar = bar, title = title, def = def }
    end

    local tweenFast = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local function styleTab(id, active)
        local w = tabWidgets[id]
        TweenService:Create(w.btn, tweenFast, { BackgroundTransparency = active and 0.15 or 1 }):Play()
        TweenService:Create(w.stroke, tweenFast, { Transparency = active and 0.35 or 1 }):Play()
        TweenService:Create(w.bar, tweenFast, { BackgroundTransparency = active and 0 or 1 }):Play()
        TweenService:Create(w.title, tweenFast, { TextColor3 = active and THEME.Text or THEME.TextSub }):Play()
    end

    local function applyTab(tabName)
        local changed = (self.activeTab ~= tabName)
        self.activeTab = tabName
        for id, w in pairs(tabWidgets) do
            local isActive = (id == tabName)
            styleTab(id, isActive)
            local page = w.def.page
            if self.minimized then
                page.Visible = false
            elseif isActive then
                if changed or not page.Visible then
                    page.Position = PAGE_POS + UDim2.fromOffset(20, 0)
                    page.Visible = true
                    TweenService:Create(page, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                        Position = PAGE_POS,
                    }):Play()
                end
            else
                page.Visible = false
            end
        end
        if tabName == "AUTO PNB" and type(self._refreshPnbGridUI) == "function" then
            pcall(self._refreshPnbGridUI)
        end
        pcall(self.refreshMonitor, self)
    end
    self.switchTab = applyTab

    for id, w in pairs(tabWidgets) do
        self:_trackConn(w.btn.MouseButton1Click:Connect(function()
            applyTab(id)
        end))
        self:_trackConn(w.btn.MouseEnter:Connect(function()
            if self.activeTab ~= id then
                TweenService:Create(w.btn, tweenFast, { BackgroundTransparency = 0.7 }):Play()
            end
        end))
        self:_trackConn(w.btn.MouseLeave:Connect(function()
            if self.activeTab ~= id then
                TweenService:Create(w.btn, tweenFast, { BackgroundTransparency = 1 }):Play()
            end
        end))
    end

    self:_enableDrag(header, main)

    -- ===== Minimize / Close =====
    self.minimized = self.config:get("guiMinimized") == true
    local function applyMinimized()
        sidebar.Visible = not self.minimized
        if self._resizeHandle then
            self._resizeHandle.Visible = not self.minimized
        end
        if self.minimized then
            for _, w in pairs(tabWidgets) do w.def.page.Visible = false end
            main.Size = UDim2.fromOffset(self._winW, HEAD_H)
        else
            main.Size = UDim2.fromOffset(self._winW, self._winH)
            applyTab(self.activeTab)
        end
        minBtn.Text = self.minimized and "+" or "–"
    end

    -- ===== Resize handle (pojok kanan bawah) =====
    local MIN_W, MIN_H = 560, 280

    local resizeHandle = mk("TextButton", {
        Name = "ResizeHandle",
        Size = UDim2.fromOffset(26, 26),
        Position = UDim2.new(1, -28, 1, -28),
        BackgroundColor3 = THEME.AccentDim,
        BackgroundTransparency = 0.55,
        Text = "◢",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        AutoButtonColor = false,
        ZIndex = 50,
    }, main)
    addCorner(resizeHandle, 8)
    addStroke(resizeHandle, THEME.Accent, 1, 0.5)
    self._resizeHandle = resizeHandle

    local resizing = false
    local rStartMouse, rStartW, rStartH

    local function setHandleActive(active)
        TweenService:Create(resizeHandle, TweenInfo.new(0.15), {
            BackgroundTransparency = active and 0.1 or 0.55,
        }):Play()
    end

    self:_trackConn(resizeHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            resizing = true
            rStartMouse = input.Position
            rStartW, rStartH = self._winW, self._winH
            setHandleActive(true)
        end
    end))

    self:_trackConn(resizeHandle.MouseEnter:Connect(function()
        if not resizing then setHandleActive(true) end
    end))
    self:_trackConn(resizeHandle.MouseLeave:Connect(function()
        if not resizing then setHandleActive(false) end
    end))

    self:_trackConn(UserInputService.InputChanged:Connect(function(input)
        if not resizing or self.minimized then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement
            and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        local cur = workspace.CurrentCamera
        local view = cur and cur.ViewportSize or Vector2.new(1280, 720)
        local abs = main.AbsolutePosition
        local maxW = math.max(MIN_W, view.X - abs.X - 4)
        local maxH = math.max(MIN_H, view.Y - abs.Y - 4)

        local dx = input.Position.X - rStartMouse.X
        local dy = input.Position.Y - rStartMouse.Y
        self._winW = math.floor(math.clamp(rStartW + dx, MIN_W, maxW))
        self._winH = math.floor(math.clamp(rStartH + dy, MIN_H, maxH))
        main.Size = UDim2.fromOffset(self._winW, self._winH)
    end))

    self:_trackConn(UserInputService.InputEnded:Connect(function(input)
        if resizing and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            resizing = false
            setHandleActive(false)
        end
    end))

    applyMinimized()
    if self.minimized then
        for id in pairs(tabWidgets) do styleTab(id, id == self.activeTab) end
    else
        -- pastikan tab awal aktif tampil
        self.activeTab = nil
        applyTab("AUTO FISHING")
    end

    self:_trackConn(minBtn.MouseButton1Click:Connect(function()
        self.minimized = not self.minimized
        self.config:set("guiMinimized", self.minimized)
        applyMinimized()
    end))

    self:_trackConn(closeBtn.MouseButton1Click:Connect(function()
        if type(self.onClose) == "function" then
            self.onClose()
        else
            self:destroy()
        end
    end))

    local function safeBuild(methodName, page, order)
        local fn = self[methodName]
        if type(fn) ~= "function" then return end
        local ok, err = pcall(fn, self, page, order)
        if not ok then
            if self.errorHandler then
                self.errorHandler:report(self.errorHandler.CODES.RUNTIME_ERROR,
                    methodName .. " failed: " .. tostring(err), { critical = false })
            elseif self.logger then
                self.logger:log("ERROR", methodName .. " failed: " .. tostring(err))
            end
        end
    end

    -- Build Auto Fishing sections (A-G)
    safeBuild("_buildSectionA_MainControl", pageFishing, 1)
    safeBuild("_buildSectionB_Automation", pageFishing, 2)
    safeBuild("_buildSectionC_Configuration", pageFishing, 3)
    safeBuild("_buildSectionG_BaitSelection", pageFishing, 4)
    safeBuild("_buildSectionD_AccountConfig", pageFishing, 5)
    safeBuild("_buildSectionE_LiveMonitor", pageFishing, 6)
    safeBuild("_buildSectionF_ActivityLog", pageFishing, 7)

    -- Build Auto BuyShop sections (A-E)
    safeBuild("_buildShopSectionA_MainControl", pageBuyShop, 1)
    safeBuild("_buildShopSectionB_ItemList", pageBuyShop, 2)
    safeBuild("_buildShopSectionC_Settings", pageBuyShop, 3)
    safeBuild("_buildShopSectionD_Monitor", pageBuyShop, 4)
    safeBuild("_buildShopSectionE_PurchaseLog", pageBuyShop, 5)

    -- Build Auto Rotasi sections (A-H)
    safeBuild("_buildRotSectionA_MainControl", pageRotation, 1)
    safeBuild("_buildRotSectionB_WorldSettings", pageRotation, 2)
    safeBuild("_buildRotSectionC_HarvestSettings", pageRotation, 3)
    safeBuild("_buildRotSectionD_PnbSettings", pageRotation, 4)
    safeBuild("_buildRotSectionE_PlantSettings", pageRotation, 5)
    safeBuild("_buildRotSectionF_CollectAndMovement", pageRotation, 6)
    safeBuild("_buildRotSectionG_LiveMonitor", pageRotation, 7)
    safeBuild("_buildRotSectionH_ActivityLog", pageRotation, 8)

    -- Build Auto PNB sections
    safeBuild("_buildPnbSectionA_MainControl", pagePNB, 1)
    safeBuild("_buildPnbSectionB_GridControlPanel", pagePNB, 2)
    safeBuild("_buildPnbSectionC_MagnetSettings", pagePNB, 3)
    safeBuild("_buildPnbSectionD_LiveMonitor", pagePNB, 4)
    safeBuild("_buildPnbSectionE_ActivityLog", pagePNB, 5)

    -- Build Auto DirtFarm sections
    safeBuild("_buildDirtSectionA_MainControl", pageDirt, 1)
    safeBuild("_buildDirtSectionB_Settings", pageDirt, 2)
    safeBuild("_buildDirtSectionC_LiveMonitor", pageDirt, 3)
    safeBuild("_buildDirtSectionD_ActivityLog", pageDirt, 4)

    -- Subscriptions
    self.config:subscribe(function()
        if not self._alive then return end
        self:refreshAllControls()
    end)

    table.insert(self._unsubs, self.adapter:on("InventoryChanged", function()
        if not self._alive then return end
        self:refreshAllControls()
        self:refreshMonitor()
    end))

    table.insert(self._unsubs, self.logger:subscribe(function(kind, entry)
        if not self._alive then return end
        if kind == "clear" then
            self:_clearLogUI()
        elseif kind == "add" and entry then
            self:_appendLogRow(entry)
        end
    end))

    if self.purchaseLogger then
        table.insert(self._unsubs, self.purchaseLogger:subscribe(function(kind, entry)
            if not self._alive then return end
            if kind == "clear" then
                self:_clearShopLogUI()
            elseif kind == "add" and entry then
                self:_appendShopLogRow(entry)
            end
        end))
        for _, entry in ipairs(self.purchaseLogger:getEntries()) do
            self:_appendShopLogRow(entry)
        end
    end

    if self.rotationLogger then
        table.insert(self._unsubs, self.rotationLogger:subscribe(function(kind, entry)
            if not self._alive then return end
            if kind == "clear" then
                self:_clearRotLogUI()
            elseif kind == "add" and entry then
                self:_appendRotLogRow(entry)
            end
        end))
        for _, entry in ipairs(self.rotationLogger:getEntries()) do
            self:_appendRotLogRow(entry)
        end
    end

    if self.pnbLogger then
        table.insert(self._unsubs, self.pnbLogger:subscribe(function(kind, entry)
            if not self._alive then return end
            if kind == "clear" then
                self:_clearPnbLogUI()
            elseif kind == "add" and entry then
                self:_appendPnbLogRow(entry)
            end
        end))
        for _, entry in ipairs(self.pnbLogger:getEntries()) do
            self:_appendPnbLogRow(entry)
        end
    end

    if self.dirtLogger then
        table.insert(self._unsubs, self.dirtLogger:subscribe(function(kind, entry)
            if not self._alive then return end
            if kind == "clear" then
                self:_clearDirtLogUI()
            elseif kind == "add" and entry then
                self:_appendDirtLogRow(entry)
            end
        end))
        for _, entry in ipairs(self.dirtLogger:getEntries()) do
            self:_appendDirtLogRow(entry)
        end
    end

    if self.shopScanner then
        table.insert(self._unsubs, self.shopScanner:subscribe(function()
            if not self._alive then return end
            self:_syncShopListUI()
        end))
    end

    for _, entry in ipairs(self.logger:getEntries()) do
        self:_appendLogRow(entry)
    end

    self:refreshAllControls()
    self:refreshMonitor()

    task.spawn(function()
        while self._alive do
            self:refreshMonitor()
            pcall(self._refreshTabDots, self)
            task.wait(0.25)
        end
    end)

    return true
end

function GUI:_enableDrag(handle, target)
    local dragging = false
    local dragStart, startPos

    self:_trackConn(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
        end
    end))

    self:_trackConn(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            local newX = math.max(0, startPos.X.Offset + delta.X)
            local newY = math.max(0, startPos.Y.Offset + delta.Y)
            if startPos.X.Scale ~= 0 or startPos.Y.Scale ~= 0 then
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            else
                target.Position = UDim2.fromOffset(newX, newY)
            end
        end
    end))

    self:_trackConn(UserInputService.InputEnded:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            local abs = target.AbsolutePosition
            self.config:set("guiPosX", math.floor(abs.X))
            self.config:set("guiPosY", math.floor(abs.Y))
        end
    end))
end

function GUI:_createSection(parent, order, title)
    local card = mk("Frame", {
        Name = "Section_" .. order,
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgCard,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
    }, parent)
    addCorner(card, 12)
    addStroke(card, THEME.Border, 1.1, 0.55)
    addGradient(card, Color3.fromRGB(20, 32, 54), Color3.fromRGB(13, 21, 38), 115)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, card)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 10),
    }, card)

    mk("TextLabel", {
        LayoutOrder = 0,
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, card)

    return card
end

function GUI:_createButton(parent, text, color, onClick)
    local btn = mk("TextButton", {
        Size = UDim2.fromOffset(90, 28),
        BackgroundColor3 = color or THEME.BgControl,
        Text = text,
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        AutoButtonColor = true,
    }, parent)
    addCorner(btn, 6)
    addStroke(btn, THEME.Border, 1, 0.65)
    self:_trackConn(btn.MouseButton1Click:Connect(function()
        pcall(onClick)
    end))
    return btn
end

function GUI:_createToggle(parent, order, label, configKey, onChanged)
    local row = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, 6)

    mk("TextLabel", {
        Size = UDim2.new(1, -60, 1, 0),
        Position = UDim2.fromOffset(8, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local btn = mk("TextButton", {
        Size = UDim2.fromOffset(44, 20),
        Position = UDim2.new(1, -52, 0.5, -10),
        BackgroundColor3 = THEME.BgHover,
        Text = "",
        AutoButtonColor = false,
    }, row)
    addCorner(btn, 10)

    local knob = mk("Frame", {
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = THEME.Text,
        BorderSizePixel = 0,
    }, btn)
    addCorner(knob, 7)

    local function sync()
        local val = self.config:get(configKey) == true
        btn.BackgroundColor3 = val and THEME.Accent or Color3.fromRGB(52, 60, 76)
        knob.Position = val and UDim2.fromOffset(27, 3) or UDim2.fromOffset(3, 3)
    end
    table.insert(self.refreshCallbacks, sync)

    self:_trackConn(btn.MouseButton1Click:Connect(function()
        local nextVal = not (self.config:get(configKey) == true)
        self.config:set(configKey, nextVal)
        if type(onChanged) == "function" then
            onChanged(nextVal)
        end
        sync()
    end))

    sync()
    return row
end

function GUI:_createNumberInput(parent, order, label, configKey, isInt, onChanged)
    local row = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, 6)

    mk("TextLabel", {
        Size = UDim2.new(1, -100, 1, 0),
        Position = UDim2.fromOffset(8, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local box = mk("TextBox", {
        Size = UDim2.fromOffset(82, 22),
        Position = UDim2.new(1, -88, 0.5, -11),
        BackgroundColor3 = THEME.BgBase,
        Text = tostring(self.config:get(configKey)),
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        ClearTextOnFocus = false,
    }, row)
    addCorner(box, 5)
    addStroke(box, THEME.Border, 1, 0.65)

    local function sync()
        if not box:IsFocused() then
            box.Text = tostring(self.config:get(configKey))
        end
    end
    table.insert(self.refreshCallbacks, sync)

    self:_trackConn(box.FocusLost:Connect(function()
        local n = tonumber(box.Text)
        if n then
            if isInt then n = math.floor(n) end
            self.config:set(configKey, n)
            if type(onChanged) == "function" then
                onChanged(self.config:get(configKey))
            end
        end
        box.Text = tostring(self.config:get(configKey))
    end))

    return row
end

function GUI:_createTextInput(parent, order, label, configKey, placeholder, onChanged)
    local row = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, 6)

    mk("TextLabel", {
        Size = UDim2.new(1, -160, 1, 0),
        Position = UDim2.fromOffset(8, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local box = mk("TextBox", {
        Size = UDim2.fromOffset(146, 22),
        Position = UDim2.new(1, -152, 0.5, -11),
        BackgroundColor3 = THEME.BgBase,
        Text = tostring(self.config:get(configKey) or ""),
        PlaceholderText = placeholder or "",
        PlaceholderColor3 = THEME.TextMuted,
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        ClearTextOnFocus = false,
    }, row)
    addCorner(box, 5)
    addStroke(box, THEME.Border, 1, 0.65)

    local function sync()
        if not box:IsFocused() then
            box.Text = tostring(self.config:get(configKey) or "")
        end
    end
    table.insert(self.refreshCallbacks, sync)

    self:_trackConn(box.FocusLost:Connect(function()
        self.config:set(configKey, tostring(box.Text or ""))
        box.Text = tostring(self.config:get(configKey) or "")
        if type(onChanged) == "function" then
            onChanged(box.Text)
        end
    end))

    return row
end

function GUI:_createDropdown(parent, order, label, getOptionsFn, configKey, onPicked)
    local container = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(container, 6)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
    }, container)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, container)

    local header = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, container)

    mk("TextLabel", {
        Size = UDim2.new(0.45, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    local selBtn = mk("TextButton", {
        Size = UDim2.new(0.55, 0, 1, 0),
        Position = UDim2.new(0.45, 0, 0, 0),
        BackgroundColor3 = THEME.BgBase,
        Text = "Select...",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, header)
    addCorner(selBtn, 5)
    addStroke(selBtn, THEME.Border, 1, 0.65)

    local optionsFrame = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = false,
    }, container)
    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
    }, optionsFrame)

    local function syncLabel()
        local cur = self.config:get(configKey)
        local opts = getOptionsFn()
        for _, opt in ipairs(opts) do
            if opt.value == cur then
                selBtn.Text = opt.label .. " v"
                return
            end
        end
        selBtn.Text = tostring(cur) .. " v"
    end
    table.insert(self.refreshCallbacks, syncLabel)

    local function rebuildOptions()
        for _, child in ipairs(optionsFrame:GetChildren()) do
            if child:IsA("TextButton") then
                child:Destroy()
            end
        end
        for idx, opt in ipairs(getOptionsFn()) do
            local optBtn = mk("TextButton", {
                LayoutOrder = idx,
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundColor3 = (opt.value == self.config:get(configKey)) and THEME.AccentDim or THEME.BgBase,
                Text = opt.label,
                TextColor3 = THEME.Text,
                Font = Enum.Font.Gotham,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, optionsFrame)
            addCorner(optBtn, 4)
            mk("UIPadding", { PaddingLeft = UDim.new(0, 8) }, optBtn)
            optBtn.MouseButton1Click:Connect(function()
                self.config:set(configKey, opt.value)
                optionsFrame.Visible = false
                syncLabel()
                if type(onPicked) == "function" then
                    onPicked(opt.value)
                end
            end)
        end
    end

    self:_trackConn(selBtn.MouseButton1Click:Connect(function()
        if not optionsFrame.Visible then
            rebuildOptions()
        end
        optionsFrame.Visible = not optionsFrame.Visible
    end))

    syncLabel()
    return container
end

-- ============================================================
-- TAB 1: AUTO FISHING SECTIONS (A - G)
-- ============================================================

function GUI:_buildSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - MAIN CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "Auto Fishing: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.fishing.running
        masterLabel.Text = isOn and (self.fishing.paused and "Auto Fishing: PAUSED" or "Auto Fishing: ON") or "Auto Fishing: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and THEME.Success or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    self.fishing:subscribeMonitor(syncMaster)

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if self.fishing.running then
            self.fishing:stop("Stopped via ON/OFF toggle")
        else
            self.fishing:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START FISHING", Color3.fromRGB(24, 108, 76), function()
        self.fishing:start()
    end)
    self:_createButton(btnGrid, "STOP FISHING", Color3.fromRGB(132, 38, 44), function()
        self.fishing:stop("Stopped via STOP button")
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(138, 96, 24), function()
        self.fishing:pause()
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(36, 86, 150), function()
        self.fishing:resume()
    end)
    self:_createButton(btnGrid, "RESET SESSION", THEME.BgControl, function()
        self.fishing:resetSession()
    end)

    syncMaster()
end

function GUI:_buildSectionB_Automation(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - AUTOMATION SETTINGS")

    local depLabel = mk("TextLabel", {
        LayoutOrder = 10,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.35,
        Text = "Dependencies: OK",
        TextColor3 = THEME.Success,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(depLabel, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, depLabel)

    local function updateDeps()
        local warnings = self.fishing:validateDependencies()
        if #warnings == 0 then
            depLabel.Text = "Dependencies: All active modules satisfied."
            depLabel.TextColor3 = THEME.Success
        else
            depLabel.Text = "Dependency Notice:\n- " .. table.concat(warnings, "\n- ")
            depLabel.TextColor3 = THEME.Warning
        end
    end
    table.insert(self.refreshCallbacks, updateDeps)

    self:_createToggle(sec, 1, "Auto Cast", "autoCast", updateDeps)
    self:_createToggle(sec, 2, "Auto Hook (FishState Bite Event)", "autoHook", updateDeps)
    self:_createToggle(sec, 3, "Auto Reel", "autoReel", updateDeps)
    self:_createToggle(sec, 4, "Auto Bait", "autoBait", updateDeps)
    self:_createToggle(sec, 5, "Auto Reconnect (World Session)", "autoReconnect", updateDeps)

    updateDeps()
end

function GUI:_buildSectionC_Configuration(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - FISHING CONFIGURATION")

    self:_createDropdown(sec, 1, "Fishing Rod Selection", function()
        local opts = { { value = 0, label = "Auto / Currently Equipped" } }
        for _, r in ipairs(self.adapter:getAllRods()) do
            local tag = r.equipped and " [Equipped]" or (r.owned and " [Owned]" or " [Not Owned]")
            table.insert(opts, { value = r.id, label = string.format("%s (#%d)%s", r.name, r.id, tag) })
        end
        return opts
    end, "selectedRodId")

    self:_createToggle(sec, 2, "Auto Equip Selected Rod", "autoEquipRod")

    self:_createDropdown(sec, 3, "Target Water Mode", function()
        return {
            { value = "AutoNearest", label = "Auto Nearest Water (Reach 1)" },
            { value = "ManualOffset", label = "Manual Tile Offset (-1..1)" },
        }
    end, "targetMode")

    self:_createNumberInput(sec, 5, "Manual Offset X (-1..1)", "targetOffsetX", true)
    self:_createNumberInput(sec, 6, "Manual Offset Y (-1..1)", "targetOffsetY", true)
    self:_createNumberInput(sec, 7, "Casting Delay (sec, 0.2-10)", "castingDelaySec", false)
    self:_createNumberInput(sec, 8, "Bite Timeout (sec, 6-45)", "biteTimeoutSec", false)

    local biteApiRow = mk("TextLabel", {
        LayoutOrder = 9,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.35,
        Text = "  Bite Detection Mode: Event-Driven (world.on FishState / FishCast)",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(biteApiRow, 6)

    self:_createNumberInput(sec, 10, "Reel Delay (ms, 0-1000)", "reelDelayMs", true)
    self:_createToggle(sec, 11, "Auto Secret Fish Fight Assist", "autoSecretFight")
    self:_createNumberInput(sec, 12, "Reset Cycle Delay (sec)", "resetDelaySec", false)
    self:_createNumberInput(sec, 13, "Max Attempts (0 = Unlimited)", "maxAttempts", true)
    self:_createToggle(sec, 14, "Stop On Bait Empty", "stopOnBaitEmpty")
    self:_createToggle(sec, 15, "Stop On Critical Error", "stopOnCriticalError")
    self:_createNumberInput(sec, 16, "Reconnect Delay (sec)", "reconnectDelaySec", false)
end

function GUI:_buildSectionG_BaitSelection(parent, order)
    local sec = self:_createSection(parent, order, "SECTION G - BAIT SELECTION SYSTEM")

    local function getBaitOptions(noneLabel)
        local opts = { { value = 0, label = noneLabel } }
        for _, b in ipairs(self.adapter:getAllBaits()) do
            local envTag = b.env and (" [" .. b.env .. "]") or ""
            local cntTag = b.known and tostring(b.count) or "Unknown"
            table.insert(opts, {
                value = b.id,
                label = string.format("%s (%s)%s", b.name, cntTag, envTag),
            })
        end
        return opts
    end

    self:_createDropdown(sec, 1, "Bait Selection (Primary)", function()
        return getBaitOptions("None (Manual / Preference)")
    end, "selectedBaitId")

    local infoGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, infoGrid)

    local function mkInfoCell(idx, title)
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, infoGrid)
        addCorner(cell, 6)
        mk("TextLabel", {
            Size = UDim2.new(1, -8, 0, 14),
            Position = UDim2.fromOffset(5, 2),
            BackgroundTransparency = 1,
            Text = title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)
        local val = mk("TextLabel", {
            Size = UDim2.new(1, -8, 0, 16),
            Position = UDim2.fromOffset(5, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)
        return val
    end

    local selBaitLbl = mkInfoCell(1, "Selected Bait")
    local baitQtyLbl = mkInfoCell(2, "Bait Quantity")
    local baitStatLbl = mkInfoCell(3, "Bait Status")

    local notifLbl = mk("TextLabel", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.3,
        Text = "",
        TextColor3 = THEME.Warning,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Visible = false,
    }, sec)
    addCorner(notifLbl, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, notifLbl)

    local actionRow = mk("Frame", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
    }, sec)
    local refreshBtn = self:_createButton(actionRow, "Refresh Bait List", THEME.AccentDim, function()
        self:refreshAllControls()
        self:refreshMonitor()
        if self.logger then
            local info = self.autoBait and self.autoBait:getSelectionInfo()
            self.logger:log("BAIT", string.format("Refreshed Bait List: %s | Qty=%s | Status=%s",
                info and info.selectedName or "?",
                info and info.quantityText or "Unknown",
                info and info.statusText or "Unknown"))
        end
    end)
    refreshBtn.Size = UDim2.new(1, 0, 0, 26)

    self:_createToggle(sec, 5, "Auto Select Bait", "autoSelectBait")
    self:_createDropdown(sec, 6, "Secondary Bait", function()
        return getBaitOptions("None")
    end, "secondaryBaitId")
    self:_createToggle(sec, 7, "Automatic Bait Switching", "autoSwitchBait")
    self:_createToggle(sec, 8, "Stop When Selected Bait Unavailable", "stopWhenSelectedBaitUnavailable")

    local orderCard = mk("Frame", {
        LayoutOrder = 9,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, sec)
    addCorner(orderCard, 6)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, orderCard)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, orderCard)

    local orderTop = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
    }, orderCard)
    mk("TextLabel", {
        Size = UDim2.new(1, -170, 1, 0),
        BackgroundTransparency = 1,
        Text = "Preferred Bait Order (Priority)",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, orderTop)

    local addBtn = self:_createButton(orderTop, "+ Add Bait", THEME.AccentDim, function() end)
    addBtn.Size = UDim2.fromOffset(78, 20)
    addBtn.Position = UDim2.new(1, -162, 0, 1)

    local resetOrderBtn = self:_createButton(orderTop, "Reset Order", THEME.BgBase, function()
        self.config:set("preferredBaitOrder", nil)
    end)
    resetOrderBtn.Size = UDim2.fromOffset(78, 20)
    resetOrderBtn.Position = UDim2.new(1, -78, 0, 1)

    local addPicker = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = false,
    }, orderCard)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, addPicker)

    local orderList = mk("ScrollingFrame", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 96),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, orderCard)
    addCorner(orderList, 5)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, orderList)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, orderList)

    local function rebuildOrderList()
        for _, child in ipairs(orderList:GetChildren()) do
            if child:IsA("Frame") or child:IsA("TextLabel") then
                child:Destroy()
            end
        end
        local orderTbl = self.config:get("preferredBaitOrder") or {}
        if #orderTbl == 0 then
            mk("TextLabel", {
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                Text = "Empty preference list. Click '+ Add Bait' to add.",
                TextColor3 = THEME.TextMuted,
                Font = Enum.Font.Gotham,
                TextSize = 10,
            }, orderList)
            return
        end

        for idx, baitId in ipairs(orderTbl) do
            local row = mk("Frame", {
                LayoutOrder = idx,
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundColor3 = THEME.BgCard,
                BackgroundTransparency = 0.2,
            }, orderList)
            addCorner(row, 4)

            local okCnt, cnt = self.adapter:getInventoryCountSafe(baitId)
            local cntStr = okCnt and tostring(cnt) or "Unknown"
            mk("TextLabel", {
                Size = UDim2.new(1, -76, 1, 0),
                Position = UDim2.fromOffset(6, 0),
                BackgroundTransparency = 1,
                Text = string.format("%d. %s (#%d) [%s]", idx, self.adapter:getItemName(baitId), baitId, cntStr),
                TextColor3 = THEME.Text,
                Font = Enum.Font.Gotham,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)

            local upBtn = mk("TextButton", {
                Size = UDim2.fromOffset(20, 18),
                Position = UDim2.new(1, -68, 0.5, -9),
                BackgroundColor3 = THEME.BgControl,
                Text = "^",
                TextColor3 = THEME.TextSub,
                Font = Enum.Font.GothamBold,
                TextSize = 10,
            }, row)
            addCorner(upBtn, 4)
            upBtn.MouseButton1Click:Connect(function()
                if idx > 1 then
                    local nextOrd = table.clone(orderTbl)
                    nextOrd[idx], nextOrd[idx - 1] = nextOrd[idx - 1], nextOrd[idx]
                    self.config:set("preferredBaitOrder", nextOrd)
                end
            end)

            local dnBtn = mk("TextButton", {
                Size = UDim2.fromOffset(20, 18),
                Position = UDim2.new(1, -45, 0.5, -9),
                BackgroundColor3 = THEME.BgControl,
                Text = "v",
                TextColor3 = THEME.TextSub,
                Font = Enum.Font.GothamBold,
                TextSize = 10,
            }, row)
            addCorner(dnBtn, 4)
            dnBtn.MouseButton1Click:Connect(function()
                if idx < #orderTbl then
                    local nextOrd = table.clone(orderTbl)
                    nextOrd[idx], nextOrd[idx + 1] = nextOrd[idx + 1], nextOrd[idx]
                    self.config:set("preferredBaitOrder", nextOrd)
                end
            end)

            local rmBtn = mk("TextButton", {
                Size = UDim2.fromOffset(20, 18),
                Position = UDim2.new(1, -22, 0.5, -9),
                BackgroundColor3 = Color3.fromRGB(95, 32, 38),
                Text = "x",
                TextColor3 = THEME.Text,
                Font = Enum.Font.GothamBold,
                TextSize = 10,
            }, row)
            addCorner(rmBtn, 4)
            rmBtn.MouseButton1Click:Connect(function()
                local nextOrd = table.clone(orderTbl)
                table.remove(nextOrd, idx)
                self.config:set("preferredBaitOrder", nextOrd)
            end)
        end
    end

    self:_trackConn(addBtn.MouseButton1Click:Connect(function()
        if not addPicker.Visible then
            for _, c in ipairs(addPicker:GetChildren()) do
                if c:IsA("TextButton") then c:Destroy() end
            end
            for i, b in ipairs(self.adapter:getAllBaits()) do
                local btn = mk("TextButton", {
                    LayoutOrder = i,
                    Size = UDim2.new(1, 0, 0, 20),
                    BackgroundColor3 = THEME.BgBase,
                    Text = string.format("+ %s (#%d) [%s]", b.name, b.id, b.known and tostring(b.count) or "Unknown"),
                    TextColor3 = THEME.Text,
                    Font = Enum.Font.Gotham,
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, addPicker)
                addCorner(btn, 4)
                mk("UIPadding", { PaddingLeft = UDim.new(0, 6) }, btn)
                btn.MouseButton1Click:Connect(function()
                    local cur = table.clone(self.config:get("preferredBaitOrder") or {})
                    if not table.find(cur, b.id) then
                        table.insert(cur, b.id)
                        self.config:set("preferredBaitOrder", cur)
                    end
                    addPicker.Visible = false
                end)
            end
        end
        addPicker.Visible = not addPicker.Visible
    end))

    local function syncBaitSection()
        if self.autoBait then
            local info = self.autoBait:getSelectionInfo()
            selBaitLbl.Text = info.selectedName
            baitQtyLbl.Text = info.quantityText
            baitStatLbl.Text = info.statusText
            baitStatLbl.TextColor3 = (info.statusText == "Available") and THEME.Success
                or (info.statusText == "Unknown" and THEME.Warning or THEME.Danger)
            if info.notification and info.notification ~= "" then
                notifLbl.Text = "Notice: " .. tostring(info.notification)
                notifLbl.Visible = true
            else
                notifLbl.Visible = false
            end
        end
        rebuildOrderList()
    end

    table.insert(self.refreshCallbacks, syncBaitSection)
    self.fishing:subscribeMonitor(syncBaitSection)
    syncBaitSection()
end

function GUI:_buildSectionD_AccountConfig(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - ACCOUNT CONFIGURATION")

    local userLbl = mk("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.3,
        Text = "  Current Username: " .. self.account:getUsername(),
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(userLbl, 6)

    local statusLbl = mk("TextLabel", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.3,
        Text = "  Config Status: " .. self.config:getStatus(),
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, sec)
    addCorner(statusLbl, 6)

    local function syncAccount()
        userLbl.Text = string.format("  Current Username: %s (ID: %s)", self.account:getUsername(), tostring(self.account:getUserId()))
        statusLbl.Text = "  Config Status: " .. self.config:getStatus()
    end
    table.insert(self.refreshCallbacks, syncAccount)

    local btnRow = mk("Frame", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 26),
        CellPadding = UDim2.fromOffset(6, 0),
    }, btnRow)

    self:_createButton(btnRow, "Load Account Config", THEME.BgControl, function()
        self.config:load()
        syncAccount()
    end)
    self:_createButton(btnRow, "Save Account Config", THEME.AccentDim, function()
        self.config:save()
        syncAccount()
    end)
    self:_createButton(btnRow, "Reset Account Config", Color3.fromRGB(112, 42, 48), function()
        self.config:reset(false)
        syncAccount()
    end)

    syncAccount()
end

function GUI:_buildSectionE_LiveMonitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION E - LIVE MONITOR")

    local grid = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local fields = {
        { key = "autoFishingStatus", title = "Auto Fishing Status" },
        { key = "currentState", title = "Current State" },
        { key = "currentActivity", title = "Current Activity" },
        { key = "biteStatus", title = "Bite Detection Status" },
        { key = "rodStatus", title = "Fishing Rod Status" },
        { key = "baitStatus", title = "Bait Availability" },
        { key = "connectionStatus", title = "Connection Status" },
        { key = "sessionDuration", title = "Session Duration" },
        { key = "totalAttempts", title = "Total Fishing Attempts" },
        { key = "successfulSessions", title = "Successful Sessions" },
        { key = "failedSessions", title = "Failed Sessions" },
        { key = "errorCounter", title = "Error Counter" },
    }

    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.monitorLabels[f.key] = valLbl
    end
end

function GUI:_buildSectionF_ActivityLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION F - ACTIVITY LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Real-time Event & Error Timeline",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        self.logger:clear()
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.logFrame = logFrame
    self._logSeq = 0
end

-- ============================================================
-- TAB 2: AUTO BUYSHOP SECTIONS (A - E)
-- ============================================================

function GUI:_buildShopSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - MAIN CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "Auto BuyShop: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.buyShop and self.buyShop.running
        local isPaused = self.buyShop and self.buyShop.paused
        masterLabel.Text = isOn and (isPaused and "Auto BuyShop: PAUSED" or "Auto BuyShop: ON") or "Auto BuyShop: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and THEME.Success or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    if self.buyShop then
        self.buyShop:subscribeMonitor(syncMaster)
    end

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if not self.buyShop then return end
        if self.buyShop.running then
            self.buyShop:stop("Stopped via ON/OFF toggle")
        else
            self.buyShop:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START BUYING", Color3.fromRGB(24, 108, 76), function()
        if self.buyShop then self.buyShop:start() end
    end)
    self:_createButton(btnGrid, "STOP BUYING", Color3.fromRGB(132, 38, 44), function()
        if self.buyShop then self.buyShop:stop("Stopped via STOP button") end
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(138, 96, 24), function()
        if self.buyShop then self.buyShop:pause() end
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(36, 86, 150), function()
        if self.buyShop then self.buyShop:resume() end
    end)
    self:_createButton(btnGrid, "REFRESH SHOP", THEME.AccentDim, function()
        if self.buyShop then self.buyShop:refreshShop() end
    end)

    syncMaster()
end

function GUI:_buildShopSectionB_ItemList(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - SHOP ITEM LIST")

    local searchRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
    }, sec)
    addCorner(searchRow, 6)

    local searchBox = mk("TextBox", {
        Size = UDim2.new(1, -16, 1, -6),
        Position = UDim2.fromOffset(8, 3),
        BackgroundTransparency = 1,
        Text = "",
        PlaceholderText = "Search item name, key, or ID...",
        PlaceholderColor3 = THEME.TextMuted,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
    }, searchRow)
    self.shopSearchBox = searchBox

    self:_createDropdown(sec, 2, "Category Filter", function()
        if self.shopScanner and self.shopScanner.apiReady then
            local opts = {}
            for _, c in ipairs(self.shopScanner:getCategories()) do
                table.insert(opts, { value = c.key, label = c.label })
            end
            return opts
        end
        return { { value = "ALL", label = "All Categories" } }
    end, "shopCategoryFilter", function()
        self:_applyShopFilters()
    end)

    self:_createToggle(sec, 3, "Filter: Available Items Only", "shopAvailableOnly", function()
        self:_applyShopFilters()
    end)

    local bulkRow = mk("Frame", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
    }, sec)

    local selAllBtn = self:_createButton(bulkRow, "Select All", THEME.AccentDim, function()
        local visibleKeys = self:_getVisibleShopKeys(true)
        self.config:setManyShopItemsSelected(visibleKeys, true, true)
        self:_syncShopCheckboxes()
    end)
    selAllBtn.Size = UDim2.fromOffset(100, 24)
    selAllBtn.Position = UDim2.fromOffset(0, 1)

    local deselAllBtn = self:_createButton(bulkRow, "Deselect All", Color3.fromRGB(95, 32, 38), function()
        local visibleKeys = self:_getVisibleShopKeys(false)
        self.config:setManyShopItemsSelected(visibleKeys, false, true)
        self:_syncShopCheckboxes()
    end)
    deselAllBtn.Size = UDim2.fromOffset(100, 24)
    deselAllBtn.Position = UDim2.fromOffset(106, 1)

    local listCountLbl = mk("TextLabel", {
        Size = UDim2.new(1, -214, 1, 0),
        Position = UDim2.fromOffset(212, 0),
        BackgroundTransparency = 1,
        Text = "0 items",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, bulkRow)
    self.shopListCountLbl = listCountLbl

    local apiBanner = mk("TextLabel", {
        LayoutOrder = 5,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        Text = "Shop API unavailable",
        TextColor3 = THEME.Danger,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextWrapped = true,
        Visible = false,
    }, sec)
    addCorner(apiBanner, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, apiBanner)
    self.shopApiBanner = apiBanner

    local listFrame = mk("ScrollingFrame", {
        LayoutOrder = 6,
        Size = UDim2.new(1, 0, 0, 220),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        ScrollBarThickness = 5,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(listFrame, 6)
    addStroke(listFrame, THEME.Border, 1, 0.72)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
    }, listFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, listFrame)
    self.shopListFrame = listFrame

    self:_trackConn(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        self:_applyShopFilters()
    end))

    table.insert(self.refreshCallbacks, function()
        self:_syncShopCheckboxes()
        self:_applyShopFilters()
    end)

    self:_syncShopListUI()
end

function GUI:_getVisibleShopKeys(onlyAutoBuyable)
    local keys = {}
    for _, entry in ipairs(self._shopRowEntries) do
        if entry.row.Visible then
            if not onlyAutoBuyable or entry.item.autoBuyable then
                table.insert(keys, entry.item.key)
            end
        end
    end
    return keys
end

function GUI:_syncShopCheckboxes()
    local selectedMap = self.config:get("selectedShopItems") or {}
    for _, entry in ipairs(self._shopRowEntries) do
        local isSel = selectedMap[entry.item.key] == true
        entry.checkBtn.Text = isSel and "ON" or ""
        entry.checkBtn.BackgroundColor3 = isSel and THEME.Success or THEME.BgBase
        entry.row.BackgroundColor3 = isSel and Color3.fromRGB(22, 38, 48) or THEME.BgCard
    end
end

function GUI:_applyShopFilters()
    if not self.shopListFrame then return end
    local q = string.lower(self.shopSearchBox and self.shopSearchBox.Text or "")
    local cat = self.config:get("shopCategoryFilter") or "ALL"
    local availOnly = self.config:get("shopAvailableOnly") == true

    local shown = 0
    local total = #self._shopRowEntries
    for _, entry in ipairs(self._shopRowEntries) do
        local it = entry.item
        local matchCat = (cat == "ALL") or (it.category == cat)
        local matchAvail = (not availOnly) or (it.available == true)
        local matchSearch = true
        if q ~= "" then
            matchSearch = string.find(string.lower(it.name), q, 1, true) ~= nil
                or string.find(string.lower(it.key), q, 1, true) ~= nil
                or string.find(tostring(it.itemId), q, 1, true) ~= nil
        end
        local vis = matchCat and matchAvail and matchSearch
        entry.row.Visible = vis
        if vis then
            shown = shown + 1
        end
    end

    if self.shopListCountLbl then
        self.shopListCountLbl.Text = string.format("%d/%d items", shown, total)
    end
end

function GUI:_syncShopListUI()
    if not self.shopListFrame or not self.shopScanner then return end

    if not self.shopScanner.apiReady then
        for _, e in ipairs(self._shopRowEntries) do
            if e.row and e.row.Parent then e.row:Destroy() end
        end
        table.clear(self._shopRowEntries)
        if self.shopApiBanner then
            self.shopApiBanner.Text = "API Unavailable: " .. tostring(self.shopScanner.lastError or "Growblox Shop API not detected")
            self.shopApiBanner.Visible = true
        end
        if self.shopListCountLbl then
            self.shopListCountLbl.Text = "0 items"
        end
        return
    end

    if self.shopApiBanner then
        self.shopApiBanner.Visible = false
    end

    local items = self.shopScanner:getItems()
    local selectedMap = self.config:get("selectedShopItems") or {}

    local sameStructure = (#self._shopRowEntries == #items)
    if sameStructure then
        for i, it in ipairs(items) do
            if self._shopRowEntries[i].item.key ~= it.key then
                sameStructure = false
                break
            end
        end
    end

    if sameStructure then
        for i, it in ipairs(items) do
            local entry = self._shopRowEntries[i]
            entry.item = it
            entry.metaLbl.Text = string.format("#%d | %s %s | Stock: %s | %s",
                it.itemId, formatComma(it.price), it.currency, it.stockText, it.statusText)
            entry.statusLbl.Text = (it.lastTxStatus ~= "-" and it.lastTxStatus) or it.statusText
            entry.statusLbl.TextColor3 = it.available and THEME.Success or THEME.Warning
        end
        self:_syncShopCheckboxes()
        self:_applyShopFilters()
        return
    end

    for _, e in ipairs(self._shopRowEntries) do
        if e.row and e.row.Parent then e.row:Destroy() end
    end
    table.clear(self._shopRowEntries)

    for idx, it in ipairs(items) do
        local isSel = selectedMap[it.key] == true
        local row = mk("Frame", {
            LayoutOrder = idx,
            Size = UDim2.new(1, 0, 0, 42),
            BackgroundColor3 = isSel and Color3.fromRGB(22, 38, 48) or THEME.BgCard,
            BackgroundTransparency = 0.15,
            BorderSizePixel = 0,
        }, self.shopListFrame)
        addCorner(row, 6)

        local checkBtn = mk("TextButton", {
            Size = UDim2.fromOffset(26, 22),
            Position = UDim2.fromOffset(6, 10),
            BackgroundColor3 = isSel and THEME.Success or THEME.BgBase,
            Text = isSel and "ON" or "",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
        }, row)
        addCorner(checkBtn, 4)
        addStroke(checkBtn, THEME.Border, 1, 0.65)

        mk("TextLabel", {
            Size = UDim2.new(1, -118, 0, 18),
            Position = UDim2.fromOffset(38, 4),
            BackgroundTransparency = 1,
            Text = string.format("%s [%s]", it.name, string.upper(it.category)),
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        local metaLbl = mk("TextLabel", {
            Size = UDim2.new(1, -118, 0, 15),
            Position = UDim2.fromOffset(38, 23),
            BackgroundTransparency = 1,
            Text = string.format("#%d | %s %s | Stock: %s | %s",
                it.itemId, formatComma(it.price), it.currency, it.stockText, it.statusText),
            TextColor3 = THEME.TextSub,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        local statusLbl = mk("TextLabel", {
            Size = UDim2.fromOffset(72, 24),
            Position = UDim2.new(1, -78, 0.5, -12),
            BackgroundTransparency = 1,
            Text = (it.lastTxStatus ~= "-" and it.lastTxStatus) or it.statusText,
            TextColor3 = it.available and THEME.Success or THEME.Warning,
            Font = Enum.Font.GothamSemibold,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        local entry = {
            row = row,
            checkBtn = checkBtn,
            metaLbl = metaLbl,
            statusLbl = statusLbl,
            item = it,
        }
        table.insert(self._shopRowEntries, entry)

        checkBtn.MouseButton1Click:Connect(function()
            if not it.autoBuyable then
                return
            end
            local curMap = self.config:get("selectedShopItems") or {}
            local nextSel = not (curMap[it.key] == true)
            self.config:setShopItemSelected(it.key, nextSel, true)
            self:_syncShopCheckboxes()
        end)
    end

    self:_syncShopCheckboxes()
    self:_applyShopFilters()
end

function GUI:_buildShopSectionC_Settings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - BUYSHOP SETTINGS")

    self:_createToggle(sec, 1, "Fast Purchase Mode", "fastPurchaseMode")
    self:_createToggle(sec, 7, "Instant Buy (Tanpa Delay)", "instantBuy")
    self:_createNumberInput(sec, 2, "Purchase Delay (sec, 0.08-10)", "purchaseDelaySec", false)
    self:_createToggle(sec, 3, "Auto Retry Failed Purchase", "autoRetry")
    self:_createNumberInput(sec, 4, "Max Purchase Retries (0-10)", "maxPurchaseRetries", true)
    self:_createToggle(sec, 5, "Auto Skip Unavailable Items", "autoSkipUnavailable")
    self:_createToggle(sec, 6, "Auto Refresh Shop", "autoRefreshShop")
end

function GUI:_buildShopSectionD_Monitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - LIVE MONITOR")

    local grid = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local fields = {
        { key = "autoBuyShopStatus", title = "Auto BuyShop Status" },
        { key = "currentItem", title = "Current Item" },
        { key = "currentItemId", title = "Current Item ID" },
        { key = "purchaseStatus", title = "Purchase Status" },
        { key = "totalSelected", title = "Selected Items" },
        { key = "totalPurchased", title = "Total Purchased" },
        { key = "totalFailed", title = "Total Failed" },
        { key = "totalSkipped", title = "Total Skipped" },
        { key = "currentCurrency", title = "Current Currency" },
        { key = "totalSpending", title = "Total Spending" },
    }

    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.shopMonitorLabels[f.key] = valLbl
    end
end

function GUI:_buildShopSectionE_PurchaseLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION E - PURCHASE LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Shop Transaction History",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        if self.purchaseLogger then
            self.purchaseLogger:clear()
        end
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.shopLogFrame = logFrame
    self._shopLogSeq = 0
end

-- ============================================================
-- TAB 3: AUTO ROTASI SECTIONS (A - H)
-- ============================================================

function GUI:_buildRotSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - MAIN CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "AUTO ROTASI: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.rotation and self.rotation.running
        local isPaused = self.rotation and self.rotation.paused
        masterLabel.Text = isOn and (isPaused and "AUTO ROTASI: PAUSED" or "AUTO ROTASI: ON") or "AUTO ROTASI: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and THEME.Success or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    if self.rotation then
        table.insert(self._unsubs, self.rotation:subscribeMonitor(syncMaster))
    elseif self.rotMonitor then
        table.insert(self._unsubs, self.rotMonitor:subscribe(syncMaster))
    end

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if not self.rotation then return end
        if self.rotation.running then
            self.rotation:stop("Stopped via ON/OFF toggle")
        else
            self.rotation:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START", Color3.fromRGB(24, 108, 76), function()
        if self.rotation then self.rotation:start() end
    end)
    self:_createButton(btnGrid, "STOP", Color3.fromRGB(132, 38, 44), function()
        if self.rotation then self.rotation:stop("Stopped via STOP button") end
    end)
    self:_createButton(btnGrid, "RESET STATUS", THEME.BgControl, function()
        if self.rotation then self.rotation:reset() end
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(138, 96, 24), function()
        if self.rotation then self.rotation:pause() end
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(36, 86, 150), function()
        if self.rotation then self.rotation:resume() end
    end)

    syncMaster()
end

function GUI:_buildRotSectionB_WorldSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - WORLD SETTINGS")

    self:_createTextInput(sec, 1, "World List (A,B,C = Rotate In Order)", "rotationWorldList", "e.g. FARM1,FARM2,FARM3", function()
        self:refreshMonitor()
    end)
    self:_createTextInput(sec, 2, "World Name (Used If List Empty; Empty = Current)", "rotationWorldName", "e.g. MYFARM", function()
        self:refreshMonitor()
    end)
    self:_createTextInput(sec, 3, "Door ID (Optional / Saved)", "rotationDoorID", "e.g. 1234", function()
        self:refreshMonitor()
    end)

    local infoGrid = mk("Frame", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, infoGrid)

    local worldFields = {
        { key = "connectStatus", title = "Connect Status" },
        { key = "worldSectionCurrentWorld", title = "Current World" },
    }
    for idx, f in ipairs(worldFields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, infoGrid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.rotMonitorLabels[f.key] = valLbl
    end
end

function GUI:_buildRotSectionC_HarvestSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - HARVEST SETTINGS")

    local itemPreview = mk("TextLabel", {
        LayoutOrder = 10,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.3,
        Text = "Block / Seed Info: -",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(itemPreview, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, itemPreview)

    local function syncItemPreview()
        local bId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
        local resolvedSId, inferred = self.rotConfig and self.rotConfig:resolveSeedId() or 0, false
        local bName = (bId > 0) and self.adapter:getItemName(bId) or "None"
        local sName = (resolvedSId > 0) and self.adapter:getItemName(resolvedSId) or "None"
        local tag = inferred and " [Auto Block+1]" or ""
        itemPreview.Text = string.format("Block: %s (#%d)  |  Seed: %s (#%d)%s", bName, bId, sName, resolvedSId, tag)
    end
    table.insert(self.refreshCallbacks, syncItemPreview)

    self:_createToggle(sec, 1, "Enable Harvest", "rotationHarvestEnabled")
    self:_createNumberInput(sec, 2, "Block ID", "rotationBlockID", true, function(val)
        if self.config:get("rotationAutoSeedID") == true then
            local inferred = self.adapter:inferSeedId(val) or (math.floor(val) + 1)
            self.config:set("rotationSeedID", inferred)
        end
        syncItemPreview()
    end)
    self:_createNumberInput(sec, 3, "Seed ID", "rotationSeedID", true, syncItemPreview)
    self:_createToggle(sec, 4, "Auto Seed ID (Block ID + 1)", "rotationAutoSeedID", function(isAuto)
        if isAuto then
            local bId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
            if bId > 0 then
                local inferred = self.adapter:inferSeedId(bId) or (bId + 1)
                self.config:set("rotationSeedID", inferred)
            end
        end
        syncItemPreview()
    end)
    self:_createNumberInput(sec, 5, "Maximum Block (1-400)", "rotationMaxBlock", true)
    self:_createNumberInput(sec, 6, "Harvest Delay (ms, 50-5000)", "rotationHarvestDelayMs", true)

    syncItemPreview()
end

function GUI:_buildRotSectionD_PnbSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - PNB SETTINGS")

    self:_createToggle(sec, 1, "Enable PNB", "rotationPNBEnabled")
    self:_createNumberInput(sec, 2, "PNB Place Delay (ms, 50-5000)", "rotationPNBDelayMs", true)
    self:_createNumberInput(sec, 3, "PNB Action Delay (ms, 20-5000)", "rotationPNBActionDelayMs", true)

    self:_createDropdown(sec, 4, "PNB Width", function()
        return {
            { value = 1, label = "1 Tile" },
            { value = 3, label = "3 Tiles" },
            { value = 5, label = "5 Tiles" },
        }
    end, "rotationPNBWidth")

    self:_createDropdown(sec, 5, "PNB Direction", function()
        return {
            { value = "UP", label = "UP (Above Player)" },
            { value = "DOWN", label = "DOWN (Below Player)" },
        }
    end, "rotationPNBDirection")

    self:_createNumberInput(sec, 6, "PNB Start X (0-500)", "rotationPNBStartX", true)
    self:_createNumberInput(sec, 7, "PNB Start Y (0-500)", "rotationPNBStartY", true)
end

function GUI:_buildRotSectionE_PlantSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION E - PLANT SETTINGS")

    self:_createToggle(sec, 1, "Enable Plant", "rotationPlantEnabled")
    self:_createNumberInput(sec, 2, "Target Seed Threshold (1-400)", "rotationTargetSeed", true)
    self:_createNumberInput(sec, 3, "Plant Delay (ms, 50-5000)", "rotationPlantDelayMs", true)
end

function GUI:_buildRotSectionF_CollectAndMovement(parent, order)
    local sec = self:_createSection(parent, order, "SECTION F - COLLECT, MOVEMENT & SAFETY")

    self:_createToggle(sec, 1, "Auto Collect", "rotationAutoCollect")
    self:_createToggle(sec, 2, "Collect After Harvest", "rotationCollectAfterHarvest")
    self:_createToggle(sec, 3, "Collect After PNB", "rotationCollectAfterPNB")
    self:_createNumberInput(sec, 4, "Collect Delay (ms, 0-500)", "rotationCollectDelayMs", true)
    self:_createToggle(sec, 5, "Auto Walk (FindPath A*)", "rotationAutoWalk")
    self:_createNumberInput(sec, 6, "Max Retries (1-20)", "rotationMaxRetries", true)
    self:_createNumberInput(sec, 7, "Stuck Timeout (sec, 3-120)", "rotationStuckTimeoutSec", false)
    self:_createNumberInput(sec, 8, "Scan Delay (ms, 20-2000)", "rotationScanDelayMs", true)
    self:_createToggle(sec, 9, "Stop On World Disconnect", "rotationStopOnWorldDisconnect")

    local statusCell = mk("Frame", {
        LayoutOrder = 10,
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, sec)
    addCorner(statusCell, 6)

    mk("TextLabel", {
        Size = UDim2.new(1, -10, 0, 14),
        Position = UDim2.fromOffset(8, 2),
        BackgroundTransparency = 1,
        Text = "Movement Status",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, statusCell)

    local moveVal = mk("TextLabel", {
        Size = UDim2.new(1, -10, 0, 16),
        Position = UDim2.fromOffset(8, 16),
        BackgroundTransparency = 1,
        Text = "Idle",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, statusCell)
    self.rotMonitorLabels.movementStatus = moveVal
end

function GUI:_buildRotSectionG_LiveMonitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION G - LIVE MONITOR")

    local grid = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local fields = {
        { key = "currentState", title = "Current State" },
        { key = "currentActivity", title = "Current Activity" },
        { key = "currentWorld", title = "Current World" },
        { key = "playerPos", title = "Player Position X/Y" },
        { key = "currentBlockCount", title = "Block Inventory" },
        { key = "currentSeedCount", title = "Seed Inventory" },
        { key = "readyPlants", title = "Ready Plants" },
        { key = "emptyPlantTiles", title = "Empty Plant Tiles" },
        { key = "worldObjects", title = "World Objects" },
        { key = "harvestedCount", title = "Total Harvest" },
        { key = "pnbCount", title = "Total PNB" },
        { key = "plantedCount", title = "Total Plant" },
        { key = "collectedCount", title = "Total Collected" },
        { key = "runtime", title = "Runtime" },
        { key = "lastError", title = "Last Error" },
    }

    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.rotMonitorLabels[f.key] = valLbl
    end
end

function GUI:_buildRotSectionH_ActivityLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION H - ACTIVITY LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Auto Rotasi Event & State Timeline",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        if self.rotationLogger then
            self.rotationLogger:clear()
        end
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.rotLogFrame = logFrame
    self._rotLogSeq = 0
end

-- ============================================================
-- AUTO PNB + CUSTOM GRID FARM + AUTO MAGNET SECTIONS (A-E)
-- ============================================================

local GRID_COLORS = {
    Selected = Color3.fromRGB(36, 198, 122),
    SelectedStroke = Color3.fromRGB(84, 240, 162),
    Unselected = Color3.fromRGB(40, 46, 58),
    UnselectedStroke = Color3.fromRGB(64, 74, 94),
    PlayerME = Color3.fromRGB(38, 132, 245),
    PlayerMEStroke = Color3.fromRGB(110, 186, 255),
    Active = Color3.fromRGB(255, 190, 56),
    ActiveStroke = Color3.fromRGB(255, 224, 130),
    InvalidStroke = Color3.fromRGB(255, 91, 112),
}

function GUI:_buildPnbSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - AUTO PNB CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "AUTO PNB: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.autoPNB and self.autoPNB.running
        local isPaused = self.autoPNB and self.autoPNB.paused
        masterLabel.Text = isOn and (isPaused and "AUTO PNB: PAUSED" or "AUTO PNB: ON") or "AUTO PNB: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and GRID_COLORS.Selected or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    if self.autoPNB then
        table.insert(self._unsubs, self.autoPNB:subscribeMonitor(syncMaster))
    end

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if not self.autoPNB then return end
        if self.autoPNB.running then
            self.autoPNB:stop("Stopped via ON/OFF toggle")
        else
            self.autoPNB:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START PNB", Color3.fromRGB(24, 152, 96), function()
        if self.autoPNB then self.autoPNB:start() end
    end)
    self:_createButton(btnGrid, "STOP PNB", Color3.fromRGB(168, 42, 52), function()
        if self.autoPNB then self.autoPNB:stop("Stopped via STOP PNB button") end
    end)
    self:_createButton(btnGrid, "RESET STATS", THEME.BgControl, function()
        if self.autoPNB then self.autoPNB:resetStats() end
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(148, 102, 24), function()
        if self.autoPNB then self.autoPNB:pause() end
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(38, 102, 186), function()
        if self.autoPNB then self.autoPNB:resume() end
    end)
    self:_createButton(btnGrid, "COLLECT NOW", Color3.fromRGB(24, 118, 146), function()
        if self.autoMagnet then
            task.spawn(function()
                self.autoMagnet:collect({ force = true, reason = "MANUAL" })
                self:refreshMonitor()
            end)
        end
    end)

    -- Compact top status indicator cards
    local indGrid = mk("Frame", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.19, 0, 0, 34),
        CellPadding = UDim2.fromOffset(4, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, indGrid)

    local indicators = {
        { key = "indSelected", title = "Selected" },
        { key = "indPut", title = "PUT Tiles" },
        { key = "indBreak", title = "BREAK Tiles" },
        { key = "indPos", title = "Char Pos" },
        { key = "indState", title = "Farm State" },
    }
    for idx, f in ipairs(indicators) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.2,
            BorderSizePixel = 0,
        }, indGrid)
        addCorner(cell, 6)
        mk("TextLabel", {
            Size = UDim2.new(1, -6, 0, 12),
            Position = UDim2.fromOffset(4, 3),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Center,
        }, cell)
        local v = mk("TextLabel", {
            Size = UDim2.new(1, -6, 0, 16),
            Position = UDim2.fromOffset(3, 15),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)
        self.pnbMonitorLabels[f.key] = v
    end

    local blockBanner = mk("TextLabel", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
        Text = "Block: -",
        TextColor3 = THEME.Warning,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, sec)
    addCorner(blockBanner, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, blockBanner)
    self.pnbMonitorLabels.activeBlockBanner = blockBanner

    syncMaster()
end

function GUI:_buildPnbSectionB_GridControlPanel(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - CUSTOM GRID FARM CONTROL PANEL")

    -- Sub-tabs: PUT GRID | BREAK GRID | FARM SETTINGS
    local subBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = THEME.BgBase,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, sec)
    addCorner(subBar, 7)
    addStroke(subBar, THEME.Border, 1, 0.72)

    local subTabButtons = {}
    local subDefs = {
        { id = "PUT", label = "PUT GRID" },
        { id = "BREAK", label = "BREAK GRID" },
        { id = "SETTINGS", label = "FARM SETTINGS" },
    }
    for idx, def in ipairs(subDefs) do
        local b = mk("TextButton", {
            Size = UDim2.new(1 / 3, -4, 1, -6),
            Position = UDim2.new((idx - 1) / 3, 3, 0, 3),
            BackgroundColor3 = (def.id == "PUT") and GRID_COLORS.Selected or THEME.BgControl,
            Text = def.label,
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = false,
        }, subBar)
        addCorner(b, 5)
        subTabButtons[def.id] = b
    end

    -- Container for PUT GRID / BREAK GRID interactive editor
    local gridEditor = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = true,
    }, sec)
    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, gridEditor)

    -- Mode Header + Size Selector Row
    local sizeRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
    }, gridEditor)

    local quickSizes = { 3, 5, 7, 9 }
    local sizeBtns = {}
    for i, sz in ipairs(quickSizes) do
        local sb = mk("TextButton", {
            Size = UDim2.fromOffset(40, 24),
            Position = UDim2.fromOffset((i - 1) * 44, 1),
            BackgroundColor3 = THEME.BgControl,
            Text = string.format("%dx%d", sz, sz),
            TextColor3 = THEME.TextSub,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = true,
        }, sizeRow)
        addCorner(sb, 5)
        addStroke(sb, THEME.Border, 1, 0.65)
        sizeBtns[sz] = sb
    end

    mk("TextLabel", {
        Size = UDim2.fromOffset(18, 24),
        Position = UDim2.fromOffset(186, 1),
        BackgroundTransparency = 1,
        Text = "W:",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, sizeRow)

    local customWBox = mk("TextBox", {
        Size = UDim2.fromOffset(36, 22),
        Position = UDim2.fromOffset(206, 2),
        BackgroundColor3 = THEME.BgBase,
        Text = "5",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        ClearTextOnFocus = false,
    }, sizeRow)
    addCorner(customWBox, 5)
    addStroke(customWBox, THEME.Border, 1, 0.65)

    mk("TextLabel", {
        Size = UDim2.fromOffset(18, 24),
        Position = UDim2.fromOffset(248, 1),
        BackgroundTransparency = 1,
        Text = "H:",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, sizeRow)

    local customHBox = mk("TextBox", {
        Size = UDim2.fromOffset(36, 22),
        Position = UDim2.fromOffset(268, 2),
        BackgroundColor3 = THEME.BgBase,
        Text = "5",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        ClearTextOnFocus = false,
    }, sizeRow)
    addCorner(customHBox, 5)
    addStroke(customHBox, THEME.Border, 1, 0.65)

    local applySizeBtn = self:_createButton(sizeRow, "SET SIZE", THEME.AccentDim, function()
        if not self.gridConfig then return end
        local nw = math.clamp(math.floor(tonumber(customWBox.Text) or 5), 1, 11)
        local nh = math.clamp(math.floor(tonumber(customHBox.Text) or 5), 1, 11)
        self.gridConfig:setDimensions(nw, nh)
        if type(self._refreshPnbGridUI) == "function" then
            self._refreshPnbGridUI()
        end
    end)
    applySizeBtn.Size = UDim2.fromOffset(66, 22)
    applySizeBtn.Position = UDim2.fromOffset(310, 2)

    local modeTag = mk("TextLabel", {
        Size = UDim2.new(1, -384, 1, 0),
        Position = UDim2.fromOffset(382, 0),
        BackgroundTransparency = 1,
        Text = "MODE: PUT",
        TextColor3 = GRID_COLORS.Selected,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, sizeRow)

    -- Interactive Grid Canvas Container
    local gridOuter = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 286),
        BackgroundColor3 = Color3.fromRGB(9, 13, 24),
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
    }, gridEditor)
    addCorner(gridOuter, 10)
    addStroke(gridOuter, THEME.Border, 1, 0.65)

    local gridHolder = mk("Frame", {
        Name = "InteractiveGridHolder",
        Size = UDim2.fromOffset(270, 270),
        Position = UDim2.new(0.5, -135, 0.5, -135),
        BackgroundTransparency = 1,
    }, gridOuter)

    -- Color Legend Row
    local legend = mk("TextLabel", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Text = "🟩 Selected   ⬛ Unselected   🟦 ME (Player)   🟨 Active Tile   🟥 Out of Reach",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, gridEditor)
    legend.RichText = false

    -- Control Buttons Row: SELECT ALL | CLEAR | SAVE | RESET | PREVIEW
    local actionRow = mk("Frame", {
        LayoutOrder = 4,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
    }, gridEditor)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.192, 0, 0, 26),
        CellPadding = UDim2.fromOffset(4, 0),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, actionRow)

    self:_createButton(actionRow, "SELECT ALL", Color3.fromRGB(28, 120, 82), function()
        if self.gridConfig and self._pnbGridSubTab ~= "SETTINGS" then
            self.gridConfig:selectAll(self._pnbGridSubTab)
            self._refreshPnbGridUI()
        end
    end)
    self:_createButton(actionRow, "CLEAR", Color3.fromRGB(96, 48, 56), function()
        if self.gridConfig and self._pnbGridSubTab ~= "SETTINGS" then
            self.gridConfig:clearGrid(self._pnbGridSubTab)
            self._refreshPnbGridUI()
        end
    end)
    self:_createButton(actionRow, "SAVE", Color3.fromRGB(36, 94, 152), function()
        if self.config then
            local ok, msg = self.config:save()
            if self.pnbLogger then
                self.pnbLogger:log(ok and "CONFIG" or "ERROR", "Grid config save: " .. tostring(msg))
            end
        end
        self._refreshPnbGridUI()
    end)
    self:_createButton(actionRow, "RESET", THEME.BgControl, function()
        if self.gridConfig then
            self.gridConfig:resetDefaultGrid(self._pnbGridSubTab ~= "SETTINGS" and self._pnbGridSubTab or "ALL")
            self._refreshPnbGridUI()
        end
    end)
    local previewBtn = self:_createButton(actionRow, "PREVIEW", Color3.fromRGB(118, 86, 26), function()
        self._pnbPreviewActive = not self._pnbPreviewActive
        self._refreshPnbGridUI()
    end)

    -- Preset Management Row
    local presetRow = mk("Frame", {
        LayoutOrder = 5,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, gridEditor)
    addCorner(presetRow, 6)

    local presetIdx = 1
    local presetCycleBtn = mk("TextButton", {
        Size = UDim2.fromOffset(144, 20),
        Position = UDim2.fromOffset(4, 3),
        BackgroundColor3 = THEME.BgBase,
        Text = "Preset: 5x1 Above",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, presetRow)
    addCorner(presetCycleBtn, 4)
    addStroke(presetCycleBtn, THEME.Border, 1, 0.7)

    local presetNameBox = mk("TextBox", {
        Size = UDim2.fromOffset(118, 20),
        Position = UDim2.fromOffset(152, 3),
        BackgroundColor3 = THEME.BgBase,
        Text = "",
        PlaceholderText = "New preset name",
        PlaceholderColor3 = THEME.TextMuted,
        TextColor3 = THEME.Text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        ClearTextOnFocus = false,
    }, presetRow)
    addCorner(presetNameBox, 4)
    addStroke(presetNameBox, THEME.Border, 1, 0.7)

    local loadPresetBtn = self:_createButton(presetRow, "LOAD", THEME.AccentDim, function()
        if not self.gridConfig then return end
        local names = self.gridConfig:getPresetNames()
        local chosen = names[presetIdx] or names[1]
        if chosen then
            local ok, msg = self.gridConfig:loadPreset(chosen)
            if self.pnbLogger then self.pnbLogger:log(ok and "CONFIG" or "WARN", msg) end
            self._refreshPnbGridUI()
        end
    end)
    loadPresetBtn.Size = UDim2.fromOffset(50, 20)
    loadPresetBtn.Position = UDim2.fromOffset(274, 3)

    local savePresetBtn = self:_createButton(presetRow, "SAVE AS", Color3.fromRGB(28, 114, 78), function()
        if not self.gridConfig then return end
        local ok, msg = self.gridConfig:savePreset(presetNameBox.Text)
        if self.pnbLogger then self.pnbLogger:log(ok and "CONFIG" or "WARN", msg) end
        if ok then
            presetNameBox.Text = ""
        end
        self._refreshPnbGridUI()
    end)
    savePresetBtn.Size = UDim2.fromOffset(58, 20)
    savePresetBtn.Position = UDim2.fromOffset(328, 3)

    local delPresetBtn = self:_createButton(presetRow, "DEL", Color3.fromRGB(122, 38, 46), function()
        if not self.gridConfig then return end
        local names = self.gridConfig:getPresetNames()
        local chosen = names[presetIdx]
        if chosen then
            local ok, msg = self.gridConfig:deletePreset(chosen)
            if self.pnbLogger then self.pnbLogger:log(ok and "CONFIG" or "WARN", msg) end
            presetIdx = 1
            self._refreshPnbGridUI()
        end
    end)
    delPresetBtn.Size = UDim2.fromOffset(40, 20)
    delPresetBtn.Position = UDim2.fromOffset(390, 3)

    self:_trackConn(presetCycleBtn.MouseButton1Click:Connect(function()
        if not self.gridConfig then return end
        local names = self.gridConfig:getPresetNames()
        if #names == 0 then return end
        presetIdx = (presetIdx % #names) + 1
        presetCycleBtn.Text = "Preset: " .. names[presetIdx]
    end))

    -- Preview Summary Box
    local previewBox = mk("TextLabel", {
        LayoutOrder = 6,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        Text = "Preview: click tiles to configure PUT / BREAK positions relative to ME.",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, gridEditor)
    addCorner(previewBox, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, previewBox)

    -- Sub-tab 3: FARM SETTINGS Container
    local settingsPanel = mk("Frame", {
        LayoutOrder = 3,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = false,
    }, sec)
    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 5),
    }, settingsPanel)

    local itemPreview = mk("TextLabel", {
        LayoutOrder = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        Text = "Block / Seed Info: -",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, settingsPanel)
    addCorner(itemPreview, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, itemPreview)

    local function syncPnbItemPreview()
        local bId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
        local sId = math.floor(tonumber(self.config:get("rotationSeedID")) or 0)
        if self.gridConfig then
            bId, sId = self.gridConfig:resolveBlockAndSeed()
        end
        local bName = (bId > 0) and self.adapter:getItemName(bId) or "None"
        local sName = (sId > 0) and self.adapter:getItemName(sId) or "None"
        itemPreview.Text = string.format("Synced w/ Rotation  |  Block: %s (#%d)  |  Seed: %s (#%d)", bName, bId, sName, sId)
    end
    table.insert(self.refreshCallbacks, syncPnbItemPreview)

    self:_createToggle(settingsPanel, 1, "Use Custom Grid (PUT / BREAK Separate)", "pnbUseCustomGrid")
    self:_createToggle(settingsPanel, 2, "Auto Repeat Cycles", "pnbAutoRepeat")
    self:_createNumberInput(settingsPanel, 3, "Block ID (Synced w/ Rotation)", "rotationBlockID", true, function(val)
        if self.config:get("rotationAutoSeedID") == true then
            local inferred = self.adapter:inferSeedId(val) or (math.floor(val) + 1)
            self.config:set("rotationSeedID", inferred)
        end
        syncPnbItemPreview()
    end)
    self:_createNumberInput(settingsPanel, 4, "Seed ID (Synced w/ Rotation)", "rotationSeedID", true, syncPnbItemPreview)
    self:_createToggle(settingsPanel, 5, "Auto Seed ID (Block ID + 1)", "rotationAutoSeedID", function(isAuto)
        if isAuto then
            local bId = math.floor(tonumber(self.config:get("rotationBlockID")) or 0)
            if bId > 0 then
                self.config:set("rotationSeedID", self.adapter:inferSeedId(bId) or (bId + 1))
            end
        end
        syncPnbItemPreview()
    end)
    self:_createNumberInput(settingsPanel, 6, "PNB Place Delay (ms, 30-5000)", "pnbPlaceDelayMs", true)
    self:_createNumberInput(settingsPanel, 7, "PNB Break Delay (ms, 20-5000)", "pnbBreakDelayMs", true)
    self:_createNumberInput(settingsPanel, 8, "PNB Width (1-11)", "pnbWidth", true)
    self:_createNumberInput(settingsPanel, 9, "PNB Height (1-11)", "pnbHeight", true)
    self:_createDropdown(settingsPanel, 10, "PNB Direction", function()
        return {
            { value = "UP", label = "UP (Above ME)" },
            { value = "DOWN", label = "DOWN (Below ME)" },
            { value = "LEFT", label = "LEFT (Left of ME)" },
            { value = "RIGHT", label = "RIGHT (Right of ME)" },
            { value = "CUSTOM", label = "CUSTOM (Grid Selection)" },
        }
    end, "pnbDirection")
    self:_createToggle(settingsPanel, 11, "Use Fixed Start Position", "pnbUseStartPos")
    self:_createNumberInput(settingsPanel, 12, "Start Position X (0-500)", "pnbStartX", true)
    self:_createNumberInput(settingsPanel, 13, "Start Position Y (0-500)", "pnbStartY", true)
    self:_createToggle(settingsPanel, 14, "Auto Collect After Break", "pnbCollectAfterBreak")
    self:_createToggle(settingsPanel, 15, "Auto Collect After PNB", "pnbCollectAfterPNB")
    self:_createNumberInput(settingsPanel, 16, "Max Hits Per Tile (1-50)", "pnbMaxHitsPerTile", true)

    -- Auto Drop Seed & Auto Take Block (hanya di FARM SETTINGS)
    self:_buildPnbBankControls(settingsPanel, 20)
    self:_buildPnbTakeControls(settingsPanel, 40)

    -- Grid builder & state updater
    local function rebuildGridCells(w, h)
        for _, child in ipairs(gridHolder:GetChildren()) do
            child:Destroy()
        end
        table.clear(self._pnbGridCells)

        local cx = math.floor(w / 2)
        local cy = math.floor(h / 2)
        local maxDim = math.max(w, h)
        local gap = (maxDim >= 9) and 3 or 5
        local avail = 266
        local cellSize = math.floor((avail - gap * (maxDim - 1)) / maxDim)
        cellSize = math.clamp(cellSize, 18, 62)

        local totalW = w * cellSize + (w - 1) * gap
        local totalH = h * cellSize + (h - 1) * gap
        gridHolder.Size = UDim2.fromOffset(totalW, totalH)
        gridHolder.Position = UDim2.new(0.5, -math.floor(totalW / 2), 0.5, -math.floor(totalH / 2))

        for row = 0, h - 1 do
            for col = 0, w - 1 do
                local dx = col - cx
                local dy = row - cy
                local isMe = (dx == 0 and dy == 0)
                local key = string.format("%d,%d", dx, dy)

                local btn = mk("TextButton", {
                    Name = "Tile_" .. key,
                    Size = UDim2.fromOffset(cellSize, cellSize),
                    Position = UDim2.fromOffset(col * (cellSize + gap), row * (cellSize + gap)),
                    BackgroundColor3 = isMe and GRID_COLORS.PlayerME or GRID_COLORS.Unselected,
                    Text = isMe and "ME" or ((cellSize >= 28) and string.format("%d,%d", dx, dy) or ""),
                    TextColor3 = isMe and Color3.fromRGB(255, 255, 255) or THEME.TextSub,
                    Font = isMe and Enum.Font.GothamBlack or Enum.Font.GothamSemibold,
                    TextSize = isMe and math.clamp(math.floor(cellSize * 0.34), 8, 14) or math.clamp(math.floor(cellSize * 0.22), 7, 10),
                    AutoButtonColor = not isMe,
                }, gridHolder)
                addCorner(btn, math.clamp(math.floor(cellSize * 0.16), 4, 8))
                local stroke = addStroke(btn, isMe and GRID_COLORS.PlayerMEStroke or GRID_COLORS.UnselectedStroke, isMe and 1.6 or 1.0, 0.35)

                if not isMe then
                    self:_trackConn(btn.MouseButton1Click:Connect(function()
                        if not self.gridConfig or self._pnbGridSubTab == "SETTINGS" then
                            return
                        end
                        self.gridConfig:toggleTile(self._pnbGridSubTab, dx, dy)
                        if type(self._refreshPnbGridUI) == "function" then
                            self._refreshPnbGridUI()
                        end
                    end))
                end

                self._pnbGridCells[key] = {
                    btn = btn,
                    stroke = stroke,
                    dx = dx,
                    dy = dy,
                    isMe = isMe,
                }
            end
        end
        self._pnbBuiltDims = string.format("%dx%d", w, h)
    end

    local function updateGridVisuals()
        if not self.gridConfig then return end
        local w, h = self.gridConfig:getDimensions()
        local dimKey = string.format("%dx%d", w, h)
        if self._pnbBuiltDims ~= dimKey then
            rebuildGridCells(w, h)
        end

        if not customWBox:IsFocused() then customWBox.Text = tostring(w) end
        if not customHBox:IsFocused() then customHBox.Text = tostring(h) end
        for sz, sb in pairs(sizeBtns) do
            local activeSz = (w == sz and h == sz)
            sb.BackgroundColor3 = activeSz and THEME.AccentDim or THEME.BgControl
            sb.TextColor3 = activeSz and THEME.Text or THEME.TextSub
        end

        local names = self.gridConfig:getPresetNames()
        if #names > 0 then
            if presetIdx > #names then presetIdx = 1 end
            presetCycleBtn.Text = "Preset: " .. tostring(names[presetIdx])
        end

        local isSettings = (self._pnbGridSubTab == "SETTINGS")
        gridEditor.Visible = not isSettings
        settingsPanel.Visible = isSettings

        for id, b in pairs(subTabButtons) do
            local active = (id == self._pnbGridSubTab)
            if active then
                b.BackgroundColor3 = (id == "BREAK") and Color3.fromRGB(206, 134, 38)
                    or (id == "PUT" and GRID_COLORS.Selected or THEME.AccentDim)
                b.TextColor3 = THEME.Text
            else
                b.BackgroundColor3 = THEME.BgControl
                b.TextColor3 = THEME.TextSub
            end
        end

        if isSettings then
            return
        end

        local mode = (self._pnbGridSubTab == "BREAK") and "BREAK" or "PUT"
        modeTag.Text = "MODE: " .. mode
        modeTag.TextColor3 = (mode == "BREAK") and THEME.Warning or GRID_COLORS.Selected
        previewBtn.BackgroundColor3 = self._pnbPreviewActive and THEME.AccentDim or Color3.fromRGB(118, 86, 26)

        local activeTile = self.autoPNB and self.autoPNB:getActiveTile() or nil
        local activeKey = activeTile and string.format("%d,%d", activeTile.dx, activeTile.dy) or nil

        local invalidMap = {}
        local previewEntries, validCount, invalidCount = {}, 0, 0
        if self.autoPNB then
            previewEntries, validCount, invalidCount = self.autoPNB:previewTiles(mode)
            for _, pe in ipairs(previewEntries) do
                if not pe.valid then
                    invalidMap[pe.key] = pe.reason or "Invalid"
                end
            end
        end

        local selMap = self.gridConfig:getGridMap(mode)
        for key, cell in pairs(self._pnbGridCells) do
            if cell.isMe then
                cell.btn.BackgroundColor3 = GRID_COLORS.PlayerME
                cell.stroke.Color = GRID_COLORS.PlayerMEStroke
                cell.stroke.Thickness = 1.6
            elseif activeKey == key then
                cell.btn.BackgroundColor3 = GRID_COLORS.Active
                cell.stroke.Color = GRID_COLORS.ActiveStroke
                cell.stroke.Thickness = 1.8
                cell.btn.TextColor3 = Color3.fromRGB(15, 20, 28)
            elseif selMap[key] == true then
                cell.btn.BackgroundColor3 = GRID_COLORS.Selected
                cell.btn.TextColor3 = Color3.fromRGB(10, 24, 16)
                if invalidMap[key] and (self._pnbPreviewActive or true) then
                    cell.stroke.Color = GRID_COLORS.InvalidStroke
                    cell.stroke.Thickness = 1.6
                else
                    cell.stroke.Color = GRID_COLORS.SelectedStroke
                    cell.stroke.Thickness = 1.2
                end
            else
                cell.btn.BackgroundColor3 = GRID_COLORS.Unselected
                cell.btn.TextColor3 = THEME.TextSub
                cell.stroke.Color = GRID_COLORS.UnselectedStroke
                cell.stroke.Thickness = 1.0
            end
        end

        -- Build readable preview summary
        local fx, fy = self.adapter:getFeetTile()
        local posStr = (fx and fy) and string.format("ME=(%d,%d)", fx, fy) or "ME=(?,?)"
        if #previewEntries == 0 then
            previewBox.Text = string.format("[%s] %s | 0 tiles selected. Click dark gray tiles to select.", mode, posStr)
            previewBox.TextColor3 = THEME.TextMuted
        elseif self._pnbPreviewActive then
            local parts = {}
            for i = 1, math.min(#previewEntries, 12) do
                local pe = previewEntries[i]
                local flag = pe.valid and "OK" or "!"
                local wStr = (pe.wx and pe.wy) and string.format("(%d,%d)", pe.wx, pe.wy) or "(?,?)"
                table.insert(parts, string.format("%s%s[%s]", wStr, flag, pe.key))
            end
            if #previewEntries > 12 then
                table.insert(parts, string.format("...+%d more", #previewEntries - 12))
            end
            previewBox.Text = string.format("[%s PREVIEW] %s | Valid %d/%d | %s",
                mode, posStr, validCount, #previewEntries, table.concat(parts, " "))
            previewBox.TextColor3 = (invalidCount > 0) and THEME.Warning or THEME.Success
        else
            previewBox.Text = string.format("[%s] %s | Selected: %d | Valid in reach: %d | Invalid/Out: %d  (Click PREVIEW for coords)",
                mode, posStr, #previewEntries, validCount, invalidCount)
            previewBox.TextColor3 = (invalidCount > 0) and THEME.Warning or THEME.TextSub
        end
    end

    self._refreshPnbGridUI = updateGridVisuals
    table.insert(self.refreshCallbacks, updateGridVisuals)

    for id, b in pairs(subTabButtons) do
        self:_trackConn(b.MouseButton1Click:Connect(function()
            self._pnbGridSubTab = id
            updateGridVisuals()
        end))
    end
    for sz, sb in pairs(sizeBtns) do
        self:_trackConn(sb.MouseButton1Click:Connect(function()
            if not self.gridConfig then return end
            self.gridConfig:setDimensions(sz, sz)
            updateGridVisuals()
        end))
    end

    syncPnbItemPreview()
    updateGridVisuals()
end

function GUI:_buildPnbSectionC_MagnetSettings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - AUTO MAGNET COLLECT SETTINGS")

    local note = mk("TextLabel", {
        LayoutOrder = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        Text = "Real API: world.takeDrop(uid, want) • Server-validated range • Zero Walk / Zero Pathfind / No Fake Magnet",
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)
    addCorner(note, 6)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, note)

    self:_createToggle(sec, 1, "Enable Auto Magnet", "magnetEnabled")
    self:_createToggle(sec, 2, "Auto Collect Seed", "magnetCollectSeed")
    self:_createToggle(sec, 3, "Auto Collect Block", "magnetCollectBlock")
    self:_createToggle(sec, 4, "Auto Collect Gems (ID 112)", "magnetCollectGems")
    self:_createToggle(sec, 5, "Collect After Break", "magnetCollectAfterBreak")
    self:_createToggle(sec, 6, "Collect After PNB", "magnetCollectAfterPNB")
    self:_createNumberInput(sec, 7, "Collect Delay (ms, 0-2000)", "magnetCollectDelayMs", true)
    self:_createNumberInput(sec, 8, "Collect Radius (tiles, 1-100)", "magnetCollectRadius", false)
    self:_createNumberInput(sec, 9, "Scan Delay (ms, 20-2000)", "magnetScanDelayMs", true)
    self:_createNumberInput(sec, 10, "Maximum Collect Retry (0-10)", "magnetMaxRetries", true)
    self:_createToggle(sec, 11, "Auto Retry Failed Pickup", "magnetAutoRetry")
    self:_createToggle(sec, 12, "Continuous Magnet (Background, Cepat)", "magnetContinuous")
    self:_createToggle(sec, 13, "Parallel Pickup", "magnetParallel")
    self:_createNumberInput(sec, 14, "Parallel Batch (1-30)", "magnetParallelBatch", true)
    self:_createToggle(sec, 15, "Probe Early Pickup (tes tanpa delay)", "magnetProbeEarly")
end

function GUI:_createSubHeader(parent, order, title, noteText)
    local box = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, parent)
    addCorner(box, 6)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, box)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, box)
    mk("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = THEME.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, box)
    if noteText and noteText ~= "" then
        mk("TextLabel", {
            LayoutOrder = 2,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Text = noteText,
            TextColor3 = THEME.TextSub,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, box)
    end
    return box
end

function GUI:_createStatusCells(parent, order, fields, labelStore)
    local grid = mk("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, parent)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)
    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)
        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)
        labelStore[f.key] = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)
    end
end

-- Dipanggil dari FARM SETTINGS. `base` = LayoutOrder awal di parent.
function GUI:_buildPnbBankControls(parent, base)
    self:_createSubHeader(parent, base, "AUTO DROP SEED (BANK)",
  
        "Saat seed mencapai batas: jalan ke koordinat bank, drop seed, lalu kembali ke posisi farm. Letakkan bank minimal 4 tile dari farm agar Auto Magnet tidak mengambilnya lagi.")

    self:_createToggle(parent, base + 1, "Enable Auto Drop Seed", "bankEnabled")
    self:_createNumberInput(parent, base + 2, "Batas Seed (drop saat >=)", "bankSeedThreshold", true)
    self:_createNumberInput(parent, base + 3, "Koordinat Bank X (0-500)", "bankX", true)
    self:_createNumberInput(parent, base + 4, "Koordinat Bank Y (0-500)", "bankY", true)
    self:_createNumberInput(parent, base + 5, "Sisakan Seed di Inventory", "bankKeepSeed", true)
    self:_createNumberInput(parent, base + 6, "Maks Seed per Drop", "bankStackSize", true)
    self:_createNumberInput(parent, base + 7, "Delay Antar Drop (ms)", "bankDropDelayMs", true)
    self:_createTextInput(parent, base + 8, "Remote Drop (opsional)", "bankDropRemote", "kosongkan jika tidak tahu")

    local btnGrid = mk("Frame", {
        LayoutOrder = base + 9,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, parent)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "SET POSISI BANK", THEME.AccentDim, function()
        local fx, fy = self.adapter:getFeetTile()
        if fx and fy then
            self.config:set("bankX", fx)
            self.config:set("bankY", fy)
            if self.pnbLogger then
                self.pnbLogger:log("CONFIG", string.format("Bank diset ke posisi karakter (%d,%d)", fx, fy))
            end
        end
    end)
    self:_createButton(btnGrid, "BANK NOW", Color3.fromRGB(28, 120, 82), function()
        if self.autoPNB then
            local ok, msg = self.autoPNB:bankNow()
            if not ok and self.pnbLogger then self.pnbLogger:log("WARN", tostring(msg)) end
        end
    end)
    self:_createButton(btnGrid, "SCAN DROP API", Color3.fromRGB(118, 86, 26), function()
        local list = self.adapter:diagnoseDropApi()
        if not self.pnbLogger then return end
        if #list == 0 then
            self.pnbLogger:log("WARN", "Scan drop API: tidak ada fungsi bernama 'drop' ditemukan")
        else
            self.pnbLogger:log("INFO", "Scan drop API: " .. #list .. " kandidat")
            for _, name in ipairs(list) do
                self.pnbLogger:log("INFO", "  " .. name)
            end
        end
    end)

    self:_createStatusCells(parent, base + 10, {
        { key = "bankStatus", title = "Status Bank" },
        { key = "bankSeed", title = "Seed / Batas" },
        { key = "bankTotal", title = "Total Dibank" },
    }, self.pnbMonitorLabels)
end

function GUI:_buildPnbTakeControls(parent, base)
    self:_createSubHeader(parent, base, "AUTO TAKE BLOCK",
        "Saat block habis: jalan ke koordinat block, ambil semua block Block ID di sekitarnya, lalu kembali ke posisi PNB dan lanjut. Berdiri dekat tumpukan block lalu tekan SET POSISI AMBIL.")

    self:_createToggle(parent, base + 1, "Enable Auto Take Block", "takeEnabled")
    self:_createNumberInput(parent, base + 2, "Koordinat Ambil X (0-500)", "takeX", true)
    self:_createNumberInput(parent, base + 3, "Koordinat Ambil Y (0-500)", "takeY", true)
    self:_createNumberInput(parent, base + 4, "Ambil saat Block <=", "takeMinBlocks", true)
    self:_createNumberInput(parent, base + 5, "Radius Cari Block (tile, 1-30)", "takeRadius", false)
    self:_createNumberInput(parent, base + 6, "Maks Tunggu Block (detik)", "takeWaitSec", false)

    local btnGrid = mk("Frame", {
        LayoutOrder = base + 7,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, parent)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "SET POSISI AMBIL", THEME.AccentDim, function()
        local fx, fy = self.adapter:getFeetTile()
        if fx and fy then
            self.config:set("takeX", fx)
            self.config:set("takeY", fy)
            if self.pnbLogger then
                self.pnbLogger:log("CONFIG", string.format("Posisi ambil block diset ke (%d,%d)", fx, fy))
            end
        end
    end)
    self:_createButton(btnGrid, "TAKE NOW", Color3.fromRGB(28, 120, 82), function()
        if self.autoPNB then
            local ok, msg = self.autoPNB:takeNow()
            if not ok and self.pnbLogger then self.pnbLogger:log("WARN", tostring(msg)) end
        end
    end)

    self:_createStatusCells(parent, base + 8, {
        { key = "takeStatus", title = "Status Ambil" },
        { key = "takeBlock", title = "Block / Min" },
        { key = "takeTotal", title = "Total Diambil" },
    }, self.pnbMonitorLabels)
end

function GUI:_buildPnbSectionD_LiveMonitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - AUTO PNB & MAGNET LIVE MONITOR")

    local grid = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.49, 0, 0, 34),
        CellPadding = UDim2.fromOffset(6, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local fields = {
        { key = "pnbStatus", title = "Auto PNB Status" },
        { key = "autoMagnetStatus", title = "Auto Magnet Status" },
        { key = "putStatus", title = "PUT Status" },
        { key = "breakStatus", title = "BREAK Status" },
        { key = "gridSelectionStatus", title = "Grid Selection Status" },
        { key = "currentGridPos", title = "Current Grid Position" },
        { key = "totalPlaced", title = "Total Block Placed" },
        { key = "totalBroken", title = "Total Block Broken" },
        { key = "collectedSeeds", title = "Total Seed Collected" },
        { key = "collectedBlocks", title = "Total Block Collected" },
        { key = "collectedGems", title = "Total Gems Collected" },
        { key = "totalItemsCollected", title = "Total Items Collected" },
        { key = "pickupSuccess", title = "Total Successful Pickup" },
        { key = "pickupFailed", title = "Total Failed Pickup" },
        { key = "pickupOutOfRange", title = "Out Of Range Drops" },
        { key = "currentInventory", title = "Current Inventory" },
        { key = "activity", title = "Current Farming Activity" },
        { key = "runtime", title = "Runtime" },
        { key = "lastError", title = "Last Error" },
    }

    for idx, f in ipairs(fields) do
        local cell = mk("Frame", {
            LayoutOrder = idx,
            BackgroundColor3 = THEME.BgControl,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
        }, grid)
        addCorner(cell, 6)

        mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 14),
            Position = UDim2.fromOffset(6, 2),
            BackgroundTransparency = 1,
            Text = f.title,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, cell)

        local valLbl = mk("TextLabel", {
            Size = UDim2.new(1, -10, 0, 16),
            Position = UDim2.fromOffset(6, 16),
            BackgroundTransparency = 1,
            Text = "-",
            TextColor3 = THEME.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, cell)

        self.pnbMonitorLabels[f.key] = valLbl
    end
end

function GUI:_buildPnbSectionE_ActivityLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION E - PNB & MAGNET ACTIVITY LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Auto PNB, Grid & Magnet Collect Log",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        if self.pnbLogger then
            self.pnbLogger:clear()
        end
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.pnbLogFrame = logFrame
    self._pnbLogSeq = 0
end

-- ============================================================
-- LOG ROW HELPERS & MONITOR REFRESH
-- ============================================================

function GUI:_clearLogUI()
    for _, row in ipairs(self.logRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.logRows)
end

-- ============================================================
-- AUTO DIRTFARM SECTIONS (A-D)
-- ============================================================

function GUI:_buildDirtSectionA_MainControl(parent, order)
    local sec = self:_createSection(parent, order, "SECTION A - AUTO DIRTFARM CONTROL")

    local masterRow = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.2,
    }, sec)
    addCorner(masterRow, 6)

    local masterLabel = mk("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "AUTO DIRTFARM: OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, masterRow)

    local masterBtn = mk("TextButton", {
        Size = UDim2.fromOffset(64, 22),
        Position = UDim2.new(1, -72, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(52, 60, 76),
        Text = "OFF",
        TextColor3 = THEME.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, masterRow)
    addCorner(masterBtn, 6)

    local function syncMaster()
        local isOn = self.autoDirt and self.autoDirt.running
        local isPaused = self.autoDirt and self.autoDirt.paused
        masterLabel.Text = isOn and (isPaused and "AUTO DIRTFARM: PAUSED" or "AUTO DIRTFARM: ON") or "AUTO DIRTFARM: OFF"
        masterBtn.Text = isOn and "ON" or "OFF"
        masterBtn.BackgroundColor3 = isOn and GRID_COLORS.Selected or Color3.fromRGB(52, 60, 76)
    end
    table.insert(self.refreshCallbacks, syncMaster)
    if self.autoDirt then
        table.insert(self._unsubs, self.autoDirt:subscribeMonitor(syncMaster))
    end

    self:_trackConn(masterBtn.MouseButton1Click:Connect(function()
        if not self.autoDirt then return end
        if self.autoDirt.running then
            self.autoDirt:stop("Stopped via ON/OFF toggle")
        else
            self.autoDirt:start()
        end
        syncMaster()
    end))

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "START DIRT", Color3.fromRGB(24, 152, 96), function()
        if self.autoDirt then self.autoDirt:start() end
    end)
    self:_createButton(btnGrid, "STOP DIRT", Color3.fromRGB(168, 42, 52), function()
        if self.autoDirt then self.autoDirt:stop("Stopped via STOP DIRT button") end
    end)
    self:_createButton(btnGrid, "RESET STATS", THEME.BgControl, function()
        if self.autoDirt then self.autoDirt:resetStats() end
    end)
    self:_createButton(btnGrid, "PAUSE", Color3.fromRGB(148, 102, 24), function()
        if self.autoDirt then self.autoDirt:pause() end
    end)
    self:_createButton(btnGrid, "RESUME", Color3.fromRGB(38, 102, 186), function()
        if self.autoDirt then self.autoDirt:resume() end
    end)
    self:_createButton(btnGrid, "COLLECT NOW", Color3.fromRGB(24, 118, 146), function()
        if self.autoMagnet then
            task.spawn(function()
                self.autoMagnet:collect({ force = true, reason = "MANUAL" })
                self:refreshMonitor()
            end)
        end
    end)
end

function GUI:_buildDirtSectionB_Settings(parent, order)
    local sec = self:_createSection(parent, order, "SECTION B - AREA & PENGATURAN DIRT FARM")

    mk("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = "Berdiri di atas block pertama (kiri) pada baris tanah paling atas, lalu tekan SET POSISI. "
            .. "Pindah ke sisi kanan area lalu tekan SET X AKHIR (atau isi X Akhir = 0 untuk sampai ujung world). "
            .. "Auto Magnet memakai setelan di tab Auto PNB.",
        TextColor3 = THEME.TextMuted,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sec)

    local btnGrid = mk("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, sec)
    mk("UIGridLayout", {
        CellSize = UDim2.new(0.32, 0, 0, 28),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, btnGrid)

    self:_createButton(btnGrid, "SET POSISI", THEME.AccentDim, function()
        local fx, fy = self.adapter:getFeetTile()
        if fx and fy then
            self.config:set("dirtX0", fx)
            self.config:set("dirtTopY", fy + 1)
            if self.dirtLogger then
                self.dirtLogger:log("CONFIG", string.format(
                    "Posisi awal diset: X awal=%d, Y baris atas=%d", fx, fy + 1))
            end
        elseif self.dirtLogger then
            self.dirtLogger:log("WARN", "Posisi karakter belum tersedia")
        end
    end)
    self:_createButton(btnGrid, "SET X AKHIR", THEME.AccentDim, function()
        local fx = self.adapter:getFeetTile()
        if fx then
            self.config:set("dirtX1", fx)
            if self.dirtLogger then
                self.dirtLogger:log("CONFIG", string.format("X akhir diset: %d", fx))
            end
        elseif self.dirtLogger then
            self.dirtLogger:log("WARN", "Posisi karakter belum tersedia")
        end
    end)
    self:_createButton(btnGrid, "X AKHIR = UJUNG", THEME.BgControl, function()
        self.config:set("dirtX1", 0)
        if self.dirtLogger then
            self.dirtLogger:log("CONFIG", "X akhir diset ke ujung world")
        end
    end)

    self:_createToggle(sec, 2, "Posisi Otomatis", "dirtAuto")
    self:_createNumberInput(sec, 3, "X Awal", "dirtX0", true)
    self:_createNumberInput(sec, 4, "X Akhir (0 = ujung world)", "dirtX1", true)
    self:_createNumberInput(sec, 5, "Y Baris Atas (tanah)", "dirtTopY", true)
    self:_createNumberInput(sec, 6, "Jumlah Lantai", "dirtFloors", true)
    self:_createNumberInput(sec, 7, "Block ID Dirt (0 = otomatis)", "dirtBlockId", true)
    self:_createNumberInput(sec, 8, "Delay Pukul (ms)", "dirtHitDelayMs", true)
    self:_createToggle(sec, 9, "Pecahkan Background", "dirtDigBg")
    self:_createToggle(sec, 10, "Tambal Celah", "dirtFillGaps")
    self:_createToggle(sec, 11, "Sapu Drop Akhir", "dirtFinalSweep")
    self:_createNumberInput(sec, 12, "Jarak Pukul (1-2 tile)", "dirtPunchGap", true)
    self:_createToggle(sec, 13, "Platform Samping", "dirtPlatforms")
    self:_createNumberInput(sec, 14, "Platform ID (0 = otomatis)", "dirtPlatformId", true)
    self:_createTextInput(sec, 15, "Storage World (platform)", "dirtStorageWorld", "nama world")
    self:_createToggle(sec, 16, "Buang Item", "dirtTrash")
    self:_createTextInput(sec, 17, "ID Sampah (pisah koma)", "dirtTrashIds", "mis. 11,15")
    self:_createNumberInput(sec, 18, "Sisakan Dirt/Seed", "dirtTrashKeep", true)
    self:_createTextInput(sec, 19, "Nama Remote Trash", "dirtTrashRemote", "opsional")
    self:_createNumberInput(sec, 20, "Seed ID (0 = mati)", "dirtSeedId", true)
    self:_createNumberInput(sec, 21, "Jumlah Tile Seed", "dirtSeedCount", true)
    self:_createNumberInput(sec, 23, "Kembali ke X (0 = mati)", "dirtReturnX", true)
    self:_createTextInput(sec, 22, "Daftar World (A,B,C)", "dirtWorlds", "kosong = world ini")
end

function GUI:_buildDirtSectionC_LiveMonitor(parent, order)
    local sec = self:_createSection(parent, order, "SECTION C - AUTO DIRTFARM LIVE MONITOR")

    local fields = {
        { key = "dirtStatus", title = "Dirt Status" },
        { key = "state", title = "State" },
        { key = "floorText", title = "Lantai" },
        { key = "planText", title = "Area (x | y)" },
        { key = "blockText", title = "Block Dirt" },
        { key = "posText", title = "Posisi Karakter" },
        { key = "dug", title = "Block Dipecah" },
        { key = "filled", title = "Celah Ditambal" },
        { key = "swept", title = "Drop Disapu" },
        { key = "runtime", title = "Runtime" },
        { key = "activity", title = "Aktivitas" },
        { key = "lastError", title = "Last Error" },
    }
    self:_createStatusCells(sec, 1, fields, self.dirtMonitorLabels)
end

function GUI:_buildDirtSectionD_ActivityLog(parent, order)
    local sec = self:_createSection(parent, order, "SECTION D - DIRTFARM ACTIVITY LOG")

    local topBar = mk("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
    }, sec)

    mk("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0),
        BackgroundTransparency = 1,
        Text = "Auto DirtFarm Log",
        TextColor3 = THEME.TextSub,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, topBar)

    local clrBtn = self:_createButton(topBar, "CLEAR LOG", THEME.BgControl, function()
        if self.dirtLogger then
            self.dirtLogger:clear()
        end
    end)
    clrBtn.Size = UDim2.fromOffset(80, 22)
    clrBtn.Position = UDim2.new(1, -80, 0, 1)

    local logFrame = mk("ScrollingFrame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = THEME.BgControl,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.Accent,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sec)
    addCorner(logFrame, 6)
    addStroke(logFrame, THEME.Border, 1, 0.75)

    mk("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, logFrame)
    mk("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, logFrame)

    self.dirtLogFrame = logFrame
    self._dirtLogSeq = 0
end

function GUI:_clearDirtLogUI()
    for _, row in ipairs(self.dirtLogRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.dirtLogRows)
end

function GUI:_appendDirtLogRow(entry)
    if not self.dirtLogFrame or not self.dirtLogFrame.Parent then return end
    self._dirtLogSeq = (self._dirtLogSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._dirtLogSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] [%s] %s", entry.time, entry.status, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.dirtLogFrame)

    table.insert(self.dirtLogRows, lbl)
    if #self.dirtLogRows > 150 then
        local old = table.remove(self.dirtLogRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.dirtLogFrame and self.dirtLogFrame.Parent then
            self.dirtLogFrame.CanvasPosition = Vector2.new(0, math.max(0, self.dirtLogFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_clearPnbLogUI()
    for _, row in ipairs(self.pnbLogRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.pnbLogRows)
end

function GUI:_appendPnbLogRow(entry)
    if not self.pnbLogFrame or not self.pnbLogFrame.Parent then return end
    self._pnbLogSeq = (self._pnbLogSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._pnbLogSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] [%s] %s", entry.time, entry.status, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.pnbLogFrame)

    table.insert(self.pnbLogRows, lbl)
    if #self.pnbLogRows > 150 then
        local old = table.remove(self.pnbLogRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.pnbLogFrame and self.pnbLogFrame.Parent then
            self.pnbLogFrame.CanvasPosition = Vector2.new(0, math.max(0, self.pnbLogFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_appendLogRow(entry)
    if not self.logFrame or not self.logFrame.Parent then return end
    self._logSeq = (self._logSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._logSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] [%s] %s", entry.time, entry.status, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.logFrame)

    table.insert(self.logRows, lbl)
    if #self.logRows > 150 then
        local old = table.remove(self.logRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.logFrame and self.logFrame.Parent then
            self.logFrame.CanvasPosition = Vector2.new(0, math.max(0, self.logFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_clearShopLogUI()
    for _, row in ipairs(self.shopLogRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.shopLogRows)
end

function GUI:_appendShopLogRow(entry)
    if not self.shopLogFrame or not self.shopLogFrame.Parent then return end
    self._shopLogSeq = (self._shopLogSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._shopLogSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] [%s] %s (#%d | %s) - %s",
            entry.time, entry.status, entry.itemName, entry.itemId, entry.priceText, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.shopLogFrame)

    table.insert(self.shopLogRows, lbl)
    if #self.shopLogRows > 150 then
        local old = table.remove(self.shopLogRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.shopLogFrame and self.shopLogFrame.Parent then
            self.shopLogFrame.CanvasPosition = Vector2.new(0, math.max(0, self.shopLogFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_clearRotLogUI()
    for _, row in ipairs(self.rotLogRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(self.rotLogRows)
end

function GUI:_appendRotLogRow(entry)
    if not self.rotLogFrame or not self.rotLogFrame.Parent then return end
    self._rotLogSeq = (self._rotLogSeq or 0) + 1

    local lbl = mk("TextLabel", {
        LayoutOrder = self._rotLogSeq,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = string.format("[%s] %s", entry.time, entry.message),
        TextColor3 = LOG_COLORS[entry.status] or THEME.TextSub,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.rotLogFrame)

    table.insert(self.rotLogRows, lbl)
    if #self.rotLogRows > 150 then
        local old = table.remove(self.rotLogRows, 1)
        if old and old.Parent then
            old:Destroy()
        end
    end

    task.defer(function()
        if self.rotLogFrame and self.rotLogFrame.Parent then
            self.rotLogFrame.CanvasPosition = Vector2.new(0, math.max(0, self.rotLogFrame.AbsoluteCanvasSize.Y))
        end
    end)
end

function GUI:_refreshTabDots()
    local flags = {
        ["AUTO FISHING"] = self.fishing and self.fishing.running,
        ["AUTO BUYSHOP"] = self.buyShop and self.buyShop.running,
        ["AUTO ROTASI"] = self.rotation and self.rotation.running,
        ["AUTO PNB"] = self.autoPNB and self.autoPNB.running,
        ["AUTO DIRTFARM"] = self.autoDirt and self.autoDirt.running,
    }
    for id, dot in pairs(self._tabDots or {}) do
        local on = flags[id] == true
        dot.BackgroundColor3 = on and THEME.Success or THEME.TextMuted
        dot.BackgroundTransparency = on and 0 or 0.5
    end
end

function GUI:refreshAllControls()
    for _, fn in ipairs(self.refreshCallbacks) do
        pcall(fn)
    end
end

function GUI:refreshMonitor()
    if not self._alive or not self.mainFrame or not self.mainFrame.Parent then
        return
    end

    if self.activeTab == "AUTO FISHING" then
        local snap = self.fishing:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  STATE: " .. tostring(snap.currentState)
        end

        local m = self.monitorLabels
        if m.autoFishingStatus then
            m.autoFishingStatus.Text = snap.autoFishingStatus
            m.autoFishingStatus.TextColor3 = (snap.autoFishingStatus == "ON") and THEME.Success
                or (snap.autoFishingStatus == "PAUSED" and THEME.Warning or THEME.TextSub)
        end
        if m.currentState then m.currentState.Text = snap.currentState end
        if m.currentActivity then m.currentActivity.Text = snap.currentActivity end
        if m.biteStatus then
            m.biteStatus.Text = snap.biteStatus
            m.biteStatus.TextColor3 = (snap.biteStatus == "BITE DETECTED") and THEME.Success or THEME.Text
        end
        if m.rodStatus then m.rodStatus.Text = snap.rodStatus end
        if m.baitStatus then m.baitStatus.Text = snap.baitStatus end
        if m.connectionStatus then m.connectionStatus.Text = snap.connectionStatus end
        if m.sessionDuration then m.sessionDuration.Text = formatDuration(snap.sessionDurationSec) end
        if m.totalAttempts then m.totalAttempts.Text = tostring(snap.totalAttempts) end
        if m.successfulSessions then m.successfulSessions.Text = tostring(snap.successfulSessions) end
        if m.failedSessions then m.failedSessions.Text = tostring(snap.failedSessions) end
        if m.errorCounter then
            m.errorCounter.Text = tostring(snap.errorCounter)
            m.errorCounter.TextColor3 = (snap.errorCounter > 0) and THEME.Danger or THEME.Success
        end
    elseif self.activeTab == "AUTO BUYSHOP" and self.buyShop then
        local snap = self.buyShop:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  SHOP: " .. tostring(snap.autoBuyShopStatus)
        end

        local sm = self.shopMonitorLabels
        if sm.autoBuyShopStatus then
            sm.autoBuyShopStatus.Text = snap.autoBuyShopStatus
            sm.autoBuyShopStatus.TextColor3 = (snap.autoBuyShopStatus == "ON") and THEME.Success
                or (snap.autoBuyShopStatus == "PAUSED" and THEME.Warning or THEME.TextSub)
        end
        if sm.currentItem then sm.currentItem.Text = snap.currentItem end
        if sm.currentItemId then sm.currentItemId.Text = tostring(snap.currentItemId) end
        if sm.purchaseStatus then sm.purchaseStatus.Text = snap.purchaseStatus end
        if sm.totalSelected then sm.totalSelected.Text = tostring(snap.totalSelected) end
        if sm.totalPurchased then sm.totalPurchased.Text = tostring(snap.totalPurchased) end
        if sm.totalFailed then
            sm.totalFailed.Text = tostring(snap.totalFailed)
            sm.totalFailed.TextColor3 = (snap.totalFailed > 0) and THEME.Danger or THEME.Text
        end
        if sm.totalSkipped then sm.totalSkipped.Text = tostring(snap.totalSkipped) end
        if sm.currentCurrency then sm.currentCurrency.Text = snap.currentCurrency end
        if sm.totalSpending then sm.totalSpending.Text = snap.totalSpending end
    elseif self.activeTab == "AUTO ROTASI" and (self.rotation or self.rotMonitor) then
        local snap = self.rotation and self.rotation:getLiveSnapshot() or self.rotMonitor:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  ROTASI: " .. tostring(snap.currentState)
        end

        local rm = self.rotMonitorLabels
        if rm.connectStatus then
            rm.connectStatus.Text = snap.connectStatus or "-"
            rm.connectStatus.TextColor3 = string.find(tostring(snap.connectStatus), "Connected", 1, true) and THEME.Success or THEME.Danger
        end
        if rm.worldSectionCurrentWorld then rm.worldSectionCurrentWorld.Text = snap.currentWorld or "-" end
        if rm.movementStatus then rm.movementStatus.Text = snap.movementStatus or "Idle" end
        if rm.currentState then
            rm.currentState.Text = snap.currentState
            rm.currentState.TextColor3 = (snap.rotationStatus == "ON") and THEME.Success
                or (snap.rotationStatus == "PAUSED" and THEME.Warning or THEME.Text)
        end
        if rm.currentActivity then rm.currentActivity.Text = snap.currentActivity end
        if rm.currentWorld then rm.currentWorld.Text = snap.currentWorld end
        if rm.playerPos then rm.playerPos.Text = snap.playerPos or "-, -" end
        if rm.currentBlockCount then rm.currentBlockCount.Text = tostring(snap.currentBlockCount) end
        if rm.currentSeedCount then rm.currentSeedCount.Text = tostring(snap.currentSeedCount) end
        if rm.readyPlants then rm.readyPlants.Text = tostring(snap.readyPlants or 0) end
        if rm.emptyPlantTiles then rm.emptyPlantTiles.Text = tostring(snap.emptyPlantTiles or 0) end
        if rm.worldObjects then rm.worldObjects.Text = tostring(snap.worldObjects or 0) end
        if rm.harvestedCount then rm.harvestedCount.Text = tostring(snap.harvestedCount) end
        if rm.pnbCount then rm.pnbCount.Text = tostring(snap.pnbCount) end
        if rm.plantedCount then rm.plantedCount.Text = tostring(snap.plantedCount) end
        if rm.collectedCount then rm.collectedCount.Text = tostring(snap.collectedCount or 0) end
        if rm.runtime then rm.runtime.Text = formatDuration(snap.runtimeSec or 0) end
        if rm.lastError then
            rm.lastError.Text = snap.lastError
            rm.lastError.TextColor3 = (snap.lastError ~= "None") and THEME.Danger or THEME.Success
        end
    elseif self.activeTab == "AUTO PNB" and self.autoPNB then
        local snap = self.autoPNB:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  PNB: " .. tostring(snap.state)
        end

        local pm = self.pnbMonitorLabels
        if pm.indSelected then pm.indSelected.Text = string.format("%d", (snap.putSelectedCount or 0) + (snap.breakSelectedCount or 0)) end
        if pm.indPut then pm.indPut.Text = tostring(snap.putSelectedCount or 0) end
        if pm.indBreak then pm.indBreak.Text = tostring(snap.breakSelectedCount or 0) end
        if pm.indPos then pm.indPos.Text = snap.charPos or "-, -" end
        if pm.indState then
            pm.indState.Text = snap.state or "IDLE"
            pm.indState.TextColor3 = (snap.pnbStatus == "ON") and GRID_COLORS.Selected
                or (snap.pnbStatus == "PAUSED" and THEME.Warning or (snap.state == "ERROR" and THEME.Danger or THEME.Text))
        end
        if pm.activeBlockBanner then
            pm.activeBlockBanner.Text = snap.activeBlockLabel or "Block: -"
            pm.activeBlockBanner.TextColor3 = ((snap.activeBlockCount or 0) > 0) and THEME.Success or THEME.Warning
        end

        if pm.pnbStatus then
            pm.pnbStatus.Text = snap.pnbStatus
            pm.pnbStatus.TextColor3 = (snap.pnbStatus == "ON") and GRID_COLORS.Selected
                or (snap.pnbStatus == "PAUSED" and THEME.Warning or THEME.TextSub)
        end
        if pm.autoMagnetStatus then
            pm.autoMagnetStatus.Text = snap.magnetStatus
            pm.autoMagnetStatus.TextColor3 = (snap.magnetStatus == "COLLECTING") and THEME.Accent
                or (snap.magnetStatus == "ON" and GRID_COLORS.Selected or THEME.TextSub)
        end
        if pm.putStatus then pm.putStatus.Text = snap.putStatus or "-" end
        if pm.breakStatus then pm.breakStatus.Text = snap.breakStatus or "-" end
        if pm.gridSelectionStatus then pm.gridSelectionStatus.Text = snap.gridSelectionStatus or "-" end
        if pm.currentGridPos then pm.currentGridPos.Text = snap.currentGridPos or "-" end
        if pm.totalPlaced then pm.totalPlaced.Text = tostring(snap.totalPlaced or 0) end
        if pm.totalBroken then pm.totalBroken.Text = tostring(snap.totalBroken or 0) end
        if pm.collectedSeeds then pm.collectedSeeds.Text = tostring(snap.collectedSeeds or 0) end
        if pm.collectedBlocks then pm.collectedBlocks.Text = tostring(snap.collectedBlocks or 0) end
        if pm.collectedGems then pm.collectedGems.Text = tostring(snap.collectedGems or 0) end
        if pm.totalItemsCollected then pm.totalItemsCollected.Text = tostring(snap.totalCollected or 0) end
        if pm.pickupSuccess then pm.pickupSuccess.Text = tostring(snap.pickupSuccess or 0) end
        if pm.pickupFailed then
            pm.pickupFailed.Text = tostring(snap.pickupFailed or 0)
            pm.pickupFailed.TextColor3 = ((snap.pickupFailed or 0) > 0) and THEME.Warning or THEME.Text
        end
        if pm.pickupOutOfRange then pm.pickupOutOfRange.Text = tostring(snap.pickupOutOfRange or 0) end
        if pm.bankStatus then pm.bankStatus.Text = snap.bankStatus or "-" end
        if pm.bankSeed then pm.bankSeed.Text = snap.bankSeedText or "-" end
        if pm.bankTotal then pm.bankTotal.Text = snap.bankTotal or "-" end
        if pm.takeStatus then pm.takeStatus.Text = snap.takeStatus or "-" end
        if pm.takeBlock then pm.takeBlock.Text = snap.takeBlockText or "-" end
        if pm.takeTotal then pm.takeTotal.Text = snap.takeTotal or "-" end
        if pm.currentInventory then pm.currentInventory.Text = snap.currentInventory or "-" end
        if pm.activity then pm.activity.Text = snap.activity or "-" end
        if pm.runtime then pm.runtime.Text = formatDuration(snap.runtimeSec or 0) end
        if pm.lastError then
            pm.lastError.Text = snap.lastError or "None"
            pm.lastError.TextColor3 = (snap.lastError and snap.lastError ~= "None") and THEME.Danger or THEME.Success
        end

        if type(self._refreshPnbGridUI) == "function" then
            self._refreshPnbGridUI()
        end
    elseif self.activeTab == "AUTO DIRTFARM" and self.autoDirt then
        local snap = self.autoDirt:getLiveSnapshot()
        if self.stateBadge then
            self.stateBadge.Text = "●  DIRT: " .. tostring(snap.state)
        end

        local dm = self.dirtMonitorLabels
        if dm.dirtStatus then
            dm.dirtStatus.Text = snap.dirtStatus
            dm.dirtStatus.TextColor3 = (snap.dirtStatus == "ON") and GRID_COLORS.Selected
                or (snap.dirtStatus == "PAUSED" and THEME.Warning or THEME.TextSub)
        end
        if dm.state then
            dm.state.Text = tostring(snap.state)
            dm.state.TextColor3 = (snap.state == "ERROR") and THEME.Danger or THEME.Text
        end
        if dm.floorText then dm.floorText.Text = snap.floorText or "-" end
        if dm.planText then dm.planText.Text = snap.planText or "-" end
        if dm.blockText then dm.blockText.Text = snap.blockText or "-" end
        if dm.posText then dm.posText.Text = snap.posText or "-" end
        if dm.dug then dm.dug.Text = tostring(snap.dug or 0) end
        if dm.filled then dm.filled.Text = tostring(snap.filled or 0) end
        if dm.swept then dm.swept.Text = tostring(snap.swept or 0) end
        if dm.runtime then dm.runtime.Text = formatDuration(snap.runtimeSec or 0) end
        if dm.activity then dm.activity.Text = snap.activity or "-" end
        if dm.lastError then
            dm.lastError.Text = snap.lastError or "None"
            dm.lastError.TextColor3 = (snap.lastError and snap.lastError ~= "None") and THEME.Danger or THEME.Success
        end
    end
end

function GUI:destroy()
    self._alive = false
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)

    for _, conn in ipairs(self.connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(self.connections)

    if self.screenGui then
        pcall(function() self.screenGui:Destroy() end)
        self.screenGui = nil
    end
end

return GUI
