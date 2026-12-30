local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local GH_HOST = "https://raw.githubusercontent." .. "com/"
local VALUES_URL = GH_HOST .. "sodjrhjso3938/Trade-nn2/refs/heads/main/Asset-txt/mm2_supreme_values_full.txt"
local IDS_URL = GH_HOST .. "sodjrhjso3938/Trade-nn2/refs/heads/main/Asset-txt/Id-value-mm2.txt"

local DEFAULT_MM2_PLACE_ID = 142823291
local ALLOWED_PLACE_IDS = {
	[142823291] = "MM2 Main",
	[335132309] = "MM2 Disguise",
	[636649648] = "MM2 Assassin",
}

local WAIT_TIME = 7
local REQUEST_DELAY = 1.5
local ROUND_COOLDOWN = 2.5
local TRADE_DISABLED_CHECK_TIME = 2.6
local STUCK_TIMEOUT = WAIT_TIME + 2
local OFFER_CHANGE_COOLDOWN = 6.5
local MAX_TRADE_DURATION = 120
local SERVER_HOP_INTERVAL = 600
local SHOWCASE_COUNT = 4

local VAL_UNIT = 100
local PTS_COMMON = 1
local PTS_UNCOMMON = 3
local PTS_RARE = 7
local PTS_LEGEND = 20
local PTS_VINTAGE = 25
local PTS_HIGH_TIER = 150
local PTS_CHROMA_FALLBACK = 300

local RARITY_PROFILES = {
	{ Tier = "common", R = 106, G = 106, B = 106, Pts = PTS_COMMON, Label = "Common" },
	{ Tier = "uncommon", R = 0, G = 255, B = 255, Pts = PTS_UNCOMMON, Label = "Uncommon" },
	{ Tier = "rare", R = 0, G = 200, B = 0, Pts = PTS_RARE, Label = "Rare" },
	{ Tier = "legendary", R = 220, G = 0, B = 5, Pts = PTS_LEGEND, Label = "Legendary" },
	{ Tier = "vintage", R = 255, G = 215, B = 0, Pts = PTS_VINTAGE, Label = "Vintage" },
	{ Tier = "godly", R = 255, G = 0, B = 179, Pts = PTS_HIGH_TIER, Label = "Godly" },
	{ Tier = "ancient", R = 100, G = 10, B = 255, Pts = PTS_HIGH_TIER, Label = "Ancient" },
}

local LINORIA = {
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

local AccentCallbacks = {}
local function onThemeChanged(fn)
	table.insert(AccentCallbacks, fn)
end

local function setLinoriaAccent(newMain, newDark)
	LINORIA.AccentColor = newMain
	LINORIA.AccentDark = newDark
	for _, fn in ipairs(AccentCallbacks) do
		pcall(fn, newMain, newDark)
	end
end

local MIN_FAIR_RATIO = 0.45
local MAX_PROFIT_RATIO = 0.60
local ENABLE_SHOWCASE = true
local ENABLE_CONSOLE_LOGS = true
local ENABLE_TRADE_LOGS = true
local ENABLE_AUTO_HOP = true
local forceRebalanceFlag = false

local ItemDatabaseByYearTypedTier = {}
local ItemDatabaseByYearType = {}
local ItemDatabaseByTypedTier = {}
local ItemDatabaseByType = {}
local ItemDatabaseByTier = {}
local ItemDatabaseFallback = {}
local PetNamesSet = {}
local WeaponInfoByAssetId = {}
local WeaponInfoByKey = {}
local TradeHistory = {}
local isDatabaseLoaded = false
