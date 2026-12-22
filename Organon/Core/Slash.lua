-- Organon: /organon
local _, ns = ...
local L = ns.L

SLASH_ORGANON1 = "/organon"

local commands = {}
ns.commands = commands   -- features add subcommands here: ns.commands.name = function(rest) end

function commands.config() ns.SettingsWindow.Toggle() end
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
function commands.help() ns:Print(L["Commands: /organon [config | version | lfg | junk]"]) end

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
