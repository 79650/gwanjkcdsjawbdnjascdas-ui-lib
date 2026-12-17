-- Smooth rounded outlines. Roblox draws a UICorner's fill smoothly, but a UIStroke around it shows stair steps on the
-- curves (most visible on the window and the dock, over the bright game). Shape.smooth(frame, stroke) draws the outline
-- from an antialiased 9-slice image instead (shapes_data.lua, from tools/gen_shapes.py), written once to QustahUI/shapes
-- and shown through getcustomasset. The fill stays the frame's own.
--
-- The UIStroke stays too - the theme, Settings › Style › Corners and the edge effects still set it - and its colour,
-- transparency and thickness are copied onto the image; a UIGradient hides the stroke itself. A radius without an image
-- (a flat sidebar dock: 0), a frame that lays out its children (UIListLayout / UIGridLayout: the image would be laid
-- out with them) or no getcustomasset shows the plain UIStroke.
local Util = require("util")

local Shape = {}
Shape.Folder = "QustahUI/shapes"
local imageScale = 2 -- the images are drawn at 2x (tools/gen_shapes.py)
local hideName = "SmoothHide"

local ids = {}
local function asset(name)
    if ids[name] ~= nil then return ids[name] or nil end
    if not Util.canCustomAsset() then return nil end
    local data = require("shapes_data")[name]
    -- (a failed write or load is not tried again)
    ids[name] = false
    if not data then return nil end
    local path = Shape.Folder .. "/" .. name .. "-v1.png"
    local ok, id = pcall(function()
        if not isfile(path) then
            Util.makeFolders(path)
            writefile(path, data)
        end
        return (getcustomasset or getsynasset)(path)
    end)
    if ok and type(id) == "string" then ids[name] = id end
    return ids[name] or nil
end

-- Draws `stroke` (a UIStroke on `frame`) from an image. opts.RingZ: the outline's ZIndex among the frame's children,
-- over the ones near the edge (default: over all of them). Returns a handle: handle.active, handle.ring,
-- handle:Update(), handle:Destroy(); nil for a frame that lays out its children.
function Shape.smooth(frame, stroke, opts)
    opts = opts or {}
    if frame:FindFirstChildWhichIsA("UIGridStyleLayout") then return nil end
    local corner = frame:FindFirstChildOfClass("UICorner")
    local padding = frame:FindFirstChildOfClass("UIPadding")
    local ring = Util.create("ImageLabel", {
        Name = "SmoothEdge", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
        ZIndex = opts.RingZ or 999, ScaleType = Enum.ScaleType.Slice, SliceScale = 1 / imageScale, Active = false,
        Visible = false, Parent = frame,
    })
    -- (a UIPadding shrinks the frame's children: the image grows back over it)
    local function fitPadding()
        if not padding then return end
        local left, right = padding.PaddingLeft, padding.PaddingRight
        local top, bottom = padding.PaddingTop, padding.PaddingBottom
        ring.Position = UDim2.new(-left.Scale, -left.Offset, -top.Scale, -top.Offset)
        ring.Size = UDim2.new(1 + left.Scale + right.Scale, left.Offset + right.Offset, 1 + top.Scale + bottom.Scale, top.Offset + bottom.Offset)
    end
    fitPadding()
    local hide = Util.create("UIGradient", { Name = hideName, Transparency = NumberSequence.new(1), Enabled = false, Parent = stroke })
    local handle = { active = false, ring = ring, connections = {} }

    -- the edge effects' gradient (Window:SetEdgeGradient) goes with the outline that is shown
    local function moveGradients()
        local from, to = handle.active and stroke or ring, handle.active and ring or stroke
        for _, child in ipairs(from:GetChildren()) do
            if child:IsA("UIGradient") and child.Name ~= hideName then child.Parent = to end
        end
    end
    local function copy()
        if not handle.active then return end
        ring.ImageColor3, ring.ImageTransparency = stroke.Color, stroke.Transparency
        ring.Visible = stroke.Enabled
    end
    -- the radius as drawn: Roblox caps a corner at half the frame's short side (a pill), known from an offset size
    local function radius()
        local r = corner and math.floor(corner.CornerRadius.Offset + 0.5) or 0
        local size, auto = frame.Size, frame.AutomaticSize
        if size.Y.Scale == 0 and auto ~= Enum.AutomaticSize.Y and auto ~= Enum.AutomaticSize.XY then
            r = math.min(r, math.floor(size.Y.Offset / 2))
        end
        if size.X.Scale == 0 and auto ~= Enum.AutomaticSize.X and auto ~= Enum.AutomaticSize.XY then
            r = math.min(r, math.floor(size.X.Offset / 2))
        end
        return r
    end
    function handle:Update()
        local r = radius()
        local id = r > 0 and asset(("ring-%d-%d"):format(r, stroke.Thickness >= 1.25 and 15 or 10))
        handle.active = type(id) == "string"
        if handle.active then
            ring.Image = id
            ring.SliceCenter = Rect.new(r * imageScale, r * imageScale, (r + 2) * imageScale, (r + 2) * imageScale)
        end
        ring.Visible = handle.active and stroke.Enabled
        hide.Enabled = handle.active
        moveGradients()
        copy()
    end

    local function watch(object, property, callback)
        table.insert(handle.connections, object:GetPropertyChangedSignal(property):Connect(callback))
    end
    for _, property in ipairs({ "Color", "Transparency", "Enabled" }) do
        watch(stroke, property, copy)
    end
    watch(stroke, "Thickness", function() handle:Update() end)
    watch(frame, "Size", function() handle:Update() end)
    if padding then
        for _, property in ipairs({ "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" }) do
            watch(padding, property, fitPadding)
        end
    end
    if corner then watch(corner, "CornerRadius", function() handle:Update() end) end
    table.insert(handle.connections, stroke.ChildAdded:Connect(function(child)
        if handle.active and child:IsA("UIGradient") and child.Name ~= hideName then task.defer(moveGradients) end
    end))

    function handle:Destroy()
        for _, connection in ipairs(self.connections) do connection:Disconnect() end
        self.connections = {}
        self.active = false
        moveGradients()
        ring:Destroy()
        hide:Destroy()
    end

    handle:Update()
    return handle
end

return Shape
