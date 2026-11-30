--[[
	Nova BSS Utility - standalone UI, no Atlas dependency.
	24 features in a fixed 4-column grid (no scrolling), per-account saved settings.
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local Stats = game:GetService("Stats")

local player = Players.LocalPlayer

local ACCENT = Color3.fromRGB(91, 140, 255)
local MINT = Color3.fromRGB(61, 220, 151)
local BG = Color3.fromRGB(15, 18, 24)
local CARD = Color3.fromRGB(23, 28, 38)
local CARD_ON = Color3.fromRGB(26, 41, 46)
local HOVER = Color3.fromRGB(31, 38, 51)
local STROKE = Color3.fromRGB(38, 46, 61)
local TEXT = Color3.fromRGB(233, 237, 246)
local MUTED = Color3.fromRGB(139, 149, 167)

local DEFAULTS = {
	walk = 16, jump = 50, fov = 70, zoom = 20, flyspeed = 50, scale = 100,
	fly = false, infjump = false, noclip = false, fullbright = false,
	hideplayers = false, hideparticles = false, hideaccess = false, freeze = false,
	antiafk = false, autoclick = false, autorejoin = false,
}

local settings = {}
for key, value in pairs(DEFAULTS) do settings[key] = value end

local PATH = "nova/accounts/" .. tostring(player.UserId) .. "/settings.json"

pcall(function()
	for _, folder in ipairs({ "nova", "nova/accounts", "nova/accounts/" .. tostring(player.UserId) }) do
		if isfolder and makefolder and not isfolder(folder) then makefolder(folder) end
	end
end)

pcall(function()
	if isfile and isfile(PATH) and readfile then
		local data = HttpService:JSONDecode(readfile(PATH))
		for key, value in pairs(data) do
			if settings[key] ~= nil and type(value) == type(settings[key]) then settings[key] = value end
		end
	end
end)

do
	local limits = {
		walk = { 16, 90 }, jump = { 50, 150 }, fov = { 40, 110 },
		zoom = { 8, 50 }, flyspeed = { 20, 120 }, scale = { 80, 120 },
	}
	for key, range in pairs(limits) do
		local value = tonumber(settings[key]) or DEFAULTS[key]
		settings[key] = math.clamp(value, range[1], range[2])
	end
end

local saveToken = 0
local function save()
	saveToken += 1
	local token = saveToken
	task.delay(1, function()
		if token ~= saveToken then return end
		pcall(function()
			if writefile then writefile(PATH, HttpService:JSONEncode(settings)) end
		end)
	end)
end

local function corner(instance, radius)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = instance
	return uiCorner
end

local function border(instance, color, transparency)
	local uiStroke = Instance.new("UIStroke")
	uiStroke.Color = color or STROKE
	uiStroke.Thickness = 1
	uiStroke.Transparency = transparency or 0
	uiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	uiStroke.Parent = instance
	return uiStroke
end

local function label(parent, text, size, color, font)
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextSize = size or 12
	textLabel.TextColor3 = color or TEXT
	textLabel.Font = font or Enum.Font.GothamMedium
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.Parent = parent
	return textLabel
end

local function getHumanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid"), character
end

local function applyMovement()
	local humanoid = getHumanoid()
	if not humanoid then return end
	pcall(function()
		humanoid.WalkSpeed = settings.walk
		humanoid.UseJumpPower = true
		humanoid.JumpPower = settings.jump
	end)
end

local function applyFov()
	local camera = workspace.CurrentCamera
	if camera then camera.FieldOfView = settings.fov end
end

local function applyZoom()
	pcall(function()
		player.CameraMaxZoomDistance = math.max(8, settings.zoom)
		player.CameraMinZoomDistance = math.min(4, settings.zoom)
	end)
end

local setFly
do
	local velocity, connection

	function setFly(enabled)
		if connection then connection:Disconnect(); connection = nil end
		if velocity then velocity:Destroy(); velocity = nil end
		if not enabled then return end

		local _, character = getHumanoid()
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then return end

		velocity = Instance.new("BodyVelocity")
		velocity.MaxForce = Vector3.new(100000, 100000, 100000)
		velocity.Velocity = Vector3.zero
		velocity.Parent = root

		connection = RunService.RenderStepped:Connect(function()
			if not velocity or not velocity.Parent then return end
			local camera = workspace.CurrentCamera
			if not camera then return end
			local move = Vector3.zero
			if UIS:IsKeyDown(Enum.KeyCode.W) then move += camera.CFrame.LookVector end
			if UIS:IsKeyDown(Enum.KeyCode.S) then move -= camera.CFrame.LookVector end
			if UIS:IsKeyDown(Enum.KeyCode.A) then move -= camera.CFrame.RightVector end
			if UIS:IsKeyDown(Enum.KeyCode.D) then move += camera.CFrame.RightVector end
			if UIS:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.yAxis end
			if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.yAxis end
			velocity.Velocity = move.Magnitude > 0 and move.Unit * settings.flyspeed or Vector3.zero
		end)
	end
end

local originalLighting
local function applyFullbright(enabled)
	if enabled then
		if not originalLighting then
			originalLighting = {
				Brightness = Lighting.Brightness,
				ClockTime = Lighting.ClockTime,
				Ambient = Lighting.Ambient,
				OutdoorAmbient = Lighting.OutdoorAmbient,
				FogEnd = Lighting.FogEnd,
				GlobalShadows = Lighting.GlobalShadows,
			}
		end
		Lighting.Brightness = 3
		Lighting.ClockTime = 14
		Lighting.Ambient = Color3.fromRGB(160, 160, 160)
		Lighting.OutdoorAmbient = Color3.fromRGB(170, 170, 170)
		Lighting.FogEnd = 100000
		Lighting.GlobalShadows = false
	elseif originalLighting then
		for key, value in pairs(originalLighting) do
			pcall(function() Lighting[key] = value end)
		end
	end
end

local function applyHidePlayers()
	local value = settings.hideplayers and 1 or 0
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other.Character then
			for _, part in ipairs(other.Character:GetDescendants()) do
				if part:IsA("BasePart") then pcall(function() part.LocalTransparencyModifier = value end) end
			end
		end
	end
end

local function applyHideAccessories()
	local _, character = getHumanoid()
	if not character then return end
	local value = settings.hideaccess and 1 or 0
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Accessory") then
			for _, part in ipairs(child:GetDescendants()) do
				if part:IsA("BasePart") then pcall(function() part.LocalTransparencyModifier = value end) end
			end
		end
	end
end

local hiddenEmitters = {}
local function applyParticles()
	if settings.hideparticles then
		for _, object in ipairs(workspace:GetDescendants()) do
			if object:IsA("ParticleEmitter") and object.Enabled then
				pcall(function() object.Enabled = false end)
				hiddenEmitters[object] = true
			end
		end
	else
		for object in pairs(hiddenEmitters) do
			if object and object.Parent then pcall(function() object.Enabled = true end) end
		end
		hiddenEmitters = {}
	end
end

local function serverHop()
	local ok, body = pcall(function()
		return game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100")
	end)
	if not ok or type(body) ~= "string" then return "server list failed" end

	local decoded
	pcall(function() decoded = HttpService:JSONDecode(body) end)
	local servers = decoded and decoded.data
	if type(servers) ~= "table" then return "server list failed" end

	local best
	for _, server in ipairs(servers) do
		local playing = tonumber(server.playing) or 0
		local maxPlayers = tonumber(server.maxPlayers) or 0
		if server.id and server.id ~= game.JobId and playing < maxPlayers then
			if not best or playing < (tonumber(best.playing) or 0) then best = server end
		end
	end

	if not best then return "no open servers" end
	local okTeleport = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, player) end)
	return okTeleport and "hopping" or "hop failed"
end

local function rejoin()
	local ok = pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
	return ok and "rejoining" or "rejoin failed"
end

local function resetCharacter()
	local humanoid = getHumanoid()
	if not humanoid then return "no character" end
	humanoid.Health = 0
	return "reset"
end

local function applyFreeze()
	local _, character = getHumanoid()
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = settings.freeze and true or false end
end

local function copyPosition()
	local _, character = getHumanoid()
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return "no character" end
	local ok = pcall(function() setclipboard(tostring(root.Position)) end)
	return ok and "position copied" or "clipboard unavailable"
end

local function copyJobId()
	local ok = pcall(function() setclipboard(tostring(game.JobId)) end)
	return ok and "job id copied" or "clipboard unavailable"
end

local function unlockFps()
	local ok = pcall(function() setfpscap(240) end)
	return ok and "fps cap 240" or "not supported"
end

-- ===== window =====

pcall(function()
	local containers = {}
	local okHidden, hidden = pcall(function() return gethui and gethui() or nil end)
	if okHidden and hidden then table.insert(containers, hidden) end
	local okCore, coreGui = pcall(function() return game:GetService("CoreGui") end)
	if okCore and coreGui then table.insert(containers, coreGui) end
	local playerGui = player:FindFirstChild("PlayerGui")
	if playerGui then table.insert(containers, playerGui) end
	for _, container in ipairs(containers) do
		local old = container:FindFirstChild("NovaUI")
		if old then old:Destroy() end
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "NovaUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999

local parented = pcall(function()
	gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not parented or not gui.Parent then
	pcall(function() gui.Parent = player:WaitForChild("PlayerGui", 5) end)
end
if not gui.Parent then return end

local WIDTH = 720
local HEIGHT = 346

local root = Instance.new("Frame")
root.Name = "NovaRoot"
root.BackgroundColor3 = BG
root.BorderSizePixel = 0
root.Size = UDim2.fromOffset(WIDTH, HEIGHT)
root.Parent = gui
root.ClipsDescendants = true
corner(root, 12)
border(root, Color3.fromRGB(48, 58, 76))

local scale = Instance.new("UIScale")
scale.Scale = settings.scale / 100
scale.Parent = root

local viewport = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
root.Position = UDim2.fromOffset(
	math.max(0, math.floor((viewport.X - WIDTH) / 2)),
	math.max(0, math.floor((viewport.Y - HEIGHT) / 2))
)

-- header
local header = Instance.new("Frame")
header.Name = "Header"
header.BackgroundColor3 = Color3.fromRGB(22, 27, 37)
header.BorderSizePixel = 0
header.Size = UDim2.new(1, 0, 0, 40)
header.Parent = root
corner(header, 12)

local headerCover = Instance.new("Frame")
headerCover.BackgroundColor3 = Color3.fromRGB(22, 27, 37)
headerCover.BorderSizePixel = 0
headerCover.Position = UDim2.new(0, 0, 0, 24)
headerCover.Size = UDim2.new(1, 0, 0, 16)
headerCover.Parent = root

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new(Color3.fromRGB(34, 45, 64), Color3.fromRGB(19, 23, 32))
gradient.Parent = header

local accentLine = Instance.new("Frame")
accentLine.BackgroundColor3 = ACCENT
accentLine.BorderSizePixel = 0
accentLine.Position = UDim2.new(0, 0, 0, 39)
accentLine.Size = UDim2.new(1, 0, 0, 1)
accentLine.Parent = root
local accentGradient = Instance.new("UIGradient")
accentGradient.Color = ColorSequence.new(ACCENT, MINT)
accentGradient.Parent = accentLine

local dot = Instance.new("Frame")
dot.BackgroundColor3 = ACCENT
dot.BorderSizePixel = 0
dot.Position = UDim2.fromOffset(16, 13)
dot.Size = UDim2.fromOffset(14, 14)
dot.Parent = root
corner(dot, 4)
local dotGradient = Instance.new("UIGradient")
dotGradient.Color = ColorSequence.new(ACCENT, MINT)
dotGradient.Parent = dot

local title = label(root, "NOVA", 15, TEXT, Enum.Font.GothamBold)
title.Position = UDim2.fromOffset(37, 7)
title.Size = UDim2.fromOffset(120, 16)

local subtitle = label(root, "BSS UTILITY", 9, MUTED, Enum.Font.GothamBold)
subtitle.Position = UDim2.fromOffset(38, 22)
subtitle.Size = UDim2.fromOffset(120, 10)

local closed = false
local RUN = {}
_G.__novaRun = RUN

local function alive()
	return _G.__novaRun == RUN and not closed
end

local function headerButton(text, xOffset, onClick)
	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.fromRGB(30, 37, 49)
	button.BorderSizePixel = 0
	button.Position = UDim2.new(1, xOffset, 0, 8)
	button.Size = UDim2.fromOffset(24, 24)
	button.Text = text
	button.TextColor3 = MUTED
	button.TextSize = 14
	button.Font = Enum.Font.GothamBold
	button.Parent = root
	corner(button, 6)
	button.MouseEnter:Connect(function() button.BackgroundColor3 = HOVER; button.TextColor3 = TEXT end)
	button.MouseLeave:Connect(function() button.BackgroundColor3 = Color3.fromRGB(30, 37, 49); button.TextColor3 = MUTED end)
	button.MouseButton1Click:Connect(onClick)
	return button
end

-- body
local body = Instance.new("Frame")
body.Name = "Body"
body.BackgroundTransparency = 1
body.Position = UDim2.fromOffset(0, 40)
body.Size = UDim2.new(1, 0, 0, 280)
body.Parent = root

local holder = Instance.new("Frame")
holder.BackgroundTransparency = 1
holder.Position = UDim2.fromOffset(12, 12)
holder.Size = UDim2.new(1, -24, 0, 256)
holder.Parent = body

local grid = Instance.new("UIGridLayout")
grid.Name = "Grid"
grid.CellSize = UDim2.fromOffset(168, 36)
grid.CellPadding = UDim2.fromOffset(8, 8)
grid.FillDirection = Enum.FillDirection.Horizontal
grid.FillDirectionMaxCells = 4
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = holder

local cellIndex = 0
local painters = {}

local function baseCell()
	cellIndex += 1
	local cell = Instance.new("TextButton")
	cell.LayoutOrder = cellIndex
	cell.AutoButtonColor = false
	cell.BackgroundColor3 = CARD
	cell.BorderSizePixel = 0
	cell.Text = ""
	cell.ZIndex = 1
	cell.Parent = holder
	corner(cell, 8)
	border(cell)
	return cell
end

local function addToggle(text, key, onChange)
	local cell = baseCell()

	local strip = Instance.new("Frame")
	strip.BackgroundColor3 = MINT
	strip.BorderSizePixel = 0
	strip.Position = UDim2.new(0, 9, 0.5, -11)
	strip.Size = UDim2.fromOffset(3, 22)
	strip.ZIndex = 2
	strip.Parent = cell
	corner(strip, 2)

	local name = label(cell, text, 12, TEXT)
	name.Position = UDim2.fromOffset(19, 0)
	name.Size = UDim2.new(1, -62, 1, 0)
	name.ZIndex = 2

	local value = label(cell, "OFF", 10, MUTED, Enum.Font.GothamBold)
	value.AnchorPoint = Vector2.new(1, 0.5)
	value.Position = UDim2.new(1, -10, 0.5, 0)
	value.Size = UDim2.fromOffset(44, 14)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.ZIndex = 2

	local function paint()
		local state = settings[key]
		value.Text = state and "ON" or "OFF"
		value.TextColor3 = state and MINT or MUTED
		strip.Visible = state and true or false
		cell.BackgroundColor3 = state and CARD_ON or CARD
	end

	cell.MouseButton1Click:Connect(function()
		settings[key] = not settings[key]
		paint()
		save()
		if onChange then pcall(onChange, settings[key]) end
	end)

	cell.MouseEnter:Connect(function()
		if cell.BackgroundColor3 == CARD then cell.BackgroundColor3 = HOVER end
	end)
	cell.MouseLeave:Connect(function()
		if cell.BackgroundColor3 == HOVER then cell.BackgroundColor3 = CARD end
	end)

	paint()
	table.insert(painters, paint)
end

local function addSlider(text, key, minValue, maxValue, suffix, onChange)
	local cell = baseCell()

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = ACCENT
	fill.BackgroundTransparency = 0.82
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 1
	fill.Parent = cell
	corner(fill, 8)

	local name = label(cell, text, 12, TEXT)
	name.Position = UDim2.fromOffset(10, 0)
	name.Size = UDim2.new(1, -56, 1, 0)
	name.ZIndex = 2

	local value = label(cell, "0", 10, ACCENT, Enum.Font.GothamBold)
	value.AnchorPoint = Vector2.new(1, 0.5)
	value.Position = UDim2.new(1, -10, 0.5, 0)
	value.Size = UDim2.fromOffset(48, 14)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.ZIndex = 2

	local function paint()
		local current = settings[key]
		value.Text = tostring(math.floor(current)) .. (suffix or "")
		fill.Size = UDim2.fromScale((current - minValue) / math.max(maxValue - minValue, 1), 1)
	end

	local function setFromX(x)
		local relative = math.clamp((x - cell.AbsolutePosition.X) / math.max(cell.AbsoluteSize.X, 1), 0, 1)
		local newValue = math.floor(minValue + (maxValue - minValue) * relative + 0.5)
		if newValue ~= settings[key] then
			settings[key] = newValue
			paint()
			save()
			if onChange then pcall(onChange, newValue) end
		end
	end

	local dragging = false
	cell.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	cell.MouseEnter:Connect(function() fill.BackgroundTransparency = 0.7 end)
	cell.MouseLeave:Connect(function() fill.BackgroundTransparency = 0.82 end)

	paint()
	table.insert(painters, paint)
end

local toast

local function addButton(text, hint, onClick)
	local cell = baseCell()

	local name = label(cell, text, 12, TEXT)
	name.Position = UDim2.fromOffset(10, 4)
	name.Size = UDim2.new(1, -34, 0, 16)
	name.ZIndex = 2

	local arrow = label(cell, ">", 14, MUTED, Enum.Font.GothamBold)
	arrow.AnchorPoint = Vector2.new(1, 0.5)
	arrow.Position = UDim2.new(1, -10, 0.5, 0)
	arrow.Size = UDim2.fromOffset(16, 16)
	arrow.TextXAlignment = Enum.TextXAlignment.Right
	arrow.ZIndex = 2

	if hint then
		local tip = label(cell, hint, 9, MUTED, Enum.Font.Gotham)
		tip.Position = UDim2.fromOffset(10, 21)
		tip.Size = UDim2.new(1, -20, 0, 10)
		tip.ZIndex = 2
	end

	cell.MouseEnter:Connect(function() cell.BackgroundColor3 = HOVER; arrow.TextColor3 = ACCENT end)
	cell.MouseLeave:Connect(function() cell.BackgroundColor3 = CARD; arrow.TextColor3 = MUTED end)
	cell.MouseButton1Click:Connect(function()
		local result = onClick()
		if type(result) == "string" then toast(result) end
	end)
end

-- footer
local footer = Instance.new("Frame")
footer.Name = "Footer"
footer.BackgroundColor3 = Color3.fromRGB(18, 22, 31)
footer.BorderSizePixel = 0
footer.Position = UDim2.fromOffset(0, 320)
footer.Size = UDim2.new(1, 0, 0, 26)
footer.Parent = root

local footerPad = Instance.new("UIPadding")
footerPad.PaddingLeft = UDim.new(0, 14)
footerPad.PaddingRight = UDim.new(0, 14)
footerPad.Parent = footer

local statsLabel = label(footer, "", 10, MUTED, Enum.Font.Code)
statsLabel.Size = UDim2.new(1, -90, 1, 0)

local versionLabel = label(footer, "NOVA 1.0", 9, MUTED, Enum.Font.GothamBold)
versionLabel.AnchorPoint = Vector2.new(1, 0.5)
versionLabel.Position = UDim2.new(1, 0, 0.5, 0)
versionLabel.Size = UDim2.fromOffset(80, 12)
versionLabel.TextXAlignment = Enum.TextXAlignment.Right

-- toast
local toastLabel = Instance.new("TextLabel")
toastLabel.AnchorPoint = Vector2.new(0.5, 1)
toastLabel.Position = UDim2.new(0.5, 0, 1, -16)
toastLabel.Size = UDim2.fromOffset(300, 30)
toastLabel.BackgroundColor3 = Color3.fromRGB(22, 27, 37)
toastLabel.BorderSizePixel = 0
toastLabel.TextColor3 = TEXT
toastLabel.TextSize = 12
toastLabel.Font = Enum.Font.GothamMedium
toastLabel.Text = ""
toastLabel.Visible = false
toastLabel.ZIndex = 5
toastLabel.Parent = gui
corner(toastLabel, 8)
border(toastLabel, Color3.fromRGB(48, 58, 76))

local toastToken = 0
toast = function(message)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = message
	toastLabel.Visible = true
	task.delay(2.5, function()
		if token == toastToken then toastLabel.Visible = false end
	end)
end

-- window controls
local function restoreAll()
	for key, value in pairs(DEFAULTS) do settings[key] = value end
	pcall(function() setFly(false) end)
	pcall(function() applyFullbright(false) end)
	pcall(function() applyParticles() end)
	for _, paint in ipairs(painters) do pcall(paint) end
	local _, character = getHumanoid()
	if character then
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				pcall(function() part.CanCollide = true end)
			end
		end
	end
	pcall(applyHidePlayers)
	pcall(applyHideAccessories)
	pcall(applyMovement)
	pcall(applyFov)
	pcall(applyZoom)
	pcall(applyFreeze)
	scale.Scale = settings.scale / 100
end

local function setMinimized(state)
	body.Visible = not state
	footer.Visible = not state
	root.Size = UDim2.fromOffset(WIDTH, state and 40 or HEIGHT)
end

headerButton("-", -64, function() setMinimized(body.Visible) end)
headerButton("x", -36, function()
	closed = true
	restoreAll()
	save()
	gui:Destroy()
end)

local dragging, dragStart, dragOrigin = false, nil, nil
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		dragOrigin = root.Position
	end
end)
UIS.InputChanged:Connect(function(input)
	if not dragging then return end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
	local delta = input.Position - dragStart
	local currentViewport = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or viewport
	local x = math.clamp(dragOrigin.X.Offset + delta.X, 0, math.max(0, currentViewport.X - root.AbsoluteSize.X))
	local y = math.clamp(dragOrigin.Y.Offset + delta.Y, 0, math.max(0, currentViewport.Y - root.AbsoluteSize.Y))
	root.Position = UDim2.fromOffset(x, y)
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)

-- grid contents (24 features)
addSlider("Walk Speed", "walk", 16, 90, "", applyMovement)
addSlider("Jump Power", "jump", 50, 150, "", function()
	local humanoid = getHumanoid()
	if humanoid then pcall(function() humanoid.UseJumpPower = true; humanoid.JumpPower = settings.jump end) end
end)
addToggle("Fly", "fly", setFly)
addSlider("Fly Speed", "flyspeed", 20, 120, "", nil)

addToggle("Infinite Jump", "infjump", nil)
addToggle("Noclip", "noclip", function(state)
	if not state then
		local _, character = getHumanoid()
		if character then
			for _, part in ipairs(character:GetDescendants()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then pcall(function() part.CanCollide = true end) end
			end
		end
	end
end)
addToggle("Fullbright", "fullbright", applyFullbright)
addToggle("Hide Players", "hideplayers", applyHidePlayers)

addToggle("Hide Particles", "hideparticles", applyParticles)
addToggle("Hide Accessories", "hideaccess", applyHideAccessories)
addSlider("Field of View", "fov", 40, 110, "", applyFov)
addSlider("Camera Zoom", "zoom", 8, 50, "", applyZoom)

addSlider("UI Scale", "scale", 80, 120, "%", function(value)
	scale.Scale = value / 100
end)
addToggle("Anti AFK", "antiafk", nil)
addToggle("Auto Clicker", "autoclick", nil)
addToggle("Auto Rejoin", "autorejoin", nil)

addButton("Server Hop", "lowest player server", serverHop)
addButton("Rejoin", "same server", rejoin)
addButton("Copy Job ID", "to clipboard", copyJobId)
addButton("Reset Character", nil, resetCharacter)

addToggle("Freeze", "freeze", applyFreeze)
addButton("Copy Position", "to clipboard", copyPosition)

addButton("Unlock FPS", "240 cap", unlockFps)
addButton("Panic", "turn everything off", function()
	restoreAll()
	save()
	return "all features off"
end)

-- runtime
RunService.Stepped:Connect(function()
	if not alive() or not settings.noclip then return end
	local _, character = getHumanoid()
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then part.CanCollide = false end
	end
end)

UIS.JumpRequest:Connect(function()
	if not alive() or not settings.infjump then return end
	local humanoid = getHumanoid()
	if humanoid then pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end) end
end)

player.Idled:Connect(function()
	if not alive() or not settings.antiafk then return end
	pcall(function()
		VirtualUser:CaptureController()
		local camera = workspace.CurrentCamera
		local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
		VirtualUser:ClickButton2(Vector2.new(size.X - 40, size.Y - 40))
	end)
end)

task.spawn(function()
	while alive() do
		task.wait(0.1)
		if settings.autoclick then
			pcall(function()
				local camera = workspace.CurrentCamera
				local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
				VirtualUser:ClickButton1(Vector2.new(size.X - 40, size.Y - 40))
			end)
		end
	end
end)

task.spawn(function()
	while alive() do
		task.wait(2)
		pcall(applyHidePlayers)
		pcall(applyHideAccessories)
	end
end)

task.spawn(function()
	while alive() do
		task.wait(20)
		if settings.hideparticles then pcall(applyParticles) end
	end
end)

task.spawn(function()
	local remaining = 600
	while alive() do
		task.wait(1)
		if settings.autorejoin then
			remaining -= 1
			if remaining <= 0 then
				remaining = 600
				pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
			end
		else
			remaining = 600
		end
	end
end)

player.CharacterAdded:Connect(function()
	task.wait(1.2)
	if not alive() then return end
	pcall(applyMovement)
	pcall(applyFov)
	pcall(applyZoom)
	pcall(applyHideAccessories)
	pcall(applyFreeze)
	if settings.fly then pcall(function() setFly(true) end) end
end)

task.spawn(function()
	task.wait(1)
	if not alive() then return end
	pcall(applyMovement)
	pcall(applyFov)
	pcall(applyZoom)
	pcall(applyFullbright, settings.fullbright)
end)

-- footer stats
do
	local frames, elapsed, fps = 0, 0, 0
	RunService.RenderStepped:Connect(function(delta)
		if not alive() then return end
		frames += 1
		elapsed += delta
		if elapsed >= 0.5 then
			fps = math.floor(frames / elapsed + 0.5)
			frames, elapsed = 0, 0
		end
	end)

	local started = os.clock()
	task.spawn(function()
		while alive() do
			task.wait(0.5)
			local ping = 0
			pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
			local seconds = math.floor(os.clock() - started)
			statsLabel.Text = string.format("FPS %d   PING %dms   %dP   %02d:%02d", fps, ping, #Players:GetPlayers(), seconds // 60, seconds % 60)
		end
	end)
end

toast("Nova loaded")
