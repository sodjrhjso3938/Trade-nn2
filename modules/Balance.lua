local function triggerAllSlotButtons(slotObj, primaryBtn)
	if primaryBtn and primaryBtn:IsA("GuiButton") then triggerGuiButtonSignals(primaryBtn) end
	if slotObj then
		for idx, desc in ipairs(slotObj:GetDescendants()) do
			if desc:IsA("GuiButton") and desc ~= primaryBtn then triggerGuiButtonSignals(desc) end
		end
	end
end

function addSlotToTrade(itemInfo, yourCont)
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

function removeSlotFromTrade(itemInfo, yourCont)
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

function clearAllYourOfferSlots(yourCont)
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

function calculateTargetRange(theirPts, totalInvPts)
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

function buildSmartDealPlan(allPoolItems, minPts, maxPts, theirPts)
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

function balanceYourOffer(theirPts, remTime)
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
