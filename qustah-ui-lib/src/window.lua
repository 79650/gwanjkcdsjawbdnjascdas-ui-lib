-- Window shell (Qustah layout): header (title, version badge, "Tab › Page" location, minimize / close), sub-page
-- strip, scrolling pages with two card columns, key hint bar, footer (status, centre text, resize grip) and the
-- dock to the right (drag handle, tab icons, group dividers), under the window or as a sidebar inside it.
local Util = require("util")
local Theme = require("theme")
local Config = require("config")
local Glow = require("glow")
local UIFont = require("font")
local Icons = require("icons")
local Shape = require("shape")

local Services = Util.Services
local create, corner, stroke, label, tween = Util.create, Util.corner, Util.stroke, Util.label, Util.tween

local Tabs = require("tabs") -- Tab and Page
local Tab = Tabs.Tab

local HEADER, FOOTER = 44, 30
local DOCK_WIDTH, DOCK_GAP, DOCK_STEP = 40, 12, 37
local windowRadius = 12 -- the window's and the floating dock's corners (before Settings › Style › Corners)
local SIDE_WIDTH, SIDE_STEP, SIDE_BUTTON = 132, 34, 30 -- DockSide = "Side": the tab list inside the window
local DOCK_TOP = Tabs.DOCK_TOP

local Window = {}
Window.__index = Window
Window._sideWidth = SIDE_WIDTH -- (windowx: the sidebar profile card)

-------------------------------------------------------------------------------- Window
function Window.new(Lib, cfg)
    cfg = cfg or {}
    local size = cfg.Size or Vector2.new(540, 390)
    local self = setmetatable({
        Lib = Lib, cfg = cfg, Title = tostring(cfg.Title or "Qustah UI"), Version = tostring(cfg.Version or ""),
        Tabs = {}, flags = {}, binds = {}, maid = Util.maid(),
        width = size.X, height = size.Y,
        minSize = cfg.MinSize or Vector2.new(400, 300), maxSize = cfg.MaxSize or Vector2.new(920, 660),
        key = cfg.ToggleKey or Enum.KeyCode.RightShift, visible = true, folded = false, alive = true,
        -- DockSide = "Right" (beside the window, default) | "Bottom" (under it, in a row) | "Side" (a sidebar inside
        -- the window, with the tab names; the window grows by its width so the pages keep theirs)
        dockSide = (cfg.DockSide == "Bottom" or cfg.DockSide == "Side") and cfg.DockSide or "Right",
        -- PageTabs = "Header" (in the title row, like the header tabs; a tab whose page names don't fit there keeps the
        -- row, default) | "Row" (a row of page names over the cards) | "Sidebar" (with DockSide = "Side": the open
        -- tab's pages under it in the sidebar, on branches; with the dock elsewhere it works as "Header")
        pageTabs = (cfg.PageTabs == "Row" or cfg.PageTabs == "Sidebar") and cfg.PageTabs or "Header",
        -- SidebarIcons = false: tab icons only in the dock; the sidebar rows show just the names
        sidebarIcons = cfg.SidebarIcons ~= false,
    }, Window)
    require("loader").setTitle(self.Title) -- the download strip says whose files these are
    self._waitForDownloads = cfg.WaitForDownloads ~= false
    self._downloadTimeout = tonumber(cfg.DownloadTimeout) or 30
    -- key conflicts the script starts with are only marked; later ones also get a notification
    task.delay(3, function() self._keysSettled = true end)

    -- Running the same script again replaces its old window instead of stacking a second one.
    local env = (getgenv and getgenv()) or _G
    env.__QustahUIWindows = env.__QustahUIWindows or {}
    local previous = env.__QustahUIWindows[self.Title]
    if previous and previous.Destroy then
        pcall(previous.Destroy, previous)
        -- a re-run loads a new copy of the library: the old copy's loops and toast guis go too
        local oldLib = previous.Lib
        if oldLib and oldLib ~= Lib and type(oldLib.Windows) == "table" and #oldLib.Windows == 0 and oldLib.Destroy then pcall(oldLib.Destroy, oldLib) end
    end
    env.__QustahUIWindows[self.Title] = self

    -- CreateWindow({ Theme = "Forest" }): the pack it starts with (Charcoal otherwise; Settings › Theme changes it)
    Theme.applyPack(Theme.packs[cfg.Theme] and cfg.Theme or Theme.defaultPack)
    if typeof(cfg.Accent) == "Color3" then Theme.set("accent", cfg.Accent) end
    if cfg.Secure then Util.secure = true end
    if cfg.ConsoleLog == false then Util.quiet = true end
    if cfg.Sounds ~= nil then require("sounds").Enabled = cfg.Sounds == true end
    if cfg.Animations ~= nil then Util.Motion = cfg.Animations ~= false end
    self:_makeFlags()
    self.Config = Config.new(self, cfg.Folder or self.Title:gsub("[^%w_%- ]", ""))
    -- a file that was being written when the game closed came back from its .tmp copy
    self.Config:OnRecovered(function(name)
        task.defer(function()
            if self.alive then self:Notify({ Title = "Restored " .. tostring(name), Content = "It was saved when the game closed - nothing was lost", Icon = "history", Color = "warning" }) end
        end)
    end)
    -- window memory: last position / size (SaveWindow = false turns it off)
    self.memory = cfg.SaveWindow ~= false and self.Config:ReadMemory() or {}
    local saved = self.memory.window
    if type(saved) == "table" and tonumber(saved.w) and tonumber(saved.h) then
        self.width = math.clamp(tonumber(saved.w), self.minSize.X, self.maxSize.X)
        self.height = math.clamp(tonumber(saved.h), self.minSize.Y, self.maxSize.Y)
    end
    -- UIScale = false: no UI scale choice (Settings) and always 100 % (the sharpest: whole pixels everywhere)
    -- Descriptions "On hover" (this PC; Settings › Style): read now, as the rows are built with or without them
    self.descTips = (self.memory.descriptions or cfg.Descriptions) == "Hover"
    self.uiScale = cfg.UIScale == false and 1 or math.clamp(tonumber(self.memory.uiScale or cfg.Scale) or 1, 0.6, 1.5)
    Glow.start(Lib.maid)
    self:_build()
    -- another font or text size: page names, the header and the dock are measured again
    self.maid:give(UIFont.onChange(function() if self.alive then self:_layoutDock() self:_layout() end end))
    if self._buildExtras then self:_buildExtras() end
    if self._buildInbox then self:_buildInbox() end
    if self._buildFx then self:_buildFx() end
    if self._watchKicks then self:_watchKicks() end
    if self._buildMobile then self:_buildMobile() end
    self:_refreshStatus()
    Lib.Windows[#Lib.Windows + 1] = self
    return self
end

function Window:_build()
    local maid = self.maid
    local gui = Util.screenGui("QustahUI_" .. self.Title:gsub("%W", ""), 50)
    maid:give(gui)
    self.gui = gui
    UIFont.register(gui, maid)
    -- The window waits for the downloads (icon sheets) and opens when the download strip is done, instead of
    -- showing half-drawn icons under it. CreateWindow({ WaitForDownloads = false }) opens it at once.
    if self._waitForDownloads then
        gui.Enabled = false
        task.spawn(function()
            task.wait(0.15) -- (the script builds its tabs first: their icons are what start the downloads)
            require("loader").Wait(self._downloadTimeout)
            if self.alive and gui.Parent then gui.Enabled = true end
        end)
    end

    -- a plain Frame: a CanvasGroup would draw the whole menu into a texture (softer icons and text in game)
    local main = create("Frame", {
        Name = "Window", Size = UDim2.fromOffset(self.width, self.height), BorderSizePixel = 0,
        ClipsDescendants = true, Parent = gui,
    })
    main:SetAttribute("ThemeGlass", true) -- (a see-through theme reaches inside: see Theme alpha)
    Theme.bind(main, "BackgroundColor3", "base")
    corner(main, windowRadius)
    self.mainStroke = stroke(main)
    Theme.bind(self.mainStroke, "Color", "edge")
    -- (its outline from an antialiased image, smooth over the game: see shape.lua)
    self.mainShape = Shape.smooth(main, self.mainStroke, { RingZ = 9 })
    self.main = main
    self.scale = create("UIScale", { Scale = 1, Parent = main })

    ---------------------------------------------------------------- header
    local header = create("Frame", { Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(1, -90, 0, HEADER), Active = true, Parent = main })
    local titleRow = create("Frame", { Name = "TitleRow", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -16, 1, 0), Parent = header })
    Util.list(titleRow, 6, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
    local title = label(titleRow, self.Title, 16, {
        Name = "Title", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24),
        TextTruncate = Enum.TextTruncate.None, LayoutOrder = 1,
    })
    pcall(function() title.FontFace = Font.new(Font.fromEnum(Enum.Font.Gotham).Family, Enum.FontWeight.SemiBold) end)
    Theme.bind(title, "TextColor3", "accent")
    Glow.add(title, { Base = "accent", Period = 3.6, GlowTransparency = 0.8 })
    require("words").Apply(title)
    -- CreateWindow({ Icon = "swords" }): a logo before the title
    if self.cfg.Icon then
        local logo = Icons.themed(titleRow, self.cfg.Icon, 18, "accent", { Name = "Logo", LayoutOrder = 0 })
        if logo then self.logo = logo end
    end
    if self.Version ~= "" then
        local badge = create("Frame", { Name = "Version", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 16), LayoutOrder = 2, Parent = titleRow })
        -- a small filled tag in the theme's colour, square-ish corners, the word in capitals
        Theme.bind(badge, "BackgroundColor3", "accent")
        corner(badge, 3)
        Util.padding(badge, 5, 5, 0, 0)
        local text = label(badge, string.upper(self.Version), 8, {
            AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), TextXAlignment = Enum.TextXAlignment.Center,
            TextTruncate = Enum.TextTruncate.None, Font = Enum.Font.GothamBold,
        })
        Theme.bind(text, "TextColor3", "onAccent")
        require("words").Apply(text)
    end
    self.titleLabel, self.titleRow = title, titleRow

    local function windowButton(name, offset, cross, bare)
        local button = create("TextButton", {
            Name = name, Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
            Position = UDim2.new(1, offset, 0, 8), Size = UDim2.fromOffset(30, 28), Parent = main,
        })
        corner(button, 6)
        Theme.bind(button, "BackgroundColor3", "input")
        local bars = {}
        for _, rotation in ipairs(bare and {} or (cross and { 45, -45 } or { 0 })) do
            local bar = create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 2),
                Rotation = rotation, BorderSizePixel = 0, Parent = button,
            })
            corner(bar, 1)
            Theme.bind(bar, "BackgroundColor3", "muted")
            bars[#bars + 1] = bar
        end
        button.MouseEnter:Connect(function()
            tween(button, 0.12, { BackgroundTransparency = 0, BackgroundColor3 = Theme.get(cross and "dangerDeep" or "input") })
            for _, bar in ipairs(bars) do Theme.tweenTo(bar, "BackgroundColor3", cross and "danger" or "heading", 0.12) end
        end)
        button.MouseLeave:Connect(function()
            tween(button, 0.12, { BackgroundTransparency = 1 })
            for _, bar in ipairs(bars) do Theme.tweenTo(bar, "BackgroundColor3", "muted", 0.12) end
        end)
        return button
    end
    local minimize = windowButton("Minimize", -74, false)
    local close = windowButton("Close", -40, true)
    self._windowButton = windowButton
    -- room taken by the header buttons (the bell adds one more)
    self.headerRight = 90 -- grows with each extra header button (Window:_headerSlot)
    -- a plain line under the header, edge to edge (the open page's underline sits on it)
    local headerLine = create("Frame", { Name = "HeaderLine", Position = UDim2.fromOffset(0, HEADER), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, Parent = main })
    Theme.bind(headerLine, "BackgroundColor3", "line")
    -- "Visuals › Overview" on the right of the header
    local location = label(main, "", 10, {
        Name = "Location", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -self.headerRight, 0, 12), Size = UDim2.new(0.45, 0, 0, 20),
        TextXAlignment = Enum.TextXAlignment.Right,
    })
    Theme.bind(location, "TextColor3", "muted")
    self.locationLabel = location
    -- text tabs in the header for tabs created with Header = true (shown while one of them is open)
    self.headerTabs = create("Frame", {
        Name = "HeaderTabs", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -self.headerRight, 0, 0),
        Size = UDim2.new(0, 0, 0, HEADER), AutomaticSize = Enum.AutomaticSize.X, Visible = false, Parent = main,
    })
    Util.list(self.headerTabs, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right)

    ---------------------------------------------------------------- body
    local body = create("Frame", {
        Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, HEADER + 1),
        Size = UDim2.new(1, 0, 1, -(HEADER + 1 + FOOTER)), ClipsDescendants = true, Parent = main,
    })
    self.body = body
    self.stripHolder = create("Frame", { Name = "Strip", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -32, 0, 26), Parent = body })
    self.pages = create("Frame", { Name = "Pages", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -6), Parent = body })

    ---------------------------------------------------------------- footer
    local footer = create("Frame", { Name = "Footer", Position = UDim2.new(0, 0, 1, -FOOTER), Size = UDim2.new(1, 0, 0, FOOTER), BorderSizePixel = 0, Parent = main })
    footer:SetAttribute("GlassLayer", true) -- (it lies on the window's own back: see Theme.glass)
    Theme.bind(footer, "BackgroundColor3", "footer")
    -- rounded bottom corners like the window (its clipping is square now), square top edge
    corner(footer, windowRadius, { "BottomLeft", "BottomRight" })
    local footerLine = create("Frame", { Name = "Line", Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, BackgroundTransparency = 0.35, Parent = footer })
    Theme.bind(footerLine, "BackgroundColor3", "line")
    -- status mark: solar "record-bold" (a filled dot) in the status colour; asset id inlined so the solar set is not downloaded
    -- (10 px: centred in the 30 px footer it lands on a whole pixel)
    local dot = create("ImageLabel", {
        Name = "StatusDot", Image = "rbxassetid://122485335253573", BackgroundTransparency = 1, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(10, 10), Parent = footer,
    })
    Theme.bind(dot, "ImageColor3", "live")
    -- one status bar: [dot] Connected   Mock Place ........ [NUM 8] ESP / SILENT AIM   [RSHIFT] MENU
    local status = label(footer, "Connected", 10, { Name = "Status", Position = UDim2.fromOffset(31, 0), Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextTruncate = Enum.TextTruncate.None })
    Theme.bind(status, "TextColor3", "text")
    Glow.add(status, { Base = "text", Shine = "heading", GlowTransparency = 0.92 })
    local centre = label(footer, tostring(self.cfg.Footer or ""), 10, { Name = "Centre", Size = UDim2.new(0, 100, 1, 0) })
    Theme.bind(centre, "TextColor3", "muted")
    -- key hints on the right of the status bar (Left hints first, then Right ones)
    self.hintBar = create("Frame", {
        Name = "KeyHints", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -26, 0, 0),
        Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Visible = false, Parent = footer,
    })
    local hintLayout = Util.list(self.hintBar, 14, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
    for index, name in ipairs({ "Left", "Right" }) do
        local side = create("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = index, Parent = self.hintBar })
        Util.list(side, 14, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
        self["hint" .. name] = side
    end
    self.hints = {}
    -- the place name takes the room between the status and the hints
    local function placeCentre()
        local s = self.scale and self.scale.Scale or 1
        local left = 31 + Util.textWidth(status.Text, 10, Enum.Font.Gotham) + 12
        local right = (self.hintBar.Visible and hintLayout.AbsoluteContentSize.X / s + 26 + 14) or 26
        centre.Position = UDim2.fromOffset(left, 0)
        centre.Size = UDim2.new(1, -(left + right), 1, 0)
    end
    maid:connect(status:GetPropertyChangedSignal("Text"), placeCentre)
    maid:connect(hintLayout:GetPropertyChangedSignal("AbsoluteContentSize"), placeCentre)
    maid:connect(self.hintBar:GetPropertyChangedSignal("Visible"), placeCentre)
    self._placeCentre = placeCentre
    placeCentre()
    self.footer, self.statusDot, self.statusLabel, self.footerText = footer, dot, status, centre
    if self.cfg.Footer == nil then
        task.spawn(function()
            local ok, info = pcall(function() return Services.MarketplaceService:GetProductInfo(game.PlaceId) end)
            if ok and type(info) == "table" and info.Name and centre.Parent and centre.Text == "" then centre.Text = tostring(info.Name) end
        end)
    end
    local grip = create("TextButton", {
        Name = "ResizeGrip", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -4, 1, -4), Size = UDim2.fromOffset(18, 18), ZIndex = 10, Parent = main,
    })
    for _, line in ipairs({ { 10, 10, 9 }, { 13, 13, 4 } }) do
        local mark = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(line[1], line[2]), Size = UDim2.fromOffset(line[3], 1),
            Rotation = -45, BorderSizePixel = 0, ZIndex = 11, Parent = grip,
        })
        Theme.bind(mark, "BackgroundColor3", "muted")
    end
    self.grip = grip

    ---------------------------------------------------------------- dock
    local dock = create("Frame", { Name = "Dock", Size = UDim2.fromOffset(DOCK_WIDTH, DOCK_TOP), BorderSizePixel = 0, BackgroundTransparency = 0.03, ZIndex = 40, ClipsDescendants = true, Parent = gui })
    dock:SetAttribute("ThemeGlass", true)
    Theme.bind(dock, "BackgroundColor3", "dock")
    -- the same corner and outline as the window, so Settings › Style › Corners (Sharp / Normal / Round) shapes both
    corner(dock, windowRadius)
    Theme.bind(stroke(dock), "Color", "edge")
    -- (a smooth outline like the window's while it floats; a flat sidebar dock has no corner and no outline)
    self.dockShape = Shape.smooth(dock, dock:FindFirstChildOfClass("UIStroke"), { RingZ = 44 })
    self.dock, self.dockParent = dock, gui
    self.dockCorner = dock:FindFirstChildOfClass("UICorner")
    self.dockStroke = dock:FindFirstChildOfClass("UIStroke")
    -- (sidebar: a line between the tab list and the pages)
    self.sideLine = create("Frame", { Name = "SideLine", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0), BorderSizePixel = 0, Visible = false, ZIndex = 41, Parent = dock })
    Theme.bind(self.sideLine, "BackgroundColor3", "line")
    -- (sidebar: the tab list scrolls on its own, above the profile card, when the tabs and an open tab's pages do not fit)
    self.sideList = create("ScrollingFrame", {
        Name = "SideList", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
        ScrollBarThickness = 2, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never,
        ZIndex = 41, Visible = false, Parent = dock,
    })
    Theme.bind(self.sideList, "ScrollBarImageColor3", "line")
    self.dockScale = create("UIScale", { Scale = 1, Parent = dock })
    -- drag handle (three lines) at the top of the dock moves the window like the header
    local dockGrip = create("TextButton", { Name = "DragHandle", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(5, 6), Size = UDim2.fromOffset(30, 28), ZIndex = 42, Parent = dock })
    local gripBars = {}
    for _, lineY in ipairs({ 9, 13, 17 }) do
        local bar = create("Frame", { Position = UDim2.fromOffset(9, lineY), Size = UDim2.fromOffset(12, 1), BorderSizePixel = 0, ZIndex = 43, Parent = dockGrip })
        Theme.bind(bar, "BackgroundColor3", "muted")
        gripBars[#gripBars + 1] = bar
    end
    self.dockGrip, self.dockGripBars, self.dockDividers = dockGrip, gripBars, {}

    ---------------------------------------------------------------- tooltip
    local tip = create("Frame", { Name = "Tooltip", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), BorderSizePixel = 0, Visible = false, ZIndex = 300, Parent = gui })
    Theme.bind(tip, "BackgroundColor3", "card")
    corner(tip, 6)
    Theme.bind(stroke(tip), "Color", "line")
    local tipPad = Util.padding(tip, 8, 8, 0, 0)
    local tipText = label(tip, "", 10, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), ZIndex = 301, TextTruncate = Enum.TextTruncate.None })
    Theme.bind(tipText, "TextColor3", "heading")
    self.tip, self.tipText, self._tipPad = tip, tipText, tipPad

    ---------------------------------------------------------------- behaviour
    local function moveWindow(input)
        if not Util.isPress(input) then return end
        local start, origin = Util.pointer(input), self.topLeft
        self:_hideTip()
        self:_beginDrag(input, function(point)
            self.topLeft = origin + (point - start)
            self:_layout()
        end, function() self:_saveMemory() end)
    end
    maid:connect(header.InputBegan, moveWindow)
    maid:connect(dockGrip.InputBegan, moveWindow)
    maid:connect(dockGrip.MouseEnter, function() self:_dockTip("Drag", 6) end)
    maid:connect(dockGrip.MouseLeave, function() self:_hideTip() end)
    maid:connect(grip.InputBegan, function(input)
        if not Util.isPress(input) or self.folded then return end
        local start, width, height = Util.pointer(input), self.width, self.height
        self:_beginDrag(input, function(point)
            local s = self.scale.Scale
            self.width = math.clamp(math.floor(width + (point.X - start.X) / s), self.minSize.X, self.maxSize.X)
            self.height = math.clamp(math.floor(height + (point.Y - start.Y) / s), self.minSize.Y, self.maxSize.Y)
            self:_layout()
        end, function() self:_saveMemory() end)
    end)
    maid:connect(minimize.Activated, function() self:Minimize() end)
    -- X closes straight away (no extra popup) and says how to get the menu back.
    -- CloseAction = "Destroy" unloads the whole UI instead of hiding it.
    maid:connect(close.Activated, function()
        if self.cfg.CloseAction == "Destroy" then
            self:Notify({ Title = self.Title, Content = "Unloaded" })
            self:Destroy()
            return
        end
        self:SetVisible(false)
        local how = self.mobileButton and "Tap the " .. self.Title .. " button to open it again" or ("Press " .. Util.keyName(self.key) .. " to open it again")
        self:Notify({ Title = self.Title .. " hidden", Content = how })
    end)

    local UserInputService = Services.UserInputService
    maid:connect(UserInputService.InputChanged, function(input)
        local drag = self._drag
        if not drag then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or (input.UserInputType == Enum.UserInputType.Touch and input == drag.input) then
            Util.safe(drag.move, Util.pointer(input))
        end
    end)
    maid:connect(UserInputService.InputEnded, function(input)
        local drag = self._drag
        if drag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input == drag.input) then
            self._drag = nil
            Util.safe(drag.finish)
        end
    end)
    -- key let go: hold-mode binds (Keybind Mode = "Hold", Toggle BindMode = "Hold")
    maid:connect(UserInputService.InputEnded, function(input)
        local key = Util.inputKey(input, true)
        if not key then return end
        for element, bound in pairs(self.binds) do
            if element._onRelease and element.Row and element.Row.Parent then
                local target = element.Chord and element.Chord[2] or bound
                if target == key then self:_safe(element.Title or "Keybind", element._onRelease, element) end
            end
        end
    end)
    maid:connect(UserInputService.InputBegan, function(input, processed)
        -- 1. a keybind waiting for a key takes the next key
        if self._capture then
            local key = Util.inputKey(input, self._captureMouse)
            if key then
                local capture = self._capture
                self._capture = nil
                Util.safe(capture, key)
                return
            end
        end
        -- 2. clicks outside an open popup close it
        if self._popup and Util.isPress(input) then
            local point = Util.pointer(input)
            local function inside(object)
                if not object or not object.Parent then return false end
                local p, s = Util.screenPos(object), object.AbsoluteSize
                return point.X >= p.X and point.X <= p.X + s.X and point.Y >= p.Y and point.Y <= p.Y + s.Y
            end
            if not inside(self._popup.frame) and not inside(self._popup.owner) then self:_closePopup() end
        end
        -- 3. Escape closes an open dialog, else an open popup (dropdown list, colour panel...)
        if self._dialog and input.KeyCode == Enum.KeyCode.Escape then self._dialog:Close() return end
        if self._popup and input.KeyCode == Enum.KeyCode.Escape then self:_closePopup() return end
        if UserInputService:GetFocusedTextBox() then return end
        local key = Util.inputKey(input, true)
        if not key then return end
        -- 4. the menu key, even when the game took it (Shift Lock and other game binds mark Shift as processed)
        if key == self.key then self:Toggle() return end
        if processed then return end
        -- 5. toggle / keybind binds (chords like CTRL + M1 fire when their modifier is held)
        for element, bound in pairs(self.binds) do
            if element.Row and element.Row.Parent then
                local chord = element.Chord
                if chord then
                    if chord[2] == key and (chord[1] == nil or Util.isDown(chord[1])) then self:_safe(element.Title or "Keybind", element._onBind, element) end
                elseif bound == key and key ~= Enum.UserInputType.MouseButton1 then
                    self:_safe(element.Title or "Keybind", element._onBind, element)
                end
            end
        end
    end)

    if self.cfg.KeyHints ~= false then
        self.menuHint = self:KeyHint({ Title = "MENU", Side = "Right", Key = self.key, Menu = true, Callback = function(key) self:SetToggleKey(key) end })
    end

    local function watchCamera()
        local camera = workspace.CurrentCamera
        if camera then
            maid:connect(camera:GetPropertyChangedSignal("ViewportSize"), function()
                self:_layout()
                for _, place in ipairs(self._placers or {}) do Util.safe(place) end
            end)
        end
        self:_layout()
    end
    maid:connect(workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
    watchCamera()
end

-- Positions everything from width / height / topLeft and fits the window on small screens.
function Window:_layout()
    if not self.alive then return end
    local viewport = Util.viewport()
    local total, tall = self:_extent()
    -- the chosen UI scale (Settings / Window:SetUIScale), made smaller when the screen can't fit it
    local s = math.clamp(math.min(self.uiScale or 1, (viewport.X - 24) / total, (viewport.Y - 24) / tall), 0.4, 1.5)
    -- in 5 % steps (down, so it still fits): an odd scale such as 0.8734 puts everything on fractions of a pixel,
    -- which blurs text and fades or drops the 1 px lines
    s = math.max(0.4, math.floor(s * 20 + 1e-6) / 20)
    local side = self.dockSide == "Side"
    -- (the sidebar sits in the window, which already scales it)
    self.scale.Scale, self.dockScale.Scale = s, side and 1 or s
    local height = self.folded and HEADER or self.height
    self.main.Size = UDim2.fromOffset(self:_mainWidth(), height)
    if not self.topLeft then
        local saved = self.memory and self.memory.window
        if type(saved) == "table" and tonumber(saved.x) and tonumber(saved.y) then
            local room = Vector2.new(viewport.X - total * s, viewport.Y - tall * s)
            self.topLeft = Vector2.new(tonumber(saved.x) * room.X, tonumber(saved.y) * room.Y)
        else
            self.topLeft = Vector2.new((viewport.X - total * s) / 2, (viewport.Y - tall * s) / 2)
        end
    end
    -- (on whole pixels: a window at y = 96.5 puts every icon and line inside it between two pixels, a little blurred)
    local x = math.floor(math.clamp(self.topLeft.X, 8, math.max(8, viewport.X - total * s - 8)) + 0.5)
    local y = math.floor(math.clamp(self.topLeft.Y, 8, math.max(8, viewport.Y - (self.folded and height or tall) * s - 8)) + 0.5)
    self.topLeft = Vector2.new(x, y)
    self.main.Position = UDim2.fromOffset(x, y)
    local length = self.dockHeight or DOCK_TOP
    -- (a side dock lies on the window's own back: see Theme.glass, GlassLayer)
    if (self.dock:GetAttribute("GlassLayer") == true) ~= (side == true) then
        self.dock:SetAttribute("GlassLayer", side == true)
        Theme.refreshGlass(self.dock)
    end
    if side then
        self.dock.Size = UDim2.fromOffset(SIDE_WIDTH, self.height - HEADER - 1 - FOOTER)
        self.dock.Position = UDim2.fromOffset(0, HEADER + 1)
    elseif self.dockSide == "Bottom" then
        self.dock.Size = UDim2.fromOffset(length, DOCK_WIDTH)
        self.dock.Position = UDim2.fromOffset(math.floor(x + (self.width - length) / 2 * s + 0.5), math.floor(y + (self.height + DOCK_GAP) * s + 0.5))
    else
        self.dock.Size = UDim2.fromOffset(DOCK_WIDTH, length)
        self.dock.Position = UDim2.fromOffset(math.floor(x + (self.width + DOCK_GAP) * s + 0.5), y)
    end
    self.dock.Visible = self.main.Visible and not self.folded and #self.Tabs > 0
    self.grip.Visible = not self.folded
    for _, tab in ipairs(self.Tabs) do for _, page in ipairs(tab.Pages) do page:_columns(self.width) end end
    -- (the page names, and the room the cards leave for their row: a dock moved off the sidebar brings the row back)
    self:_layoutBody()
    self:_updateLocation()
end

-- Width of the window frame: the page area, plus the sidebar when the tabs are in one.
function Window:_mainWidth()
    return self.width + (self.dockSide == "Side" and SIDE_WIDTH or 0)
end

-- The window with its dock: width and height (unscaled).
function Window:_extent()
    if self.dockSide == "Side" then return self:_mainWidth(), self.height end
    if self.dockSide == "Bottom" then
        return math.max(self.width, self.dockHeight or DOCK_TOP), self.height + DOCK_GAP + DOCK_WIDTH
    end
    return self.width + DOCK_GAP + DOCK_WIDTH, self.height
end

-- Window:SetDockSide("Right" | "Bottom" | "Side")
function Window:SetDockSide(side)
    side = (side == "Bottom" or side == "Side") and side or "Right"
    if side == self.dockSide then return end
    self.dockSide = side
    self:_layoutDock()
    self:_layout()
    self:_saveMemory()
end

-- Window:SetPageTabs("Header" | "Row" | "Sidebar")
function Window:SetPageTabs(mode)
    self.pageTabs = (mode == "Row" or mode == "Sidebar") and mode or "Header"
    self:_placePageTabs()
    self:_layoutBody()
    self:_layoutDock()
    self:_updateLocation()
end

-- The page names of the open tab: in the title row (PageTabs = "Header", when they fit) or the row over the cards.
local PAGE_GAP = 14
function Window:_pageTabWidths(tab)
    local widths, total = {}, 0
    for index, page in ipairs(tab.Pages) do
        widths[index] = Util.textWidth(page.Name, 11, Enum.Font.GothamMedium) + PAGE_GAP
        total = total + widths[index]
    end
    return widths, total
end
-- The Dashboard / Settings buttons in the header: on a header tab, unless the sidebar lists the tabs already.
function Window:_headerTabsShown(tab)
    return tab ~= nil and tab.Header == true and self.cfg.HeaderTabs ~= false and self.dockSide ~= "Side"
end
function Window:_placePageTabs()
    local holder, tab = self.stripHolder, self.current
    if not holder then return end
    local inHeader = false
    -- PageTabs = "Sidebar" needs the sidebar; with the dock elsewhere the names go to the header
    local inSidebar = self.pageTabs == "Sidebar" and self.dockSide == "Side"
    self.pagesInSidebar = inSidebar
    for _, other in ipairs(self.Tabs) do
        other.strip.Visible = not inSidebar and other == tab and #other.Pages > 1
    end
    -- (a header tab - Dashboard / Settings - has the header tabs up there: its pages keep the row. Not with the
    -- sidebar: it lists those tabs already, so the header has no tab buttons)
    local headerMode = self.pageTabs == "Header" or (self.pageTabs == "Sidebar" and not inSidebar)
    if headerMode and tab and #tab.Pages > 1 and not (self:_headerTabsShown(tab)) then
        local _, total = self:_pageTabWidths(tab)
        local room = self:_mainWidth() - (self.headerRight or 90) - 16 - self:_titleWidth() - 16
        inHeader = total <= room
    end
    self.pagesInHeader = inHeader
    for _, other in ipairs(self.Tabs) do
        local header = inHeader and other == tab
        local widths = header and self:_pageTabWidths(other) or nil
        -- the row over the cards: a segment box in the middle, like a card's Theme / Text / Style tabs
        local box = other.strip:FindFirstChild("Segment")
        if not box and not header then
            box = create("Frame", {
                Name = "Segment", BorderSizePixel = 0,
                Parent = other.strip,
            })
            corner(box, 8)
            Theme.bind(box, "BackgroundColor3", "input")
            Theme.bind(stroke(box), "Color", "line")
        end
        if box then box.Visible = not header end
        local x = header and 0 or 3
        for index, page in ipairs(other.Pages) do
            local button, underline = page.button, page.underline
            local selected = other.current == page
            if header then
                button.Parent = other.strip
                button.Position, button.Size = UDim2.fromOffset(x, 0), UDim2.fromOffset(widths[index], HEADER)
                button.TextSize = 11
                underline.Size = UDim2.new(1, -14, 0, 2)
                Theme.bind(underline, "BackgroundColor3", "heading")
                x = x + widths[index]
            else
                local width = math.ceil(Util.textWidth(page.Name, 10, Enum.Font.GothamMedium)) + 24
                button.Parent = box
                button.Position, button.Size = UDim2.fromOffset(x, 3), UDim2.fromOffset(width, 20)
                button.TextSize = 10
                x = x + width + 2
            end
            underline.Visible = selected and header
            button.BackgroundTransparency = (selected and not header) and 0 or 1
            Theme.bind(button, "TextColor3", selected and "heading" or "muted")
        end
        if box and not header then
            -- (centred by its left edge at half its width, rounded down: an odd width stays on whole pixels)
            box.Size = UDim2.fromOffset(x + 1, 26)
            box.Position = UDim2.new(0.5, -math.floor((x + 1) / 2), 0, 0)
        end
    end
    if inHeader then
        -- in the middle of the header; pushed aside when the title or the header buttons would be under it
        local _, total = self:_pageTabWidths(tab)
        local width = self:_mainWidth()
        local left, right = 16 + self:_titleWidth() + 16, width - (self.headerRight or 90)
        local centre = math.clamp(width / 2, left + total / 2, math.max(left + total / 2, right - total / 2))
        holder.Parent = self.main
        holder.AnchorPoint = Vector2.new(0.5, 0)
        holder.Position = UDim2.new(0.5, math.floor(centre - width / 2 + 0.5), 0, 0)
        holder.Size = UDim2.fromOffset(total, HEADER)
    else
        holder.Parent = self.body
        holder.AnchorPoint = Vector2.new(0, 0)
        holder.Position = UDim2.fromOffset(16, 6)
        holder.Size = UDim2.new(1, -32, 0, 26)
    end
end

-- Saves position (as a 0-1 fraction of the free screen space) and size; written at most twice a second.
function Window:_saveMemory()
    if self.cfg.SaveWindow == false or not self.alive then return end
    local viewport = Util.viewport()
    local s = self.scale.Scale
    local total, tall = self:_extent()
    local room = Vector2.new(math.max(1, viewport.X - total * s), math.max(1, viewport.Y - tall * s))
    self.memory.window = {
        x = math.clamp(self.topLeft.X / room.X, 0, 1), y = math.clamp(self.topLeft.Y / room.Y, 0, 1), w = self.width, h = self.height,
    }
    if self._memoryQueued then return end
    self._memoryQueued = true
    task.delay(0.5, function()
        self._memoryQueued = false
        if self.alive then self.Config:WriteMemory(self.memory) end
    end)
end

function Window:_beginDrag(input, move, finish)
    self._drag = { input = input, move = move, finish = finish }
end

function Window:_openPopup(frame, owner, onClose)
    if self._popup and self._popup.frame ~= frame then self:_closePopup() end
    local popup = { frame = frame, owner = owner, close = onClose }
    -- (the popup is placed on the screen layer where its owner was: the page scrolling under it, or the rows moving,
    -- left it floating away from its button - it closes instead)
    if typeof(owner) == "Instance" and owner:IsA("GuiObject") then
        local at = owner.AbsolutePosition
        popup.watch = owner:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
            if (owner.AbsolutePosition - at).Magnitude > 1 and self._popup == popup then self:_closePopup() end
        end)
    end
    self._popup = popup
end
function Window:_closePopup()
    local popup = self._popup
    self._popup = nil
    if not popup then return end
    if popup.watch then popup.watch:Disconnect() end
    Util.safe(popup.close)
end

-- Dock slots: drag handle, then one button per tab (37 px apart) with a divider before tabs marked Divider -
-- top to bottom (DockSide = "Right") or left to right ("Bottom"). `along` is the place on the dock's length.
function Window:_dockSpot(object, along, across)
    if self.dockSide == "Bottom" then object.Position = UDim2.fromOffset(along, across)
    else object.Position = UDim2.fromOffset(across, along) end
end
function Window:_dockLine(line, along)
    line.Size = self.dockSide == "Bottom" and UDim2.fromOffset(1, 22) or UDim2.fromOffset(22, 1)
    self:_dockSpot(line, along, 9)
end
function Window:_layoutDock()
    for _, divider in ipairs(self.dockDividers) do divider:Destroy() end
    self.dockDividers = {}
    for _, tab in ipairs(self.Tabs) do
        if tab._trunk then tab._trunk.Visible = false end
        for _, page in ipairs(tab.Pages) do
            if page._side then page._side.button.Visible, page._side.arm.Visible = false, false end
        end
    end
    if self.dockSide == "Side" then return self:_layoutSidebar() end
    self:_dockShape(false)
    local bottom = self.dockSide == "Bottom"
    self.dockGrip.Size = bottom and UDim2.fromOffset(28, 30) or UDim2.fromOffset(30, 28)
    self:_dockSpot(self.dockGrip, 6, 5)
    for index, bar in ipairs(self.dockGripBars) do
        bar.Position = UDim2.fromOffset(bottom and 8 or 9, (bottom and 10 or 9) + (index - 1) * 4)
    end
    local cursor = DOCK_TOP
    for _, tab in ipairs(self.Tabs) do
        if tab.Hidden then
            tab.button.Visible = false
        else
            tab.button.Visible = true
            if tab.Divider then
                local divider = create("Frame", { Name = "Divider", BorderSizePixel = 0, ZIndex = 42, Parent = self.dock })
                Theme.bind(divider, "BackgroundColor3", "line")
                self:_dockLine(divider, cursor + 1)
                self.dockDividers[#self.dockDividers + 1] = divider
                cursor = cursor + 8
            end
            tab.y = cursor
            tab.button.Parent = self.dock
            self:_dockSpot(tab.button, cursor, 5)
            if tab._shape then tab:_shape(false) end
            cursor = cursor + DOCK_STEP
        end
    end
    self.dockHeight = cursor + 8
end

-- The dock's frame: a floating rounded bar next to the window, or (sidebar) a flat panel inside it.
function Window:_dockShape(side)
    local parent = side and self.main or self.dockParent
    if self.dock.Parent ~= parent then self.dock.Parent = parent end
    if self.dockCorner then Util.setCornerRadius(self.dockCorner, side and 0 or windowRadius) end
    if self.dockStroke then self.dockStroke.Enabled = not side end
    self.sideLine.Visible = side
    self.sideList.Visible = side
    self.dockGrip.Visible = not side
    self.body.Position = UDim2.fromOffset(side and SIDE_WIDTH or 0, HEADER + 1)
    self.body.Size = UDim2.new(1, side and -SIDE_WIDTH or 0, 1, -(HEADER + 1 + FOOTER))
end

-- Sidebar (DockSide = "Side"): the tabs as full-width rows with their names, top to bottom.
function Window:_layoutSidebar()
    self:_dockShape(true)
    local list = self.sideList
    local cursor, openFrom, openTo = 10, nil, nil
    for _, tab in ipairs(self.Tabs) do
        if tab.Hidden then
            tab.button.Visible = false
        else
            tab.button.Visible = true
            if tab.Divider then
                local divider = create("Frame", { Name = "Divider", BorderSizePixel = 0, ZIndex = 42, Size = UDim2.fromOffset(SIDE_WIDTH - 28, 1), Position = UDim2.fromOffset(14, cursor + 2), Parent = list })
                Theme.bind(divider, "BackgroundColor3", "line")
                self.dockDividers[#self.dockDividers + 1] = divider
                cursor = cursor + 8
            end
            tab.y = cursor
            tab.button.Parent = list
            tab.button.Position = UDim2.fromOffset(8, cursor)
            if tab._shape then tab:_shape(true, SIDE_WIDTH - 16, SIDE_BUTTON) end
            if tab == self.current then openFrom = cursor end
            cursor = cursor + SIDE_STEP
            if self.pagesInSidebar and tab == self.current and #tab.Pages > 1 then cursor = self:_layoutSidePages(tab, cursor) end
            if tab == self.current then openTo = cursor end
        end
    end
    self.dockHeight = cursor + 8
    list.Size = UDim2.new(1, 0, 1, -(self._sideReserve or 0))
    list.CanvasSize = UDim2.fromOffset(0, cursor + 4)
    -- the open tab and its pages stay in view (scrolled as little as needed)
    local visible = self.height - HEADER - 1 - FOOTER - (self._sideReserve or 0)
    if openFrom and visible > 0 then
        local top = list.CanvasPosition.Y
        if openTo - top > visible then top = openTo - visible end
        if openFrom - 6 < top then top = openFrom - 6 end
        list.CanvasPosition = Vector2.new(0, math.max(0, math.min(top, cursor + 4 - visible)))
    end
end

-- PageTabs = "Sidebar": the open tab's pages under it, each on a short arm off a line down from the tab; the open
-- page boxed. Made the first time they are shown.
local PAGE_STEP, PAGE_HEIGHT, PAGE_LINE, PAGE_INDENT = 28, 26, 20, 32
function Window:_sidePage(page)
    if page._side then return page._side end
    local item = {}
    local button = create("TextButton", {
        Name = page.Name .. "Page", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1,
        ZIndex = 42, Visible = false, Parent = self.sideList,
    })
    Theme.bind(button, "BackgroundColor3", "dockSelected")
    corner(button, 7)
    local ring = stroke(button, nil, 0, 1)
    Theme.bind(ring, "Color", "line")
    local text = label(button, page.Name, 12, { Name = "Name", Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -14, 1, 0), ZIndex = 43 })
    local arm = create("Frame", { Name = "Arm", BorderSizePixel = 0, Size = UDim2.fromOffset(PAGE_INDENT - PAGE_LINE - 2, 1), ZIndex = 42, Visible = false, Parent = self.sideList })
    Theme.bind(arm, "BackgroundColor3", "line")
    item.button, item.label, item.ring, item.arm = button, text, ring, arm
    button.MouseEnter:Connect(function() item.hovered = true self:_paintSidePages(page.tab) end)
    button.MouseLeave:Connect(function() item.hovered = false self:_paintSidePages(page.tab) end)
    button.Activated:Connect(function(input)
        Util.ripple(button, input)
        if page.tab.current ~= page then require("sounds").Play("tab") end
        page:Select()
    end)
    page._side = item
    return item
end
function Window:_paintSidePages(tab)
    for _, page in ipairs(tab.Pages) do
        local item = page._side
        if item then
            local selected = tab.current == page
            item.button.BackgroundTransparency = selected and 0 or 1
            item.ring.Enabled = selected
            Theme.tweenTo(item.label, "TextColor3", (selected or item.hovered) and "heading" or "muted", 0.12)
        end
    end
end
function Window:_layoutSidePages(tab, cursor)
    local top = cursor - SIDE_STEP + SIDE_BUTTON -- (the line starts under the tab's row)
    local y = cursor
    for _, page in ipairs(tab.Pages) do
        local item = self:_sidePage(page)
        item.button.Position = UDim2.fromOffset(PAGE_INDENT, y)
        item.button.Size = UDim2.fromOffset(SIDE_WIDTH - 8 - PAGE_INDENT, PAGE_HEIGHT)
        item.arm.Position = UDim2.fromOffset(PAGE_LINE, y + PAGE_HEIGHT / 2)
        item.button.Visible, item.arm.Visible = true, true
        y = y + PAGE_STEP
    end
    local trunk = tab._trunk
    if not trunk then
        trunk = create("Frame", { Name = "PageLine", BorderSizePixel = 0, ZIndex = 42, Parent = self.sideList })
        Theme.bind(trunk, "BackgroundColor3", "line")
        tab._trunk = trunk
    end
    trunk.Position = UDim2.fromOffset(PAGE_LINE, top)
    trunk.Size = UDim2.fromOffset(1, y - PAGE_STEP + PAGE_HEIGHT / 2 - top + 1)
    trunk.Visible = true
    self:_paintSidePages(tab)
    return y + 4
end

-- Page area: below the strip (if the open tab has pages) and above the key hint bar (if there are hints).
function Window:_layoutBody()
    local tab = self.current
    self:_placePageTabs()
    local top = (tab and #tab.Pages > 1 and not self.pagesInHeader and not self.pagesInSidebar) and 38 or 6
    self.pages.Position = UDim2.fromOffset(0, top)
    self.pages.Size = UDim2.new(1, 0, 1, -top)
end

-- Header right side: the header tabs while one of them is open, otherwise "Tab › Page".
-- Width of the title row (logo, title, version badge, tags).
function Window:_titleWidth()
    local layout = self.titleRow and self.titleRow:FindFirstChildOfClass("UIListLayout")
    local ok, measured = pcall(function() return layout.AbsoluteContentSize.X end)
    if ok and type(measured) == "number" and measured > 0 then return measured / (self.scale and self.scale.Scale or 1) end
    -- (before the first layout pass: an estimate from the texts)
    local width = Util.textWidth(self.Title, 16, Enum.Font.GothamMedium) * 1.05
    if self.logo then width = width + 24 end
    if self.Version ~= "" then width = width + Util.textWidth(string.upper(self.Version), 8, Enum.Font.GothamBold) + 16 end
    for _, child in ipairs(self.titleRow and self.titleRow:GetChildren() or {}) do
        if child.Name == "Tag" and child.Visible then
            local text = child:FindFirstChild("Text")
            width = width + (text and Util.textWidth(text.Text, 8, Enum.Font.GothamBold) or 20) + 18
        end
    end
    return width
end

function Window:_updateLocation()
    local tab = self.current
    -- room between the title row and the header buttons
    local room = self:_mainWidth() - (self.headerRight or 90) - 16 - self:_titleWidth() - 16
    local tabsWidth = 0
    for _, item in ipairs(self._headerButtons or {}) do tabsWidth = tabsWidth + item.button.Size.X.Offset + 6 end
    self.headerTabs.Visible = self:_headerTabsShown(tab) and room >= tabsWidth
    for _, item in ipairs(self._headerButtons or {}) do
        local selected = item.tab == tab
        Theme.tweenTo(item.button, "TextColor3", selected and "heading" or "muted", 0.12)
        item.line.Visible = selected
    end
    if not tab then self.locationLabel.Text = "" return end
    local page = tab.current
    -- never wider than the free room (tags / long titles), and leave the middle to the header stats
    local share = math.floor(self:_mainWidth() * (self.monitorMode == "Header" and 0.25 or 0.45))
    local width = math.max(0, math.min(share, room))
    -- "Tab › Page" when it fits, else just the page (or tab) name, else nothing (no cut-off text)
    local label = self.locationLabel
    local full = (page and #tab.Pages > 1) and (tab.Title .. " › " .. page.Name) or tab.Title
    local short = (page and #tab.Pages > 1) and page.Name or tab.Title
    local function fits(text) return Util.textWidth(text, label.TextSize, label.Font) <= width end
    label.Text = fits(full) and full or short
    label.Visible = room >= 40 and fits(label.Text) and not self.headerTabs.Visible and not self.pagesInHeader
    label.Size = UDim2.fromOffset(width, 20)
end

function Window:_addHeaderTab(tab)
    local width = math.max(56, Util.textWidth(tab.Title, 11, Enum.Font.GothamMedium) + 14)
    local button = create("TextButton", {
        Name = tab.Title, Text = tab.Title, TextSize = 11, Font = Enum.Font.GothamMedium, AutoButtonColor = false,
        BackgroundTransparency = 1, Size = UDim2.fromOffset(width, HEADER), LayoutOrder = #(self._headerButtons or {}) + 1,
        Parent = self.headerTabs,
    })
    Theme.bind(button, "TextColor3", "muted")
    local line = create("Frame", { Name = "SelectionLine", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, -14, 0, 2), BorderSizePixel = 0, Visible = false, Parent = button })
    Theme.bind(line, "BackgroundColor3", "accent")
    button.Activated:Connect(function() tab:Select() end)
    self._headerButtons = self._headerButtons or {}
    table.insert(self._headerButtons, { tab = tab, button = button, line = line })
end

function Window:_dockTip(text, y)
    local s = self.scale.Scale
    if self.dockSide == "Side" then
        local origin = Util.screenPos(self.dock) -- (AbsolutePosition alone can be off by the top bar)
        self.tipText.Text = text
        self.tip.AnchorPoint = Vector2.new(0, 0)
        self.tip.Position = UDim2.fromOffset(origin.X + (SIDE_WIDTH + 8) * s, origin.Y + (y + 5) * s)
        self.tip.Visible = true
        return
    end
    local dockX = self.dock.Position.X.Offset
    local top = self.dock.Position.Y.Offset + (y + 5) * s
    self.tipText.Text = text
    if self.dockSide == "Bottom" then
        -- over the button
        self.tip.AnchorPoint = Vector2.new(0, 1)
        self.tip.Position = UDim2.fromOffset(dockX + (y - 2) * s, self.dock.Position.Y.Offset - 6)
    elseif dockX + (DOCK_WIDTH + 8) * s + 150 > Util.viewport().X then
        self.tip.AnchorPoint = Vector2.new(1, 0)
        self.tip.Position = UDim2.fromOffset(dockX - 8, top)
    else
        self.tip.AnchorPoint = Vector2.new(0, 0)
        self.tip.Position = UDim2.fromOffset(dockX + (DOCK_WIDTH + 8) * s, top)
    end
    self.tip.Visible = true
end
-- Tooltip next to the mouse (locked elements show why they are locked).
-- _tip(text, anchor): the tip bubble; with an anchor (a ? mark, an info icon) it sits right next to it - on its right,
-- level with it (on its left when the right has no room) - otherwise by the pointer.
Window.TipWidth = 220 -- a longer tip wraps onto more lines at this width
function Window:_tip(text, anchor)
    local viewport = Util.viewport()
    self.tipText.Text = tostring(text)
    local long = Util.textWidth(self.tipText.Text, self.tipText.TextSize, self.tipText.Font) + 16 > Window.TipWidth
    if long then
        self.tip.AutomaticSize, self.tip.Size = Enum.AutomaticSize.Y, UDim2.fromOffset(Window.TipWidth, 0)
        self.tipText.AutomaticSize, self.tipText.Size, self.tipText.TextWrapped = Enum.AutomaticSize.Y, UDim2.new(1, 0, 0, 0), true
        self._tipPad.PaddingTop, self._tipPad.PaddingBottom = UDim.new(0, 5), UDim.new(0, 5)
    else
        self.tip.AutomaticSize, self.tip.Size = Enum.AutomaticSize.X, UDim2.fromOffset(0, 22)
        self.tipText.AutomaticSize, self.tipText.Size, self.tipText.TextWrapped = Enum.AutomaticSize.X, UDim2.fromScale(0, 1), false
        self._tipPad.PaddingTop, self._tipPad.PaddingBottom = UDim.new(0, 0), UDim.new(0, 0)
    end
    if anchor and anchor.Parent and anchor.AbsoluteSize.X > 0 then
        local at, size = Util.screenPos(anchor), anchor.AbsoluteSize
        local width = long and Window.TipWidth or (Util.textWidth(self.tipText.Text, self.tipText.TextSize, self.tipText.Font) + 16)
        local right = at.X + size.X + 6 + width <= viewport.X
        self.tip.AnchorPoint = Vector2.new(right and 0 or 1, 0.5)
        self.tip.Position = UDim2.fromOffset(right and (at.X + size.X + 6) or (at.X - 6), at.Y + size.Y / 2)
    else
        local mouse = Services.UserInputService:GetMouseLocation()
        self.tip.AnchorPoint = Vector2.new(mouse.X > viewport.X - 220 and 1 or 0, 0)
        self.tip.Position = UDim2.fromOffset(mouse.X + (mouse.X > viewport.X - 220 and -12 or 14), math.min(mouse.Y + 14, viewport.Y - 30))
    end
    self.tip.Visible = true
    -- touch screens never send MouseLeave: the tip goes away by itself
    local token = {}
    self._tipToken = token
    task.delay(4, function() if self._tipToken == token and self.alive then self.tip.Visible = false end end)
end
function Window:_hideTip() self.tip.Visible = false end

function Window:_register(flag, element)
    if self.flags[flag] then Util.log("[qustah-ui-lib] duplicate flag: " .. tostring(flag)) end
    self.flags[flag] = element
    -- after the element finished building: record its default, apply a value loaded before it existed
    task.defer(function()
        if self.alive and self.flags[flag] == element then self.Config:_elementReady(flag, element) end
    end)
end
-- AutoFlags = true: elements without a Flag get "Tab.Card.Title" (a second one with the same name gets " 2").
function Window:_autoFlag(card, title)
    local parts = {}
    local tab = card.page and card.page.tab
    if tab and tab.Title then parts[#parts + 1] = tab.Title end
    if card.title then parts[#parts + 1] = card.title end
    parts[#parts + 1] = tostring(title)
    local flag = table.concat(parts, "."):gsub("[^%w_%.%- ]", "")
    local name, index = flag, 2
    while self.flags[name] or (self._autoNames and self._autoNames[name]) do name = flag .. " " .. index index = index + 1 end
    self._autoNames = self._autoNames or {}
    self._autoNames[name] = true
    return name
end

-- Window.Flags.Speed = 50 sets the element (UI and callback); Window.Flags.Speed reads the value; pairs() works.
-- Window:SetFlag(flag, value), :GetFlag(flag), :GetElement(flag)
function Window:_makeFlags()
    local window = self
    local function snapshot()
        local values = {}
        for flag in pairs(window.flags) do values[flag] = window.Lib.Flags[flag] end
        return values
    end
    self.Flags = setmetatable({}, {
        __index = function(_, flag) return window.Lib.Flags[flag] end,
        __newindex = function(_, flag, value) window:SetFlag(flag, value) end,
        __iter = function() return next, snapshot() end,
        __pairs = function() return next, snapshot() end,
    })
end
function Window:SetFlag(flag, value)
    if flag == nil then return false end
    local element = self.flags[flag]
    if element and element.Set then
        element:Set(value)
        return true
    end
    -- not built yet (or no element): applied when it is created, like a loaded profile
    self.Config.pending[flag] = value
    self.Lib.Flags[flag] = value
    self:_flagChanged(flag)
    return false
end
function Window:GetFlag(flag) return self.Lib.Flags[flag] end
-- A flag with no row in the menu: saved and loaded with profiles like any element, set with Window:SetFlag, and its
-- Callback runs on every change (not on creation). For values a script edits from its own controls.
--   Window:Value({ Flag = "esp_hpstyle", Default = "Smooth", Callback = function(value) end })
function Window:Value(cfg)
    local window = self
    local element = { Kind = "Value", Flag = cfg.Flag, Value = cfg.Default }
    function element:Set(value, silent)
        local changed = self.Value ~= value
        self.Value = value
        window.Lib.Flags[self.Flag] = value
        if changed then window:_flagChanged(self.Flag) end
        if changed and not silent and cfg.Callback then window:_safe("Value " .. tostring(self.Flag), cfg.Callback, value) end
        return self
    end
    function element:Get() return self.Value end
    function element:_save() return self.Value end
    function element:_load(value) self:Set(value) end
    window.Lib.Flags[cfg.Flag] = cfg.Default
    self:_register(cfg.Flag, element)
    return element
end
function Window:GetElement(flag) return self.flags[flag] end

-- A flag changed: elements / cards with DependsOn re-check (watchers whose object is gone drop out).
function Window:_flagChanged()
    local list = self._dependents
    if not list or self._checkingDependents then return end
    self._checkingDependents = true -- (a dependent locking an element must not re-enter)
    for index = #list, 1, -1 do
        local ok, keep = pcall(list[index])
        if ok and keep == false then table.remove(list, index) end
    end
    self._checkingDependents = false
end

function Window:_bind(element, key)
    self.binds[element] = key
    -- one check for all bind changes in this frame
    if not self._keyCheckQueued then
        self._keyCheckQueued = true
        task.defer(function()
            self._keyCheckQueued = false
            if self.alive ~= false then self:_checkKeys() end
        end)
    end
end

-- Key conflicts: two binds (toggles, buttons, keybinds, key hints) on the same key - or one on the menu key - are
-- marked on each element (yellow key tag, "Key also used by ..." on hover). A conflict made after the start also
-- gets a notification. Window:GetKeyConflicts() -> { [keyName] = { titles } }.
function Window:_checkKeys()
    local groups = {}
    for element, key in pairs(self.binds) do
        if element.Row and not element.Row.Parent then
            self.binds[element] = nil
        elseif key ~= nil and not (element.Chord and element.Chord[1] ~= nil)
            and not (type(element.Flag) == "string" and element.Flag:sub(1, 2) == "__") then -- (Settings' own "Menu key" is the menu key)
            groups[key] = groups[key] or {}
            table.insert(groups[key], element)
        end
    end
    local conflicts, seen = {}, {}
    for key, list in pairs(groups) do
        local menu = key == self.key
        if #list > 1 or menu then
            local names = {}
            for _, element in ipairs(list) do names[#names + 1] = tostring(element.Title or element.Type or "Key") end
            if menu then names[#names + 1] = "Menu" end
            table.sort(names)
            conflicts[Util.keyName(key)] = names
            for _, element in ipairs(list) do
                local others = {}
                local own = tostring(element.Title or element.Type or "Key")
                local skipped = false
                for _, name in ipairs(names) do
                    if name == own and not skipped then skipped = true else others[#others + 1] = name end
                end
                seen[element] = true
                if element._setConflict then pcall(element._setConflict, element, others) end
            end
        end
    end
    for element in pairs(self.binds) do
        if not seen[element] and element.KeyConflict and element._setConflict then pcall(element._setConflict, element, nil) end
    end
    -- tell about new conflicts (not the ones the script starts with)
    local before = self._keyConflicts or {}
    if self._keysSettled then
        for keyName, names in pairs(conflicts) do
            if not before[keyName] or #before[keyName] < #names then
                self:Notify({ Title = "Key conflict", Content = keyName .. " is used by " .. table.concat(names, " and "), Icon = "triangle-alert", Color = "warning", History = false })
            end
        end
    end
    self._keyConflicts = conflicts
end
function Window:GetKeyConflicts() return self._keyConflicts or {} end

-- A switch flipped with its key while the menu is hidden shows a short pill at the top of the screen: a dot in the
-- theme's live colour and the switch's name, with an ON badge while on (off: a grey dot, the name and no badge). Its corners follow Settings ›
-- Style › Corners. A new press replaces the one on screen.
function Window:_keyPill(title, on)
    local pill = self._keyPillFrame
    if not pill or not pill.Parent then
        pill = create("Frame", { Name = "KeyPill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58),
            Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0, Visible = false, ZIndex = 320, Parent = self.gui })
        Theme.bind(pill, "BackgroundColor3", "card")
        Util.corner(pill, 9)
        Theme.bind(Util.stroke(pill), "Color", "line")
        Util.padding(pill, 14, 8, 0, 0)
        Util.list(pill, 10, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
        local dot = create("Frame", { Name = "Dot", Size = UDim2.fromOffset(8, 8), BorderSizePixel = 0, LayoutOrder = 1, ZIndex = 321, Parent = pill })
        Util.corner(dot, 4)
        local name = Util.label(pill, "", 11, { Name = "Title", Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X,
            TextTruncate = Enum.TextTruncate.None, LayoutOrder = 2, ZIndex = 321 })
        Theme.bind(name, "TextColor3", "heading")
        local badge = create("Frame", { Name = "Badge", Size = UDim2.fromOffset(40, 20), BorderSizePixel = 0, LayoutOrder = 3, ZIndex = 321, Parent = pill })
        Util.corner(badge, 6)
        Util.label(badge, "", 9, { Name = "State", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center,
            Font = Enum.Font.GothamBold, ZIndex = 322 })
        self._keyPillFrame = pill
    end
    local badge = pill.Badge
    pill.Title.Text = tostring(title or "")
    badge.State.Text = "ON"
    badge.Visible = on
    Theme.bind(pill.Dot, "BackgroundColor3", on and "live" or "buttonEdge")
    Theme.bind(badge, "BackgroundColor3", on and "live" or "input")
    badge.BackgroundTransparency = on and 0.8 or 0
    badge:SetAttribute("QRestBackgroundTransparency", badge.BackgroundTransparency)
    Theme.bind(badge.State, "TextColor3", on and "live" or "muted")
    local shown = pill.Visible
    pill.Visible = true
    Util.fadeTree(pill, 0.15, 0, not shown)
    local token = {}
    self._keyPillToken = token
    task.delay(1.6, function()
        if self._keyPillToken ~= token or not pill.Parent then return end
        Util.fadeTree(pill, 0.25, 1)
        task.delay(0.3, function() if self._keyPillToken == token then pill.Visible = false end end)
    end)
end

-- A key picked for `element` that something else already uses is refused: the old key stays and a notification says
-- who has it. `menu` = the pick is for the menu key itself. Returns true when refused.
function Window:_refuseKey(key, element, menu)
    if key == nil or key == Enum.KeyCode.Escape or key == Enum.KeyCode.Backspace then return false end
    local users = {}
    if not menu and key == self.key then users[#users + 1] = "Menu" end
    for other, bound in pairs(self.binds) do
        if other ~= element and bound == key and not (other.Row and not other.Row.Parent)
            and not (other.Chord and other.Chord[1] ~= nil)
            and not (type(other.Flag) == "string" and other.Flag:sub(1, 2) == "__") then
            users[#users + 1] = tostring(other.Title or other.Type or "Key")
        end
    end
    if #users == 0 then return false end
    table.sort(users)
    self:Notify({ Title = "Key in use", Content = Util.keyName(key) .. " is already used by " .. table.concat(users, " and "),
        Icon = "triangle-alert", Color = "warning", History = false })
    return true
end

-------------------------------------------------------------------------------- public API
function Window:Tab(cfg)
    if type(cfg) == "string" then cfg = { Title = cfg } end
    local tab = Tab.new(self, cfg or {})
    self.Tabs[#self.Tabs + 1] = tab
    if tab.Header then self:_addHeaderTab(tab) end
    self:_layoutDock()
    self:_layout()
    if not self.current then tab:Select() end
    return tab
end

function Window:SetVisible(visible)
    self.visible = visible
    self:_closePopup()
    if not visible and self._dialog then self._dialog:Close() end
    self:_hideTip()
    -- (shown and hidden at once: a fade put the whole menu - thousands of objects - into a CanvasGroup and back on
    -- every toggle, a visible hitch in game)
    if visible then
        self.main.Visible = true
        self:_layout() -- (the dock shows again here, unless folded or without tabs)
    else
        self._drag = nil
        self.main.Visible = false
        self.dock.Visible = false
    end
end
function Window:Toggle() self:SetVisible(not self.visible) end

-- Window:SetUIScale(1.1): the whole menu bigger / smaller (0.6 - 1.5); remembered on this PC.
function Window:SetUIScale(value)
    -- (in 5 % steps, like the fitted scale: see _layout)
    value = math.clamp(math.floor((tonumber(value) or 1) * 20 + 0.5) / 20, 0.6, 1.5)
    if self.cfg and self.cfg.UIScale == false then value = 1 end
    self.uiScale = value
    self:_closePopup()
    self:_layout()
    if self.memory then
        self.memory.uiScale = value ~= 1 and value or nil
        self:_saveMemory()
    end
end
function Window:GetUIScale() return self.uiScale or 1 end

function Window:Minimize()
    self.folded = not self.folded
    self:_closePopup()
    self.body.Visible = not self.folded
    self.footer.Visible = not self.folded
    self:_layout()
end

-- Window:KeyHint({ Title = "ESP / SILENT AIM", Key = Enum.KeyCode.KeypadEight, Side = "Left" | "Right",
--                  Pressed = function(key) end, Callback = function(newKey) end, Flag, ListTitle = "ESP / Silent Aim" })
-- (ListTitle: its name in Settings › Keys, when the caption is shouted)
-- A key badge with a caption above the footer; click the badge to rebind (Backspace clears, Escape cancels).
function Window:KeyHint(cfg)
    cfg = cfg or {}
    local right = cfg.Side == "Right"
    local group = create("Frame", {
        Name = tostring(cfg.Title or "Hint"), BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 26), LayoutOrder = #self.hints + 1, Parent = right and self.hintRight or self.hintLeft,
    })
    Util.list(group, 6, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
    -- [KEY] Caption: a small key cap, then its caption
    local badge = create("TextButton", {
        Name = "Key", AutoButtonColor = false, BorderSizePixel = 0, Text = "", TextSize = 9,
        Font = Enum.Font.GothamMedium, Size = UDim2.fromOffset(40, 18), LayoutOrder = 1, Parent = group,
    })
    Theme.bind(badge, "TextColor3", "text")
    Theme.bind(badge, "BackgroundColor3", "input")
    corner(badge, 5)
    local outline = stroke(badge, nil, 0.3)
    Theme.bind(outline, "Color", "buttonEdge")
    local caption = label(group, tostring(cfg.Title or ""), 10, { Name = "Caption", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), LayoutOrder = 2, TextTruncate = Enum.TextTruncate.None })
    Theme.bind(caption, "TextColor3", "muted")

    local window = self
    local hint = { Type = "KeyHint", Title = cfg.Title, ListTitle = cfg.ListTitle, Row = group, Flag = cfg.Flag }
    local function show(text)
        badge.Text = text
        badge.Size = UDim2.fromOffset(math.max(28, Util.textWidth(text, 9, Enum.Font.GothamMedium) + 12), 18)
    end
    Util.onTextMetrics(badge, function() show(badge.Text) end)
    function hint:Set(key, silent)
        key = Util.toKey(key)
        if cfg.Menu and not key then key = window.key end
        self.Value = key
        show(Util.keyName(key))
        if not cfg.Menu then window:_bind(self, key) end
        if self.Flag then window.Lib.Flags[self.Flag] = key window:_flagChanged(self.Flag) end
        if not silent then window:_safe(tostring(cfg.Title or "Key"), cfg.Callback, key) end
    end
    function hint:Get() return self.Value end
    function hint:SetTitle(text) caption.Text = tostring(text) end
    function hint:_onBind() window:_safe(tostring(cfg.Title or "Key"), cfg.Pressed, self.Value) end
    function hint:_setConflict(others)
        local on = others ~= nil and #others > 0
        self.KeyConflict = on and others or nil
        Theme.bind(badge, "TextColor3", on and "warning" or "text")
        Theme.bind(outline, "Color", on and "warning" or "line")
    end
    function hint:_save() return self.Value and self.Value.Name or "None" end
    function hint:_load(value) self:Set(value) end
    badge.MouseEnter:Connect(function() Util.tween(outline, 0.12, { Transparency = 0 }) end)
    badge.MouseLeave:Connect(function() Util.tween(outline, 0.12, { Transparency = 0.3 }) end)
    badge.Activated:Connect(function()
        show("...")
        window._capture = function(key)
            -- Escape cancels; another hint can't take the menu key
            if key == Enum.KeyCode.Escape or window:_refuseKey(key, hint, cfg.Menu) then hint:Set(hint.Value, true)
            elseif key == Enum.KeyCode.Backspace and not cfg.Menu then hint:Set(nil)
            else hint:Set(key) end
        end
    end)
    if cfg.Flag then self:_register(cfg.Flag, hint) end
    self.hints[#self.hints + 1] = hint
    self.hintBar.Visible = true
    self:_layoutBody()
    hint:Set(cfg.Key, true)
    return hint
end

-- Changes the menu key everywhere (menu key hint, Settings tab).
-- Builds every lazy tab now (before a full profile export, for example).
function Window:BuildAll()
    for _, tab in ipairs(self.Tabs) do if tab._build then tab:Build() end end
end

function Window:SetToggleKey(key)
    key = Util.toKey(key)
    if not key then -- the menu always needs a key: put the current one back on every display
        if self.menuHint then self.menuHint:Set(self.key, true) end
        for _, listener in ipairs(self._menuListeners or {}) do Util.safe(listener, self.key) end
        return
    end
    self.key = key
    task.defer(function() if self.alive then self:_checkKeys() end end)
    if self.menuHint and self.menuHint.Value ~= key then self.menuHint:Set(key, true) end
    for _, listener in ipairs(self._menuListeners or {}) do Util.safe(listener, key) end
end
function Window:SetFooter(text) self.footerText.Text = tostring(text or "") end
function Window:Notify(cfg) return self.Lib:Notify(cfg) end
function Window:Toast(cfg) return self.Lib:Toast(cfg) end
function Window:SelectTab(target)
    for _, tab in ipairs(self.Tabs) do
        if tab == target or tab.Title == target then tab:Select() return tab end
    end
end

function Window:Destroy()
    if not self.alive then return end
    -- a window save still waiting (it waits half a second) is written now, or it would be lost
    if self._memoryQueued and self.cfg.SaveWindow ~= false then
        self._memoryQueued = false
        pcall(function() self.Config:WriteMemory(self.memory) end)
    end
    self.alive = false
    self._drag, self._capture = nil, nil
    self.maid:clean()
    local env = (getgenv and getgenv()) or _G
    if env.__QustahUIWindows and env.__QustahUIWindows[self.Title] == self then env.__QustahUIWindows[self.Title] = nil end
    for index, window in ipairs(self.Lib.Windows) do
        if window == self then table.remove(self.Lib.Windows, index) break end
    end
    -- the last window gone: the library's shared parts go too (toasts, the FPS sampler, the shine loop)
    if #self.Lib.Windows == 0 then self.Lib.maid:clean() end
    Util.safe(self.cfg.OnClose)
end

return Window
