local function makeDatabase(ctx)
	local Services = ctx.Services
	local Config = ctx
	local ReplicatedStorage = Services.ReplicatedStorage
	local PlayerGui = Services.PlayerGui

	local Database = {}

	function Database.extractTrueAssetId(img)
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

	function Database.extractYearFromText(str)
		return tostring(str or ""):match("(20%d%d)")
	end

	function Database.normalizeName(name)
		return (name:match("^%s*(.-)%s*$"):lower():gsub("’", "'"))
	end

	function Database.extractWeaponKindAndBase(cleanName)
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

	function Database.stripModifiers(cleanName)
		local base = Database.extractWeaponKindAndBase(cleanName)
		return base
	end

	function Database.loadGameWeaponTypes()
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
										local yearStr = Database.extractYearFromText(info.Year) or Database.extractYearFromText(info.Event) or Database.extractYearFromText(keyStr)
										local rawImg = tostring(info.Image or info.Icon or "")
										local assetId = Database.extractTrueAssetId(rawImg)
										local meta = {
											Key = keyStr,
											Kind = wKind,
											Year = yearStr,
											AssetId = assetId,
											RawImage = rawImg
										}
										if not Config.WeaponInfoByKey[keyStr:lower()] then
											Config.WeaponInfoByKey[keyStr:lower()] = meta
										end
										if assetId ~= "" and #assetId >= 5 and not Config.WeaponInfoByAssetId[assetId] then
											Config.WeaponInfoByAssetId[assetId] = meta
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

	function Database.loadAssetIdsFromGitHub()
		local ok, response = pcall(function()
			return game:HttpGet(Config.IDS_URL)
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
					local cleanAsset = Database.extractTrueAssetId(assetPart:match("^%s*(.-)%s*$"))
					local yearStr = yearPart or Database.extractYearFromText(cleanKey)
					if wKind and cleanAsset ~= "" then
						local meta = {
							Key = cleanKey,
							Kind = wKind,
							Year = yearStr,
							AssetId = cleanAsset,
							RawImage = "rbxassetid://" .. cleanAsset
						}
						Config.WeaponInfoByKey[cleanKey:lower()] = meta
						Config.WeaponInfoByAssetId[cleanAsset] = meta
						count = count + 1
					end
				end
			end
		end
		return count
	end

	function Database.parseCsvLine(line)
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

	function Database.isPetItem(rawName, slot)
		local clean = Database.normalizeName(rawName)
		local stripped = Database.stripModifiers(clean)
		if Config.PetNamesSet[clean] or (stripped ~= "" and Config.PetNamesSet[stripped]) then return true end
		if clean:find("%(pet%)") or clean:find("%[pet%]") or clean:find(" pet$") then return true end
		if slot and (slot.Name:lower():find("pet") or slot:FindFirstChild("Pet") or slot:FindFirstChild("IsPet")) then return true end
		return false
	end

	function Database.resolveItemValueAndRarity(rawName, slot)
		local clean = Database.normalizeName(rawName)
		if clean == "" or clean == "default knife" or clean == "default gun" then
			return 0, "Default", false, false, nil
		end
		if Database.isPetItem(rawName, slot) then
			return 0, "PET (БЛОК)", true, false, { Kind = "pet" }
		end

		local stripped = Database.stripModifiers(clean)
		local wMeta = Database.detectWeaponMetaFromSlot(slot, clean)
		local wKind = wMeta and wMeta.Kind or nil
		local wYear = wMeta and wMeta.Year or nil
		local slotTier, slotPts, slotLabel = Database.detectTierFromSlot(slot)
		local isHighTier = (slotTier == "godly" or slotTier == "ancient" or slotTier == "chroma")

		if slotTier and wKind and wYear then
			local ytHit = Config.ItemDatabaseByYearTypedTier[clean .. "|" .. slotTier .. "|" .. wKind .. "|" .. wYear]
				or (stripped ~= "" and Config.ItemDatabaseByYearTypedTier[stripped .. "|" .. slotTier .. "|" .. wKind .. "|" .. wYear])
			if ytHit then
				return ytHit.Pts, ytHit.Rarity, false, ytHit.IsValItem, wMeta
			end
		end

		if wKind and wYear then
			local yHit = Config.ItemDatabaseByYearType[clean .. "|" .. wKind .. "|" .. wYear]
				or (stripped ~= "" and Config.ItemDatabaseByYearType[stripped .. "|" .. wKind .. "|" .. wYear])
			if yHit then
				return yHit.Pts, yHit.Rarity, false, yHit.IsValItem, wMeta
			end
		end

		if slotTier and wKind then
			local typedTierHit = Config.ItemDatabaseByTypedTier[clean .. "|" .. slotTier .. "|" .. wKind]
				or (stripped ~= "" and Config.ItemDatabaseByTypedTier[stripped .. "|" .. slotTier .. "|" .. wKind])
			if typedTierHit then
				return typedTierHit.Pts, typedTierHit.Rarity, false, typedTierHit.IsValItem, wMeta
			end
		end

		if wKind then
			local typedHit = Config.ItemDatabaseByType[clean .. "|" .. wKind]
				or (stripped ~= "" and Config.ItemDatabaseByType[stripped .. "|" .. wKind])
			if typedHit then
				return typedHit.Pts, typedHit.Rarity, false, typedHit.IsValItem, wMeta
			end
		end

		if slotTier then
			local hit = Config.ItemDatabaseByTier[clean .. "|" .. slotTier]
				or (stripped ~= "" and Config.ItemDatabaseByTier[stripped .. "|" .. slotTier])
			if hit then
				return hit.Pts, hit.Rarity, false, hit.IsValItem, wMeta
			end
			return slotPts, slotLabel, false, isHighTier, wMeta
		end

		local fb = Config.ItemDatabaseFallback[clean] or (stripped ~= "" and Config.ItemDatabaseFallback[stripped])
		if fb then
			return fb.Pts, fb.Rarity, false, fb.IsValItem, wMeta
		end
		return Config.PTS_COMMON, "Common", false, false, wMeta
	end

	function Database.detectWeaponMetaFromSlot(slot, cleanName)
		if slot then
			local slotCont = slot:FindFirstChild("Container")
			local directIcon = (slotCont and slotCont:FindFirstChild("Icon")) or slot:FindFirstChild("Icon")
			if directIcon and (directIcon:IsA("ImageLabel") or directIcon:IsA("ImageButton")) then
				local assetId = Database.extractTrueAssetId(directIcon.Image)
				if assetId ~= "" and Config.WeaponInfoByAssetId[assetId] then
					return Config.WeaponInfoByAssetId[assetId]
				end
			end

			for _, desc in ipairs(slot:GetDescendants()) do
				if (desc:IsA("ImageLabel") or desc:IsA("ImageButton")) and desc.Name == "Icon" then
					local assetId = Database.extractTrueAssetId(desc.Image)
					if assetId ~= "" and Config.WeaponInfoByAssetId[assetId] then
						return Config.WeaponInfoByAssetId[assetId]
					end
				elseif desc:IsA("StringValue") then
					local vLow = desc.Value:lower()
					if Config.WeaponInfoByKey[vLow] then
						return Config.WeaponInfoByKey[vLow]
					end
				end
			end

			for _, attrVal in pairs(slot:GetAttributes()) do
				local vLow = tostring(attrVal):lower()
				if Config.WeaponInfoByKey[vLow] then
					return Config.WeaponInfoByKey[vLow]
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
		local _, kindFromName = Database.extractWeaponKindAndBase(cleanName)
		return { Kind = kindFromName, Year = Database.extractYearFromText(cleanName), AssetId = "" }
	end

	function Database.detectTierFromSlot(slot)
		if not slot then return nil, 0, "" end
		if Database.hasChromaTagInSlot(slot) then
			return "chroma", Config.PTS_CHROMA_FALLBACK, "Chroma"
		end

		local slotCont = slot:FindFirstChild("Container")
		local itemNameObj = slot:FindFirstChild("ItemName") or (slotCont and slotCont:FindFirstChild("ItemName"))
		if not itemNameObj or not itemNameObj:IsA("GuiObject") then
			return nil, 0, ""
		end

		local c = itemNameObj.BackgroundColor3
		local r, g, b = math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)

		local bestProf, bestDist = nil, math.huge
		for idx, prof in ipairs(Config.RARITY_PROFILES) do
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

	function Database.hasChromaTagInSlot(slot)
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

	function Database.formatWeaponTag(meta)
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

	function Database.parseSlotStackCount(slotCont, isOfferSlot)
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

	function Database.formatValueSmart(ptsVal)
		if ptsVal <= 0 then
			return "0.00 Val"
		elseif ptsVal >= Config.VAL_UNIT then
			if ptsVal % Config.VAL_UNIT == 0 then
				return string.format("%.1f Val", ptsVal / Config.VAL_UNIT)
			end
			return string.format("%.2f Val", ptsVal / Config.VAL_UNIT)
		else
			local valFrac = ptsVal / Config.VAL_UNIT
			if ptsVal == Config.PTS_COMMON then return "0.01 Val (1 Com)"
			elseif ptsVal == Config.PTS_UNCOMMON then return "0.03 Val (1 Unc)"
			elseif ptsVal == Config.PTS_RARE then return "0.07 Val (1 Rare)"
			elseif ptsVal == Config.PTS_LEGEND then return "0.20 Val (1 Leg)"
			elseif ptsVal == Config.PTS_VINTAGE then return "0.25 Val (1 Vintage)"
			elseif ptsVal % Config.PTS_LEGEND == 0 then
				return string.format("%.2f Val (%d Leg)", valFrac, math.floor(ptsVal / Config.PTS_LEGEND))
			else
				return string.format("%.2f Val (%d Com)", valFrac, ptsVal)
			end
		end
	end

	function Database.formatProfitInValAndCom(yourPts, theirPts)
		local diffPts = theirPts - yourPts
		local diffVal = diffPts / Config.VAL_UNIT
		if diffPts == 0 then return "0.00 Val", 0 end
		local sign = diffPts > 0 and "+" or ""
		local valStr = (math.abs(diffPts) >= Config.VAL_UNIT) and string.format("%s%.1f Val", sign, diffVal) or string.format("%s%.2f Val", sign, diffVal)
		if yourPts > 0 and diffPts > 0 then
			local pct = math.floor((diffPts / yourPts) * 100 + 0.5)
			return string.format("%s (+%d%%)", valStr, pct), diffPts
		end
		return valStr, diffPts
	end

	function Database.registerPetName(rawKey)
		if not rawKey or rawKey == "" then return end
		local exact = Database.normalizeName(rawKey)
		if exact ~= "" then
			Config.PetNamesSet[exact] = true
			local stripped = Database.stripModifiers(exact)
			if stripped ~= "" then Config.PetNamesSet[stripped] = true end
		end
	end

	function Database.normalizeCategoryGroup(catStr, rawNameStr)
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

	function Database.parseTableRow(valStr, categoryStr, colNameStr)
		local lower = (valStr or ""):lower()
		if lower:find("priceless") or lower:find("owner") then
			return 0, "Untradable", "other", false
		end

		local tierGroup = Database.normalizeCategoryGroup(categoryStr, colNameStr)
		local isHighTierCat = (tierGroup == "godly" or tierGroup == "ancient" or tierGroup == "chroma")

		local mult, subTierWord = lower:match("x(%d+)%s+t%d+%s+(%a+)")
		if mult and subTierWord then
			local m = tonumber(mult) or 1
			local unit = Config.PTS_COMMON
			if subTierWord:find("uncommon") then unit = Config.PTS_UNCOMMON
			elseif subTierWord:find("rare") then unit = Config.PTS_RARE
			elseif subTierWord:find("legend") then unit = Config.PTS_LEGEND
			elseif subTierWord:find("vintage") then unit = Config.PTS_VINTAGE end
			local pts = m * unit
			return pts, string.format("%s (x%d %s)", categoryStr, m, subTierWord), tierGroup, (pts >= Config.VAL_UNIT)
		end

		local numPart = (valStr or ""):match("^([%d,%.]+)")
		if numPart then
			local num = tonumber((numPart:gsub(",", "")))
			if num and num > 0 then
				if isHighTierCat or num >= 1.0 then
					local pts = math.max(Config.VAL_UNIT, math.floor(num * Config.VAL_UNIT + 0.5))
					return pts, string.format("%s (%.1f Val)", categoryStr, num), tierGroup, true
				elseif tierGroup == "vintage" then
					local vPts = math.max(Config.PTS_VINTAGE, math.floor(num * Config.VAL_UNIT + 0.5))
					return vPts, string.format("Vintage (%.2f Val)", vPts / Config.VAL_UNIT), "vintage", false
				else
					local subPts = math.max(Config.PTS_COMMON, math.floor(num * Config.VAL_UNIT + 0.5))
					return subPts, string.format("%s (%.2f Val)", categoryStr, num), tierGroup, false
				end
			end
		end

		if tierGroup == "chroma" then return Config.PTS_CHROMA_FALLBACK, "Chroma (~3.0 Val)", "chroma", true
		elseif isHighTierCat then return Config.PTS_HIGH_TIER, string.format("%s (~1.5 Val)", categoryStr), tierGroup, true
		elseif tierGroup == "vintage" then return Config.PTS_VINTAGE, "Vintage (0.25 Val)", "vintage", false
		elseif tierGroup == "common" then return Config.PTS_COMMON, "Common", "common", false
		elseif tierGroup == "uncommon" then return Config.PTS_UNCOMMON, "Uncommon", "uncommon", false
		elseif tierGroup == "rare" then return Config.PTS_RARE, "Rare", "rare", false
		elseif tierGroup == "legendary" then return Config.PTS_LEGEND, "Legendary", "legendary", false end
		return 0, "", "other", false
	end

	function Database.registerItemInDb(rawKey, ptsPrice, rarityLabel, tierGroup, isValItem, explicitKind, explicitYear)
		if not rawKey or rawKey == "" or ptsPrice <= 0 then return end
		local exact = Database.normalizeName(rawKey)
		if exact == "" or exact == "default knife" or exact == "default gun" then return end

		local baseName, detectedKind = Database.extractWeaponKindAndBase(exact)
		local wKind = explicitKind or detectedKind
		local wYear = explicitYear or Database.extractYearFromText(exact)

		local keysToRegister = { exact }
		if baseName ~= "" and baseName ~= exact then
			table.insert(keysToRegister, baseName)
		end
		if tierGroup == "chroma" then
			local withoutChromaPrefix = exact:gsub("^chroma%s+", "")
			if withoutChromaPrefix ~= "" and withoutChromaPrefix ~= exact then
				table.insert(keysToRegister, withoutChromaPrefix)
				local baseNoChroma = Database.extractWeaponKindAndBase(withoutChromaPrefix)
				if baseNoChroma ~= "" then table.insert(keysToRegister, baseNoChroma) end
			end
		end

		local entry = { Pts = ptsPrice, Rarity = rarityLabel, IsValItem = isValItem }
		for _, k in ipairs(keysToRegister) do
			if wYear and wKind then
				local ytk = k .. "|" .. tierGroup .. "|" .. wKind .. "|" .. wYear
				if not Config.ItemDatabaseByYearTypedTier[ytk] or ptsPrice > Config.ItemDatabaseByYearTypedTier[ytk].Pts then
					Config.ItemDatabaseByYearTypedTier[ytk] = entry
				end
				local yk = k .. "|" .. wKind .. "|" .. wYear
				if not Config.ItemDatabaseByYearType[yk] or ptsPrice > Config.ItemDatabaseByYearType[yk].Pts then
					Config.ItemDatabaseByYearType[yk] = entry
				end
			end

			if wKind then
				local typedTierKey = k .. "|" .. tierGroup .. "|" .. wKind
				if not Config.ItemDatabaseByTypedTier[typedTierKey] or ptsPrice > Config.ItemDatabaseByTypedTier[typedTierKey].Pts then
					Config.ItemDatabaseByTypedTier[typedTierKey] = entry
				end
				local typedKey = k .. "|" .. wKind
				if not Config.ItemDatabaseByType[typedKey] or ptsPrice > Config.ItemDatabaseByType[typedKey].Pts then
					Config.ItemDatabaseByType[typedKey] = entry
				end
			end

			local tierKey = k .. "|" .. tierGroup
			if not Config.ItemDatabaseByTier[tierKey] or ptsPrice > Config.ItemDatabaseByTier[tierKey].Pts then
				Config.ItemDatabaseByTier[tierKey] = entry
			end
			if not Config.ItemDatabaseFallback[k] or ptsPrice > Config.ItemDatabaseFallback[k].Pts then
				Config.ItemDatabaseFallback[k] = entry
			end
		end
	end

	function Database.loadValuesFromGitHub(cb, writeLog)
		if cb then cb("Загружаю базу AssetID и таблицу цен...") end
		local loadedIds = Database.loadAssetIdsFromGitHub()

		local ok, response = pcall(function() return game:HttpGet(Config.VALUES_URL) end)
		if not ok or type(response) ~= "string" or #response < 100 then
			if cb then cb("Таблица недоступна — определяю по RGB цветам и тегам!") end
			return
		end
		table.clear(Config.ItemDatabaseByYearTypedTier)
		table.clear(Config.ItemDatabaseByYearType)
		table.clear(Config.ItemDatabaseByTypedTier)
		table.clear(Config.ItemDatabaseByType)
		table.clear(Config.ItemDatabaseByTier)
		table.clear(Config.ItemDatabaseFallback)
		table.clear(Config.PetNamesSet)
		local loaded, pets = 0, 0
		for line in response:gmatch("[^\r\n]+") do
			local cols = Database.parseCsvLine(line)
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

				local rowYear = Database.extractYearFromText(colName) or Database.extractYearFromText(originCol) or Database.extractYearFromText(rawText)

				if catLower:find("pet") or rawLow:find("|%s*pet") then
					Database.registerPetName(colName)
					if inGameName then Database.registerPetName(inGameName) end
					pets = pets + 1
				elseif stability ~= "untradable" then
					local ptsNum, rarityLabel, tierGroup, isValItem = Database.parseTableRow(colVal, category, colName)
					if ptsNum > 0 then
						Database.registerItemInDb(colName, ptsNum, rarityLabel, tierGroup, isValItem, rowKind, rowYear)
						if inGameName then Database.registerItemInDb(inGameName, ptsNum, rarityLabel, tierGroup, isValItem, rowKind, rowYear) end
						loaded = loaded + 1
					end
				end
			end
		end
		Config.isDatabaseLoaded = true
		local doneMsg = string.format("База загружена (%d цен, %d AssetID, петов: %d)!", loaded, loadedIds, pets)
		if cb then cb(doneMsg) end
		if writeLog then writeLog(doneMsg, Color3.fromRGB(120, 245, 155)) end
	end

	pcall(Database.loadGameWeaponTypes)

	return Database
end

return makeDatabase
