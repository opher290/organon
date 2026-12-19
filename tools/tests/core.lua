-- Core.lua and /organon: saved settings, module start-up and the slash command.
local W = dofile("tools/tests/fixtures/wow.lua")

local function case(name, fn)
    W.Reset()
    local ok, err = pcall(fn)
    if not ok then error("FAIL: " .. name .. "\n" .. tostring(err), 0) end
    print("PASS: " .. name)
end

local function hasMessage(pattern)
    for _, text in ipairs(W.messages) do
        if text:find(pattern) then return true end
    end
    return false
end

case("a fresh install saves every option off", function()
    local ns = W.Load(nil)
    assert(_G.Organon_DB == ns.db)
    assert(ns.db.profile.cooldownmanager.hideMounted == false)
    assert(ns.db.profile.cooldownmanager.hideOutOfCombat == false)
end)

case("saved values and unknown keys survive a login", function()
    local ns = W.Load({ profile = { cooldownmanager = { hideMounted = true, retired = 5 } } })
    assert(ns.db.profile.cooldownmanager.hideMounted == true)
    assert(ns.db.profile.cooldownmanager.retired == 5)
    assert(ns.db.profile.cooldownmanager.hideOutOfCombat == false)
end)

case("/organon lists every option with its state", function()
    W.Load({ profile = { cooldownmanager = { hideMounted = true } } })
    SlashCmdList.ORGANON("")
    assert(hasMessage("FlareUI 7%.3%.14"))
    assert(hasMessage("mounted.*On.*Hide While Mounted"))
    assert(hasMessage("outofcombat.*Off.*Hide Out of Combat"))
end)

case("/organon <option> switches it and says so", function()
    local ns = W.Load(nil)
    SlashCmdList.ORGANON(" Mounted ")
    assert(ns.db.profile.cooldownmanager.hideMounted == true)
    assert(hasMessage("Hide While Mounted: On"))
    SlashCmdList.ORGANON("mounted")
    assert(ns.db.profile.cooldownmanager.hideMounted == false)
end)

case("/organon with an unknown option points to the list", function()
    W.Load(nil)
    SlashCmdList.ORGANON("nope")
    assert(hasMessage("No option called nope"))
end)

case("a module that fails to start is reported and the rest still start", function()
    local ns = W.Load(nil)
    local started = false
    ns.modules, ns.moduleOrder = {}, {}
    ns.RegisterModule("Broken", { Init = function() error("boom") end })
    ns.RegisterModule("Fine", { Init = function() started = true end })
    ns.StartModules()
    assert(hasMessage("Broken"))
    assert(started)
end)

case("a module whose ShouldLoad says no is not started", function()
    local ns = W.Load(nil)
    local started = false
    ns.modules, ns.moduleOrder = {}, {}
    ns.RegisterModule("Off", { ShouldLoad = function() return false end, Init = function() started = true end })
    ns.StartModules()
    assert(not started)
end)
