-- Organon: /organon
local _, ns = ...
local L = ns.L

SLASH_ORGANON1 = "/organon"

local commands = {}
ns.commands = commands   -- features add subcommands here: ns.commands.name = function(rest) end

function commands.config() ns.SettingsWindow.Toggle() end
function commands.about() ns.About.Show() end
commands.settings = commands.config   -- the same window, by the name people type
function commands.version() ns:Print(L["Version"], ns.version) end
function commands.junk(rest)
    if string.lower(rest or "") == "reset" then
        ns.JunkWindow.ResetPosition()
        ns:Print(L["Junk window position reset."])
    else
        ns:Print(L["Commands: /organon junk reset"])
    end
end
-- Diagnostic: four seconds after the command, lists what the mouse is over (the frames that take its clicks) and every
-- mouse-enabled frame of the settings window. Point at the control that does not react while you wait.
function commands.mouse()
    ns:Print("Point at the control now; reading in 4 seconds.")
    C_Timer.After(4, function()
        local foci = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
        for i, frame in ipairs(foci) do
            local name = frame and (frame.GetDebugName and frame:GetDebugName() or frame:GetName()) or "?"
            ns:Print("takes the mouse", i, name, "level", frame.GetFrameLevel and frame:GetFrameLevel() or "?")
        end
        local window = ns.SettingsWindow and ns.SettingsWindow.GetFrame and ns.SettingsWindow.GetFrame()
        local function walk(frame, depth)
            for _, child in ipairs({ frame:GetChildren() }) do
                if child.IsMouseEnabled and child:IsMouseEnabled() and child:IsShown() and depth <= 2 then
                    local name = child.GetDebugName and child:GetDebugName() or "?"
                    ns:Print("mouse on", depth, name, "level", child:GetFrameLevel(), "size", math.floor(child:GetWidth() or 0), math.floor(child:GetHeight() or 0))
                end
                walk(child, depth + 1)
            end
        end
        if window then walk(window, 1) end
    end)
end
-- Diagnostic: what the incinerator button next to the sort button is made of, and what the sort button's own frame is.
function commands.incinerator(rest)
    -- "/organon incinerator icon" (or plate, normal) switches that piece off or on, to see which one draws what
    local part = (rest or ""):lower()
    local b = ns.Incinerator and ns.Incinerator.Get and ns.Incinerator.Get()
    -- "/organon incinerator size 12" sets the picture's width and height, to see whether what is drawn follows it
    local n = tonumber(part:match("^size%s+(%d+)"))
    if b and n then
        b.icon:SetSize(n, n)
        ns:Print("icon size now", n, "rect", b.icon:GetRect())
        return
    end
    if b and part ~= "" then
        local piece = part == "icon" and b.icon or part == "plate" and b.plate or part == "normal" and b:GetNormalTexture() or nil
        if piece then
            piece.organonOff = not piece.organonOff
            piece:SetAlpha(piece.organonOff and 0 or 1)
            ns:Print(part, piece.organonOff and "hidden" or "shown")
            return
        end
    end
    local function tex(t)
        if not t then return "none" end
        return (t.GetAtlas and t:GetAtlas()) or (t.GetTexture and tostring(t:GetTexture())) or "?"
    end
    local function dump(label, b)
        if not b then ns:Print(label, "missing") return end
        ns:Print(label, "scale", b.GetScale and b:GetScale() or "?", "effective", b.GetEffectiveScale and b:GetEffectiveScale() or "?", "size", math.floor(b:GetWidth() or 0) .. "x" .. math.floor(b:GetHeight() or 0), "shown", b:IsShown() and "yes" or "no",
            "level", b.GetFrameLevel and b:GetFrameLevel() or "?", "strata", b.GetFrameStrata and b:GetFrameStrata() or "?", "normal", tex(b.GetNormalTexture and b:GetNormalTexture()), "pushed", tex(b.GetPushedTexture and b:GetPushedTexture()))
        if b.GetRegions then
            for i = 1, select("#", b:GetRegions()) do
                local r = select(i, b:GetRegions())
                if r and r.GetObjectType and r:GetObjectType() == "Texture" then
                    ns:Print("   region", i, r:GetDrawLayer(), tex(r), math.floor(r:GetWidth() or 0) .. "x" .. math.floor(r:GetHeight() or 0), r:IsShown() and "shown" or "hidden",
                        "alpha", r.GetAlpha and r:GetAlpha() or "?", "rect", r.GetRect and table.concat({ math.floor((select(1, r:GetRect()) or 0) * 10) / 10, math.floor((select(2, r:GetRect()) or 0) * 10) / 10, math.floor((select(3, r:GetRect()) or 0) * 10) / 10, math.floor((select(4, r:GetRect()) or 0) * 10) / 10 }, ",") or "?")
                end
            end
        end
    end
    dump("sort", _G.BagItemAutoSortButton)
    dump("incinerator", ns.Incinerator and ns.Incinerator.Get and ns.Incinerator.Get())
end
function commands.help() ns:Print(L["Commands: /organon [config | about | version | lfg | junk]"]) end

SlashCmdList["ORGANON"] = function(input)
    local command, rest = string.match(input or "", "^(%S*)%s*(.-)%s*$")
    command = string.lower(command or "")
    if command == "" then command = "config" end
    local handler = commands[command]
    if handler then
        handler(rest)
    else
        ns:Print(L["Unknown command. Try /organon help."])
    end
end
