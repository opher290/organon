-- Parses every Lua file of the addon without running it.
local files = assert(io.popen('find Organon tools -name "*.lua" | sort'))
local count = 0
for path in files:lines() do
    assert(loadfile(path))
    count = count + 1
end
files:close()
assert(count > 0, "Run from the repository root")
print("PASS: parsed " .. count .. " Lua files")
