-- card:Label("text") or card:Label({ Title = "text", Color = Color3 }) - a wrapped line of muted text.
-- Dot = "success" (a theme role): a small coloured dot before the text (a connection, a state); :SetDot(role), nil
-- takes it away. AutoHide = true: the row is hidden while its text is empty (a status shown only when it says
-- something). The same text, colour or dot again changes nothing.
local Util = require("util")
local Theme = require("theme")
local Base = require("elements/base")

return function(card, cfg)
    local text = Util.label(card.body, "", 10, {
        Name = "Label", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        TextTruncate = Enum.TextTruncate.None, RichText = true, LayoutOrder = card:_order(),
    })
    local color = typeof(cfg.Color) == "Color3" and cfg.Color or "muted"
    Theme.bind(text, "TextColor3", color)
    local element = Base.element(card, "Label", {}, text, text, nil)
    local current, dot = tostring(cfg.Title or cfg.Text or ""), cfg.Dot
    local function render()
        -- (the dot is a RichText bullet in the role's colour: it wraps with the text and follows the theme)
        local shown = dot and current ~= "" and ('<font color="' .. tostring(Theme.toHex(dot)) .. '">●</font>  ' .. current) or current
        if text.Text ~= shown then text.Text = shown end
        if cfg.AutoHide then text.Visible = current ~= "" end
    end
    function element:Set(value)
        value = tostring(value == nil and "" or value)
        if value == current then return end
        current = value
        self.Value = value
        render()
    end
    function element:Get() return current end
    function element:SetColor(value)
        value = value or "muted"
        if value == color then return end
        color = value
        Theme.bind(text, "TextColor3", value)
    end
    function element:SetDot(role)
        if role == dot then return end
        dot = role
        render()
    end
    if Theme.onChange then element.Maid:give(Theme.onChange(function() if dot then text.Text = "" render() end end)) end
    element.Value = current
    render()
    return element
end
