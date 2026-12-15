local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- Chuẩn hóa cấu hình từ getgenv().Configs (No Key mặc định)
local RawCfg = getgenv().Configs or {}
if type(RawCfg.Quest) == "table" and RawCfg.Quest["Pull Lever"] == nil and RawCfg.Quest["Pull Lerver"] ~= nil then
	RawCfg.Quest["Pull Lever"] = RawCfg.Quest["Pull Lerver"]
end

local HopNearCfg = type(RawCfg["Hop Near"]) == "table" and RawCfg["Hop Near"] or {}
local WebhookCfg = type(RawCfg["Webhook"]) == "table" and RawCfg["Webhook"] or {}

_G.HubConfig = {
	BypassKey = true,
	AutoFarm = RawCfg["Auto Farm"] ~= false,
	AutoQuest = RawCfg["Auto Quest"] ~= false,
	AutoChest = RawCfg["Auto Chest"] ~= false,
	BringMob = RawCfg["Bring Mob"] ~= false,
	AutoStats = RawCfg["Auto Stats"] ~= false,
	SmartWeapon = RawCfg["Smart Weapon"] ~= false,
	AutoBuso = RawCfg["Auto Buso"] ~= false,
	AntiAFK = RawCfg["Anti AFK & Pace Guard"] ~= false,
	AutoActiveRaceV4 = RawCfg["Auto Active Race V4"] == true,
	GetMelee = RawCfg.GetMelee ~= false,
	AutoLoad = RawCfg["Auto Load"] ~= false,
	HopFruits = RawCfg["Hop Fruits"] == true,
	HopNearEnabled = HopNearCfg.Enabled == true,
	HopNearDistance = tonumber(HopNearCfg.Distance) or 500,
	HopNoTarget = RawCfg["Hop No Target"] == true,
	NoTargetHopDelay = math.max(tonumber(RawCfg["No Target Hop Delay"]) or 25, 10),
	WebhookUrl = tostring(WebhookCfg.URL or ""),
	WebhookInterval = math.max(tonumber(WebhookCfg.Interval) or 300, 30),
	TweenSpeed = tonumber(RawCfg["Tween Speed"]) or 295,
	FarmDistance = tonumber(RawCfg["Farm Distance"]) or 8,
	BringRadius = tonumber(RawCfg["Bring Radius"]) or 250,
	SelectedWeapon = tostring(RawCfg["Weapon Mode"] or "Melee"),
	SelectedStat = tostring(RawCfg["Stat Target"] or "Melee"),
	TargetMode = tostring(RawCfg["Target Mode"] or "All"),
	TargetFilter = tostring(RawCfg["Target Filter"] or ""),
	FpsLimit = tonumber(RawCfg["FPS Limit"]) or 60,
	BoostFps = RawCfg["Boost FPS"] == true,
	SwordList = type(RawCfg.Sword) == "table" and RawCfg.Sword or {},
	GunList = type(RawCfg.Gun) == "table" and RawCfg.Gun or {},
}

getgenv().Configs = RawCfg
getgenv().Configs["Bypass Key"] = true

-- Tự đăng ký queue_on_teleport nếu executor hỗ trợ
local RAW_URL = "https://raw.githubusercontent.com/nickfree2026-hub/AnhSonHUD/refs/heads/main/AnhSonHUD.lua"
if _G.HubConfig.AutoLoad then
	pcall(function()
		local queueFn = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
		if type(queueFn) == "function" then
			local srcToQueue = type(getgenv().AnhSonHudSource) == "string" and #getgenv().AnhSonHudSource > 0 and getgenv().AnhSonHudSource or nil
			if srcToQueue then
				queueFn("loadstring(" .. string.format("%q", srcToQueue) .. ")()")
			else
				queueFn('loadstring(game:HttpGet("' .. RAW_URL .. '"))()')
			end
		end
	end)
end

local State = {
	Status = "Kaitun Ready",
	IsBusy = false,
	ActiveTween = nil,
	LastHopTime = 0,
	NoTargetSince = nil,
}

local PLACE_TO_SEA = {
	[2753915549] = 1,
	[4442272183] = 2,
	[7449423635] = 3,
}

local function getPlayerLevel()
	local ok, lvl = pcall(function()
		local data = LocalPlayer:FindFirstChild("Data")
		local levelVal = data and data:FindFirstChild("Level")
		return levelVal and tonumber(levelVal.Value) or 1
	end)
	return (ok and lvl and lvl > 0) and lvl or 1
end

local function getPlayerBeli()
	local ok, beli = pcall(function()
		local data = LocalPlayer:FindFirstChild("Data")
		local beliVal = data and data:FindFirstChild("Beli")
		return beliVal and tonumber(beliVal.Value) or 0
	end)
	return ok and beli or 0
end

local function getCurrentSea()
	if PLACE_TO_SEA[game.PlaceId] then
		return PLACE_TO_SEA[game.PlaceId]
	end
	local lvl = getPlayerLevel()
	if lvl >= 1500 then
		return 3
	elseif lvl >= 700 then
		return 2
	end
	return 1
end

-- Bảng nhiệm vụ mở rộng theo Sea & Level
local QUEST_TABLE = {
	[1] = {
		{ MinLevel = 1, QuestName = "BanditQuest1", QuestId = 1, MobName = "Bandit", NpcPos = Vector3.new(1059, 17, 1544), MobPos = Vector3.new(1145, 17, 1635) },
		{ MinLevel = 10, QuestName = "JungleQuest", QuestId = 1, MobName = "Monkey", NpcPos = Vector3.new(-1598, 36, 153), MobPos = Vector3.new(-1490, 23, 125) },
		{ MinLevel = 15, QuestName = "JungleQuest", QuestId = 2, MobName = "Gorilla", NpcPos = Vector3.new(-1598, 36, 153), MobPos = Vector3.new(-1237, 6, -486) },
		{ MinLevel = 30, QuestName = "BuggyQuest1", QuestId = 1, MobName = "Pirate", NpcPos = Vector3.new(-1141, 4, 3828), MobPos = Vector3.new(-1219, 4, 3915) },
		{ MinLevel = 40, QuestName = "BuggyQuest1", QuestId = 2, MobName = "Brute", NpcPos = Vector3.new(-1141, 4, 3828), MobPos = Vector3.new(-1145, 15, 4295) },
		{ MinLevel = 60, QuestName = "DesertQuest", QuestId = 1, MobName = "Desert Bandit", NpcPos = Vector3.new(894, 6, 4390), MobPos = Vector3.new(932, 6, 4484) },
		{ MinLevel = 75, QuestName = "DesertQuest", QuestId = 2, MobName = "Desert Officer", NpcPos = Vector3.new(894, 6, 4390), MobPos = Vector3.new(1572, 10, 4373) },
		{ MinLevel = 90, QuestName = "SnowQuest", QuestId = 1, MobName = "Snow Bandit", NpcPos = Vector3.new(1389, 87, -1298), MobPos = Vector3.new(1354, 87, -1410) },
		{ MinLevel = 100, QuestName = "SnowQuest", QuestId = 2, MobName = "Snowman", NpcPos = Vector3.new(1389, 87, -1298), MobPos = Vector3.new(1201, 145, -1490) },
		{ MinLevel = 120, QuestName = "MarineQuest2", QuestId = 1, MobName = "Marine Lieutenant", NpcPos = Vector3.new(-5039, 29, 4326), MobPos = Vector3.new(-4930, 22, 4285) },
		{ MinLevel = 150, QuestName = "SkyQuest", QuestId = 1, MobName = "Sky Bandit", NpcPos = Vector3.new(-4841, 718, -2621), MobPos = Vector3.new(-4955, 295, -2890) },
		{ MinLevel = 190, QuestName = "PrisonerQuest", QuestId = 1, MobName = "Prisoner", NpcPos = Vector3.new(4875, 6, 736), MobPos = Vector3.new(5308, 1, 474) },
		{ MinLevel = 250, QuestName = "ColosseumQuest", QuestId = 1, MobName = "Toga Warrior", NpcPos = Vector3.new(-1580, 7, -2986), MobPos = Vector3.new(-1823, 8, -2796) },
		{ MinLevel = 300, QuestName = "MagmaQuest", QuestId = 1, MobName = "Military Soldier", NpcPos = Vector3.new(-5313, 12, 8515), MobPos = Vector3.new(-5411, 11, 8454) },
		{ MinLevel = 375, QuestName = "FishmanQuest", QuestId = 1, MobName = "Fishman Warrior", NpcPos = Vector3.new(61122, 18, 1569), MobPos = Vector3.new(60878, 19, 1543) },
		{ MinLevel = 450, QuestName = "SkyExp1Quest", QuestId = 1, MobName = "God's Guard", NpcPos = Vector3.new(-4721, 846, -1951), MobPos = Vector3.new(-4716, 846, -1933) },
		{ MinLevel = 625, QuestName = "FountainQuest", QuestId = 1, MobName = "Galley Pirate", NpcPos = Vector3.new(5258, 39, 4050), MobPos = Vector3.new(5551, 4, 4131) },
	},
	[2] = {
		{ MinLevel = 700, QuestName = "Area1Quest", QuestId = 1, MobName = "Raider", NpcPos = Vector3.new(-427, 73, 1836), MobPos = Vector3.new(-746, 39, 2345) },
		{ MinLevel = 725, QuestName = "Area1Quest", QuestId = 2, MobName = "Mercenary", NpcPos = Vector3.new(-427, 73, 1836), MobPos = Vector3.new(-975, 73, 1455) },
		{ MinLevel = 775, QuestName = "Area2Quest", QuestId = 1, MobName = "Swan Pirate", NpcPos = Vector3.new(638, 73, 918), MobPos = Vector3.new(878, 122, 1235) },
		{ MinLevel = 875, QuestName = "MarineQuest3", QuestId = 1, MobName = "Marine Captain", NpcPos = Vector3.new(-2441, 73, -3217), MobPos = Vector3.new(-1869, 73, -3319) },
		{ MinLevel = 950, QuestName = "ZombieQuest", QuestId = 1, MobName = "Zombie", NpcPos = Vector3.new(-5497, 48, -795), MobPos = Vector3.new(-5657, 48, -923) },
		{ MinLevel = 1050, QuestName = "SnowMountainQuest", QuestId = 1, MobName = "Snow Trooper", NpcPos = Vector3.new(605, 401, -5370), MobPos = Vector3.new(549, 401, -5275) },
		{ MinLevel = 1150, QuestName = "HotAndColdQuest", QuestId = 1, MobName = "Lab Subordinate", NpcPos = Vector3.new(-6078, 16, -2816), MobPos = Vector3.new(-5782, 42, -2825) },
		{ MinLevel = 1250, QuestName = "HotAndColdQuest", QuestId = 2, MobName = "Horned Warrior", NpcPos = Vector3.new(-6078, 16, -2816), MobPos = Vector3.new(-6340, 16, -5710) },
		{ MinLevel = 1350, QuestName = "FrostQuest", QuestId = 1, MobName = "Arctic Warrior", NpcPos = Vector3.new(5668, 28, -6484), MobPos = Vector3.new(5966, 28, -6179) },
		{ MinLevel = 1425, QuestName = "ForgottenQuest", QuestId = 1, MobName = "Sea Soldier", NpcPos = Vector3.new(-3052, 240, -10145), MobPos = Vector3.new(-3037, 240, -9863) },
	},
	[3] = {
		{ MinLevel = 1500, QuestName = "PiratePortQuest", QuestId = 1, MobName = "Pirate Millionaire", NpcPos = Vector3.new(-290, 44, 5581), MobPos = Vector3.new(-245, 44, 5545) },
		{ MinLevel = 1575, QuestName = "AmazonQuest", QuestId = 1, MobName = "Dragon Crew Warrior", NpcPos = Vector3.new(5833, 51, -1105), MobPos = Vector3.new(6141, 51, -1340) },
		{ MinLevel = 1700, QuestName = "MarineTreeQuest", QuestId = 1, MobName = "Marine Commodore", NpcPos = Vector3.new(2179, 29, -6740), MobPos = Vector3.new(2286, 73, -7159) },
		{ MinLevel = 1775, QuestName = "DeepForestIsland", QuestId = 1, MobName = "Fishman Raider", NpcPos = Vector3.new(-10582, 332, -8758), MobPos = Vector3.new(-10407, 332, -9415) },
		{ MinLevel = 1900, QuestName = "DeepForestIsland2", QuestId = 1, MobName = "Forest Pirate", NpcPos = Vector3.new(-13234, 332, -7625), MobPos = Vector3.new(-13274, 332, -7769) },
		{ MinLevel = 2075, QuestName = "CakeQuest1", QuestId = 1, MobName = "Cookie Crafter", NpcPos = Vector3.new(-2021, 38, -12028), MobPos = Vector3.new(-2376, 38, -12125) },
		{ MinLevel = 2200, QuestName = "CakeQuest2", QuestId = 1, MobName = "Baking Staff", NpcPos = Vector3.new(-1928, 38, -12840), MobPos = Vector3.new(-1887, 38, -12998) },
		{ MinLevel = 2300, QuestName = "ChocQuest1", QuestId = 1, MobName = "Candy Rebel", NpcPos = Vector3.new(148, 25, -12775), MobPos = Vector3.new(123, 25, -13022) },
		{ MinLevel = 2450, QuestName = "TikiQuest1", QuestId = 1, MobName = "Isle Outlaw", NpcPos = Vector3.new(-16549, 56, -172), MobPos = Vector3.new(-16440, 56, -220) },
	},
}

local function pickBestQuest(sea, level)
	local list = QUEST_TABLE[sea]
	if type(list) ~= "table" then
		return nil
	end
	local chosen = nil
	for _, entry in ipairs(list) do
		if level >= entry.MinLevel then
			chosen = entry
		else
			break
		end
	end
	return chosen
end

local function hasActiveQuest()
	local ok, result = pcall(function()
		local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
		local mainGui = playerGui and playerGui:FindFirstChild("Main")
		local questFrame = mainGui and mainGui:FindFirstChild("Quest")
		return questFrame and questFrame.Visible or false
	end)
	return ok and result == true
end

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

local function hasToolInList(char, backpack, list)
	for _, itemName in ipairs(list) do
		if char and char:FindFirstChild(itemName) then
			return true
		end
		if backpack and backpack:FindFirstChild(itemName) then
			return true
		end
	end
	return false
end

local function equipWeapon(mode, isBoss)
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

		local desiredMode = mode
		if _G.HubConfig.SmartWeapon then
			if mode == "Sword" and not hasToolInList(char, backpack, _G.HubConfig.SwordList) then
				desiredMode = "Melee"
			elseif mode == "Gun" and not hasToolInList(char, backpack, _G.HubConfig.GunList) then
				desiredMode = "Melee"
			elseif isBoss and mode == "Gun" and not hasToolInList(char, backpack, _G.HubConfig.GunList) then
				desiredMode = "Melee"
			end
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

		if desiredMode == "Sword" and tryFromList(_G.HubConfig.SwordList) then
			return
		elseif desiredMode == "Gun" and tryFromList(_G.HubConfig.GunList) then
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

		local actualSpeed = math.max(tonumber(speed) or _G.HubConfig.TweenSpeed or 295, 60)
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

local function resolveStatTarget()
	local statMap = {
		Melee = "Melee",
		Defense = "Defense",
		Sword = "Sword",
		Gun = "Gun",
		["Demon Fruit"] = "Demon Fruit",
	}
	local chosen = statMap[_G.HubConfig.SelectedStat] or "Melee"
	if _G.HubConfig.SmartWeapon then
		if _G.HubConfig.SelectedWeapon == "Sword" and not statMap[_G.HubConfig.SelectedStat] then
			chosen = "Sword"
		elseif _G.HubConfig.SelectedWeapon == "Gun" and not statMap[_G.HubConfig.SelectedStat] then
			chosen = "Gun"
		end
	end
	return chosen
end

local function applyAutoStats()
	if not _G.HubConfig.AutoStats then
		return
	end
	pcall(function()
		local data = LocalPlayer:FindFirstChild("Data")
		local points = data and data:FindFirstChild("Points")
		if points and tonumber(points.Value) and points.Value > 0 then
			invokeCommF("AddPoint", resolveStatTarget(), math.min(points.Value, 10))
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

-- Nhặt rương gần khi đang di chuyển/rảnh
local function tryCollectChest()
	if not _G.HubConfig.AutoChest then
		return false
	end
	local _, _, hrp = getCharacterData()
	if not hrp then
		return false
	end

	local nearestPart, nearestDist = nil, 240
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and string.find(string.lower(obj.Name), "chest", 1, true) and obj.Transparency < 1 then
			local dist = (obj.Position - hrp.Position).Magnitude
			if dist < nearestDist then
				nearestDist = dist
				nearestPart = obj
			end
		end
	end

	if nearestPart then
		State.Status = "Collecting Chest"
		State.IsBusy = true
		tweenTo(nearestPart.CFrame + Vector3.new(0, 2, 0), _G.HubConfig.TweenSpeed)
		State.IsBusy = false
		return true
	end
	return false
end

local function findDroppedFruit()
	local _, _, hrp = getCharacterData()
	if not hrp then
		return nil, nil
	end
	for _, obj in ipairs(Workspace:GetChildren()) do
		if obj:IsA("Tool") and isFruitTool(obj) then
			local handle = obj:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				return obj, handle
			end
		end
	end
	return nil, nil
end

local function tryCollectFruit()
	if not _G.HubConfig.HopFruits then
		return false
	end
	local fruit, handle = findDroppedFruit()
	if not fruit or not handle then
		return false
	end
	State.Status = "Collecting: " .. fruit.Name
	State.IsBusy = true
	tweenTo(handle.CFrame + Vector3.new(0, 2, 0), _G.HubConfig.TweenSpeed)
	State.IsBusy = false
	return true
end

local function hopServer(reasonText)
	if os.clock() - State.LastHopTime < 15 then
		return false
	end
	State.LastHopTime = os.clock()
	State.Status = reasonText or "Hopping Server"
	pcall(function()
		TeleportService:Teleport(game.PlaceId, LocalPlayer)
	end)
	return true
end

local function tryHopNearServer()
	if not _G.HubConfig.HopNearEnabled then
		return false
	end
	local _, _, hrp = getCharacterData()
	if not hrp then
		return false
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local otherRoot = plr.Character:FindFirstChild("HumanoidRootPart")
			if otherRoot and (otherRoot.Position - hrp.Position).Magnitude <= _G.HubConfig.HopNearDistance then
				return hopServer("Hopping (Player Near)")
			end
		end
	end
	return false
end

local function isBossEnemy(mob, hum)
	local lower = string.lower(mob.Name)
	local keywords = { "boss", "admiral", "king", "queen", "prince", "lord", "warden", "swan", "rip_indra", "keeper", "tyrant" }
	for _, kw in ipairs(keywords) do
		if string.find(lower, kw, 1, true) then
			return true
		end
	end
	if hum and hum.MaxHealth >= 15000 then
		return true
	end
	return false
end

local function matchesTargetCriteria(mob, hum, requiredName)
	if not mob or not hum or hum.Health <= 0 then
		return false
	end
	local lowerName = string.lower(mob.Name)

	if requiredName and requiredName ~= "" then
		local reqLower = string.lower(requiredName)
		if not string.find(lowerName, reqLower, 1, true) then
			return false
		end
	end

	local isBoss = isBossEnemy(mob, hum)
	if _G.HubConfig.TargetMode == "BossOnly" and not isBoss then
		return false
	elseif _G.HubConfig.TargetMode == "NormalOnly" and isBoss then
		return false
	end

	local filter = string.lower(string.match(_G.HubConfig.TargetFilter or "", "^%s*(.-)%s*$") or "")
	if filter ~= "" and not string.find(lowerName, filter, 1, true) then
		return false
	end

	return true
end

local function findBestEnemy(requiredName)
	local _, _, hrp = getCharacterData()
	if not hrp then
		return nil, nil
	end
	local enemiesFolder = Workspace:FindFirstChild("Enemies")
	if not enemiesFolder then
		return nil, nil
	end

	local bestMob, bestRoot, bestScore = nil, nil, math.huge

	for _, mob in ipairs(enemiesFolder:GetChildren()) do
		local mHum = mob:FindFirstChildOfClass("Humanoid")
		local mRoot = mob:FindFirstChild("HumanoidRootPart")
		if mRoot and matchesTargetCriteria(mob, mHum, requiredName) then
			local dist = (mRoot.Position - hrp.Position).Magnitude
			local bossBonus = (isBossEnemy(mob, mHum) and _G.HubConfig.TargetMode ~= "NormalOnly") and -120 or 0
			local score = dist + bossBonus
			if score < bestScore then
				bestScore = score
				bestMob = mob
				bestRoot = mRoot
			end
		end
	end

	return bestMob, bestRoot
end

local function bringMobsAround(centerRoot, requiredName)
	if not _G.HubConfig.BringMob or not centerRoot then
		return
	end
	pcall(function()
		local enemiesFolder = Workspace:FindFirstChild("Enemies")
		if not enemiesFolder then
			return
		end
		local radius = _G.HubConfig.BringRadius or 250

		for _, mob in ipairs(enemiesFolder:GetChildren()) do
			if mob.Parent == enemiesFolder then
				local mHum = mob:FindFirstChildOfClass("Humanoid")
				local mRoot = mob:FindFirstChild("HumanoidRootPart")
				if mRoot and mRoot ~= centerRoot and not isBossEnemy(mob, mHum) and matchesTargetCriteria(mob, mHum, requiredName) then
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

local function handleAutoQuest(sea, level)
	if not _G.HubConfig.AutoQuest then
		return nil
	end
	local questInfo = pickBestQuest(sea, level)
	if not questInfo then
		return nil
	end
	if not hasActiveQuest() then
		local _, _, hrp = getCharacterData()
		if not hrp then
			return questInfo
		end
		if questInfo.NpcPos and (hrp.Position - questInfo.NpcPos).Magnitude > 12 then
			State.Status = "Quest NPC: " .. questInfo.MobName
			State.IsBusy = true
			tweenTo(CFrame.new(questInfo.NpcPos + Vector3.new(0, 3, 0)), _G.HubConfig.TweenSpeed)
			State.IsBusy = false
		end
		invokeCommF("StartQuest", questInfo.QuestName, questInfo.QuestId)
		task.wait(0.25)
	end
	return questInfo
end

local function attackClick()
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton1(Vector2.new(0, 0), Workspace.CurrentCamera)
	end)
end

local function sendWebhookReport()
	local url = _G.HubConfig.WebhookUrl
	if type(url) ~= "string" or url == "" then
		return
	end
	local reqFn = (syn and syn.request) or (http and http.request) or request or http_request
	if type(reqFn) ~= "function" then
		return
	end
	pcall(function()
		local payload = {
			content = string.format(
				"**ANH SON HUB** | `%s` | Sea %d | Lv.%d | Beli: %d | Status: %s",
				LocalPlayer.Name,
				getCurrentSea(),
				getPlayerLevel(),
				getPlayerBeli(),
				tostring(State.Status)
			),
		}
		reqFn({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode(payload),
		})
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
		bar.Size = UDim2.new(0, 248, 0, 32)
		bar.Position = UDim2.new(0.5, -124, 0, 10)
		bar.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
		bar.BorderSizePixel = 0
		bar.Parent = gui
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

-- Luồng 1: Kaitun Auto Quest + Fruit + Chest + Farm + Bring Mob + Smart Weapon + Hop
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

				if tryHopNearServer() then
					return
				end
				if tryCollectFruit() then
					return
				end

				local sea = getCurrentSea()
				local level = getPlayerLevel()

				ensureBuso()
				triggerRaceV4()

				local questInfo = handleAutoQuest(sea, level)
				local reqMob = (questInfo and questInfo.MobName) or nil

				local mob, mobRoot = findBestEnemy(reqMob)
				if not mob or not mobRoot then
					if questInfo and questInfo.MobPos and (hrp.Position - questInfo.MobPos).Magnitude > 25 then
						State.Status = "Moving to: " .. questInfo.MobName
						State.IsBusy = true
						tweenTo(CFrame.new(questInfo.MobPos + Vector3.new(0, _G.HubConfig.FarmDistance + 6, 0)), _G.HubConfig.TweenSpeed)
						State.IsBusy = false
						return
					end

					if tryCollectChest() then
						State.NoTargetSince = nil
						return
					end

					State.NoTargetSince = State.NoTargetSince or os.clock()
					if _G.HubConfig.HopNoTarget and (os.clock() - State.NoTargetSince) >= _G.HubConfig.NoTargetHopDelay then
						State.NoTargetSince = nil
						hopServer("Hopping (No Target)")
						return
					end

					State.Status = "S" .. tostring(sea) .. " | No Target"
					return
				end

				State.NoTargetSince = nil
				local mobHum = mob:FindFirstChildOfClass("Humanoid")
				local isBoss = isBossEnemy(mob, mobHum)
				local tag = isBoss and "[BOSS] " or ""
				State.Status = "S" .. tostring(sea) .. " | " .. tag .. mob.Name

				local goalCFrame = mobRoot.CFrame * CFrame.new(0, _G.HubConfig.FarmDistance, 0)
				tweenTo(goalCFrame, _G.HubConfig.TweenSpeed)
				bringMobsAround(mobRoot, reqMob)
				equipWeapon(_G.HubConfig.SelectedWeapon, isBoss)
				attackClick()
			end)
		else
			State.Status = "Auto Paused"
		end
	end
end)

-- Luồng 2: Auto Stats định kỳ
task.spawn(function()
	while true do
		task.wait(1.2)
		if _G.HubConfig.AutoFarm then
			applyAutoStats()
		end
	end
end)

-- Luồng 3: Gửi báo cáo Webhook định kỳ nếu cấu hình URL
task.spawn(function()
	while true do
		task.wait(_G.HubConfig.WebhookInterval)
		sendWebhookReport()
	end
end)
