local function makeMain(ctx)
	local Services = ctx.Services
	local Config = ctx
	local Session = ctx.Session
	local Hop = ctx.Hop
	local UI = ctx.UI
	local LocalPlayer = Services.LocalPlayer
	local TweenService = Services.TweenService

	local Main = {}

	function Main.run()
		if type(UI) ~= "table" then
			error("UI module is not a table (got " .. type(UI) .. ")")
		end
		if type(UI.createCheckbox) ~= "function" then
			error("UI.createCheckbox is not a function (got " .. type(UI.createCheckbox) .. ")")
		end

		UI.AutoTradeCheckbox = UI.createCheckbox(UI.TopControlGroup, 5, "Запустить Auto-Trade", false, function(enabled)
			if enabled then
				if not Config.isRunning then
					Config.isRunning = true
					UI.writeLog("=== АВТО-ТРЕЙД ЗАПУЩЕН (БЕСКОНЕЧНЫЙ ЦИКЛ) ===", Color3.fromRGB(120, 245, 155))
					task.spawn(Main.runAutoTrade)
				end
			elseif Config.isRunning then
				Session.stopAutoTrade("Статус: Остановлено пользователем")
			end
		end)

		UI.CloseBtn.MouseButton1Click:Connect(function()
			Config.isRunning = false
			Config.isActivelySending = false
			UI.Content.Visible = false
			UI.TopDivider.Visible = false
			local tw = TweenService:Create(UI.MainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Size = UDim2.new(0, UI.FULL_WIDTH, 0, 0),
			})
			tw:Play()
			tw.Completed:Connect(function() UI.ScreenGui:Destroy() end)
		end)

		task.spawn(function()
			local stuckSec = 0
			while UI.ScreenGui.Parent do
				pcall(function()
					local loopUI = Session.getGameUI()
					if not loopUI then return end

					if not Config.isRunning or (not Config.isActivelySending and not Config.isResetting) then
						if Session.isSendingReq(loopUI) then
							UI.writeLog("Отменяю зависший запрос...", Color3.fromRGB(240, 185, 130))
							Session.forceCancelPendingRequest(loopUI)
							stuckSec = 0
							return
						end
					end

					if Config.isRunning and not Config.isResetting then
						if Session.isTradeWindowOpen() then
							stuckSec = 0
							if not Config.isManagingTrade then Session.handleActiveTradeSession() end
						elseif not Config.isManagingTrade and Session.isCharacterAlive() then
							if Session.isIncomingReq(loopUI) and loopUI.ReceivingReq then
								stuckSec = 0
								local acc = loopUI.ReceivingReq:FindFirstChild("Accept")
								if acc then
									local sObj = loopUI.ReceivingReq:FindFirstChild("Username")
									Config.lastTradePartnerName = (sObj and sObj:IsA("TextLabel") and sObj.Text ~= "") and sObj.Text or "Игрок"
									UI.writeLog("Входящий трейд от: " .. Config.lastTradePartnerName .. " — принимаю!", Config.LINORIA.AccentColor)
									UI.clickButton(acc)
									task.wait(0.6)
									if Session.isTradeWindowOpen() and not Config.isManagingTrade then Session.handleActiveTradeSession() end
								end
							elseif Session.isSendingReq(loopUI) or (Config.isActivelySending and Session.revealIfInvisiblePendingRequest(loopUI)) then
								stuckSec = stuckSec + 0.25
								if stuckSec >= Config.STUCK_TIMEOUT then
									UI.writeLog("Запрос завис — отменяю и сбрасываю...", Color3.fromRGB(240, 185, 130))
									Session.forceCancelPendingRequest(loopUI)
									stuckSec = 0
									task.spawn(Session.resetCharacterAndWait)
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
			Config.Database.loadValuesFromGitHub(function(msg) UI.StatusLabel.Text = "Статус: " .. msg end, UI.writeLog)
		end)
	end

	function Main.getSortedTargets(container)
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
					local prest = (prestObj.Visible and prestObj.Text:gsub("%s+", "") ~= "") and UI.parsePrestige(prestObj.Text) or 0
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

	function Main.runAutoTrade()
		if not Config.isDatabaseLoaded then
			Config.Database.loadValuesFromGitHub(function(msg) UI.StatusLabel.Text = "Статус: " .. msg end, UI.writeLog)
		end

		local serverStartTime = os.clock()
		local roundNum = 0
		while Config.isRunning and UI.ScreenGui.Parent do
			if Config.ENABLE_AUTO_HOP and (os.clock() - serverStartTime) >= Config.SERVER_HOP_INTERVAL then
				if not Session.isTradeWindowOpen() and not Config.isManagingTrade then
					Hop.hopToAnotherServer()
					serverStartTime = os.clock()
				end
			end

			if not Session.waitUntilAlive() or not Session.waitWhileTradeActive() then break end
			while Config.isResetting and Config.isRunning do task.wait(0.2) end

			local startUI = Session.getGameUI()
			if not startUI or not startUI.Container or not startUI.TradeBtn then
				UI.StatusLabel.Text = "Статус: Жду загрузки Leaderboard..."
				task.wait(1.5)
				continue
			end

			local targets = Main.getSortedTargets(startUI.Container)
			if #targets == 0 then
				UI.StatusLabel.Text = "Статус: Жду подходящих игроков на сервере..."
				task.wait(2.5)
				continue
			end

			roundNum = roundNum + 1
			UI.writeLog(string.format("--- Круг #%d (Игроков в очереди: %d) ---", roundNum, #targets), Config.LINORIA.AccentColor)

			for targetIdx, target in ipairs(targets) do
				if not Config.isRunning or not Session.waitWhileTradeActive() or not Session.waitUntilAlive() then break end
				while Config.isResetting and Config.isRunning do task.wait(0.2) end

				if Config.ENABLE_AUTO_HOP and (os.clock() - serverStartTime) >= Config.SERVER_HOP_INTERVAL then
					if not Session.isTradeWindowOpen() and not Config.isManagingTrade then
						Hop.hopToAnotherServer()
						serverStartTime = os.clock()
						break
					end
				end

				local curUI = Session.getGameUI()
				if curUI and Session.isSendingReq(curUI) then
					UI.writeLog("Отменяю предыдущий зависший запрос...", Color3.fromRGB(240, 185, 130))
					Session.forceCancelPendingRequest(curUI)
					task.wait(0.3)
					curUI = Session.getGameUI()
				end

				local pFrame = curUI and curUI.Container and curUI.Container:FindFirstChild(target.FrameName)
				local actBtn = pFrame and pFrame:FindFirstChild("ActionButton")
				if not actBtn then continue end

				Config.lastTradePartnerName = target.Nick
				UI.StatusLabel.Text = string.format("[Круг %d | %d/%d] Игрок: %s", roundNum, targetIdx, #targets, target.Nick)
				UI.writeLog(string.format("[Круг %d | %d/%d] Отправляю запрос: %s (Lvl %d)", roundNum, targetIdx, #targets, target.Nick, target.Level), Config.LINORIA.FontColor)
				UI.clickButton(actBtn)
				task.wait(0.45)

				if not Config.isRunning then break end
				if Session.isTradeWindowOpen() or Config.isManagingTrade then
					if not Session.waitWhileTradeActive() then break end
					continue
				end

				curUI = Session.getGameUI()
				if curUI and curUI.Inspect and not Session.isGuiVisible(curUI.Inspect) then
					UI.clickButton(actBtn)
					task.wait(0.4)
					curUI = Session.getGameUI()
				end

				Config.isActivelySending = true
				if curUI and curUI.TradeBtn then UI.clickButton(curUI.TradeBtn) end

				local reqElapsed, accepted = 0, false
				local sawVisibleSending = false
				while reqElapsed < Config.WAIT_TIME and Config.isRunning do
					task.wait(0.3)
					reqElapsed = reqElapsed + 0.3

					if Session.isTradeWindowOpen() then
						accepted = true
						break
					end

					if not Session.isCharacterAlive() then break end

					curUI = Session.getGameUI()
					if curUI and (Session.isSendingReq(curUI) or Session.revealIfInvisiblePendingRequest(curUI)) then
						sawVisibleSending = true
					elseif sawVisibleSending and curUI and not Session.isSendingReq(curUI) then
						task.wait(0.3)
						accepted = Session.isTradeWindowOpen()
						break
					elseif not sawVisibleSending and reqElapsed >= Config.TRADE_DISABLED_CHECK_TIME then
						Session.revealAndCancelTradeRequest(curUI, "У " .. target.Nick .. " трейды выключены — показываю окно запроса и отменяю.")
						break
					end
				end

				Config.isActivelySending = false

				if accepted or Session.isTradeWindowOpen() or Config.isManagingTrade then
					if not Session.waitWhileTradeActive() then break end
					if Config.isRunning then task.wait(Config.REQUEST_DELAY) end
					continue
				end

				curUI = Session.getGameUI()
				if curUI and Session.isSendingReq(curUI) then
					UI.writeLog("Отменяю неотвеченный запрос для " .. target.Nick .. "...", Color3.fromRGB(240, 185, 130))
					Session.forceCancelPendingRequest(curUI)
					task.wait(0.3)
				end

				if Config.isRunning and sawVisibleSending then
					UI.writeLog("Игрок " .. target.Nick .. " не принял за " .. Config.WAIT_TIME .. "с — иду дальше.", Color3.fromRGB(240, 185, 130))
					Session.resetCharacterAndWait()
					if Config.isRunning then task.wait(Config.REQUEST_DELAY) end
				end
			end

			if Config.isRunning then
				if Config.ENABLE_AUTO_HOP and (os.clock() - serverStartTime) >= Config.SERVER_HOP_INTERVAL then
					if not Session.isTradeWindowOpen() and not Config.isManagingTrade then
						Hop.hopToAnotherServer()
						serverStartTime = os.clock()
						continue
					end
				end
				UI.StatusLabel.Text = string.format("Круг #%d завершён — делаю ресет от бага запросов...", roundNum)
				UI.writeLog(string.format("Круг #%d завершён — сбрасываю персонажа и жду возрождения.", roundNum), Config.LINORIA.DimFontColor)
				local endUI = Session.getGameUI()
				if endUI and Session.isSendingReq(endUI) then
					Session.forceCancelPendingRequest(endUI)
				end
				Session.resetCharacterAndWait()
				if Config.isRunning then
					task.wait(Config.ROUND_COOLDOWN)
				end
			end
		end

		Config.isActivelySending = false
	end

	return Main
end

return makeMain
