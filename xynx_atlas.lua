-- xynx Atlas tabs. A is the registry returned by xynx_engine.lua: the real Atlas
-- main.lua has already run, built its hidden menu, and recorded every control.

local controls = A and A.controls or {}
local tabOrder, tabBuckets = {}, {}

for _, record in ipairs(controls) do
	local tabName = tostring(record.tab or "Misc")
	local folderName = tostring(record.folder or "Main")
	local bucket = tabBuckets[tabName]
	if not bucket then
		bucket = { order = {}, folders = {} }
		tabBuckets[tabName] = bucket
		tabOrder[#tabOrder + 1] = tabName
	end
	local folder = bucket.folders[folderName]
	if not folder then
		folder = { records = {} }
		bucket.folders[folderName] = folder
		bucket.order[#bucket.order + 1] = folderName
	end
	folder.records[#folder.records + 1] = record
end

local function apiValue(record)
	if record.api and type(record.api.Get) == "function" then
		local ok, value = pcall(record.api.Get)
		if ok then return value end
	end
	return nil
end

local function choicesFor(record)
	local choices, seen = {}, {}
	local items = record.items
	if type(items) == "table" then
		if #items > 0 then
			for _, value in ipairs(items) do
				local name = tostring(value)
				if not seen[name] then
					seen[name] = true
					choices[#choices + 1] = name
				end
			end
		else
			for key in pairs(items) do
				local name = tostring(key)
				if not seen[name] then
					seen[name] = true
					choices[#choices + 1] = name
				end
			end
			table.sort(choices)
		end
	end
	return choices
end

local function initialSwitch(record)
	return apiValue(record) == true
end

local function initialSlider(record, low, high)
	local value = tonumber(apiValue(record)) or low
	return math.clamp(value, low, high)
end

local function initialDropdown(record, choices, multiple)
	local value = apiValue(record)
	if multiple then
		local selected = {}
		if type(value) == "table" then
			for key, on in pairs(value) do
				if on then selected[#selected + 1] = tostring(key) end
			end
		end
		return selected
	end
	if value ~= nil then return { tostring(value) } end
	if choices[1] then return { choices[1] } end
	return {}
end

local sync = {}

local function buildRecord(sec, record)
	local kind = record.kind
	local title = tostring(record.title or "?")

	if kind == "switch" then
		local row = sec:Switch(title, initialSwitch(record), function(value)
			if record.api and record.api.Set then
				pcall(record.api.Set, value == true)
			end
		end)
		sync[#sync + 1] = { record = record, row = row, kind = "switch" }
	elseif kind == "slider" then
		local low = tonumber(record.minValue) or 0
		local high = tonumber(record.maxValue) or 100
		if high <= low then high = low + 1 end
		local step = record.options and record.options.Decimal and 0.1 or 1
		local row = sec:Slider(title, initialSlider(record, low, high), step, low, high, "", function(value)
			if record.api and record.api.Set then
				pcall(record.api.Set, value)
			end
		end)
		sync[#sync + 1] = { record = record, row = row, kind = "slider" }
	elseif kind == "dropdown" then
		local multiple = record.options and record.options.Multiple == true
		local choices = choicesFor(record)
		local initial = initialDropdown(record, choices, multiple)
		local row = sec:Dropdown(title, initial, choices, multiple, function(value)
			if not (record.api and record.api.Set) then return end
			if multiple then
				local map = {}
				if type(value) == "table" then
					for _, name in ipairs(value) do map[tostring(name)] = true end
				end
				pcall(record.api.Set, map)
			else
				local name = type(value) == "table" and value[1] or value
				if name ~= nil then pcall(record.api.Set, tostring(name)) end
			end
		end)
		sync[#sync + 1] = { record = record, row = row, kind = "dropdown", multiple = multiple }
	elseif kind == "button" then
		sec:Button(title, function()
			if record.callback then pcall(record.callback) end
		end)
	elseif kind == "textbox" then
		sec:TextField(title, title, function(text)
			if record.callback then pcall(record.callback, text) end
		end)
	elseif kind == "label" then
		local text = tostring(record.text or record.title or "")
		if text ~= "" then sec:Info(text) end
	end
end

local function makeFolder(records)
	return function(sec)
		for _, record in ipairs(records) do
			buildRecord(sec, record)
		end
	end
end

local firstSection = nil
for _, tabName in ipairs(tabOrder) do
	local bucket = tabBuckets[tabName]
	local defs = {}
	for _, folderName in ipairs(bucket.order) do
		defs[#defs + 1] = { label = folderName, build = makeFolder(bucket.folders[folderName].records) }
	end
	if #defs > 0 then
		local sec = makeSection(tabName, defs)
		firstSection = firstSection or sec
	end
end

if firstSection then
	pcall(function() firstSection:Select() end)
end

-- The real Atlas keeps its own switches in sync from callouts and config loads;
-- mirror them into xynx without firing the callbacks again.
local liveToken = {}
_G.XYNX_LIVE_TOKEN = liveToken
task.spawn(function()
	local frame = 0
	while _G.XYNX_LIVE_TOKEN == liveToken do
		frame = frame + 1
		if frame % 2 == 0 then
			for _, entry in ipairs(sync) do
				local record, row = entry.record, entry.row
				if row and type(row.Set) == "function" then
					local value = apiValue(record)
					if value ~= nil then
						if entry.kind == "switch" then
							pcall(row.Set, value == true)
						elseif entry.kind == "slider" then
							pcall(row.Set, tonumber(value) or 0)
						elseif entry.kind == "dropdown" then
							if entry.multiple then
								local list = {}
								if type(value) == "table" then
									for key, on in pairs(value) do
										if on then list[#list + 1] = tostring(key) end
									end
								end
								pcall(row.Set, list)
							else
								pcall(row.Set, { tostring(value) })
							end
						end
					end
				end
			end
		end

		local live = _G.XYNX_LIVE
		if type(live) == "table" then
			for _, item in ipairs(live) do
				if item.label and item.label.Parent then
					local ok, text = pcall(item.fn)
					item.label.Text = ok and tostring(text) or "-"
				end
			end
		end

		task.wait(0.5)
	end
end)
