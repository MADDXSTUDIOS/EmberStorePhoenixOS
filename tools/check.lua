-- Checks apps.cfg before it goes live. Every Phoenix OS computer reads this file
-- straight from GitHub, so a mistake in it breaks the Ember Store for everyone.
--   lua tools/check.lua            (also run by GitHub on every push and pull request)
local path = arg and arg[1] or "apps.cfg"
local f = assert(io.open(path, "rb"))
local text = f:read("*a")
f:close()

local problems = {}
local function bad(where, what) problems[#problems + 1] = where .. ": " .. what end

local fn, err = (loadstring or load)("return " .. text)
if not fn then
    print("apps.cfg isn't valid Lua: " .. tostring(err))
    os.exit(1)
end
local ok, list = pcall(fn)
if not ok or type(list) ~= "table" then
    print("apps.cfg doesn't give a list of apps: " .. tostring(list))
    os.exit(1)
end

local BADGES = { official = true, verified = true }
local seen = {}
for i, app in ipairs(list) do
    local where = "app " .. i .. (type(app) == "table" and type(app.id) == "string" and (" (" .. app.id .. ")") or "")
    if type(app) ~= "table" then bad(where, "isn't a table") else
        if type(app.id) ~= "string" or not app.id:match("^[%w%-]+$") then bad(where, "id must be letters, numbers and dashes") end
        if app.id and seen[app.id] then bad(where, "id is used twice") end
        if app.id then seen[app.id] = true end
        for _, k in ipairs({ "name", "author", "category", "summary" }) do
            if type(app[k]) ~= "string" or app[k] == "" then bad(where, k .. " is missing") end
        end
        if type(app.version) ~= "string" and type(app.versionUrl) ~= "string" then bad(where, "needs a version or a versionUrl") end
        if type(app.files) ~= "table" then bad(where, "files is missing") else
            if not app.files["main.lua"] then bad(where, "files has no main.lua") end
            for name, url in pairs(app.files) do
                if type(name) ~= "string" or name:find("%.%.") or name:sub(1, 1) == "/" then bad(where, "bad file name " .. tostring(name)) end
                if type(url) ~= "string" or not url:match("^https://") then bad(where, "file " .. tostring(name) .. " needs an https:// link") end
            end
        end
        if app.kind ~= nil and app.kind ~= "tool" then bad(where, "kind must be \"tool\" (or left out)") end
        if app.kind == "tool" and (type(app.command) ~= "string" or not app.command:match("^[%w_%-]+$")) then
            bad(where, "a Shell tool needs a command (letters, numbers, - and _)")
        end
        if app.badge ~= nil and not BADGES[app.badge] then bad(where, "badge must be \"official\" or \"verified\"") end
        if app.size ~= nil and type(app.size) ~= "number" then bad(where, "size must be a number") end
        for _, k in ipairs({ "icon", "iconBig" }) do
            local ic = app[k]
            if ic ~= nil then
                if type(ic) ~= "table" then bad(where, k .. " must be a table") else
                    for r, row in ipairs(ic) do
                        if type(row) ~= "table" or type(row[1]) ~= "string" or type(row[2]) ~= "string" or type(row[3]) ~= "string"
                            or #row[1] ~= #row[2] or #row[2] ~= #row[3] then
                            bad(where, k .. " row " .. r .. " is the wrong shape")
                        end
                    end
                end
            end
        end
    end
end
if #list == 0 then bad("apps.cfg", "has no apps in it") end

if #problems > 0 then
    print(#problems .. " problem(s) in apps.cfg:")
    for _, p in ipairs(problems) do print("  " .. p) end
    os.exit(1)
end
print("apps.cfg is fine: " .. #list .. " apps")
