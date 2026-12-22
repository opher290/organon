-- WoW client doubles for Organon's tests. Loads the real addon files, in .toc order, into one
-- environment; frames accept every call and remember the text they were given.
local Helpers = {}

local Frame = {}
local methods = {}
Frame.__index = function(self, key)
    if methods[key] then return methods[key] end
    -- any other method (CamelCase, as the client's are) is accepted and does nothing; a field is nil
    if type(key) == "string" and key:match("^%u") then return function() end end
end

function methods.SetText(self, text) self.text = text end
function methods.GetText(self) return self.text end
function methods.SetScript(self, key, fn) self.scripts[key] = fn end
function methods.GetScript(self, key) return self.scripts[key] end
function methods.HookScript(self, key, fn)
    local hooks = rawget(self, "hooks")
    if not hooks then hooks = {}; rawset(self, "hooks", hooks) end
    hooks[key] = hooks[key] or {}
    table.insert(hooks[key], fn)
end
function methods.RunScript(self, key, ...)
    local result
    if self.scripts[key] then result = self.scripts[key](self, ...) end
    for _, fn in ipairs((rawget(self, "hooks") or {})[key] or {}) do fn(self, ...) end
    return result
end
function methods.RegisterEvent(self, event) self.events[event] = true end
function methods.Show(self) self.shown = true; methods.RunScript(self, "OnShow") end
function methods.Hide(self) self.shown = false; methods.RunScript(self, "OnHide") end
function methods.SetShown(self, value) if value then self:Show() else self:Hide() end end
function methods.IsShown(self) return self.shown == true end
function methods.GetStringHeight() return 28 end
function methods.GetWidth() return 100 end
function methods.GetHeight() return 100 end
function methods.GetTop() return 500 end
function methods.GetBottom() return 400 end
function methods.GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function methods.GetFrameLevel() return 1 end
function methods.GetChildren() end
function methods.GetRegions() end
function methods.SetPoint() end
function methods.CreateFontString(self) return Helpers.newFrame(self) end
function methods.CreateTexture(self) return Helpers.newFrame(self) end
function methods.SetAtlas() return true end

function Helpers.newFrame(parent)
    local frame = setmetatable({ scripts = {}, events = {}, parent = parent }, Frame)
    if parent then
        local kids = rawget(parent, "kids")
        if not kids then kids = {}; rawset(parent, "kids", kids) end
        table.insert(kids, frame)
    end
    return frame
end

-- run the OnEnter hooks of every frame below root (the pointer going over each option in turn)
function Helpers.hoverAll(root)
    for _, kid in ipairs(rawget(root, "kids") or {}) do
        local hooks = rawget(kid, "hooks")
        if hooks and hooks.OnEnter then kid:RunScript("OnEnter") end
        Helpers.hoverAll(kid)
    end
end

-- the same for OnLeave
function Helpers.leaveAll(root)
    for _, kid in ipairs(rawget(root, "kids") or {}) do
        local hooks = rawget(kid, "hooks")
        if hooks and hooks.OnLeave then kid:RunScript("OnLeave") end
        Helpers.leaveAll(kid)
    end
end

-- every text set anywhere below a frame, in creation order
function Helpers.texts(root, found)
    found = found or {}
    for _, kid in ipairs(rawget(root, "kids") or {}) do
        if type(rawget(kid, "text")) == "string" then table.insert(found, kid.text) end
        Helpers.texts(kid, found)
    end
    return found
end

-- the Organon addon folder: the files in .toc order
local function tocFiles(folder)
    local files = {}
    for line in io.lines(folder .. "/Organon.toc") do
        if line:match("%.lua%s*$") then table.insert(files, (line:gsub("\\", "/"):gsub("%s+$", ""))) end
    end
    return files
end

local function tocField(folder, field)
    for line in io.lines(folder .. "/Organon.toc") do
        local value = line:match("^## " .. field .. ":%s*(.-)%s*$")
        if value then return value end
    end
end

-- Returns env, ns. options.notLast: stop before the named file (for tests of one piece).
function Helpers.load(folder, options)
    options = options or {}
    local env = {
        print = print, pairs = pairs, ipairs = ipairs, type = type, tostring = tostring, tonumber = tonumber,
        pcall = pcall, error = error, assert = assert, select = select, unpack = unpack, next = next,
        setmetatable = setmetatable, getmetatable = getmetatable, rawget = rawget, rawset = rawset,
        string = string, table = table, math = math,
        sent = {},     -- every addon message a file tried to send (there must be none)
    }
    env._G = env
    env.Settings = nil
    env.SlashCmdList = {}
    env.UIParent = Helpers.newFrame()
    env.geterrorhandler = function() return function(err) error(err, 0) end end
    env.frames = {}     -- every top-level frame the addon created
    env.CreateFrame = function(_, _, parent, template)
        local frame = Helpers.newFrame(parent)
        -- Blizzard's dropdown template carries a label of its own
        if type(template) == "string" and template:find("Dropdown", 1, true) then rawset(frame, "Text", Helpers.newFrame(frame)) end
        if not parent then table.insert(env.frames, frame) end
        return frame
    end
    env.C_AddOns = { GetAddOnMetadata = function(_, field) return tocField(folder, field) end }
    env.C_Timer = { After = function() end }
    local function trap(name) return function() table.insert(env.sent, name); error(name .. " must never be called", 0) end end
    env.SendAddonMessage = trap("SendAddonMessage")
    env.RegisterAddonMessagePrefix = trap("RegisterAddonMessagePrefix")
    env.C_ChatInfo = { SendAddonMessage = trap("C_ChatInfo.SendAddonMessage"),
                       RegisterAddonMessagePrefix = trap("C_ChatInfo.RegisterAddonMessagePrefix") }

    local ns = {}
    -- Embedded libraries are not run here (they need Blizzard's Edit Mode); a recording double stands in for LibEditMode.
    local callbacks = {}
    ns.LibEditMode = {
        frames = {}, callbacks = callbacks,
        AddFrame = function(_, frame, onMoved, default, name) ns.LibEditMode.frames[frame] = { onMoved = onMoved, default = default, name = name } end,
        RegisterCallback = function(_, event, fn) callbacks[event] = callbacks[event] or {}; table.insert(callbacks[event], fn) end,
    }
    for _, path in ipairs(tocFiles(folder)) do
      if not path:match("^Libs/") then
        local chunk = assert(loadfile(folder .. "/" .. path))
        setfenv(chunk, env)
        chunk("Organon", ns)
        if options.stopAfter == path then break end
      end
    end
    return env, ns
end

-- run a game event through the frames that registered for it
function Helpers.fire(env, event, ...)
    local ran = 0
    for _, frame in ipairs(env.frames) do
        if frame.events[event] and frame.scripts.OnEvent then
            frame.scripts.OnEvent(frame, event, ...)
            ran = ran + 1
        end
    end
    assert(ran > 0, "nothing registered for " .. event)
end

return Helpers
