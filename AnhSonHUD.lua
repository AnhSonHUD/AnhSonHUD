local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- Chuẩn hóa cấu hình từ getgenv().Configs (No Key mặc định)
local RawCfg = getgenv().Configs or {}
if type(RawCfg.Quest) == "table" and RawCfg.Quest["Pull Lever"] == nil and RawCfg.Quest["Pull Lerver"] ~= nil then
	RawCfg.Quest["Pull Lever"] = RawCfg.Quest["Pull Lerver"]
end

_G.HubConfig = {
	BypassKey = true,
	AutoFarm = RawCfg["Auto Farm"] ~= false,
	AutoQuest = RawCfg["Auto Quest"] ~= false,
	BringMob = RawCfg["Bring Mob"] ~= false,
	AutoStats = RawCfg["Auto Stats"] ~= false,
	AutoBuso = RawCfg["Auto Buso"] ~= false,
	AntiAFK = RawCfg["Anti AFK & Pace Guard"] ~= false,
	AutoActiveRaceV4 = RawCfg["Auto Active Race V4"] == true,
	GetMelee = RawCfg.GetMelee ~= false,
	AutoLoad = RawCfg["Auto Load"] ~= false,
	HopFruits = RawCfg["Hop Fruits"] == true,
	TweenSpeed = 290,
	FarmDistance = tonumber(RawCfg["Farm Distance"]) or 8,
	BringRadius = tonumber(RawCfg["Bring Radius"]) or 250,
	SelectedWeapon = tostring(RawCfg["Weapon Mode"] or "Melee"),
	SelectedStat = tostring(RawCfg["Stat Target"] or "Melee"),
	TargetFilter = tostring(RawCfg["Target Filter"] or ""),
	FpsLimit = tonumber(RawCfg["FPS Limit"]) or 60,
	BoostFps = RawCfg["Boost FPS"] == true,
	SwordList = type(RawCfg.Sword) == "table" and RawCfg.Sword or {},
	GunList = type(RawCfg.Gun) == "table" and RawCfg.Gun or {},
}

getgenv().Configs = RawCfg
getgenv().Configs["Bypass Key"] = true

-- Tự đăng ký queue_on_teleport nếu executor hỗ trợ và đã có mã nguồn hoặc link raw
local RAW_URL = "https://raw.githubusercontent.com/nickfree2026-hub/AnhSonHUD/refs/heads/main/AnhSonHUD.lua"
if _G.HubConfig.AutoLoad then
	pcall(function()
		local queueFn = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
		if type(queueFn) == "function" then
			local srcToQueue = type(getgenv().AnhSonHudSource) == "string" and #getgenv().AnhSonHudSource > 0 and getgenv().AnhSonHudSource or nil
			if srcToQueue then
				local encoded = string.format("%q", srcToQueue)
				queueFn("loadstring(" .. encoded .. ")()")
			else
				queueFn('loadstring(game:HttpGet("' .. RAW_URL .. '"))()')
			end
		end
	end)
end

local State = {
	Status = "Auto Ready",
	IsBusy = false,
	ActiveTween = nil,
}

-- Helper lấy Character, Humanoid và HumanoidRootPart an toàn sau mỗi lần hồi sinh
local function getCharacterData()
	local char = LocalPlayer.Character
	if not char then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp then
		return char, nil, nil
	end
	return char, hum, hrp
end

local function invokeCommF(...)
	local args = { ... }
	local ok, result = pcall(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF and commF:IsA("RemoteFunction") then
			return commF:InvokeServer(unpack(args))
		end
	end)
	return ok and result or nil
end

local function isFruitTool(tool)
	if not tool or not tool:IsA("Tool") then
		return false
	end
	if tool.ToolTip == "Blox Fruit" then
		return true
	end
	return string.find(string.lower(tool.Name), "fruit", 1, true) ~= nil
end

local function equipWeapon(mode)
	pcall(function()
		local char, hum = getCharacterData()
		if not char or not hum then
			return
		end
		local equipped = char:FindFirstChildOfClass("Tool")
		if equipped and isFruitTool(equipped) then
			hum:UnequipTools()
			equipped = nil
		end

		local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
		if not backpack then
			return
		end

		local function tryFromList(list)
			for _, itemName in ipairs(list) do
				if char:FindFirstChild(itemName) then
					return true
				end
				local found = backpack:FindFirstChild(itemName)
				if found and found:IsA("Tool") and not isFruitTool(found) then
					hum:EquipTool(found)
					return true
				end
			end
			return false
		end

		if mode == "Sword" and tryFromList(_G.HubConfig.SwordList) then
			return
		elseif mode == "Gun" and tryFromList(_G.HubConfig.GunList) then
			return
		end

		if equipped and not isFruitTool(equipped) then
			return
		end

		for _, tool in ipairs(backpack:GetChildren()) do
			if tool:IsA("Tool") and not isFruitTool(tool) then
				if _G.HubConfig.GetMelee ~= false or tool.ToolTip ~= "Melee" then
					hum:EquipTool(tool)
					return
				end
			end
		end
	end)
end

-- Di chuyển mượt theo khoảng cách bằng TweenService
local function tweenTo(targetCFrame, speed)
	local ok = pcall(function()
		local _, hum, hrp = getCharacterData()
		if not hum or not hrp then
			return
		end
		if State.ActiveTween then
			State.ActiveTween:Cancel()
			State.ActiveTween = nil
		end

		local dist = (hrp.Position - targetCFrame.Position).Magnitude
		if dist <= 3 then
			hrp.CFrame = targetCFrame
			return
		end

		local actualSpeed = math.max(tonumber(speed) or _G.HubConfig.TweenSpeed or 290, 60)
		local duration = math.clamp(dist / actualSpeed, 0.05, 8)
		local info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
		local tween = TweenService:Create(hrp, info, { CFrame = targetCFrame })
		State.ActiveTween = tween
		tween:Play()
		tween.Completed:Wait()
		if State.ActiveTween == tween then
			State.ActiveTween = nil
		end
	end)
	return ok
end

-- Noclip tạm thời khi đang auto farm để giảm kẹt vật cản
RunService.Stepped:Connect(function()
	local char, hum = getCharacterData()
	if not char or not hum then
		return
	end
	if _G.HubConfig.AutoFarm or State.IsBusy then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
			end
		end
	end
end)

local function ensureBuso()
	if not _G.HubConfig.AutoBuso then
		return
	end
	pcall(function()
		local char = LocalPlayer.Character
		if char and not char:FindFirstChild("HasBuso") then
			invokeCommF("Buso")
		end
	end)
end

local function applyAutoStats()
	if not _G.HubConfig.AutoStats then
		return
	end
	pcall(function()
		local data = LocalPlayer:FindFirstChild("Data")
		local points = data and data:FindFirstChild("Points")
		if points and tonumber(points.Value) and points.Value > 0 then
			local statMap = {
				Melee = "Melee",
				Defense = "Defense",
				Sword = "Sword",
				Gun = "Gun",
				["Demon Fruit"] = "Demon Fruit",
			}
			local targetStat = statMap[_G.HubConfig.SelectedStat] or "Melee"
			invokeCommF("AddPoint", targetStat, math.min(points.Value, 10))
		end
	end)
end

local function triggerRaceV4()
	if not _G.HubConfig.AutoActiveRaceV4 then
		return
	end
	pcall(function()
		local char = LocalPlayer.Character
		if not char then
			return
		end
		local awk = char:FindFirstChild("Awakening") or LocalPlayer:FindFirstChild("Awakening")
		if awk and awk:IsA("BoolValue") and awk.Value == false then
			invokeCommF("ActivateAbility")
		end
	end)
end

local function findNearestEnemy()
	local _, _, hrp = getCharacterData()
	if not hrp then
		return nil, nil
	end
	local enemiesFolder = Workspace:FindFirstChild("Enemies")
	if not enemiesFolder then
		return nil, nil
	end

	local filter = string.lower(string.match(_G.HubConfig.TargetFilter or "", "^%s*(.-)%s*$") or "")
	local bestMob, bestRoot, bestDist = nil, nil, math.huge

	for _, mob in ipairs(enemiesFolder:GetChildren()) do
		if filter == "" or string.find(string.lower(mob.Name), filter, 1, true) then
			local mHum = mob:FindFirstChildOfClass("Humanoid")
			local mRoot = mob:FindFirstChild("HumanoidRootPart")
			if mHum and mHum.Health > 0 and mRoot then
				local dist = (mRoot.Position - hrp.Position).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestMob = mob
					bestRoot = mRoot
				end
			end
		end
	end

	return bestMob, bestRoot
end

local function bringMobsAround(centerRoot)
	if not _G.HubConfig.BringMob or not centerRoot then
		return
	end
	pcall(function()
		local enemiesFolder = Workspace:FindFirstChild("Enemies")
		if not enemiesFolder then
			return
		end
		local radius = _G.HubConfig.BringRadius or 250
		local filter = string.lower(string.match(_G.HubConfig.TargetFilter or "", "^%s*(.-)%s*$") or "")

		for _, mob in ipairs(enemiesFolder:GetChildren()) do
			if mob.Parent == enemiesFolder and (filter == "" or string.find(string.lower(mob.Name), filter, 1, true)) then
				local mHum = mob:FindFirstChildOfClass("Humanoid")
				local mRoot = mob:FindFirstChild("HumanoidRootPart")
				if mHum and mHum.Health > 0 and mRoot and mRoot ~= centerRoot then
					local dist = (mRoot.Position - centerRoot.Position).Magnitude
					if dist <= radius then
						mRoot.CanCollide = false
						mRoot.CFrame = centerRoot.CFrame * CFrame.new(math.random(-3, 3), 0, math.random(-3, 3))
					end
				end
			end
		end
	end)
end

local function attackClick()
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton1(Vector2.new(0, 0), Workspace.CurrentCamera)
	end)
end

local function applyPerformance()
	pcall(function()
		if setfpscap and _G.HubConfig.FpsLimit and _G.HubConfig.FpsLimit > 0 then
			setfpscap(_G.HubConfig.FpsLimit)
		end
		if _G.HubConfig.BoostFps then
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj:IsA("BasePart") then
					obj.Material = Enum.Material.SmoothPlastic
					obj.Reflectance = 0
				elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
					obj.Enabled = false
				end
			end
		end
	end)
end

-- GUI gọn chỉ hiển thị trạng thái tự động và bật/tắt bằng phím Ctrl
local function createHubGui()
	pcall(function()
		local parentGui = (pcall(function() return CoreGui end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")
		local old = parentGui:FindFirstChild("AnhSonHubGui")
		if old then
			old:Destroy()
		end

		local gui = Instance.new("ScreenGui")
		gui.Name = "AnhSonHubGui"
		gui.ResetOnSpawn = false
		gui.Parent = parentGui

		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(0, 220, 0, 30)
		bar.Position = UDim2.new(0.5, -110, 0, 10)
		bar.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
		bar.BorderSizePixel = 0
		bar.Parent = gui
		Instance.new("UICner", bar) -- sửa tên bên dưới thành UICorner
		bar:FindFirstChildOfClass("UICorner"):Destroy()
		Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 10)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -16, 1, 0)
		title.Position = UDim2.new(0, 8, 0, 0)
		title.BackgroundTransparency = 1
		title.Text = "ANH SON HUB | Auto"
		title.TextColor3 = Color3.fromRGB(255, 215, 70)
		title.Font = Enum.Font.GothamBold
		title.TextSize = 11
		title.TextXAlignment = Enum.TextXAlignment.Center
		title.Parent = bar

		UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.RightControl then
				bar.Visible = not bar.Visible
			end
		end)

		task.spawn(function()
			while gui.Parent do
				task.wait(0.5)
				title.Text = "ANH SON HUB | " .. tostring(State.Status)
			end
		end)
	end)
end

-- Khởi tạo giao diện và các vòng lặp chạy tự động độc lập
createHubGui()
applyPerformance()

LocalPlayer.Idled:Connect(function()
	if _G.HubConfig.AntiAFK then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new(0, 0), Workspace.CurrentCamera)
		end)
	end
end)

LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.8)
	State.ActiveTween = nil
	State.IsBusy = false
	ensureBuso()
end)

-- Luồng 1: Auto Farm + Bring Mob + Attack (chạy tự động khi bật trong Configs)
task.spawn(function()
	while true do
		task.wait(0.25)
		if _G.HubConfig.AutoFarm and not State.IsBusy then
			pcall(function()
				local char, hum, hrp = getCharacterData()
				if not char or not hum or not hrp then
					State.Status = "Waiting Character"
					return
				end

				ensureBuso()
				triggerRaceV4()

				local mob, mobRoot = findNearestEnemy()
				if not mob or not mobRoot then
					State.Status = "No Target"
					return
