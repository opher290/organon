-- /organon about opens the About card, which shows the version, the license and the privacy statement.
local Helpers = dofile("tools/tests/helpers.lua")

local env, ns = Helpers.load("Organon")
Helpers.fire(env, "ADDON_LOADED", "Organon")
Helpers.fire(env, "PLAYER_LOGIN")

assert(env.SlashCmdList.ORGANON, "/organon is registered")
assert(env.SLASH_ORGANON1 == "/organon", "the slash command name")
env.SlashCmdList.ORGANON("")
assert(ns.SettingsWindow.IsShown(), "/organon opens the window")

ns.About.Show()
local frame = ns.SettingsWindow.GetFrame()
local text = table.concat(Helpers.texts(frame), "\n")
assert(text:find("Version", 1, true) and text:find("0.1.0", 1, true), "the version comes from the .toc")
assert(text:find("GNU General Public License, version 3 or later", 1, true), "license statement")
assert(text:find("LICENSE file", 1, true), "points at the license file")
assert(text:find("uses none of its files", 1, true), "says what the FlareUI look borrows")
assert(text:find("collects nothing", 1, true), "privacy statement")
assert(text:find("OrganonDB", 1, true), "says where settings are saved")
assert(#env.sent == 0, "Organon sent no addon messages")

env.SlashCmdList.ORGANON("config")
assert(not ns.SettingsWindow.IsShown(), "/organon config toggles the window closed")
print("PASS: About page")
