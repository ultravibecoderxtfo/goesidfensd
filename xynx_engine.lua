-- xynx engine loader: downloads the real Atlas main.lua, patches its UI library
-- to expose the controls, runs it, hides its window, and returns the control
-- registry. The xynx front end rebuilds those controls, so only one script is run.

local ATLAS_URL = "https://raw.githubusercontent.com/ultravibecoderxtfo/goesidfensd/main/main.lua"

local CONFIG_SHIM = [==[
do
	local player = game:GetService("Players").LocalPlayer
	local accountId = player and tostring(player.UserId) or "unknown"
	local configRoot = "atlas/accounts/" .. accountId
	local rawWrite, rawRead = writefile, readfile
	local rawIsFile, rawDelete = isfile, delfile
	local rawIsFolder, rawMakeFolder = isfolder, makefolder
	local rawList = listfiles
	local function scope(path)
		if type(path) ~= "string" then return path end
		local lowered = string.lower(path)
		if string.find(lowered, "atlas/accounts/", 1, true) then return path end
		if lowered == "atlas" then return configRoot end
		if string.sub(lowered, 1, 6) == "atlas/" then return configRoot .. "/" .. string.sub(path, 7) end
		if string.find(lowered, "atlas", 1, true) == 1 then return configRoot .. "/" .. path end
		return path
	end
	if rawMakeFolder then
		for _, folder in ipairs({ "atlas", "atlas/accounts", configRoot }) do
			if not (rawIsFolder and rawIsFolder(folder)) then pcall(rawMakeFolder, folder) end
		end
	end
	if rawList and rawRead and rawWrite and rawIsFile then
		local ok, entries = pcall(rawList, "atlas")
		if ok and type(entries) == "table" then
			for _, entry in ipairs(entries) do
				local lowered = string.lower(entry)
				if string.sub(lowered, -5) == ".json" and not string.find(lowered, "atlas/accounts", 1, true) and not string.find(lowered, "atlascache", 1, true) then
					local name = string.match(entry, "([^/\\]+)$")
					local sourcePath = entry
					if not string.find(lowered, "atlas", 1, true) then sourcePath = "atlas/" .. entry end
					if name and not rawIsFile(configRoot .. "/" .. name) then
						local readOk, data = pcall(rawRead, sourcePath)
						if readOk and type(data) == "string" and #data > 0 then pcall(rawWrite, configRoot .. "/" .. name, data) end
					end
				end
			end
		end
	end
	if rawWrite then writefile = function(path, data) return rawWrite(scope(path), data) end end
	if rawRead then readfile = function(path) return rawRead(scope(path)) end end
	if rawIsFile then isfile = function(path) return rawIsFile(scope(path)) end end
	if rawDelete then delfile = function(path) return rawDelete(scope(path)) end end
	if rawList then listfiles = function(path) return rawList(scope(path)) end end
	if rawMakeFolder then makefolder = function(path) return rawMakeFolder(scope(path)) end end
	if rawIsFolder then isfolder = function(path) return rawIsFolder(scope(path)) end end
end
]==]

local SLIDER_GUARD = [==[
	local __guardLabel = string.lower(tostring(sliderTitle or ""))
	local __guardName = string.gsub(__guardLabel, "%s+", "")
	local __guardKey = string.lower(tostring(configKey or ""))
	local __guardMax = tonumber(maxValue) or 0
	local __guardWalk = __guardKey == "walkspeed" or __guardName == "walkspeed" or (string.find(__guardName, "walk", 1, true) and string.find(__guardName, "speed", 1, true))
	local __guardTween = __guardKey == "tweenspeed" or __guardName == "tweenspeed" or (string.find(__guardName, "tween", 1, true) and string.find(__guardName, "speed", 1, true))
	if __guardWalk and __guardMax ~= 90 then maxValue = 90 end
	if __guardTween and __guardMax < 100 then maxValue = 100 end
	if __guardWalk and callback then
		local __guardUserCallback = callback
		callback = function(newValue)
			__guardUserCallback(newValue)
			if cfg and cfg.vars and cfg.vars.walkspeedenabled then
				pcall(function()
					local character = game:GetService("Players").LocalPlayer.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					if humanoid then humanoid.WalkSpeed = tonumber(newValue) or humanoid.WalkSpeed end
				end)
			end
		end
	end
]==]

local WRAPPERS = [==[
			do
				local __xynxTab = tabName
				local __xynxFolder = folderName
				local __xynxAddSwitch = folderApi.AddSwitch
				folderApi.AddSwitch = function(text, callback, configSource, configKey, options)
					local api = __xynxAddSwitch(text, callback, configSource, configKey, options)
					table.insert(_G.__xynxControls, { kind = "switch", tab = __xynxTab, folder = __xynxFolder, title = text, api = api, callback = callback, configSource = configSource, configKey = configKey, options = options })
					return api
				end
				local __xynxAddSlider = folderApi.AddSlider
				folderApi.AddSlider = function(text, callback, minValue, maxValue, configSource, configKey, options)
					local api = __xynxAddSlider(text, callback, minValue, maxValue, configSource, configKey, options)
					table.insert(_G.__xynxControls, { kind = "slider", tab = __xynxTab, folder = __xynxFolder, title = text, api = api, callback = callback, minValue = minValue, maxValue = maxValue, configSource = configSource, configKey = configKey, options = options })
					return api
				end
				local __xynxAddDropdown = folderApi.AddDropdown
				folderApi.AddDropdown = function(text, items, itemsAreKeyed, callback, configSource, configKey, options)
					local api = __xynxAddDropdown(text, items, itemsAreKeyed, callback, configSource, configKey, options)
					table.insert(_G.__xynxControls, { kind = "dropdown", tab = __xynxTab, folder = __xynxFolder, title = text, api = api, callback = callback, items = items, itemsAreKeyed = itemsAreKeyed, configSource = configSource, configKey = configKey, options = options })
					return api
				end
				local __xynxAddButton = folderApi.AddButton
				folderApi.AddButton = function(text, callback, width)
					local api = __xynxAddButton(text, callback, width)
					table.insert(_G.__xynxControls, { kind = "button", tab = __xynxTab, folder = __xynxFolder, title = text, callback = callback, width = width })
					return api
				end
				local __xynxAddTextBox = folderApi.AddTextBox
				folderApi.AddTextBox = function(placeholder, callback, text, skipInitialCallback, options)
					local api = __xynxAddTextBox(placeholder, callback, text, skipInitialCallback, options)
					table.insert(_G.__xynxControls, { kind = "textbox", tab = __xynxTab, folder = __xynxFolder, title = placeholder, api = api, callback = callback, text = text, options = options })
					return api
				end
				local __xynxAddLabel = folderApi.AddLabel
				folderApi.AddLabel = function(text)
					local label = __xynxAddLabel(text)
					table.insert(_G.__xynxControls, { kind = "label", tab = __xynxTab, folder = __xynxFolder, title = text, label = label, text = text })
					return label
				end
			end
]==]

local function replaceOnce(source, needle, replacement)
	local index = string.find(source, needle, 1, true)
	if not index then return source, false end
	return string.sub(source, 1, index - 1) .. replacement .. string.sub(source, index + #needle), true
end

local function patch(source)
	source = source:gsub("\r\n", "\n"):gsub("\r", "\n")
	source = "_G.__xynxControls = {}\n_G.__xynxTabs = {}\n" .. source

	local replacements = {
		{ "\nlocal cache = {}\n", "\n_G.__xynxCfg = cfg\n\nlocal cache = {}\n", "cfg" },
		{ "}\n\nlocal function getRootPart()\n", "}\n\n_G.__xynxAtlasStop = function() state.disconnect = true end\n\nlocal function getRootPart()\n", "state stop" },
		{ "tabApi.AddFolder = function(folderName, useRightColumn)\n\t\t\tlocal folderApi = {}", "tabApi.AddFolder = function(folderName, useRightColumn)\n\t\t\tlocal folderApi = {}\n\t\t\tfolderApi.__xynxTab = tabName\n\t\t\tfolderApi.__xynxFolder = folderName", "folder" },
		{ "\n\t\t\t\treturn switchApi\n", "\n\t\t\t\tswitchApi.Get = function() return isOn end\n\t\t\t\treturn switchApi\n", "switch get" },
		{ "\n\t\t\t\treturn sliderApi\n", "\n\t\t\t\tsliderApi.Get = function() return lastValue or (configTable and configTable[configKey]) or minValue end\n\t\t\t\treturn sliderApi\n", "slider get" },
		{ "\n\t\t\t\treturn dropdownApi\n", "\n\t\t\t\tdropdownApi.Get = function()\n\t\t\t\t\tif multiple then\n\t\t\t\t\t\tlocal out = {}\n\t\t\t\t\t\tfor key, value in pairs(selected) do\n\t\t\t\t\t\t\tif value then out[key] = true end\n\t\t\t\t\t\tend\n\t\t\t\t\t\treturn out\n\t\t\t\t\tend\n\t\t\t\t\treturn configTable and configTable[configKey] or nil\n\t\t\t\tend\n\t\t\t\treturn dropdownApi\n", "dropdown get" },
		{ "\n\t\t\treturn folderApi\n", WRAPPERS .. "\n\t\t\treturn folderApi\n", "folder return" },
	}

	for _, item in ipairs(replacements) do
		local updated, found = replaceOnce(source, item[1], item[2])
		if not found then return nil, "Atlas source changed: " .. item[3] .. " anchor missing" end
		source = updated
	end

	local sliderNeedle = "folderApi.AddSlider = function(sliderTitle, callback, minValue, maxValue, configSource, configKey, options)"
	if not string.find(source, sliderNeedle, 1, true) then
		return nil, "Atlas source changed: slider anchor missing"
	end
	source = replaceOnce(source, sliderNeedle, sliderNeedle .. "\n" .. SLIDER_GUARD)

	source = replaceOnce(source, "if cfg.vars.tweenspeed > 12 and _G.unlocktween ~= true then", "if false then")
	return source
end

local function load(options)
	local fetchPart = options.fetchPart
	local setProgress = options.setProgress or function() end
	local status = options.status or function() end
	local notify = options.notify or function() end

	status("downloading Atlas")
	local source = fetchPart(ATLAS_URL, 100000)
	if not source then
		return false, "Atlas download failed - check your executor's HTTP access"
	end

	status("patching Atlas")
	local patched, patchError = patch(source)
	if not patched then
		return false, patchError
	end

	local chunk, compileError = loadstring(CONFIG_SHIM .. "\n" .. patched)
	if not chunk then
		return false, "Atlas compile error: " .. tostring(compileError)
	end

	_G.loading = nil
	_G.background = ""
	_G.unlocktween = true
	if getgenv then pcall(function() getgenv().unlocktween = true end) end
	if getrenv then pcall(function() getrenv().unlocktween = true end) end
	if setthreadidentity and getthreadidentity then
		pcall(function()
			if getthreadidentity() < 8 then setthreadidentity(8) end
		end)
	end

	setProgress(93)
	status("starting Atlas")

	local finished = false
	local runError = nil
	task.spawn(function()
		local ok, err = pcall(chunk)
		finished = true
		if not ok then
			runError = tostring(err)
			warn("[xynx] Atlas error: " .. runError)
		end
	end)

	-- Hide the Atlas window the moment it appears, and keep it hidden.
	_G.__xynxAtlasHide = true
	task.spawn(function()
		while _G.__xynxAtlasHide do
			local gui = _G.atlas
			if gui then
				if gui.Name ~= "xynxAtlasHidden" then pcall(function() gui.Name = "xynxAtlasHidden" end) end
				if gui.Enabled then pcall(function() gui.Enabled = false end) end
			end
			task.wait(0.1)
		end
	end)

	local deadline = os.clock() + 50
	local lastCount, stable = -1, 0
	while os.clock() < deadline do
		local controls = _G.__xynxControls
		local count = type(controls) == "table" and #controls or 0
		if count > 0 and count == lastCount then
			stable = stable + 1
		else
			stable = 0
		end
		if stable >= 2 and (finished or count > 30) then break end
		lastCount = count
		task.wait(0.25)
	end

	local controls = _G.__xynxControls
	if type(controls) ~= "table" or #controls == 0 then
		_G.__xynxAtlasHide = false
		return false, runError or "Atlas did not build its menu - join Bee Swarm Simulator and try again"
	end

	local gui = _G.atlas
	if gui then
		pcall(function()
			gui.Name = "xynxAtlasHidden"
			gui.Enabled = false
			gui.DisplayOrder = -1
		end)
	end

	-- Let the saved config apply before xynx reads the starting values.
	task.wait(0.6)

	setProgress(96)
	status("building xynx tabs")
	return true, {
		controls = controls,
		cfg = _G.__xynxCfg,
		gui = gui,
		error = runError,
		stop = function()
			_G.__xynxAtlasHide = false
			if gui then pcall(function() gui.Enabled = false end) end
			if _G.__xynxAtlasStop then pcall(_G.__xynxAtlasStop) end
		end,
	}
end

return { load = load, patch = patch }
