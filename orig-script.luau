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
local ANTI_AFK_INTERVAL = 600 -- [ANTI-AFK] каждые 10 минут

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

-- LinoriaLib Dynamic Theme Palette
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
local ENABLE_ANTI_AFK = true -- [ANTI-AFK] вкл/выкл через настройки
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

local function extractTrueAssetId(img)
	local s = tostring(img or "")
	if s == "" then return "" end
	local thumbId = s:match("[?&][iI][dD]=(%d+)")
	if thumbId then return thumbId end
	local assetIdParam = s:match("[?&]asset[iI][dD]=(%d+)")
	if assetIdParam then return assetIdParam end
	local rbxId = s:match("rbxassetid://(%d+)")
	if rbxId then return rbxId end
	local pureNum = s:match("^(%d+)$")
	if pureNum then return pureNum end
	return s
end

local function extractYearFromText(str)
	return tostring(str or ""):match("(20%d%d)")
end

local function loadGameWeaponTypes()
	local seenTables = {}
	for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
		if obj:IsA("ModuleScript") then
			local low = obj.Name:lower()
			if low:find("database") or low:find("item") or low:find("weapon") or low:find("sync") then
				local ok, data = pcall(require, obj)
				if ok and type(data) == "table" and not seenTables[data] then
					seenTables[data] = true
					local weaponsTbl = data.Weapons or data
					if type(weaponsTbl) == "table" and not seenTables[weaponsTbl] then
						seenTables[weaponsTbl] = true
						for id, info in pairs(weaponsTbl) do
							if type(info) == "table" and info.ItemType then
								local keyStr = tostring(id)
								local iType = tostring(info.ItemType):lower()
								local wKind = nil
								if iType:find("knife") then
									wKind = "knife"
								elseif iType:find("gun") then
									wKind = "gun"
								end
								if wKind then
									local yearStr = extractYearFromText(info.Year) or extractYearFromText(info.Event) or extractYearFromText(keyStr)
									local rawImg = tostring(info.Image or info.Icon or "")
									local assetId = extractTrueAssetId(rawImg)
									local meta = {
										Key = keyStr,
										Kind = wKind,
										Year = yearStr,
										AssetId = assetId,
										RawImage = rawImg
									}
									if not WeaponInfoByKey[keyStr:lower()] then
										WeaponInfoByKey[keyStr:lower()] = meta
									end
									if assetId ~= "" and #assetId >= 5 and not WeaponInfoByAssetId[assetId] then
										WeaponInfoByAssetId[assetId] = meta
									end
								end
							end
						end
					end
				end
			end
		end
	end
end

local function loadAssetIdsFromGitHub()
	local ok, response = pcall(function()
		return game:HttpGet(IDS_URL)
	end)
	if not ok or type(response) ~= "string" or #response < 50 then
		return 0
	end
	local count = 0
	for line in response:gmatch("[^\r\n]+") do
		if line:find("Key:", 1, true) and line:find("AssetID:", 1, true) then
			local keyPart = line:match("Key:%s*([^|]+)")
			local typePart = line:match("Type:%s*([^|]+)")
			local assetPart = line:match("AssetID:%s*([^|]+)")
			local yearPart = line:match("Год/Ивент:%s*(20%d%d)")
			if keyPart and typePart and assetPart then
				local cleanKey = keyPart:match("^%s*(.-)%s*$")
				local typeLow = typePart:match("^%s*(.-)%s*$"):lower()
				local wKind = typeLow:find("knife") and "knife" or (typeLow:find("gun") and "gun" or nil)
				local cleanAsset = extractTrueAssetId(assetPart:match("^%s*(.-)%s*$"))
				local yearStr = yearPart or extractYearFromText(cleanKey)
				if wKind and cleanAsset ~= "" then
					local meta = {
						Key = cleanKey,
						Kind = wKind,
						Year = yearStr,
						AssetId = cleanAsset,
						RawImage = "rbxassetid://" .. cleanAsset
					}
					WeaponInfoByKey[cleanKey:lower()] = meta
					WeaponInfoByAssetId[cleanAsset] = meta
					count = count + 1
				end
			end
		end
	end
	return count
end

pcall(loadGameWeaponTypes)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AutoTradeScannerMenu"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 9999
ScreenGui.IgnoreGuiInset = false
ScreenGui.Parent = PlayerGui

local FULL_WIDTH, FULL_HEIGHT, MIN_HEIGHT = 440, 505, 32

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, FULL_WIDTH, 0, 0)
MainFrame.Position = UDim2.new(0.02, 0, 0.5, -252)
MainFrame.BackgroundColor3 = LINORIA.BackgroundColor
MainFrame.BorderSizePixel = 1
MainFrame.BorderColor3 = LINORIA.Black
MainFrame.Active = true
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui

local InnerOutline = Instance.new("Frame")
InnerOutline.Size = UDim2.new(1, -2, 1, -2)
InnerOutline.Position = UDim2.new(0, 1, 0, 1)
InnerOutline.BackgroundTransparency = 1
InnerOutline.BorderSizePixel = 1
InnerOutline.BorderColor3 = LINORIA.OutlineColor
InnerOutline.ZIndex = 2
InnerOutline.Parent = MainFrame

local TopAccentLine = Instance.new("Frame")
TopAccentLine.Size = UDim2.new(1, 0, 0, 2)
TopAccentLine.Position = UDim2.new(0, 0, 0, 0)
TopAccentLine.BackgroundColor3 = LINORIA.AccentColor
TopAccentLine.BorderSizePixel = 0
TopAccentLine.ZIndex = 10
TopAccentLine.Parent = MainFrame
onThemeChanged(function(c) TopAccentLine.BackgroundColor3 = c end)

TweenService:Create(MainFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
	Size = UDim2.new(0, FULL_WIDTH, 0, FULL_HEIGHT),
}):Play()

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, MIN_HEIGHT)
TopBar.Position = UDim2.new(0, 0, 0, 2)
TopBar.BackgroundColor3 = LINORIA.MainColor
TopBar.BorderSizePixel = 0
TopBar.ZIndex = 3
TopBar.Parent = MainFrame

local TopDivider = Instance.new("Frame")
TopDivider.Size = UDim2.new(1, 0, 0, 1)
TopDivider.Position = UDim2.new(0, 0, 1, -1)
TopDivider.BackgroundColor3 = LINORIA.OutlineColor
TopDivider.BorderSizePixel = 0
TopDivider.ZIndex = 4
TopDivider.Parent = TopBar

do
	local dragging, dragStart, startPos = false, Vector2.zero, UDim2.new()
	TopBar.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = Vector2.new(inp.Position.X, inp.Position.Y)
			startPos = MainFrame.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			local d = Vector2.new(inp.Position.X, inp.Position.Y) - dragStart
			MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -76, 1, 0)
Title.Position = UDim2.new(0, 10, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "Auto Trade Helper // MM2"
Title.TextColor3 = LINORIA.FontColor
Title.TextStrokeTransparency = 0.5
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Font = LINORIA.Font
Title.TextSize = 14
Title.ZIndex = 4
Title.Parent = TopBar

local MinimizeBtn = Instance.new("TextButton")
MinimizeBtn.Size = UDim2.new(0, 26, 0, 22)
MinimizeBtn.Position = UDim2.new(1, -58, 0.5, -11)
MinimizeBtn.BackgroundColor3 = LINORIA.BackgroundColor
MinimizeBtn.BorderSizePixel = 1
MinimizeBtn.BorderColor3 = LINORIA.OutlineColor
MinimizeBtn.Text = "-"
MinimizeBtn.TextColor3 = LINORIA.FontColor
MinimizeBtn.Font = LINORIA.Font
MinimizeBtn.TextSize = 14
MinimizeBtn.ZIndex = 4
MinimizeBtn.Parent = TopBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 26, 0, 22)
CloseBtn.Position = UDim2.new(1, -29, 0.5, -11)
CloseBtn.BackgroundColor3 = LINORIA.BackgroundColor
CloseBtn.BorderSizePixel = 1
CloseBtn.BorderColor3 = LINORIA.OutlineColor
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(235, 95, 95)
CloseBtn.Font = LINORIA.Font
CloseBtn.TextSize = 13
CloseBtn.ZIndex = 4
CloseBtn.Parent = TopBar

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, 0, 1, -(MIN_HEIGHT + 2))
Content.Position = UDim2.new(0, 0, 0, MIN_HEIGHT + 2)
Content.BackgroundTransparency = 1
Content.ZIndex = 3
Content.Parent = MainFrame

local function _makeLinoriaOutline(parent, color)
	local s = Instance.new("UIStroke")
	s.Color = color or LINORIA.OutlineColor
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Thickness = 1
	s.Parent = parent
	return s
end

local function createCheckbox(parent, posY, labelText, defaultState, onToggle)
	local holder = Instance.new("TextButton")
	holder.Size = UDim2.new(1, -20, 0, 20)
	holder.Position = UDim2.new(0, 10, 0, posY)
	holder.BackgroundTransparency = 1
	holder.Text = ""
	holder.ZIndex = 4
	holder.Parent = parent

	local boxOuter = Instance.new("Frame")
	boxOuter.Size = UDim2.new(0, 14, 0, 14)
	boxOuter.Position = UDim2.new(0, 0, 0.5, -7)
	boxOuter.BackgroundColor3 = LINORIA.MainColor
	boxOuter.BorderSizePixel = 1
	boxOuter.BorderColor3 = LINORIA.Black
	boxOuter.ZIndex = 4
	boxOuter.Parent = holder

	local boxInner = Instance.new("Frame")
	boxInner.Size = UDim2.new(1, -2, 1, -2)
	boxInner.Position = UDim2.new(0, 1, 0, 1)
	boxInner.BackgroundColor3 = defaultState and LINORIA.AccentColor or LINORIA.MainColor
	boxInner.BorderSizePixel = 1
	boxInner.BorderColor3 = defaultState and LINORIA.AccentDark or LINORIA.OutlineColor
	boxInner.ZIndex = 5
	boxInner.Parent = boxOuter

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -22, 1, 0)
	lbl.Position = UDim2.new(0, 22, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = defaultState and LINORIA.FontColor or LINORIA.DimFontColor
	lbl.TextStrokeTransparency = 0.6
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = LINORIA.Font
	lbl.TextSize = 13
	lbl.ZIndex = 4
	lbl.Parent = holder

	local state = defaultState
	local function applyVisual()
		boxInner.BackgroundColor3 = state and LINORIA.AccentColor or LINORIA.MainColor
		boxInner.BorderColor3 = state and LINORIA.AccentDark or LINORIA.OutlineColor
		lbl.TextColor3 = state and LINORIA.FontColor or LINORIA.DimFontColor
	end
	onThemeChanged(applyVisual)

	local function setState(newState)
		state = newState
		applyVisual()
		onToggle(state)
	end
	holder.MouseButton1Click:Connect(function()
		setState(not state)
	end)
	holder.MouseEnter:Connect(function()
		if not state then boxInner.BorderColor3 = LINORIA.AccentColor end
	end)
	holder.MouseLeave:Connect(function()
		if not state then boxInner.BorderColor3 = LINORIA.OutlineColor end
	end)
	return { SetState = setState, GetState = function() return state end }
end

local AutoTradeCheckbox

local TopControlGroup = Instance.new("Frame")
TopControlGroup.Size = UDim2.new(1, -20, 0, 48)
TopControlGroup.Position = UDim2.new(0, 10, 0, 8)
TopControlGroup.BackgroundColor3 = LINORIA.SectionColor
TopControlGroup.BorderSizePixel = 1
TopControlGroup.BorderColor3 = LINORIA.OutlineColor
TopControlGroup.ZIndex = 3
TopControlGroup.Parent = Content

local TopControlAccent = Instance.new("Frame")
TopControlAccent.Size = UDim2.new(1, 0, 0, 2)
TopControlAccent.BackgroundColor3 = LINORIA.AccentColor
TopControlAccent.BorderSizePixel = 0
TopControlAccent.ZIndex = 4
TopControlAccent.Parent = TopControlGroup
onThemeChanged(function(c) TopControlAccent.BackgroundColor3 = c end)

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -20, 0, 16)
StatusLabel.Position = UDim2.new(0, 10, 0, 27)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Статус: Инициализация..."
StatusLabel.TextColor3 = LINORIA.DimFontColor
StatusLabel.TextStrokeTransparency = 0.6
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Font = LINORIA.Font
StatusLabel.TextSize = 12
StatusLabel.ZIndex = 4
StatusLabel.Parent = TopControlGroup

local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 26)
TabBar.Position = UDim2.new(0, 10, 0, 62)
TabBar.BackgroundColor3 = LINORIA.MainColor
TabBar.BorderSizePixel = 1
TabBar.BorderColor3 = LINORIA.OutlineColor
TabBar.ZIndex = 5
TabBar.Parent = Content

local function makeTabBtn(text, xScale, wScale)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(wScale, 0, 1, 0)
	b.Position = UDim2.new(xScale, 0, 0, 0)
	b.BackgroundColor3 = LINORIA.MainColor
	b.BorderSizePixel = 1
	b.BorderColor3 = LINORIA.OutlineColor
	b.Text = text
	b.TextColor3 = LINORIA.DimFontColor
	b.TextStrokeTransparency = 0.6
	b.Font = LINORIA.Font
	b.TextSize = 13
	b.ZIndex = 6
	b.Parent = TabBar

	local topBarAccent = Instance.new("Frame")
	topBarAccent.Name = "TabAccent"
	topBarAccent.Size = UDim2.new(1, 0, 0, 2)
	topBarAccent.BackgroundColor3 = LINORIA.AccentColor
	topBarAccent.BorderSizePixel = 0
	topBarAccent.Visible = false
	topBarAccent.ZIndex = 7
	topBarAccent.Parent = b
	onThemeChanged(function(c) topBarAccent.BackgroundColor3 = c end)
	return b
end

local TabTradesBtn = makeTabBtn("Трейд-логи", 0, 0.333)
local TabLogsBtn = makeTabBtn("Логи", 0.333, 0.333)
local TabSettingsBtn = makeTabBtn("Настройки", 0.666, 0.334)

local function makePage(visible)
	local p = Instance.new("Frame")
	p.Size = UDim2.new(1, -20, 1, -98)
	p.Position = UDim2.new(0, 10, 0, 90)
	p.BackgroundColor3 = LINORIA.SectionColor
	p.BorderSizePixel = 1
	p.BorderColor3 = LINORIA.OutlineColor
	p.Visible = visible
	p.ZIndex = 3
	p.Parent = Content
	return p
end

local TradesPage = makePage(true)
local LogsPage = makePage(false)
local SettingsPage = makePage(false)

local function styleTab(btn, active)
	btn.BackgroundColor3 = active and LINORIA.SectionColor or LINORIA.MainColor
	btn.TextColor3 = active and LINORIA.FontColor or LINORIA.DimFontColor
	local acc = btn:FindFirstChild("TabAccent")
	if acc then acc.Visible = active end
end

local function switchTab(tabName)
	TradesPage.Visible = (tabName == "Trades")
	LogsPage.Visible = (tabName == "Logs")
	SettingsPage.Visible = (tabName == "Settings")
	styleTab(TabTradesBtn, tabName == "Trades")
	styleTab(TabLogsBtn, tabName == "Logs")
	styleTab(TabSettingsBtn, tabName == "Settings")
end

switchTab("Trades")
TabTradesBtn.MouseButton1Click:Connect(function() switchTab("Trades") end)
TabLogsBtn.MouseButton1Click:Connect(function() switchTab("Logs") end)
TabSettingsBtn.MouseButton1Click:Connect(function() switchTab("Settings") end)

local TradesHeader = Instance.new("Frame")
TradesHeader.Size = UDim2.new(1, -12, 0, 24)
TradesHeader.Position = UDim2.new(0, 6, 0, 4)
TradesHeader.BackgroundTransparency = 1
TradesHeader.ZIndex = 4
TradesHeader.Parent = TradesPage

local TradesSummaryLabel = Instance.new("TextLabel")
TradesSummaryLabel.Size = UDim2.new(1, -82, 1, 0)
TradesSummaryLabel.BackgroundTransparency = 1
TradesSummaryLabel.Text = "Всего: 0 | Плюс: +0.00 Val"
TradesSummaryLabel.TextColor3 = LINORIA.FontColor
TradesSummaryLabel.TextStrokeTransparency = 0.6
TradesSummaryLabel.TextXAlignment = Enum.TextXAlignment.Left
TradesSummaryLabel.Font = LINORIA.Font
TradesSummaryLabel.TextSize = 12
TradesSummaryLabel.ZIndex = 4
TradesSummaryLabel.Parent = TradesHeader

local ClearTradesBtn = Instance.new("TextButton")
ClearTradesBtn.Size = UDim2.new(0, 76, 0, 20)
ClearTradesBtn.Position = UDim2.new(1, -76, 0, 2)
ClearTradesBtn.BackgroundColor3 = LINORIA.MainColor
ClearTradesBtn.BorderSizePixel = 1
ClearTradesBtn.BorderColor3 = LINORIA.OutlineColor
ClearTradesBtn.Text = "Очистить"
ClearTradesBtn.TextColor3 = LINORIA.FontColor
ClearTradesBtn.TextStrokeTransparency = 0.6
ClearTradesBtn.Font = LINORIA.Font
ClearTradesBtn.TextSize = 12
ClearTradesBtn.ZIndex = 4
ClearTradesBtn.Parent = TradesHeader

local Scroll = Instance.new("ScrollingFrame")
Scroll.Size = UDim2.new(1, -12, 1, -34)
Scroll.Position = UDim2.new(0, 6, 0, 30)
Scroll.BackgroundColor3 = LINORIA.BackgroundColor
Scroll.BorderSizePixel = 1
Scroll.BorderColor3 = LINORIA.OutlineColor
Scroll.ScrollBarThickness = 4
Scroll.ScrollBarImageColor3 = LINORIA.AccentColor
Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
Scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
Scroll.ZIndex = 3
Scroll.Parent = TradesPage
onThemeChanged(function(c) Scroll.ScrollBarImageColor3 = c end)

local ListLayout = Instance.new("UIListLayout")
ListLayout.Padding = UDim.new(0, 4)
ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
ListLayout.Parent = Scroll

-- Linoria Detail Modal with Weapon Icons
local DetailOverlay = Instance.new("Frame")
DetailOverlay.Size = UDim2.new(1, 0, 1, 0)
DetailOverlay.BackgroundColor3 = LINORIA.BackgroundColor
DetailOverlay.BorderSizePixel = 1
DetailOverlay.BorderColor3 = LINORIA.AccentColor
DetailOverlay.Visible = false
DetailOverlay.ZIndex = 30
DetailOverlay.Parent = TradesPage
onThemeChanged(function(c) DetailOverlay.BorderColor3 = c end)

local DetailHeader = Instance.new("Frame")
DetailHeader.Size = UDim2.new(1, 0, 0, 28)
DetailHeader.BackgroundColor3 = LINORIA.MainColor
DetailHeader.BorderSizePixel = 1
DetailHeader.BorderColor3 = LINORIA.OutlineColor
DetailHeader.ZIndex = 31
DetailHeader.Parent = DetailOverlay

local DetailTitle = Instance.new("TextLabel")
DetailTitle.Size = UDim2.new(1, -84, 1, 0)
DetailTitle.Position = UDim2.new(0, 8, 0, 0)
DetailTitle.BackgroundTransparency = 1
DetailTitle.Text = "Детали трейда"
DetailTitle.TextColor3 = LINORIA.FontColor
DetailTitle.TextStrokeTransparency = 0.6
DetailTitle.TextXAlignment = Enum.TextXAlignment.Left
DetailTitle.Font = LINORIA.Font
DetailTitle.TextSize = 12
DetailTitle.ZIndex = 32
DetailTitle.Parent = DetailHeader

local DetailCloseBtn = Instance.new("TextButton")
DetailCloseBtn.Size = UDim2.new(0, 70, 0, 20)
DetailCloseBtn.Position = UDim2.new(1, -75, 0.5, -10)
DetailCloseBtn.BackgroundColor3 = LINORIA.SectionColor
DetailCloseBtn.BorderSizePixel = 1
DetailCloseBtn.BorderColor3 = LINORIA.OutlineColor
DetailCloseBtn.Text = "Закрыть"
DetailCloseBtn.TextColor3 = LINORIA.FontColor
DetailCloseBtn.TextStrokeTransparency = 0.6
DetailCloseBtn.Font = LINORIA.Font
DetailCloseBtn.TextSize = 12
DetailCloseBtn.ZIndex = 32
DetailCloseBtn.Parent = DetailHeader
DetailCloseBtn.MouseButton1Click:Connect(function() DetailOverlay.Visible = false end)

local function makeOfferDetailBox(posY, titleText, titleColor)
	local box = Instance.new("Frame")
	box.Size = UDim2.new(1, -14, 0, 122)
	box.Position = UDim2.new(0, 7, 0, posY)
	box.BackgroundColor3 = LINORIA.SectionColor
	box.BorderSizePixel = 1
	box.BorderColor3 = LINORIA.OutlineColor
	box.ZIndex = 31
	box.Parent = DetailOverlay

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -10, 0, 18)
	t.Position = UDim2.new(0, 6, 0, 2)
	t.BackgroundTransparency = 1
	t.Text = titleText
	t.TextColor3 = titleColor
	t.TextStrokeTransparency = 0.6
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Font = LINORIA.Font
	t.TextSize = 12
	t.ZIndex = 32
	t.Parent = box

	local itemsScroll = Instance.new("ScrollingFrame")
	itemsScroll.Size = UDim2.new(1, -10, 1, -22)
	itemsScroll.Position = UDim2.new(0, 5, 0, 20)
	itemsScroll.BackgroundTransparency = 1
	itemsScroll.BorderSizePixel = 0
	itemsScroll.ScrollBarThickness = 3
	itemsScroll.ScrollBarImageColor3 = LINORIA.AccentColor
	itemsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	itemsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	itemsScroll.ZIndex = 32
	itemsScroll.Parent = box
	onThemeChanged(function(c) itemsScroll.ScrollBarImageColor3 = c end)

	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 3)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = itemsScroll

	return itemsScroll
end

local YourBoxScroll = makeOfferDetailBox(34, "МОЙ ОФФЕР (Отдали):", Color3.fromRGB(240, 185, 130))
local TheirBoxScroll = makeOfferDetailBox(162, "ИХ ОФФЕР (Получили):", Color3.fromRGB(165, 145, 255))

local DetailProfitBanner = Instance.new("Frame")
DetailProfitBanner.Size = UDim2.new(1, -14, 0, 40)
DetailProfitBanner.Position = UDim2.new(0, 7, 1, -46)
DetailProfitBanner.BackgroundColor3 = LINORIA.MainColor
DetailProfitBanner.BorderSizePixel = 1
DetailProfitBanner.BorderColor3 = LINORIA.AccentColor
DetailProfitBanner.ZIndex = 31
DetailProfitBanner.Parent = DetailOverlay

local DetailProfitLabel = Instance.new("TextLabel")
DetailProfitLabel.Size = UDim2.new(1, -12, 1, 0)
DetailProfitLabel.Position = UDim2.new(0, 6, 0, 0)
DetailProfitLabel.BackgroundTransparency = 1
DetailProfitLabel.Text = "ИТОГО: +0.00 Val"
DetailProfitLabel.TextColor3 = Color3.fromRGB(120, 245, 155)
DetailProfitLabel.TextStrokeTransparency = 0.6
DetailProfitLabel.TextXAlignment = Enum.TextXAlignment.Left
DetailProfitLabel.Font = LINORIA.Font
DetailProfitLabel.TextSize = 12
DetailProfitLabel.TextWrapped = true
DetailProfitLabel.ZIndex = 32
DetailProfitLabel.Parent = DetailProfitBanner

local function populateOfferItemsWithIcons(scrollFrame, itemsList, totalPtsStr)
	for _, ch in ipairs(scrollFrame:GetChildren()) do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end

	if not itemsList or #itemsList == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, -4, 0, 20)
		empty.BackgroundTransparency = 1
		empty.Text = " пусто (0.00 Val)"
		empty.TextColor3 = LINORIA.DimFontColor
		empty.TextXAlignment = Enum.TextXAlignment.Left
		empty.Font = LINORIA.Font
		empty.TextSize = 12
		empty.ZIndex = 33
		empty.Parent = scrollFrame
		return
	end

	for idx, it in ipairs(itemsList) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 28)
		row.BackgroundColor3 = LINORIA.MainColor
		row.BorderSizePixel = 1
		row.BorderColor3 = LINORIA.OutlineColor
		row.LayoutOrder = idx
		row.ZIndex = 33
		row.Parent = scrollFrame

		local iconBox = Instance.new("Frame")
		iconBox.Size = UDim2.new(0, 24, 0, 24)
		iconBox.Position = UDim2.new(0, 2, 0.5, -12)
		iconBox.BackgroundColor3 = LINORIA.BackgroundColor
		iconBox.BorderSizePixel = 1
		iconBox.BorderColor3 = LINORIA.OutlineColor
		iconBox.ZIndex = 34
		iconBox.Parent = row

		local iconImg = Instance.new("ImageLabel")
		iconImg.Size = UDim2.new(1, -2, 1, -2)
		iconImg.Position = UDim2.new(0, 1, 0, 1)
		iconImg.BackgroundTransparency = 1
		iconImg.ScaleType = Enum.ScaleType.Fit
		iconImg.Image = (it.Image and it.Image ~= "") and it.Image or "rbxasset://textures/ui/GuiImagePlaceholder.png"
		iconImg.ZIndex = 35
		iconImg.Parent = iconBox

		local qtyStr = (it.Count and it.Count > 1) and (" x" .. tostring(it.Count)) or ""
		local lineText = string.format("%s%s%s [%s] — %s", it.Name or "Item", it.Tag or "", qtyStr, it.Rarity or "", it.ValStr or "0.00 Val")

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -32, 1, 0)
		lbl.Position = UDim2.new(0, 30, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = lineText
		lbl.TextColor3 = LINORIA.FontColor
		lbl.TextStrokeTransparency = 0.7
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = LINORIA.Font
		lbl.TextSize = 11
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.ZIndex = 34
		lbl.Parent = row
	end

	local sumRow = Instance.new("TextLabel")
	sumRow.Size = UDim2.new(1, -4, 0, 18)
	sumRow.BackgroundTransparency = 1
	sumRow.Text = " Итого: " .. (totalPtsStr or "0.00 Val")
	sumRow.TextColor3 = LINORIA.AccentColor
	sumRow.TextStrokeTransparency = 0.6
	sumRow.TextXAlignment = Enum.TextXAlignment.Left
	sumRow.Font = LINORIA.Font
	sumRow.TextSize = 11
	sumRow.LayoutOrder = #itemsList + 1
	sumRow.ZIndex = 33
	sumRow.Parent = scrollFrame
end

local function openTradeDetailModal(rec)
	local statusWord = rec.Success and "ЗАВЕРШЕНО" or "ОТКЛОНЕНО"
	DetailTitle.Text = string.format("[%s] %s — %s", rec.TimeStr, rec.Partner, statusWord)
	populateOfferItemsWithIcons(YourBoxScroll, rec.YourItemsData, rec.YourTotalStr)
	populateOfferItemsWithIcons(TheirBoxScroll, rec.TheirItemsData, rec.TheirTotalStr)

	if rec.Success then
		DetailProfitBanner.BorderColor3 = Color3.fromRGB(90, 215, 130)
		DetailProfitLabel.TextColor3 = Color3.fromRGB(120, 245, 155)
		DetailProfitLabel.Text = string.format("НАСКОЛЬКО В ПЛЮС: +%s", rec.ProfitValStr)
	else
		DetailProfitBanner.BorderColor3 = Color3.fromRGB(220, 85, 85)
		DetailProfitLabel.TextColor3 = Color3.fromRGB(245, 130, 130)
		DetailProfitLabel.Text = string.format("ОТКЛОНЕНО: %s\n(Разница в окне была: %s)", rec.Reason, rec.ProfitValStr)
	end
	DetailOverlay.Visible = true
end
local LogHeader = Instance.new("Frame")
LogHeader.Size = UDim2.new(1, -12, 0, 24)
LogHeader.Position = UDim2.new(0, 6, 0, 4)
LogHeader.BackgroundTransparency = 1
LogHeader.ZIndex = 4
LogHeader.Parent = LogsPage

local LogTitle = Instance.new("TextLabel")
LogTitle.Size = UDim2.new(0.6, 0, 1, 0)
LogTitle.BackgroundTransparency = 1
LogTitle.Text = "Console Logs"
LogTitle.TextColor3 = LINORIA.FontColor
LogTitle.TextStrokeTransparency = 0.6
LogTitle.TextXAlignment = Enum.TextXAlignment.Left
LogTitle.Font = LINORIA.Font
LogTitle.TextSize = 12
LogTitle.ZIndex = 4
LogTitle.Parent = LogHeader

local ClearLogBtn = Instance.new("TextButton")
ClearLogBtn.Size = UDim2.new(0, 72, 0, 20)
ClearLogBtn.Position = UDim2.new(1, -72, 0, 2)
ClearLogBtn.BackgroundColor3 = LINORIA.MainColor
ClearLogBtn.BorderSizePixel = 1
ClearLogBtn.BorderColor3 = LINORIA.OutlineColor
ClearLogBtn.Text = "Clear"
ClearLogBtn.TextColor3 = LINORIA.FontColor
ClearLogBtn.TextStrokeTransparency = 0.6
ClearLogBtn.Font = LINORIA.Font
ClearLogBtn.TextSize = 12
ClearLogBtn.ZIndex = 4
ClearLogBtn.Parent = LogHeader

local LogScroll = Instance.new("ScrollingFrame")
LogScroll.Size = UDim2.new(1, -12, 1, -34)
LogScroll.Position = UDim2.new(0, 6, 0, 30)
LogScroll.BackgroundColor3 = LINORIA.BackgroundColor
LogScroll.BorderSizePixel = 1
LogScroll.BorderColor3 = LINORIA.OutlineColor
LogScroll.ScrollBarThickness = 4
LogScroll.ScrollBarImageColor3 = LINORIA.AccentColor
LogScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
LogScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
LogScroll.ZIndex = 4
LogScroll.Parent = LogsPage
onThemeChanged(function(c) LogScroll.ScrollBarImageColor3 = c end)

local LogLayout = Instance.new("UIListLayout")
LogLayout.Padding = UDim.new(0, 2)
LogLayout.SortOrder = Enum.SortOrder.LayoutOrder
LogLayout.Parent = LogScroll

local LogsDisabledNotice = Instance.new("TextLabel")
LogsDisabledNotice.Size = UDim2.new(1, -12, 1, -34)
LogsDisabledNotice.Position = UDim2.new(0, 6, 0, 30)
LogsDisabledNotice.BackgroundColor3 = LINORIA.BackgroundColor
LogsDisabledNotice.BorderSizePixel = 1
LogsDisabledNotice.BorderColor3 = LINORIA.OutlineColor
LogsDisabledNotice.Text = "Console Logs отключены.\nВключите их во вкладке «Настройки»."
LogsDisabledNotice.TextColor3 = LINORIA.DimFontColor
LogsDisabledNotice.TextStrokeTransparency = 0.6
LogsDisabledNotice.Font = LINORIA.Font
LogsDisabledNotice.TextSize = 13
LogsDisabledNotice.Visible = false
LogsDisabledNotice.ZIndex = 5
LogsDisabledNotice.Parent = LogsPage

local logCounter = 0
local function writeLog(msg, color)
	if not ENABLE_CONSOLE_LOGS then return end
	logCounter = logCounter + 1
	local formatted = string.format("[%s] %s", os.date("%H:%M:%S"), msg)
	print("[AutoTradeBot]", formatted)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -8, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = " " .. formatted
	lbl.TextColor3 = color or LINORIA.FontColor
	lbl.TextStrokeTransparency = 0.7
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = LINORIA.Font
	lbl.TextSize = 12
	lbl.TextWrapped = true
	lbl.AutomaticSize = Enum.AutomaticSize.Y
	lbl.LayoutOrder = logCounter
	lbl.ZIndex = 5
	lbl.Parent = LogScroll

	task.defer(function()
		if LogScroll and LogScroll.Parent then
			LogScroll.CanvasPosition = Vector2.new(0, math.max(0, LogScroll.AbsoluteCanvasSize.Y))
		end
	end)
end

ClearLogBtn.MouseButton1Click:Connect(function()
	for idx, ch in ipairs(LogScroll:GetChildren()) do
		if ch:IsA("TextLabel") then ch:Destroy() end
	end
	writeLog("Логи очищены.", LINORIA.DimFontColor)
end)

-- Linoria Settings Groupbox with Accent Color Picker
local SettingsGroup = Instance.new("Frame")
SettingsGroup.Size = UDim2.new(1, -16, 1, -16)
SettingsGroup.Position = UDim2.new(0, 8, 0, 8)
SettingsGroup.BackgroundColor3 = LINORIA.BackgroundColor
SettingsGroup.BorderSizePixel = 1
SettingsGroup.BorderColor3 = LINORIA.OutlineColor
SettingsGroup.ZIndex = 4
SettingsGroup.Parent = SettingsPage

local SettingsAccent = Instance.new("Frame")
SettingsAccent.Size = UDim2.new(1, 0, 0, 2)
SettingsAccent.BackgroundColor3 = LINORIA.AccentColor
SettingsAccent.BorderSizePixel = 0
SettingsAccent.ZIndex = 5
SettingsAccent.Parent = SettingsGroup
onThemeChanged(function(c) SettingsAccent.BackgroundColor3 = c end)

local SettingsTitle = Instance.new("TextLabel")
SettingsTitle.Size = UDim2.new(1, -16, 0, 22)
SettingsTitle.Position = UDim2.new(0, 10, 0, 4)
SettingsTitle.BackgroundTransparency = 1
SettingsTitle.Text = "Настройки бота, логов и темы"
SettingsTitle.TextColor3 = LINORIA.FontColor
SettingsTitle.TextStrokeTransparency = 0.6
SettingsTitle.TextXAlignment = Enum.TextXAlignment.Left
SettingsTitle.Font = LINORIA.Font
SettingsTitle.TextSize = 13
SettingsTitle.ZIndex = 5
SettingsTitle.Parent = SettingsGroup

local renderTradeHistoryList

createCheckbox(SettingsGroup, 32, "Включить Console Logs", true, function(val)
	ENABLE_CONSOLE_LOGS = val
	LogScroll.Visible = val
	ClearLogBtn.Visible = val
	LogsDisabledNotice.Visible = not val
end)

createCheckbox(SettingsGroup, 58, "Включить Трейд-логи (история сделок)", true, function(val)
	ENABLE_TRADE_LOGS = val
	if renderTradeHistoryList then renderTradeHistoryList() end
end)

createCheckbox(SettingsGroup, 84, "Показывать витрину (до 4 лучших)", true, function(val)
	ENABLE_SHOWCASE = val
end)

createCheckbox(SettingsGroup, 110, "Авто-перезаход на другой сервер (10 мин)", true, function(val)
	ENABLE_AUTO_HOP = val
end)

createCheckbox(SettingsGroup, 136, "Анти-АФК (движение каждые 10 мин)", true, function(val)
	ENABLE_ANTI_AFK = val
	if val then
		writeLog("Анти-АФК: ВКЛ", Color3.fromRGB(120, 245, 155))
	else
		writeLog("Анти-АФК: ВЫКЛ", Color3.fromRGB(240, 185, 130))
	end
end)

-- Linoria Accent Color Swatches
local ThemeLabel = Instance.new("TextLabel")
ThemeLabel.Size = UDim2.new(1, -20, 0, 18)
ThemeLabel.Position = UDim2.new(0, 10, 0, 166)
ThemeLabel.BackgroundTransparency = 1
ThemeLabel.Text = "Цвет акцента меню (Linoria):"
ThemeLabel.TextColor3 = LINORIA.FontColor
ThemeLabel.TextStrokeTransparency = 0.6
ThemeLabel.TextXAlignment = Enum.TextXAlignment.Left
ThemeLabel.Font = LINORIA.Font
ThemeLabel.TextSize = 12
ThemeLabel.ZIndex = 5
ThemeLabel.Parent = SettingsGroup

local ThemeHolder = Instance.new("Frame")
ThemeHolder.Size = UDim2.new(1, -20, 0, 26)
ThemeHolder.Position = UDim2.new(0, 10, 0, 186)
ThemeHolder.BackgroundTransparency = 1
ThemeHolder.ZIndex = 5
ThemeHolder.Parent = SettingsGroup

local themePresets = {
	{ Name = "Purple", Main = Color3.fromRGB(115, 70, 225), Dark = Color3.fromRGB(78, 46, 155) },
	{ Name = "Blue", Main = Color3.fromRGB(55, 145, 245), Dark = Color3.fromRGB(35, 98, 170) },
	{ Name = "Cyan", Main = Color3.fromRGB(45, 205, 215), Dark = Color3.fromRGB(28, 140, 148) },
	{ Name = "Green", Main = Color3.fromRGB(65, 210, 115), Dark = Color3.fromRGB(42, 145, 78) },
	{ Name = "Red", Main = Color3.fromRGB(225, 65, 75), Dark = Color3.fromRGB(155, 42, 48) },
	{ Name = "Orange", Main = Color3.fromRGB(235, 135, 45), Dark = Color3.fromRGB(165, 92, 28) },
}

local swatchOuters = {}
for idx, preset in ipairs(themePresets) do
	local swBtn = Instance.new("TextButton")
	swBtn.Size = UDim2.new(0, 56, 0, 22)
	swBtn.Position = UDim2.new(0, (idx - 1) * 61, 0, 2)
	swBtn.BackgroundColor3 = LINORIA.MainColor
	swBtn.BorderSizePixel = 1
	swBtn.BorderColor3 = (idx == 1) and LINORIA.FontColor or LINORIA.OutlineColor
	swBtn.Text = ""
	swBtn.ZIndex = 6
	swBtn.Parent = ThemeHolder
	swatchOuters[idx] = swBtn

	local colorFill = Instance.new("Frame")
	colorFill.Size = UDim2.new(1, -6, 1, -6)
	colorFill.Position = UDim2.new(0, 3, 0, 3)
	colorFill.BackgroundColor3 = preset.Main
	colorFill.BorderSizePixel = 0
	colorFill.ZIndex = 7
	colorFill.Parent = swBtn

	swBtn.MouseButton1Click:Connect(function()
		setLinoriaAccent(preset.Main, preset.Dark)
		for j, b in ipairs(swatchOuters) do
			b.BorderColor3 = (j == idx) and LINORIA.FontColor or LINORIA.OutlineColor
		end
		if renderTradeHistoryList then renderTradeHistoryList() end
		writeLog("Цвет темы изменён: " .. preset.Name, preset.Main)
	end)
end

local ModeLabel = Instance.new("TextLabel")
ModeLabel.Size = UDim2.new(1, -20, 0, 18)
ModeLabel.Position = UDim2.new(0, 10, 0, 220)
ModeLabel.BackgroundTransparency = 1
ModeLabel.Text = "Режим подбора профита:"
ModeLabel.TextColor3 = LINORIA.FontColor
ModeLabel.TextStrokeTransparency = 0.6
ModeLabel.TextXAlignment = Enum.TextXAlignment.Left
ModeLabel.Font = LINORIA.Font
ModeLabel.TextSize = 12
ModeLabel.ZIndex = 5
ModeLabel.Parent = SettingsGroup

local DropdownMain = Instance.new("TextButton")
DropdownMain.Size = UDim2.new(1, -20, 0, 24)
DropdownMain.Position = UDim2.new(0, 10, 0, 240)
DropdownMain.BackgroundColor3 = LINORIA.MainColor
DropdownMain.BorderSizePixel = 1
DropdownMain.BorderColor3 = LINORIA.OutlineColor
DropdownMain.Text = ""
DropdownMain.AutoButtonColor = false
DropdownMain.ZIndex = 10
DropdownMain.Parent = SettingsGroup

local DropSelectedLabel = Instance.new("TextLabel")
DropSelectedLabel.Size = UDim2.new(1, -28, 1, 0)
DropSelectedLabel.Position = UDim2.new(0, 8, 0, 0)
DropSelectedLabel.BackgroundTransparency = 1
DropSelectedLabel.Text = "Medium Profit (45% - 60%)"
DropSelectedLabel.TextColor3 = LINORIA.FontColor
DropSelectedLabel.TextStrokeTransparency = 0.6
DropSelectedLabel.TextXAlignment = Enum.TextXAlignment.Left
DropSelectedLabel.Font = LINORIA.Font
DropSelectedLabel.TextSize = 12
DropSelectedLabel.ZIndex = 11
DropSelectedLabel.Parent = DropdownMain

local DropArrowBox = Instance.new("Frame")
DropArrowBox.Size = UDim2.new(0, 24, 1, 0)
DropArrowBox.Position = UDim2.new(1, -24, 0, 0)
DropArrowBox.BackgroundColor3 = LINORIA.SectionColor
DropArrowBox.BorderSizePixel = 1
DropArrowBox.BorderColor3 = LINORIA.OutlineColor
DropArrowBox.ZIndex = 11
DropArrowBox.Parent = DropdownMain

local DropArrow = Instance.new("TextLabel")
DropArrow.Size = UDim2.new(1, 0, 1, 0)
DropArrow.BackgroundTransparency = 1
DropArrow.Text = "v"
DropArrow.TextColor3 = LINORIA.AccentColor
DropArrow.Font = LINORIA.Font
DropArrow.TextSize = 12
DropArrow.ZIndex = 12
DropArrow.Parent = DropArrowBox
onThemeChanged(function(c) DropArrow.TextColor3 = c end)

local DropdownList = Instance.new("Frame")
DropdownList.Size = UDim2.new(1, 0, 0, 72)
DropdownList.Position = UDim2.new(0, 0, 1, 1)
DropdownList.BackgroundColor3 = LINORIA.MainColor
DropdownList.BorderSizePixel = 1
DropdownList.BorderColor3 = LINORIA.AccentColor
DropdownList.Visible = false
DropdownList.ZIndex = 20
DropdownList.Parent = DropdownMain
onThemeChanged(function(c) DropdownList.BorderColor3 = c end)

local modes = {
	{ Name = "Fair Profit (60% - 75%)", Min = 0.60, Max = 0.75 },
	{ Name = "Medium Profit (45% - 60%)", Min = 0.45, Max = 0.60 },
	{ Name = "Max Profit (25% - 45%)", Min = 0.25, Max = 0.45 },
}

for idx, mode in ipairs(modes) do
	local optBtn = Instance.new("TextButton")
	optBtn.Size = UDim2.new(1, 0, 0, 24)
	optBtn.Position = UDim2.new(0, 0, 0, (idx - 1) * 24)
	optBtn.BackgroundColor3 = LINORIA.MainColor
	optBtn.BorderSizePixel = 0
	optBtn.Text = ""
	optBtn.ZIndex = 21
	optBtn.Parent = DropdownList

	local optLbl = Instance.new("TextLabel")
	optLbl.Size = UDim2.new(1, -12, 1, 0)
	optLbl.Position = UDim2.new(0, 8, 0, 0)
	optLbl.BackgroundTransparency = 1
	optLbl.Text = mode.Name
	optLbl.TextColor3 = LINORIA.FontColor
	optLbl.TextStrokeTransparency = 0.6
	optLbl.TextXAlignment = Enum.TextXAlignment.Left
	optLbl.Font = LINORIA.Font
	optLbl.TextSize = 12
	optLbl.ZIndex = 22
	optLbl.Parent = optBtn

	optBtn.MouseEnter:Connect(function()
		optBtn.BackgroundColor3 = LINORIA.AccentDark
	end)
	optBtn.MouseLeave:Connect(function()
		optBtn.BackgroundColor3 = LINORIA.MainColor
	end)
	optBtn.MouseButton1Click:Connect(function()
		MIN_FAIR_RATIO = mode.Min
		MAX_PROFIT_RATIO = mode.Max
		forceRebalanceFlag = true
		DropSelectedLabel.Text = mode.Name
		DropdownList.Visible = false
		DropArrow.Text = "v"
		writeLog("Режим профита изменён: " .. mode.Name, LINORIA.AccentColor)
	end)
end

DropdownMain.MouseButton1Click:Connect(function()
	DropdownList.Visible = not DropdownList.Visible
	DropArrow.Text = DropdownList.Visible and "^" or "v"
end)

local isMinimized, isAnimatingWindow = false, false
MinimizeBtn.MouseButton1Click:Connect(function()
	if isAnimatingWindow then return end
	isAnimatingWindow = true
	isMinimized = not isMinimized
	DropdownList.Visible = false
	DropArrow.Text = "v"
	MinimizeBtn.Text = isMinimized and "+" or "-"

	if isMinimized then
		TopDivider.Visible = false
		local tw = TweenService:Create(MainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(0, FULL_WIDTH, 0, MIN_HEIGHT + 2)
		})
		tw:Play()
		tw.Completed:Connect(function()
			if isMinimized then Content.Visible = false end
			isAnimatingWindow = false
		end)
	else
		Content.Visible = true
		TopDivider.Visible = true
		local tw = TweenService:Create(MainFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(0, FULL_WIDTH, 0, FULL_HEIGHT)
		})
		tw:Play()
		tw.Completed:Connect(function()
			isAnimatingWindow = false
		end)
	end
end)

local function normalizeName(name)
	return (name:match("^%s*(.-)%s*$"):lower():gsub("’", "'"))
end

local function extractWeaponKindAndBase(cleanName)
	local s = cleanName:gsub("%s*%b()", ""):gsub("%s*%b[]", "")
	s = s:match("^%s*(.-)%s*$")
	local kind = nil
	if s:find("%s+knife$") or cleanName:find("%(knife%)") or cleanName:find("%[knife%]") then
		kind = "knife"
		s = s:gsub("%s+knife$", "")
	elseif s:find("%s+gun$") or cleanName:find("%(gun%)") or cleanName:find("%[gun%]") then
		kind = "gun"
		s = s:gsub("%s+gun$", "")
	end
	return s:match("^%s*(.-)%s*$"), kind
end

local function stripModifiers(cleanName)
	local base = extractWeaponKindAndBase(cleanName)
	return base
end

local function detectWeaponMetaFromSlot(slot, cleanName)
	if slot then
		local slotCont = slot:FindFirstChild("Container")
		local directIcon = (slotCont and slotCont:FindFirstChild("Icon")) or slot:FindFirstChild("Icon")
		if directIcon and (directIcon:IsA("ImageLabel") or directIcon:IsA("ImageButton")) then
			local assetId = extractTrueAssetId(directIcon.Image)
			if assetId ~= "" and WeaponInfoByAssetId[assetId] then
				return WeaponInfoByAssetId[assetId]
			end
		end

		for _, desc in ipairs(slot:GetDescendants()) do
			if (desc:IsA("ImageLabel") or desc:IsA("ImageButton")) and desc.Name == "Icon" then
				local assetId = extractTrueAssetId(desc.Image)
				if assetId ~= "" and WeaponInfoByAssetId[assetId] then
					return WeaponInfoByAssetId[assetId]
				end
			elseif desc:IsA("StringValue") then
				local vLow = desc.Value:lower()
				if WeaponInfoByKey[vLow] then
					return WeaponInfoByKey[vLow]
				end
			end
		end

		for _, attrVal in pairs(slot:GetAttributes()) do
			local vLow = tostring(attrVal):lower()
			if WeaponInfoByKey[vLow] then
				return WeaponInfoByKey[vLow]
			end
		end

		local p = slot.Parent
		while p and p ~= PlayerGui do
			local pLow = p.Name:lower()
			if pLow == "knives" or pLow:find("knife") then
				return { Kind = "knife", Year = nil, AssetId = "" }
			elseif pLow == "guns" or pLow:find("gun") then
				return { Kind = "gun", Year = nil, AssetId = "" }
			end
			p = p.Parent
		end
	end
	local _, kindFromName = extractWeaponKindAndBase(cleanName)
	return { Kind = kindFromName, Year = extractYearFromText(cleanName), AssetId = "" }
end

local function formatWeaponTag(meta)
	if not meta then return "" end
	local kLabel = (meta.Kind == "knife" and "Knife") or (meta.Kind == "gun" and "Gun") or nil
	if meta.Year and kLabel then
		return string.format(" [%s %s]", meta.Year, kLabel)
	elseif kLabel then
		return string.format(" [%s]", kLabel)
	elseif meta.Year then
		return string.format(" [%s]", meta.Year)
	end
	return ""
end

local function parseSlotStackCount(slotCont, isOfferSlot)
	local amountLbl = slotCont:FindFirstChild("Amount")
	local tradeAmountLbl = slotCont:FindFirstChild("TradeAmount")

	local function extractNum(lbl)
		if not lbl or not lbl:IsA("TextLabel") or not lbl.Visible then return nil end
		local raw = (lbl.ContentText ~= "" and lbl.ContentText) or lbl.Text or ""
		local trimmed = raw:match("^%s*(.-)%s*$")
		if trimmed == "" then return nil end
		local n = tonumber(trimmed:match("[xX×]?%s*(%d+)"))
		if n and n >= 1 then return n end
		return nil
	end

	if isOfferSlot then
		return extractNum(tradeAmountLbl) or extractNum(amountLbl) or 1
	end
	return extractNum(amountLbl) or 1
end

local function hasChromaTagInSlot(slot)
	if not slot then return false end
	local slotCont = slot:FindFirstChild("Container")
	local tagsFolder = slot:FindFirstChild("Tags") or (slotCont and slotCont:FindFirstChild("Tags"))
	if not tagsFolder then return false end

	local directChroma = tagsFolder:FindFirstChild("Chroma")
	if directChroma then
		if directChroma:IsA("GuiObject") then return directChroma.Visible end
		return true
	end

	for idx, child in ipairs(tagsFolder:GetChildren()) do
		if child:IsA("GuiObject") and child.Visible then
			if child.Name:lower():find("chroma") then return true end
			local tagNameLbl = child:FindFirstChild("TagName")
			if tagNameLbl and tagNameLbl:IsA("TextLabel") then
				local txt = (tagNameLbl.ContentText ~= "" and tagNameLbl.ContentText) or tagNameLbl.Text or ""
				if txt:lower():find("chroma") then return true end
			end
		end
	end
	return false
end

local function detectTierFromSlot(slot)
	if not slot then return nil, 0, "" end
	if hasChromaTagInSlot(slot) then
		return "chroma", PTS_CHROMA_FALLBACK, "Chroma"
	end

	local slotCont = slot:FindFirstChild("Container")
	local itemNameObj = slot:FindFirstChild("ItemName") or (slotCont and slotCont:FindFirstChild("ItemName"))
	if not itemNameObj or not itemNameObj:IsA("GuiObject") then
		return nil, 0, ""
	end

	local c = itemNameObj.BackgroundColor3
	local r, g, b = math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)

	local bestProf, bestDist = nil, math.huge
	for idx, prof in ipairs(RARITY_PROFILES) do
		local dr, dg, db = r - prof.R, g - prof.G, b - prof.B
		local dist = dr * dr + dg * dg + db * db
		if dist < bestDist then
			bestDist = dist
			bestProf = prof
		end
	end
	if bestProf then
		return bestProf.Tier, bestProf.Pts, bestProf.Label
	end
	return nil, 0, ""
end

local function normalizeCategoryGroup(catStr, rawNameStr)
	local cat = catStr:lower()
	local rName = (rawNameStr or ""):lower()
	if cat:find("chroma") or rName:find("^chroma%s+") or rName:find("%(chroma%)") then
		return "chroma"
	elseif cat:find("common") and not cat:find("uncommon") then
		return "common"
	elseif cat:find("uncommon") then
		return "uncommon"
	elseif cat:find("rare") then
		return "rare"
	elseif cat:find("legend") then
		return "legendary"
	elseif cat:find("ancient") then
		return "ancient"
	elseif cat:find("vintage") or cat:find("unique") or cat:find("classic") then
		return "vintage"
	elseif cat:find("godly") then
		return "godly"
	end
	return "other"
end

local function parseTableRow(valStr, categoryStr, colNameStr)
	local lower = (valStr or ""):lower()
	if lower:find("priceless") or lower:find("owner") then
		return 0, "Untradable", "other", false
	end

	local tierGroup = normalizeCategoryGroup(categoryStr, colNameStr)
	local isHighTierCat = (tierGroup == "godly" or tierGroup == "ancient" or tierGroup == "chroma")

	local mult, subTierWord = lower:match("x(%d+)%s+t%d+%s+(%a+)")
	if mult and subTierWord then
		local m = tonumber(mult) or 1
		local unit = PTS_COMMON
		if subTierWord:find("uncommon") then unit = PTS_UNCOMMON
		elseif subTierWord:find("rare") then unit = PTS_RARE
		elseif subTierWord:find("legend") then unit = PTS_LEGEND
		elseif subTierWord:find("vintage") then unit = PTS_VINTAGE end
		local pts = m * unit
		return pts, string.format("%s (x%d %s)", categoryStr, m, subTierWord), tierGroup, (pts >= VAL_UNIT)
	end

	local numPart = (valStr or ""):match("^([%d,%.]+)")
	if numPart then
		local num = tonumber((numPart:gsub(",", "")))
		if num and num > 0 then
			if isHighTierCat or num >= 1.0 then
				local pts = math.max(VAL_UNIT, math.floor(num * VAL_UNIT + 0.5))
				return pts, string.format("%s (%.1f Val)", categoryStr, num), tierGroup, true
			elseif tierGroup == "vintage" then
				local vPts = math.max(PTS_VINTAGE, math.floor(num * VAL_UNIT + 0.5))
				return vPts, string.format("Vintage (%.2f Val)", vPts / VAL_UNIT), "vintage", false
			else
				local subPts = math.max(PTS_COMMON, math.floor(num * VAL_UNIT + 0.5))
				return subPts, string.format("%s (%.2f Val)", categoryStr, num), tierGroup, false
			end
		end
	end

	if tierGroup == "chroma" then return PTS_CHROMA_FALLBACK, "Chroma (~3.0 Val)", "chroma", true
	elseif isHighTierCat then return PTS_HIGH_TIER, string.format("%s (~1.5 Val)", categoryStr), tierGroup, true
	elseif tierGroup == "vintage" then return PTS_VINTAGE, "Vintage (0.25 Val)", "vintage", false
	elseif tierGroup == "common" then return PTS_COMMON, "Common", "common", false
	elseif tierGroup == "uncommon" then return PTS_UNCOMMON, "Uncommon", "uncommon", false
	elseif tierGroup == "rare" then return PTS_RARE, "Rare", "rare", false
	elseif tierGroup == "legendary" then return PTS_LEGEND, "Legendary", "legendary", false end
	return 0, "", "other", false
end

local function registerPetName(rawKey)
	if not rawKey or rawKey == "" then return end
	local exact = normalizeName(rawKey)
	if exact ~= "" then
		PetNamesSet[exact] = true
		local stripped = stripModifiers(exact)
		if stripped ~= "" then PetNamesSet[stripped] = true end
	end
end

local function registerItemInDb(rawKey, ptsPrice, rarityLabel, tierGroup, isValItem, explicitKind, explicitYear)
	if not rawKey or rawKey == "" or ptsPrice <= 0 then return end
	local exact = normalizeName(rawKey)
	if exact == "" or exact == "default knife" or exact == "default gun" then return end

	local baseName, detectedKind = extractWeaponKindAndBase(exact)
	local wKind = explicitKind or detectedKind
	local wYear = explicitYear or extractYearFromText(exact)

	local keysToRegister = { exact }
	if baseName ~= "" and baseName ~= exact then
		table.insert(keysToRegister, baseName)
	end
	if tierGroup == "chroma" then
		local withoutChromaPrefix = exact:gsub("^chroma%s+", "")
		if withoutChromaPrefix ~= "" and withoutChromaPrefix ~= exact then
			table.insert(keysToRegister, withoutChromaPrefix)
			local baseNoChroma = extractWeaponKindAndBase(withoutChromaPrefix)
			if baseNoChroma ~= "" then table.insert(keysToRegister, baseNoChroma) end
		end
	end

	local entry = { Pts = ptsPrice, Rarity = rarityLabel, IsValItem = isValItem }
	for _, k in ipairs(keysToRegister) do
		if wYear and wKind then
			local ytk = k .. "|" .. tierGroup .. "|" .. wKind .. "|" .. wYear
			if not ItemDatabaseByYearTypedTier[ytk] or ptsPrice > ItemDatabaseByYearTypedTier[ytk].Pts then
				ItemDatabaseByYearTypedTier[ytk] = entry
			end
			local yk = k .. "|" .. wKind .. "|" .. wYear
			if not ItemDatabaseByYearType[yk] or ptsPrice > ItemDatabaseByYearType[yk].Pts then
				ItemDatabaseByYearType[yk] = entry
			end
		end

		if wKind then
			local typedTierKey = k .. "|" .. tierGroup .. "|" .. wKind
			if not ItemDatabaseByTypedTier[typedTierKey] or ptsPrice > ItemDatabaseByTypedTier[typedTierKey].Pts then
				ItemDatabaseByTypedTier[typedTierKey] = entry
			end
			local typedKey = k .. "|" .. wKind
			if not ItemDatabaseByType[typedKey] or ptsPrice > ItemDatabaseByType[typedKey].Pts then
				ItemDatabaseByType[typedKey] = entry
			end
		end

		local tierKey = k .. "|" .. tierGroup
		if not ItemDatabaseByTier[tierKey] or ptsPrice > ItemDatabaseByTier[tierKey].Pts then
			ItemDatabaseByTier[tierKey] = entry
		end
		if not ItemDatabaseFallback[k] or ptsPrice > ItemDatabaseFallback[k].Pts then
			ItemDatabaseFallback[k] = entry
		end
	end
end

local function parseCsvLine(line)
	local fields = {}
	local pos, len = 1, #line
	while pos <= len do
		if line:sub(pos, pos) == '"' then
			local endQuote = pos + 1
			while endQuote <= len do
				local nextQ = line:find('"', endQuote, true)
				if not nextQ then endQuote = len + 1 break end
				if line:sub(nextQ + 1, nextQ + 1) == '"' then
					endQuote = nextQ + 2
				else
					table.insert(fields, (line:sub(pos + 1, nextQ - 1):gsub('""', '"')))
					pos = nextQ + 2
					break
				end
			end
			if endQuote > len then
				table.insert(fields, line:sub(pos + 1))
				break
			end
		else
			local nextComma = line:find(",", pos, true)
			if nextComma then
				table.insert(fields, line:sub(pos, nextComma - 1))
				pos = nextComma + 1
			else
				table.insert(fields, line:sub(pos))
				break
			end
		end
	end
	return fields
end

local function loadValuesFromGitHub(cb)
	if cb then cb("Загружаю базу AssetID и таблицу цен...") end
	local loadedIds = loadAssetIdsFromGitHub()

	local ok, response = pcall(function() return game:HttpGet(VALUES_URL) end)
	if not ok or type(response) ~= "string" or #response < 100 then
		if cb then cb("Таблица недоступна — определяю по RGB цветам и тегам!") end
		return
	end
	table.clear(ItemDatabaseByYearTypedTier)
	table.clear(ItemDatabaseByYearType)
	table.clear(ItemDatabaseByTypedTier)
	table.clear(ItemDatabaseByType)
	table.clear(ItemDatabaseByTier)
	table.clear(ItemDatabaseFallback)
	table.clear(PetNamesSet)
	local loaded, pets = 0, 0
	for line in response:gmatch("[^\r\n]+") do
		local cols = parseCsvLine(line)
		local category = cols[1] or ""
		local colName = cols[2] or ""
		local colVal = cols[3] or ""
		local stability = (cols[5] or ""):lower()
		local originCol = cols[6] or ""
		local rawText = cols[8] or ""
		local catLower = category:lower()
		if catLower ~= "category" and catLower ~= "sets" and colName ~= "" then
			local inGameName = rawText:match("^([^|]+)")
			local rowKind = nil
			local rawLow = rawText:lower()
			local nameLow = colName:lower()
			if rawLow:find("|%s*knife") or nameLow:find("%(knife%)") or nameLow:find(" knife") then
				rowKind = "knife"
			elseif rawLow:find("|%s*gun") or nameLow:find("%(gun%)") or nameLow:find(" gun") then
				rowKind = "gun"
			end

			local rowYear = extractYearFromText(colName) or extractYearFromText(originCol) or extractYearFromText(rawText)

			if catLower:find("pet") or rawLow:find("|%s*pet") then
				registerPetName(colName)
				if inGameName then registerPetName(inGameName) end
				pets = pets + 1
			elseif stability ~= "untradable" then
				local ptsNum, rarityLabel, tierGroup, isValItem = parseTableRow(colVal, category, colName)
				if ptsNum > 0 then
					registerItemInDb(colName, ptsNum, rarityLabel, tierGroup, isValItem, rowKind, rowYear)
					if inGameName then registerItemInDb(inGameName, ptsNum, rarityLabel, tierGroup, isValItem, rowKind, rowYear) end
					loaded = loaded + 1
				end
			end
		end
	end
	isDatabaseLoaded = true
	local doneMsg = string.format("База загружена (%d цен, %d AssetID, петов: %d)!", loaded, loadedIds, pets)
	if cb then cb(doneMsg) end
	writeLog(doneMsg, Color3.fromRGB(120, 245, 155))
end
local function isPetItem(rawName, slot)
	local clean = normalizeName(rawName)
	local stripped = stripModifiers(clean)
	if PetNamesSet[clean] or (stripped ~= "" and PetNamesSet[stripped]) then return true end
	if clean:find("%(pet%)") or clean:find("%[pet%]") or clean:find(" pet$") then return true end
	if slot and (slot.Name:lower():find("pet") or slot:FindFirstChild("Pet") or slot:FindFirstChild("IsPet")) then return true end
	return false
end

local function resolveItemValueAndRarity(rawName, slot)
	local clean = normalizeName(rawName)
	if clean == "" or clean == "default knife" or clean == "default gun" then
		return 0, "Default", false, false, nil
	end
	if isPetItem(rawName, slot) then
		return 0, "PET (БЛОК)", true, false, { Kind = "pet" }
	end

	local stripped = stripModifiers(clean)
	local wMeta = detectWeaponMetaFromSlot(slot, clean)
	local wKind = wMeta and wMeta.Kind or nil
	local wYear = wMeta and wMeta.Year or nil
	local slotTier, slotPts, slotLabel = detectTierFromSlot(slot)
	local isHighTier = (slotTier == "godly" or slotTier == "ancient" or slotTier == "chroma")

	if slotTier and wKind and wYear then
		local ytHit = ItemDatabaseByYearTypedTier[clean .. "|" .. slotTier .. "|" .. wKind .. "|" .. wYear]
			or (stripped ~= "" and ItemDatabaseByYearTypedTier[stripped .. "|" .. slotTier .. "|" .. wKind .. "|" .. wYear])
		if ytHit then
			return ytHit.Pts, ytHit.Rarity, false, ytHit.IsValItem, wMeta
		end
	end

	if wKind and wYear then
		local yHit = ItemDatabaseByYearType[clean .. "|" .. wKind .. "|" .. wYear]
			or (stripped ~= "" and ItemDatabaseByYearType[stripped .. "|" .. wKind .. "|" .. wYear])
		if yHit then
			return yHit.Pts, yHit.Rarity, false, yHit.IsValItem, wMeta
		end
	end

	if slotTier and wKind then
		local typedTierHit = ItemDatabaseByTypedTier[clean .. "|" .. slotTier .. "|" .. wKind]
			or (stripped ~= "" and ItemDatabaseByTypedTier[stripped .. "|" .. slotTier .. "|" .. wKind])
		if typedTierHit then
			return typedTierHit.Pts, typedTierHit.Rarity, false, typedTierHit.IsValItem, wMeta
		end
	end

	if wKind then
		local typedHit = ItemDatabaseByType[clean .. "|" .. wKind]
			or (stripped ~= "" and ItemDatabaseByType[stripped .. "|" .. wKind])
		if typedHit then
			return typedHit.Pts, typedHit.Rarity, false, typedHit.IsValItem, wMeta
		end
	end

	if slotTier then
		local hit = ItemDatabaseByTier[clean .. "|" .. slotTier]
			or (stripped ~= "" and ItemDatabaseByTier[stripped .. "|" .. slotTier])
		if hit then
			return hit.Pts, hit.Rarity, false, hit.IsValItem, wMeta
		end
		-- [FIX] Пробуем fallback по имени (без тира), прежде чем отдавать заглушку 1.5 Val
		local fbTier = ItemDatabaseFallback[clean] or (stripped ~= "" and ItemDatabaseFallback[stripped])
		if fbTier then
			return fbTier.Pts, fbTier.Rarity, false, fbTier.IsValItem, wMeta
		end
		return slotPts, slotLabel, false, isHighTier, wMeta
	end

	local fb = ItemDatabaseFallback[clean] or (stripped ~= "" and ItemDatabaseFallback[stripped])
	if fb then
		return fb.Pts, fb.Rarity, false, fb.IsValItem, wMeta
	end
	return PTS_COMMON, "Common", false, false, wMeta
end

local function formatValueSmart(ptsVal)
	if ptsVal <= 0 then
		return "0.00 Val"
	elseif ptsVal >= VAL_UNIT then
		if ptsVal % VAL_UNIT == 0 then
			return string.format("%.1f Val", ptsVal / VAL_UNIT)
		end
		return string.format("%.2f Val", ptsVal / VAL_UNIT)
	else
		local valFrac = ptsVal / VAL_UNIT
		if ptsVal == PTS_COMMON then return "0.01 Val (1 Com)"
		elseif ptsVal == PTS_UNCOMMON then return "0.03 Val (1 Unc)"
		elseif ptsVal == PTS_RARE then return "0.07 Val (1 Rare)"
		elseif ptsVal == PTS_LEGEND then return "0.20 Val (1 Leg)"
		elseif ptsVal == PTS_VINTAGE then return "0.25 Val (1 Vintage)"
		elseif ptsVal % PTS_LEGEND == 0 then
			return string.format("%.2f Val (%d Leg)", valFrac, math.floor(ptsVal / PTS_LEGEND))
		else
			return string.format("%.2f Val (%d Com)", valFrac, ptsVal)
		end
	end
end

local function formatProfitInValAndCom(yourPts, theirPts)
	local diffPts = theirPts - yourPts
	local diffVal = diffPts / VAL_UNIT
	if diffPts == 0 then return "0.00 Val", 0 end
	local sign = diffPts > 0 and "+" or ""
	local valStr = (math.abs(diffPts) >= VAL_UNIT) and string.format("%s%.1f Val", sign, diffVal) or string.format("%s%.2f Val", sign, diffVal)
	if yourPts > 0 and diffPts > 0 then
		local pct = math.floor((diffPts / yourPts) * 100 + 0.5)
		return string.format("%s (+%d%%)", valStr, pct), diffPts
	end
	return valStr, diffPts
end

local function fireSignalConnections(signal)
	local env = getfenv()
	local fired = false
	if type(env.firesignal) == "function" then
		if pcall(env.firesignal, signal) then fired = true end
	elseif type(env.getconnections) == "function" then
		local ok, conns = pcall(env.getconnections, signal)
		if ok and type(conns) == "table" then
			for idx, conn in ipairs(conns) do
				if type(conn.Fire) == "function" then
					pcall(conn.Fire, conn)
					fired = true
				elseif type(conn.Function) == "function" then
					pcall(conn.Function)
					fired = true
				end
			end
		end
	end
	return fired
end

local function triggerGuiButtonSignals(btn)
	if not btn or not btn:IsA("GuiButton") then return false end
	local a = fireSignalConnections(btn.MouseButton1Down)
	local b = fireSignalConnections(btn.MouseButton1Up)
	local c = fireSignalConnections(btn.MouseButton1Click)
	local d = fireSignalConnections(btn.Activated)
	local e = fireSignalConnections(btn.TouchTap)
	return a or b or c or d or e
end

local function ensureButtonVisibleInScroll(btn)
	local parent = btn.Parent
	while parent do
		if parent:IsA("ScrollingFrame") then
			local fTop, fBot = parent.AbsolutePosition.Y, parent.AbsolutePosition.Y + parent.AbsoluteSize.Y
			local oTop, oBot = btn.AbsolutePosition.Y, btn.AbsolutePosition.Y + btn.AbsoluteSize.Y
			if oTop < fTop or oBot > fBot then
				parent.CanvasPosition = Vector2.new(parent.CanvasPosition.X, math.max(0, (oTop - fTop) + parent.CanvasPosition.Y - parent.AbsoluteSize.Y * 0.3))
				task.wait(0.06)
			end
			break
		end
		parent = parent.Parent
	end
end

local function sendPhysicalTapAndClick(btn)
	ensureButtonVisibleInScroll(btn)
	local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
	if size.X > 0 and size.Y > 0 then
		local x = pos.X + size.X / 2
		local y = pos.Y + size.Y / 2 + GuiService:GetGuiInset().Y
		local mPos, mSize = MainFrame.AbsolutePosition, MainFrame.AbsoluteSize
		local isUnderMenu = (x >= mPos.X and x <= mPos.X + mSize.X and pos.Y >= mPos.Y and pos.Y <= mPos.Y + mSize.Y)
		local oldActive = MainFrame.Active
		if isUnderMenu then MainFrame.Active = false end
		pcall(function()
			VirtualInputManager:SendTouchEvent(0, 0, x, y)
			task.wait(0.04)
			VirtualInputManager:SendTouchEvent(0, 2, x, y)
		end)
		task.wait(0.03)
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
			task.wait(0.04)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
		if isUnderMenu then MainFrame.Active = oldActive end
	end
end

local function clickButton(btn)
	if not btn or not btn:IsA("GuiObject") then return false end
	if btn:IsA("GuiButton") then
		triggerGuiButtonSignals(btn)
	else
		for idx, desc in ipairs(btn:GetDescendants()) do
			if desc:IsA("GuiButton") then triggerGuiButtonSignals(desc) end
		end
	end
	sendPhysicalTapAndClick(btn)
	return true
end

local IgnoredItems = { ["default knife"] = true, ["default gun"] = true }
local RemovedFromYourOffer = {}
local lastOfferChangeTime = 0
local lastTradePartnerName = "Игрок"

local function getRemainingOfferCooldown()
	if lastOfferChangeTime <= 0 then return 0 end
	return math.max(0, OFFER_CHANGE_COOLDOWN - (os.clock() - lastOfferChangeTime))
end

local RomanMap = { I = 1, II = 2, III = 3, IV = 4, V = 5, VI = 6, VII = 7, VIII = 8, IX = 9, X = 10 }
local function parsePrestige(str)
	if not str or str == "" or str == "0" then return 0 end
	local clean = str:gsub("%s+", ""):upper()
	return RomanMap[clean] or tonumber(clean) or 1
end

local function isGuiVisible(obj)
	return obj ~= nil and obj:IsA("GuiObject") and obj.Visible
end

local function isCharacterAlive()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char ~= nil and hum ~= nil and hum.Health > 0
end

local function isTradeWindowOpen()
	local tradeGui = PlayerGui:FindFirstChild("TradeGUI")
	if tradeGui then
		if tradeGui:IsA("ScreenGui") and tradeGui.Enabled then
			local cont = tradeGui:FindFirstChild("Container")
			if cont and isGuiVisible(cont) then return true end
		elseif tradeGui:IsA("GuiObject") and tradeGui.Visible then
			return true
		end
	end
	local mainGui = PlayerGui:FindFirstChild("MainGUI")
	local gameFrame = mainGui and mainGui:FindFirstChild("Game")
	local tradeFrame = (gameFrame and gameFrame:FindFirstChild("Trade")) or (mainGui and mainGui:FindFirstChild("Trade"))
	return isGuiVisible(tradeFrame)
end

local function isTradeCompletedConfirmedInUI()
	local tradeGui = PlayerGui:FindFirstChild("TradeGUI")
	if not tradeGui then return false end
	for idx, obj in ipairs(tradeGui:GetDescendants()) do
		if obj:IsA("TextLabel") and obj.Visible then
			local raw = (obj.ContentText ~= "" and obj.ContentText) or obj.Text or ""
			local low = raw:lower()
			if low:find("trade completed") or low:find("trade successful") or low:find("обмен заверш") then
				return true
			end
		end
	end
	return false
end

local isRunning, isResetting, isManagingTrade = false, false, false
local isActivelySending = false
local isBalancingOffer = false
local isHoppingServer = false

local function hopToAnotherServer()
	if isHoppingServer then return end
	isHoppingServer = true

	local curPlace = game.PlaceId
	local modeName = ALLOWED_PLACE_IDS[curPlace]
	local placeId = modeName and curPlace or DEFAULT_MM2_PLACE_ID
	local labelMode = modeName or "MM2 Main (Fallback)"

	StatusLabel.Text = string.format("Статус: Перезахожу (%s)...", labelMode)
	writeLog(string.format("Прошло 10 минут — ищу другой сервер [%s | ID: %d]...", labelMode, placeId), LINORIA.AccentColor)

	local ok, servers = pcall(function()
		local apiHost = "https://games.roblox." .. "com/v1/games/"
		local url = string.format("%s%d/servers/Public?sortOrder=Desc&limit=100", apiHost, placeId)
		local raw = game:HttpGet(url)
		local decoded = HttpService:JSONDecode(raw)
		return decoded and decoded.data
	end)

	local candidates = {}
	if ok and type(servers) == "table" then
		for _, srv in ipairs(servers) do
			if type(srv) == "table" and srv.id and srv.id ~= game.JobId then
				local playing = tonumber(srv.playing) or 0
				local maxPlayers = tonumber(srv.maxPlayers) or 12
				if playing >= 3 and playing < (maxPlayers - 1) then
					table.insert(candidates, srv.id)
				end
			end
		end
	end

	if #candidates > 0 then
		local chosenJobId = candidates[math.random(1, #candidates)]
		writeLog("Найдено серверов: " .. #candidates .. " — телепортируюсь на " .. tostring(chosenJobId):sub(1, 8) .. "...", Color3.fromRGB(120, 245, 155))
		local tpOk, tpErr = pcall(function()
			TeleportService:TeleportToPlaceInstance(placeId, chosenJobId, LocalPlayer)
		end)
		if not tpOk then
			writeLog("Ошибка телепорта по JobId: " .. tostring(tpErr) .. " — пробую обычный реконнект...", Color3.fromRGB(245, 145, 145))
			pcall(function() TeleportService:Teleport(placeId, LocalPlayer) end)
		end
	else
		writeLog("Список серверов не получен — телепортируюсь в " .. labelMode .. "...", Color3.fromRGB(235, 200, 130))
		pcall(function() TeleportService:Teleport(placeId, LocalPlayer) end)
	end

	task.wait(10)
	isHoppingServer = false
end

local function clearTradeList()
	for idx, child in ipairs(Scroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") or child:IsA("TextButton") then
			child:Destroy()
		end
	end
end

local function resolvePartnerUserId(partnerNick)
	if not partnerNick or partnerNick == "" then return nil end
	local clean = partnerNick:match("^%s*(.-)%s*$")
	if clean:sub(1, 1) == "@" then clean = clean:sub(2) end
	local low = clean:lower()

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			if plr.Name:lower() == low or plr.DisplayName:lower() == low then
				return plr.UserId
			end
		end
	end

	local ok, uid = pcall(function()
		return Players:GetUserIdFromNameAsync(clean)
	end)
	if ok and type(uid) == "number" and uid > 0 then
		return uid
	end
	return nil
end

local function loadAvatarHeadshotAsync(imgLabel, userId, partnerNick)
	task.spawn(function()
		local targetUid = userId or resolvePartnerUserId(partnerNick)
		if not targetUid or not imgLabel or not imgLabel.Parent then return end
		local ok, content = pcall(function()
			return Players:GetUserThumbnailAsync(targetUid, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok and type(content) == "string" and content ~= "" and imgLabel and imgLabel.Parent then
			imgLabel.Image = content
		end
	end)
end

-- Linoria Flat Trade History Card with Player Avatar
local function createTradeHistoryCard(rec, orderIdx)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -6, 0, 56)
	card.BackgroundColor3 = LINORIA.MainColor
	card.BorderSizePixel = 1
	card.BorderColor3 = LINORIA.OutlineColor
	card.LayoutOrder = orderIdx
	card.ZIndex = 4
	card.Parent = Scroll

	local sideBar = Instance.new("Frame")
	sideBar.Size = UDim2.new(0, 3, 1, 0)
	sideBar.BackgroundColor3 = rec.Success and Color3.fromRGB(90, 225, 135) or Color3.fromRGB(225, 85, 85)
	sideBar.BorderSizePixel = 0
	sideBar.ZIndex = 5
	sideBar.Parent = card

	local avatarFrame = Instance.new("Frame")
	avatarFrame.Size = UDim2.new(0, 44, 0, 44)
	avatarFrame.Position = UDim2.new(0, 8, 0.5, -22)
	avatarFrame.BackgroundColor3 = LINORIA.BackgroundColor
	avatarFrame.BorderSizePixel = 1
	avatarFrame.BorderColor3 = rec.Success and Color3.fromRGB(90, 225, 135) or LINORIA.OutlineColor
	avatarFrame.ZIndex = 5
	avatarFrame.Parent = card

	local avatarImg = Instance.new("ImageLabel")
	avatarImg.Size = UDim2.new(1, -2, 1, -2)
	avatarImg.Position = UDim2.new(0, 1, 0, 1)
	avatarImg.BackgroundTransparency = 1
	avatarImg.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png"
	avatarImg.ScaleType = Enum.ScaleType.Crop
	avatarImg.ZIndex = 6
	avatarImg.Parent = avatarFrame

	loadAvatarHeadshotAsync(avatarImg, rec.PartnerUserId, rec.Partner)

	local statusTag = rec.Success and "OK" or "DECLINE"
	local topLine = Instance.new("TextLabel")
	topLine.Size = UDim2.new(1, -134, 0, 17)
	topLine.Position = UDim2.new(0, 58, 0, 2)
	topLine.BackgroundTransparency = 1
	topLine.Text = string.format("[%s] [%s] %s", rec.TimeStr, statusTag, rec.Partner)
	topLine.TextColor3 = rec.Success and Color3.fromRGB(120, 245, 155) or Color3.fromRGB(245, 130, 130)
	topLine.TextStrokeTransparency = 0.6
	topLine.TextXAlignment = Enum.TextXAlignment.Left
	topLine.Font = LINORIA.Font
	topLine.TextSize = 12
	topLine.TextTruncate = Enum.TextTruncate.AtEnd
	topLine.ZIndex = 5
	topLine.Parent = card

	local midLine = Instance.new("TextLabel")
	midLine.Size = UDim2.new(1, -134, 0, 16)
	midLine.Position = UDim2.new(0, 58, 0, 19)
	midLine.BackgroundTransparency = 1
	midLine.Text = rec.Success and ("Плюс: " .. rec.ProfitValStr) or ("Причина: " .. rec.Reason)
	midLine.TextColor3 = LINORIA.FontColor
	midLine.TextStrokeTransparency = 0.7
	midLine.TextXAlignment = Enum.TextXAlignment.Left
	midLine.Font = LINORIA.Font
	midLine.TextSize = 11
	midLine.TextTruncate = Enum.TextTruncate.AtEnd
	midLine.ZIndex = 5
	midLine.Parent = card

	local itemsLine = Instance.new("TextLabel")
	itemsLine.Size = UDim2.new(1, -134, 0, 16)
	itemsLine.Position = UDim2.new(0, 58, 0, 36)
	itemsLine.BackgroundTransparency = 1
	itemsLine.Text = string.format("Мой: %s -> Их: %s", rec.YourShort or "пусто", rec.TheirShort or "пусто")
	itemsLine.TextColor3 = LINORIA.DimFontColor
	itemsLine.TextStrokeTransparency = 0.7
	itemsLine.TextXAlignment = Enum.TextXAlignment.Left
	itemsLine.Font = LINORIA.Font
	itemsLine.TextSize = 11
	itemsLine.TextTruncate = Enum.TextTruncate.AtEnd
	itemsLine.ZIndex = 5
	itemsLine.Parent = card

	local openBtn = Instance.new("TextButton")
	openBtn.Size = UDim2.new(0, 66, 0, 24)
	openBtn.Position = UDim2.new(1, -72, 0.5, -12)
	openBtn.BackgroundColor3 = LINORIA.SectionColor
	openBtn.BorderSizePixel = 1
	openBtn.BorderColor3 = LINORIA.AccentColor
	openBtn.Text = "Открыть"
	openBtn.TextColor3 = LINORIA.FontColor
	openBtn.TextStrokeTransparency = 0.6
	openBtn.Font = LINORIA.Font
	openBtn.TextSize = 11
	openBtn.ZIndex = 5
	openBtn.Parent = card
	openBtn.MouseButton1Click:Connect(function() openTradeDetailModal(rec) end)
end

renderTradeHistoryList = function()
	clearTradeList()
	if not ENABLE_TRADE_LOGS then
		TradesSummaryLabel.Text = "Трейд-логи отключены"
		local notice = Instance.new("TextLabel")
		notice.Size = UDim2.new(1, -6, 0, 44)
		notice.BackgroundColor3 = LINORIA.MainColor
		notice.BorderSizePixel = 1
		notice.BorderColor3 = LINORIA.OutlineColor
		notice.Text = "Трейд-логи отключены.\nВключите их во вкладке «Настройки»."
		notice.TextColor3 = LINORIA.DimFontColor
		notice.TextStrokeTransparency = 0.6
		notice.Font = LINORIA.Font
		notice.TextSize = 12
		notice.ZIndex = 4
		notice.Parent = Scroll
		return
	end

	local totalProfitPts, successCount = 0, 0
	for idx, rec in ipairs(TradeHistory) do
		if rec.Success then
			successCount = successCount + 1
			totalProfitPts = totalProfitPts + (rec.ProfitPts or 0)
		end
	end

	TradesSummaryLabel.Text = string.format("Всего: %d (OK: %d) | Плюс: +%.2f Val", #TradeHistory, successCount, totalProfitPts / VAL_UNIT)

	if #TradeHistory == 0 then
		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, -6, 0, 30)
		emptyLbl.BackgroundColor3 = LINORIA.MainColor
		emptyLbl.BorderSizePixel = 1
		emptyLbl.BorderColor3 = LINORIA.OutlineColor
		emptyLbl.Text = " История трейдов пуста. Ожидание сделок..."
		emptyLbl.TextColor3 = LINORIA.DimFontColor
		emptyLbl.TextStrokeTransparency = 0.6
		emptyLbl.TextXAlignment = Enum.TextXAlignment.Left
		emptyLbl.Font = LINORIA.Font
		emptyLbl.TextSize = 12
		emptyLbl.ZIndex = 4
		emptyLbl.Parent = Scroll
		return
	end

	local order = 0
	for revIdx = #TradeHistory, 1, -1 do
		order = order + 1
		createTradeHistoryCard(TradeHistory[revIdx], order)
	end
end

ClearTradesBtn.MouseButton1Click:Connect(function()
	table.clear(TradeHistory)
	DetailOverlay.Visible = false
	renderTradeHistoryList()
	writeLog("История трейдов очищена.", LINORIA.DimFontColor)
end)

renderTradeHistoryList()
task.spawn(function()
	loadValuesFromGitHub(function(msg) StatusLabel.Text = "Статус: " .. msg end)
end)

local function extractCleanPartnerNick(rawText)
	local s = rawText:gsub("'s Offer", "")
	if s:sub(1, 1) == "(" and s:sub(-1) == ")" then s = s:sub(2, -2) end
	return s:match("^%s*(.-)%s*$") or ""
end

local function getTradeWindowContainers()
	local tradeGui = PlayerGui:FindFirstChild("TradeGUI")
	local topContainer = tradeGui and tradeGui:FindFirstChild("Container")
	if not topContainer then return nil end

	local itemsFrame = topContainer:FindFirstChild("Items")
	local mainFrame = itemsFrame and itemsFrame:FindFirstChild("Main")
	local weaponsFrame = mainFrame and mainFrame:FindFirstChild("Weapons")
	local weaponsItems = weaponsFrame and weaponsFrame:FindFirstChild("Items")
	local weaponsContainer = weaponsItems and weaponsItems:FindFirstChild("Container")
	local currentFolder = weaponsContainer and weaponsContainer:FindFirstChild("Current")
	local inventoryContainer = currentFolder and currentFolder:FindFirstChild("Container")

	local tradePanel = topContainer:FindFirstChild("Trade")
	local theirOffer = tradePanel and tradePanel:FindFirstChild("TheirOffer")
	local theirContainer = theirOffer and theirOffer:FindFirstChild("Container")
	local yourOffer = tradePanel and tradePanel:FindFirstChild("YourOffer")
	local yourContainer = yourOffer and yourOffer:FindFirstChild("Container")

	local partnerName = lastTradePartnerName
	if theirOffer then
		for idx, ch in ipairs(theirOffer:GetChildren()) do
			if ch:IsA("TextLabel") then
				local txt = (ch.ContentText ~= "" and ch.ContentText) or ch.Text or ""
				local upper = txt:upper():gsub("%s+", " ")
				if txt ~= "" and upper ~= "THEIR OFFER" and upper ~= "THEIR OFFER:" then
					local cleanNick = extractCleanPartnerNick(txt)
					if cleanNick ~= "" then
						partnerName = cleanNick
						break
					end
				end
			end
		end
	end

	local actions = tradePanel and tradePanel:FindFirstChild("Actions")
	local acceptFrame = actions and actions:FindFirstChild("Accept")
	local acceptBtn = acceptFrame and acceptFrame:FindFirstChild("ActionButton")
	local acceptCooldown = acceptFrame and acceptFrame:FindFirstChild("Cooldown")
	local confirmFrame = acceptFrame and acceptFrame:FindFirstChild("Confirm")
	local confirmBtn = confirmFrame and confirmFrame:FindFirstChild("ActionButton")
	local cancelFrame = acceptFrame and acceptFrame:FindFirstChild("Cancel")
	local cancelBtn = cancelFrame and cancelFrame:FindFirstChild("ActionButton")
	local declineFrame = actions and actions:FindFirstChild("Decline")
	local declineBtn = declineFrame and declineFrame:FindFirstChild("ActionButton")

	return {
		PartnerName = partnerName,
		WeaponsFrame = weaponsFrame,
		Inventory = inventoryContainer,
		TheirContainer = theirContainer,
		YourContainer = yourContainer,
		AcceptBtn = acceptBtn,
		AcceptCooldown = acceptCooldown,
		ConfirmFrame = confirmFrame,
		ConfirmBtn = confirmBtn,
		CancelFrame = cancelFrame,
		CancelBtn = cancelBtn,
		DeclineBtn = declineBtn,
	}
end

local function extractSlotImageUri(slot, slotCont, wMeta)
	if slot then
		local directIcon = (slotCont and slotCont:FindFirstChild("Icon")) or slot:FindFirstChild("Icon")
		if directIcon and (directIcon:IsA("ImageLabel") or directIcon:IsA("ImageButton")) and directIcon.Image ~= "" then
			return directIcon.Image
		end
		for _, desc in ipairs(slot:GetDescendants()) do
			if (desc:IsA("ImageLabel") or desc:IsA("ImageButton")) and desc.Name == "Icon" and desc.Image ~= "" then
				return desc.Image
			end
		end
	end
	if wMeta then
		if wMeta.RawImage and wMeta.RawImage ~= "" then return wMeta.RawImage end
		if wMeta.AssetId and wMeta.AssetId ~= "" then return "rbxassetid://" .. wMeta.AssetId end
	end
	return ""
end

local function readSlotInfo(slot, isOfferSlot)
	if not slot:IsA("GuiObject") or not slot.Visible then return nil end
	local slotCont = slot:FindFirstChild("Container")
	if not slotCont then return nil end
	local actionBtn = slotCont:FindFirstChild("ActionButton") or slotCont:FindFirstChildOfClass("GuiButton") or slot:FindFirstChildOfClass("GuiButton")
	local lockedObj = slotCont:FindFirstChild("Locked") or slot:FindFirstChild("Locked")
	local itemNameFrame = slot:FindFirstChild("ItemName") or slotCont:FindFirstChild("ItemName")
	local nameLabel = itemNameFrame and itemNameFrame:FindFirstChild("Label")

	local rawName = ""
	if nameLabel and nameLabel:IsA("TextLabel") then
		rawName = (nameLabel.ContentText ~= "" and nameLabel.ContentText) or nameLabel.Text
	end
	local cleanName = normalizeName(rawName)
	if cleanName == "" then return nil end

	local count = parseSlotStackCount(slotCont, isOfferSlot)
	local isLocked = lockedObj ~= nil and lockedObj:IsA("GuiObject") and lockedObj.Visible
	local unitPts, rarityStr, isPet, isValItem, wMeta = resolveItemValueAndRarity(rawName, slot)
	local wKind = wMeta and wMeta.Kind or "any"
	local wAsset = (wMeta and wMeta.AssetId and wMeta.AssetId ~= "") and wMeta.AssetId or ""
	local typedKey = (wAsset ~= "") and (cleanName .. "|" .. wAsset) or (cleanName .. "|" .. wKind .. "|" .. tostring(unitPts))
	local imgUri = extractSlotImageUri(slot, slotCont, wMeta)

	return {
		SlotObj = slot,
		RawName = rawName,
		CleanName = cleanName,
		BaseName = stripModifiers(cleanName),
		WeaponMeta = wMeta,
		WeaponKind = wKind,
		WeaponTag = formatWeaponTag(wMeta),
		Image = imgUri,
		TypedKey = typedKey,
		Rarity = rarityStr,
		IsPet = isPet,
		IsValItem = isValItem,
		Count = count,
		IsLocked = isLocked,
		ActionBtn = actionBtn,
		UnitPts = unitPts,
		TotalPts = unitPts * count
	}
end

local function scanInventory(invCont)
	local list = {}
	if not invCont then return list end
	for idx, ch in ipairs(invCont:GetChildren()) do
		local info = readSlotInfo(ch, false)
		if info then table.insert(list, info) end
	end
	return list
end

local function scanOffer(offerCont)
	local list, totalPts, hasPet = {}, 0, false
	if not offerCont then return list, 0, false end
	for idx, slot in ipairs(offerCont:GetChildren()) do
		local info = readSlotInfo(slot, true)
		if info then
			table.insert(list, info)
			if info.IsPet then hasPet = true
			else totalPts = totalPts + info.TotalPts end
		end
	end
	return list, totalPts, hasPet
end

local function formatShortItemsList(items)
	if #items == 0 then return "пусто" end
	local parts = {}
	for idx, it in ipairs(items) do
		local q = it.Count > 1 and (" x" .. tostring(it.Count)) or ""
		table.insert(parts, string.format("%s%s%s (%s)", it.RawName, it.WeaponTag, q, formatValueSmart(it.TotalPts)))
	end
	return table.concat(parts, ", ")
end

local function formatCompactItemsNames(items)
	if #items == 0 then return "пусто" end
	local parts = {}
	for idx, it in ipairs(items) do
		local q = it.Count > 1 and (" x" .. tostring(it.Count)) or ""
		table.insert(parts, string.format("%s%s%s", it.RawName, it.WeaponTag, q))
	end
	return table.concat(parts, ", ")
end

local function serializeOfferItemsWithIcons(items)
	local arr = {}
	for idx, it in ipairs(items) do
		table.insert(arr, {
			Name = it.RawName,
			Tag = it.WeaponTag,
			Count = it.Count,
			Rarity = it.Rarity,
			ValStr = formatValueSmart(it.TotalPts),
			Image = it.Image or ""
		})
	end
	return arr
end

local function countOfferCopiesTyped(offerCont, typedKey, cleanName)
	local items = scanOffer(offerCont)
	local total = 0
	for idx, it in ipairs(items) do
		if (typedKey ~= "" and it.TypedKey == typedKey) or (typedKey == "" and it.CleanName == cleanName) then
			total = total + it.Count
		end
	end
	return total
end

local function getAvailableInventory(invCont, yourCont, ignoreRemoved)
	local out = {}
	for idx, info in ipairs(scanInventory(invCont)) do
		if not info.IsLocked and not info.IsPet and not IgnoredItems[info.CleanName] and not IgnoredItems[info.BaseName] and info.ActionBtn then
			local wasRemoved = (not ignoreRemoved) and (RemovedFromYourOffer[info.TypedKey] or RemovedFromYourOffer[info.CleanName])
			local inOfferCount = countOfferCopiesTyped(yourCont, info.TypedKey, info.CleanName)
			local rem = info.Count - inOfferCount
			if not wasRemoved and rem > 0 then
				info.AvailableCount = rem
				info.TotalPts = info.UnitPts * rem
				table.insert(out, info)
			end
		end
	end
	return out
end

local function buildSnapshot(theirCont, yourCont)
	local tItems, tPts, tPet = scanOffer(theirCont)
	local yItems, yPts, yPet = scanOffer(yourCont)
	local p = { string.format("T:%d:%d:%s", tPts, #tItems, tostring(tPet)) }
	for idx, it in ipairs(tItems) do
		table.insert(p, string.format("T_%s_%d_%d_%s", it.TypedKey, it.Count, it.TotalPts, tostring(it.IsPet)))
	end
	table.insert(p, string.format("Y:%d:%d:%s", yPts, #yItems, tostring(yPet)))
	for idx, it in ipairs(yItems) do
		table.insert(p, string.format("Y_%s_%d_%d", it.TypedKey, it.Count, it.TotalPts))
	end
	return table.concat(p, "|")
end

local function addSlotToTrade(itemInfo, yourCont)
	if not itemInfo or itemInfo.IsPet or not itemInfo.ActionBtn then return false end
	local startCnt = countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName)

	triggerGuiButtonSignals(itemInfo.ActionBtn)
	local t1 = 0
	while t1 < 0.55 do
		task.wait(0.07)
		t1 = t1 + 0.07
		if countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName) > startCnt then
			lastOfferChangeTime = os.clock()
			writeLog(string.format("[+] Добавил: %s%s (%s)", itemInfo.RawName, itemInfo.WeaponTag, formatValueSmart(itemInfo.UnitPts)), Color3.fromRGB(120, 245, 155))
			return true
		end
	end

	sendPhysicalTapAndClick(itemInfo.ActionBtn)
	local t2 = 0
	while t2 < 0.75 do
		task.wait(0.07)
		t2 = t2 + 0.07
		if countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName) > startCnt then
			lastOfferChangeTime = os.clock()
			writeLog(string.format("[+] Добавил: %s%s (%s)", itemInfo.RawName, itemInfo.WeaponTag, formatValueSmart(itemInfo.UnitPts)), Color3.fromRGB(120, 245, 155))
			return true
		end
	end

	return false
end

local function triggerAllSlotButtons(slotObj, primaryBtn)
	if primaryBtn and primaryBtn:IsA("GuiButton") then triggerGuiButtonSignals(primaryBtn) end
	if slotObj then
		for idx, desc in ipairs(slotObj:GetDescendants()) do
			if desc:IsA("GuiButton") and desc ~= primaryBtn then triggerGuiButtonSignals(desc) end
		end
	end
end

local function removeSlotFromTrade(itemInfo, yourCont)
	if not itemInfo then return false end

	local startCnt = countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName)
	local _, startPts = scanOffer(yourCont)

	triggerAllSlotButtons(itemInfo.SlotObj, itemInfo.ActionBtn)
	local t1 = 0
	while t1 < 0.55 do
		task.wait(0.07)
		t1 = t1 + 0.07
		local nowCnt = countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName)
		local _, nowPts = scanOffer(yourCont)
		if nowCnt < startCnt or nowPts < startPts then
			lastOfferChangeTime = os.clock()
			writeLog(string.format("[-] Убрал: %s%s (%s)", itemInfo.RawName, itemInfo.WeaponTag, formatValueSmart(itemInfo.UnitPts)), Color3.fromRGB(240, 185, 130))
			return true
		end
	end

	local clickTarget = itemInfo.ActionBtn or itemInfo.SlotObj
	if clickTarget and clickTarget:IsA("GuiObject") then sendPhysicalTapAndClick(clickTarget) end
	local t2 = 0
	while t2 < 0.75 do
		task.wait(0.07)
		t2 = t2 + 0.07
		local nowCnt = countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName)
		local _, nowPts = scanOffer(yourCont)
		if nowCnt < startCnt or nowPts < startPts then
			lastOfferChangeTime = os.clock()
			writeLog(string.format("[-] Убрал: %s%s (%s)", itemInfo.RawName, itemInfo.WeaponTag, formatValueSmart(itemInfo.UnitPts)), Color3.fromRGB(240, 185, 130))
			return true
		end
	end

	return false
end

local function clearAllYourOfferSlots(yourCont)
	if not yourCont then return end
	local yItems = scanOffer(yourCont)
	if #yItems > 0 then writeLog("Очищаю свой оффер...", Color3.fromRGB(240, 185, 130)) end
	local guard = 0
	while isTradeWindowOpen() and #yItems > 0 and guard < 16 do
		guard = guard + 1
		removeSlotFromTrade(yItems[1], yourCont)
		task.wait(0.15)
		yItems = scanOffer(yourCont)
	end
end

local function calculateTargetRange(theirPts, totalInvPts)
	if theirPts <= PTS_COMMON then return 0, 0 end

	local maxP = math.floor(theirPts * MAX_PROFIT_RATIO)
	local minP = math.max(PTS_COMMON, math.floor(theirPts * MIN_FAIR_RATIO))

	if theirPts == PTS_LEGEND then
		if MAX_PROFIT_RATIO >= 0.70 then
			minP = 7
			maxP = 11
		elseif MAX_PROFIT_RATIO >= 0.55 then
			minP = 6
			maxP = 9
		else
			minP = 4
			maxP = 7
		end
	elseif theirPts >= 8 and theirPts <= 19 then
		minP = math.max(PTS_COMMON, math.floor(theirPts * 0.45))
		maxP = math.max(minP, math.floor(theirPts * 0.65))
	elseif theirPts == PTS_RARE then
		if MAX_PROFIT_RATIO >= 0.70 then
			minP = 3
			maxP = 5
		elseif MAX_PROFIT_RATIO >= 0.55 then
			minP = 2
			maxP = 4
		else
			minP = 1
			maxP = 3
		end
	elseif theirPts == PTS_UNCOMMON then
		minP = 1
		maxP = 2
	end

	if totalInvPts < minP and theirPts >= (PTS_COMMON * 2) then
		minP = math.max(PTS_COMMON, totalInvPts)
	end

	if maxP >= theirPts then maxP = theirPts - 1 end
	if maxP < PTS_COMMON then maxP = PTS_COMMON end
	if minP > maxP then minP = maxP end
	return minP, maxP
end

local function buildSmartDealPlan(allPoolItems, minPts, maxPts, theirPts)
	local groups = {}
	local groupByTyped = {}
	for idx, item in ipairs(allPoolItems) do
		if item.UnitPts > 0 and item.UnitPts <= maxPts and item.UnitPts < theirPts then
			local existing = groupByTyped[item.TypedKey]
			if existing then
				existing.MaxCount = existing.MaxCount + item.Count
				existing.CurrentCount = existing.CurrentCount + (item.CurrentCount or 0)
			else
				local g = {
					TypedKey = item.TypedKey,
					CleanName = item.CleanName,
					RawName = item.RawName,
					UnitPts = item.UnitPts,
					MaxCount = item.Count,
					CurrentCount = item.CurrentCount or 0
				}
				groupByTyped[item.TypedKey] = g
				table.insert(groups, g)
			end
		end
	end

	table.sort(groups, function(a, b)
		if a.UnitPts ~= b.UnitPts then return a.UnitPts > b.UnitPts end
		if a.CurrentCount ~= b.CurrentCount then return a.CurrentCount > b.CurrentCount end
		if a.MaxCount ~= b.MaxCount then return a.MaxCount > b.MaxCount end
		return a.TypedKey < b.TypedKey
	end)

	if #groups > 24 then
		local trimmed = {}
		for i = 1, 24 do trimmed[i] = groups[i] end
		groups = trimmed
	end

	local bestList = {}
	local bestPts = 0
	local bestScore = -math.huge
	local curList = {}

	local function dfs(stepIdx, slotsUsed, curPts, keptBonus)
		if curPts > 0 then
			local inRange = (curPts >= minPts and curPts <= maxPts)
			local score = 0
			if inRange then
				score = 1000000 - (curPts - minPts) * 40 - slotsUsed * 15 + keptBonus * 10
			else
				score = curPts * 120 - slotsUsed * 10 + keptBonus * 8
			end
			if score > bestScore then
				bestScore = score
				bestPts = curPts
				table.clear(bestList)
				for idx, entry in ipairs(curList) do
					table.insert(bestList, { TypedKey = entry.TypedKey, CleanName = entry.CleanName, Count = entry.Count })
				end
			end
		end

		if slotsUsed >= 4 or stepIdx > #groups or curPts >= maxPts then return end

		local g = groups[stepIdx]
		local maxCanTake = math.min(g.MaxCount, math.floor((maxPts - curPts) / g.UnitPts))
		for take = maxCanTake, 0, -1 do
			if take > 0 then
				local bonus = math.min(take, g.CurrentCount)
				table.insert(curList, { TypedKey = g.TypedKey, CleanName = g.CleanName, Count = take })
				dfs(stepIdx + 1, slotsUsed + 1, curPts + take * g.UnitPts, keptBonus + bonus)
				table.remove(curList)
			else
				dfs(stepIdx + 1, slotsUsed, curPts, keptBonus)
			end
		end
	end

	dfs(1, 0, 0, 0)
	return bestList, bestPts
end

local function balanceYourOffer(theirPts, remTime)
	if isBalancingOffer then return end
	isBalancingOffer = true

	local ok, err = pcall(function()
		local ui = getTradeWindowContainers()
		if not ui or not ui.Inventory or not ui.YourContainer then return end

		if ui.WeaponsFrame and ui.WeaponsFrame:IsA("GuiObject") then
			ui.WeaponsFrame.Visible = true
		end

		if theirPts <= PTS_COMMON then
			clearAllYourOfferSlots(ui.YourContainer)
			StatusLabel.Text = string.format("Их (%s) слишком мало! Жду ещё (%dс)...", formatValueSmart(theirPts), math.ceil(remTime))
			return
		end

		table.clear(RemovedFromYourOffer)

		local invList = scanInventory(ui.Inventory)
		local yourItems, yourPts = scanOffer(ui.YourContainer)

		local fullPool = {}
		local totalInv = 0
		for idx, info in ipairs(invList) do
			if not info.IsLocked and not info.IsPet and not IgnoredItems[info.CleanName] and not IgnoredItems[info.BaseName] and info.ActionBtn then
				local inOfferNow = countOfferCopiesTyped(ui.YourContainer, info.TypedKey, info.CleanName)
				local totalAvailable = math.max(info.Count, inOfferNow)
				if totalAvailable > 0 then
					table.insert(fullPool, {
						TypedKey = info.TypedKey,
						CleanName = info.CleanName,
						RawName = info.RawName,
						UnitPts = info.UnitPts,
						Count = totalAvailable,
						CurrentCount = inOfferNow
					})
					totalInv = totalInv + info.UnitPts * totalAvailable
				end
			end
		end
		for idx, yIt in ipairs(yourItems) do
			local foundInPool = false
			for pIdx, pIt in ipairs(fullPool) do
				if pIt.TypedKey == yIt.TypedKey then foundInPool = true break end
			end
			if not foundInPool then
				table.insert(fullPool, {
					TypedKey = yIt.TypedKey,
					CleanName = yIt.CleanName,
					RawName = yIt.RawName,
					UnitPts = yIt.UnitPts,
					Count = yIt.Count,
					CurrentCount = yIt.Count
				})
				totalInv = totalInv + yIt.TotalPts
			end
		end

		local rangeMin, rangeMax = calculateTargetRange(theirPts, totalInv)
		writeLog(string.format("Пересчёт под Их %s | Бюджет: %s .. %s", formatValueSmart(theirPts), formatValueSmart(rangeMin), formatValueSmart(rangeMax)), LINORIA.AccentColor)

		local desiredList, plannedPts = buildSmartDealPlan(fullPool, rangeMin, rangeMax, theirPts)
		if plannedPts <= 0 then
			clearAllYourOfferSlots(ui.YourContainer)
			StatusLabel.Text = string.format("Их (%s) мало или нет подходящих вещей! (%dс)", formatValueSmart(theirPts), math.ceil(remTime))
			return
		end

		local desiredMap = {}
		for idx, entry in ipairs(desiredList) do desiredMap[entry.TypedKey] = entry.Count end

		local removeGuard = 0
		while isTradeWindowOpen() and removeGuard < 14 do
			removeGuard = removeGuard + 1
			ui = getTradeWindowContainers()
			if not ui or not ui.YourContainer then return end
			yourItems = scanOffer(ui.YourContainer)
			local removedAny = false
			for idx, yIt in ipairs(yourItems) do
				local wantCount = desiredMap[yIt.TypedKey] or 0
				local curCount = countOfferCopiesTyped(ui.YourContainer, yIt.TypedKey, yIt.CleanName)
				if curCount > wantCount then
					if removeSlotFromTrade(yIt, ui.YourContainer) then
						removedAny = true
						task.wait(0.2)
						break
					end
				end
			end
			if not removedAny then break end
		end

		local failedAdd = {}
		local addGuard = 0
		while isTradeWindowOpen() and addGuard < 24 do
			addGuard = addGuard + 1
			ui = getTradeWindowContainers()
			if not ui or not ui.Inventory or not ui.YourContainer then return end

			local addedAny = false
			for idx, entry in ipairs(desiredList) do
				local tKey = entry.TypedKey
				local wantCount = entry.Count
				if (failedAdd[tKey] or 0) < 3 then
					local curCount = countOfferCopiesTyped(ui.YourContainer, tKey, entry.CleanName)
					if curCount < wantCount then
						local invItem = nil
						for invIdx, info in ipairs(scanInventory(ui.Inventory)) do
							if info.TypedKey == tKey and not info.IsLocked and not info.IsPet and info.ActionBtn and (info.Count - curCount) > 0 then
								invItem = info
								break
							end
						end
						if invItem then
							if addSlotToTrade(invItem, ui.YourContainer) then
								addedAny = true
								task.wait(0.28)
								break
							else
								failedAdd[tKey] = (failedAdd[tKey] or 0) + 1
							end
						else
							failedAdd[tKey] = 3
						end
					end
				end
			end

			if not addedAny then break end
		end

		ui = getTradeWindowContainers()
		if ui and ui.YourContainer then
			yourItems, yourPts = scanOffer(ui.YourContainer)
		end

		local profLogStr = formatProfitInValAndCom(yourPts, theirPts)
		writeLog(string.format("Сделка собрана: Мой = %s | Их = %s | Профит: %s", formatValueSmart(yourPts), formatValueSmart(theirPts), profLogStr), Color3.fromRGB(120, 245, 155))

		if yourPts == 0 then
			StatusLabel.Text = string.format("Их (%s) мало! Жду ещё (%dс)...", formatValueSmart(theirPts), math.ceil(remTime))
		end
	end)

	isBalancingOffer = false
	if not ok and err then
		writeLog("Ошибка балансировки: " .. tostring(err), Color3.fromRGB(245, 110, 110))
	end
end
local function recordFinishedTrade(rec)
	if not ENABLE_TRADE_LOGS then return end
	table.insert(TradeHistory, rec)
	renderTradeHistoryList()
end

local function handleActiveTradeSession()
	if isManagingTrade then return end
	isManagingTrade = true

	task.spawn(function()
		local w = 0
		while w < 3.0 and isTradeWindowOpen() do
			local checkUI = getTradeWindowContainers()
			if checkUI and checkUI.Inventory and #scanInventory(checkUI.Inventory) > 0 then break end
			task.wait(0.25)
			w = w + 0.25
		end

		if not isTradeWindowOpen() then
			recordFinishedTrade({
				Partner = lastTradePartnerName,
				PartnerUserId = resolvePartnerUserId(lastTradePartnerName),
				Success = false,
				Reason = "Закрыто до загрузки",
				YourItemsData = {},
				TheirItemsData = {},
				YourTotalStr = "0.00 Val",
				TheirTotalStr = "0.00 Val",
				YourShort = "пусто",
				TheirShort = "пусто",
				YourPts = 0,
				TheirPts = 0,
				ProfitValStr = "0.00 Val",
				ProfitPts = 0,
				TimeStr = os.date("%H:%M")
			})
			isManagingTrade = false
			return
		end

		if not isDatabaseLoaded then loadValuesFromGitHub(nil) end

		table.clear(RemovedFromYourOffer)
		forceRebalanceFlag = false
		lastOfferChangeTime = os.clock()
		local startTime = os.clock()
		local sessionUI = getTradeWindowContainers()
		if not sessionUI or not sessionUI.Inventory then
			isManagingTrade = false
			return
		end

		local partnerName = sessionUI.PartnerName or lastTradePartnerName
		local partnerUid = resolvePartnerUserId(partnerName)
		writeLog(string.format("=== ОКНО ТРЕЙДА ОТКРЫТО (Партнёр: %s) ===", partnerName), LINORIA.AccentColor)

		if sessionUI.WeaponsFrame and sessionUI.WeaponsFrame:IsA("GuiObject") then
			sessionUI.WeaponsFrame.Visible = true
		end

		local swappedFlag, lastDomChange = false, 0
		local conns = {}

		local function bindCont(cont, isTheir)
			if not cont then return end
			for idx, slot in ipairs(cont:GetChildren()) do
				if slot:IsA("GuiObject") then
					table.insert(conns, slot:GetPropertyChangedSignal("Visible"):Connect(function()
						if isBalancingOffer then return end
						lastOfferChangeTime = os.clock()
						if isTheir then
							lastDomChange = os.clock()
							swappedFlag = true
							table.clear(RemovedFromYourOffer)
						end
					end))
					local sc = slot:FindFirstChild("Container")
					local al = sc and sc:FindFirstChild("Amount")
					if al and al:IsA("TextLabel") then
						table.insert(conns, al:GetPropertyChangedSignal("Text"):Connect(function()
							if isBalancingOffer then return end
							lastOfferChangeTime = os.clock()
							if isTheir then
								lastDomChange = os.clock()
								swappedFlag = true
								table.clear(RemovedFromYourOffer)
							end
						end))
					end
					local tal = sc and sc:FindFirstChild("TradeAmount")
					if tal and tal:IsA("TextLabel") then
						table.insert(conns, tal:GetPropertyChangedSignal("Text"):Connect(function()
							if isBalancingOffer then return end
							lastOfferChangeTime = os.clock()
							if isTheir then
								lastDomChange = os.clock()
								swappedFlag = true
								table.clear(RemovedFromYourOffer)
							end
						end))
					end
				end
			end
		end

		bindCont(sessionUI.TheirContainer, true)
		bindCont(sessionUI.YourContainer, false)

		if ENABLE_SHOWCASE then
			isBalancingOffer = true
			local avail = getAvailableInventory(sessionUI.Inventory, sessionUI.YourContainer, false)
			if #avail > 0 then writeLog("Выставляю витрину (до 4 лучших вещей)...", LINORIA.DimFontColor) end
			for step = 1, math.min(SHOWCASE_COUNT, #avail) do
				if not isTradeWindowOpen() then break end
				sessionUI = getTradeWindowContainers()
				if not sessionUI then break end
				local tNow, tPts, tPet = scanOffer(sessionUI.TheirContainer)
				if #tNow > 0 and (tPts > 0 or tPet) then break end
				local fresh = getAvailableInventory(sessionUI.Inventory, sessionUI.YourContainer, false)
				table.sort(fresh, function(a, b)
					if a.UnitPts ~= b.UnitPts then return a.UnitPts > b.UnitPts end
					return a.TypedKey < b.TypedKey
				end)
				if not fresh[1] then break end
				if not addSlotToTrade(fresh[1], sessionUI.YourContainer) then
					RemovedFromYourOffer[fresh[1].TypedKey] = true
				end
				task.wait(0.22)
			end
			isBalancingOffer = false
		end

		local lastAcceptT, lastConfirmT = 0, 0
		local lastWaitPartnerLogT = 0
		local acceptedSnap = nil
		local prevTheirSnap = ""
		local lastBalancedForTheirSig = ""
		local clickedConfirm = false
		local tradeCompleted = false
		local closeReason = "Игрок отменил или закрыл трейд"

		local lastYData, lastTData = {}, {}
		local lastYTotalStr, lastTTotalStr = "0.00 Val", "0.00 Val"
		local lastYShort, lastTShort = "пусто", "пусто"
		local lastYPts, lastTPts = 0, 0
		local lastProfStr, lastProfPts = "0.00 Val", 0

		local confYData, confTData = nil, nil
		local confYTotalStr, confTTotalStr = nil, nil
		local confYShort, confTShort = nil, nil
		local confYPts, confTPts = nil, nil
		local confProfStr, confProfPts = nil, nil

		while isTradeWindowOpen() and ScreenGui.Parent do
			if isTradeCompletedConfirmedInUI() then
				tradeCompleted = true
				break
			end

			sessionUI = getTradeWindowContainers()
			if not sessionUI then break end
			if isBalancingOffer or (lastDomChange > 0 and (os.clock() - lastDomChange) < 0.45) then
				task.wait(0.12)
				continue
			end

			local timeLeft = math.max(0, MAX_TRADE_DURATION - (os.clock() - startTime))
			local tItems, tPts, tHasPet = scanOffer(sessionUI.TheirContainer)
			local yItems, yPts = scanOffer(sessionUI.YourContainer)

			lastYData = serializeOfferItemsWithIcons(yItems)
			lastTData = serializeOfferItemsWithIcons(tItems)
			lastYTotalStr = formatValueSmart(yPts)
			lastTTotalStr = formatValueSmart(tPts)
			lastYShort = formatCompactItemsNames(yItems)
			lastTShort = formatCompactItemsNames(tItems)
			lastYPts, lastTPts = yPts, tPts
			lastProfStr, lastProfPts = formatProfitInValAndCom(yPts, tPts)

			local tSig = buildSnapshot(sessionUI.TheirContainer, nil)
			local tChanged = (tSig ~= prevTheirSnap) or swappedFlag
			if tChanged then
				swappedFlag = false
				prevTheirSnap = tSig
				forceRebalanceFlag = true
				lastBalancedForTheirSig = ""
				table.clear(RemovedFromYourOffer)
				writeLog(string.format("Партнёр изменил оффер: %s | Итого: %s", formatShortItemsList(tItems), formatValueSmart(tPts)), LINORIA.AccentColor)
			end

			if timeLeft <= 0 and (tPts <= PTS_COMMON or tPts <= yPts or tHasPet) then
				closeReason = tHasPet and "Игрок предлагал петов" or "Истекли 2 минуты (оффер не в плюс)"
				writeLog("Таймаут 2 минуты — отклоняю трейд.", Color3.fromRGB(240, 175, 120))
				if sessionUI.DeclineBtn then clickButton(sessionUI.DeclineBtn) end
				break
			end

			local curSnap = buildSnapshot(sessionUI.TheirContainer, sessionUI.YourContainer)
			if acceptedSnap ~= nil and curSnap ~= acceptedSnap then
				acceptedSnap = nil
				clickedConfirm = false
				forceRebalanceFlag = true
				lastBalancedForTheirSig = ""
				confYData, confTData, confYTotalStr, confTTotalStr = nil, nil, nil, nil
				confYShort, confTShort, confYPts, confTPts, confProfStr, confProfPts = nil, nil, nil, nil, nil, nil
				lastOfferChangeTime = os.clock()
				closeReason = "Попытка подмены вещей!"
				writeLog("АНТИ-СКАМ: Обнаружена подмена вещей после Accept! Снимаю готовность.", Color3.fromRGB(245, 95, 95))
				if isGuiVisible(sessionUI.CancelFrame) and sessionUI.CancelBtn then
					triggerGuiButtonSignals(sessionUI.CancelBtn)
					task.wait(0.3)
				elseif not isGuiVisible(sessionUI.CancelFrame) and isGuiVisible(sessionUI.ConfirmFrame) and sessionUI.DeclineBtn then
					clickButton(sessionUI.DeclineBtn)
					break
				end
			end

			if tHasPet then
				acceptedSnap = nil
				clickedConfirm = false
				closeReason = "Игрок положил пета"
				StatusLabel.Text = string.format("БЛОК: Игрок положил пета! (%dс)", math.ceil(timeLeft))
				if isGuiVisible(sessionUI.CancelFrame) and sessionUI.CancelBtn then
					writeLog("Партнёр положил пета — отменяю Accept.", Color3.fromRGB(245, 125, 125))
					triggerGuiButtonSignals(sessionUI.CancelBtn)
				end
				task.wait(0.25)
				continue
			end

			if #tItems > 0 and tPts <= PTS_COMMON then
				acceptedSnap = nil
				clickedConfirm = false
				if isGuiVisible(sessionUI.CancelFrame) and sessionUI.CancelBtn then
					triggerGuiButtonSignals(sessionUI.CancelBtn)
					task.wait(0.2)
				end
				if #yItems > 0 then
					isBalancingOffer = true
					clearAllYourOfferSlots(sessionUI.YourContainer)
					isBalancingOffer = false
				end
				StatusLabel.Text = string.format("Их (0.01 Val / 1 Com) мало! Жду ещё (%dс)...", math.ceil(timeLeft))
				task.wait(0.3)
				continue
			end

			if #tItems > 0 and tPts > PTS_COMMON then
				local invSum = yPts
				for idx, it in ipairs(getAvailableInventory(sessionUI.Inventory, sessionUI.YourContainer, true)) do
					invSum = invSum + it.TotalPts
				end
				local _, targetMax = calculateTargetRange(tPts, invSum)

				local needRebalance = (forceRebalanceFlag and lastBalancedForTheirSig ~= tSig)
					or (yPts >= tPts)
					or (yPts > targetMax)
					or (#yItems == 0 and lastBalancedForTheirSig ~= tSig)

				if needRebalance then
					forceRebalanceFlag = false
					lastBalancedForTheirSig = tSig
					acceptedSnap = nil
					clickedConfirm = false

					if isGuiVisible(sessionUI.CancelFrame) and sessionUI.CancelBtn then
						writeLog("Снимаю Accept для пересчёта оффера...", Color3.fromRGB(235, 200, 140))
						triggerGuiButtonSignals(sessionUI.CancelBtn)
						task.wait(0.25)
					end

					balanceYourOffer(tPts, timeLeft)
					sessionUI = getTradeWindowContainers()
					if not sessionUI then break end
					tItems, tPts, tHasPet = scanOffer(sessionUI.TheirContainer)
					yItems, yPts = scanOffer(sessionUI.YourContainer)
					lastYData = serializeOfferItemsWithIcons(yItems)
					lastTData = serializeOfferItemsWithIcons(tItems)
					lastYTotalStr = formatValueSmart(yPts)
					lastTTotalStr = formatValueSmart(tPts)
					lastYShort = formatCompactItemsNames(yItems)
					lastTShort = formatCompactItemsNames(tItems)
					lastYPts, lastTPts = yPts, tPts
					lastProfStr, lastProfPts = formatProfitInValAndCom(yPts, tPts)
				end

				local invSumAfter = yPts
				for idx, it in ipairs(getAvailableInventory(sessionUI.Inventory, sessionUI.YourContainer, true)) do
					invSumAfter = invSumAfter + it.TotalPts
				end
				local _, validMax = calculateTargetRange(tPts, invSumAfter)

				local isProfitable = (#yItems >= 1)
					and (yPts >= PTS_COMMON)
					and (yPts <= validMax)
					and (#tItems >= 1)
					and (tPts > PTS_COMMON)
					and (not tHasPet)
					and (tPts > yPts)

				if isProfitable then
					local cd = getRemainingOfferCooldown()
					local cancelVisible = isGuiVisible(sessionUI.CancelFrame)
					local confirmVisible = isGuiVisible(sessionUI.ConfirmFrame)

					if cd > 0 or isGuiVisible(sessionUI.AcceptCooldown) then
						StatusLabel.Text = string.format("Оффер в + (%s > %s)! КД: %.1fс", formatValueSmart(tPts), formatValueSmart(yPts), cd)
					elseif cancelVisible then
						StatusLabel.Text = string.format("Accept нажат! Жду партнёра (%s)...", lastProfStr)
						if os.clock() - lastWaitPartnerLogT >= 4.0 then
							lastWaitPartnerLogT = os.clock()
							writeLog("Accept активен (горит Cancel) — жду, пока партнёр нажмёт Accept...", LINORIA.DimFontColor)
						end
					elseif confirmVisible and sessionUI.ConfirmBtn then
						if acceptedSnap ~= nil and buildSnapshot(sessionUI.TheirContainer, sessionUI.YourContainer) ~= acceptedSnap then
							closeReason = "Подмена вещей на Confirm!"
							if sessionUI.DeclineBtn then clickButton(sessionUI.DeclineBtn) end
							break
						end
						if os.clock() - lastConfirmT >= 2.0 then
							lastConfirmT = os.clock()
							clickedConfirm = true
							closeReason = "Игрок отклонил на этапе Confirm"
							confYData = serializeOfferItemsWithIcons(yItems)
							confTData = serializeOfferItemsWithIcons(tItems)
							confYTotalStr = formatValueSmart(yPts)
							confTTotalStr = formatValueSmart(tPts)
							confYShort = formatCompactItemsNames(yItems)
							confTShort = formatCompactItemsNames(tItems)
							confYPts, confTPts = yPts, tPts
							confProfStr, confProfPts = formatProfitInValAndCom(yPts, tPts)
							StatusLabel.Text = "Confirm (2/2) — жду подтверждения партнёра..."
							writeLog("Нажимаю CONFIRM (2/2) | Ожидаемый плюс: " .. confProfStr, Color3.fromRGB(120, 245, 155))
							triggerGuiButtonSignals(sessionUI.ConfirmBtn)
						end
					elseif sessionUI.AcceptBtn then
						if os.clock() - lastAcceptT >= 2.0 then
							lastAcceptT = os.clock()
							acceptedSnap = buildSnapshot(sessionUI.TheirContainer, sessionUI.YourContainer)
							StatusLabel.Text = "Accept (1/2)..."
							writeLog(string.format("Нажимаю ACCEPT (1/2) | Мой: %s -> Их: %s (%s)", formatValueSmart(yPts), formatValueSmart(tPts), lastProfStr), Color3.fromRGB(120, 245, 155))
							triggerGuiButtonSignals(sessionUI.AcceptBtn)
						end
					end
				else
					acceptedSnap = nil
					clickedConfirm = false
					if isGuiVisible(sessionUI.CancelFrame) and sessionUI.CancelBtn then
						triggerGuiButtonSignals(sessionUI.CancelBtn)
					end
					StatusLabel.Text = string.format("Жду больше: Их %s vs Наш %s (%dс)", formatValueSmart(tPts), formatValueSmart(yPts), math.ceil(timeLeft))
				end
			else
				acceptedSnap = nil
				clickedConfirm = false
				StatusLabel.Text = string.format("Жду вещей в окне обмена (%dс)", math.ceil(timeLeft))
			end
			task.wait(0.3)
		end

		for idx, c in ipairs(conns) do c:Disconnect() end

		if not tradeCompleted and isTradeCompletedConfirmedInUI() then tradeCompleted = true end
		if not tradeCompleted and clickedConfirm then
			task.wait(0.25)
			if isTradeCompletedConfirmedInUI() then tradeCompleted = true end
		end

		local finalProf = confProfStr or lastProfStr
		local finalProfNum = confProfPts or lastProfPts
		recordFinishedTrade({
			Partner = partnerName,
			PartnerUserId = partnerUid,
			Success = tradeCompleted,
			Reason = tradeCompleted and "Сделка завершена" or closeReason,
			YourItemsData = confYData or lastYData,
			TheirItemsData = confTData or lastTData,
			YourTotalStr = confYTotalStr or lastYTotalStr,
			TheirTotalStr = confTTotalStr or lastTTotalStr,
			YourShort = confYShort or lastYShort,
			TheirShort = confTShort or lastTShort,
			YourPts = confYPts or lastYPts,
			TheirPts = confTPts or lastTPts,
			ProfitValStr = finalProf,
			ProfitPts = tradeCompleted and finalProfNum or 0,
			TimeStr = os.date("%H:%M")
		})

		if tradeCompleted then
			StatusLabel.Text = string.format("Трейд с %s ЗАВЕРШЁН (%s)!", partnerName, finalProf)
			writeLog(string.format("[ЗАВЕРШЕНО] %s | Плюс: %s", partnerName, finalProf), Color3.fromRGB(120, 245, 155))
		else
			StatusLabel.Text = string.format("Трейд с %s отклонён (%s).", partnerName, closeReason)
			writeLog(string.format("[ОТКЛОНЕНО] %s (%s)", partnerName, closeReason), Color3.fromRGB(245, 130, 130))
		end

		isManagingTrade = false
	end)
end

local function stopAutoTrade(reasonText)
	isRunning = false
	isActivelySending = false
	if AutoTradeCheckbox then AutoTradeCheckbox.SetState(false) end
	if reasonText then
		StatusLabel.Text = reasonText
		writeLog(reasonText, LINORIA.DimFontColor)
	end
end

local function waitWhileTradeActive()
	if isTradeWindowOpen() or isManagingTrade then
		if not isManagingTrade then handleActiveTradeSession() end
		while isRunning and (isTradeWindowOpen() or isManagingTrade) do task.wait(0.35) end
		if isRunning then task.wait(0.8) end
	end
	return isRunning
end

local function getGameUI()
	local mainGui = PlayerGui:FindFirstChild("MainGUI")
	local gameFrame = mainGui and mainGui:FindFirstChild("Game")
	local lb = gameFrame and gameFrame:FindFirstChild("Leaderboard")
	if not lb then return nil end
	local cont = lb:FindFirstChild("Container")
	local insp = lb:FindFirstChild("Inspect")
	local inspCont = insp and insp:FindFirstChild("Container")
	local tradeReq = lb:FindFirstChild("TradeRequest", true) or (gameFrame and gameFrame:FindFirstChild("TradeRequest", true))
	return {
		Container = cont,
		Inspect = insp,
		TradeBtn = inspCont and inspCont:FindFirstChild("Trade"),
		TradeReq = tradeReq,
		SendingReq = tradeReq and tradeReq:FindFirstChild("SendingRequest", true),
		ReceivingReq = tradeReq and tradeReq:FindFirstChild("ReceivingRequest", true)
	}
end

local function isIncomingReq(ui)
	return ui ~= nil and isGuiVisible(ui.TradeReq) and isGuiVisible(ui.ReceivingReq) and not isGuiVisible(ui.SendingReq)
end

local function hasActiveSendingText(sendingReq)
	if not sendingReq then return false end
	for idx, desc in ipairs(sendingReq:GetDescendants()) do
		if desc:IsA("TextLabel") then
			local txt = ((desc.ContentText ~= "" and desc.ContentText) or desc.Text or ""):match("^%s*(.-)%s*$")
			local low = txt:lower()
			if low:find("sending") and (lastTradePartnerName == "" or low:find(lastTradePartnerName:lower(), 1, true)) then
				return true
			end
		end
	end
	return false
end

local function isSendingReq(ui)
	if not ui or not ui.SendingReq then return false end
	if isGuiVisible(ui.TradeReq) and isGuiVisible(ui.SendingReq) then return true end
	if isGuiVisible(ui.TradeReq) and not isIncomingReq(ui) and hasActiveSendingText(ui.SendingReq) then return true end
	return false
end

local function revealIfInvisiblePendingRequest(ui)
	local targetUI = ui or getGameUI()
	if not targetUI or not targetUI.SendingReq or isIncomingReq(targetUI) then return false end
	if not isActivelySending and not isGuiVisible(targetUI.TradeReq) then return false end
	local hiddenReq = (not isGuiVisible(targetUI.SendingReq) or not isGuiVisible(targetUI.TradeReq))
	if hiddenReq and hasActiveSendingText(targetUI.SendingReq) then
		if targetUI.TradeReq and targetUI.TradeReq:IsA("GuiObject") then targetUI.TradeReq.Visible = true end
		if targetUI.SendingReq:IsA("GuiObject") then targetUI.SendingReq.Visible = true end
		return true
	end
	return false
end

local function revealAndCancelTradeRequest(ui, reasonMsg)
	local targetUI = ui or getGameUI()
	if not targetUI then return end

	if targetUI.TradeReq and targetUI.TradeReq:IsA("GuiObject") then
		targetUI.TradeReq.Visible = true
	end
	if targetUI.SendingReq and targetUI.SendingReq:IsA("GuiObject") and not isIncomingReq(targetUI) then
		targetUI.SendingReq.Visible = true
	end

	if reasonMsg then
		writeLog(reasonMsg, Color3.fromRGB(240, 185, 130))
	end
	task.wait(0.25)

	if targetUI.SendingReq then
		local can = targetUI.SendingReq:FindFirstChild("Cancel", true)
			or targetUI.SendingReq:FindFirstChild("Close", true)
			or targetUI.SendingReq:FindFirstChild("Decline", true)
		if can then
			clickButton(can)
		else
			for idx, desc in ipairs(targetUI.SendingReq:GetDescendants()) do
				if desc:IsA("GuiButton") then
					clickButton(desc)
					break
				end
			end
		end
		local waitClose = 0
		while waitClose < 1.2 do
			task.wait(0.15)
			waitClose = waitClose + 0.15
			local checkUI = getGameUI()
			if not checkUI or not isSendingReq(checkUI) then break end
		end
		if targetUI.SendingReq:IsA("GuiObject") then
			targetUI.SendingReq.Visible = false
		end
		if targetUI.TradeReq and targetUI.TradeReq:IsA("GuiObject") and not isIncomingReq(targetUI) then
			targetUI.TradeReq.Visible = false
		end
	end
end

local function forceCancelPendingRequest(ui)
	revealAndCancelTradeRequest(ui, nil)
end

local function waitUntilAlive()
	if not isCharacterAlive() then
		StatusLabel.Text = "Статус: Жду возрождения..."
		while isRunning and not isCharacterAlive() do task.wait(0.3) end
		if isRunning then
			StatusLabel.Text = "Статус: Персонаж появился, готовлюсь..."
			task.wait(1.5)
		end
	end
	return isRunning
end

local function resetCharacterAndWait()
	if isResetting then return end
	isResetting = true
	isActivelySending = false
	local oldChar = LocalPlayer.Character
	if oldChar then
		local hum = oldChar:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum.Health = 0
		end
		local tOut = 0
		while isRunning and LocalPlayer.Character == oldChar and tOut < 6.0 do
			task.wait(0.2)
			tOut = tOut + 0.2
		end
	end
	StatusLabel.Text = "Статус: Жду появления нового персонажа..."
	while isRunning and not isCharacterAlive() do
		task.wait(0.25)
	end
	if isRunning then
		StatusLabel.Text = "Статус: Появился! Задержка перед трейдом..."
		task.wait(1.8)
	end
	isResetting = false
end

local function getSortedTargets(container)
	local list = {}
	for idx, frame in ipairs(container:GetChildren()) do
		if frame:IsA("Frame") and frame:FindFirstChild("IsPlayerFrame") and frame.Name ~= LocalPlayer.Name then
			local lvlIcon = frame:FindFirstChild("Level")
			local lvlObj = lvlIcon and lvlIcon:FindFirstChild("Level")
			local prestObj = lvlIcon and lvlIcon:FindFirstChild("Prestige")
			local pLbl = frame:FindFirstChild("PlayerLabel")
			if lvlObj and lvlObj:IsA("TextLabel") and prestObj and prestObj:IsA("TextLabel") and frame:FindFirstChild("ActionButton") then
				local nick = (pLbl and pLbl:IsA("TextLabel") and pLbl.Text ~= "") and pLbl.Text or frame.Name
				local lvl = tonumber(lvlObj.Text) or 0
				local prest = (prestObj.Visible and prestObj.Text:gsub("%s+", "") ~= "") and parsePrestige(prestObj.Text) or 0
				if prest > 0 or lvl >= 10 then
					table.insert(list, { FrameName = frame.Name, Nick = nick, Level = lvl, PrestigeNum = prest })
				end
			end
		end
	end
	table.sort(list, function(a, b)
		if a.PrestigeNum ~= b.PrestigeNum then return a.PrestigeNum > b.PrestigeNum end
		return a.Level > b.Level
	end)
	return list
end

task.spawn(function()
	local stuckSec = 0
	while ScreenGui.Parent do
		pcall(function()
			local loopUI = getGameUI()
			if not loopUI then return end

			if not isRunning or (not isActivelySending and not isResetting) then
				if isSendingReq(loopUI) then
					writeLog("Отменяю зависший запрос...", Color3.fromRGB(240, 185, 130))
					forceCancelPendingRequest(loopUI)
					stuckSec = 0
					return
				end
			end

			if isRunning and not isResetting then
				if isTradeWindowOpen() then
					stuckSec = 0
					if not isManagingTrade then handleActiveTradeSession() end
				elseif not isManagingTrade and isCharacterAlive() then
					if isIncomingReq(loopUI) and loopUI.ReceivingReq then
						stuckSec = 0
						local acc = loopUI.ReceivingReq:FindFirstChild("Accept")
						if acc then
							local sObj = loopUI.ReceivingReq:FindFirstChild("Username")
							lastTradePartnerName = (sObj and sObj:IsA("TextLabel") and sObj.Text ~= "") and sObj.Text or "Игрок"
							writeLog("Входящий трейд от: " .. lastTradePartnerName .. " — принимаю!", LINORIA.AccentColor)
							clickButton(acc)
							task.wait(0.6)
							if isTradeWindowOpen() and not isManagingTrade then handleActiveTradeSession() end
						end
					elseif isSendingReq(loopUI) or (isActivelySending and revealIfInvisiblePendingRequest(loopUI)) then
						stuckSec = stuckSec + 0.25
						if stuckSec >= STUCK_TIMEOUT then
							writeLog("Запрос завис — отменяю и сбрасываю...", Color3.fromRGB(240, 185, 130))
							forceCancelPendingRequest(loopUI)
							stuckSec = 0
							task.spawn(resetCharacterAndWait)
						end
					else
						stuckSec = 0
					end
				end
			else
				stuckSec = 0
			end
		end)
		task.wait(0.25)
	end
end)

local function runAutoTrade()
	if not isDatabaseLoaded then
		loadValuesFromGitHub(function(msg) StatusLabel.Text = "Статус: " .. msg end)
	end

	local serverStartTime = os.clock()
	local roundNum = 0
	while isRunning and ScreenGui.Parent do
		if ENABLE_AUTO_HOP and (os.clock() - serverStartTime) >= SERVER_HOP_INTERVAL then
			if not isTradeWindowOpen() and not isManagingTrade then
				hopToAnotherServer()
				serverStartTime = os.clock()
			end
		end

		if not waitUntilAlive() or not waitWhileTradeActive() then break end
		while isResetting and isRunning do task.wait(0.2) end

		local startUI = getGameUI()
		if not startUI or not startUI.Container or not startUI.TradeBtn then
			StatusLabel.Text = "Статус: Жду загрузки Leaderboard..."
			task.wait(1.5)
			continue
		end

		local targets = getSortedTargets(startUI.Container)
		if #targets == 0 then
			StatusLabel.Text = "Статус: Жду подходящих игроков на сервере..."
			task.wait(2.5)
			continue
		end

		roundNum = roundNum + 1
		writeLog(string.format("--- Круг #%d (Игроков в очереди: %d) ---", roundNum, #targets), LINORIA.AccentColor)

		for targetIdx, target in ipairs(targets) do
			if not isRunning or not waitWhileTradeActive() or not waitUntilAlive() then break end
			while isResetting and isRunning do task.wait(0.2) end

			if ENABLE_AUTO_HOP and (os.clock() - serverStartTime) >= SERVER_HOP_INTERVAL then
				if not isTradeWindowOpen() and not isManagingTrade then
					hopToAnotherServer()
					serverStartTime = os.clock()
					break
				end
			end

			local curUI = getGameUI()
			if curUI and isSendingReq(curUI) then
				writeLog("Отменяю предыдущий зависший запрос...", Color3.fromRGB(240, 185, 130))
				forceCancelPendingRequest(curUI)
				task.wait(0.3)
				curUI = getGameUI()
			end

			local pFrame = curUI and curUI.Container and curUI.Container:FindFirstChild(target.FrameName)
			local actBtn = pFrame and pFrame:FindFirstChild("ActionButton")
			if not actBtn then continue end

			lastTradePartnerName = target.Nick
			StatusLabel.Text = string.format("[Круг %d | %d/%d] Игрок: %s", roundNum, targetIdx, #targets, target.Nick)
			writeLog(string.format("[Круг %d | %d/%d] Отправляю запрос: %s (Lvl %d)", roundNum, targetIdx, #targets, target.Nick, target.Level), LINORIA.FontColor)
			clickButton(actBtn)
			task.wait(0.45)

			if not isRunning then break end
			if isTradeWindowOpen() or isManagingTrade then
				if not waitWhileTradeActive() then break end
				continue
			end

			curUI = getGameUI()
			if curUI and curUI.Inspect and not isGuiVisible(curUI.Inspect) then
				clickButton(actBtn)
				task.wait(0.4)
				curUI = getGameUI()
			end

			isActivelySending = true
			if curUI and curUI.TradeBtn then clickButton(curUI.TradeBtn) end

			local reqElapsed, accepted = 0, false
			local sawVisibleSending = false
			while reqElapsed < WAIT_TIME and isRunning do
				task.wait(0.3)
				reqElapsed = reqElapsed + 0.3

				if isTradeWindowOpen() then
					accepted = true
					break
				end

				if not isCharacterAlive() then break end

				curUI = getGameUI()
				if curUI and (isSendingReq(curUI) or revealIfInvisiblePendingRequest(curUI)) then
					sawVisibleSending = true
				elseif sawVisibleSending and curUI and not isSendingReq(curUI) then
					task.wait(0.3)
					accepted = isTradeWindowOpen()
					break
				elseif not sawVisibleSending and reqElapsed >= TRADE_DISABLED_CHECK_TIME then
					revealAndCancelTradeRequest(curUI, "У " .. target.Nick .. " трейды выключены — показываю окно запроса и отменяю.")
					break
				end
			end

			isActivelySending = false

			if accepted or isTradeWindowOpen() or isManagingTrade then
				if not waitWhileTradeActive() then break end
				if isRunning then task.wait(REQUEST_DELAY) end
				continue
			end

			curUI = getGameUI()
			if curUI and isSendingReq(curUI) then
				writeLog("Отменяю неотвеченный запрос для " .. target.Nick .. "...", Color3.fromRGB(240, 185, 130))
				forceCancelPendingRequest(curUI)
				task.wait(0.3)
			end

			if isRunning and sawVisibleSending then
				writeLog("Игрок " .. target.Nick .. " не принял за " .. WAIT_TIME .. "с — иду дальше.", Color3.fromRGB(240, 185, 130))
				resetCharacterAndWait()
				if isRunning then task.wait(REQUEST_DELAY) end
			end
		end

		if isRunning then
			if ENABLE_AUTO_HOP and (os.clock() - serverStartTime) >= SERVER_HOP_INTERVAL then
				if not isTradeWindowOpen() and not isManagingTrade then
					hopToAnotherServer()
					serverStartTime = os.clock()
					continue
				end
			end
			StatusLabel.Text = string.format("Круг #%d завершён — делаю ресет от бага запросов...", roundNum)
			writeLog(string.format("Круг #%d завершён — сбрасываю персонажа и жду возрождения.", roundNum), LINORIA.DimFontColor)
			local endUI = getGameUI()
			if endUI and isSendingReq(endUI) then
				forceCancelPendingRequest(endUI)
			end
			resetCharacterAndWait()
			if isRunning then
				task.wait(ROUND_COOLDOWN)
			end
		end
	end

	isActivelySending = false
end

AutoTradeCheckbox = createCheckbox(TopControlGroup, 5, "Запустить Auto-Trade", false, function(enabled)
	if enabled then
		if not isRunning then
			isRunning = true
			writeLog("=== АВТО-ТРЕЙД ЗАПУЩЕН (БЕСКОНЕЧНЫЙ ЦИКЛ) ===", Color3.fromRGB(120, 245, 155))
			task.spawn(runAutoTrade)
		end
	elseif isRunning then
		stopAutoTrade("Статус: Остановлено пользователем")
	end
end)

CloseBtn.MouseButton1Click:Connect(function()
	isRunning = false
	isActivelySending = false
	Content.Visible = false
	TopDivider.Visible = false
	local tw = TweenService:Create(MainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = UDim2.new(0, FULL_WIDTH, 0, 0),
	})
	tw:Play()
	tw.Completed:Connect(function() ScreenGui:Destroy() end)
end)

-- === [ANTI-AFK] ===
-- Каждые ANTI_AFK_INTERVAL секунд (по умолчанию 10 мин) слегка "шевелит" персонажа,
-- чтобы Roblox не кикнул за неактивность. Управляется чекбоксом в настройках.
task.spawn(function()
	while ScreenGui.Parent do
		task.wait(ANTI_AFK_INTERVAL)
		if not isRunning or not ENABLE_ANTI_AFK then continue end
		pcall(function()
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				-- Прыжок
				hum.Jump = true
				task.wait(0.15)
				-- Лёгкое движение в случайную сторону
				local dir = Vector3.new(math.random(-1, 1), 0, math.random(-1, 1))
				if dir.Magnitude < 0.1 then dir = Vector3.new(1, 0, 0) end
				hum:Move(dir.Unit, true)
				task.wait(0.25)
				hum:Move(Vector3.zero, true)
			end
		end)
	end
end)
