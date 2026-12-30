local function makeUI(ctx)
	local Services = ctx.Services
	local Config = ctx
	local Database = ctx.Database
	local Scanner = ctx.Scanner
	local Session = ctx.Session
	local TweenService = Services.TweenService
	local UserInputService = Services.UserInputService
	local VirtualInputManager = Services.VirtualInputManager
	local GuiService = Services.GuiService
	local PlayerGui = Services.PlayerGui
	local LINORIA = Config.LINORIA

	local UI = {}

	UI.ScreenGui = Instance.new("ScreenGui")
	UI.ScreenGui.Name = "AutoTradeScannerMenu"
	UI.ScreenGui.ResetOnSpawn = false
	UI.ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	UI.ScreenGui.DisplayOrder = 9999
	UI.ScreenGui.IgnoreGuiInset = false
	UI.ScreenGui.Parent = PlayerGui

	local FULL_WIDTH, FULL_HEIGHT, MIN_HEIGHT = 440, 505, 32
	UI.FULL_WIDTH, UI.FULL_HEIGHT, UI.MIN_HEIGHT = FULL_WIDTH, FULL_HEIGHT, MIN_HEIGHT

	UI.MainFrame = Instance.new("Frame")
	UI.MainFrame.Size = UDim2.new(0, FULL_WIDTH, 0, 0)
	UI.MainFrame.Position = UDim2.new(0.02, 0, 0.5, -252)
	UI.MainFrame.BackgroundColor3 = LINORIA.BackgroundColor
	UI.MainFrame.BorderSizePixel = 1
	UI.MainFrame.BorderColor3 = LINORIA.Black
	UI.MainFrame.Active = true
	UI.MainFrame.ClipsDescendants = true
	UI.MainFrame.Parent = UI.ScreenGui

	local InnerOutline = Instance.new("Frame")
	InnerOutline.Size = UDim2.new(1, -2, 1, -2)
	InnerOutline.Position = UDim2.new(0, 1, 0, 1)
	InnerOutline.BackgroundTransparency = 1
	InnerOutline.BorderSizePixel = 1
	InnerOutline.BorderColor3 = LINORIA.OutlineColor
	InnerOutline.ZIndex = 2
	InnerOutline.Parent = UI.MainFrame

	local TopAccentLine = Instance.new("Frame")
	TopAccentLine.Size = UDim2.new(1, 0, 0, 2)
	TopAccentLine.Position = UDim2.new(0, 0, 0, 0)
	TopAccentLine.BackgroundColor3 = LINORIA.AccentColor
	TopAccentLine.BorderSizePixel = 0
	TopAccentLine.ZIndex = 10
	TopAccentLine.Parent = UI.MainFrame
	Config.onThemeChanged(function(c) TopAccentLine.BackgroundColor3 = c end)

	TweenService:Create(UI.MainFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, FULL_WIDTH, 0, FULL_HEIGHT),
	}):Play()

	local TopBar = Instance.new("Frame")
	TopBar.Size = UDim2.new(1, 0, 0, MIN_HEIGHT)
	TopBar.Position = UDim2.new(0, 0, 0, 2)
	TopBar.BackgroundColor3 = LINORIA.MainColor
	TopBar.BorderSizePixel = 0
	TopBar.ZIndex = 3
	TopBar.Parent = UI.MainFrame

	UI.TopDivider = Instance.new("Frame")
	UI.TopDivider.Size = UDim2.new(1, 0, 0, 1)
	UI.TopDivider.Position = UDim2.new(0, 0, 1, -1)
	UI.TopDivider.BackgroundColor3 = LINORIA.OutlineColor
	UI.TopDivider.BorderSizePixel = 0
	UI.TopDivider.ZIndex = 4
	UI.TopDivider.Parent = TopBar

	do
		local dragging, dragStart, startPos = false, Vector2.zero, UDim2.new()
		TopBar.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = Vector2.new(inp.Position.X, inp.Position.Y)
				startPos = UI.MainFrame.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(inp)
			if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
				local d = Vector2.new(inp.Position.X, inp.Position.Y) - dragStart
				UI.MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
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

	UI.CloseBtn = Instance.new("TextButton")
	UI.CloseBtn.Size = UDim2.new(0, 26, 0, 22)
	UI.CloseBtn.Position = UDim2.new(1, -29, 0.5, -11)
	UI.CloseBtn.BackgroundColor3 = LINORIA.BackgroundColor
	UI.CloseBtn.BorderSizePixel = 1
	UI.CloseBtn.BorderColor3 = LINORIA.OutlineColor
	UI.CloseBtn.Text = "X"
	UI.CloseBtn.TextColor3 = Color3.fromRGB(235, 95, 95)
	UI.CloseBtn.Font = LINORIA.Font
	UI.CloseBtn.TextSize = 13
	UI.CloseBtn.ZIndex = 4
	UI.CloseBtn.Parent = TopBar

	UI.Content = Instance.new("Frame")
	UI.Content.Size = UDim2.new(1, 0, 1, -(MIN_HEIGHT + 2))
	UI.Content.Position = UDim2.new(0, 0, 0, MIN_HEIGHT + 2)
	UI.Content.BackgroundTransparency = 1
	UI.Content.ZIndex = 3
	UI.Content.Parent = UI.MainFrame

	UI.TopControlGroup = Instance.new("Frame")
	UI.TopControlGroup.Size = UDim2.new(1, -20, 0, 48)
	UI.TopControlGroup.Position = UDim2.new(0, 10, 0, 8)
	UI.TopControlGroup.BackgroundColor3 = LINORIA.SectionColor
	UI.TopControlGroup.BorderSizePixel = 1
	UI.TopControlGroup.BorderColor3 = LINORIA.OutlineColor
	UI.TopControlGroup.ZIndex = 3
	UI.TopControlGroup.Parent = UI.Content

	local TopControlAccent = Instance.new("Frame")
	TopControlAccent.Size = UDim2.new(1, 0, 0, 2)
	TopControlAccent.BackgroundColor3 = LINORIA.AccentColor
	TopControlAccent.BorderSizePixel = 0
	TopControlAccent.ZIndex = 4
	TopControlAccent.Parent = UI.TopControlGroup
	Config.onThemeChanged(function(c) TopControlAccent.BackgroundColor3 = c end)

	UI.StatusLabel = Instance.new("TextLabel")
	UI.StatusLabel.Size = UDim2.new(1, -20, 0, 16)
	UI.StatusLabel.Position = UDim2.new(0, 10, 0, 27)
	UI.StatusLabel.BackgroundTransparency = 1
	UI.StatusLabel.Text = "Статус: Инициализация..."
	UI.StatusLabel.TextColor3 = LINORIA.DimFontColor
	UI.StatusLabel.TextStrokeTransparency = 0.6
	UI.StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
	UI.StatusLabel.Font = LINORIA.Font
	UI.StatusLabel.TextSize = 12
	UI.StatusLabel.ZIndex = 4
	UI.StatusLabel.Parent = UI.TopControlGroup

	local TabBar = Instance.new("Frame")
	TabBar.Size = UDim2.new(1, -20, 0, 26)
	TabBar.Position = UDim2.new(0, 10, 0, 62)
	TabBar.BackgroundColor3 = LINORIA.MainColor
	TabBar.BorderSizePixel = 1
	TabBar.BorderColor3 = LINORIA.OutlineColor
	TabBar.ZIndex = 5
	TabBar.Parent = UI.Content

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
		Config.onThemeChanged(function(c) topBarAccent.BackgroundColor3 = c end)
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
		p.Parent = UI.Content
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

	UI.Scroll = Instance.new("ScrollingFrame")
	UI.Scroll.Size = UDim2.new(1, -12, 1, -34)
	UI.Scroll.Position = UDim2.new(0, 6, 0, 30)
	UI.Scroll.BackgroundColor3 = LINORIA.BackgroundColor
	UI.Scroll.BorderSizePixel = 1
	UI.Scroll.BorderColor3 = LINORIA.OutlineColor
	UI.Scroll.ScrollBarThickness = 4
	UI.Scroll.ScrollBarImageColor3 = LINORIA.AccentColor
	UI.Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	UI.Scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	UI.Scroll.ZIndex = 3
	UI.Scroll.Parent = TradesPage
	Config.onThemeChanged(function(c) UI.Scroll.ScrollBarImageColor3 = c end)

	local ListLayout = Instance.new("UIListLayout")
	ListLayout.Padding = UDim.new(0, 4)
	ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ListLayout.Parent = UI.Scroll

	local DetailOverlay = Instance.new("Frame")
	DetailOverlay.Size = UDim2.new(1, 0, 1, 0)
	DetailOverlay.BackgroundColor3 = LINORIA.BackgroundColor
	DetailOverlay.BorderSizePixel = 1
	DetailOverlay.BorderColor3 = LINORIA.AccentColor
	DetailOverlay.Visible = false
	DetailOverlay.ZIndex = 30
	DetailOverlay.Parent = TradesPage
	Config.onThemeChanged(function(c) DetailOverlay.BorderColor3 = c end)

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
		Config.onThemeChanged(function(c) itemsScroll.ScrollBarImageColor3 = c end)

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

	function UI.openTradeDetailModal(rec)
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
	Config.onThemeChanged(function(c) LogScroll.ScrollBarImageColor3 = c end)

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
	function UI.writeLog(msg, color)
		if not Config.ENABLE_CONSOLE_LOGS then return end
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
		UI.writeLog("Логи очищены.", LINORIA.DimFontColor)
	end)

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
	Config.onThemeChanged(function(c) SettingsAccent.BackgroundColor3 = c end)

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

	function UI.createCheckbox(parent, posY, labelText, defaultState, onToggle)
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
		Config.onThemeChanged(applyVisual)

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

	function UI.clearTradeList()
		for idx, child in ipairs(UI.Scroll:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextLabel") or child:IsA("TextButton") then
				child:Destroy()
			end
		end
	end

	function UI.createTradeHistoryCard(rec, orderIdx)
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -6, 0, 56)
		card.BackgroundColor3 = LINORIA.MainColor
		card.BorderSizePixel = 1
		card.BorderColor3 = LINORIA.OutlineColor
		card.LayoutOrder = orderIdx
		card.ZIndex = 4
		card.Parent = UI.Scroll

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

		task.spawn(function()
			local targetUid = rec.PartnerUserId or Session.resolvePartnerUserId(rec.Partner)
			if not targetUid or not avatarImg or not avatarImg.Parent then return end
			local ok, content = pcall(function()
				return Services.Players:GetUserThumbnailAsync(targetUid, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if ok and type(content) == "string" and content ~= "" and avatarImg and avatarImg.Parent then
				avatarImg.Image = content
			end
		end)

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
		openBtn.MouseButton1Click:Connect(function() UI.openTradeDetailModal(rec) end)
	end

	function UI.renderTradeHistoryList()
		UI.clearTradeList()
		if not Config.ENABLE_TRADE_LOGS then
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
			notice.Parent = UI.Scroll
			return
		end

		local totalProfitPts, successCount = 0, 0
		for idx, rec in ipairs(Config.TradeHistory) do
			if rec.Success then
				successCount = successCount + 1
				totalProfitPts = totalProfitPts + (rec.ProfitPts or 0)
			end
		end

		TradesSummaryLabel.Text = string.format("Всего: %d (OK: %d) | Плюс: +%.2f Val", #Config.TradeHistory, successCount, totalProfitPts / Config.VAL_UNIT)

		if #Config.TradeHistory == 0 then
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
			emptyLbl.Parent = UI.Scroll
			return
		end

		local order = 0
		for revIdx = #Config.TradeHistory, 1, -1 do
			order = order + 1
			UI.createTradeHistoryCard(Config.TradeHistory[revIdx], order)
		end
	end

	UI.createCheckbox(SettingsGroup, 32, "Включить Console Logs", true, function(val)
		Config.ENABLE_CONSOLE_LOGS = val
		LogScroll.Visible = val
		ClearLogBtn.Visible = val
		LogsDisabledNotice.Visible = not val
	end)

	UI.createCheckbox(SettingsGroup, 58, "Включить Трейд-логи (история сделок)", true, function(val)
		Config.ENABLE_TRADE_LOGS = val
		UI.renderTradeHistoryList()
	end)

	UI.createCheckbox(SettingsGroup, 84, "Показывать витрину (до 4 лучших)", true, function(val)
		Config.ENABLE_SHOWCASE = val
	end)

	UI.createCheckbox(SettingsGroup, 110, "Авто-перезаход на другой сервер (10 мин)", true, function(val)
		Config.ENABLE_AUTO_HOP = val
	end)

	local ThemeLabel = Instance.new("TextLabel")
	ThemeLabel.Size = UDim2.new(1, -20, 0, 18)
	ThemeLabel.Position = UDim2.new(0, 10, 0, 140)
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
	ThemeHolder.Position = UDim2.new(0, 10, 0, 160)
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
			Config.setLinoriaAccent(preset.Main, preset.Dark)
			for j, b in ipairs(swatchOuters) do
				b.BorderColor3 = (j == idx) and LINORIA.FontColor or LINORIA.OutlineColor
			end
			UI.renderTradeHistoryList()
			UI.writeLog("Цвет темы изменён: " .. preset.Name, preset.Main)
		end)
	end

	local ModeLabel = Instance.new("TextLabel")
	ModeLabel.Size = UDim2.new(1, -20, 0, 18)
	ModeLabel.Position = UDim2.new(0, 10, 0, 194)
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
	DropdownMain.Position = UDim2.new(0, 10, 0, 214)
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
	Config.onThemeChanged(function(c) DropArrow.TextColor3 = c end)

	local DropdownList = Instance.new("Frame")
	DropdownList.Size = UDim2.new(1, 0, 0, 72)
	DropdownList.Position = UDim2.new(0, 0, 1, 1)
	DropdownList.BackgroundColor3 = LINORIA.MainColor
	DropdownList.BorderSizePixel = 1
	DropdownList.BorderColor3 = LINORIA.AccentColor
	DropdownList.Visible = false
	DropdownList.ZIndex = 20
	DropdownList.Parent = DropdownMain
	Config.onThemeChanged(function(c) DropdownList.BorderColor3 = c end)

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
			Config.MIN_FAIR_RATIO = mode.Min
			Config.MAX_PROFIT_RATIO = mode.Max
			Config.forceRebalanceFlag = true
			DropSelectedLabel.Text = mode.Name
			DropdownList.Visible = false
			DropArrow.Text = "v"
			UI.writeLog("Режим профита изменён: " .. mode.Name, LINORIA.AccentColor)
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
			UI.TopDivider.Visible = false
			local tw = TweenService:Create(UI.MainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.new(0, FULL_WIDTH, 0, MIN_HEIGHT + 2)
			})
			tw:Play()
			tw.Completed:Connect(function()
				if isMinimized then UI.Content.Visible = false end
				isAnimatingWindow = false
			end)
		else
			UI.Content.Visible = true
			UI.TopDivider.Visible = true
			local tw = TweenService:Create(UI.MainFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.new(0, FULL_WIDTH, 0, FULL_HEIGHT)
			})
			tw:Play()
			tw.Completed:Connect(function()
				isAnimatingWindow = false
			end)
		end
	end)

	ClearTradesBtn.MouseButton1Click:Connect(function()
		table.clear(Config.TradeHistory)
		DetailOverlay.Visible = false
		UI.renderTradeHistoryList()
		UI.writeLog("История трейдов очищена.", LINORIA.DimFontColor)
	end)

	function UI.fireSignalConnections(signal)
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

	function UI.triggerGuiButtonSignals(btn)
		if not btn or not btn:IsA("GuiButton") then return false end
		local a = UI.fireSignalConnections(btn.MouseButton1Down)
		local b = UI.fireSignalConnections(btn.MouseButton1Up)
		local c = UI.fireSignalConnections(btn.MouseButton1Click)
		local d = UI.fireSignalConnections(btn.Activated)
		local e = UI.fireSignalConnections(btn.TouchTap)
		return a or b or c or d or e
	end

	function UI.triggerAllSlotButtons(slotObj, primaryBtn)
		if primaryBtn and primaryBtn:IsA("GuiButton") then UI.triggerGuiButtonSignals(primaryBtn) end
		if slotObj then
			for idx, desc in ipairs(slotObj:GetDescendants()) do
				if desc:IsA("GuiButton") and desc ~= primaryBtn then UI.triggerGuiButtonSignals(desc) end
			end
		end
	end

	function UI.ensureButtonVisibleInScroll(btn)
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

	function UI.sendPhysicalTapAndClick(btn)
		UI.ensureButtonVisibleInScroll(btn)
		local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			local x = pos.X + size.X / 2
			local y = pos.Y + size.Y / 2 + GuiService:GetGuiInset().Y
			local mPos, mSize = UI.MainFrame.AbsolutePosition, UI.MainFrame.AbsoluteSize
			local isUnderMenu = (x >= mPos.X and x <= mPos.X + mSize.X and pos.Y >= mPos.Y and pos.Y <= mPos.Y + mSize.Y)
			local oldActive = UI.MainFrame.Active
			if isUnderMenu then UI.MainFrame.Active = false end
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
			if isUnderMenu then UI.MainFrame.Active = oldActive end
		end
	end

	function UI.clickButton(btn)
		if not btn or not btn:IsA("GuiObject") then return false end
		if btn:IsA("GuiButton") then
			UI.triggerGuiButtonSignals(btn)
		else
			for idx, desc in ipairs(btn:GetDescendants()) do
				if desc:IsA("GuiButton") then UI.triggerGuiButtonSignals(desc) end
			end
		end
		UI.sendPhysicalTapAndClick(btn)
		return true
	end

	local RomanMap = { I = 1, II = 2, III = 3, IV = 4, V = 5, VI = 6, VII = 7, VIII = 8, IX = 9, X = 10 }
	function UI.parsePrestige(str)
		if not str or str == "" or str == "0" then return 0 end
		local clean = str:gsub("%s+", ""):upper()
		return RomanMap[clean] or tonumber(clean) or 1
	end

	return UI
end

return makeUI
