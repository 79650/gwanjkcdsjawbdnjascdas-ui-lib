-- Pages and tabs of the window: a tab is a dock icon with one or more pages (a strip switches them when there are
-- two or more); a page scrolls and lays its cards out in two columns (one below NARROW px). Used by window.lua.
local Util = require("util")
local Theme = require("theme")
local Card = require("card")
local Icons = require("icons")

local create, corner, stroke, label, tween = Util.create, Util.corner, Util.stroke, Util.label, Util.tween

local DOCK_BUTTON, DOCK_TOP = 30, 42
local NARROW = 470 -- below this width the two card columns stack

local Tab = {}
Tab.__index = Tab
local Page = {}
Page.__index = Page

-------------------------------------------------------------------------------- Page
function Page.new(tab, name, cfg)
    local window = tab.window
    local self = setmetatable({ tab = tab, window = window, Name = name, cfg = cfg or {}, cards = 0, order = 0 }, Page)
    local frame = create("ScrollingFrame", {
        Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 2, ScrollBarImageTransparency = 0.4, ElasticBehavior = Enum.ElasticBehavior.Never,
        VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, Visible = false, Parent = window.pages,
    })
    Theme.bind(frame, "ScrollBarImageColor3", "muted")
    Util.fadeScrollbar(frame, 0.4)
    -- Margins come from the content frame's position / size, not from a UIPadding on the ScrollingFrame:
    -- Roblox sizes scale children of a padded ScrollingFrame from the unpadded width, which pushed the right
    -- column past the window edge.
    local content = create("Frame", {
        Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 2), Size = UDim2.new(1, -30, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, Parent = frame,
    })
    Util.list(content, 10)
    Util.padding(content, 0, 0, 0, 14)
    Util.fitCanvas(frame, content)
    -- full-width cards (Card({ Wide = true })) above the two columns
    local wide = create("Frame", { Name = "Wide", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = content })
    Util.list(wide, 10)
    local holder = create("Frame", {
        Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 2, Parent = content,
    })
    self.layout = Util.list(holder, 10, Enum.FillDirection.Horizontal)
    local function column(name, order)
        local object = create("Frame", {
            Name = name, BackgroundTransparency = 1, Size = UDim2.new(0.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = order, Parent = holder,
        })
        Util.list(object, 10)
        return object
    end
    -- Wide = "Bottom": full-width cards under the two columns
    local wideBottom = create("Frame", { Name = "WideBottom", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, Parent = content })
    Util.list(wideBottom, 10)
    self.frame, self.wide, self.left, self.right = frame, wide, column("Left", 1), column("Right", 2)
    self.wideBottom = wideBottom
    -- (an empty one is hidden: it would still take a gap of the list, so the first cards sat 10 px lower on a page
    -- without full-width cards than on one with them)
    local function filled(object)
        for _, child in ipairs(object:GetChildren()) do
            if child:IsA("GuiObject") then return true end
        end
        return false
    end
    local function refresh()
        wide.Visible = filled(wide)
        wideBottom.Visible = filled(wideBottom)
        holder.Visible = filled(self.left) or filled(self.right)
    end
    for _, object in ipairs({ wide, wideBottom, self.left, self.right }) do
        object.ChildAdded:Connect(refresh)
        object.ChildRemoved:Connect(refresh)
    end
    refresh()
    self.content = content
    self._cardOf, self._fitted = {}, {}
    -- the two columns end on the same line whenever a Wide = "Bottom" card sits under them (see _balance)
    local queued = false
    local function queue()
        if queued then return end
        queued = true
        task.defer(function() queued = false self:_balance() end)
    end
    self._queueBalance = queue
    for _, holderFrame in ipairs({ self.left, self.right, wideBottom }) do
        local list = holderFrame:FindFirstChildOfClass("UIListLayout")
        if list then list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(queue) end
        holderFrame.ChildAdded:Connect(queue)
        holderFrame.ChildRemoved:Connect(queue)
    end
    self.layout:GetPropertyChangedSignal("FillDirection"):Connect(queue)
    if self.cfg.Warning then task.defer(function() self:Warning(self.cfg.Warning) end) end

    -- soft fades at the top / bottom edge while there is more to scroll that way
    local function fade(top)
        local object = create("Frame", {
            Name = top and "FadeTop" or "FadeBottom", AnchorPoint = Vector2.new(0, top and 0 or 1),
            Position = UDim2.new(0, 0, top and 0 or 1, 0), Size = UDim2.new(1, -4, 0, 18), BorderSizePixel = 0,
            Visible = false, ZIndex = 20, Active = false, Parent = window.pages,
        })
        Theme.bind(object, "BackgroundColor3", "base")
        create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(top and 0 or 1, top and 1 or 0), Parent = object })
        return object
    end
    local fadeTop, fadeBottom = fade(true), fade(false)
    local function refreshFades()
        local shown = frame.Visible
        local scrolled = frame.CanvasPosition.Y
        local hidden = frame.AbsoluteCanvasSize.Y - frame.AbsoluteWindowSize.Y - scrolled
        fadeTop.Visible = shown and scrolled > 2
        fadeBottom.Visible = shown and hidden > 2
    end
    for _, property in ipairs({ "CanvasPosition", "AbsoluteCanvasSize", "AbsoluteWindowSize", "Visible" }) do
        frame:GetPropertyChangedSignal(property):Connect(refreshFades)
    end

    -- strip button (shown when the tab has more than one page)
    local button = create("TextButton", {
        Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Text = name, TextSize = 10, Font = Enum.Font.GothamMedium,
        AutoButtonColor = false, Parent = tab.strip,
    })
    corner(button, 6) -- (the open page's fill in the row's segment box)
    Theme.bind(button, "BackgroundColor3", "selected")
    Theme.bind(button, "TextColor3", "muted")
    local underline = create("Frame", {
        Name = "Underline", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0),
        Size = UDim2.fromOffset(math.max(12, Util.textWidth(name, 10, Enum.Font.GothamMedium)), 1),
        BorderSizePixel = 0, Visible = false, Parent = button,
    })
    Theme.bind(underline, "BackgroundColor3", "accent")
    self.button, self.underline = button, underline
    button.MouseEnter:Connect(function() if tab.current ~= self then Theme.tweenTo(button, "TextColor3", "heading", 0.12) end end)
    button.MouseLeave:Connect(function()
        if tab.current ~= self then Theme.tweenTo(button, "TextColor3", "muted", 0.12) end
    end)
    button.Activated:Connect(function(input) Util.ripple(button, input) self:Select() end)
    self:_columns(window.width)
    return self
end

-- Two columns side by side, or stacked when the window is narrow / the page asked for one column.
function Page:_columns(width)
    local single = self.cfg.Columns == 1 or width < NARROW
    self.layout.FillDirection = single and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
    local size = single and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -5, 0, 0)
    self.left.Size, self.right.Size = size, size
end

-- Page:Card({ Title = "General", Side = "Left" | "Right", Wide = true }) - without Side the cards alternate
-- left / right; Wide cards span both columns and sit above them (Wide = "Bottom": under them).
-- page:Warning("These features can get you banned", { Title = "Risky", Icon = "triangle-alert", Level = "warning" | "danger" | "info" })
-- A banner at the top of the page. Returns { SetText, SetVisible, Frame }. Tab:Page(name, { Warning = "..." }) too.
function Page:Warning(text, opts)
    opts = opts or {}
    local level = opts.Level or "warning"
    local role = level == "info" and "accent" or level
    local banner = create("Frame", { Name = "Warning", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, LayoutOrder = 0, Parent = self.content })
    Theme.bind(banner, "BackgroundColor3", role)
    banner.BackgroundTransparency = 0.88
    corner(banner, 8)
    local edge = stroke(banner)
    Theme.bind(edge, "Color", role)
    edge.Transparency = 0.55
    Util.padding(banner, 12, 12, 9, 9)
    local Icons = require("icons")
    local icon = Icons.themed(banner, opts.Icon or (level == "info" and "info" or "triangle-alert"), 14, role, { Name = "BannerIcon", Position = UDim2.fromOffset(0, 1) })
    -- text column right of the icon
    local column = create("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(icon and 26 or 0, 0), Size = UDim2.new(1, icon and -26 or 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = banner })
    Util.list(column, 2)
    local title
    if opts.Title then
        title = label(column, tostring(opts.Title), 11, { Name = "Title", Size = UDim2.new(1, 0, 0, 16), Font = Enum.Font.GothamMedium, LayoutOrder = 1 })
        Theme.bind(title, "TextColor3", role)
    end
    local body = label(column, tostring(text or ""), 10, {
        Name = "Text", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        TextTruncate = Enum.TextTruncate.None, RichText = true, LayoutOrder = 2,
    })
    Theme.bind(body, "TextColor3", "heading")
    local handle = { Frame = banner, Icon = icon }
    function handle:SetText(value) body.Text = tostring(value) end
    function handle:SetVisible(visible) banner.Visible = visible ~= false end
    return handle
end

function Page:Card(cfg)
    cfg = cfg or {}
    self.cards = self.cards + 1
    local side = cfg.Side
    if self.cfg.Columns == 1 then side = "Left" end
    if side ~= "Left" and side ~= "Right" then side = (self.cards % 2 == 1) and "Left" or "Right" end
    self.order = self.order + 1
    local card
    if cfg.Wide then
        self.cards = self.cards - 1 -- a wide card does not take a turn in the left / right alternation
        card = Card.new(self, cfg.Wide == "Bottom" and self.wideBottom or self.wide, cfg, self.order)
    else
        card = Card.new(self, side == "Right" and self.right or self.left, cfg, self.order)
    end
    self._cardOf[card.frame] = card
    -- (a card shown, hidden, folded or changing height re-checks the columns)
    card.frame:GetPropertyChangedSignal("Visible"):Connect(self._queueBalance)
    card.frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(self._queueBalance)
    return card
end

----- Column balance -----
-- Heights are summed from each card's own children (padding, rows, gaps), never from the laid-out sizes that include
-- the spacers this sets, so the result does not depend on a spacer's last value and settles at once.
local SPACER = "BalanceSpacer"

function Page:_cardHeight(frame)
    local scale = self.window.scale and self.window.scale.Scale or 1
    local padding = frame:FindFirstChildOfClass("UIPadding")
    local layout = frame:FindFirstChildOfClass("UIListLayout")
    local gap = layout and layout.Padding.Offset or 0
    local total, count = 0, 0
    for _, child in ipairs(frame:GetChildren()) do
        if child:IsA("GuiObject") and child.Visible and child.Name ~= SPACER then
            -- (a fixed-height child counts at its set height, which is current even before the layout catches up)
            local fixed = child.AutomaticSize == Enum.AutomaticSize.None and child.Size.Y.Scale == 0
            local height = fixed and child.Size.Y.Offset or child.AbsoluteSize.Y / scale
            total = total + height
            count = count + 1
        end
    end
    if padding then total = total + padding.PaddingTop.Offset + padding.PaddingBottom.Offset end
    return total + math.max(0, count - 1) * gap
end

-- a column's height without balance spacers
function Page:_columnHeight(column)
    local layout = column:FindFirstChildOfClass("UIListLayout")
    local gap = layout and layout.Padding.Offset or 10
    local total, count = 0, 0
    for _, child in ipairs(column:GetChildren()) do
        if child:IsA("GuiObject") and child.Visible then
            total = total + self:_cardHeight(child)
            count = count + 1
        end
    end
    return total + math.max(0, count - 1) * gap
end

local function lastShown(holder)
    local best
    for _, child in ipairs(holder:GetChildren()) do
        if child:IsA("GuiObject") and child.Visible and (not best or child.LayoutOrder >= best.LayoutOrder) then best = child end
    end
    return best
end

-- FitHeight boxes first (they set a column's height), then the shorter column's last card grows to the other's
-- bottom line when a Wide = "Bottom" card is shown under the columns (Page cfg Balance = false turns this off).
function Page:_balance()
    if self._balancing or not self.frame.Parent then return end
    self._balancing = true
    local ok, err = pcall(function()
        local split = self.layout.FillDirection == Enum.FillDirection.Horizontal
        for object, fit in pairs(self._fitted) do
            if object.Parent then fit() else self._fitted[object] = nil end
        end
        local want = {}
        if split and self.cfg.Balance ~= false and lastShown(self.wideBottom) then
            local leftLast, rightLast = lastShown(self.left), lastShown(self.right)
            if leftLast and rightLast then
                local leftHeight, rightHeight = self:_columnHeight(self.left), self:_columnHeight(self.right)
                local short = leftHeight < rightHeight and leftLast or rightLast
                local card = self._cardOf[short]
                local layout = short:FindFirstChildOfClass("UIListLayout")
                local extra = math.floor(math.abs(leftHeight - rightHeight) - (layout and layout.Padding.Offset or 4))
                if extra > 0 and not (card and card.Collapsed) then want[short] = extra end
            end
        end
        for _, column in ipairs({ self.left, self.right }) do
            for _, frame in ipairs(column:GetChildren()) do
                if frame:IsA("GuiObject") then
                    local spacer = frame:FindFirstChild(SPACER)
                    local extra = want[frame]
                    if extra and not spacer then
                        spacer = create("Frame", { Name = SPACER, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = 2e6, Visible = false, Parent = frame })
                    end
                    if spacer then
                        local size = UDim2.new(1, 0, 0, extra or 0)
                        if spacer.Size ~= size then spacer.Size = size end
                        if spacer.Visible ~= (extra ~= nil) then spacer.Visible = extra ~= nil end
                    end
                end
            end
        end
    end)
    self._balancing = false
    if not ok then warn("[Qustah] column balance: " .. tostring(err)) end
end

-- page:FitHeight(card, box, { Min = 110, Max = 600 }): `box` (a frame or ScrollingFrame placed directly in the card)
-- gets the height that makes the card's column end on the same line as the other column, so a long list scrolls
-- inside its card instead of stretching the page. One column (narrow window): Min, or Fallback when given.
function Page:FitHeight(card, box, opts)
    opts = opts or {}
    local min, max = tonumber(opts.Min) or 80, tonumber(opts.Max) or 2000
    local function fit()
        local own = card.frame.Parent
        local other = own == self.left and self.right or own == self.right and self.left or nil
        local split = self.layout.FillDirection == Enum.FillDirection.Horizontal
        local height
        if other and split and lastShown(other) then
            local current = box.Size.Y.Offset
            local rest = self:_columnHeight(own) - current
            height = self:_columnHeight(other) - rest
        else
            height = tonumber(opts.Fallback) or min
        end
        height = math.floor(math.clamp(height, min, max))
        if box.Size.Y.Offset ~= height then box.Size = UDim2.new(box.Size.X.Scale, box.Size.X.Offset, 0, height) end
    end
    box.AutomaticSize = Enum.AutomaticSize.None
    self._fitted[box] = fit
    for _, object in ipairs({ self.frame }) do object:GetPropertyChangedSignal("AbsoluteSize"):Connect(self._queueBalance) end
    self._queueBalance()
    return function() self._queueBalance() end
end

-- page:MatchHeights(cardA, cardB, ...): side-by-side cards grow to the tallest one (an empty spacer goes under the
-- shorter ones' last element), and follow when any of them changes height.
function Page:MatchHeights(...)
    local cards = { ... }
    local spacers = {}
    for index, card in ipairs(cards) do
        spacers[index] = create("Frame", { Name = "MatchSpacer", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = 1e6, Visible = false, Parent = card.frame })
    end
    local busy = false
    -- the card's own height without the spacer: its other children summed (not the list's content size, which
    -- can still include the spacer's last height for a frame and would make the spacer grow on itself)
    local function natural(card, spacer)
        local scale = self.window.scale and self.window.scale.Scale or 1
        local layout = card.frame:FindFirstChildOfClass("UIListLayout")
        local gap = layout and layout.Padding.Offset or 4
        local content, count = 0, 0
        -- (an AutomaticSize child not measured yet: the tallest of its own children)
        local function tall(object)
            local y = object.AbsoluteSize.Y / scale
            if y > 0 or object.AutomaticSize == Enum.AutomaticSize.None then return y end
            for _, inner in ipairs(object:GetChildren()) do
                if inner:IsA("GuiObject") and inner.Visible then y = math.max(y, tall(inner)) end
            end
            return y
        end
        for _, child in ipairs(card.frame:GetChildren()) do
            if child:IsA("GuiObject") and child.Visible and child ~= spacer then
                content = content + tall(child)
                count = count + 1
            end
        end
        return content + math.max(0, count - 1) * gap
    end
    local function apply()
        if busy then return end
        busy = true
        local heights, tallest = {}, 0
        for index, card in ipairs(cards) do
            heights[index] = (card.frame.Visible and not card.Collapsed) and natural(card, spacers[index]) or 0
            tallest = math.max(tallest, heights[index])
        end
        for index, card in ipairs(cards) do
            local extra = math.floor(tallest - heights[index] - 4) -- (the spacer brings one list gap with it)
            local show = card.frame.Visible and not card.Collapsed and extra > 0
            spacers[index].Visible = show
            spacers[index].Size = UDim2.new(1, 0, 0, show and extra or 0)
        end
        busy = false
    end
    for _, card in ipairs(cards) do
        local layout = card.frame:FindFirstChildOfClass("UIListLayout")
        if layout then layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() task.defer(apply) end) end
        card.frame:GetPropertyChangedSignal("Visible"):Connect(function() task.defer(apply) end)
        card.frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.defer(apply) end)
    end
    task.defer(apply)
    return apply
end

-- page:FillColumn(card): the card grows (empty space at its bottom) until its column ends on the same line as the
-- other column, so a Wide = "Bottom" card under them starts right after both. Returns the re-check function.
function Page:FillColumn(card)
    local own = card.frame.Parent
    local other = own == self.left and self.right or self.left
    local spacer = create("Frame", { Name = "FillSpacer", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = 1e6, Visible = false, Parent = card.frame })
    local busy = false
    local function height(column)
        local scale = self.window.scale and self.window.scale.Scale or 1
        local layout = column:FindFirstChildOfClass("UIListLayout")
        local content = layout and layout.AbsoluteContentSize.Y / scale or 0
        if content > 0 then return content end
        local count = 0
        for _, child in ipairs(column:GetChildren()) do
            if child:IsA("GuiObject") and child.Visible then
                content = content + child.AbsoluteSize.Y / scale
                count = count + 1
            end
        end
        return content + math.max(0, count - 1) * (layout and layout.Padding.Offset or 10)
    end
    local function apply()
        if busy then return end
        busy = true
        local layout = card.frame:FindFirstChildOfClass("UIListLayout")
        local gap = layout and layout.Padding.Offset or 4
        local mine = height(own) - (spacer.Visible and (spacer.Size.Y.Offset + gap) or 0)
        local extra = math.floor(height(other) - mine - gap)
        local show = card.frame.Visible and not card.Collapsed and extra > 0
        spacer.Visible = show
        spacer.Size = UDim2.new(1, 0, 0, show and extra or 0)
        busy = false
    end
    for _, column in ipairs({ own, other }) do
        local layout = column:FindFirstChildOfClass("UIListLayout")
        if layout then layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() task.defer(apply) end) end
        column.ChildAdded:Connect(function() task.defer(apply) end)
    end
    card.frame:GetPropertyChangedSignal("Visible"):Connect(function() task.defer(apply) end)
    task.defer(apply)
    return apply
end

-- page:SetHidden(true) takes the page out of its tab (strip, header, sidebar; its cards stay and keep working, e.g.
-- for a page that makes no sense in some place); SetHidden(false) puts it back where it was. A hidden open page hands
-- over to the first shown one. tab.Pages lists the shown pages only.
function Page:SetHidden(hidden)
    hidden = hidden == true
    if (self.Hidden == true) == hidden then return end
    local tab, window = self.tab, self.tab.window
    tab._allPages = tab._allPages or { table.unpack(tab.Pages) }
    self.Hidden = hidden
    local shown = {}
    for _, page in ipairs(tab._allPages) do if not page.Hidden then shown[#shown + 1] = page end end
    tab.Pages = shown
    self.button.Visible = not hidden
    if hidden then
        self.frame.Visible = false
        if self._side then self._side.button.Visible, self._side.arm.Visible = false, false end
    end
    if tab.current == self and hidden then
        tab.current = shown[1]
        if shown[1] and window.current == tab then shown[1]:Select() end
    end
    if window._layout then window:_layout() end
    if window._layoutBody then window:_layoutBody() end
end

function Page:Select()
    local tab = self.tab
    tab.current = self
    for _, page in ipairs(tab.Pages) do
        local selected = page == self
        page.frame.Visible = selected and tab.window.current == tab
        -- (in the title row: underlined like the header tabs; in the row over the cards: filled in the segment box)
        local header = tab.window.pagesInHeader and tab.window.current == tab
        page.underline.Visible = selected and header
        page.button.BackgroundTransparency = (selected and not header) and 0 or 1
        Theme.tweenTo(page.button, "TextColor3", selected and "heading" or "muted", 0.12)
    end
    if tab.window.pagesInSidebar then tab.window:_paintSidePages(tab) end
    tab.window:_updateLocation()
end

-------------------------------------------------------------------------------- Tab
function Tab.new(window, cfg)
    local index = #window.Tabs + 1
    local self = setmetatable({ window = window, Title = cfg.Title or ("Tab " .. index), Pages = {}, index = index }, Tab)
    self.strip = create("Frame", { Name = self.Title, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = window.stripHolder })

    self.Header = cfg.Header == true -- also shown as a text tab in the header (Overview / Settings)
    self.Compact = cfg.Compact == true -- denser cards on every page of this tab (a page or card can still say Compact = false)
    -- Build = function(tab) ... end: the tab's content is made the first time it opens (faster start for big scripts)
    -- (it also builds itself a moment after start, so its key binds work without opening it; BuildDelay = false: only on open)
    self._build = type(cfg.Build) == "function" and cfg.Build or nil
    if self._build and cfg.BuildDelay ~= false then
        task.delay(tonumber(cfg.BuildDelay) or 1.5, function()
            if self._build and window.alive then self:Build() end
        end)
    end
    self.Hidden = cfg.Hidden == true -- not in the dock (Tab:SetHidden)
    self.Divider = cfg.Divider == true or window._dividerNext == true -- a short line above this tab in the dock
    window._dividerNext = nil
    local button = create("TextButton", {
        Name = self.Title .. "Tab", BackgroundTransparency = 1, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
        Position = UDim2.fromOffset(5, DOCK_TOP), Size = UDim2.fromOffset(DOCK_BUTTON, DOCK_BUTTON), ZIndex = 42, Parent = window.dock,
    })
    Theme.bind(button, "BackgroundColor3", "dockSelected")
    self.buttonCorner = corner(button, 15)
    local icon
    -- Icon: a name ("eye", "solar:eye-bold"), an asset id or nothing (first letter of the title)
    if cfg.Icon ~= nil and Icons.Get(cfg.Icon) then
        icon = create("ImageLabel", {
            Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(18, 18),
            BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 43, Parent = button,
        })
        Icons.Apply(icon, cfg.Icon)
        self.iconProperty = "ImageColor3"
    else
        icon = label(button, self.Title:sub(1, 1):upper(), 13, {
            Name = "Icon", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBold, ZIndex = 43,
        })
        self.iconProperty = "TextColor3"
    end
    -- the tab's name, shown next to the icon when the dock is a sidebar (DockSide = "Side")
    self.nameLabel = label(button, self.Title, 12, {
        Name = "Name", Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -40, 1, 0), ZIndex = 43, Visible = false,
    })
    self.button, self.icon, self.hovered = button, icon, false
    self:_render(false)
    button.MouseEnter:Connect(function()
        self.hovered = true
        self:_render(true)
        self:_showTip()
    end)
    button.MouseLeave:Connect(function()
        self.hovered = false
        self:_render(true)
        window:_hideTip()
    end)
    button.Activated:Connect(function(input)
        window:_hideTip()
        Util.ripple(button, input)
        if window.current ~= self then require("sounds").Play("tab") end
        self:Select()
    end)
    return self
end

-- Dock button look: selected = filled + accent icon, hover = half fill + bright icon.
function Tab:_render(animate)
    local selected = self.window.current == self
    local duration = animate and 0.14 or nil
    local transparency = selected and 0 or (self.hovered and 0.6 or 1)
    if duration then tween(self.button, duration, { BackgroundTransparency = transparency }) else self.button.BackgroundTransparency = transparency end
    Theme.tweenTo(self.icon, self.iconProperty, selected and "accent" or (self.hovered and "heading" or "icon"), duration)
    Theme.tweenTo(self.nameLabel, "TextColor3", selected and "heading" or (self.hovered and "heading" or "muted"), duration)
end

-- The button's shape: a round icon button (dock), or (sidebar) a row with the icon at the left and the name.
-- the running dot: bottom-right of the round dock button, right end of the sidebar row
function Tab:_placeDot()
    local dot = self._activeDot
    if not dot then return end
    local side = self.nameLabel.Visible
    dot.AnchorPoint = side and Vector2.new(1, 0.5) or Vector2.new(1, 1)
    dot.Position = side and UDim2.new(1, -12, 0.5, 0) or UDim2.new(1, -1, 1, -1)
end
function Tab:_shape(side, width, height)
    local button, icon = self.button, self.icon
    button.Size = side and UDim2.fromOffset(width, height) or UDim2.fromOffset(DOCK_BUTTON, DOCK_BUTTON)
    if self.buttonCorner then Util.setCornerRadius(self.buttonCorner, side and 8 or 15) end
    self.nameLabel.Visible = side == true
    -- (SidebarIcons = false: an icon tab in the sidebar looks like one without an icon)
    local iconless = side and self.window.sidebarIcons == false
    if self.iconProperty == "ImageColor3" and not iconless then
        icon.Visible = true
        icon.Position = side and UDim2.new(0, 17, 0.5, 0) or UDim2.fromScale(0.5, 0.5)
        self.nameLabel.Position, self.nameLabel.Size = UDim2.fromOffset(34, 0), UDim2.new(1, -40, 1, 0)
    else
        -- no icon: the dock shows the first letter; the sidebar already shows the name, so the letter goes and the
        -- name starts where the icon would have been
        icon.Visible = not side
        self.nameLabel.Position, self.nameLabel.Size = UDim2.fromOffset(side and 12 or 34, 0), UDim2.new(1, side and -18 or -40, 1, 0)
    end
    self:_placeDot()
end

-- Tab:Page("Overview") adds a sub-page; with two or more pages the strip of page names appears (PageTabs = "Sidebar":
-- the names go under the tab in the sidebar instead, while it is open).
-- tab:SetBadge(3) / ("NEW") / (true) a dot / (nil, 0, false) hides it; color: a theme role or Color3 (default "accent").
-- A small tag on the tab's dock button (new messages, an error, an update...).
-- tab:SetActive(true): a small green dot at the bottom-right of the dock button, or at the right end of the row in
-- the sidebar (something in this tab is running); SetActive(false) hides it. Color: a theme role or Color3 (default "live": the theme's colour). Kept apart from SetBadge.
-- Tip: what the dot means ("On · 3 in range"), shown on hover while the dot is.
function Tab:SetActive(on, color, tip)
    self.Active = on == true
    self.ActiveTip = self.Active and tip ~= nil and tostring(tip) or nil
    if self.hovered then self:_showTip() end
    local dot = self._activeDot
    if not dot then
        if not self.Active then return end
        dot = create("Frame", { Name = "ActiveDot", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -1, 1, -1), Size = UDim2.fromOffset(7, 7), BorderSizePixel = 0, ZIndex = 45, Parent = self.button })
        corner(dot, 4)
        Theme.bind(Util.stroke(dot, nil, 0, 1.5), "Color", "dock")
        self._activeDot = dot
    end
    Theme.bind(dot, "BackgroundColor3", color or "live")
    dot.Visible = self.Active
    self:_placeDot()
end

-- the hover tip: the tab's name next to the dock icons (the sidebar shows the name), and what its dot means
function Tab:_showTip()
    local window = self.window
    local tip = self.ActiveTip
    if window.dockSide == "Side" then
        if tip then window:_dockTip(tip, self.y or DOCK_TOP) else window:_hideTip() end
    else
        window:_dockTip(tip and (self.Title .. " · " .. tip) or self.Title, self.y or DOCK_TOP)
    end
end

function Tab:SetBadge(value, color)
    local shown = value ~= nil and value ~= false and value ~= 0 and tostring(value) ~= "" and tostring(value) ~= "0"
    self.Badge = shown and value or nil
    if not shown then
        if self._badge then self._badge.Visible = false end
        return
    end
    local badge = self._badge
    if not badge then
        badge = create("Frame", { Name = "Badge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 2, 0, -1), BorderSizePixel = 0, ZIndex = 45, Parent = self.button })
        corner(badge, 7)
        local text = label(badge, "", 8, { Name = "Text", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBold, ZIndex = 46 })
        local ring = Util.stroke(badge, nil, 0, 1.5)
        Theme.bind(ring, "Color", "dock")
        self._badge, self._badgeText = badge, text
    end
    local role = color or "accent"
    Theme.bind(badge, "BackgroundColor3", role)
    Theme.bind(self._badgeText, "TextColor3", role == "accent" and "onAccent" or "heading")
    if value == true then
        -- a dot
        self._badgeText.Text = ""
        badge.Size = UDim2.fromOffset(8, 8)
        badge.Position = UDim2.new(1, 0, 0, 1)
    else
        local text = tostring(value)
        if tonumber(value) and tonumber(value) > 99 then text = "99+" end
        self._badgeText.Text = text
        badge.Size = UDim2.fromOffset(math.max(14, Util.textWidth(text, 8, Enum.Font.GothamBold) + 8), 14)
        badge.Position = UDim2.new(1, 3, 0, -2)
    end
    badge.Visible = true
end

-- Takes the tab's icon out of the dock (and back); the tab still works from code (Select, SelectTab, Tour).
function Tab:SetHidden(hidden)
    self.Hidden = hidden == true
    self.window:_layoutDock()
    self.window:_layout()
end

function Tab:Page(name, cfg)
    local page = Page.new(self, tostring(name or ("Page " .. (#self.Pages + 1))), cfg)
    self.Pages[#self.Pages + 1] = page
    if self._allPages then self._allPages[#self._allPages + 1] = page end
    if self.window.current == self then
        self.window:_placePageTabs()
        self.window:_layoutBody()
    end
    if not self.current then self.current = page end
    if self.window.current == self then self:Select() end
    return page
end

-- Cards straight on a tab go to its first page.
function Tab:Card(cfg)
    if #self.Pages == 0 then self:Page(self.Title) end
    return self.Pages[1]:Card(cfg)
end
-- (a tab without pages: on its first page, like Tab:Card)
function Tab:FillColumn(card) return (card.page or self.Pages[1]):FillColumn(card) end
function Tab:FitHeight(card, box, opts) return (card.page or self.Pages[1]):FitHeight(card, box, opts) end
function Tab:MatchHeights(...) return self.Pages[1]:MatchHeights(...) end

-- Makes a lazy tab's content now (Tab({ Build = fn })); later calls do nothing.
function Tab:Build()
    local build = self._build
    if not build then return end
    self._build = nil
    self.window:_safe("Build " .. self.Title, build, self)
end

function Tab:Select()
    local window = self.window
    if self._build then self:Build() end
    window.current = self
    for _, tab in ipairs(window.Tabs) do
        tab.strip.Visible = tab == self and #tab.Pages > 1 and not window.pagesInSidebar
        for _, page in ipairs(tab.Pages) do page.frame.Visible = false end
        tab:_render(true)
    end
    window:_layoutBody()
    -- (PageTabs = "Sidebar": the pages of the tab that was open fold away, this one's open under it)
    if window.pagesInSidebar then window:_layoutDock() end
    local page = self.current or self.Pages[1]
    if page then page:Select() else window:_updateLocation() end
end

return { Tab = Tab, Page = Page, DOCK_BUTTON = DOCK_BUTTON, DOCK_TOP = DOCK_TOP, NARROW = NARROW }
