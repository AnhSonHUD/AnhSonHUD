local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local NORMAL_CAP_LEVEL = 2800
local RawCfg = type(getgenv().Configs) == "table" and getgenv().Configs or {}

local function normalizeTeam(val)
	local s = string.lower(tostring(val or "Pirates"))
	if string.find(s, "marine", 1, true) then return "Marines" end
	return "Pirates"
end

_G.AnhSonThuyConfig = {
	NoKey = true,
	AutoFarm = RawCfg["Auto Farm"] == true,
	AuraAttack = RawCfg["Aura Attack"] ~= false,
	AutoQuest = RawCfg["Auto Quest"] == true,
	AutoSecretQuest = RawCfg["Auto Secret Quest"] == true,
	BringMob = RawCfg["Bring Mob"] ~= false,
	BringRadius = math.clamp(tonumber(RawCfg["Bring Radius"]) or 500, 80, 950),
	MaxBringCount = math.clamp(tonumber(RawCfg["Max Bring Count"]) or 40, 5, 90),
	AttackInterval = math.max(tonumber(RawCfg["Attack Interval"]) or 0.01, 0.008),
	AuraRange = tonumber(RawCfg["Aura Range"]) or 45,
	FarmDistance = tonumber(RawCfg["Farm Distance"]) or 12,
	TweenSpeed = math.clamp(tonumber(RawCfg["Tween Speed"]) or 175, 70, 260),
	Noclip = RawCfg["Noclip"] ~= false,
	AutoStats = RawCfg["Auto Stats"] == true,
	SelectedStat = tostring(RawCfg["Stat Target"] or "Melee"),
	SelectedWeapon = tostring(RawCfg["Weapon Mode"] or "Melee"),
	TargetMode = tostring(RawCfg["Target Mode"] or "All"), -- "All" | "BossOnly" | "NormalOnly"
	TargetFilter = tostring(RawCfg["Target Filter"] or ""),
	AutoBuso = RawCfg["Auto Buso"] ~= false,
	AntiAFK = RawCfg["Anti AFK"] ~= false,
	Team = normalizeTeam(RawCfg["Team"]),
}

local State = {
	Status = "Menu Ready (Manual Target)",
	ActiveTarget = nil,
	IsBusy = false,
	ActiveTween = nil,
}

local SEA1_SECRET_SPOTS = {
	{ Name = "Pirate Village", Pos = Vector3.new(-1141, 4, 3828) },
	{ Name = "Jungle", Pos = Vector3.new(-1598, 36, 153) },
	{ Name = "Desert Island", Pos = Vector3.new(894, 6, 4390) },
	{ Name = "Magma Village", Pos = Vector3.new(-5313, 12, 8515) },
	{ Name = "Skylands", Pos = Vector3.new(-4841, 718, -2621) },
	{ Name = "Middle Town", Pos = Vector3.new(-655, 8, 1435) },
}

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

local function getPlayerLevel()
	local ok, lvl = pcall(function()
		local d = LocalPlayer and LocalPlayer:FindFirstChild("Data")
		local o = d and d:FindFirstChild("Level")
		return (o and o:IsA("ValueBase")) and math.floor(tonumber(o.Value) or 1) or 1
	end)
	return (ok and lvl and lvl >= 1) and lvl or 1
end

local function getCurrentSea()
	if game.PlaceId == 2753915549 then return 1
	elseif game.PlaceId == 4442272183 then return 2
	elseif game.PlaceId == 7449423635 then return 3 end
	local lvl = getPlayerLevel()
	return lvl >= 1500 and 3 or (lvl >= 700 and 2 or 1)
end

local function setHoverLock(active)
	pcall(function()
		local _, _, hrp = getCharacterData()
		if not hrp then return end
		local bv = hrp:FindFirstChild("AnhSonThuyHover")
		if active then
			if not bv then
				bv = Instance.new("BodyVelocity")
				bv.Name = "AnhSonThuyHover"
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
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then p.CanCollide = not active end
		end
	end)
end

RunService.Stepped:Connect(function()
	if _G.AnhSonThuyConfig.Noclip and (_G.AnhSonThuyConfig.AutoFarm or _G.AnhSonThuyConfig.AutoSecretQuest or State.IsBusy) then
		setNoclip(true)
	end
end)

local function tweenTo(targetCFrame, speed)
	pcall(function()
		local _, hum, hrp = getCharacterData()
		if not hum or not hrp then return end
		if State.ActiveTween then State.ActiveTween:Cancel(); State.ActiveTween = nil end
		setHoverLock(true)
		if _G.AnhSonThuyConfig.Noclip then setNoclip(true) end
		local dist = (hrp.Position - targetCFrame.Position).Magnitude
		if dist <= 4 then hrp.CFrame = targetCFrame; return end
		local spd = math.clamp(tonumber(speed) or _G.AnhSonThuyConfig.TweenSpeed or 175, 70, 260)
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

local function isFruitTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	return tool.ToolTip == "Blox Fruit" or string.find(string.lower(tool.Name), "fruit", 1, true) ~= nil
end

local function equipWeapon()
	pcall(function()
		local char, hum = getCharacterData()
		if not char or not hum then return end
		local bp = LocalPlayer:FindFirstChild("Backpack")
		if not bp then return end
		local mode = _G.AnhSonThuyConfig.SelectedWeapon
		for _, tool in ipairs(bp:GetChildren()) do
			if tool:IsA("Tool") and not isFruitTool(tool) and tool.ToolTip == mode then
				hum:EquipTool(tool)
				return
			end
		end
		local eq = char:FindFirstChildOfClass("Tool")
		if eq and not isFruitTool(eq) then return end
		for _, tool in ipairs(bp:GetChildren()) do
			if tool:IsA("Tool") and not isFruitTool(tool) then
				hum:EquipTool(tool)
				return
			end
		end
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

local function matchesSelectedTarget(mob, hum)
	if not mob or not hum or hum.Health <= 0 then return false end
	local isBoss = isBossEnemy(mob, hum)
	local mode = _G.AnhSonThuyConfig.TargetMode
	if mode == "BossOnly" and not isBoss then return false end
	if mode == "NormalOnly" and isBoss then return false end
	local filter = string.lower(string.match(_G.AnhSonThuyConfig.TargetFilter or "", "^%s*(.-)%s*$") or "")
	if filter ~= "" and not string.find(string.lower(mob.Name), filter, 1, true) then
		return false
	end
	return true
end

local function findSelectedEnemy()
	local _, _, hrp = getCharacterData()
	if not hrp then return nil, nil end
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then return nil, nil end
	local bestMob, bestRoot, bestDist = nil, nil, math.huge
	for _, mob in ipairs(enemies:GetChildren()) do
		local hum = mob:FindFirstChildOfClass("Humanoid")
		local root = mob:FindFirstChild("HumanoidRootPart")
		if root and matchesSelectedTarget(mob, hum) then
			local d = (root.Position - hrp.Position).Magnitude
			if d < bestDist then
				bestDist = d
				bestMob = mob
				bestRoot = root
			end
		end
	end
	return bestMob, bestRoot
end

local function bringMobsAround(centerRoot)
	if not _G.AnhSonThuyConfig.BringMob or not centerRoot or not centerRoot.Parent then return end
	pcall(function()
		local enemies = Workspace:FindFirstChild("Enemies")
		if not enemies then return end
		local radius = _G.AnhSonThuyConfig.BringRadius or 500
		local maxCount = _G.AnhSonThuyConfig.MaxBringCount or 40
		local gatherPos = centerRoot.Position + Vector3.new(0, 1.5, 0)
		local count = 0
		for _, mob in ipairs(enemies:GetChildren()) do
			if count >= maxCount then break end
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local root = mob:FindFirstChild("HumanoidRootPart")
			if root and matchesSelectedTarget(mob, hum) and not isBossEnemy(mob, hum) then
				if (root.Position - gatherPos).Magnitude <= radius then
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

local function fireAuraPulse(targetRoot)
	if not _G.AnhSonThuyConfig.AuraAttack then return end
	pcall(function()
		local char, hum, hrp = getCharacterData()
		if not char or not hum or not hrp then return end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool or isFruitTool(tool) then return end
		if targetRoot and targetRoot.Parent and (hrp.Position - targetRoot.Position).Magnitude <= (_G.AnhSonThuyConfig.AuraRange or 45) then
			hrp.CFrame = CFrame.lookAt(hrp.Position, targetRoot.Position)
		end
		pcall(function() tool:Activate() end)
		local cam = Workspace.CurrentCamera
		local pos = cam and Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5) or Vector2.new(0, 0)
		VirtualUser:CaptureController()
		VirtualUser:Button1Down(pos, cam)
		VirtualUser:Button1Up(pos, cam)
	end)
end

local function buildMenuGui()
	pcall(function()
		local parentGui = (pcall(function() return CoreGui end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")
		local old = parentGui:FindFirstChild("AnhSonThuyMenuGui")
		if old then old:Destroy() end

		local gui = Instance.new("ScreenGui")
		gui.Name = "AnhSonThuyMenuGui"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.Parent = parentGui

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(0, 320, 0, 30)
		topBar.Position = UDim2.new(0.5, -160, 0, 8)
		topBar.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
		topBar.BorderSizePixel = 0
		topBar.Parent = gui
		Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

		local topLbl = Instance.new("TextLabel")
		topLbl.Size = UDim2.new(1, -66, 1, 0)
		topLbl.Position = UDim2.new(0, 12, 0, 0)
		topLbl.BackgroundTransparency = 1
		topLbl.Text = "ANH SON THUY HUD | Menu"
		topLbl.TextColor3 = Color3.fromRGB(240, 244, 252)
		topLbl.Font = Enum.Font.GothamBold
		topLbl.TextSize = 11
		topLbl.TextXAlignment = Enum.TextXAlignment.Left
		topLbl.TextTruncate = Enum.TextTruncate.AtEnd
		topLbl.Parent = topBar

		local toggleBtn = Instance.new("TextButton")
		toggleBtn.Size = UDim2.new(0, 50, 0, 20)
		toggleBtn.Position = UDim2.new(1, -56, 0.5, -10)
		toggleBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
		toggleBtn.BorderSizePixel = 0
		toggleBtn.Text = "Menu"
		toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		toggleBtn.Font = Enum.Font.GothamBold
		toggleBtn.TextSize = 10
		toggleBtn.Parent = topBar
		Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 6)

		local win = Instance.new("Frame")
		win.Size = UDim2.new(0, 540, 0, 340)
		win.Position = UDim2.new(0.5, -270, 0.5, -155)
		win.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
		win.BackgroundTransparency = 0.05
		win.BorderSizePixel = 0
		win.Parent = gui
		Instance.new("UICorner", win).CornerRadius = UDim.new(0, 14)

		local header = Instance.new("Frame")
		header.Size = UDim2.new(1, -20, 0, 36)
		header.Position = UDim2.new(0, 10, 0, 10)
		header.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		header.BorderSizePixel = 0
		header.Parent = win
		Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -24, 1, 0)
		titleLbl.Position = UDim2.new(0, 12, 0, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Text = "ANH SON THUY HUD · TỰ CHỌN MỤC TIÊU (NO KEY)"
		titleLbl.TextColor3 = Color3.fromRGB(248, 250, 255)
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.TextSize = 12
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.Parent = header

		local tabBar = Instance.new("Frame")
		tabBar.Size = UDim2.new(0, 136, 1, -64)
		tabBar.Position = UDim2.new(0, 10, 0, 54)
		tabBar.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		tabBar.BorderSizePixel = 0
		tabBar.Parent = win
		Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 10)

		local body = Instance.new("Frame")
		body.Size = UDim2.new(1, -162, 1, -64)
		body.Position = UDim2.new(0, 154, 0, 54)
		body.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
		body.BorderSizePixel = 0
		body.Parent = win
		Instance.new("UICorner", body).CornerRadius = UDim.new(0, 10)

		local pages, tabs = {}, {}
		local function openTab(name)
			for k, p in pairs(pages) do p.Visible = (k == name) end
			for k, b in pairs(tabs) do
				local act = (k == name)
				b.BackgroundColor3 = act and Color3.fromRGB(37, 99, 235) or Color3.fromRGB(16, 20, 29)
				b.TextColor3 = act and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(165, 178, 205)
			end
		end

		local function makeTab(name, idx)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, -14, 0, 34)
			b.Position = UDim2.new(0, 7, 0, 8 + (idx - 1) * 40)
			b.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
			b.BorderSizePixel = 0
			b.Text = name
			b.Font = Enum.Font.GothamBold
			b.TextSize = 11
			b.Parent = tabBar
			Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

			local p = Instance.new("ScrollingFrame")
			p.Size = UDim2.new(1, -16, 1, -16)
			p.Position = UDim2.new(0, 8, 0, 8)
			p.BackgroundTransparency = 1
			p.ScrollBarThickness = 3
			p.CanvasSize = UDim2.new(0, 0, 0, 340)
			p.Visible = false
			p.Parent = body

			local lay = Instance.new("UIListLayout")
			lay.Padding = UDim.new(0, 8)
			lay.Parent = p

			b.MouseButton1Click:Connect(function() openTab(name) end)
			tabs[name], pages[name] = b, p
			return p
		end

		local function addToggle(parent, text, init, cb)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -6, 0, 36)
			row.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
			row.BorderSizePixel = 0
			row.Parent = parent
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -76, 1, 0)
			lbl.Position = UDim2.new(0, 12, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = text
			lbl.TextColor3 = Color3.fromRGB(235, 240, 250)
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 11
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Parent = row

			local cur = init == true
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 54, 0, 24)
			btn.Position = UDim2.new(1, -64, 0.5, -12)
			btn.BorderSizePixel = 0
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 10
			btn.Parent = row
			Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

			local function render()
				btn.Text = cur and "ON" or "OFF"
				btn.BackgroundColor3 = cur and Color3.fromRGB(22, 163, 74) or Color3.fromRGB(51, 61, 82)
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			end
			render()

			btn.MouseButton1Click:Connect(function()
				cur = not cur
				render()
				cb(cur)
			end)
		end

		local function addBtn(parent, text, cb)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, -6, 0, 34)
			b.BackgroundColor3 = Color3.fromRGB(30, 41, 66)
			b.BorderSizePixel = 0
			b.Text = text
			b.TextColor3 = Color3.fromRGB(240, 246, 255)
			b.Font = Enum.Font.GothamBold
			b.TextSize = 11
			b.Parent = parent
			Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
			b.MouseButton1Click:Connect(function() pcall(cb) end)
			return b
		end

		local pTarget = makeTab("Mục Tiêu", 1)
		local pCombat = makeTab("Aura & Mob", 2)
		local pMisc = makeTab("Stats & Misc", 3)

		addToggle(pTarget, "Auto Farm (Theo Mục Tiêu Chọn)", _G.AnhSonThuyConfig.AutoFarm, function(v)
			_G.AnhSonThuyConfig.AutoFarm = v
		end)

		local modeBtn
		modeBtn = addBtn(pTarget, "Target Mode: " .. _G.AnhSonThuyConfig.TargetMode .. " (Đổi)", function()
			local modes = { "All", "BossOnly", "NormalOnly" }
			local idx = 1
			for i, m in ipairs(modes) do
				if m == _G.AnhSonThuyConfig.TargetMode then idx = (i % #modes) + 1; break end
			end
			_G.AnhSonThuyConfig.TargetMode = modes[idx]
			modeBtn.Text = "Target Mode: " .. _G.AnhSonThuyConfig.TargetMode .. " (Đổi)"
		end)

		local filterBox = Instance.new("TextBox")
		filterBox.Size = UDim2.new(1, -6, 0, 34)
		filterBox.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
		filterBox.BorderSizePixel = 0
		filterBox.Text = _G.AnhSonThuyConfig.TargetFilter
		filterBox.PlaceholderText = "Nhập tên quái/boss mục tiêu (để trống = tất cả)..."
		filterBox.TextColor3 = Color3.fromRGB(250, 204, 21)
		filterBox.PlaceholderColor3 = Color3.fromRGB(120, 132, 156)
		filterBox.Font = Enum.Font.GothamBold
		filterBox.TextSize = 11
		filterBox.ClearTextOnFocus = false
		filterBox.Parent = pTarget
		Instance.new("UICorner", filterBox).CornerRadius = UDim.new(0, 8)
		filterBox.FocusLost:Connect(function()
			_G.AnhSonThuyConfig.TargetFilter = filterBox.Text
		end)

		addToggle(pTarget, "Secret Quest (Lv.2800+)", _G.AnhSonThuyConfig.AutoSecretQuest, function(v)
			_G.AnhSonThuyConfig.AutoSecretQuest = v
		end)

		addToggle(pCombat, "Aura Attack (0.01s)", _G.AnhSonThuyConfig.AuraAttack, function(v)
			_G.AnhSonThuyConfig.AuraAttack = v
		end)
		addToggle(pCombat, "Bring Mob (Radius 500)", _G.AnhSonThuyConfig.BringMob, function(v)
			_G.AnhSonThuyConfig.BringMob = v
		end)
		addToggle(pCombat, "Noclip (Xuyên Tường)", _G.AnhSonThuyConfig.Noclip, function(v)
			_G.AnhSonThuyConfig.Noclip = v
		end)
		local wepBtn
		wepBtn = addBtn(pCombat, "Weapon: " .. _G.AnhSonThuyConfig.SelectedWeapon .. " (Đổi)", function()
			local list = { "Melee", "Sword", "Gun" }
			local idx = 1
			for i, w in ipairs(list) do
				if w == _G.AnhSonThuyConfig.SelectedWeapon then idx = (i % #list) + 1; break end
			end
			_G.AnhSonThuyConfig.SelectedWeapon = list[idx]
			wepBtn.Text = "Weapon: " .. _G.AnhSonThuyConfig.SelectedWeapon .. " (Đổi)"
		end)

		addToggle(pMisc, "Auto Stats", _G.AnhSonThuyConfig.AutoStats, function(v)
			_G.AnhSonThuyConfig.AutoStats = v
		end)
		addToggle(pMisc, "Anti-AFK", _G.AnhSonThuyConfig.AntiAFK, function(v)
			_G.AnhSonThuyConfig.AntiAFK = v
		end)
		addBtn(pMisc, "Chọn Phe (" .. _G.AnhSonThuyConfig.Team .. ")", function()
			pcall(function() invokeCommF("SetTeam", _G.AnhSonThuyConfig.Team) end)
		end)

		openTab("Mục Tiêu")

		toggleBtn.MouseButton1Click:Connect(function()
			win.Visible = not win.Visible
			toggleBtn.Text = win.Visible and "Hide" or "Menu"
		end)
		UserInputService.InputBegan:Connect(function(inp)
			if inp.KeyCode == Enum.KeyCode.LeftControl or inp.KeyCode == Enum.KeyCode.RightControl then
				win.Visible = not win.Visible
				toggleBtn.Text = win.Visible and "Hide" or "Menu"
			end
		end)

		task.spawn(function()
			while gui.Parent do
				task.wait(0.35)
				topLbl.Text = string.format("ANH SON THUY HUD | %s", tostring(State.Status))
			end
		end)
	end)
end

buildMenuGui()

if LocalPlayer then
	LocalPlayer.Idled:Connect(function()
		if _G.AnhSonThuyConfig.AntiAFK then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new(0, 0), Workspace.CurrentCamera)
			end)
		end
	end)
end

task.spawn(function()
	local interval = _G.AnhSonThuyConfig.AttackInterval or 0.01
	while true do
		task.wait(interval)
		if (_G.AnhSonThuyConfig.AutoFarm or _G.AnhSonThuyConfig.AutoSecretQuest) and _G.AnhSonThuyConfig.AuraAttack and State.ActiveTarget and State.ActiveTarget.Parent then
			local hum = State.ActiveTarget:FindFirstChildOfClass("Humanoid")
			local root = State.ActiveTarget:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root then
				fireAuraPulse(root)
			else
				State.ActiveTarget = nil
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(0.25)
		if not _G.AnhSonThuyConfig.AutoFarm and not _G.AnhSonThuyConfig.AutoSecretQuest then
			State.ActiveTarget = nil
			State.Status = "Idle (Chọn & Bật trong Menu)"
			continue
		end
		pcall(function()
			local char, hum, hrp = getCharacterData()
			if not char or not hum or not hrp then return end
			if _G.AnhSonThuyConfig.AutoBuso and not char:FindFirstChild("HasBuso") then
				invokeCommF("Buso")
			end
			local sea = getCurrentSea()
			local level = getPlayerLevel()
			if _G.AnhSonThuyConfig.AutoSecretQuest and level >= NORMAL_CAP_LEVEL and sea == 1 then
				local mob, mobRoot = findSelectedEnemy()
				if mob and mobRoot then
					State.ActiveTarget = mob
					State.Status = "Secret 2800+ | " .. mob.Name
					local goal = CFrame.lookAt(mobRoot.Position + Vector3.new(0, _G.AnhSonThuyConfig.FarmDistance, 0), mobRoot.Position)
					if (hrp.Position - goal.Position).Magnitude > 4.5 then
						State.IsBusy = true; tweenTo(goal, _G.AnhSonThuyConfig.TweenSpeed); State.IsBusy = false
					else
						setHoverLock(true); hrp.CFrame = goal
					end
					bringMobsAround(mobRoot)
					equipWeapon()
					fireAuraPulse(mobRoot)
					return
				end
				local spot = SEA1_SECRET_SPOTS[(math.floor(os.clock() / 12) % #SEA1_SECRET_SPOTS) + 1]
				if spot and (hrp.Position - spot.Pos).Magnitude > 22 then
					State.IsBusy = true; tweenTo(CFrame.new(spot.Pos + Vector3.new(0, 6, 0)), _G.AnhSonThuyConfig.TweenSpeed); State.IsBusy = false
				end
				State.Status = "Secret 2800+ | " .. (spot and spot.Name or "Sea 1")
				return
			end
			if not _G.AnhSonThuyConfig.AutoFarm then return end
			local mob, mobRoot = findSelectedEnemy()
			if not mob or not mobRoot then
				State.ActiveTarget = nil
				State.Status = "Waiting Selected Target"
				return
			end
			State.ActiveTarget = mob
			State.Status = "Target | " .. mob.Name
			local goal = CFrame.lookAt(mobRoot.Position + Vector3.new(0, _G.AnhSonThuyConfig.FarmDistance, 0), mobRoot.Position)
			if (hrp.Position - goal.Position).Magnitude > 4.5 then
				tweenTo(goal, _G.AnhSonThuyConfig.TweenSpeed)
			else
				setHoverLock(true); hrp.CFrame = goal
			end
			bringMobsAround(mobRoot)
			equipWeapon()
			fireAuraPulse(mobRoot)
		end)
	end
end)

task.spawn(function()
	while true do
		task.wait(1.2)
		if _G.AnhSonThuyConfig.AutoStats then
			pcall(function()
				local d = LocalPlayer and LocalPlayer:FindFirstChild("Data")
				local pts = d and d:FindFirstChild("Points")
				if pts and tonumber(pts.Value) and pts.Value > 0 then
					invokeCommF("AddPoint", _G.AnhSonThuyConfig.SelectedStat, math.min(pts.Value, 10))
				end
			end)
		end
	end
end)
