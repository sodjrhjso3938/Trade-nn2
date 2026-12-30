function resolvePartnerUserId(partnerNick)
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

function loadAvatarHeadshotAsync(imgLabel, userId, partnerNick)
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

function createTradeHistoryCard(rec, orderIdx)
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

function fireSignalConnections(signal)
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

function triggerGuiButtonSignals(btn)
	if not btn or not btn:IsA("GuiButton") then return false end
	local a = fireSignalConnections(btn.MouseButton1Down)
	local b = fireSignalConnections(btn.MouseButton1Up)
	local c = fireSignalConnections(btn.MouseButton1Click)
	local d = fireSignalConnections(btn.Activated)
	local e = fireSignalConnections(btn.TouchTap)
	return a or b or c or d or e
end

function ensureButtonVisibleInScroll(btn)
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

function sendPhysicalTapAndClick(btn)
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

function clickButton(btn)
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

function getRemainingOfferCooldown()
	if lastOfferChangeTime <= 0 then return 0 end
	return math.max(0, OFFER_CHANGE_COOLDOWN - (os.clock() - lastOfferChangeTime))
end

local RomanMap = { I = 1, II = 2, III = 3, IV = 4, V = 5, VI = 6, VII = 7, VIII = 8, IX = 9, X = 10 }
function parsePrestige(str)
	if not str or str == "" or str == "0" then return 0 end
	local clean = str:gsub("%s+", ""):upper()
	return RomanMap[clean] or tonumber(clean) or 1
end

function isGuiVisible(obj)
	return obj ~= nil and obj:IsA("GuiObject") and obj.Visible
end

function isCharacterAlive()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char ~= nil and hum ~= nil and hum.Health > 0
end

function isTradeWindowOpen()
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

function isTradeCompletedConfirmedInUI()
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

function clearTradeList()
	for idx, child in ipairs(Scroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") or child:IsA("TextButton") then
			child:Destroy()
		end
	end
end

isRunning, isResetting, isManagingTrade = false, false, false
isActivelySending = false
isBalancingOffer = false
isHoppingServer = false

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

function getSortedTargets(container)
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

function runAutoTrade()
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

task.spawn(function()
	loadValuesFromGitHub(function(msg) StatusLabel.Text = "Статус: " .. msg end)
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
