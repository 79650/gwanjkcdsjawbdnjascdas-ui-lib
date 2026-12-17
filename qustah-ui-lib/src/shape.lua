-- Smooth rounded edges. Roblox draws a UICorner (and a UIStroke around it) with little antialiasing, so a rounded
-- frame over the bright game shows stair steps on its curves. Shape.smooth(frame, stroke) draws the frame's back and
-- outline from antialiased 9-slice images instead (shapes_data.lua, from tools/gen_shapes.py), written once to
-- QustahUI/shapes and shown through getcustomasset.
--
-- The frame keeps its UICorner, UIStroke, colours and transparency - the theme, Settings › Style › Corners and the edge
-- effects still set them - and those are copied onto the images; a UIGradient hides the frame's own back and outline.
-- A radius without an image (a flat sidebar dock: 0) or no getcustomasset shows the frame as it is.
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

local function sliced(name, zIndex, parent)
    return Util.create("ImageLabel", {
        Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = zIndex,
        ScaleType = Enum.ScaleType.Slice, SliceScale = 1 / imageScale, Active = false, Visible = false, Parent = parent,
    })
end

local function hider(parent)
    return Util.create("UIGradient", { Name = hideName, Transparency = NumberSequence.new(1), Enabled = false, Parent = parent })
end

-- Draws `frame`'s rounded back (and `stroke`, when given) from images. opts.FillZ: the back's ZIndex among the frame's
-- children (it should be the lowest, and is made first); opts.RingZ: the outline's, over the children near the edge.
-- Returns a handle: handle.active, handle:Update(), handle:Destroy().
function Shape.smooth(frame, stroke, opts)
    opts = opts or {}
    local corner = frame:FindFirstChildOfClass("UICorner")
    local handle = { active = false, connections = {} }
    local fill = sliced("SmoothBack", opts.FillZ or 0, frame)
    local ring = stroke and sliced("SmoothEdge", opts.RingZ or 9, frame)
    local hideBack = hider(frame)
    local hideEdge = stroke and hider(stroke)
    handle.fill, handle.ring = fill, ring

    local function radius() return corner and math.floor(corner.CornerRadius.Offset + 0.5) or 0 end
    -- the edge effects' gradient (Window:SetEdgeGradient) goes with the outline that is shown
    local function moveGradients()
        if not stroke then return end
        local from, to = handle.active and stroke or ring, handle.active and ring or stroke
        for _, child in ipairs(from:GetChildren()) do
            if child:IsA("UIGradient") and child.Name ~= hideName then child.Parent = to end
        end
    end
    local function copy()
        if not handle.active then return end
        fill.ImageColor3, fill.ImageTransparency = frame.BackgroundColor3, frame.BackgroundTransparency
        if ring then
            ring.ImageColor3, ring.ImageTransparency = stroke.Color, stroke.Transparency
            ring.Visible = stroke.Enabled
        end
    end
    function handle:Update()
        local r = radius()
        local fillId = r > 0 and asset("fill-" .. r)
        local ringId = fillId and stroke and asset(("ring-%d-%d"):format(r, stroke.Thickness >= 1.25 and 15 or 10))
        local active = fillId ~= nil and fillId ~= false and (not stroke or (ringId ~= nil and ringId ~= false))
        handle.active = active
        if active then
            local slice = Rect.new(r * imageScale, r * imageScale, (r + 2) * imageScale, (r + 2) * imageScale)
            fill.Image, fill.SliceCenter = fillId, slice
            if ring then ring.Image, ring.SliceCenter = ringId, slice end
        end
        fill.Visible, hideBack.Enabled = active, active
        if ring then
            ring.Visible, hideEdge.Enabled = active and stroke.Enabled, active
        end
        moveGradients()
        copy()
    end

    local function watch(object, property, callback)
        table.insert(handle.connections, object:GetPropertyChangedSignal(property):Connect(callback))
    end
    watch(frame, "BackgroundColor3", copy)
    watch(frame, "BackgroundTransparency", copy)
    if corner then watch(corner, "CornerRadius", function() handle:Update() end) end
    if stroke then
        for _, property in ipairs({ "Color", "Transparency", "Enabled" }) do
            watch(stroke, property, copy)
        end
        watch(stroke, "Thickness", function() handle:Update() end)
        table.insert(handle.connections, stroke.ChildAdded:Connect(function(child)
            if handle.active and child:IsA("UIGradient") and child.Name ~= hideName then task.defer(moveGradients) end
        end))
    end

    function handle:Destroy()
        for _, connection in ipairs(self.connections) do connection:Disconnect() end
        self.connections = {}
        self.active = false
        moveGradients()
        for _, object in ipairs({ fill, ring, hideBack, hideEdge }) do
            if object then object:Destroy() end
        end
    end

    handle:Update()
    return handle
end

return Shape
