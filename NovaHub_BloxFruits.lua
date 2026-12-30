--[[
=====================================================================
  NOVA HUB  |  Blox Fruits
  Inspired by Topi Hub & Redz Hub (menu / feature layout)
  Self-contained UI, no external UI library required.

  Features:
   - Auto Farm (nearest mob, mob filter, hover height, auto skills)
   - Kill Aura, Bring Mob, Fast Attack
   - Auto Chest, Auto Collect Ground Fruit
   - Fruit Sniper (price / whitelist), Store Fruits, Buy Random Fruit
   - Teleport to Islands / NPCs / New Worlds
   - Aimbot (Players / Mobs), Auto Buso, Auto Observation, Auto Stats
   - ESP (Players / Mobs / Fruits / Chests)
   - WalkSpeed, JumpPower, Infinite Jump, Noclip, Fly
   - Shop (Haki, races, redeem codes), Server Hop / Rejoin
   - Shows/Hides with RightShift or the floating round button
   - Saves settings to NovaHub/<Player>-BloxFruits.json (if executor supports files)
=====================================================================
]]

--==============================================================
-- SERVICES / UTILS
--==============================================================
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local VIM = game:GetService("VirtualInputManager")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local TeleportService = game:GetService("TeleportService")
local LP = Players.LocalPlayer
local VU = game:GetService("VirtualUser")
local ENV = (getgenv and getgenv()) or _G

if type(ENV.NovaHubUnload) == "function" then
	pcall(ENV.NovaHubUnload)
end

repeat
	task.wait()
until game:IsLoaded() and LP

local waitStart = tick()
while tick() - waitStart < 30 do
	local c = LP.Character
	if c and c:FindFirstChild("HumanoidRootPart") then
		break
	end
	task.wait(0.2)
end

local RUNNING = true
local Conns = {}
local unloadSafe
local function Track(conn)
	Conns[#Conns + 1] = conn
	return conn
end

local function copyList(t)
	local r = {}
	for i, v in ipairs(t) do
		r[i] = v
	end
	return r
end

local function fmtNum(v)
	v = tonumber(v) or 0
	if v >= 1000000 then
		if v % 1000000 == 0 then
			return tostring(v / 1000000) .. "M"
		end
		return string.format("%.1fM", v / 1000000)
	elseif v >= 1000 then
		if v % 1000 == 0 then
			return tostring(v / 1000) .. "K"
		end
		return string.format("%.1fK", v / 1000)
	end
	if v % 1 == 0 then
		return tostring(math.floor(v + 0.5))
	end
	return string.format("%.2f", v)
end

--==============================================================
-- CONFIG (saved to file when executor supports it)
--==============================================================
local FOLDER = "NovaHub"
local CONFIG_FILE = FOLDER .. "/" .. LP.Name .. "-BloxFruits.json"
local Config = {}

local function hasFS()
	return type(isfolder) == "function"
		and type(makefolder) == "function"
		and type(writefile) == "function"
		and type(readfile) == "function"
end

local function loadConfig()
	if not hasFS() then
		return {}
	end
	local ok, data = pcall(function()
		if not isfolder(FOLDER) then
			makefolder(FOLDER)
		end
		return readfile(CONFIG_FILE)
	end)
	if ok and type(data) == "string" and data ~= "" then
		local ok2, decoded = pcall(function()
			return HttpService:JSONDecode(data)
		end)
		if ok2 and type(decoded) == "table" then
			return decoded
		end
	end
	return {}
end

local function saveConfig()
	if not hasFS() or type(writefile) ~= "function" then
		return
	end
	pcall(function()
		if not isfolder(FOLDER) then
			makefolder(FOLDER)
		end
		writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
	end)
end

Config = loadConfig()

--==============================================================
-- THEME / UI HELPERS
--==============================================================
local Theme = {
	bg = Color3.fromRGB(13, 13, 20),
	panel = Color3.fromRGB(23, 23, 34),
	panel2 = Color3.fromRGB(33, 33, 48),
	accent = Color3.fromRGB(130, 88, 255),
	accent2 = Color3.fromRGB(185, 130, 255),
	text = Color3.fromRGB(236, 236, 246),
	muted = Color3.fromRGB(150, 150, 172),
	danger = Color3.fromRGB(255, 92, 92),
	green = Color3.fromRGB(90, 220, 140),
	gold = Color3.fromRGB(255, 208, 80),
}

local function New(class, props, parent)
	local inst = Instance.new(class)
	if props then
		for k, v in pairs(props) do
			inst[k] = v
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function Corner(inst, radius)
	local c = New("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, inst)
	return c
end

local function Stroke(inst, color, thickness, transparency)
	local s = New("UIStroke", {
		Color = color or Theme.accent,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, inst)
	return s
end

local parentGui = LP:WaitForChild("PlayerGui")
pcall(function()
	if gethui then
		local h = gethui()
		if h then
			parentGui = h
		end
	else
		parentGui = game:GetService("CoreGui")
	end
end)

local screen = Instance.new("ScreenGui")
screen.Name = "NovaHubUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 999
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
	if syn and syn.protect_gui then
		syn.protect_gui(screen)
	end
end)
local placed = pcall(function()
	screen.Parent = parentGui
end)
if not placed or not screen.Parent then
	screen.Parent = LP:WaitForChild("PlayerGui")
end

--==============================================================
-- NOTIFICATIONS
--==============================================================
local notifHolder = New("Frame", {
	Name = "NovaNotifications",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 46),
	Size = UDim2.fromOffset(240, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
}, screen)
New("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
}, notifHolder)

local notifOrder = 0
local function Notify(title, text, duration)
	notifOrder = notifOrder + 1
	local card = New("Frame", {
		LayoutOrder = notifOrder,
		Size = UDim2.fromOffset(240, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
	}, notifHolder)
	Corner(card, 8)
	Stroke(card, Theme.accent, 1, 0.35)
	local pad = New("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, card)
	New("UIListLayout", {
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, card)
	New("TextLabel", {
		LayoutOrder = 1,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = Theme.accent2,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(title or "Nova Hub"),
	}, card)
	New("TextLabel", {
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = Theme.text,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = tostring(text or ""),
	}, card)
	task.delay(duration or 4, function()
		if card and card.Parent then
			card:Destroy()
		end
	end)
end

--==============================================================
-- WINDOW
--==============================================================
local VIEW = { W = 540, H = 400, SCALE = 1 }
local main = New("Frame", {
	Name = "Main",
	Size = UDim2.fromOffset(VIEW.W, VIEW.H),
	Position = UDim2.fromOffset(0, 0),
	BackgroundColor3 = Theme.bg,
	BorderSizePixel = 0,
	Active = true,
	ClipsDescendants = false,
}, screen)
Corner(main, 12)
Stroke(main, Theme.accent, 1.5, 0.25)
local uiScale = New("UIScale", { Parent = main })

local function updateScale()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local s = math.min(1, (vp.X - 16) / VIEW.W, (vp.Y - 16) / VIEW.H)
	s = math.max(s, 0.4)
	VIEW.SCALE = s
	uiScale.Scale = s
end

local function centerWindow()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	updateScale()
	local w = VIEW.W * VIEW.SCALE
	local h = VIEW.H * VIEW.SCALE
	local x = math.floor((vp.X - w) / 2)
	local y = math.floor((vp.Y - h) / 2)
	main.Position = UDim2.fromOffset(math.max(4, x), math.max(4, y))
end

centerWindow()

-- Top bar
local topbar = New("Frame", {
	Name = "Topbar",
	Size = UDim2.new(1, 0, 0, 34),
	BackgroundColor3 = Theme.panel,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Active = true,
}, main)
Corner(topbar, 12)
local topCover = New("Frame", {
	Size = UDim2.new(1, 0, 0, 12),
	Position = UDim2.new(0, 0, 1, -12),
	BackgroundColor3 = Theme.panel,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Active = false,
}, topbar)
New("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.fromOffset(110, 34),
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = Theme.accent2,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "NOVA HUB",
	Active = false,
}, topbar)
New("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(122, 0),
	Size = UDim2.fromOffset(120, 34),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = Theme.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "| BLOX FRUITS",
	Active = false,
}, topbar)

local function makeTopButton(text, xOffset, color, callback)
	local b = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -xOffset, 0.5, 0),
		Size = UDim2.fromOffset(26, 22),
		BackgroundColor3 = Theme.panel2,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Text = text,
		TextColor3 = color or Theme.text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		AutoButtonColor = false,
	}, topbar)
	Corner(b, 6)
	b.MouseButton1Click:Connect(callback)
	return b
end

local sidebar, content

local minimized = false
local function setMinimized(v)
	minimized = v and true or false
	if minimized then
		sidebar.Visible = false
		content.Visible = false
		main.Size = UDim2.fromOffset(VIEW.W, 34)
	else
		sidebar.Visible = true
		content.Visible = true
		main.Size = UDim2.fromOffset(VIEW.W, VIEW.H)
	end
end

makeTopButton("×", 8, Theme.danger, function()
	unloadSafe()
end)
makeTopButton("–", 38, Theme.text, function()
	setMinimized(not minimized)
end)

-- Floating round button (always visible, mobile friendly)
local floatBtn = New("TextButton", {
	Name = "NovaFloat",
	Size = UDim2.fromOffset(44, 44),
	Position = UDim2.fromOffset(12, 70),
	BackgroundColor3 = Theme.accent,
	BorderSizePixel = 0,
	Text = "N",
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	AutoButtonColor = false,
	Active = true,
}, screen)
Corner(floatBtn, 22)
Stroke(floatBtn, Color3.new(1, 1, 1), 1.5, 0.55)

local hidden = false
local function toggleVisible(force)
	local show = (force ~= nil) and force or hidden
	hidden = not show
	main.Visible = show
	if show then
		centerWindow()
	end
end
floatBtn.MouseButton1Click:Connect(function()
	toggleVisible()
end)

-- Drag floating button
local floatDrag = false
local floatStart, floatStartPos
floatBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local dragTime = tick()
		local startPos = input.Position
		local startBtn = floatBtn.Position
		local moved = false
		local conn
		conn = UIS.InputChanged:Connect(function(i)
			if (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				local delta = i.Position - startPos
				if delta.Magnitude > 6 then
					moved = true
				end
				if moved then
					floatBtn.Position = UDim2.fromOffset(startBtn.X.Offset + delta.X, startBtn.Y.Offset + delta.Y)
				end
			end
		end)
		local endConn
		endConn = UIS.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				if conn then conn:Disconnect() end
				if endConn then endConn:Disconnect() end
			end
		end)
	end
end)

-- Drag window by top bar
do
	local dragging = false
	local dragStart, startPos
	topbar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local target = input.Target
			if target and target:IsA("TextButton") then
				return
			end
			dragging = true
			dragStart = input.Position
			startPos = main.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	Track(UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			local s = VIEW.SCALE or 1
			main.Position = UDim2.fromOffset(startPos.X.Offset + delta.X / s, startPos.Y.Offset + delta.Y / s)
		end
	end))
end

-- Sidebar
sidebar = New("Frame", {
	Name = "Sidebar",
	Position = UDim2.new(0, 0, 0, 34),
	Size = UDim2.new(0, 126, 1, -34),
	BackgroundColor3 = Theme.panel,
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
}, main)
Corner(sidebar, 10)
New("ScrollingFrame", {
	Name = "TabList",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	Selectable = false,
}, sidebar)
local tabList = sidebar.TabList
New("UIListLayout", {
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, tabList)
New("UIPadding", {
	PaddingTop = UDim.new(0, 8),
	PaddingBottom = UDim.new(0, 8),
	PaddingLeft = UDim.new(0, 7),
	PaddingRight = UDim.new(0, 7),
}, tabList)

content = New("Frame", {
	Name = "Content",
	Position = UDim2.new(0, 126, 0, 34),
	Size = UDim2.new(1, -126, 1, -34),
	BackgroundTransparency = 1,
}, main)

local Tabs = {}
local pageOrder = {}
local currentTab = nil

local function nextOrder(page)
	local n = (pageOrder[page] or 0) + 1
	pageOrder[page] = n
	return n
end

local function selectTab(name)
	currentTab = name
	for n, t in pairs(Tabs) do
		local active = (n == name)
		t.page.Visible = active
		t.button.BackgroundColor3 = active and Theme.accent or Theme.panel2
		t.button.BackgroundTransparency = active and 0.1 or 0.55
		t.button.TextColor3 = active and Color3.new(1, 1, 1) or Theme.muted
	end
end

local function createTab(name)
	local idx = 0
	for _ in pairs(Tabs) do
		idx = idx + 1
	end
	local btn = New("TextButton", {
		LayoutOrder = idx + 1,
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = Theme.panel2,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Text = name,
		TextColor3 = Theme.muted,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		AutoButtonColor = false,
	}, tabList)
	Corner(btn, 7)
	local page = New("ScrollingFrame", {
		Name = "Page_" .. name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.accent,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, content)
	New("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, page)
	New("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
	}, page)
	btn.MouseButton1Click:Connect(function()
		selectTab(name)
	end)
	Tabs[name] = { button = btn, page = page }
	return page
end

local farmPage = createTab("Farm")
local combatPage = createTab("Combat")
local telePage = createTab("Teleport")
local fruitPage = createTab("Fruit")
local playerPage = createTab("Player")
local espPage = createTab("ESP")
local shopPage = createTab("Shop")
local serverPage = createTab("Server")
local settingsPage = createTab("Settings")

--==============================================================
-- UI ELEMENTS
--==============================================================
local function addSection(page, title)
	local lbl = New("TextLabel", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -4, 0, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = Theme.accent2,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "▸ " .. tostring(title),
	}, page)
	New("Frame", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -4, 0, 2),
		BackgroundColor3 = Theme.accent,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
	}, page)
	return lbl
end

local function addToggle(page, title, default)
	local key = title
	if Config[key] == nil then
		Config[key] = default and true or false
	end
	local row = New("Frame", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -6, 0, 40),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Active = true,
	}, page)
	Corner(row, 8)
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -72, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = title,
		Active = false,
	}, row)
	local track = New("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(44, 24),
		BackgroundColor3 = Theme.panel2,
		BorderSizePixel = 0,
	}, row)
	Corner(track, 12)
	local knob = New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, track)
	Corner(knob, 9)

	local function refresh()
		local on = Config[key] == true
		track.BackgroundColor3 = on and Theme.accent or Theme.panel2
		knob.Position = on and UDim2.new(0, 23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
	end

	row.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			Config[key] = not (Config[key] == true)
			refresh()
			saveConfig()
		end
	end)
	refresh()
	return row
end

local function addButton(page, title, callback)
	local row = New("Frame", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -6, 0, 40),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, page)
	Corner(row, 8)
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -92, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = title,
	}, row)
	local btn = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(70, 26),
		BackgroundColor3 = Theme.accent,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Text = "Run",
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		AutoButtonColor = false,
	}, row)
	Corner(btn, 6)
	btn.MouseButton1Click:Connect(function()
		task.spawn(function()
			local ok, err = pcall(callback)
			if not ok then
				warn("[NovaHub] button error (" .. title .. "): " .. tostring(err))
			end
		end)
	end)
	return btn
end

local function addHoldButton(page, title, onDown, onUp)
	local row = New("Frame", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -6, 0, 40),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, page)
	Corner(row, 8)
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -92, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = title,
	}, row)
	local btn = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(70, 26),
		BackgroundColor3 = Theme.accent,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Text = "Hold",
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		AutoButtonColor = false,
	}, row)
	Corner(btn, 6)
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pcall(onDown)
		end
	end)
	btn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pcall(onUp)
		end
	end)
	return btn
end

local function addLabel(page, text)
	local lbl = New("TextLabel", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -6, 0, 28),
		BackgroundColor3 = Theme.panel2,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "  " .. tostring(text or ""),
	}, page)
	Corner(lbl, 7)
	return {
		SetText = function(t)
			if lbl and lbl.Parent then
				lbl.Text = "  " .. tostring(t)
			end
		end,
		Label = lbl,
	}
end

local function addInput(page, title, placeholder, default)
	local key = title
	if Config[key] == nil then
		Config[key] = tostring(default or "")
	end
	local row = New("Frame", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -6, 0, 44),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, page)
	Corner(row, 8)
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -190, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = title,
	}, row)
	local box = New("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(170, 28),
		BackgroundColor3 = Theme.panel2,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = Theme.text,
		PlaceholderColor3 = Theme.muted,
		PlaceholderText = placeholder or "",
		Text = tostring(Config[key] or ""),
		ClearTextOnFocus = false,
		ClipsDescendants = true,
	}, row)
	Corner(box, 6)
	Stroke(box, Theme.accent, 1, 0.75)
	box.FocusLost:Connect(function()
		Config[key] = box.Text
		saveConfig()
	end)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if box.Text ~= tostring(Config[key] or "") then
			Config[key] = box.Text
		end
	end)
	return {
		SetValue = function(v)
			box.Text = tostring(v or "")
		end,
		Box = box,
	}
end

local activePopup = nil
local function closePopup()
	if activePopup then
		for _, inst in ipairs(activePopup) do
			if inst and inst.Parent then
				inst:Destroy()
			end
		end
		activePopup = nil
	end
end

local function addDropdown(page, title, options, default, onChange)
	local key = title
	options = copyList(options or {})
	if #options == 0 then
		options = { "(none)" }
	end
	if Config[key] == nil or not table.find(options, Config[key]) then
		if default ~= nil and table.find(options, default) then
			Config[key] = default
		else
			Config[key] = options[1]
		end
	end
	local row = New("Frame", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -6, 0, 40),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Active = true,
	}, page)
	Corner(row, 8)
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -180, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = title,
		Active = false,
	}, row)
	local valueBox = New("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(160, 26),
		BackgroundColor3 = Theme.panel2,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Active = false,
	}, row)
	Corner(valueBox, 6)
	Stroke(valueBox, Theme.accent, 1, 0.7)
	local valueLabel = New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -24, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(Config[key]),
		Active = false,
	}, valueBox)
	New("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(12, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = Theme.muted,
		Text = "▼",
		Active = false,
	}, valueBox)

	local function refresh()
		valueLabel.Text = tostring(Config[key])
	end

	local function openPopup()
		closePopup()
		local overlay = New("TextButton", {
			Name = "DropdownOverlay",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 80,
			AutoButtonColor = false,
		}, main)
		overlay.MouseButton1Click:Connect(closePopup)

		local popupW = 240
		local rowH = 28
		local maxH = 210
		local popupH = math.clamp(#options * rowH + 10, 40, maxH)
		local s = VIEW.SCALE or 1
		local relY = (row.AbsolutePosition.Y - main.AbsolutePosition.Y) / s
		local targetY = math.clamp(relY - 6, 38, VIEW.H - popupH - 8)

		local popup = New("ScrollingFrame", {
			Name = "DropdownPopup",
			Position = UDim2.fromOffset(VIEW.W - popupW - 10, targetY),
			Size = UDim2.fromOffset(popupW, popupH),
			BackgroundColor3 = Theme.panel2,
			BorderSizePixel = 0,
			ZIndex = 90,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = Theme.accent,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, main)
		Corner(popup, 8)
		Stroke(popup, Theme.accent, 1, 0.4)
		New("UIListLayout", {
			Padding = UDim.new(0, 2),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, popup)
		New("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 4),
		}, popup)
		activePopup = { overlay, popup }

		for i, opt in ipairs(options) do
			local optBtn = New("TextButton", {
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, rowH - 2),
				BackgroundColor3 = (tostring(opt) == tostring(Config[key])) and Theme.accent or Theme.panel,
				BackgroundTransparency = 0.2,
				BorderSizePixel = 0,
				Text = tostring(opt),
				TextColor3 = Theme.text,
				Font = Enum.Font.Gotham,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				AutoButtonColor = false,
				ZIndex = 91,
			}, popup)
			Corner(optBtn, 6)
			optBtn.MouseButton1Click:Connect(function()
				Config[key] = opt
				refresh()
				saveConfig()
				closePopup()
				if onChange then
					task.spawn(function()
						pcall(onChange, opt)
					end)
				end
			end)
		end
	end

	row.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			openPopup()
		end
	end)
	refresh()

	local api = {}
	function api.SetOptions(list, keep)
		if type(list) ~= "table" or #list == 0 then
			list = { "(none)" }
		end
		options = copyList(list)
		if not (keep and table.find(options, Config[key])) then
			if table.find(options, Config[key]) == nil then
				Config[key] = options[1]
			end
		end
		refresh()
	end
	function api.SetValue(v)
		if table.find(options, v) then
			Config[key] = v
			refresh()
			saveConfig()
		end
	end
	function api.GetValue()
		return Config[key]
	end
	return api
end

local function addSlider(page, title, min, max, default, step, format)
	local key = title
	if type(Config[key]) ~= "number" then
		Config[key] = default
	end
	Config[key] = math.clamp(Config[key], min, max)
	local fmt = format or fmtNum

	local row = New("Frame", {
		LayoutOrder = nextOrder(page),
		Size = UDim2.new(1, -6, 0, 52),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, page)
	Corner(row, 8)
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -90, 0, 20),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
	}, row)
	local valueLabel = New("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 4),
		Size = UDim2.fromOffset(80, 20),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = Theme.accent2,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = fmt(Config[key]),
	}, row)
	local track = New("Frame", {
		Position = UDim2.fromOffset(12, 33),
		Size = UDim2.new(1, -24, 0, 6),
		BackgroundColor3 = Theme.panel2,
		BorderSizePixel = 0,
		ClipsDescendants = false,
	}, row)
	Corner(track, 3)
	local fill = New("Frame", {
		Size = UDim2.new(0, 0, 1, 1),
		BackgroundColor3 = Theme.accent,
		BorderSizePixel = 0,
	}, track)
	Corner(fill, 3)
	local knob = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 3,
	}, track)
	Corner(knob, 7)
	Stroke(knob, Theme.accent, 1.5, 0)

	local function refresh()
		local value = tonumber(Config[key]) or min
		local pct = (max > min) and math.clamp((value - min) / (max - min), 0, 1) or 0
		fill.Size = UDim2.new(pct, 0, 1, 1)
		knob.Position = UDim2.new(pct, 0, 0.5, 0)
		valueLabel.Text = fmt(value)
	end

	local hit = New("TextButton", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, -6),
		Size = UDim2.new(1, 0, 1, 12),
		Text = "",
		AutoButtonColor = false,
	}, track)

	local dragging = false
	local function updateFromX(x)
		local absX = track.AbsolutePosition.X
		local absW = track.AbsoluteSize.X
		if absW <= 0 then
			return
		end
		local rel = math.clamp((x - absX) / absW, 0, 1)
		local raw = min + (max - min) * rel
		if step and step > 0 then
			raw = math.floor(raw / step + 0.5) * step
		end
		raw = math.clamp(raw, min, max)
		Config[key] = raw
		refresh()
		valueLabel.Text = fmt(raw)
	end

	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			updateFromX(input.Position.X)
		end
	end)
	Track(UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromX(input.Position.X)
		end
	end))
	Track(UIS.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			saveConfig()
		end
	end))
	refresh()
	return row
end

--==============================================================
-- BLOCK FRUITS CORE HELPERS
--==============================================================
local function getChar()
	return LP.Character
end

local function getHRP()
	local c = LP.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum()
	local c = LP.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function getPosition()
	local hrp = getHRP()
	return hrp and hrp.Position
end

local function getCommF()
	local remotes = RS:FindFirstChild("Remotes")
	return remotes and remotes:FindFirstChild("CommF_")
end

local function invoke(...)
	local cf = getCommF()
	if not cf then
		return nil
	end
	local args = table.pack(...)
	local ok, res = pcall(function()
		return cf:InvokeServer(table.unpack(args, 1, args.n))
	end)
	if ok then
		return res
	end
	return nil
end

local function safeText(value)
	if value == nil then
		return ""
	end
	return tostring(value)
end

local function equipCategory(cat)
	local char = LP.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil
	end
	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped and equipped.ToolTip == cat then
		return equipped
	end
	local containers = { char, LP:FindFirstChild("Backpack") }
	for _, container in ipairs(containers) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") and tool.ToolTip == cat then
					pcall(function()
						hum:EquipTool(tool)
					end)
					return tool
				end
			end
		end
	end
	return nil
end

-- RegisterAttack / RegisterHit (M1 server hit registration used by Blox Fruits)
local RegisterAttack, RegisterHit
local function ensureNet()
	if RegisterAttack and RegisterHit then
		return true
	end
	local ok, net = pcall(function()
		local modules = RS:WaitForChild("Modules", 5)
		return modules and modules:WaitForChild("Net", 5)
	end)
	if not ok or not net then
		return false
	end
	local ok1, ra = pcall(function()
		return net:WaitForChild("RE/RegisterAttack", 5)
	end)
	local ok2, netMod = pcall(require, net)
	local ok3, rh = false, nil
	if ok2 and netMod then
		ok3, rh = pcall(function()
			return netMod:RemoteEvent("RegisterHit", true)
		end)
	end
	if ok1 and ok2 and ok3 and ra and rh then
		RegisterAttack, RegisterHit = ra, rh
		return true
	end
	return false
end

local FarmState = {
	lastAttack = 0,
	lastSkill = 0,
	skillIndex = 0,
	lastBring = 0,
	chestIgnore = setmetatable({}, { __mode = "k" }),
	chestSince = setmetatable({}, { __mode = "k" }),
	fruitIgnore = setmetatable({}, { __mode = "k" }),
	statusLabel = nil,
}

local function combatHit(mobList)
	if not ensureNet() then
		return false
	end
	local hitList = {}
	for _, mob in ipairs(mobList) do
		if mob and mob.Parent then
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local part = mob:FindFirstChild("HumanoidRootPart") or mob:FindFirstChild("Head") or mob.PrimaryPart
			if part and (not hum or hum.Health > 0) then
				hitList[#hitList + 1] = { mob, part }
			end
		end
	end
	if #hitList == 0 then
		return false
	end
	local first = table.remove(hitList, 1)
	pcall(function()
		RegisterAttack:FireServer(0)
		RegisterHit:FireServer(first[2], hitList)
	end)
	return true
end

local function fireFruitM1(tool, targetPos, root)
	if not (tool and root and targetPos) then
		return false
	end
	local remote = tool:FindFirstChild("LeftClickRemote")
	if not remote or not remote:IsA("RemoteEvent") then
		return false
	end
	local offset = targetPos - root.Position
	if offset.Magnitude < 0.01 then
		return false
	end
	pcall(function()
		remote:FireServer(offset.Unit, 1)
	end)
	return true
end

local SKILL_KEYS = { "Z", "X", "C", "V", "F" }
local function useSkills()
	if not Config["Auto Skills"] then
		return
	end
	local now = tick()
	local delay = math.max(0.08, tonumber(Config["Skill Delay"]) or 0.25)
	if now - FarmState.lastSkill < delay then
		return
	end
	FarmState.lastSkill = now
	FarmState.skillIndex = (FarmState.skillIndex % #SKILL_KEYS) + 1
	local key = SKILL_KEYS[FarmState.skillIndex]
	pcall(function()
		VIM:SendKeyEvent(true, key, false, game)
	end)
	task.delay(0.05, function()
		pcall(function()
			VIM:SendKeyEvent(false, key, false, game)
		end)
	end)
end

local function isMobAlive(mob)
	if not mob or not mob.Parent then
		return false
	end
	if mob:GetAttribute("IsBoat") then
		return false
	end
	if mob:FindFirstChild("Ignored") then
		return false
	end
	local hum = mob:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	return mob:FindFirstChild("HumanoidRootPart") ~= nil
end

local function getEnemiesFolder()
	return workspace:FindFirstChild("Enemies")
end

local function collectEnemies(center, range, filterName)
	local list = {}
	local folder = getEnemiesFolder()
	if not folder then
		return list
	end
	local needle = nil
	if filterName and filterName ~= "" then
		needle = string.lower(tostring(filterName))
	end
	for _, mob in ipairs(folder:GetChildren()) do
		if isMobAlive(mob) then
			local part = mob.HumanoidRootPart
			local dist = (part.Position - center).Magnitude
			local okName = true
			if needle then
				okName = string.find(string.lower(mob.Name), needle, 1, true) ~= nil
			end
			if okName and dist <= range then
				list[#list + 1] = { mob = mob, part = part, dist = dist }
			end
		end
	end
	table.sort(list, function(a, b)
		return a.dist < b.dist
	end)
	return list
end

local function bringMobs(targetEntry, hoverPos)
	if tick() - FarmState.lastBring < 0.45 then
		return
	end
	FarmState.lastBring = tick()
	local folder = getEnemiesFolder()
	if not folder then
		return
	end
	local count = 0
	for _, mob in ipairs(folder:GetChildren()) do
		if mob ~= targetEntry.mob and mob.Name == targetEntry.mob.Name and isMobAlive(mob) then
			local part = mob.HumanoidRootPart
			if part and (part.Position - hoverPos).Magnitude <= 260 then
				pcall(function()
					part.CFrame = CFrame.new(hoverPos + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3)))
					part.AssemblyLinearVelocity = Vector3.zero
				end)
				count = count + 1
				if count >= 6 then
					break
				end
			end
		end
	end
end

local function getPartOf(inst)
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst
	end
	local handle = inst:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		return handle
	end
	local hrp = inst:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	if inst.PrimaryPart then
		return inst.PrimaryPart
	end
	local ok, part = pcall(function()
		return inst:FindFirstChildWhichIsA("BasePart", true)
	end)
	if ok then
		return part
	end
	return nil
end

local function touchPart(part)
	local root = getHRP()
	if not (root and part) then
		return
	end
	pcall(function()
		if firetouchinterest then
			firetouchinterest(root, part, 0)
			task.wait(0.05)
			firetouchinterest(root, part, 1)
		end
	end)
	pcall(function()
		if fireproximityprompt then
			for _, d in ipairs(part:GetDescendants()) do
				if d:IsA("ProximityPrompt") then
					fireproximityprompt(d)
				end
			end
		end
	end)
end

local function findNearestChest(center)
	local best, bestPart, bestDist
	for _, chest in ipairs(CollectionService:GetTagged("_ChestTagged")) do
		if chest and chest.Parent and not chest:GetAttribute("IsDisabled") and not FarmState.chestIgnore[chest] then
			local part = getPartOf(chest)
			if part then
				local dist = (part.Position - center).Magnitude
				if dist < (bestDist or math.huge) then
					best, bestPart, bestDist = chest, part, dist
				end
			end
		end
	end
	return best, bestPart
end

local function findGroundFruit(center)
	local best, bestPart, bestDist, bestName
	for _, obj in ipairs(workspace:GetChildren()) do
		if (obj:IsA("Tool") or obj:IsA("Model")) and string.find(obj.Name, "Fruit") then
			local handle = obj:FindFirstChild("Handle") or obj.PrimaryPart
			if handle and handle:IsA("BasePart") then
				local dist = (handle.Position - center).Magnitude
				if dist < (bestDist or math.huge) and not FarmState.fruitIgnore[obj] then
					best, bestPart, bestDist, bestName = obj, handle, dist, obj.Name
				end
			end
		end
	end
	return best, bestPart, bestName
end

--==============================================================
-- PAGE: FARM
--==============================================================
addSection(farmPage, "Auto Farm")
addToggle(farmPage, "Auto Farm", false)
addDropdown(farmPage, "Weapon Type", { "Melee", "Sword", "Blox Fruit" }, "Melee")
addInput(farmPage, "Mob Name Filter", "empty = any mob", "")
addSlider(farmPage, "Farm Range", 50, 3000, 600, 50, function(v)
	return tostring(math.floor(v))
end)
addSlider(farmPage, "Hover Height", 5, 60, 15, 1, function(v)
	return tostring(math.floor(v))
end)
addToggle(farmPage, "Fast Attack", true)
addToggle(farmPage, "Bring Mob", false)
FarmState.statusLabel = addLabel(farmPage, "Farm Status: Idle")

addSection(farmPage, "Kill Aura")
addToggle(farmPage, "Kill Aura", false)
addSlider(farmPage, "Aura Range", 20, 300, 80, 5, function(v)
	return tostring(math.floor(v))
end)

addSection(farmPage, "Auto Collect")
addToggle(farmPage, "Auto Chest", false)
addToggle(farmPage, "Auto Collect Fruit", false)
addLabel(farmPage, "Tip: Auto Farm > Kill Aura > Chest > Fruit (priority).")

--==============================================================
-- PAGE: COMBAT
--==============================================================
addSection(combatPage, "Aimbot")
addDropdown(combatPage, "Aimbot Target", { "Off", "Players", "Mobs" }, "Off")
addSlider(combatPage, "Aimbot FOV", 20, 180, 100, 5, function(v)
	return tostring(math.floor(v)) .. "°"
end)
addSlider(combatPage, "Aimbot Smoothness", 1, 10, 3, 1, function(v)
	return tostring(math.floor(v))
end)

addSection(combatPage, "Skills & Haki")
addToggle(combatPage, "Auto Skills", false)
addSlider(combatPage, "Skill Delay", 0.1, 2, 0.25, 0.05, function(v)
	return string.format("%.2fs", v)
end)
addToggle(combatPage, "Auto Buso Haki", true)
addToggle(combatPage, "Auto Observation", false)
addLabel(combatPage, "Auto Skills presses Z X C V F in combat.")

--==============================================================
-- PAGE: TELEPORT (islands data + UI later)
--==============================================================
local ISLANDS_FIRST = {
	["Start Island"] = CFrame.new(1045.99, 72.83, 1610.05),
	["Marine Start"] = CFrame.new(-2636.48, 85.61, 2001.42),
	["Middle Town"] = CFrame.new(-706.22, 48.31, 1586.53),
	["Jungle"] = CFrame.new(-1514.13, 75.22, 63.81),
	["Pirate Village"] = CFrame.new(-1075.25, 69.30, 3914.24),
	["Desert"] = CFrame.new(916.21, 37.65, 4412.62),
	["Frozen Village"] = CFrame.new(1305, 121, -1334),
	["MarineFord"] = CFrame.new(-4716, 64, 4319),
	["Colosseum"] = CFrame.new(-1266, 115, -2836),
	["Sky 1st Floor"] = CFrame.new(-4805.72, 943.49, -894.96),
	["Sky 2nd Floor"] = CFrame.new(-4270.89, 1089.60, -407.52),
	["Sky 3rd Floor"] = CFrame.new(-6044.16, 5502.59, 2173.78),
	["Prison"] = CFrame.new(5060, 134, 736),
	["Magma Village"] = CFrame.new(-5369, 82, 8610),
	["Underwater City"] = CFrame.new(61351, 120, 1287),
	["Fountain City"] = CFrame.new(5142, 152, 4021),
	["House Cyborg's"] = CFrame.new(6311, 122, 4923),
	["Shank's Room"] = CFrame.new(-1501, 39, 15),
	["Mob Island"] = CFrame.new(-2868, 81, 5390),
}

local ISLANDS_SECOND = {
	["First Spot"] = CFrame.new(82.95, 18.07, 2834.99),
	["Kingdom of Rose"] = CFrame.new(-260, 40, 2860),
	["Dark Arena"] = CFrame.new(-2700, 120, 3600),
	["Flamingo Mansion"] = CFrame.new(-390.10, 331.89, 673.46),
	["Flamingo Room"] = CFrame.new(2302.19, 15.18, 663.81),
	["Green Bit"] = CFrame.new(-2372.15, 72.99, -3166.51),
	["Cafe"] = CFrame.new(-385.25, 73.05, 297.39),
	["Factory"] = CFrame.new(430.43, 210.02, -432.50),
	["Colosseum"] = CFrame.new(-1836.58, 44.59, 1360.31),
	["Ghost Island"] = CFrame.new(-5571.84, 195.18, -795.43),
	["Ghost Island 2nd"] = CFrame.new(-5931.78, 5.20, -1189.69),
	["Snow Mountain"] = CFrame.new(1384.68, 453.57, -4990.10),
	["Hot and Cold"] = CFrame.new(-6026.96, 14.75, -5071.96),
	["Magma Side"] = CFrame.new(-5478.39, 15.98, -5246.91),
	["Cursed Ship"] = CFrame.new(902.06, 124.75, 33071.81),
	["Door Ship"] = CFrame.new(-6495, 116, -112),
	["Frosted Island"] = CFrame.new(5400.40, 28.22, -6236.99),
	["Forgotten Island"] = CFrame.new(-3043.32, 238.88, -10191.58),
	["Usoapp Island"] = CFrame.new(4748.79, 8.35, 2849.58),
	["Raids Low"] = CFrame.new(-5554.95, 329.08, -5930.31),
	["Minisky"] = CFrame.new(-260.36, 49325.70, -35259.30),
}

local ISLANDS_THIRD = {
	["Port Town"] = CFrame.new(-287, 30, 5388),
	["Hydra Island"] = CFrame.new(3399.32, 72.41, 1573.0),
	["Temple (Yama/Enma)"] = CFrame.new(5247, 7, 1097),
	["House Hydra Island"] = CFrame.new(5245, 602, 251),
	["Great Tree"] = CFrame.new(2443, 36, -6573),
	["Castle on the Sea"] = CFrame.new(-5500, 314, -2855),
	["Mansion"] = CFrame.new(-12548, 337, -7481),
	["Floating Turtle"] = CFrame.new(-10016, 332, -8326),
	["Haunted Castle"] = CFrame.new(-9509.35, 142.13, 5535.16),
	["Peanut Island"] = CFrame.new(-2131, 38, -10106),
	["Ice Cream Island"] = CFrame.new(-950, 59, -10907),
	["CakeLoaf"] = CFrame.new(-1762, 38, -11878),
	["Tiki"] = CFrame.new(-16204.08, 9.09, 479.23),
}

local SEA_BY_PLACE = {
	[2753915549] = 1,
	[85211729168715] = 1,
	[4442272183] = 2,
	[79091703265657] = 2,
	[7449423635] = 3,
	[100117331123089] = 3,
}
local ISLAND_MAPS = { [1] = ISLANDS_FIRST, [2] = ISLANDS_SECOND, [3] = ISLANDS_THIRD }

local function currentSea()
	return SEA_BY_PLACE[game.PlaceId] or 1
end

local function getIslandNames()
	local names = {}
	for name in pairs(ISLAND_MAPS[currentSea()]) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end

local function getIslandCFrame(name)
	local sea = currentSea()
	if name == "Kingdom of Rose" or name == "Dark Arena" then
		local origin = workspace:FindFirstChild("_WorldOrigin")
		local locs = origin and origin:FindFirstChild("Locations")
		local loc = locs and locs:FindFirstChild(name)
		if loc then
			local ok, cf = pcall(function()
				return loc.CFrame
			end)
			if ok and typeof(cf) == "CFrame" then
				return cf
			end
			local attr = loc:GetAttribute("CFrame")
			if typeof(attr) == "CFrame" then
				return attr
			end
		end
	end
	local map = ISLAND_MAPS[sea]
	return map and map[name]
end

local lastPlaceId = game.PlaceId
local function tweenTeleport(targetCFrame)
	local root = getHRP()
	if not root or not targetCFrame then
		Notify("Teleport", "Character not found or invalid location.")
		return false
	end
	if Config["Smooth Teleport"] then
		task.spawn(function()
			local start = root.CFrame
			local startT = tick()
			local dur = 0.35
			while tick() - startT < dur and root.Parent do
				local a = math.clamp((tick() - startT) / dur, 0, 1)
				root.CFrame = start:Lerp(targetCFrame, a)
				root.Velocity = Vector3.zero
				RunService.Heartbeat:Wait()
			end
			if root.Parent then
				root.CFrame = targetCFrame
				root.Velocity = Vector3.zero
			end
		end)
	else
		root.CFrame = targetCFrame
		root.Velocity = Vector3.zero
	end
	return true
end

addSection(telePage, "Islands (auto updates with sea)")
local islandDd = addDropdown(telePage, "Island", getIslandNames(), "Start Island")
addToggle(telePage, "Smooth Teleport", false)
addButton(telePage, "Teleport to Island", function()
	local name = Config["Island"]
	local cf = getIslandCFrame(name)
	if not cf then
		Notify("Teleport", "Island not found: " .. tostring(name))
		return
	end
	tweenTeleport(cf)
end)

addSection(telePage, "NPCs")
local npcDd = addDropdown(telePage, "NPC", { "(none)" }, "(none)")
local function refreshNPCs()
	local names, seen = {}, {}
	local folder = workspace:FindFirstChild("NPCs")
	if folder then
		for _, npc in ipairs(folder:GetChildren()) do
			if npc:IsA("Model") and npc.Name ~= "" and not seen[npc.Name] then
				local part = getPartOf(npc)
				if part then
					seen[npc.Name] = true
					names[#names + 1] = npc.Name
				end
			end
		end
	end
	table.sort(names)
	npcDd.SetOptions(names, true)
end
refreshNPCs()
addButton(telePage, "Refresh NPC List", function()
	refreshNPCs()
	Notify("NPC", "NPC list refreshed.")
end)
addButton(telePage, "Teleport to NPC", function()
	local name = Config["NPC"]
	if not name or name == "(none)" then
		Notify("NPC", "Select an NPC first.")
		return
	end
	local folder = workspace:FindFirstChild("NPCs")
	local target
	if folder then
		for _, npc in ipairs(folder:GetChildren()) do
			if npc.Name == name then
				target = npc
				break
			end
		end
		if not target then
			for _, d in ipairs(folder:GetDescendants()) do
				if d:IsA("Model") and d.Name == name then
					target = d
					break
				end
			end
		end
	end
	local part = getPartOf(target)
	if not part then
		Notify("NPC", "NPC not in workspace (streamed out?): " .. tostring(name))
		return
	end
	tweenTeleport(part.CFrame * CFrame.new(0, 3, 4))
end)

addSection(telePage, "Quick Travel (change sea)")
addButton(telePage, "Go to Sea 1 (Old World)", function()
	invoke("TravelMain")
	Notify("Teleport", "Requested travel to Sea 1.")
end)
addButton(telePage, "Go to Sea 2 (New World)", function()
	invoke("TravelDressrosa")
	Notify("Teleport", "Requested travel to Sea 2.")
end)
addButton(telePage, "Go to Sea 3 (Third Sea)", function()
	invoke("TravelZou")
	Notify("Teleport", "Requested travel to Sea 3.")
end)

--==============================================================
-- PAGE: FRUIT
--==============================================================
addSection(fruitPage, "Fruit Sniper (Shop)")
local fruitStatus = addLabel(fruitPage, "Sniper: Idle")
addToggle(fruitPage, "Fruit Sniper", false)
addSlider(fruitPage, "Max Price", 0, 15000000, 1000000, 100000, fmtNum)
addInput(fruitPage, "Fruit Whitelist", "Rocket, Spin, Light (empty = all)", "")

addSection(fruitPage, "Inventory")
addButton(fruitPage, "Store All Fruits in Backpack", function()
	local stored = 0
	local containers = { LP:FindFirstChild("Backpack"), LP.Character }
	for _, container in ipairs(containers) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") and string.find(tool.Name, "Fruit") then
					local base = string.gsub(tool.Name, " Fruit$", "")
					local orig = tool:GetAttribute("OriginalName") or (base .. "-" .. base)
					local ok, res = pcall(function()
						return invoke("StoreFruit", orig, tool)
					end)
					stored = stored + 1
					task.wait(0.25)
				end
			end
		end
	end
	Notify("Fruit", "Store requests sent: " .. stored)
end)
addButton(fruitPage, "Buy Random Fruit (Gacha)", function()
	local ok, res = pcall(function()
		local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
		local rf = net and net:FindFirstChild("RF/GachaNetworkRF")
		if rf then
			return rf:InvokeServer({ Context = "Purchase", BoxName = "ZiolesGacha" })
		end
	end)
	Notify("Fruit", ok and "Gacha request sent." or "Gacha not available right now.")
end)
addLabel(fruitPage, "Sniper buys fruits from shop when price <= Max Price.")

--==============================================================
-- PAGE: PLAYER
--==============================================================
local FlyState = { bv = nil, gyro = nil, active = false, up = false, down = false }

addSection(playerPage, "Movement")
addToggle(playerPage, "Walk Speed", false)
addSlider(playerPage, "Speed Value", 16, 300, 100, 2, function(v)
	return fmtNum(v)
end)
addToggle(playerPage, "Jump Power", false)
addSlider(playerPage, "Jump Value", 50, 500, 100, 5, function(v)
	return fmtNum(v)
end)
addToggle(playerPage, "Infinite Jump", false)
addToggle(playerPage, "No Clip", false)
addToggle(playerPage, "Fly", false)
addSlider(playerPage, "Fly Speed", 50, 500, 120, 10, function(v)
	return fmtNum(v)
end)
addHoldButton(playerPage, "Fly Up (hold)", function()
	FlyState.up = true
end, function()
	FlyState.up = false
end)
addHoldButton(playerPage, "Fly Down (hold)", function()
	FlyState.down = true
end, function()
	FlyState.down = false
end)

addSection(playerPage, "Character")
addToggle(playerPage, "Auto Stats", false)
addDropdown(playerPage, "Select Stat", { "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }, "Melee")
addToggle(playerPage, "Anti AFK", true)
addLabel(playerPage, "Auto Buso / Observation are in the Combat tab.")

--==============================================================
-- PAGE: ESP
--==============================================================
addSection(espPage, "ESP (Drawing API)")
addToggle(espPage, "Player ESP", false)
addToggle(espPage, "Mob ESP", false)
addToggle(espPage, "Fruit ESP", false)
addToggle(espPage, "Chest ESP", false)
addLabel(espPage, "Requires executor Drawing API (most executors support it).")

--==============================================================
-- PAGE: SHOP
--==============================================================
addSection(shopPage, "Abilities")
addButton(shopPage, "Buy Geppo / Skyjump (10,000 Beli)", function()
	invoke("BuyHaki", "Geppo")
	Notify("Shop", "Requested Geppo.")
end)
addButton(shopPage, "Buy Buso Haki (25,000 Beli)", function()
	invoke("BuyHaki", "Buso")
	Notify("Shop", "Requested Buso Haki.")
end)
addButton(shopPage, "Buy Observation Haki (750,000 Beli)", function()
	invoke("KenTalk", "Buy")
	Notify("Shop", "Requested Observation Haki.")
end)
addButton(shopPage, "Buy Soru (100,000 Beli)", function()
	invoke("BuyHaki", "Soru")
	Notify("Shop", "Requested Soru.")
end)

addSection(shopPage, "Races")
addButton(shopPage, "Buy Race Cyborg", function()
	invoke("CyborgTrainer", "Buy")
	Notify("Shop", "Requested Cyborg race.")
end)
addButton(shopPage, "Buy Race Ghoul", function()
	invoke("Ectoplasm", "BuyCheck", 4)
	invoke("Ectoplasm", "Change", 4)
	Notify("Shop", "Requested Ghoul race.")
end)

addSection(shopPage, "Codes")
local REDEEM_CODES = {
	"EASTEREXP", "BANEXPLOIT", "NOMOREHACKS", "WildDares", "BossBuild",
	"GetPranked", "EARN_FRUITS", "Sub2UncleKizaru", "FIGHT4FRUIT", "kittgaming",
	"TRIPLEABUSE", "Sub2CaptainMaui", "Sub2Fer999", "Enyu_is_Pro", "Magicbus",
	"JCWK", "Starcodeheo", "Bluxxy", "SUB2GAMERROBOT_EXP1", "Sub2NoobMaster123",
	"Sub2Daigrock", "Axiore", "TantaiGaming", "StrawHatMaine", "Sub2OfficialNoobie",
	"TheGreatAce", "SEATROLLIN", "24NOADMIN", "ADMIN_TROLL", "NEWTROLL",
	"SECRET_ADMIN", "staffbattle", "NOEXPLOIT", "NOOB2ADMIN", "CODESLIDE",
	"fruitconcepts",
}
addButton(shopPage, "Redeem All Codes (may take a while)", function()
	local remotes = RS:FindFirstChild("Remotes")
	local redeem = remotes and remotes:FindFirstChild("Redeem")
	if not redeem then
		Notify("Codes", "Redeem remote not found.")
		return
	end
	local count = 0
	for _, code in ipairs(REDEEM_CODES) do
		pcall(function()
			redeem:InvokeServer(code)
		end)
		count = count + 1
		task.wait(0.12)
	end
	Notify("Codes", "Sent " .. count .. " codes.")
end)

--==============================================================
-- PAGE: SERVER
--==============================================================
addSection(serverPage, "Server")
local serverInfo = addLabel(serverPage, "JobId: " .. tostring(game.JobId))
addButton(serverPage, "Hop Server (Low Players)", function()
	local ok, raw = pcall(function()
		return game:HttpGet(
			string.format(
				"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true",
				game.PlaceId
			)
		)
	end)
	if not ok or type(raw) ~= "string" then
		Notify("Server Hop", "Failed to fetch server list.")
		return
	end
	local ok2, data = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then
		Notify("Server Hop", "Invalid server list response.")
		return
	end
	local best
	for _, srv in ipairs(data.data) do
		if srv.id and srv.id ~= game.JobId and tonumber(srv.playing or 99) < tonumber(srv.maxPlayers or 0) then
			if not best or tonumber(srv.playing or 99) < tonumber(best.playing or 99) then
				best = srv
			end
		end
	end
	if not best then
		Notify("Server Hop", "No suitable server found.")
		return
	end
	Notify("Server Hop", "Joining server with " .. tostring(best.playing) .. " players...")
	pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, LP)
	end)
end)
addButton(serverPage, "Rejoin This Server", function()
	pcall(function()
		TeleportService:Teleport(game.PlaceId, LP)
	end)
end)
addButton(serverPage, "Copy Job ID", function()
	if setclipboard then
		pcall(function()
			setclipboard(game.JobId)
		end)
		Notify("Server", "Job ID copied to clipboard.")
	else
		Notify("Server", "Clipboard not supported.")
	end
end)
addButton(serverPage, "Copy Place ID", function()
	if setclipboard then
		pcall(function()
			setclipboard(tostring(game.PlaceId))
		end)
		Notify("Server", "Place ID copied: " .. tostring(game.PlaceId))
	end
end)

--==============================================================
-- PAGE: SETTINGS
--==============================================================
addSection(settingsPage, "Interface")
addButton(settingsPage, "Hide GUI (RightShift / round button)", function()
	toggleVisible(false)
end)
addButton(settingsPage, "Minimize / Restore Window", function()
	setMinimized(not minimized)
end)
addButton(settingsPage, "Reset UI Position", function()
	centerWindow()
end)
addSection(settingsPage, "About")
addLabel(settingsPage, "Nova Hub - Blox Fruits (Topi/Redz style)")
addLabel(settingsPage, "Toggle GUI: RightShift | Floating round button always works")
addButton(settingsPage, "Unload Script", function()
	Notify("Nova Hub", "Unloading...", 1)
	task.wait(0.1)
	unloadSafe()
end)

--==============================================================
-- FLY
--==============================================================
local function stopFly()
	if FlyState.bv then
		pcall(function()
			FlyState.bv:Destroy()
		end)
		FlyState.bv = nil
	end
	if FlyState.gyro then
		pcall(function()
			FlyState.gyro:Destroy()
		end)
		FlyState.gyro = nil
	end
	local hum = getHum()
	if hum then
		pcall(function()
			hum.PlatformStand = false
		end)
	end
	FlyState.active = false
	FlyState.up = false
	FlyState.down = false
end

local function startFly()
	local char = LP.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return false
	end
	local bv = Instance.new("BodyVelocity")
	bv.Name = "NovaFly"
	bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
	bv.Velocity = Vector3.zero
	bv.Parent = root
	local gyro = Instance.new("BodyGyro")
	gyro.Name = "NovaFlyGyro"
	gyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
	gyro.P = 10000
	gyro.Parent = root
	FlyState.bv = bv
	FlyState.gyro = gyro
	FlyState.active = true
	return true
end

--==============================================================
-- INITIAL TAB
--==============================================================
selectTab("Farm")

--==============================================================
-- GLOBAL KEYBINDS
--==============================================================
Track(UIS.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift then
		if UIS:GetFocusedTextBox() then
			return
		end
		toggleVisible()
	end
end))

Track(LP.Idled:Connect(function()
	if not Config["Anti AFK"] then
		return
	end
	task.spawn(function()
		pcall(function()
			VU:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
			task.wait(1)
			VU:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
		end)
	end)
end))

Track(UIS.JumpRequest:Connect(function()
	if not Config["Infinite Jump"] then
		return
	end
	local hum = getHum()
	if hum then
		task.delay(0.12, function()
			if Config["Infinite Jump"] and hum and hum.Parent then
				pcall(function()
					hum:ChangeState(Enum.HumanoidStateType.Jumping)
				end)
			end
		end)
	end
end))

--==============================================================
-- FRUIT SNIPER
--==============================================================
local function normalizeFruitName(s)
	s = string.lower(tostring(s or ""))
	s = string.gsub(s, "%s*fruit$", "")
	s = string.gsub(s, "%-fruit$", "")
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

local function parseWhitelist(str)
	if not str or str == "" then
		return nil
	end
	local set = {}
	local any = false
	for token in string.gmatch(str, "[^,]+") do
		token = string.gsub(token, "^%s+", "")
		token = string.gsub(token, "%s+$", "")
		if token ~= "" then
			local n = normalizeFruitName(token)
			if n ~= "" then
				set[n] = true
				any = true
			end
		end
	end
	if not any then
		return nil
	end
	return set
end

local function fruitAllowed(name, set)
	if not set then
		return true
	end
	local n = normalizeFruitName(name)
	for key in pairs(set) do
		if string.find(n, key, 1, true) or string.find(key, n, 1, true) then
			return true
		end
	end
	return false
end

task.spawn(function()
	local lastCheck = 0
	local pending = {}
	while RUNNING and screen.Parent do
		local ok, err = pcall(function()
			if not Config["Fruit Sniper"] then
				return
			end
			if tick() - lastCheck < 2.5 then
				return
			end
			lastCheck = tick()
			local cf = getCommF()
			if not cf then
				return
			end
			local okF, fruits = pcall(function()
				return cf:InvokeServer("GetFruits", false)
			end)
			if not (okF and type(fruits) == "table") then
				fruitStatus.SetText("Sniper: GetFruits failed")
				return
			end
			local maxPrice = tonumber(Config["Max Price"]) or 1000000
			local allow = parseWhitelist(Config["Fruit Whitelist"])
			local data = LP:FindFirstChild("Data")
			local df = data and data:FindFirstChild("DevilFruit")
			local owned = df and df.Value
			local bought = false
			for _, fruit in ipairs(fruits) do
				if type(fruit) == "table" and fruit.Name and fruit.Price then
					local price = tonumber(fruit.Price) or math.huge
					if price <= maxPrice and fruit.Name ~= owned and fruitAllowed(fruit.Name, allow) then
						if not pending[fruit.Name] then
							pending[fruit.Name] = true
							local okB, res = pcall(function()
								return cf:InvokeServer("PurchaseRawFruit", fruit.Name)
							end)
							if okB then
								Notify("Fruit Sniper", "Buying " .. tostring(fruit.Name) .. " for " .. fmtNum(price) .. "!")
								fruitStatus.SetText("Sniper: Bought " .. tostring(fruit.Name) .. " (" .. fmtNum(price) .. ")")
							else
								fruitStatus.SetText("Sniper: Purchase failed")
							end
							task.delay(6, function()
								pending[fruit.Name] = nil
							end)
							bought = true
							break
						end
					end
				end
			end
			if not bought then
				fruitStatus.SetText("Sniper: watching (<= " .. fmtNum(maxPrice) .. ")")
			end
		end)
		if not ok then
			warn("[NovaHub] sniper error: " .. tostring(err))
		end
		task.wait(0.4)
	end
end)

--==============================================================
-- FARM / KILL AURA / CHEST / GROUND FRUIT LOOP
--==============================================================
task.spawn(function()
	while RUNNING and screen.Parent do
		local ok, err = pcall(function()
			local char = LP.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not (char and root and hum and hum.Health > 0) then
				FarmState.statusLabel.SetText("Farm Status: waiting for character...")
				return
			end
			local center = root.Position
			local busy = false

			if Config["Auto Farm"] then
				local range = tonumber(Config["Farm Range"]) or 600
				local list = collectEnemies(center, range, Config["Mob Name Filter"])
				if #list > 0 then
					local target = list[1]
					local hoverHeight = tonumber(Config["Hover Height"]) or 15
					local hover = target.part.Position + Vector3.new(0, hoverHeight, 0)
					root.CFrame = CFrame.lookAt(hover, target.part.Position)
					root.Velocity = Vector3.zero
					if Config["Bring Mob"] then
						bringMobs(target, hover)
					end
					local cat = Config["Weapon Type"] or "Melee"
					local tool = equipCategory(cat)
					local interval = Config["Fast Attack"] and 0.07 or 0.16
					if tick() - FarmState.lastAttack >= interval then
						FarmState.lastAttack = tick()
						if cat == "Blox Fruit" and tool and tool:FindFirstChild("LeftClickRemote") then
							fireFruitM1(tool, target.part.Position, root)
						else
							if cat == "Blox Fruit" then
								equipCategory("Melee")
							end
							combatHit({ target.mob })
						end
					end
					useSkills()
					FarmState.statusLabel.SetText(
						"Farm Status: " .. target.mob.Name .. " | " .. tostring(math.floor(target.dist)) .. "m"
					)
				else
					FarmState.statusLabel.SetText("Farm Status: no mobs in " .. tostring(math.floor(range)) .. "m")
				end
				busy = true
			elseif Config["Kill Aura"] then
				local range = tonumber(Config["Aura Range"]) or 80
				local list = collectEnemies(center, range, Config["Mob Name Filter"])
				if #list > 0 then
					local cat = Config["Weapon Type"] or "Melee"
					local tool = equipCategory(cat)
					local interval = Config["Fast Attack"] and 0.07 or 0.16
					if tick() - FarmState.lastAttack >= interval then
						FarmState.lastAttack = tick()
						if cat == "Blox Fruit" and tool and tool:FindFirstChild("LeftClickRemote") then
							for _, e in ipairs(list) do
								fireFruitM1(tool, e.part.Position, root)
							end
						else
							local mobs = {}
							for _, e in ipairs(list) do
								mobs[#mobs + 1] = e.mob
							end
							if cat == "Blox Fruit" then
								equipCategory("Melee")
							end
							combatHit(mobs)
						end
					end
					useSkills()
					FarmState.statusLabel.SetText("Farm Status: Kill Aura (" .. tostring(#list) .. " mobs)")
				else
					FarmState.statusLabel.SetText("Farm Status: Kill Aura idle")
				end
				busy = true
			end

			if not busy and Config["Auto Chest"] then
				local chest, part = findNearestChest(center)
				if chest and part then
					root.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
					root.Velocity = Vector3.zero
					touchPart(part)
					if not FarmState.chestSince[chest] then
						FarmState.chestSince[chest] = tick()
					end
					if chest:GetAttribute("IsDisabled") or tick() - FarmState.chestSince[chest] > 3.5 then
						FarmState.chestIgnore[chest] = true
						FarmState.chestSince[chest] = nil
					end
					FarmState.statusLabel.SetText("Farm Status: collecting chest...")
				else
					FarmState.statusLabel.SetText("Farm Status: Auto Chest (none found)")
				end
				busy = true
			end

			if not busy and Config["Auto Collect Fruit"] then
				local fruit, part, name = findGroundFruit(center)
				if fruit and part then
					root.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
					root.Velocity = Vector3.zero
					touchPart(part)
					if not FarmState.chestSince[fruit] then
						FarmState.chestSince[fruit] = tick()
					end
					if tick() - FarmState.chestSince[fruit] > 4 then
						FarmState.fruitIgnore[fruit] = true
						FarmState.chestSince[fruit] = nil
					end
					FarmState.statusLabel.SetText("Farm Status: collecting " .. tostring(name))
				else
					FarmState.statusLabel.SetText("Farm Status: no ground fruit")
				end
				busy = true
			end

			if not busy then
				FarmState.statusLabel.SetText("Farm Status: Idle")
			end
		end)
		if not ok then
			warn("[NovaHub] farm loop error: " .. tostring(err))
		end
		task.wait(0.06)
	end
end)

--==============================================================
-- PLAYER LOOP (stats / haki / noclip restore / sea dropdown update)
--==============================================================
local PlayerState = { speedOn = false, jumpOn = false, noclipActive = false, busoAt = 0, kenAt = 0, statAt = 0 }
task.spawn(function()
	while RUNNING and screen.Parent do
		local ok, err = pcall(function()
			-- update island dropdown if place changed (after sea travel)
			if game.PlaceId ~= lastPlaceId then
				lastPlaceId = game.PlaceId
				islandDd.SetOptions(getIslandNames(), false)
			end

			local char = LP.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				if Config["Walk Speed"] then
					hum.WalkSpeed = tonumber(Config["Speed Value"]) or 16
					PlayerState.speedOn = true
				elseif PlayerState.speedOn then
					hum.WalkSpeed = 16
					PlayerState.speedOn = false
				end
				if Config["Jump Power"] then
					hum.UseJumpPower = true
					hum.JumpPower = tonumber(Config["Jump Value"]) or 50
					PlayerState.jumpOn = true
				elseif PlayerState.jumpOn then
					hum.UseJumpPower = true
					hum.JumpPower = 50
					PlayerState.jumpOn = false
				end
			end

			if Config["No Clip"] then
				PlayerState.noclipActive = true
			elseif PlayerState.noclipActive then
				PlayerState.noclipActive = false
				if char then
					for _, part in ipairs(char:GetDescendants()) do
						if part:IsA("BasePart") then
							part.CanCollide = true
						end
					end
				end
			end

			if Config["Auto Buso Haki"] and tick() - PlayerState.busoAt > 1 then
				PlayerState.busoAt = tick()
				if char and not char:FindFirstChild("HasBuso") then
					pcall(function()
						invoke("Buso")
					end)
				end
			end

			if Config["Auto Observation"] and tick() - PlayerState.kenAt > 5 then
				PlayerState.kenAt = tick()
				local remotes = RS:FindFirstChild("Remotes")
				local commE = remotes and remotes:FindFirstChild("CommE")
				if commE then
					pcall(function()
						commE:FireServer("Ken", true)
					end)
				end
			end

			if Config["Auto Stats"] and tick() - PlayerState.statAt > 0.9 then
				PlayerState.statAt = tick()
				local data = LP:FindFirstChild("Data")
				local points = data and data:FindFirstChild("Points")
				if points and points.Value > 0 then
					invoke("AddPoint", Config["Select Stat"] or "Melee", 9999)
				end
			end
		end)
		if not ok then
			warn("[NovaHub] player loop error: " .. tostring(err))
		end
		task.wait(0.2)
	end
end)

-- Noclip stepped loop
Track(RunService.Stepped:Connect(function()
	if not Config["No Clip"] then
		return
	end
	local char = LP.Character
	if not char then
		return
	end
	PlayerState.noclipActive = true
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.CanCollide then
			part.CanCollide = false
		end
	end
end))

--==============================================================
-- ESP
--==============================================================
local ESPState = { items = {} }

local function removeESPItem(item)
	if not item then
		return
	end
	pcall(function()
		item.text:Remove()
	end)
	pcall(function()
		item.square:Remove()
	end)
end

local function cleanupESP()
	for _, item in pairs(ESPState.items) do
		removeESPItem(item)
	end
	for k in pairs(ESPState.items) do
		ESPState.items[k] = nil
	end
end

local function espEnabled()
	return Config["Player ESP"] or Config["Mob ESP"] or Config["Fruit ESP"] or Config["Chest ESP"]
end

local function updateESP()
	if type(Drawing) ~= "table" and not Drawing then
		return
	end
	if not espEnabled() then
		if next(ESPState.items) ~= nil then
			cleanupESP()
		end
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local seen = {}
	local function add(key, pos, label, color)
		if not key or seen[key] then
			return
		end
		seen[key] = true
		local item = ESPState.items[key]
		if not item then
			local text = Drawing.new("Text")
			text.Size = 15
			text.Center = true
			text.Outline = true
			text.OutlineColor = Color3.new(0, 0, 0)
			text.Font = 2
			text.Transparency = 1
			text.Visible = false
			local square = Drawing.new("Square")
			square.Filled = false
			square.Thickness = 1.5
			square.Transparency = 1
			square.Visible = false
			item = { text = text, square = square }
			ESPState.items[key] = item
		end
		item.used = true
		item.pos = pos
		item.label = label
		item.color = color
	end

	if Config["Player ESP"] then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LP then
				local ch = plr.Character
				local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
				local ph = ch and ch:FindFirstChildOfClass("Humanoid")
				if ch and hrp and ph and ph.Health > 0 then
					add(ch, hrp.Position + Vector3.new(0, 2.5, 0), plr.DisplayName, Color3.fromRGB(255, 95, 95))
				end
			end
		end
	end

	if Config["Mob ESP"] then
		local folder = getEnemiesFolder()
		if folder then
			for _, mob in ipairs(folder:GetChildren()) do
				if isMobAlive(mob) then
					add(mob, mob.HumanoidRootPart.Position + Vector3.new(0, 2, 0), mob.Name, Color3.fromRGB(255, 165, 60))
				end
			end
		end
	end

	if Config["Fruit ESP"] then
		for _, obj in ipairs(workspace:GetChildren()) do
			if (obj:IsA("Tool") or obj:IsA("Model")) and string.find(obj.Name, "Fruit") then
				local handle = obj:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") then
					local label = string.gsub(obj.Name, "%-", " ")
					add(handle, handle.Position + Vector3.new(0, 1.5, 0), label, Color3.fromRGB(255, 225, 80))
				end
			end
		end
	end

	if Config["Chest ESP"] then
		for _, chest in ipairs(CollectionService:GetTagged("_ChestTagged")) do
			if chest and chest.Parent and not chest:GetAttribute("IsDisabled") then
				local part = getPartOf(chest)
				if part then
					add(chest, part.Position + Vector3.new(0, 1.5, 0), "Chest", Color3.fromRGB(90, 220, 140))
				end
			end
		end
	end

	for key, item in pairs(ESPState.items) do
		if not item.used then
			removeESPItem(item)
			ESPState.items[key] = nil
		else
			item.used = false
			local sp, onScreen = cam:WorldToViewportPoint(item.pos)
			if onScreen and sp.Z > 0 then
				local dist = math.floor((item.pos - cam.CFrame.Position).Magnitude)
				item.text.Text = tostring(item.label) .. " [" .. tostring(dist) .. "m]"
				item.text.Color = item.color
				item.text.Position = Vector2.new(sp.X, sp.Y - 20)
				item.text.Visible = true
				local h = math.clamp(1800 / math.max(sp.Z, 1), 18, 140)
				local w = h * 0.55
				item.square.Size = Vector2.new(w, h)
				item.square.Position = Vector2.new(sp.X - w / 2, sp.Y - h / 2)
				item.square.Color = item.color
				item.square.Visible = true
			else
				item.text.Visible = false
				item.square.Visible = false
			end
		end
	end
end

--==============================================================
-- RENDER LOOP: FLY + AIMBOT + ESP
--==============================================================
local Controls = nil
local function getControls()
	if Controls then
		return Controls
	end
	local ok, res = pcall(function()
		local pm = LP:WaitForChild("PlayerScripts", 5)
		local mod = pm and pm:WaitForChild("PlayerModule", 5)
		if not mod then
			return nil
		end
		return require(mod):GetControls()
	end)
	if ok then
		Controls = res
	end
	return Controls
end

local function updateFly(dt)
	if Config["Fly"] then
		local char = LP.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not (root and hum) then
			return
		end
		if not FlyState.active or not FlyState.bv or not FlyState.bv.Parent then
			stopFly()
			startFly()
		end
		if not (FlyState.bv and FlyState.gyro) then
			return
		end
		hum.PlatformStand = true
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local move = Vector3.zero
		if UIS:IsKeyDown(Enum.KeyCode.W) then
			move = move + cam.CFrame.LookVector
		end
		if UIS:IsKeyDown(Enum.KeyCode.S) then
			move = move - cam.CFrame.LookVector
		end
		if UIS:IsKeyDown(Enum.KeyCode.A) then
			move = move - cam.CFrame.RightVector
		end
		if UIS:IsKeyDown(Enum.KeyCode.D) then
			move = move + cam.CFrame.RightVector
		end
		local controls = getControls()
		if controls then
			local okm, mv = pcall(function()
				return controls:GetMoveVector()
			end)
			if okm and mv and mv.Magnitude > 0.01 then
				move = move + cam.CFrame.RightVector * mv.X - cam.CFrame.LookVector * mv.Z
			end
		end
		if UIS:IsKeyDown(Enum.KeyCode.Space) or FlyState.up then
			move = move + Vector3.new(0, 1, 0)
		end
		if UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.LeftControl) or FlyState.down then
			move = move - Vector3.new(0, 1, 0)
		end
		local speed = tonumber(Config["Fly Speed"]) or 120
		if move.Magnitude > 0.01 then
			FlyState.bv.Velocity = move.Unit * speed
		else
			FlyState.bv.Velocity = Vector3.zero
		end
		FlyState.gyro.CFrame = CFrame.new(root.Position, root.Position + cam.CFrame.LookVector)
	elseif FlyState.active then
		stopFly()
	end
end

local AimState = { target = nil }
local function updateAimbot(dt)
	local mode = Config["Aimbot Target"]
	if mode ~= "Players" and mode ~= "Mobs" then
		AimState.target = nil
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local fov = tonumber(Config["Aimbot FOV"]) or 100
	local best, bestScore = nil, math.huge

	local function consider(char, pos)
		local offset = pos - camPos
		local dist = offset.Magnitude
		if dist <= 0.1 or dist > 1800 then
			return
		end
		local angle = math.deg(math.acos(math.clamp(look:Dot(offset.Unit), -1, 1)))
		if angle <= fov * 0.5 then
			local score = angle * 2 + dist / 25
			if score < bestScore then
				bestScore = score
				best = { char = char, pos = pos }
			end
		end
	end

	if mode == "Players" then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LP then
				local ch = plr.Character
				local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
				local ph = ch and ch:FindFirstChildOfClass("Humanoid")
				if ch and hrp and ph and ph.Health > 0 then
					consider(ch, hrp.Position + Vector3.new(0, 1.5, 0))
				end
			end
		end
	else
		local folder = getEnemiesFolder()
		if folder then
			for _, mob in ipairs(folder:GetChildren()) do
				if isMobAlive(mob) then
					consider(mob, mob.HumanoidRootPart.Position + Vector3.new(0, 1.5, 0))
				end
			end
		end
	end

	AimState.target = best
	if best then
		local aimPos = best.pos
		local head = best.char and best.char:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			aimPos = head.Position
		end
		local goal = CFrame.lookAt(cam.CFrame.Position, aimPos)
		local smooth = math.clamp(tonumber(Config["Aimbot Smoothness"]) or 3, 1, 10)
		if smooth <= 1 then
			cam.CFrame = goal
		else
			cam.CFrame = cam.CFrame:Lerp(goal, math.clamp(dt * 12 / smooth, 0, 1))
		end
	end
end

local espAcc = 0
local renderWarned = false
Track(RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(function()
		updateFly(dt)
		updateAimbot(dt)
		espAcc = espAcc + dt
		if espAcc >= 0.08 then
			espAcc = 0
			updateESP()
		end
	end)
	if not ok and not renderWarned then
		renderWarned = true
		warn("[NovaHub] render error: " .. tostring(err))
	end
end))

-- stop fly on respawn
Track(LP.CharacterAdded:Connect(function()
	if FlyState.active then
		stopFly()
	end
end))

-- update scale periodically and after viewport changes
task.spawn(function()
	local lastSize = nil
	while RUNNING and screen.Parent do
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
		if vp and (not lastSize or vp ~= lastSize) then
			lastSize = vp
			updateScale()
			if not hidden and not minimized then
				centerWindow()
			end
		end
		task.wait(0.5)
	end
end)

--==============================================================
-- UNLOAD
--==============================================================
local unloaded = false
unloadSafe = function()
	if unloaded then
		return
	end
	unloaded = true
	RUNNING = false
	saveConfig()
	closePopup()
	pcall(stopFly)
	pcall(cleanupESP)
	pcall(function()
		local char = LP.Character
		if char then
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and PlayerState.noclipActive then
					part.CanCollide = true
				end
			end
		end
		local hum = getHum()
		if hum then
			hum.WalkSpeed = 16
			if PlayerState.jumpOn then
				hum.JumpPower = 50
			end
		end
	end)
	for _, conn in ipairs(Conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(Conns)
	pcall(function()
		screen:Destroy()
	end)
	if ENV.NovaHubUnload == unloadSafe then
		ENV.NovaHubUnload = nil
	end
end
ENV.NovaHubUnload = unloadSafe

Notify("Nova Hub", "Loaded! RightShift or round button to toggle.", 5)
