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
local ConfigModule = Config()

local DatabaseFactory = loadModule("Database")
local Database = DatabaseFactory(ConfigModule)
ConfigModule.Database = Database

local ScannerFactory = loadModule("Scanner")
local Scanner = ScannerFactory(ConfigModule)
ConfigModule.Scanner = Scanner

local BalanceFactory = loadModule("Balance")
local Balance = BalanceFactory(ConfigModule)
ConfigModule.Balance = Balance

local SessionFactory = loadModule("Session")
local Session = SessionFactory(ConfigModule)
ConfigModule.Session = Session

local HopFactory = loadModule("Hop")
local Hop = HopFactory(ConfigModule)
ConfigModule.Hop = Hop

local UIFactory = loadModule("UI")
local UI = UIFactory(ConfigModule)
ConfigModule.UI = UI

local MainFactory = loadModule("Main")
local Main = MainFactory(ConfigModule)
ConfigModule.Main = Main

Main.run()
