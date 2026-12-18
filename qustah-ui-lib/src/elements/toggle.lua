-- card:Toggle({ Title, Desc, Flag, Default, Callback, Bindable, Bind, BindMode = "Toggle" | "Hold", Locked, LockedTitle, PillTitle,
--               Slider = { Flag, Min, Max, Step, Default, Suffix, Callback },   -- a slider on the same line
--               Style = "Switch" | "Check" })                                  -- force the switch or the check box
-- BindMode = "Hold": the toggle is on only while its key is held (aim while holding the key). :SetBindMode(mode)
-- PillTitle: the name in the key pill (shown when the key flips it), when Title alone says too little ("Enabled").
-- Click the row or the switch to flip it. With Bindable (or a Bind key) right-click the row to assign a key
-- (Backspace clears, Escape cancels); the key flips the toggle while the menu is closed too.
local Util = require("util")
local Theme = require("theme")
local Base = require("elements/base")

local create, corner = Util.create, Util.corner

return function(card, cfg)
    local window = card.window
    local bindable = cfg.Bindable or cfg.Bind ~= nil
    -- compact cards: a check box in place of the switch (same element, same flag)
    -- Style = "Switch" keeps the switch on a compact card, Style = "Check" asks for the box on any card
    local box = (card.compact == true and cfg.Style ~= "Switch") or cfg.Style == "Check"
    local row, title, desc = Base.row(card, cfg, cfg.Desc and 46 or 36, { button = true, right = box and 30 or 50, helpRight = box and 24 or 44 })
    local switch = create("TextButton", {
        Name = "Switch", Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0), Size = box and UDim2.fromOffset(14, 14) or UDim2.fromOffset(34, 18), Parent = row,
    })
    corner(switch, box and 4 or 9)
    local rim = Util.stroke(switch, nil, 0.18)
    local knob = create("Frame", { Name = "Knob", Position = UDim2.fromOffset(2, 2), Size = UDim2.fromOffset(14, 14), BorderSizePixel = 0, Visible = not box, Parent = switch })
    corner(knob, 7)
    local tick, strokes, pop                                      -- the check mark: a short and a long stroke
    if box then
        tick = create("Frame", { Name = "Tick", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = switch })
        strokes = {}
        for _, part in ipairs({ { 4.5, 7.5, 5, 45 }, { 8, 6.5, 8, -50 } }) do
            local stroke = create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(part[1], part[2]), Size = UDim2.fromOffset(part[3], 1.75),
                Rotation = part[4], BorderSizePixel = 0, Parent = tick,
            })
            Theme.bind(stroke, "BackgroundColor3", "base")
            -- (where the stroke starts: it is drawn from there when the box gets ticked)
            local angle = math.rad(part[4])
            local half = Vector2.new(math.cos(angle), math.sin(angle)) * part[3] / 2
            strokes[#strokes + 1] = { frame = stroke, centre = UDim2.fromOffset(part[1], part[2]), start = UDim2.fromOffset(part[1] - half.X, part[2] - half.Y), length = part[3] }
        end
        pop = create("UIScale", { Parent = switch })
    end
    -- ticking the box: the fill comes in, the box pops a little and the tick draws itself, short stroke first
    local drawing = 0
    local function drawTick()
        drawing = drawing + 1
        local run = drawing
        for _, part in ipairs(strokes) do part.frame.Size, part.frame.Position = UDim2.fromOffset(0, 1.75), part.start end
        Util.tween(pop, 0.08, { Scale = 1.15 })
        task.delay(0.08, function() if run == drawing then Util.tween(pop, 0.12, { Scale = 1 }) end end)
        for index, part in ipairs(strokes) do
            task.delay(0.04 + (index - 1) * 0.08, function()
                if run ~= drawing then return end
                Util.tween(part.frame, 0.08, { Size = UDim2.fromOffset(part.length, 1.75), Position = part.centre }, Enum.EasingStyle.Linear)
            end)
        end
    end
    local function settleTick()
        drawing = drawing + 1
        pop.Scale = 1
        for _, part in ipairs(strokes) do part.frame.Size, part.frame.Position = UDim2.fromOffset(part.length, 1.75), part.centre end
    end

    -- Marker = true: accent bar on the left (a featured setting); Badge = "ANTI BB": small tag after the title
    if cfg.Marker then
        local marker = create("Frame", { Name = "Marker", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 24), BorderSizePixel = 0, BackgroundTransparency = 0.15, Parent = row })
        Theme.bind(marker, "BackgroundColor3", "accent")
        corner(marker, 2)
        -- (an Icon already moved the title: the marker sits before both)
        local icon = row:FindFirstChild("RowIcon")
        if icon then icon.Position = UDim2.new(0, 12, icon.Position.Y.Scale, icon.Position.Y.Offset) end
        title.Position = UDim2.new(0, title.Position.X.Offset + 12, 0, title.Position.Y.Offset)
        if desc then desc.Position = UDim2.fromOffset(desc.Position.X.Offset + 12, desc.Position.Y.Offset) end
    end
    if cfg.Badge then
        local text = tostring(cfg.Badge)
        local width = Util.textWidth(text, 9, Enum.Font.GothamMedium) + 16
        local titleWidth = Util.textWidth(tostring(cfg.Title or ""), 11, Enum.Font.Gotham)
        local badge = create("Frame", {
            Name = "Badge", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, title.Position.X.Offset + titleWidth + 10, 0, title.Position.Y.Offset + title.Size.Y.Offset / 2),
            Size = UDim2.fromOffset(width, 18), BorderSizePixel = 0, Parent = row,
        })
        Theme.bind(badge, "BackgroundColor3", "input")
        corner(badge, 6)
        Theme.bind(Util.stroke(badge, nil, 0.45), "Color", "buttonEdge")
        local badgeText = Util.label(badge, text, 9, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamMedium })
        Theme.bind(badgeText, "TextColor3", "muted")
    end

    local element = Base.element(card, "Toggle", cfg, row, title, desc)
    element.Bindable = bindable -- (the Keys page lists a bindable toggle without a key, so it can get one there)
    element.Value = cfg.Default == true

    local function render(animate)
        local on = element.Value
        local duration = animate and 0.15 or nil
        -- Qustah switch: on = input tinted with the accent, knob always light grey, accent rim when on
        if box then
            -- check box: filled with the accent and ticked when on, an empty outlined square when off
            Theme.tweenTo(switch, "BackgroundColor3", on and "accent" or "input", duration)
            Theme.tweenTo(rim, "Color", on and "accent" or "buttonEdge", duration)
            rim.Transparency = on and 0.2 or 0
            local ticking = on and animate and Util.Motion and not tick.Visible
            tick.Visible = on
            if ticking then drawTick() else settleTick() end
            return
        end
        Theme.tweenTo(switch, "BackgroundColor3", on and "toggleOn" or "buttonEdge", duration)
        Theme.bind(knob, "BackgroundColor3", "knob")
        Theme.tweenTo(rim, "Color", on and "accent" or "line", duration)
        rim.Transparency = on and 0.6 or 0.18
        local position = UDim2.fromOffset(on and 18 or 2, 2)
        if animate then Util.tween(knob, 0.15, { Position = position }) else knob.Position = position end
    end

    function element:Set(value, silent)
        value = value == true
        local changed = value ~= self.Value
        self.Value = value
        render(true)
        if changed then self:_fire(value, silent) else self:_fire(value, true) end
    end
    function element:Get() return self.Value end

    ------------------------------------------------------------ key bind
    local tag
    -- (sized from the measured text, not AutomaticSize: Roblox kept the width it measured before the UI font
    -- loaded, so a key set at start showed cut off ("NU...") until the text changed)
    -- the tag grows with its key name and the title gives it the room (no "..." on a key)
    local function fitTag()
        local width = Util.textWidth(tag.Text, 9, Enum.Font.GothamMedium) + 12
        tag.Size = UDim2.fromOffset(width, 16)
        if not tag.Visible then return end
        local reserve = width + (box and 24 or 44) + (cfg.Help and 20 or 0) + 10
        title.Size = UDim2.new(1, -reserve, 0, title.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(1, -reserve, 0, 14) end
    end
    function element:SetBind(key)
        key = Util.toKey(key)
        if key ~= self.BindKey and window.Config then window.Config:_keysChanged() end
        self.BindKey = key
        window:_bind(self, key)
        if tag then
            tag.Text = key and Util.keyName(key) or ""
            tag.Visible = key ~= nil
            if key then fitTag() else
                local reserve = 50 - (box and 20 or 0) + (cfg.Help and 16 or 0)
                title.Size = UDim2.new(1, -reserve, 0, title.Size.Y.Offset)
                if desc then desc.Size = UDim2.new(1, -reserve, 0, 14) end
            end
        end
    end
    element.BindMode = cfg.BindMode == "Hold" and "Hold" or "Toggle"
    function element:SetBindMode(mode) self.BindMode = mode == "Hold" and "Hold" or "Toggle" end
    -- (pressed with its key: a short pill says what the key did; PillTitle names it when the row's own title is generic)
    local function told()
        if window._keyPill then window:_keyPill(cfg.PillTitle or element.Title, element.Value) end
    end
    function element:_onBind()
        if self.Locked then return end
        if self.BindMode == "Hold" then self._held = true self:Set(true) else self:Set(not self.Value) end
        told()
    end
    function element:_onRelease()
        if self.BindMode == "Hold" and self._held then self._held = false self:Set(false) told() end
    end
    if bindable then
        -- the bound key: a small key cap left of the switch (same look as the Keybind element, smaller)
        tag = Util.label(row, "", 9, {
            Name = "Bind", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, (cfg.Help and -20 or 0) - (box and 24 or 44), 0.5, 0), Size = UDim2.fromOffset(0, 16),
            TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.None, Font = Enum.Font.GothamMedium, Visible = false,
        })
        Util.corner(tag, 4)
        Util.create("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), Parent = tag })
        local tagEdge = Util.stroke(tag)
        Theme.bind(tagEdge, "Color", "buttonEdge")
        Theme.bind(tag, "TextColor3", "muted")
        element._keyLabel, element._keyStroke = tag, tagEdge
        Util.onTextMetrics(tag, fitTag)
        row.MouseButton2Click:Connect(function()
            if element.Locked then return end
            tag.Text, tag.Visible = "...", true
            fitTag()
            window._capture = function(key)
                -- (a key something else uses - the menu key included - is refused with a notification)
                if key == Enum.KeyCode.Escape or window:_refuseKey(key, element) then element:SetBind(element.BindKey)
                elseif key == Enum.KeyCode.Backspace then element:SetBind(nil)
                else element:SetBind(key) end
            end
        end)
        element:SetBind(cfg.Bind)
        function element:_save() return { Value = self.Value, Bind = self.BindKey and self.BindKey.Name or nil } end
        function element:_load(data)
            if type(data) == "table" then self:SetBind(data.Bind) self:Set(data.Value) else self:Set(data) end
        end
    end

    ------------------------------------------------------------ inline slider
    -- Slider = { Flag, Min, Max, Step, Default, Suffix, Callback }: a small slider on the same line, between the title
    -- and the switch ("Stop at spins ━━●━ [x]"), centred on the switch. Its value shows above the knob only while the
    -- pointer is on it or it is dragged. It is its own element (element.Slider) with its own flag.
    if type(cfg.Slider) == "table" then
        local sc = cfg.Slider
        local min, max = tonumber(sc.Min) or 0, tonumber(sc.Max) or 100
        local step = tonumber(sc.Step) or 1
        local suffix = tostring(sc.Suffix or "")
        local reserve = box and 30 or 50
        local zone = create("Frame", { Name = "InlineSlider", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -reserve, 0.5, 0), Size = UDim2.new(0.5, -reserve, 0, 18), Parent = row })
        title.Size = UDim2.new(0.5, -6, 0, title.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(0.5, -6, 0, 14) end      -- (the slider sits beside it now)
        local track = create("Frame", { Name = "Track", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.new(1, -8, 0, 3), BorderSizePixel = 0, Parent = zone })
        Theme.bind(track, "BackgroundColor3", "buttonEdge")
        corner(track, 2)
        local fill = create("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, Parent = track })
        Theme.bind(fill, "BackgroundColor3", "accent")
        corner(fill, 2)
        local knob = create("Frame", { Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(9, 9), BorderSizePixel = 0, ZIndex = 2, Parent = track })
        Theme.bind(knob, "BackgroundColor3", "heading")
        corner(knob, 5)
        -- the value: a small tag above the knob, shown while the pointer is on the slider or it is dragged
        local valueLabel = Util.label(knob, "", 9, { Name = "Value", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -4),
            Size = UDim2.fromOffset(40, 14), TextXAlignment = Enum.TextXAlignment.Center, Visible = false, ZIndex = 4 })
        Theme.bind(valueLabel, "TextColor3", "heading")
        local hit = create("TextButton", { Name = "Hit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, -3), Size = UDim2.new(1, 0, 1, 6), ZIndex = 3, Parent = zone })
        local sub = Base.element(card, "Slider", { Title = tostring(cfg.Title) .. " amount", Flag = sc.Flag, Callback = sc.Callback }, zone, nil, nil)
        local function format(v) return (step < 1 and string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "") or tostring(math.floor(v + 0.5))) .. suffix end
        local function paint()
            local ratio = max > min and (sub.Value - min) / (max - min) or 0
            fill.Size = UDim2.fromScale(ratio, 1)
            knob.Position = UDim2.fromScale(ratio, 0.5)
            valueLabel.Text = format(sub.Value)
            zone.BackgroundTransparency = 1
            local dim = not element.Value                              -- greyed while the toggle is off
            track.BackgroundTransparency, fill.BackgroundTransparency, knob.BackgroundTransparency = dim and 0.5 or 0, dim and 0.6 or 0, dim and 0.4 or 0
        end
        local dragging, hovering = false, false
        local function showValue() valueLabel.Visible = dragging or hovering end
        hit.MouseEnter:Connect(function() hovering = true showValue() end)
        hit.MouseLeave:Connect(function() hovering = false showValue() end)
        function sub:Set(value, silent)
            value = tonumber(value)
            if not value then paint() return end
            value = math.clamp(Util.round(value - min, step) + min, min, max)
            local changed = value ~= self.Value
            self.Value = value
            paint()
            self:_fire(value, silent or not changed, dragging)
        end
        function sub:Get() return self.Value end
        local function fromPoint(point)
            local width = track.AbsoluteSize.X
            if width <= 0 then return end
            sub:Set(min + math.clamp((point.X - Util.screenPos(track).X) / width, 0, 1) * (max - min))
        end
        hit.InputBegan:Connect(function(input)
            if not Util.isPress(input) or sub.Locked or element.Locked then return end
            dragging = true
            showValue()
            fromPoint(Util.pointer(input))
            window:_beginDrag(input, fromPoint, function()
                dragging = false
                showValue()
                sub:_fire(sub.Value, false, false)                     -- released: the final value
            end)
        end)
        sub.Value = math.clamp(tonumber(sc.Default) or min, min, max)
        element:OnChanged(function() paint() end)
        paint()
        sub:_fire(sub.Value, true)
        element.Slider = sub
    end

    local function flip() if not element.Locked then element:Set(not element.Value) end end
    row.Activated:Connect(flip)
    switch.Activated:Connect(flip)
    row.MouseEnter:Connect(function() Theme.tweenTo(title, "TextColor3", cfg.Risky and "danger" or "heading", 0.12) end)
    row.MouseLeave:Connect(function() Theme.tweenTo(title, "TextColor3", cfg.Risky and "danger" or "text", 0.12) end)

    render(false)
    element:_fire(element.Value, true)
    return Base.finish(element, cfg)
end
