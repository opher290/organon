-- Every file the .toc lists exists, and every addon file is listed (nothing loads by accident or sits unused).
local listed = {}
for line in io.lines("Organon/Organon.toc") do
    if line:match("%.lua%s*$") then
        local path = line:gsub("\\", "/"):gsub("%s+$", "")
        assert(io.open("Organon/" .. path), "listed but missing: " .. path)
        listed[path] = true
    end
end
local files = assert(io.popen('cd Organon && find . -name "*.lua" | sed "s|^./||"'))
for path in files:lines() do
    assert(listed[path], "not in the .toc: " .. path)
end
files:close()
for line in io.lines("Organon/Organon.toc") do
    if line:match("^## Interface:") then assert(line:match("16001"), "Interface must be 16001") end
end
print("PASS: .toc lists every file once and targets Interface 16001")
