--[[
	xynx - Apple Library (GhostDuckyy/UI-Libraries, Apple Library by GoHamzaOfficial).
	The upstream source is fetched at load time and patched in memory: grey palette,
	smaller metrics, top-bar-only dragging, and red/yellow/green window buttons.
	This file is the front end for the Bee Swarm engine: every Atlas tab, section and
	control is rebuilt in xynx, and the engine's own Drawing window is removed.
	Execute it after the Bee Swarm script.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local player = Players.LocalPlayer
local E
local H

if _G.XYNX_F1 then pcall(function() _G.XYNX_F1:Disconnect() end) end
if _G.XYNX_KEY then pcall(function() _G.XYNX_KEY:Disconnect() end) end
_G.XYNX_F1 = nil
_G.XYNX_KEY = nil
local LIB_URL = "https://raw.githubusercontent.com/GhostDuckyy/UI-Libraries/558f55b7e9ba04a62b638fcbe17d0b8fc8343f54/Apple%20Library/source.lua"
local SNAKE_URL = "https://raw.githubusercontent.com/ultravibecoderxtfo/goesidfensd/main/snake.b64"
local NONCE = tostring(os.time()) .. tostring(math.random(1000, 9999))
local CONTROLS_URL = "https://raw.githubusercontent.com/ultravibecoderxtfo/goesidfensd/main/xynx_controls.lua"
local ATLAS_URL = "https://raw.githubusercontent.com/ultravibecoderxtfo/goesidfensd/main/xynx_atlas.lua"

local function fetchPart(url, minimum)
	for _ = 1, 40 do
		local ok, data = pcall(function() return game:HttpGet(url .. "?v=" .. NONCE) end)
		if ok and type(data) == "string" and #data >= minimum then return data end
		task.wait(0.05)
	end
	return nil
end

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

-- the snake drawing, loaded from a 96px PNG served next to this script
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local function decodeBase64(data)
	local out, buffer, bits = {}, 0, 0
	for index = 1, #data do
		local value = string.find(B64, string.sub(data, index, index), 1, true)
		if value then
			buffer = buffer * 64 + (value - 1)
			bits = bits + 6
			if bits >= 8 then
				bits = bits - 8
				local byte = math.floor(buffer / 2 ^ bits) % 256
				buffer = buffer % 2 ^ bits
				table.insert(out, string.char(byte))
			end
		end
	end
	return table.concat(out)
end

local function loadSnakeImage()
	if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
		return nil
	end
	local ok, result = pcall(function()
		local file = "xynx_snake.png"
		if type(isfile) ~= "function" or not isfile(file) then
			local data = game:HttpGet(SNAKE_URL .. "?v=" .. NONCE)
			if type(data) ~= "string" or #data < 1000 then
				return nil
			end
			writefile(file, decodeBase64(data))
		end
		return getcustomasset(file)
	end)
	if ok and type(result) == "string" and #result > 0 then
		return result
	end
	return nil
end

local SNAKE_IMAGE = loadSnakeImage()

local function snakeVisual(parent, size)
	if SNAKE_IMAGE then
		local image = Instance.new("ImageLabel")
		image.Name = "Snake"
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromOffset(size, size)
		image.BackgroundTransparency = 1
		image.Image = SNAKE_IMAGE
		image.ScaleType = Enum.ScaleType.Fit
		image.Parent = parent
		return image
	end

	local ring = Instance.new("Frame")
	ring.Name = "Snake"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(size * 0.8, size * 0.8)
	ring.BackgroundTransparency = 1
	ring.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(50, 50, 54)
	stroke.Thickness = 2
	stroke.Parent = ring
	corner(ring, 99)

	local head = Instance.new("Frame")
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Position = UDim2.fromScale(0.92, 0.5)
	head.Size = UDim2.fromOffset(size * 0.16, size * 0.1)
	head.BackgroundColor3 = Color3.fromRGB(50, 50, 54)
	head.BorderSizePixel = 0
	head.Parent = ring
	corner(head, 4)

	return ring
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

local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromOffset(190, 150)
card.BackgroundColor3 = Color3.fromRGB(246, 246, 248)
card.BorderSizePixel = 0
card.Parent = loaderGui
corner(card, 12)

local snake = snakeVisual(card, 84)
if snake:IsA("ImageLabel") then
	snake.Position = UDim2.new(0.5, 0, 0, 20)
	snake.AnchorPoint = Vector2.new(0.5, 0)
else
	snake.Position = UDim2.new(0.5, 0, 0, 24)
	snake.AnchorPoint = Vector2.new(0.5, 0)
end

local track = Instance.new("Frame")
track.Name = "Track"
track.AnchorPoint = Vector2.new(0.5, 0)
track.Position = UDim2.new(0.5, 0, 0, 114)
track.Size = UDim2.fromOffset(120, 4)
track.BackgroundColor3 = Color3.fromRGB(214, 214, 218)
track.BorderSizePixel = 0
track.ClipsDescendants = true
track.Parent = card
corner(track, 99)

local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = Color3.fromRGB(52, 52, 56)
fill.BorderSizePixel = 0
fill.Parent = track
corner(fill, 99)

local percent = Instance.new("TextLabel")
percent.AnchorPoint = Vector2.new(0.5, 0)
percent.Position = UDim2.new(0.5, 0, 0, 126)
percent.Size = UDim2.fromOffset(120, 14)
percent.BackgroundTransparency = 1
percent.Font = Enum.Font.Gotham
percent.Text = "0%"
percent.TextColor3 = Color3.fromRGB(96, 96, 100)
percent.TextSize = 10
percent.Parent = card

local spinConnection = RunService.RenderStepped:Connect(function(delta)
	if not snake.Parent then return end
	snake.Rotation = (snake.Rotation + delta * 200) % 360
end)

local progress = 0
local function setProgress(value)
	progress = math.clamp(value, 0, 100)
	fill.Size = UDim2.fromScale(progress / 100, 1)
	percent.Text = string.format("%d%%", math.floor(progress))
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
	task.wait(0.2)
	if spinConnection then spinConnection:Disconnect() end
	local fadeCard = TweenService:Create(card, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
	fadeCard:Play()
	for _, child in ipairs(card:GetDescendants()) do
		pcall(function() child.BackgroundTransparency = 1 end)
		pcall(function() child.TextTransparency = 1 end)
		pcall(function() child.ImageTransparency = 1 end)
	end
	task.wait(0.34)
	loaderGui:Destroy()
end

local function fail(message)
	setProgress(100)
	notify("xynx: " .. message)
	finishLoad()
end

-- ===== library source patches =====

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
	{ "TextButton.BackgroundColor3 = Color3.fromRGB(255, 255, 255)", "TextButton.BackgroundColor3 = Color3.fromRGB(230, 230, 234)" },
	{ "Color3.fromRGB(255, 255, 255)", "Color3.fromRGB(198, 198, 203)" },
	{ "Color3.fromRGB(0, 0, 0)", "Color3.fromRGB(38, 38, 41)" },
	{ "Color3.fromRGB(95, 95, 95)", "Color3.fromRGB(78, 78, 82)" },
	{ "Color3.fromRGB(21, 103, 251)", "Color3.fromRGB(104, 104, 109)" },
	{ "Color3.fromRGB(216, 216, 216)", "Color3.fromRGB(176, 176, 181)" },
	{ "Color3.fromRGB(240, 240, 240)", "Color3.fromRGB(186, 186, 191)" },
	{ "main.Size = UDim2.new(0, 721, 0, 584)", "main.Size = UDim2.new(0, 620, 0, 500)" },
	{ "workarea.Position = UDim2.new(0.36403501, 0, 0, 0)", "workarea.Position = UDim2.new(0, 196, 0, 0)" },
	{ "workarea.Size = UDim2.new(0, 458, 0, 584)", "workarea.Size = UDim2.new(0, 424, 0, 500)" },
	{ "sidebar.Position = UDim2.new(0.0249653254, 0, 0.181506842, 0)", "sidebar.Position = UDim2.new(0, 16, 0, 92)" },
	{ "sidebar.Size = UDim2.new(0, 233, 0, 463)", "sidebar.Size = UDim2.new(0, 168, 0, 384)" },
	{ "search.Position = UDim2.new(0.0256588068, 0, 0.0958904102, 0)", "search.Position = UDim2.new(0, 16, 0, 46)" },
	{ "search.Size = UDim2.new(0, 225, 0, 34)", "search.Size = UDim2.new(0, 168, 0, 28)" },
	{ "searchtextbox.Size = UDim2.new(0, 176, 0, 34)", "searchtextbox.Size = UDim2.new(0, 128, 0, 28)" },
	{ "searchtextbox.TextSize = 22", "searchtextbox.TextSize = 14" },
	{ "title.Position = UDim2.new(0.389000326, 0, 0.0351027399, 0)", "title.Position = UDim2.new(0, 84, 0, 12)" },
	{ "title.Size = UDim2.new(0, 400, 0, 15)", "title.Size = UDim2.new(0, 104, 0, 26)" },
	{ "title.TextSize = 28", "title.TextSize = 20" },
	{ "buttons.Size = UDim2.new(0, 105, 0, 57)", "buttons.Position = UDim2.new(0, 22, 0, 16)\n    buttons.Size = UDim2.new(0, 46, 0, 18)" },
	{ "ull_3.Padding = UDim.new(0, 10)", "ull_3.Padding = UDim.new(0, 8)" },
	{ "close.Size = UDim2.new(0, 16, 0, 16)", "close.Size = UDim2.new(0, 10, 0, 10)" },
	{ "minimize.Size = UDim2.new(0, 16, 0, 16)", "minimize.Size = UDim2.new(0, 10, 0, 10)" },
	{ "resize.Size = UDim2.new(0, 16, 0, 16)", "resize.Size = UDim2.new(0, 10, 0, 10)" },
	{ "workareamain.Position = UDim2.new(0.0393013097, 0, 0.0958904102, 0)", "workareamain.Position = UDim2.new(0, 14, 0, 44)" },
	{ "workareamain.Size = UDim2.new(0, 422, 0, 512)", "workareamain.Size = UDim2.new(0, 396, 0, 430)" },
	{ "workareamain.ScrollBarThickness = 2", "workareamain.ScrollBarThickness = 2\n        workareamain.AutomaticCanvasSize = Enum.AutomaticSize.Y" },
	{ "sidebardivider.Size = UDim2.new(0, 226, 0, 26)", "sidebardivider.Size = UDim2.new(0, 168, 0, 20)" },
	{ "sidebardivider.TextSize = 21", "sidebardivider.TextSize = 15" },
	{ "sidebar2.Size = UDim2.new(0, 226, 0, 37)", "sidebar2.Size = UDim2.new(0, 168, 0, 28)" },
	{ "sidebar2.TextSize = 21", "sidebar2.TextSize = 15" },
	{ "section.Size = UDim2.new(0, 418, 0, 50)", "section.Size = UDim2.new(0, 320, 0, 26)" },
	{ "section.TextSize = 25", "section.TextSize = 15" },
	{ "button.Size = UDim2.new(0, 418, 0, 37)", "button.Size = UDim2.new(0, 320, 0, 22)" },
	{ "button.TextSize = 21", "button.TextSize = 13" },
	{ "label.Size = UDim2.new(0, 418, 0, 37)", "label.Size = UDim2.new(0, 320, 0, 22)" },
	{ "label.TextSize = 21", "label.TextSize = 13" },
	{ "toggleswitch.Size = UDim2.new(0, 418, 0, 37)", "toggleswitch.Size = UDim2.new(0, 320, 0, 24)" },
	{ "toggleswitch.TextSize = 21", "toggleswitch.TextSize = 13" },
	{ "Frame.Size = UDim2.new(0, 70, 0, 36)", "Frame.Size = UDim2.new(0, 36, 0, 18)" },
	{ "TextButton.Size = UDim2.new(0, 34, 0, 34)", "TextButton.Size = UDim2.new(0, 14, 0, 14)" },
	{ "textfield.Size = UDim2.new(0, 418, 0, 37)", "textfield.Size = UDim2.new(0, 320, 0, 22)" },
	{ "textfield.TextSize = 21", "textfield.TextSize = 13" },
	{ "Frame_2.Size = UDim2.new(0, 233, 0, 34)", "Frame_2.Size = UDim2.new(0, 170, 0, 24)" },
	{ "TextBox.Size = UDim2.new(0, 203, 0, 34)", "TextBox.Size = UDim2.new(0, 164, 0, 24)" },
	{ "TextBox.TextSize = 21", "TextBox.TextSize = 14" },
	{ "notifdarkness.Size = UDim2.new(0, 721, 0, 584)", "notifdarkness.Size = UDim2.new(0, 620, 0, 500)" },
	{ "notif2darkness.Size = UDim2.new(0, 721, 0, 584)", "notif2darkness.Size = UDim2.new(0, 620, 0, 500)" },
	{ "UDim.new(0, 18)", "UDim.new(0, 14)" },
	{ "UDim.new(0, 9)", "UDim.new(0, 6)" },
	{ "UDim2.new(0, 35, 0, 1)", "UDim2.new(0, 20, 0, 2)" },
	{ "TextButton.Position = UDim2.new(0, 1, 0, 1)", "TextButton.Position = UDim2.new(0, 2, 0, 2)" },
	{ "TextButton:TweenPosition(UDim2.new(0,1,0,1)", "TextButton:TweenPosition(UDim2.new(0,2,0,2)" },
	{ "Frame.Position = UDim2.new(0.832535863, 0, 0.0270270277, 0)", "Frame.Position = UDim2.new(0, 274, 0, 3)" },
	{ "            dragging = true\n            dragStart = input.Position\n            startPos = main.Position", "            local topX = input.Position.X - main.AbsolutePosition.X\n            local topY = input.Position.Y - main.AbsolutePosition.Y\n            if topY > 40 or topX < 80 then return end\n            if topX >= 244 and topX <= 572 and topY >= 6 then return end\n            dragging = true\n            dragStart = input.Position\n            startPos = main.Position" },
	{ "        minimize.MouseButton1Click:Connect(function()\n            window:ToggleVisible()\n        end)", "        minimize.MouseButton1Click:Connect(function()\n            if _G.XYNX_HIDE then _G.XYNX_HIDE() end\n        end)" },
	{ "        workareamain.Parent = workarea", "        workareamain.Parent = workarea\n\n        local xynxTag = Instance.new('StringValue')\n        xynxTag.Name = 'xynxSection'\n        xynxTag.Value = name\n        xynxTag.Parent = workareamain" },
	{ "    if dosplash then", "    _G.XYNX_GUI = scrgui\n\n    if dosplash then" },
	{ "    if visiblekey then", "    if true then" },
	{ "scrgui:Destroy()", "if _G.XYNX_UNLOAD then _G.XYNX_UNLOAD() end" },
}

local CONTROLS_ELEMENT = fetchPart(CONTROLS_URL, 8000)
if not CONTROLS_ELEMENT then
	fail("control layer download failed")
	return
end

local function patchLibrary(text)
	local anchor = "        function sec:TextField(name, placeholder, callback)"
	if not string.find(text, anchor, 1, true) then
		return nil, "slider anchor missing"
	end
	text = replacePlain(text, anchor, CONTROLS_ELEMENT .. "\n\n" .. anchor)
	for _, patch in ipairs(THEME_PATCHES) do
		if not string.find(text, patch[1], 1, true) then
			return nil, "unexpected library source: " .. patch[1]
		end
		text = replacePlain(text, patch[1], patch[2])
	end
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
	fail("library download failed")
	return
end

local patched, patchError = patchLibrary(source)
if not patched then
	fail("patch failed: " .. tostring(patchError))
	return
end
source = patched

setProgress(92)

local chunk, compileError = loadstring(source)
if not chunk then
	fail("compile error: " .. tostring(compileError))
	return
end

local okLibrary, library = pcall(chunk)
if not okLibrary or type(library) ~= "table" or type(library.init) ~= "function" then
	fail("library error: " .. tostring(library))
	return
end

-- The Atlas engine has to be live before the rows can be built: field names,
-- furniture and quest givers all come from it. Wait for it while the snake
-- splash is still up, then remove its own window so only xynx is left.
local adoptedBefore = rawget(_G, "XYNX_ADOPTED_ENGINE")
for _ = 1, 200 do
	E = rawget(_G, "__lolcatEngine")
	if type(E) == "table" and type(E.S) == "table" then break end
	E = nil
	percent.Text = "waiting for Bee Swarm"
	task.wait(0.1)
end
if E == nil then
	fail("Bee Swarm not detected - execute the Bee Swarm script first")
	return
end
setProgress(96)

H = rawget(_G, "__lolcatHoney")

if adoptedBefore ~= E then
	-- its config load is scheduled just after the window appears; let that
	-- land first so the switches start on the values the engine is using
	task.wait(1)
	local oldUI = rawget(_G, "__lolcatUI")
	for _ = 1, 20 do
		if type(oldUI) == "table" then break end
		oldUI = rawget(_G, "__lolcatUI")
		task.wait(0.1)
	end
	if type(oldUI) == "table" then
		-- its menu loop pauses features whenever its window reads as open.
		-- Destroy the drawings, then pin the read to closed so the engine
		-- keeps running without the old panel.
		if type(oldUI.IsOpen) == "function" then
			oldUI.IsOpen = function() return false end
		end
		pcall(function() oldUI:Destroy() end)
		pcall(function() rawset(_G, "__lolcatUI", nil) end)
	end
	pcall(function() E.setFeaturesActive(true) end)
	pcall(function() E.setUiOpen(false) end)
	pcall(function()
		E.consoleAlwaysOn = false
		E.consoleWanted = false
		if E.consoleWin then E.consoleWin.Visible = false end
	end)
	rawset(_G, "XYNX_ADOPTED_ENGINE", E)
	-- give the engine one beat to settle after its UI is gone
	task.wait(0.2)
end

_G.XYNX_GUI = nil
_G.XYNX_LIVE = {}

local okWindow, window = pcall(function() return library:init("xynx", false, nil, true) end)
if not okWindow or type(window) ~= "table" then
	fail("window error: " .. tostring(window))
	return
end

local gui = _G.XYNX_GUI
if not gui then
	gui = guiParent():FindFirstChild("ScreenGui")
end

setProgress(97)

-- ===== sections (a top tab strip lives inside every side tab) =====

local mainFrame = gui and gui:FindFirstChild("main")
local workarea = mainFrame and mainFrame:FindFirstChild("workarea")

local function areaFor(name)
	if not workarea then return nil end
	for _, child in ipairs(workarea:GetChildren()) do
		if child.Name == "workareamain" then
			local tag = child:FindFirstChild("xynxSection")
			if tag and tag.Value == name then
				return child
			end
		end
	end
	return nil
end

local function buildTopTabs(area, tabs)
	if not area or #tabs == 0 then return end

	local bar = Instance.new("Frame")
	bar.Name = "xynxTabs"
	bar.Position = UDim2.new(0, 52, 0, 12)
	bar.Size = UDim2.new(0, 320, 0, 26)
	bar.BackgroundColor3 = Color3.fromRGB(176, 176, 181)
	bar.BorderSizePixel = 0
	bar.Parent = workarea
	corner(bar, 8)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = bar

	local buttons = {}
	local activeIndex = 1

	local function paint()
		for index, button in ipairs(buttons) do
			local active = index == activeIndex
			button.BackgroundTransparency = active and 0 or 1
			button.TextColor3 = active and Color3.fromRGB(244, 244, 247) or Color3.fromRGB(62, 62, 66)
		end
	end

	local function selectTab(index)
		activeIndex = index
		for i, tab in ipairs(tabs) do
			for _, item in ipairs(tab.items) do
				item.Visible = i == index
			end
		end
		pcall(function() area.CanvasPosition = Vector2.new(0, 0) end)
		paint()
	end

	local tabWidth = math.floor((320 - 4 * (#tabs - 1)) / #tabs)
	for index, tab in ipairs(tabs) do
		local button = Instance.new("TextButton")
		button.Name = "tab"
		button.LayoutOrder = index
		button.Size = UDim2.new(0, tabWidth, 0, 20)
		button.BackgroundColor3 = Color3.fromRGB(104, 104, 109)
		button.BackgroundTransparency = 1
		button.BorderSizePixel = 0
		button.AutoButtonColor = false
		button.Font = Enum.Font.GothamMedium
		button.Text = tab.label
		button.TextColor3 = Color3.fromRGB(62, 62, 66)
		button.TextSize = 12
		button.Parent = bar
		corner(button, 6)

		button.MouseButton1Click:Connect(function()
			selectTab(index)
		end)
		button.MouseEnter:Connect(function()
			if index ~= activeIndex then button.BackgroundTransparency = 0.55 end
		end)
		button.MouseLeave:Connect(function()
			if index ~= activeIndex then button.BackgroundTransparency = 1 end
		end)

		buttons[index] = button
	end

	selectTab(1)
	bar.Visible = area.Visible
	area:GetPropertyChangedSignal("Visible"):Connect(function()
		bar.Visible = area.Visible
	end)
end

local function makeSection(name, tabDefs)
	local sec = window:Section(name)
	local area = areaFor(name)
	local tabs = {}
	for _, def in ipairs(tabDefs) do
		local before = {}
		for _, child in ipairs(area:GetChildren()) do
			before[child] = true
		end
		def.build(sec)
		local items = {}
		for _, child in ipairs(area:GetChildren()) do
			if child:IsA("GuiObject") and not before[child] then
				table.insert(items, child)
			end
		end
		table.insert(tabs, { label = def.label, items = items })
	end
	buildTopTabs(area, tabs)
	return sec
end

-- ===== Bee Swarm tabs =====

local atlasSource = fetchPart(ATLAS_URL, 8000)
if not atlasSource then
	fail("Atlas tab download failed")
	return
end

local atlasChunk, atlasError = loadstring("return function(makeSection, E, H)\n" .. atlasSource .. "\nend")
if not atlasChunk then
	fail("Atlas tab compile error: " .. tostring(atlasError))
	return
end

local okAtlas, buildAtlas = pcall(atlasChunk)
if not okAtlas or type(buildAtlas) ~= "function" then
	fail("Atlas tab error: " .. tostring(buildAtlas))
	return
end

local okTabs, tabError = pcall(buildAtlas, makeSection, E, H)
if not okTabs then
	fail("Atlas tabs: " .. tostring(tabError))
	return
end

-- ===== window buttons =====

local function libraryGui()
	if gui then return gui end
	local parent = guiParent()
	return parent:FindFirstChild("ScreenGui")
end

local function libraryMain()
	local gui = libraryGui()
	return gui and gui:FindFirstChild("main")
end

local shrinkScale
local function toggleShrink()
	local mainFrame = libraryMain()
	if not mainFrame then return end
	if not shrinkScale then
		shrinkScale = Instance.new("UIScale")
		shrinkScale.Parent = mainFrame
	end
	shrinkScale.Scale = shrinkScale.Scale < 1 and 1 or 0.82
end

pcall(function()
	window:GreenButton(function() pcall(toggleShrink) end)
end)

local iconGui
local uiHidden = false

local function buildIcon()
	iconGui = Instance.new("ScreenGui")
	iconGui.Name = "xynxIcon"
	iconGui.IgnoreGuiInset = true
	iconGui.ResetOnSpawn = false
	iconGui.DisplayOrder = 4500
	iconGui.Parent = guiParent()

	local button = Instance.new("TextButton")
	button.Name = "SnakeButton"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.new(1, -56, 1, -80)
	button.Size = UDim2.fromOffset(46, 46)
	button.BackgroundColor3 = Color3.fromRGB(248, 248, 250)
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.ClipsDescendants = true
	button.Parent = iconGui
	corner(button, 99)

	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = Color3.fromRGB(196, 196, 201)
	ringStroke.Thickness = 1
	ringStroke.Parent = button

	snakeVisual(button, 32)

	local function clampIcon()
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
		local position = button.Position
		local centerX = position.X.Scale * viewport.X + position.X.Offset
		local centerY = position.Y.Scale * viewport.Y + position.Y.Offset
		centerX = math.clamp(centerX, 26, viewport.X - 26)
		centerY = math.clamp(centerY, 26, viewport.Y - 26)
		button.Position = UDim2.new(position.X.Scale, centerX - position.X.Scale * viewport.X, position.Y.Scale, centerY - position.Y.Scale * viewport.Y)
	end

	clampIcon()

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
		clampIcon()
	end)

	UIS.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		if dragging and moved < 6 then
			iconGui.Enabled = false
			if uiHidden then
				uiHidden = false
				pcall(function() window:ToggleVisible() end)
			end
		end
		dragging = false
	end)

	button.MouseEnter:Connect(function()
		ringStroke.Color = Color3.fromRGB(90, 90, 94)
	end)
	button.MouseLeave:Connect(function()
		ringStroke.Color = Color3.fromRGB(196, 196, 201)
	end)
end

local function showIcon()
	if not iconGui then
		buildIcon()
	end
	iconGui.Enabled = true
end

local function unload()
	_G.XYNX_LIVE_TOKEN = nil
	if _G.XYNX_F1 then pcall(function() _G.XYNX_F1:Disconnect() end) end
	if _G.XYNX_KEY then pcall(function() _G.XYNX_KEY:Disconnect() end) end
	_G.XYNX_F1 = nil
	_G.XYNX_KEY = nil
	pcall(function()
		local popup = _G.XYNX_POPUP
		if popup then popup:Destroy() end
	end)
	_G.XYNX_POPUP = nil
	pcall(function() if E then E.setFeaturesActive(false) end end)
	pcall(function() if E then E.setUiOpen(false) end end)
	pcall(function() if E then E.stopTravel() end end)
	pcall(function() if E then E.shutdown() end end)
	pcall(function()
		local gui = libraryGui()
		if gui then gui:Destroy() end
	end)
	if iconGui then
		iconGui:Destroy()
		iconGui = nil
	end
	pcall(function()
		if loaderGui.Parent then loaderGui:Destroy() end
	end)
	_G.XYNX_GUI = nil
end

_G.XYNX_HIDE = function()
	if uiHidden then return end
	uiHidden = true
	pcall(function() window:ToggleVisible() end)
	showIcon()
end

_G.XYNX_UNLOAD = unload

-- RightShift opens and closes the window, including from the launcher icon.
_G.XYNX_KEY = UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode ~= Enum.KeyCode.RightShift then return end
	if UIS.GetFocusedTextBox and UIS:GetFocusedTextBox() then return end
	local gui = libraryGui()
	if not gui or not gui.Parent then return end
	if uiHidden then
		uiHidden = false
		if iconGui then iconGui.Enabled = false end
		pcall(function() window:ToggleVisible() end)
	else
		_G.XYNX_HIDE()
	end
end)

finishLoad()
notify("xynx loaded - RightShift opens and closes it")
