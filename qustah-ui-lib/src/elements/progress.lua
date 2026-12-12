-- card:Progress({ Title, Desc, Value = 0, Max = 100, Suffix = "%", Format = function(value, max) return "3 / 10" end, Indeterminate })
-- A progress bar (farm, download, cooldown...). :Set(value), :SetMax(max), :SetIndeterminate(true) shows a moving
-- stripe for "working, no number yet". No flag (it reports, it does not configure).
-- Steps = 5: the track is split into 5 segments that fill one by one (Max defaults to Steps: Set(3) = "3 / 5").
-- :SetSteps(n) (0 = a plain bar again).
-- Color = "success" (a theme role): the bar and its title in that colour, for a state such as "running";
-- :SetColor(role), nil gives back the accent bar and the plain title.
local Util = require("util")
local Theme = require("theme")
local Base = require("elements/base")

local create, corner, label = Util.create, Util.corner, Util.label

return function(card, cfg)
    local window = card.window
    local top = cfg.Desc and 38 or 22
    local row, title, desc = Base.row(card, cfg, top + 12, { right = 90, titleHeight = 22 })
    local value = label(row, "", 10, { Name = "Value", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 1), Size = UDim2.fromOffset(86, 20), TextXAlignment = Enum.TextXAlignment.Right, Font = Enum.Font.GothamMedium })
    Theme.bind(value, "TextColor3", "text")
    if desc then desc.Size = UDim2.new(1, desc.Size.X.Offset, 0, 14) end
    local track = create("Frame", { Name = "Track", Position = UDim2.new(0, 0, 0, top + 4), Size = UDim2.new(1, 0, 0, 6), BorderSizePixel = 0, ClipsDescendants = true, Parent = row })
    Theme.bind(track, "BackgroundColor3", "input")
    corner(track, 3)
    local color = cfg.Color
    local fill = create("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, Parent = track })
    Theme.bind(fill, "BackgroundColor3", color or "accent")
    corner(fill, 3)
    create("UIGradient", { Transparency = NumberSequence.new(0.25, 0), Parent = fill })

    local element = Base.element(card, "Progress", {}, row, title, desc)
    local max = math.max(tonumber(cfg.Max) or tonumber(cfg.Steps) or 100, 1e-9)
    local segments, segmentHolder = {}, nil
    local suffix = cfg.Suffix
    local indeterminate = false
    local function text()
        if indeterminate then return cfg.IndeterminateText or "Working..." end
        if type(cfg.Format) == "function" then
            local ok, result = pcall(cfg.Format, element.Value, max)
            if ok then return tostring(result) end
        end
        if suffix == nil and max == 100 then return math.floor(element.Value + 0.5) .. "%" end
        return math.floor(element.Value + 0.5) .. " / " .. math.floor(max + 0.5) .. (suffix and (" " .. suffix) or "")
    end
    local function render(animate)
        value.Text = text()
        if segmentHolder then segmentHolder.Visible = not indeterminate end
        track.BackgroundTransparency = (#segments > 0 and not indeterminate) and 1 or 0
        if indeterminate then fill.Visible = true return end
        local ratio = math.clamp(element.Value / max, 0, 1)
        fill.Visible = #segments == 0
        for index, segment in ipairs(segments) do
            local part = math.clamp(ratio * #segments - (index - 1), 0, 1)
            if animate then Util.tween(segment, 0.25, { Size = UDim2.fromScale(part, 1) }) else segment.Size = UDim2.fromScale(part, 1) end
        end
        fill.Position = UDim2.fromScale(0, 0)
        if animate then Util.tween(fill, 0.25, { Size = UDim2.fromScale(ratio, 1) }) else fill.Size = UDim2.fromScale(ratio, 1) end
    end
    -- (the same value or maximum again changes nothing: no restarted animation for a bar refreshed every frame)
    function element:Set(v)
        v = math.max(0, tonumber(v) or 0)
        if v == self.Value then return end
        self.Value = v
        render(true)
    end
    function element:SetMax(m)
        m = math.max(tonumber(m) or max, 1e-9)
        if m == max then return end
        max = m
        render(true)
    end
    function element:Get() return self.Value, max end
    local started = os.clock()
    local stopSpinner, syncSpinner = Util.animateInView(row, Util.Services.RunService.Heartbeat, function()
        local t = ((os.clock() - started) / 1.2) % 1
        fill.Position = UDim2.fromScale(-0.3 + t * 1.3, 0)
    end, function() return indeterminate and not element.Destroyed end)
    element.Maid:give(stopSpinner)
    function element:SetIndeterminate(on)
        if self.Destroyed then return end
        indeterminate = on == true
        if indeterminate then
            started = os.clock()
            fill.Size = UDim2.fromScale(0.3, 1)
        end
        syncSpinner()
        render(false)
    end
    function element:SetSteps(count)
        count = math.clamp(math.floor(tonumber(count) or 0), 0, 40)
        if segmentHolder then segmentHolder:Destroy() segmentHolder = nil end
        segments = {}
        if count > 0 then
            -- the track's own frame clips, so the segments sit in a holder over it
            segmentHolder = create("Frame", { Name = "Segments", BackgroundTransparency = 1, Position = track.Position, Size = track.Size, Parent = row })
            local gap = count > 12 and 2 or 3
            Util.list(segmentHolder, gap, Enum.FillDirection.Horizontal)
            for index = 1, count do
                local cell = create("Frame", { Name = "Segment" .. index, Size = UDim2.new(1 / count, -gap * (count - 1) / count, 1, 0), BorderSizePixel = 0, LayoutOrder = index, ClipsDescendants = true, Parent = segmentHolder })
                Theme.bind(cell, "BackgroundColor3", "input")
                corner(cell, 3)
                local part = create("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, Parent = cell })
                Theme.bind(part, "BackgroundColor3", color or "accent")
                corner(part, 3)
                segments[index] = part
            end
        end
        render(false)
    end
    function element:SetColor(role)
        if role == color and element._colored then return end
        element._colored = true
        color = role
        Theme.bind(fill, "BackgroundColor3", color or "accent")
        for _, part in ipairs(segments) do Theme.bind(part, "BackgroundColor3", color or "accent") end
        if title then Theme.bind(title, "TextColor3", color or "text") end
    end
    element.Value = math.max(0, tonumber(cfg.Value or cfg.Default) or 0)
    if tonumber(cfg.Steps) then element:SetSteps(cfg.Steps) end
    render(false)
    if cfg.Indeterminate then element:SetIndeterminate(true) end
    if color then element:SetColor(color) end
    return element
end
