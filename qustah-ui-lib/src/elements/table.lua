-- card:Table({
--     Title = "Players", Height = 160, Search = false, Sortable = true,
--     Columns = { "Name", { Title = "Kills", Width = 0.2, Align = "Right" }, { Title = "Team", Width = 0.25 } },
--     Items = { { "Player1", 12, "Red" }, ... },
--     RowColor = function(row, index) return row[2] > 10 and "success" or nil end, -- the first cell's theme role
--     OnRowClick = function(row, index) end,
--     Actions = { { Title = "Join", Callback = function(row, index) end, Show = function(row) return true end } },
-- })
-- A scrolling table. Click a column header to sort by it (again for the other direction); numbers sort as
-- numbers. Search = true adds a filter box. :SetItems(rows), :AddRow(row), :RemoveRow(index), :UpdateRow(index, row),
-- :Clear(), :Sort(column, descending), :GetItems(). No flag (it shows data).
-- A row's Dot (a theme role: "success", "warning", "muted"...) puts a small status dot before its first cell; its Info
-- ("text") puts a small round "?" in the accent colour right after the first cell's text, which shows the text on hover.
-- Actions: small buttons at the right end of each row (the columns share what is left); Show(row) false leaves a
-- row's button out (its place stays empty, so the buttons line up).
local Util = require("util")
local Theme = require("theme")
local Base = require("elements/base")
local Icons = require("icons")

local create, corner, stroke, label = Util.create, Util.corner, Util.stroke, Util.label

local ROW = 24
local actionGap = 4
local actionEdge = 12 -- room right of the last button (clear of the scrollbar)

return function(card, cfg)
    -- columns: widths default to an equal share of what the sized ones leave
    local columns, fixed, open = {}, 0, 0
    for index, spec in ipairs(cfg.Columns or { "Value" }) do
        if type(spec) ~= "table" then spec = { Title = spec } end
        local width = tonumber(spec.Width)
        columns[index] = { title = tostring(spec.Title or ("Column " .. index)), width = width, align = spec.Align == "Right" and Enum.TextXAlignment.Right or (spec.Align == "Center" and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left) }
        if width then fixed = fixed + width else open = open + 1 end
    end
    for _, column in ipairs(columns) do
        if not column.width then column.width = open > 0 and math.max(0.05, (1 - fixed) / open) or 0.1 end
    end
    -- the action buttons' room at the right end of every row (and the header)
    local actions, actionWidths, reserve = cfg.Actions or {}, {}, 0
    for index, action in ipairs(actions) do
        actionWidths[index] = Util.textWidth(tostring(action.Title or ""), 9, Enum.Font.GothamMedium) + 16
        reserve = reserve + actionWidths[index] + actionGap
    end
    if reserve > 0 then reserve = reserve + actionEdge end
    local height = tonumber(cfg.Height) or 160
    local top = (cfg.Title and 22 or 0) + (cfg.Search and 30 or 0)
    local holder = create("Frame", { Name = tostring(cfg.Title or "Table"), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, top + height), LayoutOrder = card:_order(), Parent = card.body })
    local title
    if cfg.Title then
        title = label(holder, tostring(cfg.Title), 11, { Name = "Title", Size = UDim2.new(1, -80, 0, 20) })
        Theme.bind(title, "TextColor3", "text")
    end
    -- the row count: right of the title; with no title inside the search box's right end; with neither, not shown
    -- (it would sit on the header row)
    local count = label(holder, "", 9, { Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = cfg.Title and UDim2.new(1, 0, 0, 0) or UDim2.new(1, -8, 0, 2),
        Size = UDim2.fromOffset(80, 20), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2, Visible = cfg.Title ~= nil or cfg.Search == true })
    Theme.bind(count, "TextColor3", "muted")
    local search
    if cfg.Search then
        search = create("TextBox", {
            Name = "Search", Position = UDim2.fromOffset(0, cfg.Title and 22 or 0), Size = UDim2.new(1, 0, 0, 24), BorderSizePixel = 0,
            Text = "", PlaceholderText = "Search...", TextSize = 10, Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false, Parent = holder,
        })
        Theme.bind(search, "BackgroundColor3", "input")
        Theme.bind(search, "TextColor3", "text")
        Theme.bind(search, "PlaceholderColor3", "muted")
        corner(search, 6)
        Theme.bind(stroke(search), "Color", "buttonEdge")
        Util.padding(search, 8, cfg.Title and 8 or 70, 0, 0)
    end
    local box = create("Frame", { Name = "Box", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, height), BorderSizePixel = 0, ClipsDescendants = true, Parent = holder })
    Theme.bind(box, "BackgroundColor3", "base")
    corner(box, 7)
    Theme.bind(stroke(box), "Color", "line")
    local head = create("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, ROW), BorderSizePixel = 0, Parent = box })
    Theme.bind(head, "BackgroundColor3", "input")
    local headLine = create("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, Parent = head })
    Theme.bind(headLine, "BackgroundColor3", "line")
    local headCells = create("Frame", { Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, -reserve, 1, 0), Parent = head })
    local body = create("ScrollingFrame", {
        Name = "Rows", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, ROW), Size = UDim2.new(1, 0, 1, -ROW),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = box,
    })
    Theme.bind(body, "ScrollBarImageColor3", "muted")
    Util.fadeScrollbar(body)
    Util.fitCanvas(body, Util.list(body, 0))
    local empty = label(box, cfg.Empty or "No rows", 10, { Name = "Empty", Position = UDim2.fromOffset(0, ROW), Size = UDim2.new(1, 0, 1, -ROW), TextXAlignment = Enum.TextXAlignment.Center })
    Theme.bind(empty, "TextColor3", "muted")

    local element = Base.element(card, "Table", {}, holder, title, nil)
    local rows = {}
    local sortColumn, descending = nil, false
    local headers = {}

    -- x position (scale) where each column starts
    local function starts()
        local out, x = {}, 0
        for index, column in ipairs(columns) do out[index] = x x = x + column.width end
        return out
    end
    local function cell(parent, index, text, x, bold, indent)
        local column = columns[index]
        indent = indent or 0
        local object = label(parent, tostring(text == nil and "" or text), 10, {
            Name = "Cell" .. index, Position = UDim2.new(x, 8 + indent, 0, 0), Size = UDim2.new(column.width, -16 - indent, 1, 0),
            TextXAlignment = column.align, Font = bold and Enum.Font.GothamMedium or Enum.Font.Gotham,
        })
        return object
    end

    local sortable = cfg.Sortable ~= false
    for index, column in ipairs(columns) do
        local x = starts()[index]
        local button = create("TextButton", { Name = column.title, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(x, 0), Size = UDim2.new(column.width, 0, 1, 0), Parent = headCells })
        local text = label(button, column.title, 9, { Name = "Text", Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), TextXAlignment = column.align, Font = Enum.Font.GothamMedium })
        Theme.bind(text, "TextColor3", "muted")
        -- the sort arrow sits right next to the column name (before it in right-aligned columns)
        local nameWidth = Util.textWidth(column.title, 9, Enum.Font.GothamMedium)
        local arrowPos
        if column.align == Enum.TextXAlignment.Right then arrowPos = UDim2.new(1, -(8 + nameWidth + 2), 0.5, 0)
        elseif column.align == Enum.TextXAlignment.Center then arrowPos = UDim2.new(0.5, nameWidth / 2 + 2, 0.5, 0)
        else arrowPos = UDim2.new(0, 8 + nameWidth + 2, 0.5, 0) end
        local arrow = Icons.themed(button, "chevron-down", 10, "accent", { Name = "Arrow", AnchorPoint = Vector2.new(column.align == Enum.TextXAlignment.Right and 1 or 0, 0.5), Position = arrowPos, Visible = false })
        headers[index] = { text = text, arrow = arrow }
        if sortable then
            button.MouseEnter:Connect(function() Theme.tweenTo(text, "TextColor3", "heading", 0.1) end)
            button.MouseLeave:Connect(function() Theme.tweenTo(text, "TextColor3", sortColumn == index and "accent" or "muted", 0.1) end)
            button.Activated:Connect(function() element:Sort(index, sortColumn == index and not descending) end)
        end
    end

    local function matches(row)
        local query = search and search.Text:lower() or ""
        if query == "" then return true end
        for index = 1, #columns do
            local value = row[index]
            if value ~= nil and tostring(value):lower():find(query, 1, true) then return true end
        end
        return false
    end
    local function ordered()
        local list = {}
        for index, row in ipairs(rows) do list[#list + 1] = { row = row, index = index } end
        if sortColumn then
            table.sort(list, function(a, b)
                local x, y = a.row[sortColumn], b.row[sortColumn]
                -- empty cells always go last, whichever direction
                local emptyX, emptyY = x == nil or x == "", y == nil or y == ""
                if emptyX or emptyY then
                    if emptyX and emptyY then return a.index < b.index end
                    return emptyY
                end
                if tostring(x) == tostring(y) then return a.index < b.index end -- stable
                local nx, ny = tonumber(x), tonumber(y)
                local less
                if nx and ny then
                    if nx == ny then return a.index < b.index end -- ("1" and "1.0")
                    less = nx < ny
                elseif nx or ny then less = nx ~= nil -- numbers before text
                else
                    local lx, ly = tostring(x):lower(), tostring(y):lower()
                    if lx == ly then return a.index < b.index end -- ("Bob" and "bob": the order they came in)
                    less = lx < ly
                end
                if descending then return not less end
                return less
            end)
        end
        return list
    end
    local drawn = {}
    local function render()
        for _, object in ipairs(drawn) do object:Destroy() end
        drawn = {}
        local x = starts()
        local shown = 0
        for position, item in ipairs(ordered()) do
            if matches(item.row) then
                shown = shown + 1
                local line = create("TextButton", { Name = "Row" .. item.index, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, ROW), LayoutOrder = position, Parent = body })
                Theme.bind(line, "BackgroundColor3", "card")
                local stripe = shown % 2 == 0 and 0.68 or 1 -- subtle alternating rows
                line.BackgroundTransparency = stripe
                -- the cells (with the dot and the "?") share the row less the action buttons' room
                local area = reserve > 0 and create("Frame", { Name = "Cells", BackgroundTransparency = 1, Size = UDim2.new(1, -reserve, 1, 0), Parent = line }) or line
                local dotRole = item.row.Dot
                if dotRole then
                    local dot = create("Frame", { Name = "Dot", BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), Size = UDim2.fromOffset(6, 6), Parent = area })
                    corner(dot, 6)
                    Theme.bind(dot, "BackgroundColor3", dotRole)
                end
                local firstCell
                for index = 1, #columns do
                    local object = cell(area, index, item.row[index], x[index], index == 1, (index == 1 and dotRole) and 12 or 0)
                    -- RowColor(row, index) -> a theme role ("danger"...) for the row's first cell
                    local role = index == 1 and cfg.RowColor and cfg.RowColor(item.row, item.index) or nil
                    Theme.bind(object, "TextColor3", role or (index == 1 and "heading" or "text"))
                    if index == 1 then firstCell = object end
                end
                local info = item.row.Info
                if info ~= nil and info ~= "" then
                    local badge = create("TextButton", { Name = "Info", AutoButtonColor = false, Text = "?", TextSize = 9, Font = Enum.Font.GothamBold, BorderSizePixel = 0,
                        BackgroundTransparency = 0.75, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(12, 12), ZIndex = 2, Parent = area })
                    -- right after the first cell's text (its drawn width, kept up to date), and the text gives way to it
                    local indent = dotRole and 12 or 0
                    firstCell.Size = UDim2.new(columns[1].width, -16 - indent - 17, 1, 0)
                    Util.hugText(firstCell, 10, Enum.Font.GothamMedium, function(width)
                        local room = firstCell.AbsoluteSize.X
                        if room > 0 then width = math.min(width, room) end
                        badge.Position = UDim2.new(x[1], 8 + indent + width + 4, 0.5, 0)
                    end)
                    Theme.bind(badge, "BackgroundColor3", "accent")
                    Theme.bind(badge, "TextColor3", "accent")
                    corner(badge, 6)
                    local window = card.window
                    badge.MouseEnter:Connect(function() if window and window._tip then window:_tip(tostring(info)) end end)
                    badge.MouseLeave:Connect(function() if window and window._hideTip then window:_hideTip() end end)
                end
                local right = actionEdge
                for index = #actions, 1, -1 do
                    local action = actions[index]
                    local rowData, rowIndex = item.row, item.index
                    if not action.Show or action.Show(rowData) then
                        local go = create("TextButton", {
                            Name = tostring(action.Title), AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0.5, 0),
                            Size = UDim2.fromOffset(actionWidths[index], 18), BorderSizePixel = 0, Text = tostring(action.Title), TextSize = 9,
                            Font = Enum.Font.GothamMedium, ZIndex = 2, Parent = line,
                        })
                        Theme.bind(go, "BackgroundColor3", "input")
                        Theme.bind(go, "TextColor3", "text")
                        corner(go, 5)
                        Theme.bind(stroke(go, nil, 0.2), "Color", "buttonEdge")
                        go.MouseEnter:Connect(function() Theme.tweenTo(go, "TextColor3", "heading", 0.1) end)
                        go.MouseLeave:Connect(function() Theme.tweenTo(go, "TextColor3", "text", 0.1) end)
                        go.Activated:Connect(function() element:_call(action.Callback, rowData, rowIndex) end)
                    end
                    right = right + actionWidths[index] + actionGap
                end
                line.MouseEnter:Connect(function() Theme.tweenTo(line, "BackgroundColor3", "hover", 0.08) line.BackgroundTransparency = 0 end)
                line.MouseLeave:Connect(function() Theme.tweenTo(line, "BackgroundColor3", "card", 0.08) line.BackgroundTransparency = stripe end)
                if cfg.OnRowClick then
                    local rowData, rowIndex = item.row, item.index
                    line.Activated:Connect(function() element:_call(cfg.OnRowClick, rowData, rowIndex) end)
                end
                drawn[#drawn + 1] = line
            end
        end
        empty.Visible = shown == 0
        empty.Text = #rows > 0 and "No matches" or (cfg.Empty or "No rows")
        count.Text = (shown == #rows) and (#rows .. (#rows == 1 and " row" or " rows")) or (shown .. " / " .. #rows)
        for index, header in ipairs(headers) do
            local on = sortColumn == index
            Theme.bind(header.text, "TextColor3", on and "accent" or "muted")
            if header.arrow then
                header.arrow.Visible = on
                header.arrow.Rotation = descending and 0 or 180
            end
        end
    end

    -- (by column count, so a nil in the middle of a row doesn't cut it short; named fields such as row.key are
    -- kept too, for RowColor / OnRowClick)
    local function copy(row)
        local out = {}
        row = row or {}
        for index = 1, math.max(#columns, #row) do out[index] = row[index] end
        for key, value in pairs(row) do
            if type(key) ~= "number" then out[key] = value end
        end
        return out
    end
    function element:SetItems(list)
        rows = {}
        for _, row in ipairs(list or {}) do rows[#rows + 1] = copy(row) end
        render()
    end
    function element:AddRow(row) rows[#rows + 1] = copy(row) render() return #rows end
    function element:RemoveRow(index) if rows[index] then table.remove(rows, index) render() end end
    function element:UpdateRow(index, row) if rows[index] then rows[index] = copy(row) render() end end
    function element:Clear() rows = {} render() end
    function element:GetItems() return rows end
    function element:Sort(column, desc)
        if column ~= nil and not columns[column] then
            for index, item in ipairs(columns) do if item.title == column then column = index break end end
        end
        sortColumn = columns[column] and column or nil
        descending = desc == true
        render()
    end
    function element:Get() return rows end
    function element:Set(list) self:SetItems(list) end
    if search then search:GetPropertyChangedSignal("Text"):Connect(render) end

    element:SetItems(cfg.Items)
    if cfg.SortBy then element:Sort(cfg.SortBy, cfg.Descending) end
    return element
end
