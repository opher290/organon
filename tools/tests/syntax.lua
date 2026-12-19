-- Parse every tracked or new Lua file without running addon code. Also catches the 200-locals limit,
-- which LuaJIT enforces as WoW's Lua 5.1 does.
local files = assert(io.popen('git ls-files --cached --others --exclude-standard -- "*.lua"'))
local count = 0
for path in files:lines() do
    assert(loadfile(path))
    count = count + 1
end
files:close()
assert(count > 0, "Run from the repository root")

-- every file the .toc lists exists
for line in io.lines("Organon.toc") do
    if line:match("%.lua%s*$") and not line:match("^#") then
        local path = line:gsub("\\", "/"):gsub("%s+$", "")
        assert(io.open(path), "The .toc lists a missing file: " .. path):close()
    end
end
print("PASS: parsed " .. count .. " Lua files")
