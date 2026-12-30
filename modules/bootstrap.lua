local BASE = "https://raw.githubusercontent.com/sodjrhjso3938/Trade-nn2/refs/heads/main/modules/"

local modules = {
    "Config",
    "Database",
    "Scanner",
    "Balance",
    "Session",
    "Hop",
    "UI",
    "Main",
}

local env = getfenv()

for _, name in ipairs(modules) do
    local url = BASE .. name .. ".lua"
    local ok, src = pcall(function() return game:HttpGet(url) end)
    if not ok or type(src) ~= "string" or #src < 10 then
        error("[bootstrap] failed to fetch " .. name .. ": " .. tostring(src))
    end
    local fn, err = loadstring(src, "@" .. name)
    if not fn then
        error("[bootstrap] compile error in " .. name .. ": " .. tostring(err))
    end
    setfenv(fn, env)
    local okRun, runErr = pcall(fn)
    if not okRun then
        error("[bootstrap] runtime error in " .. name .. ": " .. tostring(runErr))
    end
end
