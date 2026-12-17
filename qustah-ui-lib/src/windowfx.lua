-- Window looks and greetings:
--   Window:AddTag("BETA", { Color = "warning" | Color3, Style = "Solid" | "Soft" }) -> { SetText, SetColor, Remove }
--   CreateWindow({ Tags = { "BETA", { Text = "PRO", Color = Color3.fromRGB(240, 190, 80) } } })
--     Solid tags pick black or white text from the fill, so any colour stays readable.
--   Window:SetLiveBackground(on)  a slow drifting accent gradient behind the content (LiveBackground = true)
--   Window:SetAccentGlow(on)      the window edge breathes in the accent colour (AccentGlow = true)
--   Window:SetCorners(mode)       "Sharp" / "Normal" / "Round": how round every corner of the menu is (Corners = ...)
--   Window:SetCardStyle(style)    "Normal" / "Outlined": cards with their fill, or only their outline (Cards = ...)
--   Window:SetIconBoxes(on)       card title icons in a small accent-tinted box (IconBoxes = true)
--   Window:SetTexture(name)       "None" / "Dots" / "Lines" / "Grid": a faint pattern behind the cards (Texture = ...)
--   Window:SetEdgeGradient(on)    the window edge in the accent, bright at two corners and fading out between them
--                                 (on by default; EdgeGradient = false / Settings turns it off)
--   Welcome toast: "Signed in as <name>" the first time an account opens this UI (Welcome = false turns it off).
--   Window:SetBlur(on, size)      blurs the game behind while the menu is open (Blur = true / Settings)
--   Window:SetBackdrop(on, text)  a full-screen cover behind the menu: the theme's base colour with the window's texture
--                                 (Topo while it has none) and an optional line of text in the middle; for when the
--                                 game draws nothing (RunService:Set3dRenderingEnabled(false) leaves a blank white screen)
--   Changelog = { Version = "1.2", Title = "What's new", Items = { "Added ...", "Fixed ..." } }: shown once per
--     version, in a dialog; Window:ShowChangelog() opens it again (Settings › Info has a button).
local Util = require("util")
local Theme = require("theme")

local create, corner, stroke, label, tween = Util.create, Util.corner, Util.stroke, Util.label, Util.tween

-- relative luminance (WCAG) -> black or white text
-- the text colour on a tag's fill: dark or white, whichever reads better
local function readableOn(color)
    local function channel(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
    local luminance = 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
    local dark = 0.2126 * channel(18 / 255) + 0.7152 * channel(18 / 255) + 0.0722 * channel(22 / 255)
    return (luminance + 0.05) / (dark + 0.05) > 1.05 / (luminance + 0.05) and Color3.fromRGB(18, 18, 22) or Color3.new(1, 1, 1)
end

return function(Window)
    ------------------------------------------------------------------ tags
    function Window:AddTag(text, opts)
        if type(text) == "table" then opts, text = text, text.Text end
        opts = opts or {}
        self._tagCount = (self._tagCount or 0) + 1
        local tag = create("Frame", {
            Name = "Tag", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 16), BorderSizePixel = 0,
            LayoutOrder = 10 + self._tagCount, Parent = self.titleRow,
        })
        corner(tag, 5)
        Util.padding(tag, 6, 6, 0, 0)
        local caption = label(tag, tostring(text or ""), 8, {
            Name = "Text", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), Font = Enum.Font.GothamBold,
            TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.None,
        })
        local edge = stroke(tag, nil, 0.6)
        local color, style = opts.Color or "accent", opts.Style == "Soft" and "Soft" or "Solid"
        local function paint()
            local fill = typeof(color) == "Color3" and color or Theme.get(color)
            if style == "Soft" then
                tag.BackgroundColor3, tag.BackgroundTransparency = fill, 0.84
                caption.TextColor3, edge.Color, edge.Transparency = fill, fill, 0.55
            else
                tag.BackgroundColor3, tag.BackgroundTransparency = fill, 0
                caption.TextColor3, edge.Color, edge.Transparency = readableOn(fill), fill, 1
            end
        end
        paint()
        require("words").Apply(caption)
        local alive = true
        Theme.onChange(function() if alive and tag.Parent then paint() end end)
        local handle = { Frame = tag }
        function handle:SetText(value) caption.Text = tostring(value) end
        function handle:SetColor(value) color = value or "accent" paint() end
        function handle:SetVisible(visible) tag.Visible = visible ~= false end
        -- the header text on the right makes room for the tags
        local window = self
        function handle:Remove()
            alive = false
            tag:Destroy()
            if window.alive then window:_updateLocation() end
        end
        task.defer(function() if window.alive then window:_updateLocation() end end)
        return handle
    end

    ------------------------------------------------------------------ live background
    function Window:SetLiveBackground(on)
        self.liveBackground = on == true
        if self._live then self._live.connection:Disconnect() self._live.frame:Destroy() self._live = nil end
        if not self.liveBackground then return end
        local frame = create("Frame", { Name = "LiveBackground", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 0, Active = false, Parent = self.main })
        corner(frame, 12)
        Theme.bind(frame, "BackgroundColor3", "accent")
        local gradient = create("UIGradient", {
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.35, 0.985),
                NumberSequenceKeypoint.new(0.7, 0.95), NumberSequenceKeypoint.new(1, 0.995),
            }),
            Parent = frame,
        })
        local started, last = os.clock(), 0
        local stop = Util.animateInView(frame, Util.Services.RunService.Heartbeat, function()
            local now = os.clock()
            if now - last < 1 / 24 then return end
            last = now
            local t = now - started
            gradient.Rotation = (t * 9) % 360
            gradient.Offset = Vector2.new(math.sin(t * 0.21) * 0.25, math.cos(t * 0.17) * 0.25)
        end)
        self.maid:give(stop)
        self._live = { frame = frame, gradient = gradient, connection = { Disconnect = stop } }
    end

    ------------------------------------------------------------------ accent glow on the window edge
    function Window:SetAccentGlow(on)
        self.accentGlow = on == true
        if self._glowConnection then self._glowConnection:Disconnect() self._glowConnection = nil end
        local edge = self.mainStroke
        if not edge then return end
        if not self.accentGlow then
            Theme.bind(edge, "Color", self.edgeGradient and "accent" or "edge")
            Util.setRest(edge, 0) edge.Thickness = self.edgeGradient and 1.5 or 1
            return
        end
        Theme.bind(edge, "Color", "accent")
        edge.Thickness = 1.5
        local last = 0
        local stop = Util.animateInView(self.main, Util.Services.RunService.Heartbeat, function()
            local now = os.clock()
            if now - last < 1 / 30 then return end
            last = now
            Util.setRest(edge, 0.55 + math.sin(now * 2.1) * 0.25)
        end)
        self._glowConnection = { Disconnect = stop }
        self.maid:give(stop)
    end

    ------------------------------------------------------------------ corners and cards
    function Window:SetCorners(mode)
        Util.setRoundness(mode)
        self.corners = Util.Roundness
    end
    local function restyleCards(window)
        for card in pairs(window._cards or {}) do pcall(card._style, card) end
    end
    function Window:SetCardStyle(style)
        self.cardStyle = style == "Outlined" and "Outlined" or "Normal"
        restyleCards(self)
    end
    function Window:SetIconBoxes(on)
        self.iconBoxes = on == true
        restyleCards(self)
    end
    function Window:SetTexture(name)
        local Textures = require("textures")
        name = Textures.styles[name] and name or "None"
        -- (in the body, not the pages: the pattern starts right under the header line)
        if not self.body then return false end
        local shown = Textures.apply(self.body, name)
        self.texture = shown and name or "None"
        return shown
    end

    ------------------------------------------------------------------ backdrop
    function Window:SetBackdrop(on, text)
        if self._backdrop then
            self._backdrop:Destroy()
            self._backdrop = nil
        end
        if not on or not self.gui then return end
        -- (its own ScreenGui one DisplayOrder under the menu's: over the game's own GUI, under the menu)
        local gui = Util.screenGui("QustahUI_Backdrop", self.gui.DisplayOrder - 1)
        self._backdrop = gui
        self.maid:give(gui)
        local fill = create("Frame", { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, Parent = gui })
        Theme.bind(fill, "BackgroundColor3", "base")
        local Textures = require("textures")
        Textures.apply(fill, (self.texture and self.texture ~= "None") and self.texture or "Topo")
        if text and text ~= "" then
            local caption = label(fill, text, 14, {
                Name = "Caption", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -40),
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2,
            })
            Theme.bind(caption, "TextColor3", "muted")
        end
    end

    ------------------------------------------------------------------ gradient edge
    function Window:SetEdgeGradient(on)
        self.edgeGradient = on == true
        local edge = self.mainStroke
        if not edge then return end
        if self._edgeGradient then self._edgeGradient:Destroy() self._edgeGradient = nil end
        if self.edgeGradient then
            -- (top-left and bottom-right corners lit at 50 %, the middle of each side clear)
            self._edgeGradient = create("UIGradient", {
                Name = "EdgeGradient", Rotation = 35, Parent = edge,
                Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0.5) }),
            })
        end
        self:SetAccentGlow(self.accentGlow)
    end

    ------------------------------------------------------------------ background blur
    function Window:SetBlur(on, size)
        self.blur = on == true
        if size then self.blurSize = math.clamp(tonumber(size) or 12, 2, 40) end
        self:_applyBlur()
    end
    function Window:_applyBlur()
        local want = self.blur and self.alive and self.visible
        local effect = self._blurEffect
        if effect and not effect.Parent then effect = nil self._blurEffect = nil end -- the game cleared Lighting: make a new one
        if want and not effect then
            pcall(function()
                effect = Instance.new("BlurEffect")
                effect.Name = Util.secure and Util.Services.HttpService:GenerateGUID(false) or "QustahUIBlur"
                effect.Size = 0
                effect.Parent = Util.Services.Lighting
            end)
            self._blurEffect = effect
        end
        -- BlurEffect only reaches the 3D world, so a dark veil behind the window tones down the game's own GUI too
        local veil = self._blurVeil
        if want and not veil and self.gui then
            veil = create("Frame", {
                Name = "BlurVeil", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
                Size = UDim2.fromScale(1, 1), ZIndex = 0, Active = false, Parent = self.gui,
            })
            self._blurVeil = veil
        end
        if veil then tween(veil, 0.2, { BackgroundTransparency = want and 0.6 or 1 }) end
        if not effect then return end
        local target = want and (self.blurSize or 12) or 0
        tween(effect, 0.2, { Size = target })
        if not want then
            local token = {}
            self._blurToken = token
            task.delay(0.22, function()
                if self._blurToken == token and self._blurEffect == effect and not (self.blur and self.alive and self.visible) then
                    effect:Destroy()
                    self._blurEffect = nil
                    if self._blurVeil then self._blurVeil:Destroy() self._blurVeil = nil end
                end
            end)
        else
            self._blurToken = nil
        end
    end
    local setVisible = Window.SetVisible
    function Window:SetVisible(visible)
        setVisible(self, visible)
        if self.blur or self._blurEffect then self:_applyBlur() end
    end

    ------------------------------------------------------------------ small state kept on this PC
    -- (in <Folder>/state.json, so it works with SaveWindow = false too): welcome / changelog seen, welcome toast on
    -- Small per-folder memory (welcome toast, changelog, tour...) in <Folder>/state.json. A copy also lives in
    -- getgenv(), so without file access (or when a write fails) a re-run in the same game still remembers it.
    function Window:_state(key, value)
        local env = (getgenv and getgenv()) or _G
        env.__QustahUIState = env.__QustahUIState or {}
        local memory = env.__QustahUIState[self.Config.folder]
        if not memory then memory = {} env.__QustahUIState[self.Config.folder] = memory end
        if not self._stateData then
            local ok, data = pcall(self.Config.ReadJSON, self.Config, "state")
            self._stateData = ok and type(data) == "table" and data or {}
            for name, item in pairs(memory) do if self._stateData[name] == nil then self._stateData[name] = item end end
        end
        if value ~= nil then
            self._stateData[key] = value
            memory[key] = value
            pcall(self.Config.WriteJSON, self.Config, "state", self._stateData)
        end
        local result = self._stateData[key]
        if result == nil then result = memory[key] end
        return result
    end

    ------------------------------------------------------------------ changelog
    function Window:ShowChangelog()
        local log = self.cfg.Changelog
        if type(log) ~= "table" then return nil end
        local lines = {}
        for _, item in ipairs(log.Items or {}) do lines[#lines + 1] = "•  " .. tostring(item) end
        if log.Content then table.insert(lines, 1, tostring(log.Content) .. (#lines > 0 and "\n" or "")) end
        return self:Dialog({
            Title = tostring(log.Title or ("What's new" .. (log.Version and (" in " .. tostring(log.Version)) or ""))),
            Icon = log.Icon or "sparkles", Content = table.concat(lines, "\n"),
            Buttons = { { Title = log.Button or "Got it", Style = "Primary" } },
        })
    end
    -- Changelog = { Version, Items, History = { { Version = "1.1", Items = {...} }, ... } }: every version's notes,
    -- newest first (Settings › Info › Version history)
    function Window:ShowVersionHistory()
        local log = self.cfg.Changelog
        if type(log) ~= "table" then return nil end
        local versions = { { Version = log.Version, Items = log.Items, Current = true } }
        for _, entry in ipairs(type(log.History) == "table" and log.History or {}) do versions[#versions + 1] = entry end
        local blocks = {}
        for index, entry in ipairs(versions) do
            if index > 6 then blocks[#blocks + 1] = "<font transparency=\"0.4\">and " .. (#versions - 6) .. " older</font>" break end
            local lines = { "<b>" .. tostring(entry.Version or "?") .. "</b>" .. (entry.Current and "  <font transparency=\"0.4\">current</font>" or "") }
            for count, item in ipairs(entry.Items or {}) do
                if count > 6 then lines[#lines + 1] = "   …" break end
                lines[#lines + 1] = "•  " .. tostring(item):gsub("<", "&lt;")
            end
            blocks[#blocks + 1] = table.concat(lines, "\n")
        end
        return self:Dialog({ Title = "Version history", Icon = "history", Content = table.concat(blocks, "\n\n"),
            Buttons = { { Title = "Close", Style = "Primary" } } })
    end
    function Window:_changelog()
        local log = self.cfg.Changelog
        if type(log) ~= "table" then return end
        local version = tostring(log.Version or self.Version or "")
        if self:_state("changelogSeen") == version then return end
        self:_state("changelogSeen", version)
        task.delay(tonumber(log.Delay) or 1, function()
            if self.alive and not self._dialog then self:ShowChangelog() end
        end)
    end

    ------------------------------------------------------------------ welcome
    function Window:_welcome()
        if self.cfg.Welcome == false or self.anonymous then return end
        if self:_state("welcomeToast") == false then return end
        local player = Util.Services.Players.LocalPlayer
        if not player then return end
        local id = tostring(player.UserId)
        if self:_state("welcomed") == id then return end
        self:_state("welcomed", id)
        task.delay(0.6, function()
            if not self.alive or self.anonymous then return end
            self:Toast({ Text = "Signed in as <b>" .. tostring(player.DisplayName or player.Name) .. "</b>", Image = Util.avatar(player.UserId), Duration = 3.5 })
        end)
    end

    function Window:_buildFx()
        local cfg = self.cfg
        for _, item in ipairs(type(cfg.Tags) == "table" and cfg.Tags or {}) do self:AddTag(item) end
        local memory = self.memory or {}
        local live = memory.liveBackground
        if live == nil then live = cfg.LiveBackground == true end
        if live then self:SetLiveBackground(true) end
        local glow = memory.accentGlow
        if glow == nil then glow = cfg.AccentGlow == true end
        if glow then self:SetAccentGlow(true) end
        self:SetEdgeGradient(cfg.EdgeGradient ~= false)
        if cfg.Corners then self:SetCorners(cfg.Corners) end
        self.cardStyle = cfg.Cards == "Outlined" and "Outlined" or "Normal"
        self.iconBoxes = cfg.IconBoxes == true
        if cfg.Texture then self:SetTexture(cfg.Texture) end
        local blur = memory.blur
        if blur == nil then blur = cfg.Blur == true end
        -- (BlurSize holds even when the blur starts off and the Settings switch turns it on later)
        if tonumber(cfg.BlurSize) then self.blurSize = math.clamp(tonumber(cfg.BlurSize), 2, 40) end
        if blur then self:SetBlur(true) end
        self.maid:give(function() self.blur = false self:_applyBlur() end)
        -- a theme that blurs the game (Glass): on with it; off again after it unless the Blur game switch is on
        self._themeBlur = Theme.extras.blur == true
        if self._themeBlur then self:SetBlur(true) end
        self.maid:give(Theme.onExtras(function(extras)
            if not self.alive then return end
            local themed = extras.blur == true
            if themed == self._themeBlur then return end
            self._themeBlur = themed
            local own = self.flags.__ui_blur and self.flags.__ui_blur.Value == true
            self:SetBlur(themed or own)
        end))
        self:_welcome()
        self:_changelog()
        if self._autoTour then self:_autoTour() end
    end
end
