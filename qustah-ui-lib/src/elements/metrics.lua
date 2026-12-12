-- card:Metrics({ Items = { "Current", "Best", { Title = "Total", Value = 0, Color = "accent" } }, Columns = 3 })
-- A row of small boxed numbers: a muted upper-case title over a centred value (a coverage count, coins ready, FPS
-- now / average...). Lighter than StatTiles: no history, no line under it. Items are titles or { Title, Value, Color };
-- Columns defaults to the item count (at most 4, then the next row). Color: a theme role or a Color3 per value.
-- :Set(item, value [, color]), :SetColor(item, color), :Get(item); item = its index or its title. The same value
-- again changes nothing, so a status refreshed every frame costs nothing. No flag (it shows numbers).
local Util = require("util")
local Theme = require("theme")
local Base = require("elements/base")
local Parts = require("elements/parts")

local create, corner, stroke, label = Util.create, Util.corner, Util.stroke, Util.label

return function(card, cfg)
    local list = {}
    for _, item in ipairs(cfg.Items or {}) do list[#list + 1] = type(item) == "table" and item or { Title = tostring(item) } end
    local columns = math.max(1, tonumber(cfg.Columns) or math.min(#list, 4))
    local height, gap = tonumber(cfg.Height) or 46, 6
    local holder = create("Frame", { Name = tostring(cfg.Title or "Metrics"), BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, Parts.gridHeight(#list, columns, gap, height)), LayoutOrder = card:_order(), Parent = card.body })
    local element = Base.element(card, "Metrics", cfg, holder, nil, nil)
    local cells = {}
    for index, spec in ipairs(list) do
        local position, size = Parts.cell(index, columns, gap, height)
        -- (the look of card:Group: the base colour, half see-through, a line around it)
        local box = create("Frame", { Name = tostring(spec.Title or index), Position = position, Size = size, BorderSizePixel = 0, Parent = holder })
        Theme.bind(box, "BackgroundColor3", "base")
        box.BackgroundTransparency = 0.35
        corner(box, 7)
        Theme.bind(stroke(box), "Color", "line")
        local title = label(box, string.upper(tostring(spec.Title or "")), 8, { Name = "Title", Position = UDim2.fromOffset(10, 6),
            Size = UDim2.new(1, -20, 0, 12), Font = Enum.Font.GothamMedium })
        Theme.bind(title, "TextColor3", "muted")
        local value = label(box, tostring(spec.Value or "—"), 16, { Name = "Value", Position = UDim2.new(0, 6, 0, 19),
            Size = UDim2.new(1, -12, 0, 20), Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Center })
        local cell = { box = box, value = value, color = spec.Color or "text" }
        Theme.bind(value, "TextColor3", cell.color)
        cells[index] = cell
        cells[tostring(spec.Title)] = cell
    end
    local function find(which) return type(which) == "number" and cells[which] or cells[tostring(which)] end
    function element:SetColor(which, color)
        local cell = find(which)
        color = color or "text"
        if not cell or cell.color == color then return end
        cell.color = color
        Theme.bind(cell.value, "TextColor3", color)
    end
    function element:Set(which, value, color)
        local cell = find(which)
        if not cell then return end
        value = tostring(value == nil and "—" or value)
        if cell.value.Text ~= value then cell.value.Text = value end
        if color ~= nil then self:SetColor(which, color) end
    end
    function element:Get(which) local cell = find(which) return cell and cell.value.Text end
    return Base.finish(element, cfg)
end
