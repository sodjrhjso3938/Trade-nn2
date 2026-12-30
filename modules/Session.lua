function recordFinishedTrade(rec)
	if not ENABLE_TRADE_LOGS then return end
	table.insert(TradeHistory, rec)
	renderTradeHistoryList()
end

function handleActiveTradeSession()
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

function stopAutoTrade(reasonText)
	isRunning = false
	isActivelySending = false
	if AutoTradeCheckbox then AutoTradeCheckbox.SetState(false) end
	if reasonText then
		StatusLabel.Text = reasonText
		writeLog(reasonText, LINORIA.DimFontColor)
	end
end

function waitWhileTradeActive()
	if isTradeWindowOpen() or isManagingTrade then
		if not isManagingTrade then handleActiveTradeSession() end
		while isRunning and (isTradeWindowOpen() or isManagingTrade) do task.wait(0.35) end
		if isRunning then task.wait(0.8) end
	end
	return isRunning
end

function getGameUI()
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

function isIncomingReq(ui)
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

function isSendingReq(ui)
	if not ui or not ui.SendingReq then return false end
	if isGuiVisible(ui.TradeReq) and isGuiVisible(ui.SendingReq) then return true end
	if isGuiVisible(ui.TradeReq) and not isIncomingReq(ui) and hasActiveSendingText(ui.SendingReq) then return true end
	return false
end

function revealIfInvisiblePendingRequest(ui)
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

function revealAndCancelTradeRequest(ui, reasonMsg)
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

function forceCancelPendingRequest(ui)
	revealAndCancelTradeRequest(ui, nil)
end

function waitUntilAlive()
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

function resetCharacterAndWait()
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
