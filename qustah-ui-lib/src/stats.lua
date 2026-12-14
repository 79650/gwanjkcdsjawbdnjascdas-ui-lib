-- Shared FPS / ping sampler (one RenderStepped counter for the whole library, started on first use).
-- Stats.fps, Stats.ping (round-trip ms), Stats.history.fps / .ping (last 60 samples, one every 0.5 s).
local Util = require("util")

local Services = Util.Services

local Stats = { fps = 0, ping = 0, history = { fps = {}, ping = {} }, running = false }
local listeners = {}
local HISTORY = 60

-- the ping Roblox itself shows (Shift+F3 / Performance Stats: Stats.Network.ServerStatsItem["Data Ping"], ms, kept
-- up to date); when that cannot be read, GetNetworkPing doubled (which Roblox refreshes only every ~5 s)
function Stats.readPing()
    local ok, value = pcall(function() return Services.Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
    if ok and type(value) == "number" and value > 0 then return math.floor(value + 0.5) end
    ok, value = pcall(function() return Services.Players.LocalPlayer:GetNetworkPing() * 2000 end)
    if ok and type(value) == "number" then return math.floor(value + 0.5) end
    return nil
end

function Stats.start(maid)
    if Stats.running then return end
    Stats.running = true
    local frames, last = 0, os.clock()
    maid:connect(Services.RunService.RenderStepped, function() frames = frames + 1 end)
    task.spawn(function()
        while Stats.running do
            task.wait(0.5)
            if not Stats.running then break end
            local now = os.clock()
            Stats.fps = math.floor(frames / math.max(now - last, 1e-3) + 0.5)
            frames, last = 0, now
            Stats.ping = Stats.readPing() or Stats.ping
            for key, value in pairs({ fps = Stats.fps, ping = Stats.ping }) do
                local list = Stats.history[key]
                list[#list + 1] = value
                if #list > HISTORY then table.remove(list, 1) end
            end
            for _, listener in ipairs(listeners) do Util.safe(listener, Stats) end
        end
    end)
    maid:give(function() Stats.running = false end)
end

-- Runs callback(Stats) after every sample; returns a function that removes it.
function Stats.listen(callback)
    listeners[#listeners + 1] = callback
    return function()
        local index = table.find(listeners, callback)
        if index then table.remove(listeners, index) end
    end
end

return Stats
