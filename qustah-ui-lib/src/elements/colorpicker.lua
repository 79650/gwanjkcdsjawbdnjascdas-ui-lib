-- card:ColorPicker({ Title, Desc, Flag, Default = Color3, Callback = function(color) end, Locked })
-- Click the swatch to open the picker under the row: a hue wheel with the colour in its middle, Sat / Bright (and
-- Opacity) bars beside it, each with a 0-100 value box, then HEX · Rainbow · Done.
-- Apply = true: edits only preview until Apply is pressed (closing without Apply reverts).
-- Rainbow = true / :SetRainbow(on): cycles the hue (RainbowSpeed = seconds per cycle, default 5); saved with the config.
-- Alpha = true (or Transparency = 0.3): an Opacity bar (shows 1 - transparency); Callback(color, transparency),
-- element.Transparency, :SetTransparency(0-1). Saved with the colour.
-- RainbowButton = false: no Rainbow button in the panel (HEX gets its room). OnOpen = function(open) end: called when
-- the panel opens or closes. The HEX box also takes "r, g, b" (0-1, or 0-255).
-- Action = { Title = "Apply", Callback = function(color, transparency) end }: accent text on the row, left of the
-- swatch, with the row highlighted (and the panel's Done becomes it); hidden until :ShowAction(true) (e.g. while the picked colour differs from the one in use); pressing it runs
-- Callback. element.ActionVisible says whether it shows.
-- The open panel is only redrawn while it is visible; changes made while it is closed (Rainbow, :Set) are drawn when
-- it opens again, so a closed picker with Rainbow on costs almost nothing.
local Util = require("util")
local Theme = require("theme")
local Base = require("elements/base")

local create, corner, stroke = Util.create, Util.corner, Util.stroke

return function(card, cfg)
    local window = card.window
    local action = type(cfg.Action) == "table" and cfg.Action or nil
    local row, title, desc = Base.row(card, cfg, cfg.Desc and 40 or 30, { right = action and 120 or 60, button = true })
    local swatch = create("TextButton", {
        Name = "Swatch", Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(34, 18), Parent = row,
    })
    corner(swatch, 5)
    Theme.bind(stroke(swatch, nil, 0.2), "Color", "buttonEdge")
    -- while the Action shows, the row is highlighted (a tinted band behind it, the title in the accent colour) and the
    -- action sits as accent text left of the swatch; hovering it darkens the band
    local actionButton, actionBand
    if action then
        actionBand = create("Frame", {
            Name = "ActionBand", Position = UDim2.new(0, -6, 0, 2), Size = UDim2.new(1, 12, 1, -4), BorderSizePixel = 0,
            Visible = false, ZIndex = 0, Parent = row,
        })
        Theme.bind(actionBand, "BackgroundColor3", "accentDeep")
        corner(actionBand, 6)
        actionButton = create("TextButton", {
            Name = "Action", Text = tostring(action.Title or "Apply"), TextSize = 11, Font = Enum.Font.GothamMedium, AutoButtonColor = false,
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -42, 0.5, 0), Size = UDim2.fromOffset(44, 20),
            TextXAlignment = Enum.TextXAlignment.Right, Visible = false, Parent = row,
        })
        Theme.bind(actionButton, "TextColor3", "accent")
        actionButton.MouseEnter:Connect(function() Util.tween(actionBand, 0.1, { BackgroundColor3 = Theme.get("accentDeep"):Lerp(Color3.new(0, 0, 0), 0.45) }) end)
        actionButton.MouseLeave:Connect(function() Theme.tweenTo(actionBand, "BackgroundColor3", "accentDeep", 0.1) end)
    end

    -- panel (opens under the row): a hue wheel on the left with the colour in its middle, Sat / Bright (and Opacity
    -- in Alpha mode) bars with value boxes on the right, then HEX · Rainbow · Done
    local alphaMode = cfg.Alpha == true or tonumber(cfg.Transparency) ~= nil
    local wheelSize, ringWidth, top = 96, 12, 4
    local panel = create("Frame", {
        Name = "Picker", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = row.LayoutOrder + 1,
        Visible = false, Parent = card.body,
    })
    local wheel = create("TextButton", {
        Name = "Wheel", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, top), Size = UDim2.fromOffset(wheelSize, wheelSize), Parent = panel,
    })
    local function round(object) create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = object }) end
    -- the ring is built from short segments the first time the panel opens (no image asset needed). The segments are
    -- a little wider than the ring; a round CanvasGroup cuts their outer ends and a card-coloured disc covers their
    -- inner ends, so both edges of the ring come out smooth instead of stepped.
    local ringBuilt = false
    local function buildRing()
        if ringBuilt then return end
        ringBuilt = true
        local clip = create("CanvasGroup", { Name = "Ring", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Active = false, Parent = wheel })
        round(clip)
        local segments, radius = 120, wheelSize / 2 - ringWidth / 2
        local arc = 2 * math.pi * radius / segments + 1.5
        for i = 0, segments - 1 do
            local t = i / segments
            local angle = t * 2 * math.pi
            create("Frame", {
                Name = "Segment", AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHSV(t, 1, 1),
                Position = UDim2.new(0.5, radius * math.sin(angle), 0.5, -radius * math.cos(angle)),
                Size = UDim2.fromOffset(arc, ringWidth + 8), Rotation = math.deg(angle), Active = false, Parent = clip,
            })
        end
        local hole = create("Frame", {
            Name = "Hole", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BorderSizePixel = 0, ZIndex = 2,
            Size = UDim2.fromOffset(wheelSize - ringWidth * 2, wheelSize - ringWidth * 2), Active = false, Parent = clip,
        })
        round(hole)
        Theme.bind(hole, "BackgroundColor3", "card")
    end
    -- the colour itself, in the middle of the ring (over a dark / light split so transparency shows)
    local previewBacking = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(wheelSize - ringWidth * 2 - 16, wheelSize - ringWidth * 2 - 16),
        BorderSizePixel = 0, ZIndex = 2, Parent = wheel,
    })
    round(previewBacking)
    Theme.bind(previewBacking, "BackgroundColor3", "input")
    Theme.bind(stroke(previewBacking, nil, 0.3), "Color", "buttonEdge")
    local preview = create("Frame", { Name = "Preview", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 2, Parent = previewBacking })
    round(preview)
    -- hue knob on the ring
    local knob = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(ringWidth + 2, ringWidth + 2), BorderSizePixel = 0, ZIndex = 3, Parent = wheel })
    round(knob)
    stroke(knob, Color3.new(0, 0, 0), 0.45, 1)
    local knobRing = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -2, 1, -2), BackgroundTransparency = 1, ZIndex = 3, Parent = knob })
    round(knobRing)
    Theme.bind(stroke(knobRing, nil, 0.05, 2), "Color", "text")

    -- right column: thin bars, each with its name above and a value box (0-100, type to set) on the right
    local column = wheelSize + 12
    local barCount = alphaMode and 3 or 2
    local by = top + math.floor((wheelSize - barCount * 34) / 2) + 2
    local function bar(name, text)
        local label = Util.label(panel, text, 9, { Position = UDim2.fromOffset(column, by), Size = UDim2.new(1, -column - 40, 0, 11) })
        Theme.bind(label, "TextColor3", "muted")
        local track = create("Frame", { Name = name .. "Track", BorderSizePixel = 0, Position = UDim2.fromOffset(column + 2, by + 16), Size = UDim2.new(1, -column - 48, 0, 4), Parent = panel })
        Theme.bind(track, "BackgroundColor3", "input")
        round(track)
        local fill = create("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = track })
        round(fill)
        local gradient = create("UIGradient", { Parent = fill })
        local knob = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(10, 10), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = track })
        round(knob)
        Theme.bind(stroke(knob, nil, 0, 2), "Color", "card")
        -- a taller invisible hit area over the thin track, so it is easy to grab
        local hit = create("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, -2, 0.5, 0), Size = UDim2.new(1, 4, 0, 16), ZIndex = 4, Parent = track })
        local box = create("TextBox", {
            Name = name .. "Value", BorderSizePixel = 0, Text = "", TextSize = 10, Font = Enum.Font.GothamMedium, ClearTextOnFocus = false,
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, by + 8), Size = UDim2.fromOffset(34, 20), Parent = panel,
        })
        Theme.bind(box, "BackgroundColor3", "input")
        Theme.bind(box, "TextColor3", "text")
        corner(box, 5)
        Theme.bind(stroke(box), "Color", "buttonEdge")
        by = by + 34
        return hit, fill, gradient, knob, box, track
    end
    local satBar, _, satGradient, satCursor, satValue = bar("Saturation", "Sat")
    local valBar, _, valGradient, valCursor, valValue = bar("Brightness", "Bright")
    local alphaBar, alphaFill, alphaCursor, alphaValue
    if alphaMode then
        local gradient, track
        alphaBar, alphaFill, gradient, alphaCursor, alphaValue, track = bar("Alpha", "Opacity")
        gradient.Transparency = NumberSequence.new(1, 0)       -- see-through on the left, solid on the right
        local light = create("Frame", { BorderSizePixel = 0, Size = UDim2.fromScale(1, 0.5), BackgroundColor3 = Color3.fromRGB(205, 205, 210), BackgroundTransparency = 0.55, Parent = track })
        round(light)
    end

    -- footer: HEX · Rainbow · Done (RainbowButton = false leaves Rainbow out and widens HEX; with an Action, Done is the
    -- Action: it runs it and closes)
    local showRainbow = cfg.RainbowButton ~= false
    local y = top + wheelSize + 8
    local hex = create("TextBox", {
        Name = "Hex", BorderSizePixel = 0, Text = "", TextSize = 10, Font = Enum.Font.GothamMedium, ClearTextOnFocus = false,
        Position = UDim2.fromOffset(0, y), Size = UDim2.new(showRainbow and 0.5 or 0.75, -3, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, Parent = panel,
    })
    Theme.bind(hex, "BackgroundColor3", "input")
    Theme.bind(hex, "TextColor3", "text")
    corner(hex, 6)
    Theme.bind(stroke(hex), "Color", "buttonEdge")
    create("UIPadding", { PaddingLeft = UDim.new(0, 26), Parent = hex })
    -- the colour dot inside the box's left padding (a sibling over it, so the padding can't move it)
    local hexDot = create("Frame", { Position = UDim2.fromOffset(8, y + 5), Size = UDim2.fromOffset(12, 12), BorderSizePixel = 0, ZIndex = 2, Parent = panel })
    corner(hexDot, 3)
    local function footerButton(name, text, x, primary)
        local b = create("TextButton", {
            Name = name, Position = UDim2.new(x, 3, 0, y), Size = UDim2.new(0.25, -4, 0, 22),
            BorderSizePixel = 0, Text = text, TextSize = 10, Font = primary and Enum.Font.GothamMedium or Enum.Font.Gotham,
            AutoButtonColor = false, Parent = panel,
        })
        Theme.bind(b, "BackgroundColor3", primary and "accentDeep" or "input")
        Theme.bind(b, "TextColor3", primary and "accent" or "text")
        corner(b, 6)
        local edge = stroke(b, nil, primary and 0.45 or nil)
        Theme.bind(edge, "Color", primary and "accent" or "buttonEdge")
        return b, edge
    end
    local rainbow, rainbowEdge
    if showRainbow then rainbow, rainbowEdge = footerButton("Rainbow", "Rainbow", 0.5) end
    local done = footerButton("Done", action and tostring(action.Title or "Apply") or (cfg.Apply and "Apply" or "Done"), 0.75, true)
    y = y + 26
    panel.Size = UDim2.new(1, 0, 0, y)

    local element = Base.element(card, "ColorPicker", cfg, row, title, desc)
    local h, s, v = 0, 0, 1
    local alpha = math.clamp(tonumber(cfg.Transparency) or 0, 0, 1)
    element.Transparency = alpha

    -- the swatch on the row is always kept current; the panel only while it is open (dirty = redraw on open)
    local dirty = false
    local function render()
        local color = Color3.fromHSV(h, s, v)
        swatch.BackgroundColor3 = color
        if alphaMode then swatch.BackgroundTransparency = alpha * 0.85 end
        if not panel.Visible then dirty = true return end
        dirty = false
        buildRing()
        preview.BackgroundColor3 = color
        preview.BackgroundTransparency = alphaMode and alpha or 0
        local angle = h * 2 * math.pi
        local radius = wheelSize / 2 - ringWidth / 2
        knob.Position = UDim2.new(0.5, radius * math.sin(angle), 0.5, -radius * math.cos(angle))
        knob.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        satGradient.Color = ColorSequence.new(Color3.fromHSV(h, 0, math.max(v, 0.15)), Color3.fromHSV(h, 1, math.max(v, 0.15)))
        valGradient.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(h, s, 1))
        satCursor.Position = UDim2.fromScale(s, 0.5)
        valCursor.Position = UDim2.fromScale(v, 0.5)
        if not satValue:IsFocused() then satValue.Text = tostring(math.floor(s * 100 + 0.5)) end
        if not valValue:IsFocused() then valValue.Text = tostring(math.floor(v * 100 + 0.5)) end
        if not hex:IsFocused() then hex.Text = "#" .. Util.toHex(color) end
        hexDot.BackgroundColor3 = color
        if alphaMode then
            hexDot.BackgroundTransparency = alpha
            alphaFill.BackgroundColor3 = color
            alphaCursor.Position = UDim2.fromScale(1 - alpha, 0.5)
            if not alphaValue:IsFocused() then alphaValue.Text = tostring(math.floor((1 - alpha) * 100 + 0.5)) end
        end
    end
    local applyMode = cfg.Apply == true
    local function commit(silent, force)
        local color = Color3.fromHSV(h, s, v)
        if applyMode and not force and panel.Visible and not silent then render() swatch.BackgroundColor3 = element.Value or color return end
        local changed = color ~= element.Value or alpha ~= element.Transparency
        element.Value = color
        element.Transparency = alpha
        render()
        if alphaMode then element:_fire(color, silent or not changed, alpha) else element:_fire(color, silent or not changed) end
    end
    function element:Set(color, silent)
        if type(color) == "string" then color = Util.fromHex(color) end
        if typeof(color) ~= "Color3" then return end
        h, s, v = color:ToHSV()
        commit(silent, true)
    end
    function element:Get() return self.Value, self.Transparency end
    element.ActionVisible = false
    function element:ShowAction(on)
        self.ActionVisible = on == true and actionButton ~= nil
        if actionButton then
            actionButton.Visible, actionBand.Visible = self.ActionVisible, self.ActionVisible
            Theme.tweenTo(title, "TextColor3", self.ActionVisible and "accent" or (cfg.Risky and "danger" or "text"), 0.1)
        end
    end
    if actionButton then
        actionButton.Activated:Connect(function()
            if element.Locked or type(action.Callback) ~= "function" then return end
            element:_call(action.Callback, element.Value, element.Transparency)
        end)
    end
    function element:SetTransparency(value, silent)
        alpha = math.clamp(tonumber(value) or 0, 0, 1)
        commit(silent, true)
    end
    function element:_save()
        if self.Rainbow or (alphaMode and self.Transparency > 0) then
            return { Color = Util.toHex(self.Value), Rainbow = self.Rainbow or nil, Alpha = alphaMode and self.Transparency or nil }
        end
        return Util.toHex(self.Value)
    end
    function element:_load(data)
        if type(data) == "table" then
            if alphaMode then alpha = math.clamp(tonumber(data.Alpha) or 0, 0, 1) end
            self:Set(data.Color)
            self:SetRainbow(data.Rainbow == true)
        else
            if alphaMode then alpha = 0 end
            self:SetRainbow(false)
            self:Set(data)
        end
    end
    local function revert()
        if applyMode and element.Value then h, s, v = element.Value:ToHSV() render() end
    end
    element._panel = panel
    function element:SetOpen(open)
        if not open then revert() end
        panel.Visible = open == true
        if open and dirty then render() end
        Base.trackPanel(window, self, open == true)
    end
    panel:GetPropertyChangedSignal("Visible"):Connect(function()      -- opened some other way (trackPanel etc.)
        if panel.Visible and dirty then render() end
        if type(cfg.OnOpen) == "function" then element:_call(cfg.OnOpen, panel.Visible) end
    end)

    -- rainbow: hue walks around the wheel; callbacks are throttled to ~20 per second
    element.Rainbow = false
    local rainbowConnection
    local function renderRainbow()
        if not rainbow then return end
        Theme.tweenTo(rainbow, "BackgroundColor3", element.Rainbow and "accentDeep" or "input", 0.1)
        Theme.tweenTo(rainbow, "TextColor3", element.Rainbow and "accent" or "text", 0.1)
        Theme.tweenTo(rainbowEdge, "Color", element.Rainbow and "accent" or "buttonEdge", 0.1)
    end
    function element:SetRainbow(on)
        if self.Destroyed then return end
        on = on == true
        if on == self.Rainbow then return end
        self.Rainbow = on
        if rainbowConnection then rainbowConnection:Disconnect() rainbowConnection = nil end
        if on then
            local period = math.max(0.5, tonumber(cfg.RainbowSpeed) or 5)
            local last = 0
            rainbowConnection = element.Maid:connect(Util.Services.RunService.Heartbeat, function()
                local now = os.clock()
                if now - last < 0.05 then return end
                last = now
                h = (now / period) % 1
                if s < 0.05 then s = 0.75 end
                commit(false, true)
            end)
        end
        renderRainbow()
    end

    local function drag(target, apply)
        target.InputBegan:Connect(function(input)
            if not Util.isPress(input) or element.Locked then return end
            local function move(point)
                local p, size = Util.screenPos(target), target.AbsoluteSize
                if size.X <= 0 or size.Y <= 0 then return end
                apply(math.clamp((point.X - p.X) / size.X, 0, 1), math.clamp((point.Y - p.Y) / size.Y, 0, 1))
                commit()
            end
            move(Util.pointer(input))
            window:_beginDrag(input, move)
        end)
    end
    drag(wheel, function(x, y)
        local dx, dy = x - 0.5, y - 0.5
        if dx * dx + dy * dy < 1e-4 then return end
        h = (math.atan2(dx, -dy) / (2 * math.pi)) % 1
        if s < 0.05 then s = 1 end                -- picking a hue on a grey colour gives it colour
        if v < 0.05 then v = 1 end
    end)
    drag(satBar, function(x) s = x end)
    drag(valBar, function(x) v = x end)
    if alphaBar then drag(alphaBar, function(x) alpha = 1 - math.floor(x * 100 + 0.5) / 100 end) end
    -- value boxes: 0-100 (Opacity is the opposite of the stored transparency)
    local function valueBox(box, set)
        box.FocusLost:Connect(function()
            local n = tonumber(box.Text)
            if n and not element.Locked then set(math.clamp(n, 0, 100) / 100) commit() else render() end
        end)
    end
    valueBox(satValue, function(n) s = n end)
    valueBox(valValue, function(n) v = n end)
    if alphaValue then valueBox(alphaValue, function(n) alpha = 1 - n end) end
    -- the box takes a hex code or "r, g, b" (0-1 values, or 0-255 if any is over 1)
    local function readColor(text)
        local color = Util.fromHex(text)
        if color then return color end
        local r, g, b = tostring(text):match("^%s*%(?%s*([%d%.]+)%s*,%s*([%d%.]+)%s*,%s*([%d%.]+)%s*%)?%s*$")
        r, g, b = tonumber(r), tonumber(g), tonumber(b)
        if not (r and g and b) then return nil end
        if r > 1 or g > 1 or b > 1 then return Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255)) end
        return Color3.new(r, g, b)
    end
    hex.FocusLost:Connect(function()
        local color = readColor(hex.Text)
        if color and not element.Locked then h, s, v = color:ToHSV() commit() else render() end
    end)
    if rainbow then rainbow.Activated:Connect(function() if not element.Locked then element:SetRainbow(not element.Rainbow) end end) end
    done.Activated:Connect(function()
        if applyMode then commit(false, true) end
        panel.Visible = false
        if action and not element.Locked and type(action.Callback) == "function" then
            element:_call(action.Callback, element.Value, element.Transparency)
        end
    end)
    local function toggleOpen() if not element.Locked then element:SetOpen(not panel.Visible) end end
    row.Activated:Connect(toggleOpen)
    swatch.Activated:Connect(toggleOpen)

    local default = cfg.Default
    if type(default) == "string" then default = Util.fromHex(default) end
    element:Set(typeof(default) == "Color3" and default or Color3.new(1, 1, 1), true)
    renderRainbow()
    if cfg.Rainbow then element:SetRainbow(true) end
    return Base.finish(element, cfg)
end
