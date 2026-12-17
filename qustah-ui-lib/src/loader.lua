-- Download strip: a thin pill at the top of the screen while the library downloads something (icon sheets, a
-- script's icon sheet) - "Qustāh  Downloading icons  ▬▬▬▭▭  62%". It only appears when a file is
-- really fetched (files already on disk show nothing) and fades out when everything is done.
-- Util.cacheFiles(files, done, fail, "icons") drives it; Loader.title is set by the first window (or setTitle).
local Util = require("util")
local Theme = require("theme")
local Shape = require("shape")

local create, corner, stroke, label = Util.create, Util.corner, Util.stroke, Util.label
local Loader = { jobs = {}, title = nil, enabled = true }
local ui -- { gui, pill, title, text, fill, percent, spinner }
local spin

local genv = (getgenv and getgenv()) or _G
-- a strip an earlier run left on screen (it was unloaded or broke mid-download) goes at once, not only when this
-- run downloads something: with every file already on disk this run never builds one and the old one stayed
if genv.__QustahLoaderGui then
    pcall(function() genv.__QustahLoaderGui:Destroy() end)
    genv.__QustahLoaderGui = nil
end
-- a job never ends later than this (a download that hangs past Util.downloadTimeout, a callback that broke)
local JOB_LIMIT = 45
local function build()
    -- a strip left by an earlier run of the script (a download that never finished there) goes first
    if genv.__QustahLoaderGui then pcall(function() genv.__QustahLoaderGui:Destroy() end) end
    local gui = Util.screenGui("QustahUI_Loading", 65)
    genv.__QustahLoaderGui = gui
    pcall(function() require("font").register(gui) end)
    local pill = create("Frame", {
        Name = "Loading", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26), Size = UDim2.fromOffset(0, 34),
        AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0, Parent = gui,
    })
    pill:SetAttribute("QFadedOut", true)
    Theme.bind(pill, "BackgroundColor3", "base")
    corner(pill, 17)
    local edge = stroke(pill)
    Theme.bind(edge, "Color", "line")
    Shape.smooth(pill, edge) -- (a smooth outline over the game: see shape.lua)
    local row = create("Frame", { Name = "Row", BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), Parent = pill })
    Util.list(row, 10, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
    Util.padding(row, 12, 16, 0, 0)
    local spinner = require("icons").themed(row, "loader-circle", 14, "muted", { Name = "Spinner", LayoutOrder = 1 })
    local title = label(row, "", 11, { Name = "Title", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), TextTruncate = Enum.TextTruncate.None, Font = Enum.Font.GothamBold, LayoutOrder = 2 })
    Theme.bind(title, "TextColor3", "heading")
    local text = label(row, "", 10, { Name = "Text", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), TextTruncate = Enum.TextTruncate.None, LayoutOrder = 3 })
    Theme.bind(text, "TextColor3", "muted")
    local track = create("Frame", { Name = "Track", Size = UDim2.fromOffset(110, 3), BorderSizePixel = 0, LayoutOrder = 4, Parent = row })
    Theme.bind(track, "BackgroundColor3", "input")
    corner(track, 2)
    local fill = create("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, Parent = track })
    Theme.bind(fill, "BackgroundColor3", "accent")
    corner(fill, 2)
    local percent = label(row, "", 10, { Name = "Percent", Size = UDim2.fromOffset(30, 34), TextXAlignment = Enum.TextXAlignment.Right, LayoutOrder = 5 })
    Theme.bind(percent, "TextColor3", "muted")
    pill.Visible = false
    ui = { gui = gui, pill = pill, title = title, text = text, fill = fill, percent = percent, spinner = spinner }
end

local building = false
local function render()
    if not Loader.enabled then return end
    local active = #Loader.jobs > 0
    -- (building the strip draws its spinner icon, which can start the lucide sheets' download: a second job that
    -- renders again. Built twice, the first strip was destroyed but kept as `ui`, and the second one sat on screen
    -- at 0 % forever. The inner render now waits for the build; the outer one shows both jobs.)
    if active and not ui then
        if building then return end
        building = true
        local ok, err = pcall(build)
        building = false
        if not ok then Util.log("[qustah-ui-lib] download strip: " .. tostring(err)) return end
    end
    if not ui then return end
    if active then
        local share = Loader.share()
        local newest = Loader.jobs[#Loader.jobs]
        ui.title.Text = Loader.title or "Loading"
        ui.text.Text = "Downloading " .. newest.label
        ui.percent.Text = math.floor(share * 100 + 0.5) .. "%"
        Util.tween(ui.fill, 0.2, { Size = UDim2.fromScale(math.max(share, 0.04), 1) })
        if not ui.pill.Visible or ui.pill:GetAttribute("QFadedOut") then
            ui.pill.Visible = true
            Util.fadeTree(ui.pill, 0.18, 0)
        end
        -- (a connection something else cut - a reused library whose earlier window took its connections along - is
        -- made again, or the bar would sit frozen at 0 %)
        if spin and not spin.Connected then spin = nil end
        if not spin then
            spin = Util.Services.RunService.Heartbeat:Connect(function(dt)
                if not ui then return end
                if ui.spinner then ui.spinner.Rotation = (ui.spinner.Rotation + dt * 360) % 360 end
                -- jobs past their limit are dropped; with none left the strip goes (even if a finish was missed)
                for index = #Loader.jobs, 1, -1 do
                    if os.clock() - Loader.jobs[index].began > JOB_LIMIT then table.remove(Loader.jobs, index) end
                end
                if #Loader.jobs == 0 then
                    task.defer(render)
                    return
                end
                -- (the bar keeps moving while a file is still coming)
                if #Loader.jobs > 0 then
                    local now = Loader.share()
                    ui.percent.Text = math.floor(now * 100 + 0.5) .. "%"
                    ui.fill.Size = UDim2.fromScale(math.max(now, 0.04), 1)
                end
            end)
        end
    else
        Loader.visible = false
        if spin then spin:Disconnect() spin = nil end
        if ui.pill.Visible and not ui.pill:GetAttribute("QFadedOut") then
            ui.fill.Size = UDim2.fromScale(1, 1)
            ui.percent.Text = "100%"
            Util.fadeTree(ui.pill, 0.25, 1)
            task.delay(0.26, function() if ui and #Loader.jobs == 0 then ui.pill.Visible = false end end)
        end
        return
    end
    Loader.visible = true
end

-- How far the downloads are (0-1): the files done, plus a guess for the ones still coming that grows with time
-- (up to 90% of a file) - one big file no longer sits at 0% until it is all there.
function Loader.share()
    local done, total = 0, 0
    local now = os.clock()
    for _, job in ipairs(Loader.jobs) do
        local coming = job.total - job.done
        local guess = coming > 0 and coming * 0.9 * (1 - math.exp(-(now - job.began) / 4)) or 0
        done, total = done + job.done + guess, total + job.total
    end
    return total > 0 and math.min(done / total, 1) or 0
end

-- A download of `total` files: job:step() after each one, job:finish() at the end (done or failed).
function Loader.start(what, total)
    local job = { label = tostring(what), total = math.max(1, total or 1), done = 0, began = os.clock() }
    function job.step() job.done = math.min(job.total, job.done + 1) render() end
    function job.finish()
        local index = table.find(Loader.jobs, job)
        if index then table.remove(Loader.jobs, index) end
        render()
    end
    Loader.jobs[#Loader.jobs + 1] = job
    render()
    return job
end

-- Yields until every download is done (or `seconds` have passed): a script can keep its window back until its
-- icons are there - Lib.Loader.Wait(30) before CreateWindow. Returns true when nothing is downloading any more.
function Loader.Wait(seconds)
    local started = os.clock()
    while #Loader.jobs > 0 and os.clock() - started < (tonumber(seconds) or 30) do task.wait(0.1) end
    return #Loader.jobs == 0
end
-- drops every job and hides the strip (the script unloads)
function Loader.clear()
    table.clear(Loader.jobs)
    render()
end

-- the first window's title (shown in the strip)
function Loader.setTitle(text)
    Loader.title = text
    if ui and #Loader.jobs > 0 then ui.title.Text = text end
end

return Loader
