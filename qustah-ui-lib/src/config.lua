-- Configs: every element with a Flag is saved to <Folder>/configs/<name>.json.
-- Writes are crash-safe (Util.writeAtomic): an interrupted save never leaves a broken profile, and a profile caught
-- half way is restored from its .tmp on the next read (Config.Recovered lists those, the window shows a toast).
-- Window.Config:Save(name), :Load(name), :Delete(name), :List(), :SetAutoLoad(name), :LoadAutoLoad()
local Util = require("util")

local HttpService = Util.Services.HttpService

local Config = {}
Config.__index = Config

-- True when the executor has every named file function.
local function can(...)
    local available = {
        isfolder = isfolder, makefolder = makefolder, writefile = writefile, readfile = readfile,
        isfile = isfile, delfile = delfile, listfiles = listfiles,
    }
    for _, name in ipairs({ ... }) do
        if type(available[name]) ~= "function" then return false end
    end
    return true
end
-- Windows can't create files named con / prn / aux / nul / com1-9 / lpt1-9, and paths must stay short
local RESERVED = { con = true, prn = true, aux = true, nul = true }
for i = 1, 9 do RESERVED["com" .. i] = true RESERVED["lpt" .. i] = true end
local function cleanName(name)
    name = tostring(name or ""):gsub("[^%w_%- ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    name = name:sub(1, 60):gsub("%s+$", "")
    if RESERVED[name:lower()] then name = name .. "_" end
    return name
end

-- A profile's file name: letters with marks become plain ones first ("güç" -> "guc", not "g"), so two names don't land on
-- one file. (Folder names and other files keep cleanName: changing those would lose what is already saved there.)
local function profileName(name) return cleanName(Util.plainLetters(name)) end
Config.ProfileName = profileName

function Config.new(window, folder)
    local self = setmetatable({ window = window, folder = cleanName(folder) ~= "" and cleanName(folder) or "QustahUI" }, Config)
    self.path = self.folder .. "/configs"
    self.pending = {}  -- values for flags whose element does not exist yet (applied when it is created)
    self.Defaults = {} -- each flag's starting value (recorded when its element is created)
    self.Custom = {}   -- script data saved with the profile: Config:SetData(key, value)
    return self
end

-- Profile files name each setting in words: "__ui_accent" is saved as "ui accent", "sa_enabled" as "sa enabled".
-- The flags themselves keep their names; files with the old names still load.
function Config.fileKey(flag)
    return (tostring(flag):gsub("^__", ""):gsub("_", " "))
end
function Config.flagKey(key)
    key = tostring(key)
    if not key:find(" ", 1, true) then return key end -- (an older file: the flag's own name)
    local flag = key:gsub(" ", "_")
    if flag:sub(1, 3) == "ui_" then flag = "__" .. flag end
    return flag
end
-- The name a flag gets in a file: in words when that reads back as the same flag; a flag the words can't tell
-- ("ui_x", "Aim Bot") keeps its own name.
local function nameInFile(flag)
    local key = Config.fileKey(flag)
    return Config.flagKey(key) == flag and key or tostring(flag)
end
-- ...and back: a name that is a flag as it stands is that flag, anything else is read as words.
function Config:_flagOf(key)
    if self.Defaults[key] ~= nil or self.window.flags[key] then return key end
    return Config.flagKey(key)
end
-- A profile file keeps only the settings that differ from the defaults; reading one fills the rest back in from
-- them, so loading a profile also puts every unlisted setting back to its default.
local same
function Config:_toFile(flags)
    local out = {}
    for flag, value in pairs(flags or {}) do
        local default = self.Defaults[flag]
        if default == nil or not same(value, default) then out[nameInFile(flag)] = value end
    end
    return out
end
function Config:_fromFile(flags)
    local out = {}
    for flag, value in pairs(self.Defaults) do out[flag] = value end
    for key, value in pairs(flags or {}) do out[self:_flagOf(key)] = value end
    return out
end

-- Called by Window:_register once the element is fully built: remembers its default and applies a pending value.
function Config:_elementReady(flag, element)
    -- CreateWindow({ Defaults = { flag = value } }): the script's own starting values, in profile format (as a
    -- saved profile holds them); they become the defaults that reset and "changes" compare against
    -- (named either way: the flag, or in words as profile files have it - "ui accent")
    local presets = self.window.cfg.Defaults
    local preset -- (a preset of false counts: no "and / or" here)
    if type(presets) == "table" then
        preset = presets[flag]
        if preset == nil then preset = presets[Config.fileKey(flag)] end
    end
    if self.Defaults[flag] == nil and preset ~= nil then pcall(element._load, element, preset) end
    if self.Defaults[flag] == nil then
        local ok, value = pcall(element._save, element)
        if ok and value ~= nil then self.Defaults[flag] = value end
    end
    -- the reset button compares against this default
    if element._initReset then pcall(element._initReset, element, self.Defaults[flag]) end
    -- (loaded before the element existed, a flag with spaces waits under its words' name)
    local waiting = self.pending[flag] ~= nil and flag or Config.flagKey(flag)
    if waiting ~= flag and self.window.flags[waiting] then waiting = flag end
    local value = self.pending[waiting]
    if value ~= nil then
        self.pending[waiting] = nil
        self.applying = (self.applying or 0) + 1
        pcall(element._load, element, value)
        self.applying = self.applying - 1
    end
end

-- Custom data: anything JSON can hold (tables of numbers / strings / booleans), saved and loaded with profiles.
--   Window.Config:SetData("waypoints", { ... }), :GetData("waypoints"), :OnDataLoaded(function(custom) end)
function Config:SetData(key, value) self.Custom[tostring(key)] = value end
function Config:GetData(key) return self.Custom[tostring(key)] end
function Config:OnDataLoaded(callback)
    self._dataListeners = self._dataListeners or {}
    table.insert(self._dataListeners, callback)
end
function Config:_setCustom(custom)
    self.Custom = type(custom) == "table" and custom or {}
    for _, listener in ipairs(self._dataListeners or {}) do Util.safe(listener, self.Custom) end
end

-- the profile list and the autoload: <Folder>/profiles.json, <Folder>/autoload.txt
function Config:_scopeFile(name)
    return self.folder .. "/" .. name
end

function Config:_ensure()
    if not can("isfolder", "makefolder") then return false end
    if not isfolder(self.folder) then makefolder(self.folder) end
    if not isfolder(self.folder .. "/configs") then makefolder(self.folder .. "/configs") end
    if not isfolder(self.path) then makefolder(self.path) end
    return true
end

-- Returns true, or false and the reason.
function Config:Save(name)
    name = profileName(name)
    if name == "" then return false, "Empty config name" end
    if not can("writefile") then return false, "writefile is not available" end
    self:_ensure()
    local flags = self:Snapshot()
    local data = { version = 1, flags = self:_toFile(flags), custom = self.Custom }
    local ok, err = Util.writeAtomic(self.path .. "/" .. name .. ".json", Util.prettyJSON(data))
    if not ok then return false, err end
    self:_setActive(name, flags)
    return true
end

-- Writes a profile from a flag table (Snapshot format) without touching the current values.
function Config:SaveFlags(name, flags, custom)
    name = profileName(name)
    if name == "" then return false, "Empty config name" end
    if not can("writefile") then return false, "writefile is not available" end
    self:_ensure()
    local ok, err = Util.writeAtomic(self.path .. "/" .. name .. ".json", Util.prettyJSON({ version = 1, flags = self:_toFile(flags), custom = custom }))
    if not ok then return false, err end
    return true
end

-- Reads <file>; notes a recovery from an interrupted save.
function Config:_readFile(file, label)
    local data, info = Util.readJSON(file)
    if data and info == true then
        self.Recovered = self.Recovered or {}
        table.insert(self.Recovered, label or file)
        for _, listener in ipairs(self._recoverListeners or {}) do Util.safe(listener, label or file) end
    end
    return data, info
end
-- Config:OnRecovered(function(name) end): a file was restored from an interrupted save
function Config:OnRecovered(callback)
    self._recoverListeners = self._recoverListeners or {}
    table.insert(self._recoverListeners, callback)
end
function Config:_readProfile(name)
    if not can("readfile", "isfile") then return nil, "readfile is not available" end
    local data, problem = self:_readFile(self.path .. "/" .. name .. ".json", name)
    if not data then return nil, problem == "missing" and "Config not found" or "Config file is damaged" end
    if type(data.flags) ~= "table" then return nil, "Config file is damaged" end
    data.flags = self:_fromFile(data.flags)
    return data
end

function Config:Load(name)
    name = profileName(name)
    local data, err = self:_readProfile(name)
    if not data then return false, err end
    local failed = self:Apply(data.flags)
    self:_setCustom(data.custom)
    self:_setActive(name, data.flags)
    if failed > 0 then return true, failed .. " setting(s) could not be applied" end
    return true
end

-- Reads a profile's flags without applying them.
function Config:Read(name)
    local data, err = self:_readProfile(profileName(name))
    if not data then return nil, err end
    return data.flags, data.custom
end

-- The profile the current settings came from (nil = the script's defaults) and what it held.
-- Config.Active, Config:OnActiveChanged(fn), Config:Changes() -> number of settings that differ from it.
function Config:_setActive(name, flags)
    self.Active, self.ActiveFlags = name, flags
    for _, listener in ipairs(self._activeListeners or {}) do Util.safe(listener, name) end
end
function Config:OnActiveChanged(callback)
    self._activeListeners = self._activeListeners or {}
    table.insert(self._activeListeners, callback)
end
function same(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-6 end
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do if not same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end
Config.same = same
-- Settings that differ between the current values and a flag table (default: the active profile's).
function Config:Changes(flags)
    flags = flags or self.ActiveFlags or self.DefaultFlags or {}
    local count, names = 0, {}
    for flag, value in pairs(self:Snapshot()) do
        if flags[flag] ~= nil and not same(value, flags[flag]) then
            count = count + 1
            names[#names + 1] = flag
        end
    end
    return count, names
end

-- Share codes: "QUSTAH1:" .. base64(JSON { n = name, f = flags }).
function Config:Export(name)
    local flags, custom
    if name then flags, custom = self:Read(name) else flags, custom = self:Snapshot(), self.Custom end
    if not flags then return nil, "Config not found" end
    local data = { n = name or "Shared", f = flags }
    if type(custom) == "table" and next(custom) ~= nil then data.c = custom end
    return "QUSTAH1:" .. Util.base64encode(HttpService:JSONEncode(data))
end
-- Returns name, flags (nothing is saved or applied).
function Config:Decode(code)
    code = tostring(code or ""):gsub("%s", "")
    local body = code:match("^QUSTAH1:(.+)$")
    if not body then return nil, "Not a profile code" end
    local json = Util.base64decode(body)
    local ok, data = pcall(function() return HttpService:JSONDecode(json) end)
    if not ok or type(data) ~= "table" or type(data.f) ~= "table" then return nil, "The code is damaged or cut off" end
    return profileName(data.n) ~= "" and profileName(data.n) or "Imported", data.f, data.c
end
-- A free name: "pvp", "pvp 2", "pvp 3"...
function Config:FreeName(name)
    name = profileName(name)
    if name == "" or name:lower() == "default" then name = "Profile" end
    if not self:Exists(name) then return name end
    local index = 2
    while self:Exists(name .. " " .. index) do index = index + 1 end
    return name .. " " .. index
end

function Config:Delete(name)
    name = profileName(name)
    if self.Active == name then self:_setActive(nil, nil) end
    if not can("delfile", "isfile") then return false, "delfile is not available" end
    local file = self.path .. "/" .. name .. ".json"
    if not isfile(file) then return false, "Config not found" end
    local ok, err = pcall(delfile, file)
    for _, tmp in ipairs(Util.tmpFiles(file)) do if isfile(tmp) then pcall(delfile, tmp) end end
    return ok, not ok and tostring(err) or nil
end

function Config:List()
    local names = {}
    if not can("listfiles", "isfolder") or not isfolder(self.path) then return names end
    local ok, files = pcall(listfiles, self.path)
    if not ok or type(files) ~= "table" then return names end
    local seen = {}
    for _, file in ipairs(files) do
        -- (a profile whose first save was cut off only has its .tmp: listed, restored when read)
        local path = tostring(file):gsub("\\", "/")
        local name = path:match("([^/]+)%.json$") or path:match("([^/]+)%.json%.tmp%.txt$")
        local parent = path:match("^(.*)/[^/]+$") or ""
        if name and not seen[name] and (parent == "" or parent:sub(-#self.path) == self.path) then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

function Config:SetAutoLoad(name)
    if not can("writefile") then return false end
    self:_ensure()
    return Util.writeAtomic(self:_scopeFile("autoload.txt"), profileName(name))
end
function Config:GetAutoLoad()
    if not can("readfile", "isfile") or not isfile(self:_scopeFile("autoload.txt")) then return nil end
    local ok, name = pcall(readfile, self:_scopeFile("autoload.txt"))
    name = ok and profileName(name) or ""
    return name ~= "" and name or nil
end
-- Call once after the whole UI is built. With no autoload profile the keys of the Default profile come back from
-- keys.json (see below).
function Config:LoadAutoLoad()
    local name = self:GetAutoLoad()
    self._keysReady = true -- (keys.json is written only from here on: a key set while the UI is built is no change)
    if name and self:Exists(name) then return self:Load(name) end
    self:LoadKeys()
    return false, "No autoload config"
end

-- Key memory: while no profile is active (the Default profile), every key bind (Keybind elements and the keys bound
-- to toggles) saves itself to keys.json the moment it changes, so keys need no profile save. A loaded profile brings
-- its own keys and they are saved with that profile, as any setting; going back to Default brings keys.json back.
function Config:_keyElements()
    local list = {}
    for flag, element in pairs(self.window.flags) do
        if element.Type == "Keybind" or (element.Type == "Toggle" and element.SetBind) then list[flag] = element end
    end
    return list
end
function Config:SaveKeys()
    if not self._keysReady or self.Active ~= nil or (self.applying or 0) > 0 or self._loadingKeys then return false end
    if not can("writefile") then return false end
    local data = {}
    for flag, element in pairs(self:_keyElements()) do
        if element.Type == "Keybind" then
            local ok, value = pcall(element._save, element)
            data[nameInFile(flag)] = ok and value or "None"
        else
            data[nameInFile(flag)] = element.BindKey and element.BindKey.Name or "None"
        end
    end
    self:_ensure()
    return Util.writeAtomic(self:_scopeFile("keys.json"), Util.prettyJSON(data))
end
-- (several keys changed in one frame: one write)
function Config:_keysChanged()
    if not self._keysReady or self.Active ~= nil or (self.applying or 0) > 0 or self._loadingKeys then return end
    if self._keysQueued then return end
    self._keysQueued = true
    task.defer(function()
        self._keysQueued = false
        self:SaveKeys()
    end)
end
function Config:LoadKeys()
    if not can("readfile", "isfile") then return false end
    local data = self:_readFile(self:_scopeFile("keys.json"), "keys")
    if type(data) ~= "table" then return false end
    local elements = self:_keyElements()
    self._loadingKeys = true
    for key, value in pairs(data) do
        local element = elements[self:_flagOf(key)]
        if element and type(value) == "string" then
            local key = value ~= "None" and value or nil
            if element.Type == "Keybind" then
                pcall(element._load, element, value)
            else
                pcall(element.SetBind, element, key)
            end
        end
    end
    self._loadingKeys = false
    return true
end

-- Window memory: position / size of the window and the floating panels, in <Folder>/window.json.
function Config:ReadMemory()
    return self:_readFile(self.folder .. "/window.json", "window") or {}
end
function Config:WriteMemory(data)
    if not can("writefile") then return false end
    self:_ensure()
    return Util.writeAtomic(self.folder .. "/window.json", Util.prettyJSON(data))
end

-- Any small JSON file in the folder (custom themes...): Config:ReadJSON("themes"), :WriteJSON("themes", data)
function Config:ReadJSON(name)
    return self:_readFile(self.folder .. "/" .. cleanName(name) .. ".json", cleanName(name)) or {}
end
function Config:WriteJSON(name, data)
    if not can("writefile") then return false end
    self:_ensure()
    return Util.writeAtomic(self.folder .. "/" .. cleanName(name) .. ".json", Util.prettyJSON(data))
end

-- Profiles keep extra info (when saved) in <Folder>/profiles.json.
function Config:ReadMeta()
    return self:_readFile(self:_scopeFile("profiles.json"), "profiles") or {}
end
function Config:WriteMeta(data)
    if not can("writefile") then return false end
    self:_ensure()
    return Util.writeAtomic(self:_scopeFile("profiles.json"), HttpService:JSONEncode(data))
end

-- Snapshot of every flag right now (used as the locked "Default" profile).
function Config:Snapshot()
    local data = {}
    for flag, value in pairs(self.pending) do data[flag] = value end -- not created yet: keep what was loaded
    for flag, element in pairs(self.window.flags) do
        local ok, value = pcall(element._save, element)
        if ok and value ~= nil then data[flag] = value end
    end
    return data
end
function Config:Apply(flags)
    local failed = 0
    for flag, value in pairs(flags or {}) do
        local element = self.window.flags[flag]
        if element and self.Defaults[flag] == nil then -- (a load right after building: remember the start value first)
            local ok, current = pcall(element._save, element)
            if ok and current ~= nil then self.Defaults[flag] = current end
        end
        if not element then
            self.pending[flag] = value -- applied when the element is created
        else
            self.applying = (self.applying or 0) + 1
            if not pcall(element._load, element, value) then failed = failed + 1 end
            self.applying = self.applying - 1
        end
    end
    return failed
end
function Config:Exists(name)
    name = profileName(name)
    if not can("isfile") or name == "" then return false end
    local file = self.path .. "/" .. name .. ".json"
    for _, tmp in ipairs(Util.tmpFiles(file)) do if isfile(tmp) then return true end end
    return isfile(file)
end
function Config:Rename(old, new)
    old, new = profileName(old), profileName(new)
    if new == "" then return false, "Empty name" end
    if self:Exists(new) then return false, "A profile with that name exists" end
    if not can("readfile", "writefile", "delfile", "isfile") then return false, "File functions are not available" end
    local ok, text = pcall(readfile, self.path .. "/" .. old .. ".json")
    if not ok then return false, "Profile not found" end
    local written, err = Util.writeAtomic(self.path .. "/" .. new .. ".json", text)
    if not written then return false, err end
    pcall(delfile, self.path .. "/" .. old .. ".json")
    if self:GetAutoLoad() == old then self:SetAutoLoad(new) end
    if self.Active == old then self:_setActive(new, self.ActiveFlags) end
    return true
end
function Config:Copy(name, new)
    name, new = profileName(name), profileName(new)
    if self:Exists(new) then return false, "A profile with that name exists" end
    if not can("readfile", "writefile") then return false, "File functions are not available" end
    local ok, text = pcall(readfile, self.path .. "/" .. name .. ".json")
    if not ok then return false, "Profile not found" end
    return Util.writeAtomic(self.path .. "/" .. new .. ".json", text)
end
function Config:ClearAutoLoad()
    if can("delfile", "isfile") and isfile(self:_scopeFile("autoload.txt")) then pcall(delfile, self:_scopeFile("autoload.txt")) end
end

return Config
