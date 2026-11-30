-- Context menus.
--   Window:Menu({ Items = { { Title = "Rename", Icon = "pencil", Callback = fn }, { Title = "Delete", Icon = "trash-2", Style = "Danger", Callback = fn } },
--                 At = Vector2 (screen point, default the pointer), Owner = guiObject })
-- A small list at the pointer (moved inside the screen). A click on an item runs it; a click outside, Escape or
-- another menu closes it. Returns { Frame, Close }.
-- An item can be a row of colours: { Title = "Color", Colors = { Color3, ... }, Selected = index or nil,
-- Reset = "Auto", Callback = function(index or nil) end } - a click on a colour picks it, Reset picks nil.
local Util = require("util")
local Theme = require("theme")
local Icons = require("icons")

local create, corner, stroke = Util.create, Util.corner, Util.stroke
local ITEM = 26

return function(Window)
    function Window:Menu(cfg)
        cfg = cfg or {}
        local window = self
        self:_closePopup()
        local items = {}
        for _, entry in ipairs(cfg.Items or {}) do
            if type(entry) == "table" and entry.Title then items[#items + 1] = entry end
        end
        if #items == 0 then return nil end

        local scale = self.scale and self.scale.Scale or 1
        local width = 140
        for _, entry in ipairs(items) do
            width = math.max(width, Util.textWidth(tostring(entry.Title), 10, Enum.Font.GothamMedium) + 50)
        end
        local SWATCH, GAP = 12, 6
        local height = 8
        for _, entry in ipairs(items) do
            height += entry.Colors and ITEM + 4 or ITEM
            if entry.Colors then
                local reset = entry.Reset and (Util.textWidth(tostring(entry.Reset), 9, Enum.Font.GothamMedium) + 16) or 0
                width = math.max(width, 9 + Util.textWidth(tostring(entry.Title), 10, Enum.Font.GothamMedium) + 12 + #entry.Colors * (SWATCH + GAP) + reset + 8)
            end
        end
        local viewport = Util.viewport()
        local at = typeof(cfg.At) == "Vector2" and cfg.At or Util.pointer()
        local x = math.clamp(at.X, 8, math.max(8, viewport.X - width * scale - 8))
        local y = at.Y + height * scale + 8 > viewport.Y and at.Y - height * scale or at.Y
        local popup = create("Frame", {
            Name = "ContextMenu", BorderSizePixel = 0, ZIndex = 260, Size = UDim2.fromOffset(width, height),
            Position = UDim2.fromOffset(x, math.max(8, y)), Parent = self.gui,
        })
        create("UIScale", { Scale = scale, Parent = popup })
        Theme.bind(popup, "BackgroundColor3", "input")
        corner(popup, 7)
        Theme.bind(stroke(popup), "Color", "buttonEdge")
        Util.padding(popup, 4, 4, 4, 4)
        Util.list(popup, 0)

        local function colorRow(index, entry)
            local row = create("Frame", { Name = tostring(entry.Title), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ITEM + 4), LayoutOrder = index, ZIndex = 261, Parent = popup })
            local caption = Util.label(row, tostring(entry.Title), 10, { Name = "Text", Position = UDim2.fromOffset(9, 0), Size = UDim2.new(0, 60, 1, 0), ZIndex = 262 })
            Theme.bind(caption, "TextColor3", "text")
            local x = 9 + Util.textWidth(tostring(entry.Title), 10, Enum.Font.GothamMedium) + 12
            local function pick(value)
                window:_closePopup()
                require("sounds").Play("click")
                window:_safe("Menu", entry.Callback, value)
            end
            for colorIndex, color in ipairs(entry.Colors) do
                local swatch = create("TextButton", {
                    Name = "Color" .. colorIndex, Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(SWATCH, SWATCH), BackgroundColor3 = color, ZIndex = 262, Parent = row,
                })
                corner(swatch, 6)
                -- (the chosen colour has a ring)
                local ring = stroke(swatch, nil, entry.Selected == colorIndex and 0 or 1, 1.5)
                Theme.bind(ring, "Color", "heading")
                swatch.MouseEnter:Connect(function() if entry.Selected ~= colorIndex then Util.tween(ring, 0.08, { Transparency = 0.5 }) end end)
                swatch.MouseLeave:Connect(function() if entry.Selected ~= colorIndex then Util.tween(ring, 0.08, { Transparency = 1 }) end end)
                swatch.Activated:Connect(function() pick(colorIndex) end)
                x += SWATCH + GAP
            end
            if entry.Reset then
                local reset = create("TextButton", {
                    Name = "Reset", Text = tostring(entry.Reset), TextSize = 9, Font = Enum.Font.GothamMedium, AutoButtonColor = false, BorderSizePixel = 0,
                    BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x + 2, 0.5, 0),
                    Size = UDim2.fromOffset(Util.textWidth(tostring(entry.Reset), 9, Enum.Font.GothamMedium) + 12, 18), ZIndex = 262, Parent = row,
                })
                Theme.bind(reset, "TextColor3", entry.Selected == nil and "heading" or "muted")
                Theme.bind(reset, "BackgroundColor3", "hover")
                corner(reset, 5)
                reset.MouseEnter:Connect(function() Util.tween(reset, 0.08, { BackgroundTransparency = 0 }) end)
                reset.MouseLeave:Connect(function() Util.tween(reset, 0.08, { BackgroundTransparency = 1 }) end)
                reset.Activated:Connect(function() pick(nil) end)
            end
        end
        local function plainItem(index, entry)
            local danger = entry.Style == "Danger"
            local item = create("TextButton", {
                Name = tostring(entry.Title), Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, ITEM), LayoutOrder = index, ZIndex = 261, Parent = popup,
            })
            Theme.bind(item, "BackgroundColor3", "hover")
            corner(item, 5)
            local left = 9
            if entry.Icon and Icons.Get(entry.Icon) then
                Icons.themed(item, entry.Icon, 12, danger and "dangerText" or "muted", { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), ZIndex = 262 })
                left = 28
            end
            local text = Util.label(item, tostring(entry.Title), 10, { Name = "Text", Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - 8, 1, 0), ZIndex = 262 })
            Theme.bind(text, "TextColor3", danger and "dangerText" or "text")
            item.MouseEnter:Connect(function() Util.tween(item, 0.08, { BackgroundTransparency = 0 }) end)
            item.MouseLeave:Connect(function() Util.tween(item, 0.08, { BackgroundTransparency = 1 }) end)
            item.Activated:Connect(function()
                window:_closePopup()
                require("sounds").Play("click")
                window:_safe("Menu", entry.Callback)
            end)
        end
        for index, entry in ipairs(items) do
            if entry.Colors then colorRow(index, entry) else plainItem(index, entry) end
        end

        local menu = { Frame = popup }
        function menu:Close()
            if window._popup and window._popup.frame == popup then window:_closePopup() end
        end
        self:_openPopup(popup, cfg.Owner, function() if popup.Parent then popup:Destroy() end end)
        return menu
    end
end
