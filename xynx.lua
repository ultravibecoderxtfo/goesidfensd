--[[
	xynx - built on the Apple Library (GhostDuckyy/UI-Libraries, Apple Library by
	GoHamzaOfficial). The pinned upstream source is fetched at load time and patched
	in memory: greyscale palette, smaller metrics, extra Slider element. This file
	adds the snake loading screen, launcher icon and the feature sections.
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local LIB_URL = "https://raw.githubusercontent.com/GhostDuckyy/UI-Libraries/558f55b7e9ba04a62b638fcbe17d0b8fc8343f54/Apple%20Library/source.lua"
local NONCE = tostring(os.time()) .. tostring(math.random(1000, 9999))

local GREY_BG = Color3.fromRGB(24, 24, 26)
local GREY_SOFT = Color3.fromRGB(60, 60, 65)
local GREY_TEXT = Color3.fromRGB(238, 238, 241)
local GREY_MUTED = Color3.fromRGB(150, 150, 156)

local function corner(instance, radius)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = instance
	return uiCorner
end

local function guiParent()
	local ok, hidden = pcall(function() return gethui and gethui() or nil end)
	if ok and hidden then return hidden end
	local okCore, coreGui = pcall(function() return game:GetService("CoreGui") end)
	if okCore and coreGui then return coreGui end
	return player:WaitForChild("PlayerGui")
end

local function notify(text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = "xynx", Text = tostring(text), Duration = 6 })
	end)
end

-- snake ring, drawn from segments so no external image asset is needed
local function buildSnake(parent, diameter)
	local snake = Instance.new("Frame")
	snake.Name = "Snake"
	snake.AnchorPoint = Vector2.new(0.5, 0.5)
	snake.Position = UDim2.fromScale(0.5, 0.5)
	snake.Size = UDim2.fromOffset(diameter, diameter)
	snake.BackgroundTransparency = 1
	snake.Parent = parent

	local count = 30
	for index = 1, count do
		local angle = math.rad((index - 1) / count * 360)
		local grow = 0.55 + 0.45 * (index / count)
		local segment = Instance.new("Frame")
		segment.Name = "Seg"
		segment.AnchorPoint = Vector2.new(0.5, 0.5)
		segment.Position = UDim2.new(0.5 + math.cos(angle) * 0.405, 0, 0.5 + math.sin(angle) * 0.405, 0)
		segment.Size = UDim2.fromOffset(diameter * 0.115 * grow, diameter * 0.072 * grow)
		segment.Rotation = math.deg(angle) + 90
		segment.BorderSizePixel = 0
		segment.BackgroundColor3 = index % 2 == 0 and Color3.fromRGB(58, 58, 62) or Color3.fromRGB(45, 45, 49)
		segment.Parent = snake
		corner(segment, math.max(1, math.floor(diameter * 0.02)))
	end

	local head = Instance.new("Frame")
	head.Name = "Head"
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Position = UDim2.new(0.5 + 0.405, 0, 0.5, 0)
	head.Size = UDim2.fromOffset(diameter * 0.19, diameter * 0.15)
	head.BorderSizePixel = 0
	head.BackgroundColor3 = Color3.fromRGB(74, 74, 80)
	head.ZIndex = 2
	head.Parent = snake
	corner(head, math.max(2, math.floor(diameter * 0.035)))

	for _, offset in ipairs({ -0.045, 0.045 }) do
		local eye = Instance.new("Frame")
		eye.AnchorPoint = Vector2.new(0.5, 0.5)
		eye.Position = UDim2.new(0.5 + offset * 2.2, 0, 0.34, 0)
		eye.Size = UDim2.fromOffset(math.max(2, diameter * 0.032), math.max(2, diameter * 0.032))
		eye.BorderSizePixel = 0
		eye.BackgroundColor3 = Color3.fromRGB(238, 238, 241)
		eye.ZIndex = 3
		eye.Parent = head
		corner(eye, 99)

		local pupil = Instance.new("Frame")
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.Position = UDim2.fromScale(0.5, 0.5)
		pupil.Size = UDim2.fromScale(0.45, 0.45)
		pupil.BorderSizePixel = 0
		pupil.BackgroundColor3 = Color3.fromRGB(20, 20, 22)
		pupil.ZIndex = 4
		pupil.Parent = eye
		corner(pupil, 99)
	end

	local tongueRoot = Instance.new("Frame")
	tongueRoot.Name = "Tongue"
	tongueRoot.AnchorPoint = Vector2.new(0, 0.5)
	tongueRoot.Position = UDim2.new(1, -math.max(1, math.floor(diameter * 0.01)), 0.62, 0)
	tongueRoot.Size = UDim2.fromOffset(math.max(3, diameter * 0.07), math.max(1, math.floor(diameter * 0.014)))
	tongueRoot.BorderSizePixel = 0
	tongueRoot.BackgroundColor3 = Color3.fromRGB(196, 92, 92)
	tongueRoot.ZIndex = 3
	tongueRoot.Parent = head
	tongueRoot.Rotation = 12

	return snake
end

-- ===== loading screen =====

for _, name in ipairs({ "xynxLoader", "xynxIcon" }) do
	pcall(function()
		local old = guiParent():FindFirstChild(name)
		if old then old:Destroy() end
	end)
end

local loaderGui = Instance.new("ScreenGui")
loaderGui.Name = "xynxLoader"
loaderGui.IgnoreGuiInset = true
loaderGui.ResetOnSpawn = false
loaderGui.DisplayOrder = 5000
loaderGui.Parent = guiParent()

local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = GREY_BG
backdrop.BorderSizePixel = 0
backdrop.Parent = loaderGui

local holder = Instance.new("Frame")
holder.Name = "Holder"
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.fromScale(0.5, 0.5)
holder.Size = UDim2.fromOffset(260, 250)
holder.BackgroundTransparency = 1
holder.Parent = backdrop

local snakeBox = Instance.new("Frame")
snakeBox.Name = "SnakeBox"
snakeBox.AnchorPoint = Vector2.new(0.5, 0)
snakeBox.Position = UDim2.new(0.5, 0, 0, 10)
snakeBox.Size = UDim2.fromOffset(130, 130)
snakeBox.BackgroundTransparency = 1
snakeBox.Parent = holder

local snake = buildSnake(snakeBox, 120)

local wordmark = Instance.new("TextLabel")
wordmark.Name = "Wordmark"
wordmark.AnchorPoint = Vector2.new(0.5, 0)
wordmark.Position = UDim2.new(0.5, 0, 0, 152)
wordmark.Size = UDim2.fromOffset(220, 24)
wordmark.BackgroundTransparency = 1
wordmark.Font = Enum.Font.GothamBold
wordmark.Text = "xynx"
wordmark.TextColor3 = GREY_TEXT
wordmark.TextSize = 20
wordmark.Parent = holder

local track = Instance.new("Frame")
track.Name = "Track"
track.AnchorPoint = Vector2.new(0.5, 0)
track.Position = UDim2.new(0.5, 0, 0, 194)
track.Size = UDim2.fromOffset(210, 5)
track.BackgroundColor3 = Color3.fromRGB(64, 64, 68)
track.BorderSizePixel = 0
track.ClipsDescendants = true
track.Parent = holder
corner(track, 99)

local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
fill.BorderSizePixel = 0
fill.Parent = track
corner(fill, 99)

local percent = Instance.new("TextLabel")
percent.Name = "Percent"
percent.AnchorPoint = Vector2.new(0.5, 0)
percent.Position = UDim2.new(0.5, 0, 0, 206)
percent.Size = UDim2.fromOffset(210, 16)
percent.BackgroundTransparency = 1
percent.Font = Enum.Font.Gotham
percent.Text = "loading 0%"
percent.TextColor3 = GREY_MUTED
percent.TextSize = 11
percent.Parent = holder

local spinConnection = RunService.RenderStepped:Connect(function(delta)
	if not snake.Parent then return end
	snake.Rotation = (snake.Rotation + delta * 210) % 360
end)

local progress = 0
local function setProgress(value)
	progress = math.clamp(value, 0, 100)
	fill.Size = UDim2.fromScale(progress / 100, 1)
	percent.Text = string.format("loading %d%%", math.floor(progress))
end
setProgress(2)

local crawled = task.spawn(function()
	while progress < 88 and loaderGui.Parent do
		setProgress(progress + math.random(30, 90) / 10)
		task.wait(0.06)
	end
end)

local function finishLoad()
	pcall(function() task.cancel(crawled) end)
	setProgress(100)
	task.wait(0.25)
	if spinConnection then spinConnection:Disconnect() end
	local fade = TweenService:Create(backdrop, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
	local fadeHolder = TweenService:Create(holder, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
	fade:Play()
	for _, child in ipairs(holder:GetDescendants()) do
		if child:IsA("TextLabel") or child:IsA("Frame") then pcall(function() child.BackgroundTransparency = 1; child.TextTransparency = 1 end) end
	end
	fadeHolder:Play()
	task.wait(0.45)
	loaderGui:Destroy()
end

-- ===== features =====

local settings = {
	walk = 16, jump = 50, flyspeed = 50, fov = 70, zoom = 20,
	fly = false, infjump = false, noclip = false, freeze = false,
	fullbright = false, hideplayers = false, hideparticles = false, hideaccess = false,
	antiafk = false, autoclick = false, autorejoin = false,
}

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

local function applyFreeze()
	local _, character = getHumanoid()
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = settings.freeze and true or false end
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

local function copyJobId()
	local ok = pcall(function() setclipboard(tostring(game.JobId)) end)
	return ok and "job id copied" or "clipboard unavailable"
end

local function copyPosition()
	local _, character = getHumanoid()
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return "no character" end
	local ok = pcall(function() setclipboard(tostring(root.Position)) end)
	return ok and "position copied" or "clipboard unavailable"
end

local function resetCharacter()
	local humanoid = getHumanoid()
	if not humanoid then return "no character" end
	humanoid.Health = 0
	return "reset"
end

local function unlockFps()
	local ok = pcall(function() setfpscap(240) end)
	return ok and "fps cap 240" or "not supported"
end

local function restoreAll()
	local defaults = {
		walk = 16, jump = 50, flyspeed = 50, fov = 70, zoom = 20,
		fly = false, infjump = false, noclip = false, freeze = false,
		fullbright = false, hideplayers = false, hideparticles = false, hideaccess = false,
		antiafk = false, autoclick = false, autorejoin = false,
	}
	for key, value in pairs(defaults) do settings[key] = value end
	pcall(function() setFly(false) end)
	pcall(function() applyFullbright(false) end)
	pcall(function() applyParticles() end)
	pcall(function() applyHidePlayers() end)
	pcall(function() applyHideAccessories() end)
	pcall(applyMovement)
	pcall(applyFov)
	pcall(applyZoom)
	pcall(applyFreeze)
	local _, character = getHumanoid()
	if character then
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				pcall(function() part.CanCollide = true end)
			end
		end
	end
end

-- ===== library source patches (grey theme, smaller metrics, sliders) =====

local function replacePlain(text, needle, replacement)
	local parts, index = {}, 1
	while true do
		local start = string.find(text, needle, index, true)
		if not start then break end
		table.insert(parts, string.sub(text, index, start - 1))
		table.insert(parts, replacement)
		index = start + #needle
	end
	table.insert(parts, string.sub(text, index))
	return table.concat(parts)
end

local THEME_PATCHES = {
	{ "Color3.fromRGB(255, 255, 255)", "Color3.fromRGB(228, 228, 231)" },
	{ "Color3.fromRGB(0, 0, 0)", "Color3.fromRGB(38, 38, 41)" },
	{ "Color3.fromRGB(95, 95, 95)", "Color3.fromRGB(78, 78, 82)" },
	{ "Color3.fromRGB(21, 103, 251)", "Color3.fromRGB(104, 104, 109)" },
	{ "Color3.fromRGB(216, 216, 216)", "Color3.fromRGB(198, 198, 202)" },
	{ "Color3.fromRGB(240, 240, 240)", "Color3.fromRGB(214, 214, 218)" },
	{ "Color3.fromRGB(254, 94, 86)", "Color3.fromRGB(126, 126, 132)" },
	{ "Color3.fromRGB(255, 189, 46)", "Color3.fromRGB(96, 96, 102)" },
	{ "Color3.fromRGB(39, 200, 63)", "Color3.fromRGB(158, 158, 164)" },
	{ "main.Size = UDim2.new(0, 721, 0, 584)", "main.Size = UDim2.new(0, 620, 0, 500)" },
	{ "workarea.Position = UDim2.new(0.36403501, 0, 0, 0)", "workarea.Position = UDim2.new(0, 196, 0, 0)" },
	{ "workarea.Size = UDim2.new(0, 458, 0, 584)", "workarea.Size = UDim2.new(0, 424, 0, 500)" },
	{ "sidebar.Position = UDim2.new(0.0249653254, 0, 0.181506842, 0)", "sidebar.Position = UDim2.new(0, 16, 0, 92)" },
	{ "sidebar.Size = UDim2.new(0, 233, 0, 463)", "sidebar.Size = UDim2.new(0, 168, 0, 384)" },
	{ "search.Position = UDim2.new(0.0256588068, 0, 0.0958904102, 0)", "search.Position = UDim2.new(0, 16, 0, 46)" },
	{ "search.Size = UDim2.new(0, 225, 0, 34)", "search.Size = UDim2.new(0, 168, 0, 28)" },
	{ "searchtextbox.Size = UDim2.new(0, 176, 0, 34)", "searchtextbox.Size = UDim2.new(0, 128, 0, 28)" },
	{ "searchtextbox.TextSize = 22", "searchtextbox.TextSize = 14" },
	{ "title.Position = UDim2.new(0.389000326, 0, 0.0351027399, 0)", "title.Position = UDim2.new(0, 214, 0, 12)" },
	{ "title.Size = UDim2.new(0, 400, 0, 15)", "title.Size = UDim2.new(0, 340, 0, 22)" },
	{ "title.TextSize = 28", "title.TextSize = 20" },
	{ "buttons.Size = UDim2.new(0, 105, 0, 57)", "buttons.Size = UDim2.new(0, 84, 0, 40)" },
	{ "close.Size = UDim2.new(0, 16, 0, 16)", "close.Size = UDim2.new(0, 12, 0, 12)" },
	{ "minimize.Size = UDim2.new(0, 16, 0, 16)", "minimize.Size = UDim2.new(0, 12, 0, 12)" },
	{ "resize.Size = UDim2.new(0, 16, 0, 16)", "resize.Size = UDim2.new(0, 12, 0, 12)" },
	{ "workareamain.Position = UDim2.new(0.0393013097, 0, 0.0958904102, 0)", "workareamain.Position = UDim2.new(0, 14, 0, 44)" },
	{ "workareamain.Size = UDim2.new(0, 422, 0, 512)", "workareamain.Size = UDim2.new(0, 396, 0, 430)" },
	{ "workareamain.ScrollBarThickness = 2", "workareamain.ScrollBarThickness = 2\n        workareamain.AutomaticCanvasSize = Enum.AutomaticSize.Y" },
	{ "sidebardivider.Size = UDim2.new(0, 226, 0, 26)", "sidebardivider.Size = UDim2.new(0, 168, 0, 20)" },
	{ "sidebardivider.TextSize = 21", "sidebardivider.TextSize = 15" },
	{ "sidebar2.Size = UDim2.new(0, 226, 0, 37)", "sidebar2.Size = UDim2.new(0, 168, 0, 28)" },
	{ "sidebar2.TextSize = 21", "sidebar2.TextSize = 15" },
	{ "section.Size = UDim2.new(0, 418, 0, 50)", "section.Size = UDim2.new(0, 396, 0, 30)" },
	{ "section.TextSize = 25", "section.TextSize = 17" },
	{ "button.Size = UDim2.new(0, 418, 0, 37)", "button.Size = UDim2.new(0, 396, 0, 28)" },
	{ "button.TextSize = 21", "button.TextSize = 15" },
	{ "label.Size = UDim2.new(0, 418, 0, 37)", "label.Size = UDim2.new(0, 396, 0, 26)" },
	{ "label.TextSize = 21", "label.TextSize = 14" },
	{ "toggleswitch.Size = UDim2.new(0, 418, 0, 37)", "toggleswitch.Size = UDim2.new(0, 396, 0, 28)" },
	{ "toggleswitch.TextSize = 21", "toggleswitch.TextSize = 15" },
	{ "Frame.Size = UDim2.new(0, 70, 0, 36)", "Frame.Size = UDim2.new(0, 52, 0, 24)" },
	{ "TextButton.Size = UDim2.new(0, 34, 0, 34)", "TextButton.Size = UDim2.new(0, 22, 0, 22)" },
	{ "textfield.Size = UDim2.new(0, 418, 0, 37)", "textfield.Size = UDim2.new(0, 396, 0, 28)" },
	{ "textfield.TextSize = 21", "textfield.TextSize = 15" },
	{ "Frame_2.Size = UDim2.new(0, 233, 0, 34)", "Frame_2.Size = UDim2.new(0, 170, 0, 24)" },
	{ "TextBox.Size = UDim2.new(0, 203, 0, 34)", "TextBox.Size = UDim2.new(0, 164, 0, 24)" },
	{ "TextBox.TextSize = 21", "TextBox.TextSize = 14" },
	{ "notifdarkness.Size = UDim2.new(0, 721, 0, 584)", "notifdarkness.Size = UDim2.new(0, 620, 0, 500)" },
	{ "notif2darkness.Size = UDim2.new(0, 721, 0, 584)", "notif2darkness.Size = UDim2.new(0, 620, 0, 500)" },
	{ "UDim.new(0, 18)", "UDim.new(0, 14)" },
	{ "UDim.new(0, 9)", "UDim.new(0, 6)" },
	{ "UDim2.new(0, 35, 0, 1)", "UDim2.new(0, 29, 0, 1)" },
	{ "Frame.Position = UDim2.new(0.832535863, 0, 0.0270270277, 0)", "Frame.Position = UDim2.new(0.86, 0, 0.08, 0)" },
}

local SLIDER_ELEMENT = [==[
        function sec:Slider(name, minimum, maximum, default, callback)
            minimum = tonumber(minimum) or 0
            maximum = tonumber(maximum) or 100
            if maximum <= minimum then maximum = minimum + 1 end
            local value = math.clamp(tonumber(default) or minimum, minimum, maximum)

            local row = Instance.new("Frame")
            row.Name = "slider"
            row.Parent = workareamain
            row.BackgroundColor3 = Color3.fromRGB(228, 228, 231)
            row.BackgroundTransparency = 1
            row.BorderSizePixel = 2
            row.Size = UDim2.new(0, 396, 0, 34)

            local sliderlabel = Instance.new("TextLabel")
            sliderlabel.Parent = row
            sliderlabel.BackgroundTransparency = 1
            sliderlabel.Position = UDim2.new(0, 0, 0, -3)
            sliderlabel.Size = UDim2.new(0, 266, 0, 18)
            sliderlabel.Font = Enum.Font.Gotham
            sliderlabel.TextColor3 = Color3.fromRGB(78, 78, 82)
            sliderlabel.TextSize = 15
            sliderlabel.TextXAlignment = Enum.TextXAlignment.Left
            sliderlabel.Text = name

            local valuelabel = Instance.new("TextLabel")
            valuelabel.Parent = row
            valuelabel.AnchorPoint = Vector2.new(1, 0)
            valuelabel.BackgroundTransparency = 1
            valuelabel.Position = UDim2.new(1, 0, 0, -3)
            valuelabel.Size = UDim2.new(0, 96, 0, 18)
            valuelabel.Font = Enum.Font.GothamMedium
            valuelabel.TextColor3 = Color3.fromRGB(38, 38, 41)
            valuelabel.TextSize = 14
            valuelabel.TextXAlignment = Enum.TextXAlignment.Right
            valuelabel.Text = tostring(math.floor(value))

            local track = Instance.new("Frame")
            track.Parent = row
            track.BackgroundColor3 = Color3.fromRGB(198, 198, 202)
            track.BorderSizePixel = 0
            track.Position = UDim2.new(0, 0, 0, 25)
            track.Size = UDim2.new(1, 0, 0, 4)
            local trackcorner = Instance.new("UICorner")
            trackcorner.CornerRadius = UDim.new(1, 0)
            trackcorner.Parent = track

            local fill = Instance.new("Frame")
            fill.Parent = track
            fill.BackgroundColor3 = Color3.fromRGB(104, 104, 109)
            fill.BorderSizePixel = 0
            fill.Size = UDim2.new((value - minimum) / (maximum - minimum), 0, 1, 0)
            local fillcorner = Instance.new("UICorner")
            fillcorner.CornerRadius = UDim.new(1, 0)
            fillcorner.Parent = fill

            local knob = Instance.new("Frame")
            knob.Parent = track
            knob.AnchorPoint = Vector2.new(0.5, 0.5)
            knob.BackgroundColor3 = Color3.fromRGB(74, 74, 78)
            knob.BorderSizePixel = 0
            knob.Position = UDim2.new((value - minimum) / (maximum - minimum), 0, 0.5, 0)
            knob.Size = UDim2.new(0, 10, 0, 10)
            local knobcorner = Instance.new("UICorner")
            knobcorner.CornerRadius = UDim.new(1, 0)
            knobcorner.Parent = knob

            local dragging = false
            local function apply(x)
                local relative = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
                value = math.clamp(math.floor(minimum + (maximum - minimum) * relative + 0.5), minimum, maximum)
                local alpha = (value - minimum) / (maximum - minimum)
                valuelabel.Text = tostring(math.floor(value))
                fill.Size = UDim2.new(alpha, 0, 1, 0)
                knob.Position = UDim2.new(alpha, 0, 0.5, 0)
                if callback then callback(value) end
            end

            track.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    dragging = true
                    apply(input.Position.X)
                end
            end)
            game:GetService("UserInputService").InputChanged:Connect(function(input)
                if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                    apply(input.Position.X)
                end
            end)
            game:GetService("UserInputService").InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    dragging = false
                end
            end)
        end
]==]

local function patchLibrary(text)
	for _, patch in ipairs(THEME_PATCHES) do
		if not string.find(text, patch[1], 1, true) then
			return nil, "unexpected library source: " .. patch[1]
		end
		text = replacePlain(text, patch[1], patch[2])
	end
	local anchor = "        function sec:TextField(name, placeholder, callback)"
	if not string.find(text, anchor, 1, true) then
		return nil, "slider anchor missing"
	end
	text = replacePlain(text, anchor, SLIDER_ELEMENT .. "\n\n" .. anchor)
	return text
end

-- ===== library =====

local source
for _ = 1, 40 do
	if source then break end
	pcall(function()
		local data = game:HttpGet(LIB_URL .. "?v=" .. NONCE)
		if type(data) == "string" and #data > 1000 then source = data end
	end)
	if not source then task.wait(0.05) end
end

if not source then
	setProgress(100)
	wordmark.Text = "xynx - load failed"
	wordmark.TextColor3 = Color3.fromRGB(200, 90, 90)
	notify("xynx library download failed")
	return
end

local patched, patchError = patchLibrary(source)
if not patched then
	setProgress(100)
	wordmark.Text = "xynx - patch failed"
	wordmark.TextColor3 = Color3.fromRGB(200, 90, 90)
	notify("xynx patch failed: " .. tostring(patchError))
	return
end
source = patched

setProgress(92)

local chunk, compileError = loadstring(source)
if not chunk then
	setProgress(100)
	wordmark.Text = "xynx - compile error"
	notify("xynx compile error: " .. tostring(compileError))
	return
end

local okLibrary, library = pcall(chunk)
if not okLibrary or type(library) ~= "table" or type(library.init) ~= "function" then
	setProgress(100)
	wordmark.Text = "xynx - library error"
	notify("xynx library error: " .. tostring(library))
	return
end

local okWindow, window = pcall(function() return library:init("xynx", false, nil, true) end)
if not okWindow or type(window) ~= "table" then
	setProgress(100)
	wordmark.Text = "xynx - window error"
	notify("xynx window error: " .. tostring(window))
	return
end

setProgress(97)

-- ===== sections =====

local movement = window:Section("Movement")
movement:Slider("Walk Speed", 16, 90, settings.walk, function(value)
	settings.walk = value
	applyMovement()
end)
movement:Slider("Jump Power", 50, 150, settings.jump, function(value)
	settings.jump = value
	applyMovement()
end)
movement:Slider("Fly Speed", 20, 120, settings.flyspeed, function(value) settings.flyspeed = value end)
movement:Switch("Fly", false, function(state)
	settings.fly = state
	setFly(state)
end)
movement:Switch("Infinite Jump", false, function(state) settings.infjump = state end)
movement:Switch("Noclip", false, function(state)
	settings.noclip = state
	if not state then
		local _, character = getHumanoid()
		if character then
			for _, part in ipairs(character:GetDescendants()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then pcall(function() part.CanCollide = true end) end
			end
		end
	end
end)
movement:Switch("Freeze", false, function(state)
	settings.freeze = state
	applyFreeze()
end)
movement:Divider("Camera")
movement:Slider("Field of View", 40, 110, settings.fov, function(value)
	settings.fov = value
	applyFov()
end)
movement:Slider("Camera Zoom", 8, 50, settings.zoom, function(value)
	settings.zoom = value
	applyZoom()
end)

local visuals = window:Section("Visuals")
visuals:Switch("Fullbright", false, function(state)
	settings.fullbright = state
	applyFullbright(state)
end)
visuals:Switch("Hide Players", false, function(state)
	settings.hideplayers = state
	applyHidePlayers()
end)
visuals:Switch("Hide Particles", false, function(state)
	settings.hideparticles = state
	applyParticles()
end)
visuals:Switch("Hide Accessories", false, function(state)
	settings.hideaccess = state
	applyHideAccessories()
end)

local automation = window:Section("Automation")
automation:Switch("Auto Clicker", false, function(state) settings.autoclick = state end)
automation:Switch("Anti AFK", false, function(state) settings.antiafk = state end)
automation:Switch("Auto Rejoin (10m)", false, function(state) settings.autorejoin = state end)
automation:Divider("Sessions")
automation:Button("Server Hop", function() notify(serverHop()) end)
automation:Button("Rejoin", function() notify(rejoin()) end)

local utility = window:Section("Utility")
utility:Button("Copy Job ID", function() notify(copyJobId()) end)
utility:Button("Copy Position", function() notify(copyPosition()) end)
utility:Button("Reset Character", function() notify(resetCharacter()) end)
utility:Button("Unlock FPS", function() notify(unlockFps()) end)
utility:Divider("Danger zone")
utility:Button("Panic - turn everything off", function()
	restoreAll()
	notify("all features off")
end)

movement:Select()

-- ===== runtime =====

RunService.Stepped:Connect(function()
	if not settings.noclip then return end
	local _, character = getHumanoid()
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then part.CanCollide = false end
	end
end)

UIS.JumpRequest:Connect(function()
	if not settings.infjump then return end
	local humanoid = getHumanoid()
	if humanoid then pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end) end
end)

player.Idled:Connect(function()
	if not settings.antiafk then return end
	pcall(function()
		VirtualUser:CaptureController()
		local camera = workspace.CurrentCamera
		local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
		VirtualUser:ClickButton2(Vector2.new(size.X - 40, size.Y - 40))
	end)
end)

task.spawn(function()
	while true do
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
	while true do
		task.wait(2)
		pcall(applyHidePlayers)
		pcall(applyHideAccessories)
	end
end)

task.spawn(function()
	while true do
		task.wait(20)
		if settings.hideparticles then pcall(applyParticles) end
	end
end)

task.spawn(function()
	local remaining = 600
	while true do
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
	pcall(applyMovement)
	pcall(applyFov)
	pcall(applyZoom)
	pcall(applyHideAccessories)
	pcall(applyFreeze)
end)

-- ===== snake launcher =====

pcall(function()
	local existing = guiParent():FindFirstChild("xynxIcon")
	if existing then existing:Destroy() end
end)

local iconGui = Instance.new("ScreenGui")
iconGui.Name = "xynxIcon"
iconGui.IgnoreGuiInset = true
iconGui.ResetOnSpawn = false
iconGui.DisplayOrder = 4000
iconGui.Parent = guiParent()

local button = Instance.new("TextButton")
button.Name = "SnakeButton"
button.AnchorPoint = Vector2.new(0.5, 0.5)
button.Position = UDim2.new(0.5, 0, 0.5, 240)
button.Size = UDim2.fromOffset(56, 56)
button.BackgroundColor3 = Color3.fromRGB(38, 38, 41)
button.BorderSizePixel = 0
button.AutoButtonColor = false
button.Text = ""
button.ClipsDescendants = false
button.Parent = iconGui
corner(button, 99)

local ring = Instance.new("UIStroke")
ring.Color = Color3.fromRGB(96, 96, 102)
ring.Thickness = 1
ring.Parent = button

buildSnake(button, 38)

local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Position = UDim2.new(0.5, 0, 1, 4)
hint.Size = UDim2.fromOffset(90, 12)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.Gotham
hint.Text = "xynx"
hint.TextColor3 = GREY_MUTED
hint.TextSize = 10
hint.Visible = false
hint.Parent = button

button.MouseEnter:Connect(function()
	hint.Visible = true
	ring.Color = Color3.fromRGB(180, 180, 186)
end)
button.MouseLeave:Connect(function()
	hint.Visible = false
	ring.Color = Color3.fromRGB(96, 96, 102)
end)

local dragging = false
local dragStart, origin, moved = nil, nil, 0

button.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		moved = 0
		dragStart = input.Position
		origin = button.Position
	end
end)

UIS.InputChanged:Connect(function(input)
	if not dragging then return end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
	local delta = input.Position - dragStart
	moved = moved + math.abs(delta.X) + math.abs(delta.Y)
	button.Position = UDim2.new(origin.X.Scale, origin.X.Offset + delta.X, origin.Y.Scale, origin.Y.Offset + delta.Y)
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
	if dragging and moved < 6 then
		pcall(function() window:ToggleVisible() end)
	end
	dragging = false
end)

pcall(function() applyMovement() end)
pcall(function() applyFov() end)
pcall(function() applyZoom() end)

finishLoad()
notify("xynx loaded")
