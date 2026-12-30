local Services = {}
Services.Players = game:GetService("Players")
Services.GuiService = game:GetService("GuiService")
Services.UserInputService = game:GetService("UserInputService")
Services.VirtualInputManager = game:GetService("VirtualInputManager")
Services.TweenService = game:GetService("TweenService")
Services.ReplicatedStorage = game:GetService("ReplicatedStorage")
Services.TeleportService = game:GetService("TeleportService")
Services.HttpService = game:GetService("HttpService")
Services.LocalPlayer = Services.Players.LocalPlayer
Services.PlayerGui = Services.LocalPlayer:WaitForChild("PlayerGui")

local Config = {}
Config.Services = Services
Config.GH_HOST = "https://raw.githubusercontent." .. "com/"
Config.VALUES_URL = Config.GH_HOST .. "sodjrhjso3938/Trade-nn2/refs/heads/main/Asset-txt/mm2_supreme_values_full.txt"
Config.IDS_URL = Config.GH_HOST .. "sodjrhjso3938/Trade-nn2/refs/heads/main/Asset-txt/Id-value-mm2.txt"

Config.DEFAULT_MM2_PLACE_ID = 142823291
Config.ALLOWED_PLACE_IDS = {
	[142823291] = "MM2 Main",
	[335132309] = "MM2 Disguise",
	[636649648] = "MM2 Assassin",
}

Config.WAIT_TIME = 7
Config.REQUEST_DELAY = 1.5
Config.ROUND_COOLDOWN = 2.5
Config.TRADE_DISABLED_CHECK_TIME = 2.6
Config.STUCK_TIMEOUT = Config.WAIT_TIME + 2
Config.OFFER_CHANGE_COOLDOWN = 6.5
Config.MAX_TRADE_DURATION = 120
Config.SERVER_HOP_INTERVAL = 600
Config.SHOWCASE_COUNT = 4

Config.VAL_UNIT = 100
Config.PTS_COMMON = 1
Config.PTS_UNCOMMON = 3
Config.PTS_RARE = 7
Config.PTS_LEGEND = 20
Config.PTS_VINTAGE = 25
Config.PTS_HIGH_TIER = 150
Config.PTS_CHROMA_FALLBACK = 300

Config.RARITY_PROFILES = {
	{ Tier = "common", R = 106, G = 106, B = 106, Pts = Config.PTS_COMMON, Label = "Common" },
	{ Tier = "uncommon", R = 0, G = 255, B = 255, Pts = Config.PTS_UNCOMMON, Label = "Uncommon" },
	{ Tier = "rare", R = 0, G = 200, B = 0, Pts = Config.PTS_RARE, Label = "Rare" },
	{ Tier = "legendary", R = 220, G = 0, B = 5, Pts = Config.PTS_LEGEND, Label = "Legendary" },
	{ Tier = "vintage", R = 255, G = 215, B = 0, Pts = Config.PTS_VINTAGE, Label = "Vintage" },
	{ Tier = "godly", R = 255, G = 0, B = 179, Pts = Config.PTS_HIGH_TIER, Label = "Godly" },
	{ Tier = "ancient", R = 100, G = 10, B = 255, Pts = Config.PTS_HIGH_TIER, Label = "Ancient" },
}

Config.LINORIA = {
	Font = Enum.Font.Code,
	MainColor = Color3.fromRGB(28, 28, 28),
	BackgroundColor = Color3.fromRGB(20, 20, 20),
	SectionColor = Color3.fromRGB(24, 24, 24),
	AccentColor = Color3.fromRGB(115, 70, 225),
	AccentDark = Color3.fromRGB(78, 46, 155),
	OutlineColor = Color3.fromRGB(50, 50, 50),
	Black = Color3.fromRGB(0, 0, 0),
	FontColor = Color3.fromRGB(255, 255, 255),
	DimFontColor = Color3.fromRGB(175, 175, 175),
}

Config.MIN_FAIR_RATIO = 0.45
Config.MAX_PROFIT_RATIO = 0.60
Config.ENABLE_SHOWCASE = true
Config.ENABLE_CONSOLE_LOGS = true
Config.ENABLE_TRADE_LOGS = true
Config.ENABLE_AUTO_HOP = true
Config.forceRebalanceFlag = false

Config.ItemDatabaseByYearTypedTier = {}
Config.ItemDatabaseByYearType = {}
Config.ItemDatabaseByTypedTier = {}
Config.ItemDatabaseByType = {}
Config.ItemDatabaseByTier = {}
Config.ItemDatabaseFallback = {}
Config.PetNamesSet = {}
Config.WeaponInfoByAssetId = {}
Config.WeaponInfoByKey = {}
Config.TradeHistory = {}
Config.isDatabaseLoaded = false

local AccentCallbacks = {}
function Config.onThemeChanged(fn)
	table.insert(AccentCallbacks, fn)
end
function Config.setLinoriaAccent(newMain, newDark)
	Config.LINORIA.AccentColor = newMain
	Config.LINORIA.AccentDark = newDark
	for _, fn in ipairs(AccentCallbacks) do
		pcall(fn, newMain, newDark)
	end
end

return Config
