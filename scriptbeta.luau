local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local BOOTSTRAP_URL = "https://raw.githubusercontent.com/sodjrhjso3938/Trade-nn2/refs/heads/main/modules/bootstrap.lua"
local SCRIPT_RUNNING_FLAG = "AutoTradeHelper_Running"
local LOADER_RUNNING_FLAG = "AutoTradeHelper_LoaderRunning"
local MAIN_GUI_NAME = "AutoTradeScannerMenu"

local function isMobile()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function getFlagStore()
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" then return env end
	end
	return _G
end

local function isLoaderAlreadyRunning()
	return getFlagStore()[LOADER_RUNNING_FLAG] == true
end

local function setLoaderRunning(state)
	getFlagStore()[LOADER_RUNNING_FLAG] = state
end

local function isScriptAlreadyRunning()
	local store = getFlagStore()
	if store[SCRIPT_RUNNING_FLAG] ~= true then return false end
	if not PlayerGui:FindFirstChild(MAIN_GUI_NAME) then
		store[SCRIPT_RUNNING_FLAG] = false
		return false
	end
	return true
end

local function setScriptRunning(state)
	getFlagStore()[SCRIPT_RUNNING_FLAG] = state
end

local function showErrorPopup(titleText, bodyText)
	local gui = Instance.new("ScreenGui")
	gui.Name = "LoaderErrorPopup"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 10000
	gui.Parent = PlayerGui
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 320, 0, 130)
	frame.Position = UDim2.new(0.5, -160, 0.5, -65)
	frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	frame.BorderSizePixel = 1
	frame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	frame.Parent = gui
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 22)
	title.Position = UDim2.new(0, 10, 0, 8)
	title.BackgroundTransparency = 1
	title.Text = titleText
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.Code
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = frame
	local body = Instance.new("TextLabel")
	body.Size = UDim2.new(1, -20, 0, 50)
	body.Position = UDim2.new(0, 10, 0, 34)
	body.BackgroundTransparency = 1
	body.Text = bodyText
	body.TextColor3 = Color3.fromRGB(175, 175, 175)
	body.Font = Enum.Font.Code
	body.TextSize = 12
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.Parent = frame
	local okBtn = Instance.new("TextButton")
	okBtn.Size = UDim2.new(0, 80, 0, 24)
	okBtn.Position = UDim2.new(1, -90, 1, -32)
	okBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 28)
	okBtn.BorderSizePixel = 1
	okBtn.BorderColor3 = Color3.fromRGB(115, 70, 225)
	okBtn.Text = "OK"
	okBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	okBtn.Font = Enum.Font.Code
	okBtn.TextSize = 12
	okBtn.Parent = frame
	okBtn.MouseButton1Click:Connect(function() gui:Destroy() end)
end

local function startLoader()
	if isLoaderAlreadyRunning() then
		showErrorPopup("Error", "Loader is already running.")
		return
	end
	if isMobile() then
		showErrorPopup("Error", "Script is not supported on mobile devices.")
		return
	end
	if isScriptAlreadyRunning() then
		showErrorPopup("Error", "Script is already running.")
		return
	end
	setLoaderRunning(true)
	setScriptRunning(true)

	local ok, err = pcall(function()
		local src = game:HttpGet(BOOTSTRAP_URL)
		local fn, compileErr = loadstring(src, "@Bootstrap")
		if not fn then error("Compile error: " .. tostring(compileErr)) end
		fn()
	end)

	setLoaderRunning(false)
	if not ok then
		setScriptRunning(false)
		showErrorPopup("Error", "Failed to load script: " .. tostring(err))
	end
end

startLoader()
