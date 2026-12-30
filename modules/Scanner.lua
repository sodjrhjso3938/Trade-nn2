local function makeScanner(ctx)
	local Services = ctx.Services
	local Config = ctx
	local Database = ctx.Database
	local UI = ctx.UI
	local PlayerGui = Services.PlayerGui

	local Scanner = {}

	local function extractCleanPartnerNick(rawText)
		local s = rawText:gsub("'s Offer", "")
		if s:sub(1, 1) == "(" and s:sub(-1) == ")" then s = s:sub(2, -2) end
		return s:match("^%s*(.-)%s*$") or ""
	end

	function Scanner.getTradeWindowContainers()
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

		local partnerName = "Игрок"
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

	function Scanner.readSlotInfo(slot, isOfferSlot)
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
		local cleanName = Database.normalizeName(rawName)
		if cleanName == "" then return nil end

		local count = Database.parseSlotStackCount(slotCont, isOfferSlot)
		local isLocked = lockedObj ~= nil and lockedObj:IsA("GuiObject") and lockedObj.Visible
		local unitPts, rarityStr, isPet, isValItem, wMeta = Database.resolveItemValueAndRarity(rawName, slot)
		local wKind = wMeta and wMeta.Kind or "any"
		local wAsset = (wMeta and wMeta.AssetId and wMeta.AssetId ~= "") and wMeta.AssetId or ""
		local typedKey = (wAsset ~= "") and (cleanName .. "|" .. wAsset) or (cleanName .. "|" .. wKind .. "|" .. tostring(unitPts))
		local imgUri = extractSlotImageUri(slot, slotCont, wMeta)

		return {
			SlotObj = slot,
			RawName = rawName,
			CleanName = cleanName,
			BaseName = Database.stripModifiers(cleanName),
			WeaponMeta = wMeta,
			WeaponKind = wKind,
			WeaponTag = Database.formatWeaponTag(wMeta),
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

	function Scanner.scanInventory(invCont)
		local list = {}
		if not invCont then return list end
		for idx, ch in ipairs(invCont:GetChildren()) do
			local info = Scanner.readSlotInfo(ch, false)
			if info then table.insert(list, info) end
		end
		return list
	end

	function Scanner.scanOffer(offerCont)
		local list, totalPts, hasPet = {}, 0, false
		if not offerCont then return list, 0, false end
		for idx, slot in ipairs(offerCont:GetChildren()) do
			local info = Scanner.readSlotInfo(slot, true)
			if info then
				table.insert(list, info)
				if info.IsPet then hasPet = true
				else totalPts = totalPts + info.TotalPts end
			end
		end
		return list, totalPts, hasPet
	end

	function Scanner.formatShortItemsList(items)
		if #items == 0 then return "пусто" end
		local parts = {}
		for idx, it in ipairs(items) do
			local q = it.Count > 1 and (" x" .. tostring(it.Count)) or ""
			table.insert(parts, string.format("%s%s%s (%s)", it.RawName, it.WeaponTag, q, Database.formatValueSmart(it.TotalPts)))
		end
		return table.concat(parts, ", ")
	end

	function Scanner.formatCompactItemsNames(items)
		if #items == 0 then return "пусто" end
		local parts = {}
		for idx, it in ipairs(items) do
			local q = it.Count > 1 and (" x" .. tostring(it.Count)) or ""
			table.insert(parts, string.format("%s%s%s", it.RawName, it.WeaponTag, q))
		end
		return table.concat(parts, ", ")
	end

	function Scanner.serializeOfferItemsWithIcons(items)
		local arr = {}
		for idx, it in ipairs(items) do
			table.insert(arr, {
				Name = it.RawName,
				Tag = it.WeaponTag,
				Count = it.Count,
				Rarity = it.Rarity,
				ValStr = Database.formatValueSmart(it.TotalPts),
				Image = it.Image or ""
			})
		end
		return arr
	end

	function Scanner.countOfferCopiesTyped(offerCont, typedKey, cleanName)
		local items = Scanner.scanOffer(offerCont)
		local total = 0
		for idx, it in ipairs(items) do
			if (typedKey ~= "" and it.TypedKey == typedKey) or (typedKey == "" and it.CleanName == cleanName) then
				total = total + it.Count
			end
		end
		return total
	end

	function Scanner.getAvailableInventory(invCont, yourCont, ignoreRemoved)
		local out = {}
		for idx, info in ipairs(Scanner.scanInventory(invCont)) do
			if not info.IsLocked and not info.IsPet and not Config.IgnoredItems[info.CleanName] and not Config.IgnoredItems[info.BaseName] and info.ActionBtn then
				local wasRemoved = (not ignoreRemoved) and (Config.RemovedFromYourOffer[info.TypedKey] or Config.RemovedFromYourOffer[info.CleanName])
				local inOfferCount = Scanner.countOfferCopiesTyped(yourCont, info.TypedKey, info.CleanName)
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

	function Scanner.buildSnapshot(theirCont, yourCont)
		local tItems, tPts, tPet = Scanner.scanOffer(theirCont)
		local yItems, yPts, yPet = Scanner.scanOffer(yourCont)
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

	Config.IgnoredItems = { ["default knife"] = true, ["default gun"] = true }
	Config.RemovedFromYourOffer = {}
	Config.lastOfferChangeTime = 0

	return Scanner
end

return makeScanner
