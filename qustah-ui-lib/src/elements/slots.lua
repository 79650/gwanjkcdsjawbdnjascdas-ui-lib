-- card:Slots({ Count = 4, Title = "Slot", Get = function(index) return "Fire" end, Columns = 4, Empty = "Empty",
--              Callback = function(index) end })
-- Numbered slots as boxes: a muted upper-case "SLOT 1" over what is in it now (Empty, muted, when nothing). A click on
-- a box runs Callback with its number (put the picked thing there), then the box reads Get again and flashes when it
-- changed. Get(index) gives a slot's text (nil or "" for empty); Values = { ... } instead gives fixed texts.
-- Titles = { "Equipped" } names the boxes instead of "SLOT 1", "SLOT 2"...
-- :Set(index, text), :Get(index), :Refresh() (every box reads Get again). Locked = true: clicks do nothing. No flag.
-- Selectable = true: one box is the picked one (Default = its number, 1 when left out): an accent edge, a lighter
-- background and a bright title; a click picks it (before Callback). :Select(index), element.Selected.
local Util = require("util")
local Theme = require("theme")
local Base = require("elements/base")
local Parts = require("elements/parts")

local create, corner, stroke, label = Util.create, Util.corner, Util.stroke, Util.label

return function(card, cfg)
    local count = math.max(1, math.floor(tonumber(cfg.Count) or 4))
    local columns = math.max(1, math.floor(tonumber(cfg.Columns) or math.min(count, 4)))
    local height, gap = tonumber(cfg.Height) or 44, 4
    local word, empty = tostring(cfg.Title or "Slot"), tostring(cfg.Empty or "Empty")
    local holder = create("Frame", { Name = "Slots", BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, Parts.gridHeight(count, columns, gap, height)), LayoutOrder = card:_order(), Parent = card.body })
    local element = Base.element(card, "Slots", cfg, holder, nil, nil)
    local boxes = {}
    local selectable = cfg.Selectable == true
    element.Selected = selectable and math.clamp(math.floor(tonumber(cfg.Default) or 1), 1, count) or nil
    local function paintSelected()
        if not selectable then return end
        for index, box in ipairs(boxes) do
            local on = index == element.Selected
            Theme.bind(box.button, "BackgroundColor3", on and "buttonEdge" or "input")
            Theme.bind(box.edge, "Color", on and "accent" or "buttonEdge")
            box.edge.Thickness = on and 1.5 or 1
            Theme.bind(box.title, "TextColor3", on and "heading" or "muted")
        end
    end
    local function restingColor(index) return selectable and index == element.Selected and "buttonEdge" or "input" end

    local function show(index, text)
        local box = boxes[index]
        if not box then return false end
        text = text ~= nil and tostring(text) or ""
        local shown = text ~= "" and text or empty
        if box.value.Text == shown then return false end
        box.value.Text = shown
        Theme.bind(box.value, "TextColor3", text ~= "" and "heading" or "muted")
        return true
    end
    local function read(index)
        if cfg.Get then
            local ok, text = pcall(cfg.Get, index)
            return ok and text or nil
        end
        return cfg.Values and cfg.Values[index]
    end

    for index = 1, count do
        local position, size = Parts.cell(index, columns, gap, height)
        local button = create("TextButton", { Name = word .. index, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
            Position = position, Size = size, Parent = holder })
        Theme.bind(button, "BackgroundColor3", "input")
        corner(button, 7)
        local edge = stroke(button)
        Theme.bind(edge, "Color", "buttonEdge")
        local title = label(button, string.upper(cfg.Titles and cfg.Titles[index] or word .. " " .. index), 8, { Name = "Title", Position = UDim2.fromOffset(9, 6),
            Size = UDim2.new(1, -18, 0, 12), Font = Enum.Font.GothamMedium })
        Theme.bind(title, "TextColor3", "muted")
        local value = label(button, empty, 10, { Name = "Value", Position = UDim2.fromOffset(9, 20),
            Size = UDim2.new(1, -18, 0, 16), Font = Enum.Font.GothamMedium })
        Theme.bind(value, "TextColor3", "muted")
        boxes[index] = { button = button, value = value, edge = edge, title = title }
        button.MouseEnter:Connect(function() if not element.Locked then Theme.tweenTo(button, "BackgroundColor3", "hover", 0.1) end end)
        button.MouseLeave:Connect(function() Theme.tweenTo(button, "BackgroundColor3", restingColor(index), 0.1) end)
        button.Activated:Connect(function()
            if element.Locked then return end
            require("sounds").Play("click")
            if selectable then element.Selected = index paintSelected() end
            if cfg.Callback then card.window:_safe(word .. " " .. index, cfg.Callback, index) end
            -- (the slot reads itself again: a short accent edge when what is in it changed)
            if show(index, read(index)) and not selectable then
                Theme.bind(edge, "Color", "accent")
                task.delay(0.6, function() if button.Parent then Theme.tweenTo(edge, "Color", "buttonEdge", 0.3) end end)
            end
        end)
        show(index, read(index))
    end

    paintSelected()
    function element:Select(index)
        if not selectable or not boxes[index] then return end
        self.Selected = index
        paintSelected()
    end
    function element:Set(index, text) show(index, text) end
    function element:Get(index) local box = boxes[index] return box and box.value.Text ~= empty and box.value.Text or nil end
    function element:Refresh() for index = 1, count do show(index, read(index)) end end
    return Base.finish(element, cfg)
end
