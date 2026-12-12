-- card:Spacer(8) or card:Spacer({ Height = 8 }) - empty room between rows: 8 px more than the card's usual spacing
-- (e.g. a little air under a tracker card's title, or between two groups that need no line).
local Util = require("util")
local Base = require("elements/base")

return function(card, cfg)
    local height = tonumber(cfg) or (type(cfg) == "table" and tonumber(cfg.Height)) or 6
    -- (the card's list already puts its spacing on both sides of this frame: it adds only what is asked)
    local spacing = card.compact and 2 or 4
    local holder = Util.create("Frame", { Name = "Spacer", BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, math.max(0, height - spacing)), LayoutOrder = card:_order(), Parent = card.body })
    local element = Base.element(card, "Spacer", {}, holder, nil, nil)
    function element:SetHeight(px) holder.Size = UDim2.new(1, 0, 0, math.max(0, (tonumber(px) or 0) - spacing)) end
    return element
end
