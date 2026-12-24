-- WoW runs Lua 5.1, but the test runner (LuaJIT) also accepts newer syntax. Refuse what 5.1 would not load.
local root = "Organon/"
local files = {}
local p = io.popen('find "' .. root .. '" -name "*.lua" -not -path "*/Libs/*"')
for line in p:lines() do files[#files + 1] = line end
p:close()
assert(#files > 0, "no Lua files found")
local bad = {}
for _, path in ipairs(files) do
    local n = 0
    for line in io.lines(path) do
        n = n + 1
        local code = line:gsub("%-%-.*$", ""):gsub('"[^"]*"', '""'):gsub("'[^']*'", "''")
        if code:match("%f[%w_]goto%f[^%w_]") or code:match("::[%a_][%w_]*::") then
            bad[#bad + 1] = path .. ":" .. n .. " uses goto or a label (not Lua 5.1)"
        end
        if code:match("%d%s*//%s*%d") then bad[#bad + 1] = path .. ":" .. n .. " uses // (not Lua 5.1)" end
        if code:match("[%w_%)]%s*[&|~]%s*[%w_%(]") and not code:match("~=") then
            bad[#bad + 1] = path .. ":" .. n .. " may use a bitwise operator (not Lua 5.1)"
        end
    end
end
if #bad > 0 then error(table.concat(bad, "\n")) end
print("PASS: Lua 5.1 syntax only (" .. #files .. " files)")
