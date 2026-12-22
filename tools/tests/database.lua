-- Database: defaults fill in what is missing and never overwrite what a player saved.
local Helpers = dofile("tools/tests/helpers.lua")

local env, ns = Helpers.load("Organon")
env.OrganonDB = nil
ns.Database:Initialize()
assert(env.OrganonDB == ns.db, "ns.db is the saved variable")
assert(ns.db.dbVersion == 1, "a new database has a version")
assert(ns.db.window == nil, "no window position until the player moves it")

-- a saved position survives Initialize
env.OrganonDB = { window = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 10, y = -20 } }
ns.Database:Initialize()
assert(ns.db.window.x == 10 and ns.db.window.point == "TOPLEFT", "saved window position kept")
assert(ns.db.dbVersion == 1, "missing version filled in")

-- running it twice changes nothing
ns.Database:Initialize()
assert(ns.db.window.y == -20, "Initialize twice keeps the saved values")
print("PASS: database defaults")
