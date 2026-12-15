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
local SessionStartClock = os.clock()

-- Chuẩn hóa cấu hình từ getgenv().Configs (No Key mặc định)
local RawCfg = getgenv().Configs or {}
if type(RawCfg.Quest) == "table" and RawCfg.Quest["Pull Lever"] == nil and RawCfg.Quest["Pull Lerver"] ~= nil then
	RawCfg.Quest["Pull Lever"] = RawCfg.Quest["Pull Lerver"]
end

local HopNearCfg = type(RawCfg["Hop Near"]) == "table" and RawCfg["Hop Near"] or {}
local WebhookCfg = type(RawCfg["Webhook"]) == "table" and RawCfg["Webhook"] or {}

local function normalizeTeam(val)
	local s = string.lower(tostring(val or "Pirates"))
	if string.find(s, "marine", 1, true) then
		return "Marines"
	end
	return "Pirates"
end

_G.HubConfig = {
	BypassKey = true,
	Team = normalizeTeam(RawCfg["Team"] or RawCfg["Select Team"]),
	AutoSelectTeam = RawCfg["Auto Team"] ~= false,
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
	TweenSpeed = math.clamp(tonumber(RawCfg["Tween Speed"]) or 210, 80, 320),
	FarmDistance = tonumber(RawCfg["Farm Distance"]) or 9,
	BringRadius = tonumber(RawCfg["Bring Radius"]) or 240,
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

local TotalElapsedBase = tonumber(getgenv().AnhSonHudTotalSeconds) or 0

-- Hỗ trợ tự nhận URL mới nếu người dùng truyền getgenv().AnhSonHudUrl
local DEFAULT_RAW_URL = "https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonHUD.lua"
local ACTIVE_RAW_URL = (type(getgenv().AnhSonHudUrl) == "string" and #getgenv().AnhSonHudUrl > 0) and getgenv().AnhSonHudUrl or DEFAULT_RAW_URL

if _G.HubConfig.AutoLoad then
	pcall(function()
		local queueFn = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
		if type(queueFn) == "function" then
			local srcToQueue = type(getgenv().AnhSonHudSource) == "string" and #getgenv().AnhSonHudSource > 0 and getgenv().AnhSonHudSource or nil
			if srcToQueue then
				queueFn("loadstring(" .. string.format("%q", srcToQueue) .. ")()")
			else
				queueFn('loadstring(game:HttpGet("' .. ACTIVE_RAW_URL .. '"))()')
			end
		end
	end)
end

local State = {
	Status = "Level Farming | Ready",
	MissionTitle = "Level Farming | Defeating Enemies",
	QuestLine = "Quest: Auto | Next: Scaling | Picked: AutoQuest",
	EngineName = "LevelFarm",
	AuxiliaryText = "Buso + Anti-AFK Active",
	Phase = "Idle",
	IsBusy = false,
	ActiveTween = nil,
	LastHopTime = 0,
	NoTargetSince = nil,
	LastQuestAttempt = 0,
	LastQuestKey = nil,
	TeamSelected = false,
	LastLogText = "",
}

local PLACE_TO_SEA = {
	[2753915549] = 1,
	[4442272183] = 2,
	[7449423635] = 3,
}

local function formatClock(sec)
	local total = math.max(math.floor(tonumber(sec) or 0), 0)
	local hours = math.floor(total / 3600)
	local mins = math.floor((total % 3600) / 60)
	local secs = total % 60
	if hours > 0 then
		return string.format("%02d:%02d:%02d", hours, mins, secs)
	end
	return string.format("%02d:%02d", mins, secs)
end

local function formatNumber(n)
	local num = math.floor(tonumber(n) or 0)
	local formatted = tostring(num)
	while true do
		local k
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return formatted
end

local function getDataValue(name, fallback)
	local ok, val = pcall(function()
		local data = LocalPlayer:FindFirstChild("Data")
		local item = data and data:FindFirstChild(name)
		return item and item.Value
	end)
	if ok and val ~= nil then
		return val
	end
	return fallback
end

local function getPlayerLevel()
	local lvl = tonumber(getDataValue("Level", 1))
	return (lvl and lvl > 0) and lvl or 1
end

local function getPlayerExp()
	return tonumber(getDataValue("Exp", 0)) or 0
end

local function getPlayerBeli()
	return tonumber(getDataValue("Beli", 0)) or 0
end

local function getPlayerFragments()
	return tonumber(getDataValue("Fragments", 0)) or 0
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
		return nil, nil
	end
	local chosen, nextEntry = nil, nil
	for i, entry in ipairs(list) do
		if level >= entry.MinLevel then
			chosen = entry
			nextEntry = list[i + 1]
		else
			if not nextEntry then
				nextEntry = entry
			end
			break
		end
	end
	return chosen, nextEntry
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

local function ensureTeamSelected()
	if not _G.HubConfig.AutoSelectTeam then
		return
	end
	pcall(function()
		local desiredTeam = _G.HubConfig.Team or "Pirates"
		if LocalPlayer.Team and LocalPlayer.Team.Name == desiredTeam then
			State.TeamSelected = true
			return
		end
		invokeCommF("SetTeam", desiredTeam)
		task.wait(0.25)
		local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
		if playerGui then
			for _, guiObj in ipairs(playerGui:GetChildren()) do
				if string.find(string.lower(guiObj.Name), "team", 1, true) and guiObj:IsA("ScreenGui") then
					for _, btn in ipairs(guiObj:GetDescendants()) do
						if btn:IsA("TextButton") or btn:IsA("ImageButton") then
							local txt = string.lower(btn.Name .. " " .. (btn:IsA("TextButton") and btn.Text or ""))
							if (desiredTeam == "Marines" and string.find(txt, "marine", 1, true))
								or (desiredTeam == "Pirates" and string.find(txt, "pirate", 1, true)) then
								for _, conn in ipairs(getconnections and getconnections(btn.MouseButton1Click) or {}) do
									conn:Fire()
								end
							end
						end
					end
				end
			end
		end
		if LocalPlayer.Team and LocalPlayer.Team.Name == desiredTeam then
			State.TeamSelected = true
		end
	end)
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

local function hasMilestoneItem(targetName)
	local lowerTarget = string.lower(targetName)
	local ok = pcall(function()
		local char = LocalPlayer.Character
		local backpack = LocalPlayer:FindFirstChild("Backpack")
		for _, bag in ipairs({ char, backpack }) do
			if bag then
				for _, item in ipairs(bag:GetChildren()) do
					if string.find(string.lower(item.Name), lowerTarget, 1, true) then
						error("FOUND")
					end
				end
			end
		end
	end)
	return not ok
end

local function getActiveWeaponInfo()
	local char = LocalPlayer.Character
	local equipped = char and char:FindFirstChildOfClass("Tool")
	if equipped then
		local masVal = equipped:FindFirstChild("Level") or equipped:FindFirstChild("Mastery")
		local masNum = masVal and tonumber(masVal.Value)
		return equipped.Name, masNum or 1
	end
	return _G.HubConfig.SelectedWeapon or "Combat", 1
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

		local backpack = LocalPlayer:FindFirstChild("Backpack")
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
		if dist <= 4 then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			hrp.CFrame = targetCFrame
			return
		end

		local actualSpeed = math.clamp(tonumber(speed) or _G.HubConfig.TweenSpeed or 210, 80, 320)
		local duration = math.clamp(dist / actualSpeed, 0.08, 10)
		local info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
		local tween = TweenService:Create(hrp, info, { CFrame = targetCFrame })
		State.ActiveTween = tween

		local velConn = RunService.Heartbeat:Connect(function()
			if hrp and hrp.Parent then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
			end
		end)

		tween:Play()
		tween.Completed:Wait()
		if velConn then
			velConn:Disconnect()
		end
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
	return statMap[_G.HubConfig.SelectedStat] or "Melee"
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

local function tryCollectChest()
	if not _G.HubConfig.AutoChest then
		return false
	end
	local _, _, hrp = getCharacterData()
	if not hrp then
		return false
	end

	local nearestPart, nearestDist = nil, 220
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
		State.MissionTitle = "Chest Farming | Collecting Chest"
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
	State.MissionTitle = "Fruit Hunter | Collecting " .. fruit.Name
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
	State.MissionTitle = reasonText or "Hopping Server"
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
		local radius = _G.HubConfig.BringRadius or 240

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

local function handleQuestStep(sea, level)
	local questInfo, nextEntry = pickBestQuest(sea, level)
	if questInfo then
		local nextText = nextEntry and (nextEntry.MobName .. " (Lvl " .. tostring(nextEntry.MinLevel) .. ")") or "Max Tier"
		State.QuestLine = string.format("Quest: %s | Next: %s | Picked: %s", questInfo.MobName, nextText, questInfo.QuestName)
	else
		State.QuestLine = "Quest: Direct Farm | Next: Auto | Picked: None"
	end

	if not _G.HubConfig.AutoQuest or not questInfo then
		State.Phase = "Farm"
		return questInfo
	end

	local questKey = tostring(sea) .. ":" .. tostring(questInfo.QuestName) .. ":" .. tostring(questInfo.QuestId)
	if hasActiveQuest() then
		State.Phase = "Farm"
		return questInfo
	end

	if State.LastQuestKey == questKey and (os.clock() - State.LastQuestAttempt) < 2.2 then
		State.Phase = "Farm"
		return questInfo
	end

	local _, _, hrp = getCharacterData()
	if not hrp then
		return questInfo
	end

	State.Phase = "Quest"
	if questInfo.NpcPos then
		local distNpc = (hrp.Position - questInfo.NpcPos).Magnitude
		if distNpc > 14 then
			State.Status = "Quest NPC: " .. questInfo.MobName
			State.MissionTitle = "Level Farming | Quest NPC (" .. questInfo.MobName .. ")"
			State.IsBusy = true
			tweenTo(CFrame.new(questInfo.NpcPos + Vector3.new(0, 3, 0)), _G.HubConfig.TweenSpeed)
			State.IsBusy = false
		end
	end

	State.LastQuestKey = questKey
	State.LastQuestAttempt = os.clock()
	invokeCommF("StartQuest", questInfo.QuestName, questInfo.QuestId)
	task.wait(0.25)
	State.Phase = "Farm"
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
				"**ANH SON HUB** | `%s` | Sea %d | Lv.%d | Beli: %s | Status: %s",
				LocalPlayer.Name,
				getCurrentSea(),
				getPlayerLevel(),
				formatNumber(getPlayerBeli()),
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

-- Dashboard chuyên nghiệp + Top bar nhỏ gọn + phím tắt Ctrl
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
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.IgnoreGuiInset = true
		gui.Parent = parentGui

		-- Top bar nhỏ gọn trên cùng
		local topBar = Instance.new("Frame")
		topBar.Name = "TopBar"
		topBar.Size = UDim2.new(0, 350, 0, 28)
		topBar.Position = UDim2.new(0.5, -175, 0, 6)
		topBar.BackgroundColor3 = Color3.fromRGB(16, 19, 27)
		topBar.BorderSizePixel = 0
		topBar.Parent = gui
		Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)
		local topStroke = Instance.new("UIStroke", topBar)
		topStroke.Color = Color3.fromRGB(45, 55, 75)
		topStroke.Thickness = 1

		local dot = Instance.new("Frame")
		dot.Size = UDim2.new(0, 8, 0, 8)
		dot.Position = UDim2.new(0, 10, 0.5, -4)
		dot.BackgroundColor3 = Color3.fromRGB(45, 212, 130)
		dot.BorderSizePixel = 0
		dot.Parent = topBar
		Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

		local topLabel = Instance.new("TextLabel")
		topLabel.Size = UDim2.new(1, -56, 1, 0)
		topLabel.Position = UDim2.new(0, 24, 0, 0)
		topLabel.BackgroundTransparency = 1
		topLabel.Text = "ANH SON HUB | Level Farming"
		topLabel.TextColor3 = Color3.fromRGB(238, 242, 250)
		topLabel.Font = Enum.Font.GothamBold
		topLabel.TextSize = 11
		topLabel.TextXAlignment = Enum.TextXAlignment.Left
		topLabel.TextTruncate = Enum.TextTruncate.AtEnd
		topLabel.Parent = topBar

		local cardToggleBtn = Instance.new("TextButton")
		cardToggleBtn.Size = UDim2.new(0, 22, 0, 18)
		cardToggleBtn.Position = UDim2.new(1, -28, 0.5, -9)
		cardToggleBtn.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
		cardToggleBtn.BorderSizePixel = 0
		cardToggleBtn.Text = "^"
		cardToggleBtn.TextColor3 = Color3.fromRGB(215, 222, 238)
		cardToggleBtn.Font = Enum.Font.GothamBold
		cardToggleBtn.TextSize = 10
		cardToggleBtn.Parent = topBar
		Instance.new("UICorner", cardToggleBtn).CornerRadius = UDim.new(0, 6)

		-- Bảng dashboard chính giữa màn hình
		local mainCard = Instance.new("Frame")
		mainCard.Name = "MainCard"
		mainCard.Size = UDim2.new(0, 748, 0, 398)
		mainCard.Position = UDim2.new(0.5, -374, 0.5, -184)
		mainCard.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
		mainCard.BackgroundTransparency = 0.08
		mainCard.BorderSizePixel = 0
		mainCard.Parent = gui
		Instance.new("UICorner", mainCard).CornerRadius = UDim.new(0, 14)
		local mainStroke = Instance.new("UIStroke", mainCard)
		mainStroke.Color = Color3.fromRGB(52, 65, 90)
		mainStroke.Thickness = 1

		-- Cột trái
		local leftPanel = Instance.new("Frame")
		leftPanel.Size = UDim2.new(0, 220, 1, -24)
		leftPanel.Position = UDim2.new(0, 12, 0, 12)
		leftPanel.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		leftPanel.BorderSizePixel = 0
		leftPanel.Parent = mainCard
		Instance.new("UICorner", leftPanel).CornerRadius = UDim.new(0, 12)

		local avatar = Instance.new("ImageLabel")
		avatar.Size = UDim2.new(0, 44, 0, 44)
		avatar.Position = UDim2.new(0, 12, 0, 12)
		avatar.BackgroundColor3 = Color3.fromRGB(35, 42, 58)
		avatar.BorderSizePixel = 0
		avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=150&h=150"
		avatar.Parent = leftPanel
		Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)

		local displayNameLbl = Instance.new("TextLabel")
		displayNameLbl.Size = UDim2.new(1, -68, 0, 18)
		displayNameLbl.Position = UDim2.new(0, 64, 0, 14)
		displayNameLbl.BackgroundTransparency = 1
		displayNameLbl.Text = LocalPlayer.DisplayName
		displayNameLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
		displayNameLbl.Font = Enum.Font.GothamBold
		displayNameLbl.TextSize = 12
		displayNameLbl.TextXAlignment = Enum.TextXAlignment.Left
		displayNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		displayNameLbl.Parent = leftPanel

		local handleLbl = Instance.new("TextLabel")
		handleLbl.Size = UDim2.new(1, -68, 0, 16)
		handleLbl.Position = UDim2.new(0, 64, 0, 32)
		handleLbl.BackgroundTransparency = 1
		handleLbl.Text = "@" .. LocalPlayer.Name
		handleLbl.TextColor3 = Color3.fromRGB(142, 155, 180)
		handleLbl.Font = Enum.Font.Gotham
		handleLbl.TextSize = 10
		handleLbl.TextXAlignment = Enum.TextXAlignment.Left
		handleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		handleLbl.Parent = leftPanel

		local levelBox = Instance.new("Frame")
		levelBox.Size = UDim2.new(1, -24, 0, 58)
		levelBox.Position = UDim2.new(0, 12, 0, 66)
		levelBox.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
		levelBox.BorderSizePixel = 0
		levelBox.Parent = leftPanel
		Instance.new("UICorner", levelBox).CornerRadius = UDim.new(0, 8)

		local lvlTitle = Instance.new("TextLabel")
		lvlTitle.Size = UDim2.new(0, 80, 0, 14)
		lvlTitle.Position = UDim2.new(0, 10, 0, 6)
		lvlTitle.BackgroundTransparency = 1
		lvlTitle.Text = "LEVEL"
		lvlTitle.TextColor3 = Color3.fromRGB(120, 145, 195)
		lvlTitle.Font = Enum.Font.GothamBold
		lvlTitle.TextSize = 9
		lvlTitle.TextXAlignment = Enum.TextXAlignment.Left
		lvlTitle.Parent = levelBox

		local lvlValLbl = Instance.new("TextLabel")
		lvlValLbl.Size = UDim2.new(0, 90, 0, 22)
		lvlValLbl.Position = UDim2.new(0, 10, 0, 20)
		lvlValLbl.BackgroundTransparency = 1
		lvlValLbl.Text = "1"
		lvlValLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
		lvlValLbl.Font = Enum.Font.GothamBold
		lvlValLbl.TextSize = 18
		lvlValLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvlValLbl.Parent = levelBox

		local expSubLbl = Instance.new("TextLabel")
		expSubLbl.Size = UDim2.new(1, -100, 0, 16)
		expSubLbl.Position = UDim2.new(0, 92, 0, 25)
		expSubLbl.BackgroundTransparency = 1
		expSubLbl.Text = "/ 2,800"
		expSubLbl.TextColor3 = Color3.fromRGB(135, 148, 175)
		expSubLbl.Font = Enum.Font.Gotham
		expSubLbl.TextSize = 10
		expSubLbl.TextXAlignment = Enum.TextXAlignment.Right
		expSubLbl.Parent = levelBox

		local expBarBg = Instance.new("Frame")
		expBarBg.Size = UDim2.new(1, -20, 0, 4)
		expBarBg.Position = UDim2.new(0, 10, 1, -10)
		expBarBg.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
		expBarBg.BorderSizePixel = 0
		expBarBg.Parent = levelBox
		Instance.new("UICorner", expBarBg).CornerRadius = UDim.new(1, 0)

		local expBarFill = Instance.new("Frame")
		expBarFill.Size = UDim2.new(0.25, 0, 1, 0)
		expBarFill.BackgroundColor3 = Color3.fromRGB(92, 132, 245)
		expBarFill.BorderSizePixel = 0
		expBarFill.Parent = expBarBg
		Instance.new("UICorner", expBarFill).CornerRadius = UDim.new(1, 0)

		local function makeStatRow(labelText, yPos, valColor)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -24, 0, 29)
			row.Position = UDim2.new(0, 12, 0, yPos)
			row.BackgroundColor3 = Color3.fromRGB(18, 23, 33)
			row.BorderSizePixel = 0
			row.Parent = leftPanel
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

			local kLbl = Instance.new("TextLabel")
			kLbl.Size = UDim2.new(0.5, -8, 1, 0)
			kLbl.Position = UDim2.new(0, 10, 0, 0)
			kLbl.BackgroundTransparency = 1
			kLbl.Text = labelText
			kLbl.TextColor3 = Color3.fromRGB(155, 168, 192)
			kLbl.Font = Enum.Font.Gotham
			kLbl.TextSize = 10
			kLbl.TextXAlignment = Enum.TextXAlignment.Left
			kLbl.Parent = row

			local vLbl = Instance.new("TextLabel")
			vLbl.Size = UDim2.new(0.5, -8, 1, 0)
			vLbl.Position = UDim2.new(0.5, -2, 0, 0)
			vLbl.BackgroundTransparency = 1
			vLbl.Text = "0"
			vLbl.TextColor3 = valColor or Color3.fromRGB(235, 240, 250)
			vLbl.Font = Enum.Font.GothamBold
			vLbl.TextSize = 11
			vLbl.TextXAlignment = Enum.TextXAlignment.Right
			vLbl.Parent = row
			return vLbl
		end

		local beliValLbl = makeStatRow("Beli", 132, Color3.fromRGB(250, 204, 21))
		local fragValLbl = makeStatRow("Fragments", 166, Color3.fromRGB(226, 132, 255))
		local sessionValLbl = makeStatRow("Session", 200, Color3.fromRGB(96, 165, 250))
		local totalValLbl = makeStatRow("Total", 234, Color3.fromRGB(226, 232, 245))

		local copyLogBtn = Instance.new("TextButton")
		copyLogBtn.Size = UDim2.new(1, -64, 0, 34)
		copyLogBtn.Position = UDim2.new(0, 12, 1, -46)
		copyLogBtn.BackgroundColor3 = Color3.fromRGB(238, 242, 248)
		copyLogBtn.BorderSizePixel = 0
		copyLogBtn.Text = "Copy log"
		copyLogBtn.TextColor3 = Color3.fromRGB(18, 22, 30)
		copyLogBtn.Font = Enum.Font.GothamBold
		copyLogBtn.TextSize = 11
		copyLogBtn.Parent = leftPanel
		Instance.new("UICorner", copyLogBtn).CornerRadius = UDim.new(0, 8)

		local miniBtn = Instance.new("TextButton")
		miniBtn.Size = UDim2.new(0, 34, 0, 34)
		miniBtn.Position = UDim2.new(1, -46, 1, -46)
		miniBtn.BackgroundColor3 = Color3.fromRGB(32, 39, 56)
		miniBtn.BorderSizePixel = 0
		miniBtn.Text = "-"
		miniBtn.TextColor3 = Color3.fromRGB(235, 240, 250)
		miniBtn.Font = Enum.Font.GothamBold
		miniBtn.TextSize = 14
		miniBtn.Parent = leftPanel
		Instance.new("UICorner", miniBtn).CornerRadius = UDim.new(0, 8)

		copyLogBtn.MouseButton1Click:Connect(function()
			pcall(function()
				if setclipboard and State.LastLogText ~= "" then
					setclipboard(State.LastLogText)
					copyLogBtn.Text = "Copied!"
					task.delay(1.2, function()
						if copyLogBtn and copyLogBtn.Parent then
							copyLogBtn.Text = "Copy log"
						end
					end)
				end
			end)
		end)

		-- Cột phải
		local rightPanel = Instance.new("Frame")
		rightPanel.Size = UDim2.new(1, -250, 1, -24)
		rightPanel.Position = UDim2.new(0, 238, 0, 12)
		rightPanel.BackgroundTransparency = 1
		rightPanel.Parent = mainCard

		local missionCard = Instance.new("Frame")
		missionCard.Size = UDim2.new(1, 0, 0, 96)
		missionCard.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		missionCard.BorderSizePixel = 0
		missionCard.Parent = rightPanel
		Instance.new("UICorner", missionCard).CornerRadius = UDim.new(0, 12)

		local missionHead = Instance.new("TextLabel")
		missionHead.Size = UDim2.new(0.7, 0, 0, 16)
		missionHead.Position = UDim2.new(0, 14, 0, 10)
		missionHead.BackgroundTransparency = 1
		missionHead.Text = "ACTIVE MISSION"
		missionHead.TextColor3 = Color3.fromRGB(130, 146, 175)
		missionHead.Font = Enum.Font.GothamBold
		missionHead.TextSize = 9
		missionHead.TextXAlignment = Enum.TextXAlignment.Left
		missionHead.Parent = missionCard

		local activeBadge = Instance.new("TextLabel")
		activeBadge.Size = UDim2.new(0, 64, 0, 20)
		activeBadge.Position = UDim2.new(1, -78, 0, 10)
		activeBadge.BackgroundColor3 = Color3.fromRGB(22, 66, 52)
		activeBadge.BorderSizePixel = 0
		activeBadge.Text = "ACTIVE"
		activeBadge.TextColor3 = Color3.fromRGB(74, 222, 128)
		activeBadge.Font = Enum.Font.GothamBold
		activeBadge.TextSize = 9
		activeBadge.Parent = missionCard
		Instance.new("UICorner", activeBadge).CornerRadius = UDim.new(1, 0)

		local missionMainLbl = Instance.new("TextLabel")
		missionMainLbl.Size = UDim2.new(1, -28, 0, 26)
		missionMainLbl.Position = UDim2.new(0, 14, 0, 32)
		missionMainLbl.BackgroundTransparency = 1
		missionMainLbl.Text = State.MissionTitle
		missionMainLbl.TextColor3 = Color3.fromRGB(248, 250, 255)
		missionMainLbl.Font = Enum.Font.GothamBold
		missionMainLbl.TextSize = 15
		missionMainLbl.TextXAlignment = Enum.TextXAlignment.Left
		missionMainLbl.TextTruncate = Enum.TextTruncate.AtEnd
		missionMainLbl.Parent = missionCard

		local missionSubLbl = Instance.new("TextLabel")
		missionSubLbl.Size = UDim2.new(1, -28, 0, 18)
		missionSubLbl.Position = UDim2.new(0, 14, 0, 64)
		missionSubLbl.BackgroundTransparency = 1
		missionSubLbl.Text = State.QuestLine
		missionSubLbl.TextColor3 = Color3.fromRGB(145, 160, 188)
		missionSubLbl.Font = Enum.Font.Gotham
		missionSubLbl.TextSize = 10
		missionSubLbl.TextXAlignment = Enum.TextXAlignment.Left
		missionSubLbl.TextTruncate = Enum.TextTruncate.AtEnd
		missionSubLbl.Parent = missionCard

		-- Hàng 2: Auxiliary & Engine
		local auxCard = Instance.new("Frame")
		auxCard.Size = UDim2.new(0.5, -6, 0, 58)
		auxCard.Position = UDim2.new(0, 0, 0, 106)
		auxCard.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		auxCard.BorderSizePixel = 0
		auxCard.Parent = rightPanel
		Instance.new("UICorner", auxCard).CornerRadius = UDim.new(0, 10)

		local auxTitle = Instance.new("TextLabel")
		auxTitle.Size = UDim2.new(1, -20, 0, 16)
		auxTitle.Position = UDim2.new(0, 12, 0, 8)
		auxTitle.BackgroundTransparency = 1
		auxTitle.Text = "AUXILIARY"
		auxTitle.TextColor3 = Color3.fromRGB(96, 165, 250)
		auxTitle.Font = Enum.Font.GothamBold
		auxTitle.TextSize = 9
		auxTitle.TextXAlignment = Enum.TextXAlignment.Left
		auxTitle.Parent = auxCard

		local auxVal = Instance.new("TextLabel")
		auxVal.Size = UDim2.new(1, -20, 0, 20)
		auxVal.Position = UDim2.new(0, 12, 0, 26)
		auxVal.BackgroundTransparency = 1
		auxVal.Text = State.AuxiliaryText
		auxVal.TextColor3 = Color3.fromRGB(230, 236, 248)
		auxVal.Font = Enum.Font.GothamBold
		auxVal.TextSize = 11
		auxVal.TextXAlignment = Enum.TextXAlignment.Left
		auxVal.TextTruncate = Enum.TextTruncate.AtEnd
		auxVal.Parent = auxCard

		local engCard = Instance.new("Frame")
		engCard.Size = UDim2.new(0.5, -6, 0, 58)
		engCard.Position = UDim2.new(0.5, 6, 0, 106)
		engCard.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		engCard.BorderSizePixel = 0
		engCard.Parent = rightPanel
		Instance.new("UICorner", engCard).CornerRadius = UDim.new(0, 10)

		local engTitle = Instance.new("TextLabel")
		engTitle.Size = UDim2.new(1, -20, 0, 16)
		engTitle.Position = UDim2.new(0, 12, 0, 8)
		engTitle.BackgroundTransparency = 1
		engTitle.Text = "ENGINE"
		engTitle.TextColor3 = Color3.fromRGB(52, 211, 153)
		engTitle.Font = Enum.Font.GothamBold
		engTitle.TextSize = 9
		engTitle.TextXAlignment = Enum.TextXAlignment.Left
		engTitle.Parent = engCard

		local engVal = Instance.new("TextLabel")
		engVal.Size = UDim2.new(1, -20, 0, 20)
		engVal.Position = UDim2.new(0, 12, 0, 26)
		engVal.BackgroundTransparency = 1
		engVal.Text = State.EngineName
		engVal.TextColor3 = Color3.fromRGB(230, 236, 248)
		engVal.Font = Enum.Font.GothamBold
		engVal.TextSize = 11
		engVal.TextXAlignment = Enum.TextXAlignment.Left
		engVal.TextTruncate = Enum.TextTruncate.AtEnd
		engVal.Parent = engCard

		-- Hàng 3: Combat Mastery
		local masCard = Instance.new("Frame")
		masCard.Size = UDim2.new(1, 0, 0, 72)
		masCard.Position = UDim2.new(0, 0, 0, 174)
		masCard.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		masCard.BorderSizePixel = 0
		masCard.Parent = rightPanel
		Instance.new("UICorner", masCard).CornerRadius = UDim.new(0, 10)

		local masHead = Instance.new("TextLabel")
		masHead.Size = UDim2.new(1, -24, 0, 16)
		masHead.Position = UDim2.new(0, 12, 0, 8)
		masHead.BackgroundTransparency = 1
		masHead.Text = "COMBAT MASTERY"
		masHead.TextColor3 = Color3.fromRGB(130, 146, 175)
		masHead.Font = Enum.Font.GothamBold
		masHead.TextSize = 9
		masHead.TextXAlignment = Enum.TextXAlignment.Left
		masHead.Parent = masCard

		local masWeaponLbl = Instance.new("TextLabel")
		masWeaponLbl.Size = UDim2.new(0.7, 0, 0, 20)
		masWeaponLbl.Position = UDim2.new(0, 12, 0, 28)
		masWeaponLbl.BackgroundTransparency = 1
		masWeaponLbl.Text = "Combat"
		masWeaponLbl.TextColor3 = Color3.fromRGB(242, 246, 255)
		masWeaponLbl.Font = Enum.Font.GothamBold
		masWeaponLbl.TextSize = 12
		masWeaponLbl.TextXAlignment = Enum.TextXAlignment.Left
		masWeaponLbl.Parent = masCard

		local masLvLbl = Instance.new("TextLabel")
		masLvLbl.Size = UDim2.new(0.25, 0, 0, 20)
		masLvLbl.Position = UDim2.new(0.75, -12, 0, 28)
		masLvLbl.BackgroundTransparency = 1
		masLvLbl.Text = "1"
		masLvLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
		masLvLbl.Font = Enum.Font.GothamBold
		masLvLbl.TextSize = 12
		masLvLbl.TextXAlignment = Enum.TextXAlignment.Right
		masLvLbl.Parent = masCard

		local masBarBg = Instance.new("Frame")
		masBarBg.Size = UDim2.new(1, -24, 0, 5)
		masBarBg.Position = UDim2.new(0, 12, 1, -12)
		masBarBg.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
		masBarBg.BorderSizePixel = 0
		masBarBg.Parent = masCard
		Instance.new("UICorner", masBarBg).CornerRadius = UDim.new(1, 0)

		local masBarFill = Instance.new("Frame")
		masBarFill.Size = UDim2.new(0.45, 0, 1, 0)
		masBarFill.BackgroundColor3 = Color3.fromRGB(139, 92, 246)
		masBarFill.BorderSizePixel = 0
		masBarFill.Parent = masBarBg
		Instance.new("UICorner", masBarFill).CornerRadius = UDim.new(1, 0)

		-- Hàng 4: Milestones
		local mileCard = Instance.new("Frame")
		mileCard.Size = UDim2.new(1, 0, 0, 96)
		mileCard.Position = UDim2.new(0, 0, 0, 256)
		mileCard.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		mileCard.BorderSizePixel = 0
		mileCard.Parent = rightPanel
		Instance.new("UICorner", mileCard).CornerRadius = UDim.new(0, 10)

		local mileHead = Instance.new("TextLabel")
		mileHead.Size = UDim2.new(1, -24, 0, 16)
		mileHead.Position = UDim2.new(0, 12, 0, 6)
		mileHead.BackgroundTransparency = 1
		mileHead.Text = "MILESTONES"
		mileHead.TextColor3 = Color3.fromRGB(130, 146, 175)
		mileHead.Font = Enum.Font.GothamBold
		mileHead.TextSize = 9
		mileHead.TextXAlignment = Enum.TextXAlignment.Left
		mileHead.Parent = mileCard

		local milestones = { "God Human", "Cursed Dual Katana", "Skull Guitar", "Mirror Fractal" }
		local milestoneLabels = {}
		local slotWidth = 1 / #milestones

		for idx, mName in ipairs(milestones) do
			local slot = Instance.new("Frame")
			slot.Size = UDim2.new(slotWidth, -8, 0, 60)
			slot.Position = UDim2.new((idx - 1) * slotWidth, 4, 0, 26)
			slot.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
			slot.BorderSizePixel = 0
			slot.Parent = mileCard
			Instance.new("UICorner", slot).CornerRadius = UDim.new(0, 8)

			local mStroke = Instance.new("UIStroke", slot)
			mStroke.Color = Color3.fromRGB(48, 58, 78)
			mStroke.Thickness = 1

			local mLbl = Instance.new("TextLabel")
			mLbl.Size = UDim2.new(1, -10, 1, -8)
			mLbl.Position = UDim2.new(0, 5, 0, 4)
			mLbl.BackgroundTransparency = 1
			mLbl.Text = mName
			mLbl.TextColor3 = Color3.fromRGB(185, 195, 215)
			mLbl.Font = Enum.Font.GothamBold
			mLbl.TextSize = 9
			mLbl.TextWrapped = true
			mLbl.Parent = slot

			milestoneLabels[mName] = { frame = slot, stroke = mStroke, label = mLbl }
		end

		local footerLbl = Instance.new("TextLabel")
		footerLbl.Size = UDim2.new(1, 0, 0, 16)
		footerLbl.Position = UDim2.new(0, 0, 1, -16)
		footerLbl.BackgroundTransparency = 1
		footerLbl.Text = "AnhSonHUD · Kaitun Blox Fruits"
		footerLbl.TextColor3 = Color3.fromRGB(130, 145, 175)
		footerLbl.Font = Enum.Font.Gotham
		footerLbl.TextSize = 10
		footerLbl.TextXAlignment = Enum.TextXAlignment.Left
		footerLbl.Parent = rightPanel

		local function setCardOpen(open)
			mainCard.Visible = open
			cardToggleBtn.Text = open and "^" or "v"
		end

		cardToggleBtn.MouseButton1Click:Connect(function()
			setCardOpen(not mainCard.Visible)
		end)

		miniBtn.MouseButton1Click:Connect(function()
			setCardOpen(false)
		end)

		UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.RightControl then
				local nextVis = not (topBar.Visible or mainCard.Visible)
				topBar.Visible = nextVis
				mainCard.Visible = nextVis
				if nextVis then
					setCardOpen(true)
				end
			end
		end)

		task.spawn(function()
			while gui.Parent do
				task.wait(0.4)
				local lvl = getPlayerLevel()
				local exp = getPlayerExp()
				local reqExp = math.max(lvl * 2800, 2800)
				local beli = getPlayerBeli()
				local frags = getPlayerFragments()
				local sessionSec = os.clock() - SessionStartClock
				local totalSec = TotalElapsedBase + sessionSec
				getgenv().AnhSonHudTotalSeconds = totalSec

				local wName, wMas = getActiveWeaponInfo()
				local sea = getCurrentSea()

				topLabel.Text = "ANH SON HUB | " .. tostring(State.Status)
				lvlValLbl.Text = formatNumber(lvl)
				expSubLbl.Text = "/ " .. formatNumber(reqExp)
				expBarFill.Size = UDim2.new(math.clamp(exp / reqExp, 0.04, 1), 0, 1, 0)

				beliValLbl.Text = "$ " .. formatNumber(beli)
				fragValLbl.Text = formatNumber(frags)
				sessionValLbl.Text = formatClock(sessionSec)
				totalValLbl.Text = formatClock(totalSec)

				missionMainLbl.Text = tostring(State.MissionTitle)
				missionSubLbl.Text = tostring(State.QuestLine)
				auxVal.Text = tostring(State.AuxiliaryText)
				engVal.Text = tostring(State.EngineName)

				masWeaponLbl.Text = tostring(wName)
				masLvLbl.Text = tostring(wMas)
				masBarFill.Size = UDim2.new(math.clamp((wMas % 100) / 100, 0.08, 1), 0, 1, 0)

				local ownedCount = 0
				for _, mName in ipairs(milestones) do
					local owned = hasMilestoneItem(mName)
					if owned then
						ownedCount += 1
					end
					local uiRef = milestoneLabels[mName]
					if uiRef then
						uiRef.stroke.Color = owned and Color3.fromRGB(52, 211, 153) or Color3.fromRGB(48, 58, 78)
						uiRef.label.TextColor3 = owned and Color3.fromRGB(110, 231, 183) or Color3.fromRGB(185, 195, 215)
					end
				end

				State.LastLogText = string.format(
					"[AnhSonHUD] Player: %s (@%s) | Sea: %d | Lv: %d | Beli: %s | Frags: %s | Session: %s | Total: %s | Mission: %s | Milestones: %d/%d",
					LocalPlayer.DisplayName,
					LocalPlayer.Name,
					sea,
					lvl,
					formatNumber(beli),
					formatNumber(frags),
					formatClock(sessionSec),
					formatClock(totalSec),
					tostring(State.Status),
					ownedCount,
					#milestones
				)
			end
		end)
	end)
end

ensureTeamSelected()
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
	ensureTeamSelected()
	ensureBuso()
end)

-- Luồng 1: Auto Team + Auto Quest + Farm + Bring Mob + Attack
task.spawn(function()
	while true do
		task.wait(0.25)
		if _G.HubConfig.AutoFarm and not State.IsBusy then
			pcall(function()
				ensureTeamSelected()

				local char, hum, hrp = getCharacterData()
				if not char or not hum or not hrp then
					State.Status = "Waiting Character"
					State.MissionTitle = "Waiting Character"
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

				local questInfo = handleQuestStep(sea, level)
				local reqMob = (questInfo and questInfo.MobName) or nil

				local mob, mobRoot = findBestEnemy(reqMob)
				if not mob or not mobRoot then
					if questInfo and questInfo.MobPos and (hrp.Position - questInfo.MobPos).Magnitude > 25 then
						State.Status = "Moving to: " .. questInfo.MobName
						State.MissionTitle = "Level Farming | Moving to " .. questInfo.MobName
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
					State.MissionTitle = "Level Farming | Searching Targets"
					return
				end

				State.NoTargetSince = nil
				local mobHum = mob:FindFirstChildOfClass("Humanoid")
				local isBoss = isBossEnemy(mob, mobHum)
				local tag = isBoss and "[BOSS] " or ""
				State.Status = "S" .. tostring(sea) .. " | " .. tag .. mob.Name
				State.MissionTitle = "Level Farming | Defeating " .. tag .. mob.Name

				local goalCFrame = mobRoot.CFrame * CFrame.new(0, _G.HubConfig.FarmDistance, 0)
				tweenTo(goalCFrame, _G.HubConfig.TweenSpeed)
				bringMobsAround(mobRoot, reqMob)
				equipWeapon(_G.HubConfig.SelectedWeapon, isBoss)
				attackClick()
			end)
		else
			State.Status = "Auto Paused"
			State.MissionTitle = "Paused"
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
