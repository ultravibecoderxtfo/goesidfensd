--[[
	xynx - Apple Library (GhostDuckyy/UI-Libraries, Apple Library by GoHamzaOfficial).
	The upstream source is fetched at load time and patched in memory: grey palette,
	smaller metrics, top-bar-only dragging, and red/yellow/green window buttons.
	This file adds the snake splash, the on-demand launcher icon and the feature list.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local player = Players.LocalPlayer
local LIB_URL = "https://raw.githubusercontent.com/GhostDuckyy/UI-Libraries/558f55b7e9ba04a62b638fcbe17d0b8fc8343f54/Apple%20Library/source.lua"
local SNAKE_URL = "https://raw.githubusercontent.com/ultravibecoderxtfo/goesidfensd/main/snake.b64"
local NONCE = tostring(os.time()) .. tostring(math.random(1000, 9999))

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
	{ "title.Position = UDim2.new(0.389000326, 0, 0.0351027399, 0)", "title.Position = UDim2.new(0, 214, 0, 12)" },
	{ "title.Size = UDim2.new(0, 400, 0, 15)", "title.Size = UDim2.new(0, 340, 0, 22)" },
	{ "title.TextSize = 28", "title.TextSize = 20" },
	{ "buttons.Size = UDim2.new(0, 105, 0, 57)", "buttons.Size = UDim2.new(0, 56, 0, 18)" },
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
	{ "toggleswitch.Size = UDim2.new(0, 418, 0, 37)", "toggleswitch.Size = UDim2.new(0, 320, 0, 26)" },
	{ "toggleswitch.TextSize = 21", "toggleswitch.TextSize = 13" },
	{ "Frame.Size = UDim2.new(0, 70, 0, 36)", "Frame.Size = UDim2.new(0, 52, 0, 24)" },
	{ "TextButton.Size = UDim2.new(0, 34, 0, 34)", "TextButton.Size = UDim2.new(0, 22, 0, 22)" },
	{ "textfield.Size = UDim2.new(0, 418, 0, 37)", "textfield.Size = UDim2.new(0, 320, 0, 22)" },
	{ "textfield.TextSize = 21", "textfield.TextSize = 13" },
	{ "Frame_2.Size = UDim2.new(0, 233, 0, 34)", "Frame_2.Size = UDim2.new(0, 170, 0, 24)" },
	{ "TextBox.Size = UDim2.new(0, 203, 0, 34)", "TextBox.Size = UDim2.new(0, 164, 0, 24)" },
	{ "TextBox.TextSize = 21", "TextBox.TextSize = 14" },
	{ "notifdarkness.Size = UDim2.new(0, 721, 0, 584)", "notifdarkness.Size = UDim2.new(0, 620, 0, 500)" },
	{ "notif2darkness.Size = UDim2.new(0, 721, 0, 584)", "notif2darkness.Size = UDim2.new(0, 620, 0, 500)" },
	{ "UDim.new(0, 18)", "UDim.new(0, 14)" },
	{ "UDim.new(0, 9)", "UDim.new(0, 6)" },
	{ "UDim2.new(0, 35, 0, 1)", "UDim2.new(0, 29, 0, 1)" },
	{ "Frame.Position = UDim2.new(0.832535863, 0, 0.0270270277, 0)", "Frame.Position = UDim2.new(0.86, 0, 0.08, 0)" },
	{ "            dragging = true\n            dragStart = input.Position\n            startPos = main.Position", "            local topX = input.Position.X - main.AbsolutePosition.X\n            local topY = input.Position.Y - main.AbsolutePosition.Y\n            if topY > 40 or topX < 80 then return end\n            dragging = true\n            dragStart = input.Position\n            startPos = main.Position" },
	{ "        minimize.MouseButton1Click:Connect(function()\n            window:ToggleVisible()\n        end)", "        minimize.MouseButton1Click:Connect(function()\n            if _G.XYNX_HIDE then _G.XYNX_HIDE() end\n        end)" },
	{ "    if visiblekey then", "    if true then" },
	{ "scrgui:Destroy()", "if _G.XYNX_UNLOAD then _G.XYNX_UNLOAD() end" },
}

local SLIDER_ELEMENT = [==[
        function sec:Slider(name, minimum, maximum, default, callback)
            minimum = tonumber(minimum) or 0
            maximum = tonumber(maximum) or 100
            if maximum <= minimum then maximum = minimum + 1 end
            local value = math.clamp(tonumber(default) or minimum, minimum, maximum)

            local row = Instance.new("TextButton")
            row.Name = "slider"
            row.Parent = workareamain
            row.BackgroundColor3 = Color3.fromRGB(198, 198, 203)
            row.BackgroundTransparency = 1
            row.BorderSizePixel = 2
            row.Size = UDim2.new(0, 320, 0, 30)
            row.Text = ""
            row.AutoButtonColor = false

            local sliderlabel = Instance.new("TextLabel")
            sliderlabel.Parent = row
            sliderlabel.BackgroundTransparency = 1
            sliderlabel.Position = UDim2.new(0, 0, 0, -2)
            sliderlabel.Size = UDim2.new(0, 214, 0, 16)
            sliderlabel.Font = Enum.Font.Gotham
            sliderlabel.TextColor3 = Color3.fromRGB(64, 64, 68)
            sliderlabel.TextSize = 13
            sliderlabel.TextXAlignment = Enum.TextXAlignment.Left
            sliderlabel.Text = name

            local valuelabel = Instance.new("TextLabel")
            valuelabel.Parent = row
            valuelabel.AnchorPoint = Vector2.new(1, 0)
            valuelabel.BackgroundTransparency = 1
            valuelabel.Position = UDim2.new(1, 0, 0, -2)
            valuelabel.Size = UDim2.new(0, 90, 0, 16)
            valuelabel.Font = Enum.Font.GothamMedium
            valuelabel.TextColor3 = Color3.fromRGB(38, 38, 41)
            valuelabel.TextSize = 12
            valuelabel.TextXAlignment = Enum.TextXAlignment.Right
            valuelabel.Text = tostring(math.floor(value))

            local track = Instance.new("Frame")
            track.Parent = row
            track.BackgroundColor3 = Color3.fromRGB(176, 176, 181)
            track.BorderSizePixel = 0
            track.Position = UDim2.new(0, 0, 0, 21)
            track.Size = UDim2.new(1, 0, 0, 3)
            local trackcorner = Instance.new("UICorner")
            trackcorner.CornerRadius = UDim.new(1, 0)
            trackcorner.Parent = track

            local fill = Instance.new("Frame")
            fill.Parent = track
            fill.BackgroundColor3 = Color3.fromRGB(64, 64, 68)
            fill.BorderSizePixel = 0
            fill.Size = UDim2.new((value - minimum) / (maximum - minimum), 0, 1, 0)
            local fillcorner = Instance.new("UICorner")
            fillcorner.CornerRadius = UDim.new(1, 0)
            fillcorner.Parent = fill

            local knob = Instance.new("Frame")
            knob.Parent = track
            knob.AnchorPoint = Vector2.new(0.5, 0.5)
            knob.BackgroundColor3 = Color3.fromRGB(52, 52, 56)
            knob.BorderSizePixel = 0
            knob.Position = UDim2.new((value - minimum) / (maximum - minimum), 0, 0.5, 0)
            knob.Size = UDim2.new(0, 9, 0, 9)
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

            row.InputBegan:Connect(function(input)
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
	local anchor = "        function sec:TextField(name, placeholder, callback)"
	if not string.find(text, anchor, 1, true) then
		return nil, "slider anchor missing"
	end
	text = replacePlain(text, anchor, SLIDER_ELEMENT .. "\n\n" .. anchor)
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

local okWindow, window = pcall(function() return library:init("xynx", false, nil, true) end)
if not okWindow or type(window) ~= "table" then
	fail("window error: " .. tostring(window))
	return
end

setProgress(97)

-- ===== sections (placeholder controls, ready to wire later) =====

local function stub() end

local movement = window:Section("Movement")
movement:Slider("Walk Speed", 16, 100, 16)
movement:Slider("Jump Power", 50, 150, 50)
movement:Slider("Fly Speed", 20, 120, 50)
movement:Slider("Field of View", 40, 110, 70)
movement:Slider("Camera Zoom", 8, 50, 20)
movement:Divider("Toggles")
movement:Switch("Fly", false, stub)
movement:Switch("Infinite Jump", false, stub)
movement:Switch("Noclip", false, stub)
movement:Switch("Freeze", false, stub)

local visuals = window:Section("Visuals")
visuals:Switch("Fullbright", false, stub)
visuals:Switch("Hide Players", false, stub)
visuals:Switch("Hide Particles", false, stub)
visuals:Switch("Hide Accessories", false, stub)

local automation = window:Section("Automation")
automation:Switch("Auto Clicker", false, stub)
automation:Switch("Anti AFK", false, stub)
automation:Switch("Auto Rejoin", false, stub)
automation:Divider("Sessions")
automation:Switch("Server Hop", false, stub)
automation:Switch("Rejoin", false, stub)

local utility = window:Section("Utility")
utility:Switch("Copy Job ID", false, stub)
utility:Switch("Copy Position", false, stub)
utility:Switch("Reset Character", false, stub)
utility:Switch("Unlock FPS", false, stub)
utility:Divider("Danger zone")
utility:Switch("Panic", false, stub)

movement:Select()

-- ===== window buttons =====

local function libraryGui()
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
end

_G.XYNX_HIDE = function()
	if uiHidden then return end
	uiHidden = true
	pcall(function() window:ToggleVisible() end)
	showIcon()
end

_G.XYNX_UNLOAD = unload

finishLoad()
notify("xynx loaded")
