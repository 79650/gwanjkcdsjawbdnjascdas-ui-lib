-- card:MasterSwitch({ Items = { { Flag = "gameA", Title = "Game A" }, ... }, Label = "on" })
-- One line for a group of toggles: "2 / 8 on" on the left; on the right one pill with a dot per toggle, then All on and
-- All off. A dot lights in the theme's live colour while its item is live (:SetLive(flag, bool)); hovering it names
-- the item. All on / All off set every toggle; the half that matches the toggles (all on / all off) is tinted with the
-- accent. The corners follow Settings › Style › Corners. :Refresh() redraws after toggles changed elsewhere.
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

    local live, dots = {}, {}
    for index, item in ipairs(items) do
        local dot = create("TextButton", { Name = "Dot_" .. tostring(item.Flag), Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 12 + (index - 1) * STEP, 0.5, 0), Size = UDim2.fromOffset(DOT, DOT), Parent = pill })
        Theme.bind(dot, "BackgroundColor3", "buttonEdge")
        corner(dot, 4)
        dot.MouseEnter:Connect(function()
            local toggle = window.flags[item.Flag]
            local state = live[item.Flag] and "live" or ((toggle and toggle.Value) and "on" or "off")
            window:_tip(tostring(item.Title or item.Flag) .. " · " .. state, dot)
        end)
        dot.MouseLeave:Connect(function() window:_hideTip() end)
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

    function element:Refresh()
        if self.Destroyed then return end
        local switched = 0
        for _, item in ipairs(items) do
            local toggle = window.flags[item.Flag]
            if toggle and toggle.Value then switched += 1 end
            local dot = dots[item.Flag]
            if dot then Theme.tweenTo(dot, "BackgroundColor3", live[item.Flag] and "live" or "buttonEdge", 0.15) end
        end
        count.Text = switched .. " / " .. #items .. " " .. word
        matched = (#items > 0 and switched == #items and "on") or (switched == 0 and "off") or nil
        for state, parts in pairs({ on = { onButton, onText }, off = { offButton, offText } }) do
            local active = matched == state
            Util.tween(parts[1], 0.12, { BackgroundTransparency = active and 0.82 or 1 })
            Theme.bind(parts[2], "TextColor3", active and "accent" or "muted")
        end
    end
    -- lights an item's dot while it is live (running), in the theme's live colour
    function element:SetLive(flag, on)
        if live[flag] == (on == true) then return end
        live[flag] = on == true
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
