-- Background textures behind the cards (Settings › Style › Texture). The tiles are part of the lib
-- (textures_data.lua, from tools/gen_textures.py): written once to QustahUI/textures and shown through getcustomasset,
-- so nothing is downloaded. Without getcustomasset there is no texture.
local Util = require("util")
local Theme = require("theme")

local Textures = {}
Textures.Folder = "QustahUI/textures"
Textures.order = { "None", "Dots", "Lines", "Grid", "Cross", "Plus", "Grain", "Hex", "Waves", "Checker", "Dashes", "Diamonds",
    "Stars", "Circles", "Triangles", "Zigzag", "Bricks" }

-- the layers of each texture: a tile repeated at `tile` px (`tile` x `height` when it is not square; without `tile`,
-- one image stretched over the page area)
Textures.styles = {
    Dots = { { file = "dots", tile = 14, transparency = 0.93, role = "heading" } },
    Lines = { { file = "lines", tile = 12, transparency = 0.95, role = "heading" } },
    Grid = { { file = "grid", tile = 24, transparency = 0.95, role = "heading" } },
    Cross = { { file = "cross", tile = 12, transparency = 0.95, role = "heading" } },
    Plus = { { file = "plus", tile = 16, transparency = 0.93, role = "heading" } },
    Grain = { { file = "grain", tile = 32, transparency = 0.9, role = "heading" } },
    Hex = { { file = "hex", tile = 15, height = 26, transparency = 0.95, role = "heading" } },
    Waves = { { file = "waves", tile = 24, height = 8, transparency = 0.94, role = "heading" } },
    Checker = { { file = "checker", tile = 16, transparency = 0.98, role = "heading" } },
    Dashes = { { file = "dashes", tile = 16, height = 8, transparency = 0.94, role = "heading" } },
    Diamonds = { { file = "diamonds", tile = 14, transparency = 0.95, role = "heading" } },
    Stars = { { file = "stars", tile = 32, transparency = 0.9, role = "heading" } },
    Circles = { { file = "circles", tile = 16, transparency = 0.95, role = "heading" } },
    Triangles = { { file = "triangles", tile = 16, transparency = 0.95, role = "heading" } },
    Zigzag = { { file = "zigzag", tile = 12, height = 8, transparency = 0.95, role = "heading" } },
    Bricks = { { file = "bricks", tile = 24, height = 12, transparency = 0.95, role = "heading" } },
}

local ids = {}
-- the getcustomasset id of a tile (written on first use), or nil
function Textures.asset(name)
    if ids[name] then return ids[name] end
    if not Util.canCustomAsset() then return nil end
    local data = require("textures_data")[name]
    if not data then return nil end
    local path = Textures.Folder .. "/" .. name .. "-v1.png"
    local ok, id = pcall(function()
        if not isfile(path) then
            Util.makeFolders(path)
            writefile(path, data)
        end
        return (getcustomasset or getsynasset)(path)
    end)
    if ok and type(id) == "string" then ids[name] = id return id end
    return nil
end

-- Puts the texture's layers into `parent` behind everything else in it (removes the old ones); false when it cannot be
-- shown here.
function Textures.apply(parent, name)
    for _, child in ipairs(parent:GetChildren()) do
        if child.Name == "Texture" then child:Destroy() end
    end
    local layers = Textures.styles[name]
    if not layers then return true end
    for index, layer in ipairs(layers) do
        local id = Textures.asset(layer.file)
        if not id then return false end
        local image = Util.create("ImageLabel", {
            Name = "Texture", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = id,
            ImageTransparency = layer.transparency, ZIndex = 0, LayoutOrder = index, Active = false, Parent = parent,
            ScaleType = layer.tile and Enum.ScaleType.Tile or Enum.ScaleType.Stretch,
            TileSize = layer.tile and UDim2.fromOffset(layer.tile, layer.height or layer.tile) or nil,
            ImageColor3 = Color3.new(0, 0, 0),
        })
        if layer.role then Theme.bind(image, "ImageColor3", layer.role) end
    end
    return true
end

return Textures
