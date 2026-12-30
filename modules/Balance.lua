local function makeBalance(ctx)
	local Services = ctx.Services
	local Config = ctx
	local Database = ctx.Database
	local Scanner = ctx.Scanner
	local UI = ctx.UI

	local Balance = {}

	function Balance.getRemainingOfferCooldown()
		if Config.lastOfferChangeTime <= 0 then return 0 end
		return math.max(0, Config.OFFER_CHANGE_COOLDOWN - (os.clock() - Config.lastOfferChangeTime))
	end

	function Balance.calculateTargetRange(theirPts, totalInvPts)
		if theirPts <= Config.PTS_COMMON then return 0, 0 end

		local maxP = math.floor(theirPts * Config.MAX_PROFIT_RATIO)
		local minP = math.max(Config.PTS_COMMON, math.floor(theirPts * Config.MIN_FAIR_RATIO))

		if theirPts == Config.PTS_LEGEND then
			if Config.MAX_PROFIT_RATIO >= 0.70 then
				minP = 7
				maxP = 11
			elseif Config.MAX_PROFIT_RATIO >= 0.55 then
				minP = 6
				maxP = 9
			else
				minP = 4
				maxP = 7
			end
		elseif theirPts >= 8 and theirPts <= 19 then
			minP = math.max(Config.PTS_COMMON, math.floor(theirPts * 0.45))
			maxP = math.max(minP, math.floor(theirPts * 0.65))
		elseif theirPts == Config.PTS_RARE then
			if Config.MAX_PROFIT_RATIO >= 0.70 then
				minP = 3
				maxP = 5
			elseif Config.MAX_PROFIT_RATIO >= 0.55 then
				minP = 2
				maxP = 4
			else
				minP = 1
				maxP = 3
			end
		elseif theirPts == Config.PTS_UNCOMMON then
			minP = 1
			maxP = 2
		end

		if totalInvPts < minP and theirPts >= (Config.PTS_COMMON * 2) then
			minP = math.max(Config.PTS_COMMON, totalInvPts)
		end

		if maxP >= theirPts then maxP = theirPts - 1 end
		if maxP < Config.PTS_COMMON then maxP = Config.PTS_COMMON end
		if minP > maxP then minP = maxP end
		return minP, maxP
	end

	function Balance.buildSmartDealPlan(allPoolItems, minPts, maxPts, theirPts)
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

	function Balance.addSlotToTrade(itemInfo, yourCont)
		if not itemInfo or itemInfo.IsPet or not itemInfo.ActionBtn then return false end
		local startCnt = Scanner.countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName)

		UI.triggerGuiButtonSignals(itemInfo.ActionBtn)
		local t1 = 0
		while t1 < 0.55 do
			task.wait(0.07)
			t1 = t1 + 0.07
			if Scanner.countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName) > startCnt then
				Config.lastOfferChangeTime = os.clock()
				UI.writeLog(string.format("[+] Добавил: %s%s (%s)", itemInfo.RawName, itemInfo.WeaponTag, Database.formatValueSmart(itemInfo.UnitPts)), Color3.fromRGB(120, 245, 155))
				return true
			end
		end

		UI.sendPhysicalTapAndClick(itemInfo.ActionBtn)
		local t2 = 0
		while t2 < 0.75 do
			task.wait(0.07)
			t2 = t2 + 0.07
			if Scanner.countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName) > startCnt then
				Config.lastOfferChangeTime = os.clock()
				UI.writeLog(string.format("[+] Добавил: %s%s (%s)", itemInfo.RawName, itemInfo.WeaponTag, Database.formatValueSmart(itemInfo.UnitPts)), Color3.fromRGB(120, 245, 155))
				return true
			end
		end

		return false
	end

	function Balance.removeSlotFromTrade(itemInfo, yourCont)
		if not itemInfo then return false end

		local startCnt = Scanner.countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName)
		local _, startPts = Scanner.scanOffer(yourCont)

		UI.triggerAllSlotButtons(itemInfo.SlotObj, itemInfo.ActionBtn)
		local t1 = 0
		while t1 < 0.55 do
			task.wait(0.07)
			t1 = t1 + 0.07
			local nowCnt = Scanner.countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName)
			local _, nowPts = Scanner.scanOffer(yourCont)
			if nowCnt < startCnt or nowPts < startPts then
				Config.lastOfferChangeTime = os.clock()
				UI.writeLog(string.format("[-] Убрал: %s%s (%s)", itemInfo.RawName, itemInfo.WeaponTag, Database.formatValueSmart(itemInfo.UnitPts)), Color3.fromRGB(240, 185, 130))
				return true
			end
		end

		local clickTarget = itemInfo.ActionBtn or itemInfo.SlotObj
		if clickTarget and clickTarget:IsA("GuiObject") then UI.sendPhysicalTapAndClick(clickTarget) end
		local t2 = 0
		while t2 < 0.75 do
			task.wait(0.07)
			t2 = t2 + 0.07
			local nowCnt = Scanner.countOfferCopiesTyped(yourCont, itemInfo.TypedKey, itemInfo.CleanName)
			local _, nowPts = Scanner.scanOffer(yourCont)
			if nowCnt < startCnt or nowPts < startPts then
				Config.lastOfferChangeTime = os.clock()
				UI.writeLog(string.format("[-] Убрал: %s%s (%s)", itemInfo.RawName, itemInfo.WeaponTag, Database.formatValueSmart(itemInfo.UnitPts)), Color3.fromRGB(240, 185, 130))
				return true
			end
		end

		return false
	end

	function Balance.clearAllYourOfferSlots(yourCont)
		if not yourCont then return end
		local yItems = Scanner.scanOffer(yourCont)
		if #yItems > 0 then UI.writeLog("Очищаю свой оффер...", Color3.fromRGB(240, 185, 130)) end
		local guard = 0
		while Config.isTradeWindowOpen() and #yItems > 0 and guard < 16 do
			guard = guard + 1
			Balance.removeSlotFromTrade(yItems[1], yourCont)
			task.wait(0.15)
			yItems = Scanner.scanOffer(yourCont)
		end
	end

	function Balance.balanceYourOffer(theirPts, remTime)
		if Config.isBalancingOffer then return end
		Config.isBalancingOffer = true

		local ok, err = pcall(function()
			local ui = Scanner.getTradeWindowContainers()
			if not ui or not ui.Inventory or not ui.YourContainer then return end

			if ui.WeaponsFrame and ui.WeaponsFrame:IsA("GuiObject") then
				ui.WeaponsFrame.Visible = true
			end

			if theirPts <= Config.PTS_COMMON then
				Balance.clearAllYourOfferSlots(ui.YourContainer)
				UI.StatusLabel.Text = string.format("Их (%s) слишком мало! Жду ещё (%dс)...", Database.formatValueSmart(theirPts), math.ceil(remTime))
				return
			end

			table.clear(Config.RemovedFromYourOffer)

			local invList = Scanner.scanInventory(ui.Inventory)
			local yourItems, yourPts = Scanner.scanOffer(ui.YourContainer)

			local fullPool = {}
			local totalInv = 0
			for idx, info in ipairs(invList) do
				if not info.IsLocked and not info.IsPet and not Config.IgnoredItems[info.CleanName] and not Config.IgnoredItems[info.BaseName] and info.ActionBtn then
					local inOfferNow = Scanner.countOfferCopiesTyped(ui.YourContainer, info.TypedKey, info.CleanName)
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

			local rangeMin, rangeMax = Balance.calculateTargetRange(theirPts, totalInv)
			UI.writeLog(string.format("Пересчёт под Их %s | Бюджет: %s .. %s", Database.formatValueSmart(theirPts), Database.formatValueSmart(rangeMin), Database.formatValueSmart(rangeMax)), Config.LINORIA.AccentColor)

			local desiredList, plannedPts = Balance.buildSmartDealPlan(fullPool, rangeMin, rangeMax, theirPts)
			if plannedPts <= 0 then
				Balance.clearAllYourOfferSlots(ui.YourContainer)
				UI.StatusLabel.Text = string.format("Их (%s) мало или нет подходящих вещей! (%dс)", Database.formatValueSmart(theirPts), math.ceil(remTime))
				return
			end

			local desiredMap = {}
			for idx, entry in ipairs(desiredList) do desiredMap[entry.TypedKey] = entry.Count end

			local removeGuard = 0
			while Config.isTradeWindowOpen() and removeGuard < 14 do
				removeGuard = removeGuard + 1
				ui = Scanner.getTradeWindowContainers()
				if not ui or not ui.YourContainer then return end
				yourItems = Scanner.scanOffer(ui.YourContainer)
				local removedAny = false
				for idx, yIt in ipairs(yourItems) do
					local wantCount = desiredMap[yIt.TypedKey] or 0
					local curCount = Scanner.countOfferCopiesTyped(ui.YourContainer, yIt.TypedKey, yIt.CleanName)
					if curCount > wantCount then
						if Balance.removeSlotFromTrade(yIt, ui.YourContainer) then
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
			while Config.isTradeWindowOpen() and addGuard < 24 do
				addGuard = addGuard + 1
				ui = Scanner.getTradeWindowContainers()
				if not ui or not ui.Inventory or not ui.YourContainer then return end

				local addedAny = false
				for idx, entry in ipairs(desiredList) do
					local tKey = entry.TypedKey
					local wantCount = entry.Count
					if (failedAdd[tKey] or 0) < 3 then
						local curCount = Scanner.countOfferCopiesTyped(ui.YourContainer, tKey, entry.CleanName)
						if curCount < wantCount then
							local invItem = nil
							for invIdx, info in ipairs(Scanner.scanInventory(ui.Inventory)) do
								if info.TypedKey == tKey and not info.IsLocked and not info.IsPet and info.ActionBtn and (info.Count - curCount) > 0 then
									invItem = info
									break
								end
							end
							if invItem then
								if Balance.addSlotToTrade(invItem, ui.YourContainer) then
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

			ui = Scanner.getTradeWindowContainers()
			if ui and ui.YourContainer then
				yourItems, yourPts = Scanner.scanOffer(ui.YourContainer)
			end

			local profLogStr = Database.formatProfitInValAndCom(yourPts, theirPts)
			UI.writeLog(string.format("Сделка собрана: Мой = %s | Их = %s | Профит: %s", Database.formatValueSmart(yourPts), Database.formatValueSmart(theirPts), profLogStr), Color3.fromRGB(120, 245, 155))

			if yourPts == 0 then
				UI.StatusLabel.Text = string.format("Их (%s) мало! Жду ещё (%dс)...", Database.formatValueSmart(theirPts), math.ceil(remTime))
			end
		end)

		Config.isBalancingOffer = false
		if not ok and err then
			UI.writeLog("Ошибка балансировки: " .. tostring(err), Color3.fromRGB(245, 110, 110))
		end
	end

	return Balance
end

return makeBalance
