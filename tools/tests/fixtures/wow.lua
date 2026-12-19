-- A small WoW client double for Organon's tests: frames with events, scripts, hooks and alpha, the
-- player's state (mounted, in a fight, on a taxi, a shapeshift form), the chat frame and slash commands.
-- W.Load() runs Organon's files in .toc order with one shared namespace, as the client does.
local W = {}

W.player = { mounted = false, taxi = false, form = nil, lockdown = false, affecting = false }
W.messages = {}
W.eventFrames = {}

local Frame = {}
Frame.__index = Frame

function Frame:RegisterEvent(event) self.events[event] = true; W.eventFrames[self] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:SetScript(kind, fn) self.scripts[kind] = fn end
function Frame:GetScript(kind) return self.scripts[kind] end
function Frame:HookScript(kind, fn)
    local old = self.scripts[kind]
    self.scripts[kind] = function(...)
        if old then old(...) end
        fn(...)
    end
end
function Frame:RunScript(kind, ...)
    local fn = self.scripts[kind]
    if fn then fn(self, ...) end
end
function Frame:Show() if not self.shown then self.shown = true; self:RunScript("OnShow") end end
function Frame:Hide() if self.shown then self.shown = false; self:RunScript("OnHide") end end
function Frame:IsShown() return self.shown end
function Frame:SetAlpha(alpha) self.alpha = alpha end
function Frame:GetAlpha() return self.alpha end

function W.NewFrame(name, shown)
    local f = setmetatable({ events = {}, scripts = {}, shown = shown ~= false, alpha = 1, name = name }, Frame)
    if name then _G[name] = f end
    return f
end

function W.Fire(event, ...)
    for f in pairs(W.eventFrames) do
        if f.events[event] then f:RunScript("OnEvent", event, ...) end
    end
end

-- the client's API
function _G.CreateFrame(_, name) return W.NewFrame(name) end
function _G.hooksecurefunc(target, name, fn)
    if type(target) == "string" then target, name, fn = _G, target, name end
    local old = target[name]
    target[name] = function(...)
        local a, b, c, d = old(...)
        fn(...)
        return a, b, c, d
    end
end
function _G.IsMounted() return W.player.mounted end
function _G.UnitOnTaxi() return W.player.taxi end
function _G.GetShapeshiftFormID() return W.player.form end
function _G.InCombatLockdown() return W.player.lockdown end
function _G.UnitAffectingCombat() return W.player.affecting end
_G.C_AddOns = { GetAddOnMetadata = function(addon, field)
    if addon == "FlareUI" and field == "Version" then return "7.3.14" end
end }
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) W.messages[#W.messages + 1] = text end }
_G.SlashCmdList = {}

-- Organon's files, in .toc order
function W.TocFiles()
    local files = {}
    for line in io.lines("Organon.toc") do
        if line:match("%.lua%s*$") and not line:match("^#") then
            files[#files + 1] = (line:gsub("\\", "/"):gsub("%s+$", ""))
        end
    end
    return files
end

-- Load the addon and run its start-up. saved: Organon_DB as the client would restore it.
function W.Load(saved)
    _G.Organon_DB = saved
    local ns = {}
    for _, path in ipairs(W.TocFiles()) do
        assert(loadfile(path))("Organon", ns)
    end
    W.Fire("ADDON_LOADED", "Organon")
    W.Fire("PLAYER_LOGIN")
    return ns
end

function W.Reset()
    W.player = { mounted = false, taxi = false, form = nil, lockdown = false, affecting = false }
    W.messages = {}
    W.eventFrames = {}
end

return W
