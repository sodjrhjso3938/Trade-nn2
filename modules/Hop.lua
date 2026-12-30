local function makeHop(ctx)
	local Services = ctx.Services
	local Config = ctx
	local UI = ctx.UI
	local LocalPlayer = Services.LocalPlayer

	local Hop = {}

	function Hop.hopToAnotherServer()
		if Config.isHoppingServer then return end
		Config.isHoppingServer = true

		local curPlace = game.PlaceId
		local modeName = Config.ALLOWED_PLACE_IDS[curPlace]
		local placeId = modeName and curPlace or Config.DEFAULT_MM2_PLACE_ID
		local labelMode = modeName or "MM2 Main (Fallback)"

		if UI.StatusLabel and UI.StatusLabel.Parent then
			UI.StatusLabel.Text = string.format("Статус: Перезахожу (%s)...", labelMode)
		end
		UI.writeLog(string.format("Прошло 10 минут — ищу другой сервер [%s | ID: %d]...", labelMode, placeId), Config.LINORIA.AccentColor)

		local ok, servers = pcall(function()
			local apiHost = "https://games.roblox." .. "com/v1/games/"
			local url = string.format("%s%d/servers/Public?sortOrder=Desc&limit=100", apiHost, placeId)
			local raw = game:HttpGet(url)
			local decoded = Services.HttpService:JSONDecode(raw)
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
			UI.writeLog("Найдено серверов: " .. #candidates .. " — телепортируюсь на " .. tostring(chosenJobId):sub(1, 8) .. "...", Color3.fromRGB(120, 245, 155))
			local tpOk, tpErr = pcall(function()
				Services.TeleportService:TeleportToPlaceInstance(placeId, chosenJobId, LocalPlayer)
			end)
			if not tpOk then
				UI.writeLog("Ошибка телепорта по JobId: " .. tostring(tpErr) .. " — пробую обычный реконнект...", Color3.fromRGB(245, 145, 145))
				pcall(function() Services.TeleportService:Teleport(placeId, LocalPlayer) end)
			end
		else
			UI.writeLog("Список серверов не получен — телепортируюсь в " .. labelMode .. "...", Color3.fromRGB(235, 200, 130))
			pcall(function() Services.TeleportService:Teleport(placeId, LocalPlayer) end)
		end

		task.wait(10)
		Config.isHoppingServer = false
	end

	return Hop
end

return makeHop
