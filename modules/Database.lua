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

pcall(loadGameWeaponTypes)
