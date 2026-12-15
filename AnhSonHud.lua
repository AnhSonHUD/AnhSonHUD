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
local NORMAL_CAP_LEVEL = 2800

local RawCfg = type(getgenv().Configs) == "table" and getgenv().Configs or {}
if type(RawCfg.Quest) == "table" and RawCfg.Quest["Pull Lerver"] ~= nil and RawCfg.Quest["Pull Lever"] == nil then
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

_G.AnhSonKaitunConfig = {
	NoKey = true,
	Team = normalizeTeam(RawCfg["Team"] or RawCfg["Select Team"]),
	AutoSelectTeam = RawCfg["Auto Team"] ~= false,
	AutoRedeemCode = RawCfg["Auto Redeem Code"] ~= false,
	AutoFarm = RawCfg["Auto Farm"] ~= false,
	AutoQuest = RawCfg["Auto Quest"] ~= false,
	AutoSecretQuest = RawCfg["Auto Secret Quest"] ~= false,
	AutoBoss = RawCfg["Auto Boss"] ~= false,
	AutoChest = RawCfg["Auto Chest"] ~= false,
	BringMob = RawCfg["Bring Mob"] ~= false,
	BringRadius = math.clamp(tonumber(RawCfg["Bring Radius"]) or 500, 80, 950),
	MaxBringCount = math.clamp(tonumber(RawCfg["Max Bring Count"]) or 40, 5, 90),
	AttackInterval = math.max(tonumber(RawCfg["Attack Interval"]) or 0.01, 0.008),
	AuraRange = tonumber(RawCfg["Aura Range"]) or 45,
	AutoStats = RawCfg["Auto Stats"] ~= false,
	SmartWeapon = RawCfg["Smart Weapon"] ~= false,
	AutoBuso = RawCfg["Auto Buso"] ~= false,
	AntiAFK = RawCfg["Anti AFK & Pace Guard"] ~= false,
	AutoLoad = RawCfg["Auto Load"] ~= false,
	HopFruits = RawCfg["Hop Fruits"] == true,
	HopNearEnabled = HopNearCfg.Enabled == true,
	HopNearDistance = tonumber(HopNearCfg.Distance) or 500,
	HopNoTarget = RawCfg["Hop No Target"] == true,
	NoTargetHopDelay = math.max(tonumber(RawCfg["No Target Hop Delay"]) or 25, 10),
	WebhookUrl = tostring(WebhookCfg.URL or ""),
	WebhookInterval = math.max(tonumber(WebhookCfg.Interval) or 300, 30),
	TweenSpeed = math.clamp(tonumber(RawCfg["Tween Speed"]) or 175, 70, 260),
	FarmDistance = tonumber(RawCfg["Farm Distance"]) or 12,
	SelectedWeapon = tostring(RawCfg["Weapon Mode"] or "Melee"),
	SelectedStat = tostring(RawCfg["Stat Target"] or "Melee"),
	SwordList = type(RawCfg.Sword) == "table" and RawCfg.Sword or {},
	GunList = type(RawCfg.Gun) == "table" and RawCfg.Gun or {},
}

local TotalElapsedBase = tonumber(getgenv().AnhSonHudTotalSeconds) or 0
local KAITUN_RAW_URL = "https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonHud.lua"

if _G.AnhSonKaitunConfig.AutoLoad then
	pcall(function()
		local queueFn = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
		if type(queueFn) == "function" then
			queueFn('loadstring(game:HttpGet("' .. KAITUN_RAW_URL .. '"))()')
		end
	end)
end

local State = {
	Status = "Kaitun | Ready",
	BadgeText = "ACTIVE",
	MissionTitle = "Kaitun Auto | Moving to Target Spawn",
	QuestLine = "Quest: Auto | Next: Scaling | Picked: AutoQuest",
	EngineName = "KaitunFarm",
	AuxiliaryText = "Aura 0.01s + Bring 500 + Noclip",
	Phase = "Idle",
	CurrentTarget = nil,
	ActiveAuraTarget = nil,
	ActiveQuestMob = nil,
	IsBusy = false,
	ActiveTween = nil,
	LastHopTime = 0,
	NoTargetSince = nil,
	LastQuestAttempt = 0,
	LastQuestKey = nil,
	CodesRedeemed = false,
	LastLogText = "",
	LastMovePos = nil,
	LastMoveClock = os.clock(),
}

local PLACE_TO_SEA = {
	[2753915549] = 1,
	[4442272183] = 2,
	[7449423635] = 3,
}

local REDEEM_CODES = {
	"Sub2OfficialNoobie", "Fudd10", "Bignq", "StrawHatMaine", "SUB2GAMERROBOT_RESET1",
	"SUB2GAMERROBOT_EXP1", "SUB2NOOBMASTER123", "KittGaming", "Sub2CaptainMaui", "Sub2Fer999",
	"Enyu_is_Pro", "MagicBus", "JCWK", "Starcodeheo", "Bluxxy", "fudd10_v2",
	"SUB2UNCLEKIZARU", "THEGREATACE", "SUB2DAIGROCK", "Axiore", "TantaiGaming",
}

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

local SEA1_SECRET_SPOTS = {
	{ Name = "Pirate Village", Pos = Vector3.new(-1141, 4, 3828) },
	{ Name = "Jungle", Pos = Vector3.new(-1598, 36, 153) },
	{ Name = "Desert Island", Pos = Vector3.new(894, 6, 4390) },
	{ Name = "Magma Village", Pos = Vector3.new(-5313, 12, 8515) },
	{ Name = "Skylands", Pos = Vector3.new(-4841, 718, -2621) },
	{ Name = "Middle Town", Pos = Vector3.new(-655, 8, 1435) },
}

local function formatClock(sec)
	local total = math.max(math.floor(tonumber(sec) or 0), 0)
	local h = math.floor(total / 3600)
	local m = math.floor((total % 3600) / 60)
	local s = total % 60
	return h > 0 and string.format("%02d:%02d:%02d", h, m, s) or string.format("%02d:%02d", m, s)
end

local function formatNumber(n)
	local num = math.floor(tonumber(n) or 0)
	local out = tostring(num)
	while true do
		local k
		out, k = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return out
end

local function getDataFolder()
	local ok, d = pcall(function()
		return LocalPlayer and (LocalPlayer:FindFirstChild("Data") or LocalPlayer:WaitForChild("Data", 5))
	end)
	return ok and d or nil
end

local function getDataValue(name, fallback)
	local ok, v = pcall(function()
		local d = getDataFolder()
		local obj = d and d:FindFirstChild(name)
		if obj and obj:IsA("ValueBase") then return obj.Value end
		local ls = LocalPlayer and LocalPlayer:FindFirstChild("leaderstats")
		local lsObj = ls and ls:FindFirstChild(name)
		if lsObj and lsObj:IsA("ValueBase") then return lsObj.Value end
		return nil
	end)
	return (ok and v ~= nil) and v or fallback
end

local function getPlayerLevel()
	local n = tonumber(getDataValue("Level", nil))
	return (n and n >= 1) and math.floor(n) or 1
end

local function getPlayerExpProgress()
	local lvl = getPlayerLevel()
	if lvl >= NORMAL_CAP_LEVEL then
		return 1, 1, true
	end
	local cur = tonumber(getDataValue("Exp", 0)) or 0
	local req = tonumber(getDataValue("ReqExp", nil)) or tonumber(getDataValue("RequiredExp", nil)) or tonumber(getDataValue("NextExp", nil))
	if not req or req <= 0 then
		req = math.floor(1500 + (lvl ^ 1.45) * 45)
	end
	if cur < 0 then cur = 0 end
	if cur > req and req > 0 then cur = cur % req end
	return cur, math.max(req, 1), false
end

local function getCurrentSea()
	if PLACE_TO_SEA[game.PlaceId] then return PLACE_TO_SEA[game.PlaceId] end
	local lvl = getPlayerLevel()
	if lvl >= 1500 then return 3 elseif lvl >= 700 then return 2 end
	return 1
end

local function pickBestQuest(sea, level)
	local list = QUEST_TABLE[sea]
	if type(list) ~= "table" then return nil, nil end
	local chosen, nextEntry = nil, nil
	for i, entry in ipairs(list) do
		if level >= entry.MinLevel then
			chosen = entry
			nextEntry = list[i + 1]
		else
			if not nextEntry then nextEntry = entry end
			break
		end
	end
	return chosen, nextEntry
end

local function hasActiveQuest()
	local ok, vis = pcall(function()
		local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
		local main = pg and pg:FindFirstChild("Main")
		local q = main and main:FindFirstChild("Quest")
		return q and q.Visible or false
	end)
	return ok and vis == true
end

local function getCharacterData()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp then return char, nil, nil end
	return char, hum, hrp
end

local function invokeCommF(...)
	local args = { ... }
	local ok, res = pcall(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF and commF:IsA("RemoteFunction") then
			return commF:InvokeServer(unpack(args))
		end
	end)
	return ok and res or nil
end

local function ensureTeamSelected()
	if not _G.AnhSonKaitunConfig.AutoSelectTeam then return end
	pcall(function()
		local desired = _G.AnhSonKaitunConfig.Team or "Pirates"
		if LocalPlayer.Team and LocalPlayer.Team.Name == desired then return end
		invokeCommF("SetTeam", desired)
	end)
end

local function redeemCodesOnce()
	if not _G.AnhSonKaitunConfig.AutoRedeemCode or State.CodesRedeemed then return end
	State.CodesRedeemed = true
	task.spawn(function()
		for _, code in ipairs(REDEEM_CODES) do
			pcall(function() invokeCommF("RedeemCode", code) end)
			task.wait(0.18)
		end
	end)
end

local function isFruitTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	return tool.ToolTip == "Blox Fruit" or string.find(string.lower(tool.Name), "fruit", 1, true) ~= nil
end

local function hasToolInList(char, backpack, list)
	for _, itemName in ipairs(list) do
		if (char and char:FindFirstChild(itemName)) or (backpack and backpack:FindFirstChild(itemName)) then
			return true
		end
	end
	return false
end

local function equipWeapon(mode, isBoss)
	pcall(function()
		local char, hum = getCharacterData()
		if not char or not hum then return end
		local equipped = char:FindFirstChildOfClass("Tool")
		if equipped and isFruitTool(equipped) then
			hum:UnequipTools()
			equipped = nil
		end
		local backpack = LocalPlayer:FindFirstChild("Backpack")
		if not backpack then return end
		local desired = mode
		if _G.AnhSonKaitunConfig.SmartWeapon then
			if mode == "Sword" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.SwordList) then desired = "Melee"
			elseif mode == "Gun" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.GunList) then desired = "Melee"
			elseif isBoss and mode == "Gun" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.GunList) then desired = "Melee" end
		end
		local function tryList(list)
			for _, itemName in ipairs(list) do
				if char:FindFirstChild(itemName) then return true end
				local found = backpack:FindFirstChild(itemName)
				if found and found:IsA("Tool") and not isFruitTool(found) then
					hum:EquipTool(found)
					return true
				end
			end
			return false
		end
		if desired == "Sword" and tryList(_G.AnhSonKaitunConfig.SwordList) then return end
		if desired == "Gun" and tryList(_G.AnhSonKaitunConfig.GunList) then return end
		if equipped and not isFruitTool(equipped) then return end
		for _, tool in ipairs(backpack:GetChildren()) do
			if tool:IsA("Tool") and not isFruitTool(tool) then
				hum:EquipTool(tool)
				return
			end
		end
	end)
end

local function setHoverLock(active)
	pcall(function()
		local _, _, hrp = getCharacterData()
		if not hrp then return end
		local bv = hrp:FindFirstChild("AnhSonHoverVel")
		if active then
			if not bv then
				bv = Instance.new("BodyVelocity")
				bv.Name = "AnhSonHoverVel"
				bv.MaxForce = Vector3.new(0, math.huge, 0)
				bv.Velocity = Vector3.zero
				bv.Parent = hrp
			else
				bv.MaxForce = Vector3.new(0, math.huge, 0)
				bv.Velocity = Vector3.zero
			end
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		elseif bv then
			bv:Destroy()
		end
	end)
end

local function setNoclip(active)
	local char, hum = getCharacterData()
	if not char or not hum then return end
	pcall(function()
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then part.CanCollide = not active end
		end
	end)
end

RunService.Stepped:Connect(function()
	if _G.AnhSonKaitunConfig.AutoFarm or State.IsBusy or State.ActiveTween ~= nil then
		setNoclip(true)
	end
end)

local function tweenTo(targetCFrame, speed)
	pcall(function()
		local _, hum, hrp = getCharacterData()
		if not hum or not hrp then return end
		if State.ActiveTween then State.ActiveTween:Cancel(); State.ActiveTween = nil end
		setHoverLock(true)
		setNoclip(true)
		local dist = (hrp.Position - targetCFrame.Position).Magnitude
		if dist <= 4 then hrp.CFrame = targetCFrame; return end
		local spd = math.clamp(tonumber(speed) or _G.AnhSonKaitunConfig.TweenSpeed or 175, 70, 260)
		local dur = math.clamp(dist / spd, 0.1, 12)
		local tween = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = targetCFrame })
		State.ActiveTween = tween
		local conn = RunService.Heartbeat:Connect(function()
			if hrp and hrp.Parent then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
			end
		end)
		tween:Play()
		tween.Completed:Wait()
		if conn then conn:Disconnect() end
		if State.ActiveTween == tween then State.ActiveTween = nil end
	end)
end

local function isBossEnemy(mob, hum)
	local lower = string.lower(mob.Name)
	local kws = { "boss", "admiral", "king", "queen", "prince", "lord", "warden", "swan", "rip_indra", "keeper", "tyrant" }
	for _, kw in ipairs(kws) do
		if string.find(lower, kw, 1, true) then return true end
	end
	return (hum and hum.MaxHealth >= 15000) or false
end

local function findBestEnemy(requiredName)
	local _, _, hrp = getCharacterData()
	if not hrp then return nil, nil end
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then return nil, nil end
	local bestMob, bestRoot, bestScore = nil, nil, math.huge
	for _, mob in ipairs(enemies:GetChildren()) do
		local hum = mob:FindFirstChildOfClass("Humanoid")
		local root = mob:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and root then
			local isBoss = isBossEnemy(mob, hum)
			local nameOk = (not requiredName or requiredName == "") or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true)
			if nameOk or (_G.AnhSonKaitunConfig.AutoBoss and isBoss) then
				local score = (root.Position - hrp.Position).Magnitude + ((isBoss and _G.AnhSonKaitunConfig.AutoBoss) and -250 or 0)
				if score < bestScore then
					bestScore = score
					bestMob = mob
					bestRoot = root
				end
			end
		end
	end
	return bestMob, bestRoot
end

local function bringMobsAround(centerRoot, requiredName)
	if not _G.AnhSonKaitunConfig.BringMob or not centerRoot or not centerRoot.Parent then return end
	pcall(function()
		local enemies = Workspace:FindFirstChild("Enemies")
		if not enemies then return end
		local radius = _G.AnhSonKaitunConfig.BringRadius or 500
		local maxCount = _G.AnhSonKaitunConfig.MaxBringCount or 40
		local gatherPos = centerRoot.Position + Vector3.new(0, 1.5, 0)
		local count = 0
		for _, mob in ipairs(enemies:GetChildren()) do
			if count >= maxCount then break end
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local root = mob:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root and not isBossEnemy(mob, hum) then
				local nameOk = (not requiredName or requiredName == "") or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true)
				if nameOk and (root.Position - gatherPos).Magnitude <= radius then
					for _, p in ipairs(mob:GetDescendants()) do
						if p:IsA("BasePart") then p.CanCollide = false end
					end
					local angle = (count / math.max(maxCount, 1)) * math.pi * 2
					local r = (root == centerRoot) and 0 or math.min(3.8, 1.2 + (count % 4) * 0.65)
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					root.CFrame = CFrame.new(gatherPos + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r))
					count += 1
				end
			end
		end
	end)
end

local function getAimPoint(centerRoot, requiredName)
	if not centerRoot or not centerRoot.Parent then return nil end
	local sum, n = centerRoot.Position, 1
	local enemies = Workspace:FindFirstChild("Enemies")
	if enemies then
		for _, mob in ipairs(enemies:GetChildren()) do
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local root = mob:FindFirstChild("HumanoidRootPart")
			if root and root ~= centerRoot and hum and hum.Health > 0 and (root.Position - centerRoot.Position).Magnitude <= 60 then
				if not requiredName or requiredName == "" or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true) then
					sum += root.Position
					n += 1
				end
			end
		end
	end
	return sum / n
end

local function fireWeaponPulse(targetRoot)
	pcall(function()
		local char, hum, hrp = getCharacterData()
		if not char or not hum or not hrp then return end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool or isFruitTool(tool) then return end
		if targetRoot and targetRoot.Parent and (hrp.Position - targetRoot.Position).Magnitude <= (_G.AnhSonKaitunConfig.AuraRange or 45) then
			local aimPos = getAimPoint(targetRoot, State.ActiveQuestMob) or targetRoot.Position
			hrp.CFrame = CFrame.lookAt(hrp.Position, aimPos)
		end
		pcall(function() tool:Activate() end)
		local cam = Workspace.CurrentCamera
		local pos = cam and Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5) or Vector2.new(0, 0)
		VirtualUser:CaptureController()
		VirtualUser:Button1Down(pos, cam)
		VirtualUser:Button1Up(pos, cam)
	end)
end

local function landAndRest(restPos, sea)
	State.ActiveAuraTarget = nil
	local _, _, hrp = getCharacterData()
	if not hrp then return end
	local base = restPos or (hrp.Position + Vector3.new(0, 20, 0))
	local restCf = CFrame.new(base + Vector3.new(0, 14, 0))
	if (hrp.Position - restCf.Position).Magnitude > 8 then
		State.IsBusy = true
		tweenTo(restCf, _G.AnhSonKaitunConfig.TweenSpeed)
		State.IsBusy = false
	end
	setHoverLock(true)
	State.Status = "S" .. tostring(sea) .. " | Resting (Wait Spawn)"
	State.MissionTitle = "Kaitun | Resting, Waiting Mob Spawn"
end

local function runSecretQuestStep(sea, level)
	if not _G.AnhSonKaitunConfig.AutoSecretQuest or level < NORMAL_CAP_LEVEL then return false end
	State.Phase = "Secret"
	State.EngineName = "SecretHunt (2800+)"
	if sea ~= 1 then
		State.ActiveAuraTarget = nil
		State.Status = "Return to Sea 1 (2800+)"
		State.MissionTitle = "Secret Quest | Go to First Sea"
		return true
	end
	local _, _, hrp = getCharacterData()
	if not hrp then return true end
	local mob, mobRoot = findBestEnemy(nil)
	if mob and mobRoot then
		local mobHum = mob:FindFirstChildOfClass("Humanoid")
		local isBoss = isBossEnemy(mob, mobHum)
		State.ActiveAuraTarget = mob
		State.Status = "S1 Secret | " .. mob.Name
		State.MissionTitle = "Secret Quest | Clearing " .. mob.Name
		local aim = getAimPoint(mobRoot, nil) or mobRoot.Position
		local goal = CFrame.lookAt(Vector3.new(aim.X, aim.Y + _G.AnhSonKaitunConfig.FarmDistance, aim.Z), aim)
		if (hrp.Position - goal.Position).Magnitude > 4.5 then
			State.IsBusy = true; tweenTo(goal, _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
		else
			setHoverLock(true); hrp.CFrame = goal
		end
		bringMobsAround(mobRoot, nil)
		equipWeapon(_G.AnhSonKaitunConfig.SelectedWeapon, isBoss)
		fireWeaponPulse(mobRoot)
		return true
	end
	State.ActiveAuraTarget = nil
	local spot = SEA1_SECRET_SPOTS[(math.floor(os.clock() / 12) % #SEA1_SECRET_SPOTS) + 1]
	if spot and (hrp.Position - spot.Pos).Magnitude > 22 then
		State.IsBusy = true; tweenTo(CFrame.new(spot.Pos + Vector3.new(0, 6, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
	end
	State.Status = "Secret Check: " .. (spot and spot.Name or "Sea 1")
	State.MissionTitle = "Secret Quest | Scanning Secret Spots"
	return true
end

local function createKaitunGui()
	pcall(function()
		local parentGui = (pcall(function() return CoreGui end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")
		local old = parentGui:FindFirstChild("AnhSonKaitunGui")
		if old then old:Destroy() end

		local gui = Instance.new("ScreenGui")
		gui.Name = "AnhSonKaitunGui"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.Parent = parentGui

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(0, 380, 0, 28)
		topBar.Position = UDim2.new(0.5, -190, 0, 6)
		topBar.BackgroundColor3 = Color3.fromRGB(16, 19, 27)
		topBar.BorderSizePixel = 0
		topBar.Parent = gui
		Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

		local topLbl = Instance.new("TextLabel")
		topLbl.Size = UDim2.new(1, -36, 1, 0)
		topLbl.Position = UDim2.new(0, 12, 0, 0)
		topLbl.BackgroundTransparency = 1
		topLbl.Text = "ANH SON HUD [KAITUN]"
		topLbl.TextColor3 = Color3.fromRGB(240, 244, 252)
		topLbl.Font = Enum.Font.GothamBold
		topLbl.TextSize = 11
		topLbl.TextXAlignment = Enum.TextXAlignment.Left
		topLbl.TextTruncate = Enum.TextTruncate.AtEnd
		topLbl.Parent = topBar

		local toggleBtn = Instance.new("TextButton")
		toggleBtn.Size = UDim2.new(0, 22, 0, 18)
		toggleBtn.Position = UDim2.new(1, -28, 0.5, -9)
		toggleBtn.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
		toggleBtn.BorderSizePixel = 0
		toggleBtn.Text = "^"
		toggleBtn.TextColor3 = Color3.fromRGB(250, 204, 21)
		toggleBtn.Font = Enum.Font.GothamBold
		toggleBtn.TextSize = 10
		toggleBtn.Parent = topBar
		Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 6)

		local card = Instance.new("Frame")
		card.Size = UDim2.new(0, 460, 0, 175)
		card.Position = UDim2.new(0.5, -230, 0.5, -85)
		card.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
		card.BackgroundTransparency = 0.06
		card.BorderSizePixel = 0
		card.Parent = gui
		Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)

		local lvlLbl = Instance.new("TextLabel")
		lvlLbl.Size = UDim2.new(1, -24, 0, 24)
		lvlLbl.Position = UDim2.new(0, 12, 0, 12)
		lvlLbl.BackgroundTransparency = 1
		lvlLbl.Text = "LEVEL: 1 / 2,800"
		lvlLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
		lvlLbl.Font = Enum.Font.GothamBold
		lvlLbl.TextSize = 15
		lvlLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvlLbl.Parent = card

		local misLbl = Instance.new("TextLabel")
		misLbl.Size = UDim2.new(1, -24, 0, 24)
		misLbl.Position = UDim2.new(0, 12, 0, 42)
		misLbl.BackgroundTransparency = 1
		misLbl.Text = State.MissionTitle
		misLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
		misLbl.Font = Enum.Font.GothamBold
		misLbl.TextSize = 13
		misLbl.TextXAlignment = Enum.TextXAlignment.Left
		misLbl.TextTruncate = Enum.TextTruncate.AtEnd
		misLbl.Parent = card

		local qLbl = Instance.new("TextLabel")
		qLbl.Size = UDim2.new(1, -24, 0, 20)
		qLbl.Position = UDim2.new(0, 12, 0, 72)
		qLbl.BackgroundTransparency = 1
		qLbl.Text = State.QuestLine
		qLbl.TextColor3 = Color3.fromRGB(145, 160, 188)
		qLbl.Font = Enum.Font.Gotham
		qLbl.TextSize = 11
		qLbl.TextXAlignment = Enum.TextXAlignment.Left
		qLbl.TextTruncate = Enum.TextTruncate.AtEnd
		qLbl.Parent = card

		local timeLbl = Instance.new("TextLabel")
		timeLbl.Size = UDim2.new(1, -24, 0, 20)
		timeLbl.Position = UDim2.new(0, 12, 0, 98)
		timeLbl.BackgroundTransparency = 1
		timeLbl.Text = "Session: 00:00 | Total: 00:00"
		timeLbl.TextColor3 = Color3.fromRGB(96, 165, 250)
		timeLbl.Font = Enum.Font.GothamBold
		timeLbl.TextSize = 11
		timeLbl.TextXAlignment = Enum.TextXAlignment.Left
		timeLbl.Parent = card

		toggleBtn.MouseButton1Click:Connect(function()
			card.Visible = not card.Visible
			toggleBtn.Text = card.Visible and "^" or "v"
		end)

		task.spawn(function()
			while gui.Parent do
				task.wait(0.35)
				local lvl = getPlayerLevel()
				local _, _, isCap2800 = getPlayerExpProgress()
				local ses = os.clock() - SessionStartClock
				local tot = TotalElapsedBase + ses
				getgenv().AnhSonHudTotalSeconds = tot
				topLbl.Text = string.format("ANH SON HUD [KAITUN] | %s", tostring(State.Status))
				lvlLbl.Text = isCap2800 and string.format("LEVEL: %s / 2,800 (MAX)", formatNumber(lvl)) or string.format("LEVEL: %s / 2,800", formatNumber(lvl))
				misLbl.Text = tostring(State.MissionTitle)
				qLbl.Text = tostring(State.QuestLine)
				timeLbl.Text = string.format("Session: %s | Total: %s", formatClock(ses), formatClock(tot))
			end
		end)
	end)
end

ensureTeamSelected()
redeemCodesOnce()
createKaitunGui()

if LocalPlayer then
	LocalPlayer.Idled:Connect(function()
		if _G.AnhSonKaitunConfig.AntiAFK then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new(0, 0), Workspace.CurrentCamera)
			end)
		end
	end)
end

task.spawn(function()
	local interval = _G.AnhSonKaitunConfig.AttackInterval or 0.01
	while true do
		task.wait(interval)
		if _G.AnhSonKaitunConfig.AutoFarm and State.ActiveAuraTarget and State.ActiveAuraTarget.Parent then
			local hum = State.ActiveAuraTarget:FindFirstChildOfClass("Humanoid")
			local root = State.ActiveAuraTarget:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root then
				fireWeaponPulse(root)
			else
				State.ActiveAuraTarget = nil
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(0.22)
		if _G.AnhSonKaitunConfig.AutoFarm and not State.IsBusy then
			pcall(function()
				ensureTeamSelected()
				local char, hum, hrp = getCharacterData()
				if not char or not hum or not hrp then return end
				if _G.AnhSonKaitunConfig.AutoBuso and not char:FindFirstChild("HasBuso") then
					invokeCommF("Buso")
				end
				local sea = getCurrentSea()
				local level = getPlayerLevel()
				if level >= NORMAL_CAP_LEVEL and runSecretQuestStep(sea, level) then
					return
				end
				local questInfo, nextEntry = pickBestQuest(sea, level)
				if questInfo then
					local nextText = nextEntry and (nextEntry.MobName .. " (Lvl " .. tostring(nextEntry.MinLevel) .. ")") or "Cap 2800"
					State.QuestLine = string.format("Quest: %s | Next: %s | Picked: %s", questInfo.MobName, nextText, questInfo.QuestName)
				end
				if _G.AnhSonKaitunConfig.AutoQuest and questInfo and not hasActiveQuest() then
					State.ActiveAuraTarget = nil
					if questInfo.NpcPos and (hrp.Position - questInfo.NpcPos).Magnitude > 14 then
						State.IsBusy = true; tweenTo(CFrame.new(questInfo.NpcPos + Vector3.new(0, 3, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
					end
					invokeCommF("StartQuest", questInfo.QuestName, questInfo.QuestId)
					task.wait(0.3)
					return
				end
				local reqMob = (questInfo and questInfo.MobName) or nil
				State.ActiveQuestMob = reqMob
				local mob, mobRoot = findBestEnemy(reqMob)
				if not mob or not mobRoot then
					if questInfo and questInfo.MobPos and (hrp.Position - questInfo.MobPos).Magnitude > 30 then
						State.IsBusy = true; tweenTo(CFrame.new(questInfo.MobPos + Vector3.new(0, _G.AnhSonKaitunConfig.FarmDistance + 12, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
						return
					end
					landAndRest(questInfo and questInfo.MobPos, sea)
					return
				end
				State.ActiveAuraTarget = mob
				local mobHum = mob:FindFirstChildOfClass("Humanoid")
				local isBoss = isBossEnemy(mob, mobHum)
				State.Status = "S" .. tostring(sea) .. " | " .. mob.Name
				State.MissionTitle = "Kaitun | Clearing " .. mob.Name
				local aim = getAimPoint(mobRoot, reqMob) or mobRoot.Position
				local goal = CFrame.lookAt(Vector3.new(aim.X, aim.Y + _G.AnhSonKaitunConfig.FarmDistance, aim.Z), aim)
				if (hrp.Position - goal.Position).Magnitude > 4.5 then
					tweenTo(goal, _G.AnhSonKaitunConfig.TweenSpeed)
				else
					setHoverLock(true); hrp.CFrame = goal
				end
				bringMobsAround(mobRoot, reqMob)
				equipWeapon(_G.AnhSonKaitunConfig.SelectedWeapon, isBoss)
				fireWeaponPulse(mobRoot)
			end)
		end
	end
end)local Players = game:GetService("Players")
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
local NORMAL_CAP_LEVEL = 2800

local RawCfg = type(getgenv().Configs) == "table" and getgenv().Configs or {}
if type(RawCfg.Quest) == "table" and RawCfg.Quest["Pull Lerver"] ~= nil and RawCfg.Quest["Pull Lever"] == nil then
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

_G.AnhSonKaitunConfig = {
	NoKey = true,
	Team = normalizeTeam(RawCfg["Team"] or RawCfg["Select Team"]),
	AutoSelectTeam = RawCfg["Auto Team"] ~= false,
	AutoRedeemCode = RawCfg["Auto Redeem Code"] ~= false,
	AutoFarm = RawCfg["Auto Farm"] ~= false,
	AutoQuest = RawCfg["Auto Quest"] ~= false,
	AutoSecretQuest = RawCfg["Auto Secret Quest"] ~= false,
	AutoBoss = RawCfg["Auto Boss"] ~= false,
	AutoChest = RawCfg["Auto Chest"] ~= false,
	BringMob = RawCfg["Bring Mob"] ~= false,
	BringRadius = math.clamp(tonumber(RawCfg["Bring Radius"]) or 500, 80, 950),
	MaxBringCount = math.clamp(tonumber(RawCfg["Max Bring Count"]) or 40, 5, 90),
	AttackInterval = math.max(tonumber(RawCfg["Attack Interval"]) or 0.01, 0.008),
	AuraRange = tonumber(RawCfg["Aura Range"]) or 45,
	AutoStats = RawCfg["Auto Stats"] ~= false,
	SmartWeapon = RawCfg["Smart Weapon"] ~= false,
	AutoBuso = RawCfg["Auto Buso"] ~= false,
	AntiAFK = RawCfg["Anti AFK & Pace Guard"] ~= false,
	AutoLoad = RawCfg["Auto Load"] ~= false,
	HopFruits = RawCfg["Hop Fruits"] == true,
	HopNearEnabled = HopNearCfg.Enabled == true,
	HopNearDistance = tonumber(HopNearCfg.Distance) or 500,
	HopNoTarget = RawCfg["Hop No Target"] == true,
	NoTargetHopDelay = math.max(tonumber(RawCfg["No Target Hop Delay"]) or 25, 10),
	WebhookUrl = tostring(WebhookCfg.URL or ""),
	WebhookInterval = math.max(tonumber(WebhookCfg.Interval) or 300, 30),
	TweenSpeed = math.clamp(tonumber(RawCfg["Tween Speed"]) or 175, 70, 260),
	FarmDistance = tonumber(RawCfg["Farm Distance"]) or 12,
	SelectedWeapon = tostring(RawCfg["Weapon Mode"] or "Melee"),
	SelectedStat = tostring(RawCfg["Stat Target"] or "Melee"),
	SwordList = type(RawCfg.Sword) == "table" and RawCfg.Sword or {},
	GunList = type(RawCfg.Gun) == "table" and RawCfg.Gun or {},
}

local TotalElapsedBase = tonumber(getgenv().AnhSonHudTotalSeconds) or 0
local KAITUN_RAW_URL = "https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonHud.lua"

if _G.AnhSonKaitunConfig.AutoLoad then
	pcall(function()
		local queueFn = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
		if type(queueFn) == "function" then
			queueFn('loadstring(game:HttpGet("' .. KAITUN_RAW_URL .. '"))()')
		end
	end)
end

local State = {
	Status = "Kaitun | Ready",
	BadgeText = "ACTIVE",
	MissionTitle = "Kaitun Auto | Moving to Target Spawn",
	QuestLine = "Quest: Auto | Next: Scaling | Picked: AutoQuest",
	EngineName = "KaitunFarm",
	AuxiliaryText = "Aura 0.01s + Bring 500 + Noclip",
	Phase = "Idle",
	CurrentTarget = nil,
	ActiveAuraTarget = nil,
	ActiveQuestMob = nil,
	IsBusy = false,
	ActiveTween = nil,
	LastHopTime = 0,
	NoTargetSince = nil,
	LastQuestAttempt = 0,
	LastQuestKey = nil,
	CodesRedeemed = false,
	LastLogText = "",
	LastMovePos = nil,
	LastMoveClock = os.clock(),
}

local PLACE_TO_SEA = {
	[2753915549] = 1,
	[4442272183] = 2,
	[7449423635] = 3,
}

local REDEEM_CODES = {
	"Sub2OfficialNoobie", "Fudd10", "Bignq", "StrawHatMaine", "SUB2GAMERROBOT_RESET1",
	"SUB2GAMERROBOT_EXP1", "SUB2NOOBMASTER123", "KittGaming", "Sub2CaptainMaui", "Sub2Fer999",
	"Enyu_is_Pro", "MagicBus", "JCWK", "Starcodeheo", "Bluxxy", "fudd10_v2",
	"SUB2UNCLEKIZARU", "THEGREATACE", "SUB2DAIGROCK", "Axiore", "TantaiGaming",
}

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

local SEA1_SECRET_SPOTS = {
	{ Name = "Pirate Village", Pos = Vector3.new(-1141, 4, 3828) },
	{ Name = "Jungle", Pos = Vector3.new(-1598, 36, 153) },
	{ Name = "Desert Island", Pos = Vector3.new(894, 6, 4390) },
	{ Name = "Magma Village", Pos = Vector3.new(-5313, 12, 8515) },
	{ Name = "Skylands", Pos = Vector3.new(-4841, 718, -2621) },
	{ Name = "Middle Town", Pos = Vector3.new(-655, 8, 1435) },
}

local function formatClock(sec)
	local total = math.max(math.floor(tonumber(sec) or 0), 0)
	local h = math.floor(total / 3600)
	local m = math.floor((total % 3600) / 60)
	local s = total % 60
	return h > 0 and string.format("%02d:%02d:%02d", h, m, s) or string.format("%02d:%02d", m, s)
end

local function formatNumber(n)
	local num = math.floor(tonumber(n) or 0)
	local out = tostring(num)
	while true do
		local k
		out, k = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return out
end

local function getDataFolder()
	local ok, d = pcall(function()
		return LocalPlayer and (LocalPlayer:FindFirstChild("Data") or LocalPlayer:WaitForChild("Data", 5))
	end)
	return ok and d or nil
end

local function getDataValue(name, fallback)
	local ok, v = pcall(function()
		local d = getDataFolder()
		local obj = d and d:FindFirstChild(name)
		if obj and obj:IsA("ValueBase") then return obj.Value end
		local ls = LocalPlayer and LocalPlayer:FindFirstChild("leaderstats")
		local lsObj = ls and ls:FindFirstChild(name)
		if lsObj and lsObj:IsA("ValueBase") then return lsObj.Value end
		return nil
	end)
	return (ok and v ~= nil) and v or fallback
end

local function getPlayerLevel()
	local n = tonumber(getDataValue("Level", nil))
	return (n and n >= 1) and math.floor(n) or 1
end

local function getPlayerExpProgress()
	local lvl = getPlayerLevel()
	if lvl >= NORMAL_CAP_LEVEL then
		return 1, 1, true
	end
	local cur = tonumber(getDataValue("Exp", 0)) or 0
	local req = tonumber(getDataValue("ReqExp", nil)) or tonumber(getDataValue("RequiredExp", nil)) or tonumber(getDataValue("NextExp", nil))
	if not req or req <= 0 then
		req = math.floor(1500 + (lvl ^ 1.45) * 45)
	end
	if cur < 0 then cur = 0 end
	if cur > req and req > 0 then cur = cur % req end
	return cur, math.max(req, 1), false
end

local function getCurrentSea()
	if PLACE_TO_SEA[game.PlaceId] then return PLACE_TO_SEA[game.PlaceId] end
	local lvl = getPlayerLevel()
	if lvl >= 1500 then return 3 elseif lvl >= 700 then return 2 end
	return 1
end

local function pickBestQuest(sea, level)
	local list = QUEST_TABLE[sea]
	if type(list) ~= "table" then return nil, nil end
	local chosen, nextEntry = nil, nil
	for i, entry in ipairs(list) do
		if level >= entry.MinLevel then
			chosen = entry
			nextEntry = list[i + 1]
		else
			if not nextEntry then nextEntry = entry end
			break
		end
	end
	return chosen, nextEntry
end

local function hasActiveQuest()
	local ok, vis = pcall(function()
		local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
		local main = pg and pg:FindFirstChild("Main")
		local q = main and main:FindFirstChild("Quest")
		return q and q.Visible or false
	end)
	return ok and vis == true
end

local function getCharacterData()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp then return char, nil, nil end
	return char, hum, hrp
end

local function invokeCommF(...)
	local args = { ... }
	local ok, res = pcall(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF and commF:IsA("RemoteFunction") then
			return commF:InvokeServer(unpack(args))
		end
	end)
	return ok and res or nil
end

local function ensureTeamSelected()
	if not _G.AnhSonKaitunConfig.AutoSelectTeam then return end
	pcall(function()
		local desired = _G.AnhSonKaitunConfig.Team or "Pirates"
		if LocalPlayer.Team and LocalPlayer.Team.Name == desired then return end
		invokeCommF("SetTeam", desired)
	end)
end

local function redeemCodesOnce()
	if not _G.AnhSonKaitunConfig.AutoRedeemCode or State.CodesRedeemed then return end
	State.CodesRedeemed = true
	task.spawn(function()
		for _, code in ipairs(REDEEM_CODES) do
			pcall(function() invokeCommF("RedeemCode", code) end)
			task.wait(0.18)
		end
	end)
end

local function isFruitTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	return tool.ToolTip == "Blox Fruit" or string.find(string.lower(tool.Name), "fruit", 1, true) ~= nil
end

local function hasToolInList(char, backpack, list)
	for _, itemName in ipairs(list) do
		if (char and char:FindFirstChild(itemName)) or (backpack and backpack:FindFirstChild(itemName)) then
			return true
		end
	end
	return false
end

local function equipWeapon(mode, isBoss)
	pcall(function()
		local char, hum = getCharacterData()
		if not char or not hum then return end
		local equipped = char:FindFirstChildOfClass("Tool")
		if equipped and isFruitTool(equipped) then
			hum:UnequipTools()
			equipped = nil
		end
		local backpack = LocalPlayer:FindFirstChild("Backpack")
		if not backpack then return end
		local desired = mode
		if _G.AnhSonKaitunConfig.SmartWeapon then
			if mode == "Sword" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.SwordList) then desired = "Melee"
			elseif mode == "Gun" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.GunList) then desired = "Melee"
			elseif isBoss and mode == "Gun" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.GunList) then desired = "Melee" end
		end
		local function tryList(list)
			for _, itemName in ipairs(list) do
				if char:FindFirstChild(itemName) then return true end
				local found = backpack:FindFirstChild(itemName)
				if found and found:IsA("Tool") and not isFruitTool(found) then
					hum:EquipTool(found)
					return true
				end
			end
			return false
		end
		if desired == "Sword" and tryList(_G.AnhSonKaitunConfig.SwordList) then return end
		if desired == "Gun" and tryList(_G.AnhSonKaitunConfig.GunList) then return end
		if equipped and not isFruitTool(equipped) then return end
		for _, tool in ipairs(backpack:GetChildren()) do
			if tool:IsA("Tool") and not isFruitTool(tool) then
				hum:EquipTool(tool)
				return
			end
		end
	end)
end

local function setHoverLock(active)
	pcall(function()
		local _, _, hrp = getCharacterData()
		if not hrp then return end
		local bv = hrp:FindFirstChild("AnhSonHoverVel")
		if active then
			if not bv then
				bv = Instance.new("BodyVelocity")
				bv.Name = "AnhSonHoverVel"
				bv.MaxForce = Vector3.new(0, math.huge, 0)
				bv.Velocity = Vector3.zero
				bv.Parent = hrp
			else
				bv.MaxForce = Vector3.new(0, math.huge, 0)
				bv.Velocity = Vector3.zero
			end
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		elseif bv then
			bv:Destroy()
		end
	end)
end

local function setNoclip(active)
	local char, hum = getCharacterData()
	if not char or not hum then return end
	pcall(function()
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then part.CanCollide = not active end
		end
	end)
end

RunService.Stepped:Connect(function()
	if _G.AnhSonKaitunConfig.AutoFarm or State.IsBusy or State.ActiveTween ~= nil then
		setNoclip(true)
	end
end)

local function tweenTo(targetCFrame, speed)
	pcall(function()
		local _, hum, hrp = getCharacterData()
		if not hum or not hrp then return end
		if State.ActiveTween then State.ActiveTween:Cancel(); State.ActiveTween = nil end
		setHoverLock(true)
		setNoclip(true)
		local dist = (hrp.Position - targetCFrame.Position).Magnitude
		if dist <= 4 then hrp.CFrame = targetCFrame; return end
		local spd = math.clamp(tonumber(speed) or _G.AnhSonKaitunConfig.TweenSpeed or 175, 70, 260)
		local dur = math.clamp(dist / spd, 0.1, 12)
		local tween = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = targetCFrame })
		State.ActiveTween = tween
		local conn = RunService.Heartbeat:Connect(function()
			if hrp and hrp.Parent then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
			end
		end)
		tween:Play()
		tween.Completed:Wait()
		if conn then conn:Disconnect() end
		if State.ActiveTween == tween then State.ActiveTween = nil end
	end)
end

local function isBossEnemy(mob, hum)
	local lower = string.lower(mob.Name)
	local kws = { "boss", "admiral", "king", "queen", "prince", "lord", "warden", "swan", "rip_indra", "keeper", "tyrant" }
	for _, kw in ipairs(kws) do
		if string.find(lower, kw, 1, true) then return true end
	end
	return (hum and hum.MaxHealth >= 15000) or false
end

local function findBestEnemy(requiredName)
	local _, _, hrp = getCharacterData()
	if not hrp then return nil, nil end
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then return nil, nil end
	local bestMob, bestRoot, bestScore = nil, nil, math.huge
	for _, mob in ipairs(enemies:GetChildren()) do
		local hum = mob:FindFirstChildOfClass("Humanoid")
		local root = mob:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and root then
			local isBoss = isBossEnemy(mob, hum)
			local nameOk = (not requiredName or requiredName == "") or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true)
			if nameOk or (_G.AnhSonKaitunConfig.AutoBoss and isBoss) then
				local score = (root.Position - hrp.Position).Magnitude + ((isBoss and _G.AnhSonKaitunConfig.AutoBoss) and -250 or 0)
				if score < bestScore then
					bestScore = score
					bestMob = mob
					bestRoot = root
				end
			end
		end
	end
	return bestMob, bestRoot
end

local function bringMobsAround(centerRoot, requiredName)
	if not _G.AnhSonKaitunConfig.BringMob or not centerRoot or not centerRoot.Parent then return end
	pcall(function()
		local enemies = Workspace:FindFirstChild("Enemies")
		if not enemies then return end
		local radius = _G.AnhSonKaitunConfig.BringRadius or 500
		local maxCount = _G.AnhSonKaitunConfig.MaxBringCount or 40
		local gatherPos = centerRoot.Position + Vector3.new(0, 1.5, 0)
		local count = 0
		for _, mob in ipairs(enemies:GetChildren()) do
			if count >= maxCount then break end
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local root = mob:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root and not isBossEnemy(mob, hum) then
				local nameOk = (not requiredName or requiredName == "") or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true)
				if nameOk and (root.Position - gatherPos).Magnitude <= radius then
					for _, p in ipairs(mob:GetDescendants()) do
						if p:IsA("BasePart") then p.CanCollide = false end
					end
					local angle = (count / math.max(maxCount, 1)) * math.pi * 2
					local r = (root == centerRoot) and 0 or math.min(3.8, 1.2 + (count % 4) * 0.65)
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					root.CFrame = CFrame.new(gatherPos + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r))
					count += 1
				end
			end
		end
	end)
end

local function getAimPoint(centerRoot, requiredName)
	if not centerRoot or not centerRoot.Parent then return nil end
	local sum, n = centerRoot.Position, 1
	local enemies = Workspace:FindFirstChild("Enemies")
	if enemies then
		for _, mob in ipairs(enemies:GetChildren()) do
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local root = mob:FindFirstChild("HumanoidRootPart")
			if root and root ~= centerRoot and hum and hum.Health > 0 and (root.Position - centerRoot.Position).Magnitude <= 60 then
				if not requiredName or requiredName == "" or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true) then
					sum += root.Position
					n += 1
				end
			end
		end
	end
	return sum / n
end

local function fireWeaponPulse(targetRoot)
	pcall(function()
		local char, hum, hrp = getCharacterData()
		if not char or not hum or not hrp then return end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool or isFruitTool(tool) then return end
		if targetRoot and targetRoot.Parent and (hrp.Position - targetRoot.Position).Magnitude <= (_G.AnhSonKaitunConfig.AuraRange or 45) then
			local aimPos = getAimPoint(targetRoot, State.ActiveQuestMob) or targetRoot.Position
			hrp.CFrame = CFrame.lookAt(hrp.Position, aimPos)
		end
		pcall(function() tool:Activate() end)
		local cam = Workspace.CurrentCamera
		local pos = cam and Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5) or Vector2.new(0, 0)
		VirtualUser:CaptureController()
		VirtualUser:Button1Down(pos, cam)
		VirtualUser:Button1Up(pos, cam)
	end)
end

local function landAndRest(restPos, sea)
	State.ActiveAuraTarget = nil
	local _, _, hrp = getCharacterData()
	if not hrp then return end
	local base = restPos or (hrp.Position + Vector3.new(0, 20, 0))
	local restCf = CFrame.new(base + Vector3.new(0, 14, 0))
	if (hrp.Position - restCf.Position).Magnitude > 8 then
		State.IsBusy = true
		tweenTo(restCf, _G.AnhSonKaitunConfig.TweenSpeed)
		State.IsBusy = false
	end
	setHoverLock(true)
	State.Status = "S" .. tostring(sea) .. " | Resting (Wait Spawn)"
	State.MissionTitle = "Kaitun | Resting, Waiting Mob Spawn"
end

local function runSecretQuestStep(sea, level)
	if not _G.AnhSonKaitunConfig.AutoSecretQuest or level < NORMAL_CAP_LEVEL then return false end
	State.Phase = "Secret"
	State.EngineName = "SecretHunt (2800+)"
	if sea ~= 1 then
		State.ActiveAuraTarget = nil
		State.Status = "Return to Sea 1 (2800+)"
		State.MissionTitle = "Secret Quest | Go to First Sea"
		return true
	end
	local _, _, hrp = getCharacterData()
	if not hrp then return true end
	local mob, mobRoot = findBestEnemy(nil)
	if mob and mobRoot then
		local mobHum = mob:FindFirstChildOfClass("Humanoid")
		local isBoss = isBossEnemy(mob, mobHum)
		State.ActiveAuraTarget = mob
		State.Status = "S1 Secret | " .. mob.Name
		State.MissionTitle = "Secret Quest | Clearing " .. mob.Name
		local aim = getAimPoint(mobRoot, nil) or mobRoot.Position
		local goal = CFrame.lookAt(Vector3.new(aim.X, aim.Y + _G.AnhSonKaitunConfig.FarmDistance, aim.Z), aim)
		if (hrp.Position - goal.Position).Magnitude > 4.5 then
			State.IsBusy = true; tweenTo(goal, _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
		else
			setHoverLock(true); hrp.CFrame = goal
		end
		bringMobsAround(mobRoot, nil)
		equipWeapon(_G.AnhSonKaitunConfig.SelectedWeapon, isBoss)
		fireWeaponPulse(mobRoot)
		return true
	end
	State.ActiveAuraTarget = nil
	local spot = SEA1_SECRET_SPOTS[(math.floor(os.clock() / 12) % #SEA1_SECRET_SPOTS) + 1]
	if spot and (hrp.Position - spot.Pos).Magnitude > 22 then
		State.IsBusy = true; tweenTo(CFrame.new(spot.Pos + Vector3.new(0, 6, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
	end
	State.Status = "Secret Check: " .. (spot and spot.Name or "Sea 1")
	State.MissionTitle = "Secret Quest | Scanning Secret Spots"
	return true
end

local function createKaitunGui()
	pcall(function()
		local parentGui = (pcall(function() return CoreGui end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")
		local old = parentGui:FindFirstChild("AnhSonKaitunGui")
		if old then old:Destroy() end

		local gui = Instance.new("ScreenGui")
		gui.Name = "AnhSonKaitunGui"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.Parent = parentGui

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(0, 380, 0, 28)
		topBar.Position = UDim2.new(0.5, -190, 0, 6)
		topBar.BackgroundColor3 = Color3.fromRGB(16, 19, 27)
		topBar.BorderSizePixel = 0
		topBar.Parent = gui
		Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

		local topLbl = Instance.new("TextLabel")
		topLbl.Size = UDim2.new(1, -36, 1, 0)
		topLbl.Position = UDim2.new(0, 12, 0, 0)
		topLbl.BackgroundTransparency = 1
		topLbl.Text = "ANH SON HUD [KAITUN]"
		topLbl.TextColor3 = Color3.fromRGB(240, 244, 252)
		topLbl.Font = Enum.Font.GothamBold
		topLbl.TextSize = 11
		topLbl.TextXAlignment = Enum.TextXAlignment.Left
		topLbl.TextTruncate = Enum.TextTruncate.AtEnd
		topLbl.Parent = topBar

		local toggleBtn = Instance.new("TextButton")
		toggleBtn.Size = UDim2.new(0, 22, 0, 18)
		toggleBtn.Position = UDim2.new(1, -28, 0.5, -9)
		toggleBtn.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
		toggleBtn.BorderSizePixel = 0
		toggleBtn.Text = "^"
		toggleBtn.TextColor3 = Color3.fromRGB(250, 204, 21)
		toggleBtn.Font = Enum.Font.GothamBold
		toggleBtn.TextSize = 10
		toggleBtn.Parent = topBar
		Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 6)

		local card = Instance.new("Frame")
		card.Size = UDim2.new(0, 460, 0, 175)
		card.Position = UDim2.new(0.5, -230, 0.5, -85)
		card.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
		card.BackgroundTransparency = 0.06
		card.BorderSizePixel = 0
		card.Parent = gui
		Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)

		local lvlLbl = Instance.new("TextLabel")
		lvlLbl.Size = UDim2.new(1, -24, 0, 24)
		lvlLbl.Position = UDim2.new(0, 12, 0, 12)
		lvlLbl.BackgroundTransparency = 1
		lvlLbl.Text = "LEVEL: 1 / 2,800"
		lvlLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
		lvlLbl.Font = Enum.Font.GothamBold
		lvlLbl.TextSize = 15
		lvlLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvlLbl.Parent = card

		local misLbl = Instance.new("TextLabel")
		misLbl.Size = UDim2.new(1, -24, 0, 24)
		misLbl.Position = UDim2.new(0, 12, 0, 42)
		misLbl.BackgroundTransparency = 1
		misLbl.Text = State.MissionTitle
		misLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
		misLbl.Font = Enum.Font.GothamBold
		misLbl.TextSize = 13
		misLbl.TextXAlignment = Enum.TextXAlignment.Left
		misLbl.TextTruncate = Enum.TextTruncate.AtEnd
		misLbl.Parent = card

		local qLbl = Instance.new("TextLabel")
		qLbl.Size = UDim2.new(1, -24, 0, 20)
		qLbl.Position = UDim2.new(0, 12, 0, 72)
		qLbl.BackgroundTransparency = 1
		qLbl.Text = State.QuestLine
		qLbl.TextColor3 = Color3.fromRGB(145, 160, 188)
		qLbl.Font = Enum.Font.Gotham
		qLbl.TextSize = 11
		qLbl.TextXAlignment = Enum.TextXAlignment.Left
		qLbl.TextTruncate = Enum.TextTruncate.AtEnd
		qLbl.Parent = card

		local timeLbl = Instance.new("TextLabel")
		timeLbl.Size = UDim2.new(1, -24, 0, 20)
		timeLbl.Position = UDim2.new(0, 12, 0, 98)
		timeLbl.BackgroundTransparency = 1
		timeLbl.Text = "Session: 00:00 | Total: 00:00"
		timeLbl.TextColor3 = Color3.fromRGB(96, 165, 250)
		timeLbl.Font = Enum.Font.GothamBold
		timeLbl.TextSize = 11
		timeLbl.TextXAlignment = Enum.TextXAlignment.Left
		timeLbl.Parent = card

		toggleBtn.MouseButton1Click:Connect(function()
			card.Visible = not card.Visible
			toggleBtn.Text = card.Visible and "^" or "v"
		end)

		task.spawn(function()
			while gui.Parent do
				task.wait(0.35)
				local lvl = getPlayerLevel()
				local _, _, isCap2800 = getPlayerExpProgress()
				local ses = os.clock() - SessionStartClock
				local tot = TotalElapsedBase + ses
				getgenv().AnhSonHudTotalSeconds = tot
				topLbl.Text = string.format("ANH SON HUD [KAITUN] | %s", tostring(State.Status))
				lvlLbl.Text = isCap2800 and string.format("LEVEL: %s / 2,800 (MAX)", formatNumber(lvl)) or string.format("LEVEL: %s / 2,800", formatNumber(lvl))
				misLbl.Text = tostring(State.MissionTitle)
				qLbl.Text = tostring(State.QuestLine)
				timeLbl.Text = string.format("Session: %s | Total: %s", formatClock(ses), formatClock(tot))
			end
		end)
	end)
end

ensureTeamSelected()
redeemCodesOnce()
createKaitunGui()

if LocalPlayer then
	LocalPlayer.Idled:Connect(function()
		if _G.AnhSonKaitunConfig.AntiAFK then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new(0, 0), Workspace.CurrentCamera)
			end)
		end
	end)
end

task.spawn(function()
	local interval = _G.AnhSonKaitunConfig.AttackInterval or 0.01
	while true do
		task.wait(interval)
		if _G.AnhSonKaitunConfig.AutoFarm and State.ActiveAuraTarget and State.ActiveAuraTarget.Parent then
			local hum = State.ActiveAuraTarget:FindFirstChildOfClass("Humanoid")
			local root = State.ActiveAuraTarget:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root then
				fireWeaponPulse(root)
			else
				State.ActiveAuraTarget = nil
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(0.22)
		if _G.AnhSonKaitunConfig.AutoFarm and not State.IsBusy then
			pcall(function()
				ensureTeamSelected()
				local char, hum, hrp = getCharacterData()
				if not char or not hum or not hrp then return end
				if _G.AnhSonKaitunConfig.AutoBuso and not char:FindFirstChild("HasBuso") then
					invokeCommF("Buso")
				end
				local sea = getCurrentSea()
				local level = getPlayerLevel()
				if level >= NORMAL_CAP_LEVEL and runSecretQuestStep(sea, level) then
					return
				end
				local questInfo, nextEntry = pickBestQuest(sea, level)
				if questInfo then
					local nextText = nextEntry and (nextEntry.MobName .. " (Lvl " .. tostring(nextEntry.MinLevel) .. ")") or "Cap 2800"
					State.QuestLine = string.format("Quest: %s | Next: %s | Picked: %s", questInfo.MobName, nextText, questInfo.QuestName)
				end
				if _G.AnhSonKaitunConfig.AutoQuest and questInfo and not hasActiveQuest() then
					State.ActiveAuraTarget = nil
					if questInfo.NpcPos and (hrp.Position - questInfo.NpcPos).Magnitude > 14 then
						State.IsBusy = true; tweenTo(CFrame.new(questInfo.NpcPos + Vector3.new(0, 3, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
					end
					invokeCommF("StartQuest", questInfo.QuestName, questInfo.QuestId)
					task.wait(0.3)
					return
				end
				local reqMob = (questInfo and questInfo.MobName) or nil
				State.ActiveQuestMob = reqMob
				local mob, mobRoot = findBestEnemy(reqMob)
				if not mob or not mobRoot then
					if questInfo and questInfo.MobPos and (hrp.Position - questInfo.MobPos).Magnitude > 30 then
						State.IsBusy = true; tweenTo(CFrame.new(questInfo.MobPos + Vector3.new(0, _G.AnhSonKaitunConfig.FarmDistance + 12, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
						return
					end
					landAndRest(questInfo and questInfo.MobPos, sea)
					return
				end
				State.ActiveAuraTarget = mob
				local mobHum = mob:FindFirstChildOfClass("Humanoid")
				local isBoss = isBossEnemy(mob, mobHum)
				State.Status = "S" .. tostring(sea) .. " | " .. mob.Name
				State.MissionTitle = "Kaitun | Clearing " .. mob.Name
				local aim = getAimPoint(mobRoot, reqMob) or mobRoot.Position
				local goal = CFrame.lookAt(Vector3.new(aim.X, aim.Y + _G.AnhSonKaitunConfig.FarmDistance, aim.Z), aim)
				if (hrp.Position - goal.Position).Magnitude > 4.5 then
					tweenTo(goal, _G.AnhSonKaitunConfig.TweenSpeed)
				else
					setHoverLock(true); hrp.CFrame = goal
				end
				bringMobsAround(mobRoot, reqMob)
				equipWeapon(_G.AnhSonKaitunConfig.SelectedWeapon, isBoss)
				fireWeaponPulse(mobRoot)
			end)
		end
	end
end)local Players = game:GetService("Players")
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
local NORMAL_CAP_LEVEL = 2800

local RawCfg = type(getgenv().Configs) == "table" and getgenv().Configs or {}
if type(RawCfg.Quest) == "table" and RawCfg.Quest["Pull Lerver"] ~= nil and RawCfg.Quest["Pull Lever"] == nil then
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

_G.AnhSonKaitunConfig = {
	NoKey = true,
	Team = normalizeTeam(RawCfg["Team"] or RawCfg["Select Team"]),
	AutoSelectTeam = RawCfg["Auto Team"] ~= false,
	AutoRedeemCode = RawCfg["Auto Redeem Code"] ~= false,
	AutoFarm = RawCfg["Auto Farm"] ~= false,
	AutoQuest = RawCfg["Auto Quest"] ~= false,
	AutoSecretQuest = RawCfg["Auto Secret Quest"] ~= false,
	AutoBoss = RawCfg["Auto Boss"] ~= false,
	AutoChest = RawCfg["Auto Chest"] ~= false,
	BringMob = RawCfg["Bring Mob"] ~= false,
	BringRadius = math.clamp(tonumber(RawCfg["Bring Radius"]) or 500, 80, 950),
	MaxBringCount = math.clamp(tonumber(RawCfg["Max Bring Count"]) or 40, 5, 90),
	AttackInterval = math.max(tonumber(RawCfg["Attack Interval"]) or 0.01, 0.008),
	AuraRange = tonumber(RawCfg["Aura Range"]) or 45,
	AutoStats = RawCfg["Auto Stats"] ~= false,
	SmartWeapon = RawCfg["Smart Weapon"] ~= false,
	AutoBuso = RawCfg["Auto Buso"] ~= false,
	AntiAFK = RawCfg["Anti AFK & Pace Guard"] ~= false,
	AutoLoad = RawCfg["Auto Load"] ~= false,
	HopFruits = RawCfg["Hop Fruits"] == true,
	HopNearEnabled = HopNearCfg.Enabled == true,
	HopNearDistance = tonumber(HopNearCfg.Distance) or 500,
	HopNoTarget = RawCfg["Hop No Target"] == true,
	NoTargetHopDelay = math.max(tonumber(RawCfg["No Target Hop Delay"]) or 25, 10),
	WebhookUrl = tostring(WebhookCfg.URL or ""),
	WebhookInterval = math.max(tonumber(WebhookCfg.Interval) or 300, 30),
	TweenSpeed = math.clamp(tonumber(RawCfg["Tween Speed"]) or 175, 70, 260),
	FarmDistance = tonumber(RawCfg["Farm Distance"]) or 12,
	SelectedWeapon = tostring(RawCfg["Weapon Mode"] or "Melee"),
	SelectedStat = tostring(RawCfg["Stat Target"] or "Melee"),
	SwordList = type(RawCfg.Sword) == "table" and RawCfg.Sword or {},
	GunList = type(RawCfg.Gun) == "table" and RawCfg.Gun or {},
}

local TotalElapsedBase = tonumber(getgenv().AnhSonHudTotalSeconds) or 0
local KAITUN_RAW_URL = "https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonHud.lua"

if _G.AnhSonKaitunConfig.AutoLoad then
	pcall(function()
		local queueFn = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
		if type(queueFn) == "function" then
			queueFn('loadstring(game:HttpGet("' .. KAITUN_RAW_URL .. '"))()')
		end
	end)
end

local State = {
	Status = "Kaitun | Ready",
	BadgeText = "ACTIVE",
	MissionTitle = "Kaitun Auto | Moving to Target Spawn",
	QuestLine = "Quest: Auto | Next: Scaling | Picked: AutoQuest",
	EngineName = "KaitunFarm",
	AuxiliaryText = "Aura 0.01s + Bring 500 + Noclip",
	Phase = "Idle",
	CurrentTarget = nil,
	ActiveAuraTarget = nil,
	ActiveQuestMob = nil,
	IsBusy = false,
	ActiveTween = nil,
	LastHopTime = 0,
	NoTargetSince = nil,
	LastQuestAttempt = 0,
	LastQuestKey = nil,
	CodesRedeemed = false,
	LastLogText = "",
	LastMovePos = nil,
	LastMoveClock = os.clock(),
}

local PLACE_TO_SEA = {
	[2753915549] = 1,
	[4442272183] = 2,
	[7449423635] = 3,
}

local REDEEM_CODES = {
	"Sub2OfficialNoobie", "Fudd10", "Bignq", "StrawHatMaine", "SUB2GAMERROBOT_RESET1",
	"SUB2GAMERROBOT_EXP1", "SUB2NOOBMASTER123", "KittGaming", "Sub2CaptainMaui", "Sub2Fer999",
	"Enyu_is_Pro", "MagicBus", "JCWK", "Starcodeheo", "Bluxxy", "fudd10_v2",
	"SUB2UNCLEKIZARU", "THEGREATACE", "SUB2DAIGROCK", "Axiore", "TantaiGaming",
}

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

local SEA1_SECRET_SPOTS = {
	{ Name = "Pirate Village", Pos = Vector3.new(-1141, 4, 3828) },
	{ Name = "Jungle", Pos = Vector3.new(-1598, 36, 153) },
	{ Name = "Desert Island", Pos = Vector3.new(894, 6, 4390) },
	{ Name = "Magma Village", Pos = Vector3.new(-5313, 12, 8515) },
	{ Name = "Skylands", Pos = Vector3.new(-4841, 718, -2621) },
	{ Name = "Middle Town", Pos = Vector3.new(-655, 8, 1435) },
}

local function formatClock(sec)
	local total = math.max(math.floor(tonumber(sec) or 0), 0)
	local h = math.floor(total / 3600)
	local m = math.floor((total % 3600) / 60)
	local s = total % 60
	return h > 0 and string.format("%02d:%02d:%02d", h, m, s) or string.format("%02d:%02d", m, s)
end

local function formatNumber(n)
	local num = math.floor(tonumber(n) or 0)
	local out = tostring(num)
	while true do
		local k
		out, k = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return out
end

local function getDataFolder()
	local ok, d = pcall(function()
		return LocalPlayer and (LocalPlayer:FindFirstChild("Data") or LocalPlayer:WaitForChild("Data", 5))
	end)
	return ok and d or nil
end

local function getDataValue(name, fallback)
	local ok, v = pcall(function()
		local d = getDataFolder()
		local obj = d and d:FindFirstChild(name)
		if obj and obj:IsA("ValueBase") then return obj.Value end
		local ls = LocalPlayer and LocalPlayer:FindFirstChild("leaderstats")
		local lsObj = ls and ls:FindFirstChild(name)
		if lsObj and lsObj:IsA("ValueBase") then return lsObj.Value end
		return nil
	end)
	return (ok and v ~= nil) and v or fallback
end

local function getPlayerLevel()
	local n = tonumber(getDataValue("Level", nil))
	return (n and n >= 1) and math.floor(n) or 1
end

local function getPlayerExpProgress()
	local lvl = getPlayerLevel()
	if lvl >= NORMAL_CAP_LEVEL then
		return 1, 1, true
	end
	local cur = tonumber(getDataValue("Exp", 0)) or 0
	local req = tonumber(getDataValue("ReqExp", nil)) or tonumber(getDataValue("RequiredExp", nil)) or tonumber(getDataValue("NextExp", nil))
	if not req or req <= 0 then
		req = math.floor(1500 + (lvl ^ 1.45) * 45)
	end
	if cur < 0 then cur = 0 end
	if cur > req and req > 0 then cur = cur % req end
	return cur, math.max(req, 1), false
end

local function getCurrentSea()
	if PLACE_TO_SEA[game.PlaceId] then return PLACE_TO_SEA[game.PlaceId] end
	local lvl = getPlayerLevel()
	if lvl >= 1500 then return 3 elseif lvl >= 700 then return 2 end
	return 1
end

local function pickBestQuest(sea, level)
	local list = QUEST_TABLE[sea]
	if type(list) ~= "table" then return nil, nil end
	local chosen, nextEntry = nil, nil
	for i, entry in ipairs(list) do
		if level >= entry.MinLevel then
			chosen = entry
			nextEntry = list[i + 1]
		else
			if not nextEntry then nextEntry = entry end
			break
		end
	end
	return chosen, nextEntry
end

local function hasActiveQuest()
	local ok, vis = pcall(function()
		local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
		local main = pg and pg:FindFirstChild("Main")
		local q = main and main:FindFirstChild("Quest")
		return q and q.Visible or false
	end)
	return ok and vis == true
end

local function getCharacterData()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp then return char, nil, nil end
	return char, hum, hrp
end

local function invokeCommF(...)
	local args = { ... }
	local ok, res = pcall(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF and commF:IsA("RemoteFunction") then
			return commF:InvokeServer(unpack(args))
		end
	end)
	return ok and res or nil
end

local function ensureTeamSelected()
	if not _G.AnhSonKaitunConfig.AutoSelectTeam then return end
	pcall(function()
		local desired = _G.AnhSonKaitunConfig.Team or "Pirates"
		if LocalPlayer.Team and LocalPlayer.Team.Name == desired then return end
		invokeCommF("SetTeam", desired)
	end)
end

local function redeemCodesOnce()
	if not _G.AnhSonKaitunConfig.AutoRedeemCode or State.CodesRedeemed then return end
	State.CodesRedeemed = true
	task.spawn(function()
		for _, code in ipairs(REDEEM_CODES) do
			pcall(function() invokeCommF("RedeemCode", code) end)
			task.wait(0.18)
		end
	end)
end

local function isFruitTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	return tool.ToolTip == "Blox Fruit" or string.find(string.lower(tool.Name), "fruit", 1, true) ~= nil
end

local function hasToolInList(char, backpack, list)
	for _, itemName in ipairs(list) do
		if (char and char:FindFirstChild(itemName)) or (backpack and backpack:FindFirstChild(itemName)) then
			return true
		end
	end
	return false
end

local function equipWeapon(mode, isBoss)
	pcall(function()
		local char, hum = getCharacterData()
		if not char or not hum then return end
		local equipped = char:FindFirstChildOfClass("Tool")
		if equipped and isFruitTool(equipped) then
			hum:UnequipTools()
			equipped = nil
		end
		local backpack = LocalPlayer:FindFirstChild("Backpack")
		if not backpack then return end
		local desired = mode
		if _G.AnhSonKaitunConfig.SmartWeapon then
			if mode == "Sword" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.SwordList) then desired = "Melee"
			elseif mode == "Gun" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.GunList) then desired = "Melee"
			elseif isBoss and mode == "Gun" and not hasToolInList(char, backpack, _G.AnhSonKaitunConfig.GunList) then desired = "Melee" end
		end
		local function tryList(list)
			for _, itemName in ipairs(list) do
				if char:FindFirstChild(itemName) then return true end
				local found = backpack:FindFirstChild(itemName)
				if found and found:IsA("Tool") and not isFruitTool(found) then
					hum:EquipTool(found)
					return true
				end
			end
			return false
		end
		if desired == "Sword" and tryList(_G.AnhSonKaitunConfig.SwordList) then return end
		if desired == "Gun" and tryList(_G.AnhSonKaitunConfig.GunList) then return end
		if equipped and not isFruitTool(equipped) then return end
		for _, tool in ipairs(backpack:GetChildren()) do
			if tool:IsA("Tool") and not isFruitTool(tool) then
				hum:EquipTool(tool)
				return
			end
		end
	end)
end

local function setHoverLock(active)
	pcall(function()
		local _, _, hrp = getCharacterData()
		if not hrp then return end
		local bv = hrp:FindFirstChild("AnhSonHoverVel")
		if active then
			if not bv then
				bv = Instance.new("BodyVelocity")
				bv.Name = "AnhSonHoverVel"
				bv.MaxForce = Vector3.new(0, math.huge, 0)
				bv.Velocity = Vector3.zero
				bv.Parent = hrp
			else
				bv.MaxForce = Vector3.new(0, math.huge, 0)
				bv.Velocity = Vector3.zero
			end
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		elseif bv then
			bv:Destroy()
		end
	end)
end

local function setNoclip(active)
	local char, hum = getCharacterData()
	if not char or not hum then return end
	pcall(function()
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then part.CanCollide = not active end
		end
	end)
end

RunService.Stepped:Connect(function()
	if _G.AnhSonKaitunConfig.AutoFarm or State.IsBusy or State.ActiveTween ~= nil then
		setNoclip(true)
	end
end)

local function tweenTo(targetCFrame, speed)
	pcall(function()
		local _, hum, hrp = getCharacterData()
		if not hum or not hrp then return end
		if State.ActiveTween then State.ActiveTween:Cancel(); State.ActiveTween = nil end
		setHoverLock(true)
		setNoclip(true)
		local dist = (hrp.Position - targetCFrame.Position).Magnitude
		if dist <= 4 then hrp.CFrame = targetCFrame; return end
		local spd = math.clamp(tonumber(speed) or _G.AnhSonKaitunConfig.TweenSpeed or 175, 70, 260)
		local dur = math.clamp(dist / spd, 0.1, 12)
		local tween = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = targetCFrame })
		State.ActiveTween = tween
		local conn = RunService.Heartbeat:Connect(function()
			if hrp and hrp.Parent then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
			end
		end)
		tween:Play()
		tween.Completed:Wait()
		if conn then conn:Disconnect() end
		if State.ActiveTween == tween then State.ActiveTween = nil end
	end)
end

local function isBossEnemy(mob, hum)
	local lower = string.lower(mob.Name)
	local kws = { "boss", "admiral", "king", "queen", "prince", "lord", "warden", "swan", "rip_indra", "keeper", "tyrant" }
	for _, kw in ipairs(kws) do
		if string.find(lower, kw, 1, true) then return true end
	end
	return (hum and hum.MaxHealth >= 15000) or false
end

local function findBestEnemy(requiredName)
	local _, _, hrp = getCharacterData()
	if not hrp then return nil, nil end
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then return nil, nil end
	local bestMob, bestRoot, bestScore = nil, nil, math.huge
	for _, mob in ipairs(enemies:GetChildren()) do
		local hum = mob:FindFirstChildOfClass("Humanoid")
		local root = mob:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and root then
			local isBoss = isBossEnemy(mob, hum)
			local nameOk = (not requiredName or requiredName == "") or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true)
			if nameOk or (_G.AnhSonKaitunConfig.AutoBoss and isBoss) then
				local score = (root.Position - hrp.Position).Magnitude + ((isBoss and _G.AnhSonKaitunConfig.AutoBoss) and -250 or 0)
				if score < bestScore then
					bestScore = score
					bestMob = mob
					bestRoot = root
				end
			end
		end
	end
	return bestMob, bestRoot
end

local function bringMobsAround(centerRoot, requiredName)
	if not _G.AnhSonKaitunConfig.BringMob or not centerRoot or not centerRoot.Parent then return end
	pcall(function()
		local enemies = Workspace:FindFirstChild("Enemies")
		if not enemies then return end
		local radius = _G.AnhSonKaitunConfig.BringRadius or 500
		local maxCount = _G.AnhSonKaitunConfig.MaxBringCount or 40
		local gatherPos = centerRoot.Position + Vector3.new(0, 1.5, 0)
		local count = 0
		for _, mob in ipairs(enemies:GetChildren()) do
			if count >= maxCount then break end
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local root = mob:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root and not isBossEnemy(mob, hum) then
				local nameOk = (not requiredName or requiredName == "") or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true)
				if nameOk and (root.Position - gatherPos).Magnitude <= radius then
					for _, p in ipairs(mob:GetDescendants()) do
						if p:IsA("BasePart") then p.CanCollide = false end
					end
					local angle = (count / math.max(maxCount, 1)) * math.pi * 2
					local r = (root == centerRoot) and 0 or math.min(3.8, 1.2 + (count % 4) * 0.65)
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					root.CFrame = CFrame.new(gatherPos + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r))
					count += 1
				end
			end
		end
	end)
end

local function getAimPoint(centerRoot, requiredName)
	if not centerRoot or not centerRoot.Parent then return nil end
	local sum, n = centerRoot.Position, 1
	local enemies = Workspace:FindFirstChild("Enemies")
	if enemies then
		for _, mob in ipairs(enemies:GetChildren()) do
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local root = mob:FindFirstChild("HumanoidRootPart")
			if root and root ~= centerRoot and hum and hum.Health > 0 and (root.Position - centerRoot.Position).Magnitude <= 60 then
				if not requiredName or requiredName == "" or string.find(string.lower(mob.Name), string.lower(requiredName), 1, true) then
					sum += root.Position
					n += 1
				end
			end
		end
	end
	return sum / n
end

local function fireWeaponPulse(targetRoot)
	pcall(function()
		local char, hum, hrp = getCharacterData()
		if not char or not hum or not hrp then return end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool or isFruitTool(tool) then return end
		if targetRoot and targetRoot.Parent and (hrp.Position - targetRoot.Position).Magnitude <= (_G.AnhSonKaitunConfig.AuraRange or 45) then
			local aimPos = getAimPoint(targetRoot, State.ActiveQuestMob) or targetRoot.Position
			hrp.CFrame = CFrame.lookAt(hrp.Position, aimPos)
		end
		pcall(function() tool:Activate() end)
		local cam = Workspace.CurrentCamera
		local pos = cam and Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5) or Vector2.new(0, 0)
		VirtualUser:CaptureController()
		VirtualUser:Button1Down(pos, cam)
		VirtualUser:Button1Up(pos, cam)
	end)
end

local function landAndRest(restPos, sea)
	State.ActiveAuraTarget = nil
	local _, _, hrp = getCharacterData()
	if not hrp then return end
	local base = restPos or (hrp.Position + Vector3.new(0, 20, 0))
	local restCf = CFrame.new(base + Vector3.new(0, 14, 0))
	if (hrp.Position - restCf.Position).Magnitude > 8 then
		State.IsBusy = true
		tweenTo(restCf, _G.AnhSonKaitunConfig.TweenSpeed)
		State.IsBusy = false
	end
	setHoverLock(true)
	State.Status = "S" .. tostring(sea) .. " | Resting (Wait Spawn)"
	State.MissionTitle = "Kaitun | Resting, Waiting Mob Spawn"
end

local function runSecretQuestStep(sea, level)
	if not _G.AnhSonKaitunConfig.AutoSecretQuest or level < NORMAL_CAP_LEVEL then return false end
	State.Phase = "Secret"
	State.EngineName = "SecretHunt (2800+)"
	if sea ~= 1 then
		State.ActiveAuraTarget = nil
		State.Status = "Return to Sea 1 (2800+)"
		State.MissionTitle = "Secret Quest | Go to First Sea"
		return true
	end
	local _, _, hrp = getCharacterData()
	if not hrp then return true end
	local mob, mobRoot = findBestEnemy(nil)
	if mob and mobRoot then
		local mobHum = mob:FindFirstChildOfClass("Humanoid")
		local isBoss = isBossEnemy(mob, mobHum)
		State.ActiveAuraTarget = mob
		State.Status = "S1 Secret | " .. mob.Name
		State.MissionTitle = "Secret Quest | Clearing " .. mob.Name
		local aim = getAimPoint(mobRoot, nil) or mobRoot.Position
		local goal = CFrame.lookAt(Vector3.new(aim.X, aim.Y + _G.AnhSonKaitunConfig.FarmDistance, aim.Z), aim)
		if (hrp.Position - goal.Position).Magnitude > 4.5 then
			State.IsBusy = true; tweenTo(goal, _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
		else
			setHoverLock(true); hrp.CFrame = goal
		end
		bringMobsAround(mobRoot, nil)
		equipWeapon(_G.AnhSonKaitunConfig.SelectedWeapon, isBoss)
		fireWeaponPulse(mobRoot)
		return true
	end
	State.ActiveAuraTarget = nil
	local spot = SEA1_SECRET_SPOTS[(math.floor(os.clock() / 12) % #SEA1_SECRET_SPOTS) + 1]
	if spot and (hrp.Position - spot.Pos).Magnitude > 22 then
		State.IsBusy = true; tweenTo(CFrame.new(spot.Pos + Vector3.new(0, 6, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
	end
	State.Status = "Secret Check: " .. (spot and spot.Name or "Sea 1")
	State.MissionTitle = "Secret Quest | Scanning Secret Spots"
	return true
end

local function createKaitunGui()
	pcall(function()
		local parentGui = (pcall(function() return CoreGui end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")
		local old = parentGui:FindFirstChild("AnhSonKaitunGui")
		if old then old:Destroy() end

		local gui = Instance.new("ScreenGui")
		gui.Name = "AnhSonKaitunGui"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.Parent = parentGui

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(0, 380, 0, 28)
		topBar.Position = UDim2.new(0.5, -190, 0, 6)
		topBar.BackgroundColor3 = Color3.fromRGB(16, 19, 27)
		topBar.BorderSizePixel = 0
		topBar.Parent = gui
		Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

		local topLbl = Instance.new("TextLabel")
		topLbl.Size = UDim2.new(1, -36, 1, 0)
		topLbl.Position = UDim2.new(0, 12, 0, 0)
		topLbl.BackgroundTransparency = 1
		topLbl.Text = "ANH SON HUD [KAITUN]"
		topLbl.TextColor3 = Color3.fromRGB(240, 244, 252)
		topLbl.Font = Enum.Font.GothamBold
		topLbl.TextSize = 11
		topLbl.TextXAlignment = Enum.TextXAlignment.Left
		topLbl.TextTruncate = Enum.TextTruncate.AtEnd
		topLbl.Parent = topBar

		local toggleBtn = Instance.new("TextButton")
		toggleBtn.Size = UDim2.new(0, 22, 0, 18)
		toggleBtn.Position = UDim2.new(1, -28, 0.5, -9)
		toggleBtn.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
		toggleBtn.BorderSizePixel = 0
		toggleBtn.Text = "^"
		toggleBtn.TextColor3 = Color3.fromRGB(250, 204, 21)
		toggleBtn.Font = Enum.Font.GothamBold
		toggleBtn.TextSize = 10
		toggleBtn.Parent = topBar
		Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 6)

		local card = Instance.new("Frame")
		card.Size = UDim2.new(0, 460, 0, 175)
		card.Position = UDim2.new(0.5, -230, 0.5, -85)
		card.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
		card.BackgroundTransparency = 0.06
		card.BorderSizePixel = 0
		card.Parent = gui
		Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)

		local lvlLbl = Instance.new("TextLabel")
		lvlLbl.Size = UDim2.new(1, -24, 0, 24)
		lvlLbl.Position = UDim2.new(0, 12, 0, 12)
		lvlLbl.BackgroundTransparency = 1
		lvlLbl.Text = "LEVEL: 1 / 2,800"
		lvlLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
		lvlLbl.Font = Enum.Font.GothamBold
		lvlLbl.TextSize = 15
		lvlLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvlLbl.Parent = card

		local misLbl = Instance.new("TextLabel")
		misLbl.Size = UDim2.new(1, -24, 0, 24)
		misLbl.Position = UDim2.new(0, 12, 0, 42)
		misLbl.BackgroundTransparency = 1
		misLbl.Text = State.MissionTitle
		misLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
		misLbl.Font = Enum.Font.GothamBold
		misLbl.TextSize = 13
		misLbl.TextXAlignment = Enum.TextXAlignment.Left
		misLbl.TextTruncate = Enum.TextTruncate.AtEnd
		misLbl.Parent = card

		local qLbl = Instance.new("TextLabel")
		qLbl.Size = UDim2.new(1, -24, 0, 20)
		qLbl.Position = UDim2.new(0, 12, 0, 72)
		qLbl.BackgroundTransparency = 1
		qLbl.Text = State.QuestLine
		qLbl.TextColor3 = Color3.fromRGB(145, 160, 188)
		qLbl.Font = Enum.Font.Gotham
		qLbl.TextSize = 11
		qLbl.TextXAlignment = Enum.TextXAlignment.Left
		qLbl.TextTruncate = Enum.TextTruncate.AtEnd
		qLbl.Parent = card

		local timeLbl = Instance.new("TextLabel")
		timeLbl.Size = UDim2.new(1, -24, 0, 20)
		timeLbl.Position = UDim2.new(0, 12, 0, 98)
		timeLbl.BackgroundTransparency = 1
		timeLbl.Text = "Session: 00:00 | Total: 00:00"
		timeLbl.TextColor3 = Color3.fromRGB(96, 165, 250)
		timeLbl.Font = Enum.Font.GothamBold
		timeLbl.TextSize = 11
		timeLbl.TextXAlignment = Enum.TextXAlignment.Left
		timeLbl.Parent = card

		toggleBtn.MouseButton1Click:Connect(function()
			card.Visible = not card.Visible
			toggleBtn.Text = card.Visible and "^" or "v"
		end)

		task.spawn(function()
			while gui.Parent do
				task.wait(0.35)
				local lvl = getPlayerLevel()
				local _, _, isCap2800 = getPlayerExpProgress()
				local ses = os.clock() - SessionStartClock
				local tot = TotalElapsedBase + ses
				getgenv().AnhSonHudTotalSeconds = tot
				topLbl.Text = string.format("ANH SON HUD [KAITUN] | %s", tostring(State.Status))
				lvlLbl.Text = isCap2800 and string.format("LEVEL: %s / 2,800 (MAX)", formatNumber(lvl)) or string.format("LEVEL: %s / 2,800", formatNumber(lvl))
				misLbl.Text = tostring(State.MissionTitle)
				qLbl.Text = tostring(State.QuestLine)
				timeLbl.Text = string.format("Session: %s | Total: %s", formatClock(ses), formatClock(tot))
			end
		end)
	end)
end

ensureTeamSelected()
redeemCodesOnce()
createKaitunGui()

if LocalPlayer then
	LocalPlayer.Idled:Connect(function()
		if _G.AnhSonKaitunConfig.AntiAFK then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new(0, 0), Workspace.CurrentCamera)
			end)
		end
	end)
end

task.spawn(function()
	local interval = _G.AnhSonKaitunConfig.AttackInterval or 0.01
	while true do
		task.wait(interval)
		if _G.AnhSonKaitunConfig.AutoFarm and State.ActiveAuraTarget and State.ActiveAuraTarget.Parent then
			local hum = State.ActiveAuraTarget:FindFirstChildOfClass("Humanoid")
			local root = State.ActiveAuraTarget:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root then
				fireWeaponPulse(root)
			else
				State.ActiveAuraTarget = nil
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(0.22)
		if _G.AnhSonKaitunConfig.AutoFarm and not State.IsBusy then
			pcall(function()
				ensureTeamSelected()
				local char, hum, hrp = getCharacterData()
				if not char or not hum or not hrp then return end
				if _G.AnhSonKaitunConfig.AutoBuso and not char:FindFirstChild("HasBuso") then
					invokeCommF("Buso")
				end
				local sea = getCurrentSea()
				local level = getPlayerLevel()
				if level >= NORMAL_CAP_LEVEL and runSecretQuestStep(sea, level) then
					return
				end
				local questInfo, nextEntry = pickBestQuest(sea, level)
				if questInfo then
					local nextText = nextEntry and (nextEntry.MobName .. " (Lvl " .. tostring(nextEntry.MinLevel) .. ")") or "Cap 2800"
					State.QuestLine = string.format("Quest: %s | Next: %s | Picked: %s", questInfo.MobName, nextText, questInfo.QuestName)
				end
				if _G.AnhSonKaitunConfig.AutoQuest and questInfo and not hasActiveQuest() then
					State.ActiveAuraTarget = nil
					if questInfo.NpcPos and (hrp.Position - questInfo.NpcPos).Magnitude > 14 then
						State.IsBusy = true; tweenTo(CFrame.new(questInfo.NpcPos + Vector3.new(0, 3, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
					end
					invokeCommF("StartQuest", questInfo.QuestName, questInfo.QuestId)
					task.wait(0.3)
					return
				end
				local reqMob = (questInfo and questInfo.MobName) or nil
				State.ActiveQuestMob = reqMob
				local mob, mobRoot = findBestEnemy(reqMob)
				if not mob or not mobRoot then
					if questInfo and questInfo.MobPos and (hrp.Position - questInfo.MobPos).Magnitude > 30 then
						State.IsBusy = true; tweenTo(CFrame.new(questInfo.MobPos + Vector3.new(0, _G.AnhSonKaitunConfig.FarmDistance + 12, 0)), _G.AnhSonKaitunConfig.TweenSpeed); State.IsBusy = false
						return
					end
					landAndRest(questInfo and questInfo.MobPos, sea)
					return
				end
				State.ActiveAuraTarget = mob
				local mobHum = mob:FindFirstChildOfClass("Humanoid")
				local isBoss = isBossEnemy(mob, mobHum)
				State.Status = "S" .. tostring(sea) .. " | " .. mob.Name
				State.MissionTitle = "Kaitun | Clearing " .. mob.Name
				local aim = getAimPoint(mobRoot, reqMob) or mobRoot.Position
				local goal = CFrame.lookAt(Vector3.new(aim.X, aim.Y + _G.AnhSonKaitunConfig.FarmDistance, aim.Z), aim)
				if (hrp.Position - goal.Position).Magnitude > 4.5 then
					tweenTo(goal, _G.AnhSonKaitunConfig.TweenSpeed)
				else
					setHoverLock(true); hrp.CFrame = goal
				end
				bringMobsAround(mobRoot, reqMob)
				equipWeapon(_G.AnhSonKaitunConfig.SelectedWeapon, isBoss)
				fireWeaponPulse(mobRoot)
			end)
		end
	end
end)
