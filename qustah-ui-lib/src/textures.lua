-- Background textures behind the cards (Settings › Style › Texture). The tiles are part of the lib
-- (textures_data.lua, from tools/gen_textures.py): written once to QustahUI/textures and shown through getcustomasset,
-- so nothing is downloaded. Without getcustomasset there is no texture.
local Util = require("util")
local Theme = require("theme")

local Textures = {}
Textures.Folder = "QustahUI/textures"
Textures.order = { "None", "Dots", "Lines", "Grid", "Checker", "Zigzag", "Topo", "Dunes", "Marble", "Ripples",
    "Hex", "Seigaiha", "Waves", "Triangles", "Crosshatch", "Plus", "Bricks", "Stars", "Grain", "Circles",
    "Diamonds", "Chevron", "Cubes", "Rain", "Polka", "Weave", "Squares", "Circuit", "Bamboo", "Petals" }

-- the layers of each texture: a tile repeated at `tile` px (`tile` x `height` when it is not square; without `tile`,
-- one image stretched over the page area)
Textures.styles = {
    Dots = { { file = "dots", tile = 14, transparency = 0.93, role = "heading" } },
    Lines = { { file = "lines", tile = 12, transparency = 0.95, role = "heading" } },
    Grid = { { file = "grid", tile = 24, transparency = 0.95, role = "heading" } },
    Checker = { { file = "checker", tile = 16, transparency = 0.98, role = "heading" } },
    Zigzag = { { file = "zigzag", tile = 12, height = 8, transparency = 0.95, role = "heading" } },
    Topo = { { file = "topo", tile = 160, transparency = 0.92, role = "heading" } },
    Dunes = { { file = "dunes", tile = 160, transparency = 0.92, role = "heading" } },
    Marble = { { file = "marble", tile = 160, transparency = 0.92, role = "heading" } },
    Ripples = { { file = "ripples", tile = 160, transparency = 0.92, role = "heading" } },
    Hex = { { file = "hexes", tile = 23, height = 39, transparency = 0.93, role = "heading" } },
    Seigaiha = { { file = "seigaiha", tile = 46, height = 23, transparency = 0.93, role = "heading" } },
    Waves = { { file = "waves", tile = 45, height = 11, transparency = 0.93, role = "heading" } },
    Triangles = { { file = "triangles", tile = 20, height = 35, transparency = 0.95, role = "heading" } },
    Crosshatch = { { file = "crosshatch", tile = 14, transparency = 0.95, role = "heading" } },
    Plus = { { file = "plus", tile = 18, transparency = 0.92, role = "heading" } },
    Bricks = { { file = "bricks", tile = 28, height = 24, transparency = 0.95, role = "heading" } },
    Stars = { { file = "stars", tile = 160, transparency = 0.9, role = "heading" } },
    Grain = { { file = "grain", tile = 64, transparency = 0.88, role = "heading" } },
    Circles = { { file = "circles", tile = 20, transparency = 0.93, role = "heading" } },
    Diamonds = { { file = "diamonds", tile = 22, height = 26, transparency = 0.94, role = "heading" } },
    Chevron = { { file = "chevron", tile = 40, height = 9, transparency = 0.94, role = "heading" } },
    Cubes = { { file = "cubes", tile = 26, height = 45, transparency = 0.94, role = "heading" } },
    Rain = { { file = "rain", tile = 9, height = 34, transparency = 0.92, role = "heading" } },
    Polka = { { file = "polka", tile = 17, height = 34, transparency = 0.93, role = "heading" } },
    Weave = { { file = "weave", tile = 32, transparency = 0.9, role = "heading" } },
    Squares = { { file = "squares", tile = 24, transparency = 0.95, role = "heading" } },
    Circuit = { { file = "circuit", tile = 112, transparency = 0.92, role = "heading" } },
    Bamboo = { { file = "bamboo", tile = 130, height = 160, transparency = 0.93, role = "heading" } },
    Petals = { { file = "petals", tile = 160, transparency = 0.92, role = "heading" } },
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
