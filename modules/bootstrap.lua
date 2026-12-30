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
