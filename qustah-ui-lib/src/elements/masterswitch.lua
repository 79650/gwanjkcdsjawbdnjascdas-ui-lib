-- card:MasterSwitch({ Items = { { Flag = "gameA", Title = "Game A" }, ... }, Label = "on" })
-- One line for a group of toggles: "2 / 8 on" on the left; on the right one pill with a dot per toggle, then All on and
-- All off. A dot lights in the theme's live colour while its toggle is on; hovering it names the item, clicking it
-- switches that toggle. All on / All off set every toggle; the half that matches the toggles (all on / all off) is
-- tinted with the accent. The corners follow Settings › Style › Corners. It follows the toggles by itself; :Refresh()
-- redraws at once. :SetColor(flag, role) gives one dot another colour while it is on ("warning" while it waits,
-- "danger" on an error); SetColor(flag, nil) goes back to live.
local Util = require("util")
local Theme = require("theme")
local Base = require("elements/base")

local create, corner, stroke, label = Util.create, Util.corner, Util.stroke, Util.label

local HEIGHT, PILL, HALF, DOT, STEP = 28, 26, 70, 7, 12

return function(card, cfg)
    local window = card.window
    local items = cfg.Items or {}
    local word = tostring(cfg.Label or "on")
    local holder = create("Frame", { Name = "MasterSwitch", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, HEIGHT), LayoutOrder = card:_order(), Parent = card.body })
    local count = label(holder, "", 11, { Name = "Count", Size = UDim2.new(1, -40, 1, 0), TextWrapped = false })
    Theme.bind(count, "TextColor3", "heading")

    local dotsWidth = #items > 0 and (12 + (#items - 1) * STEP + DOT + 10) or 0
    local width = dotsWidth + HALF * 2 + 10
    local pill = create("Frame", { Name = "Pill", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(width, PILL), BorderSizePixel = 0, Parent = holder })
    Theme.bind(pill, "BackgroundColor3", "input")
    corner(pill, 7)
    Theme.bind(stroke(pill), "Color", "buttonEdge")

    local dots = {}
    for index, item in ipairs(items) do
        -- (a click area wider than the dot: the full step and the pill's height)
        local hit = create("TextButton", { Name = "Dot_" .. tostring(item.Flag), Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, 12 + (index - 1) * STEP + DOT / 2, 0.5, 0), Size = UDim2.fromOffset(STEP, PILL), Parent = pill })
        local dot = create("Frame", { Name = "Dot", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(DOT, DOT), Parent = hit })
        Theme.bind(dot, "BackgroundColor3", "buttonEdge")
        corner(dot, 4)
        local function tip()
            local toggle = window.flags[item.Flag]
            window:_tip(tostring(item.Title or item.Flag) .. " · " .. ((toggle and toggle.Value) and "on" or "off"), dot)
        end
        hit.MouseEnter:Connect(tip)
        hit.MouseLeave:Connect(function() window:_hideTip() end)
        -- a click switches that one toggle
        hit.Activated:Connect(function()
            local toggle = window.flags[item.Flag]
            if not toggle then return end
            require("sounds").Play("click")
            toggle:Set(not toggle.Value)
            tip()
        end)
        dots[item.Flag] = dot
    end
    if #items > 0 then
        local line = create("Frame", { Name = "Divider", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, dotsWidth - 4, 0.5, 0), Size = UDim2.fromOffset(1, 14), BorderSizePixel = 0, Parent = pill })
        Theme.bind(line, "BackgroundColor3", "buttonEdge")
    end

    local function half(name, x)
        local button = create("TextButton", { Name = name, Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(HALF, PILL - 6), Parent = pill })
        Theme.bind(button, "BackgroundColor3", "accent")
        corner(button, 5)
        local text = label(button, name, 10, { Name = "Text", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
        Theme.bind(text, "TextColor3", "muted")
        return button, text
    end
    local onButton, onText = half("All on", dotsWidth + 3)
    local offButton, offText = half("All off", dotsWidth + 3 + HALF + 4)

    local element = Base.element(card, "MasterSwitch", {}, holder, count, nil)
    local matched -- "on", "off" or nil (mixed)
    local colors = {} -- [flag] = theme role of the dot while on (default live)

    function element:Refresh()
        if self.Destroyed then return end
        local switched = 0
        for _, item in ipairs(items) do
            local on = window.flags[item.Flag] and window.flags[item.Flag].Value == true
            if on then switched += 1 end
            local dot = dots[item.Flag]
            if dot then Theme.tweenTo(dot, "BackgroundColor3", on and (colors[item.Flag] or "live") or "buttonEdge", 0.15) end
        end
        count.Text = switched .. " / " .. #items .. " " .. word
        matched = (#items > 0 and switched == #items and "on") or (switched == 0 and "off") or nil
        for state, parts in pairs({ on = { onButton, onText }, off = { offButton, offText } }) do
            local active = matched == state
            Util.tween(parts[1], 0.12, { BackgroundTransparency = active and 0.82 or 1 })
            Theme.bind(parts[2], "TextColor3", active and "accent" or "muted")
        end
    end
    function element:SetColor(flag, role)
        if colors[flag] == role then return end
        colors[flag] = role
        self:Refresh()
    end
    local function setAll(on)
        for _, item in ipairs(items) do
            local toggle = window.flags[item.Flag]
            if toggle and toggle.Value ~= on then toggle:Set(on) end
        end
        element:Refresh()
        if cfg.Callback then element:_call(cfg.Callback, on) end
    end
    for _, pair in ipairs({ { onButton, onText, true }, { offButton, offText, false } }) do
        local button, text, on = pair[1], pair[2], pair[3]
        button.Activated:Connect(function() require("sounds").Play("click") setAll(on) end)
        button.MouseEnter:Connect(function()
            if matched ~= (on and "on" or "off") then Util.tween(button, 0.1, { BackgroundTransparency = 0.92 }) Theme.bind(text, "TextColor3", "text") end
        end)
        button.MouseLeave:Connect(function() element:Refresh() end)
    end
    -- follows the toggles whatever changes them (their own switch, a profile, a key)
    window._dependents = window._dependents or {}
    table.insert(window._dependents, function()
        if element.Destroyed then return false end
        element:Refresh()
    end)
    element:Refresh()
    return element
end
