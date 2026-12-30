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
	return result
end

local Config = loadModule("Config")
Config.Database = loadModule("Database")(Config)
Config.Scanner = loadModule("Scanner")(Config)
Config.Balance = loadModule("Balance")(Config)
Config.Session = loadModule("Session")(Config)
Config.Hop = loadModule("Hop")(Config)
Config.UI = loadModule("UI")(Config)
Config.Main = loadModule("Main")(Config)

Config.Main.run()
