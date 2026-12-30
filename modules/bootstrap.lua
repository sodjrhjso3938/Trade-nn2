local BASE = "https://raw.githubusercontent.com/sodjrhjso3938/Trade-nn2/refs/heads/main/modules/"

local function loadModule(name)
    local url = BASE .. name .. ".lua"
    local src = game:HttpGet(url)
    local fn, err = loadstring(src, "@" .. name)
    if not fn then
        error("[bootstrap] compile error in " .. name .. ": " .. tostring(err))
    end
    local ok, result = pcall(fn)
    if not ok then
        error("[bootstrap] runtime error in " .. name .. ": " .. tostring(result))
    end
    return result or {}
end

local Config   = loadModule("Config")
local Database = loadModule("Database")
local Scanner  = loadModule("Scanner")
local Balance  = loadModule("Balance")
local Session  = loadModule("Session")
local Hop      = loadModule("Hop")
local UI       = loadModule("UI")
local Main     = loadModule("Main")

Main.run(Config, Database, Scanner, Balance, Session, Hop, UI)
