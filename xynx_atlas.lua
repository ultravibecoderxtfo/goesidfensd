-- ===== Bee Swarm engine =====

local hybrid = E.S.hybrid == true

local function safe(fn)
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok then warn("[xynx] " .. tostring(err)) end
	end
end

local function read(fn, fallback)
	if type(fn) ~= "function" then return fallback or "-" end
	local ok, value = pcall(fn)
	if ok and value ~= nil then return tostring(value) end
	return fallback or "-"
end

local function prefixed(prefix, fn)
	return function() return prefix .. read(fn) end
end

local farmRow, nectarRow, walkMethodRow
local glideSpd, forceSpd

local home = makeSection("Home", {
	{ label = "Session", build = function(sec)
		sec:Live(function() return "Uptime: " .. read(H and H.uptimeText) end)
		sec:Live(function() return "State: " .. read(E.status) end)
		sec:Live(function() return "Action: " .. read(E.activity) end)
		sec:Live(function() return "Where: " .. read(E.where) end)
		sec:Live(function() return "Honey when started: " .. read(H and H.baseText) end)
		sec:Button("Reset session counters", safe(function()
			if H and H.reset then H.reset() end
		end))
	end },
	{ label = "Honey", build = function(sec)
		sec:Live(function() return "Honey now: " .. read(H and H.nowText) end)
		sec:Live(function() return "Made this session: " .. read(H and H.netText) end)
		sec:Live(function() return "Earned (gross): " .. read(H and H.grossText) end)
		sec:Live(function() return "Estimated: " .. read(H and H.rateText) end)
		sec:Divider("How it is counted")
		sec:Info("Honey only lands when a conversion finishes, so the hourly figure fills in as the session runs. Net includes anything you spent; gross ignores spending, so a negative net next to a positive gross means you bought something.")
	end },
})

local farm = makeSection("Farm", {
	{ label = "Automation", build = function(sec)
		farmRow = sec:Switch("Enable auto farm", E.S.farm_on == true, safe(function(v)
			E.onFarmToggle(v)
		end))
		_G.__lolcatAutoFarmRow = farmRow
		sec:Dropdown("Target field", { E.S.field or "Dandelion Field" }, E.fields or { "Dandelion Field" }, false, safe(function(v)
			local name = type(v) == "table" and v[1] or v
			if name then E.onFieldChange(name) end
		end))
		sec:Dropdown("Farm pattern", { E.S.farm_mode or "Orbit / Circle Turns" }, {
			"Orbit / Circle Turns", "Square / Box Turns", "Serpentine / Snake", "Whole Field", "Middle Only",
		}, false, safe(function(v)
			local name = type(v) == "table" and v[1] or v
			if name then E.S.farm_mode = name end
		end))
		sec:Slider("Close radius", E.S.close_r or 12, 1, 5, 60, "", safe(function(v)
			E.S.close_r = v
		end))
		glideSpd = sec:Slider("Tween speed (travel)", E.S.glide_speed or 80, 1, 10, 1200, "", safe(function(v)
			E.S.glide_speed = v
		end))
		sec:Button("Reset travel speed", function()
			if glideSpd then glideSpd:Set(80) end
		end)
		sec:Switch("Auto dig (collect / swing)", E.S.dig_tool == true, safe(function(v)
			E.S.dig_tool = v
		end))
		sec:Dropdown("Sprinkler (auto detect)", { E.S.sprinkler or "Auto" }, {
			"Auto", "Off", "Basic", "Silver", "Gold", "Diamond", "Supreme",
		}, false, safe(function(v)
			local name = type(v) == "table" and v[1] or v
			if name then E.S.sprinkler = name end
		end))
	end },
	{ label = "Hive", build = function(sec)
		sec:Slider("Convert at %", E.S.full_pct or 90, 1, 50, 100, "%", safe(function(v)
			E.S.full_pct = v
		end))
		sec:Switch("Reset instead of convert", E.S.reset_mode == true, safe(function(v)
			E.S.reset_mode = v
		end))
		sec:Switch("Wait for balloons to convert", E.S.balloon_convert ~= false, safe(function(v)
			E.S.balloon_convert = v
		end))
		sec:Divider("Live")
		sec:Live(function() return "Activity: " .. read(E.activity) end)
		sec:Live(function() return "Input: " .. (E.S.hybrid and "Hybrid (remotes)" or "Normal (mouse)") end)
		sec:Live(function() return "Backpack: " .. read(E.backpack) end)
	end },
	{ label = "Facing", build = function(sec)
		sec:Switch("Face field middle", E.S.face_center == true, safe(function(v) E.S.face_center = v end))
		sec:Switch("Face balloons (yours & others)", E.S.face_balloons == true, safe(function(v) E.S.face_balloons = v end))
		sec:Switch("Face bubbles (yours & others)", E.S.face_bubbles == true, safe(function(v) E.S.face_bubbles = v end))
		sec:Switch("Face flames", E.S.face_flame == true, safe(function(v) E.S.face_flame = v end))
		sec:Switch("Rotate camera to target", E.S.face_camera == true, safe(function(v) E.S.face_camera = v end))
		sec:Slider("Yaw writes / sec", E.S.face_hz or 10, 1, 2, 30, "/s", safe(function(v)
			E.S.face_hz = v
		end))
		sec:Live(function()
			local face = E.S.face or {}
			return "Facing: " .. tostring(face.mode or "-") .. " | yaw writes " .. tostring(face.writes or 0)
		end)
	end },
	{ label = "Extras", build = function(sec)
		sec:Switch("Farm under balloons", E.S.farm_under_balloons == true, safe(function(v) E.S.farm_under_balloons = v end))
		sec:Switch("Farm under clouds", E.S.farm_under_clouds == true, safe(function(v) E.S.farm_under_clouds = v end))
		sec:Switch("Farm flames", E.S.farm_flames == true, safe(function(v) E.S.farm_flames = v end))
		sec:Switch("Stand on precise marks", E.S.mark_target ~= false, safe(function(v) E.S.mark_target = v end))
		sec:Switch("Collect digital tokens (stand under 2s)", E.S.collect_duped ~= false, safe(function(v) E.S.collect_duped = v end))
		sec:Live(function()
			return "Dig clicks sent: " .. tostring(E.S.dig and E.S.dig.clicks or 0)
		end)
	end },
})

if hybrid then
	local NECTAR_ITEMS = { "None", "Comforting", "Motivating", "Satisfying", "Refreshing", "Invigorating" }
	local PLANTERS = {
		"Plastic Planter", "Candy Planter", "Red Clay Planter", "Blue Clay Planter",
		"Tacky Planter", "Pesticide Planter", "Heat-Treated Planter",
		"Hydroponic Planter", "Petal Planter", "Plenty Planter",
		"Paper Planter", "Sticker Planter",
	}

	makeSection("Nectars", {
		{ label = "Automation", build = function(sec)
			nectarRow = sec:Switch("Enable nectar farm", E.S.nectar_farm == true, safe(function(v)
				E.setNectarFarm(v)
			end))
			_G.__lolcatNectarRow = nectarRow
			sec:Info("Hybrid input only. Pick planters below; nothing is placed until you do.")
			sec:Switch("Repeat / keep cycling", E.S.nectar_repeat ~= false, safe(function(v) E.S.nectar_repeat = v end))
			sec:Dropdown("Harvest when", { E.S.nectar_mode or "Growth %" }, { "Growth %", "Every X hours" }, false, safe(function(v)
				local name = type(v) == "table" and v[1] or v
				E.S.nectar_mode = (name == "Every X hours") and "Every X hours" or "Growth %"
			end))
			sec:Slider("Growth % threshold", E.S.nectar_collect_pct or 100, 5, 5, 100, "%", safe(function(v)
				E.S.nectar_collect_pct = v
			end))
			sec:Slider("Hours between collects", E.S.nectar_collect_every or 1, 1, 1, 4, "h", safe(function(v)
				E.S.nectar_collect_every = v
			end))
			sec:Switch("Fill extra planters (up to 3)", E.S.nectar_extra == true, safe(function(v) E.S.nectar_extra = v end))
			sec:Divider("Live")
			sec:Live(function() return "Status: " .. read(E.nectarStatus) end)
			sec:Live(function() return "Active planters: " .. read(E.nectarActive) end)
			sec:Live(function() return "Best pick: " .. read(E.nectarBest) end)
		end },
		{ label = "Priorities", build = function(sec)
			for index = 1, 5 do
				local slot = E.S.nectar_slots and E.S.nectar_slots[index] or "None"
				if slot == nil or slot == "" then slot = "None" end
				sec:Dropdown("Priority " .. index, { slot }, NECTAR_ITEMS, false, safe(function(v)
					local name = type(v) == "table" and v[1] or v
					if name then E.setNectarPriority(index, name) end
				end))
			end
			sec:Divider("Order")
			sec:Live(function()
				local parts = {}
				for index = 1, 5 do
					local name = E.S.nectar_slots and E.S.nectar_slots[index]
					parts[#parts + 1] = index .. "." .. tostring(name or "None")
				end
				return "Placing: " .. table.concat(parts, "  ")
			end)
		end },
		{ label = "Planters", build = function(sec)
			for _, name in ipairs(PLANTERS) do
				local on = E.S.nectar_planters and E.S.nectar_planters[name] == true
				sec:Switch("Use " .. name, on, safe(function(v)
					E.setPlanter(name, v)
				end))
			end
		end },
	})
end

local combat = makeSection("Combat", {
	{ label = "Bosses", build = function(sec)
		sec:Switch("Kill Coconut Crab", E.S.kill_crab == true, safe(function(v)
			E.S.kill_crab = v
			E.onCombatToggle(v)
		end))
		sec:Switch("Kill King Beetle", E.S.kill_beetle == true, safe(function(v)
			E.S.kill_beetle = v
			E.onCombatToggle(v)
		end))
		sec:Switch("Kill Tunnel Bear", E.S.kill_bear == true, safe(function(v)
			E.S.kill_bear = v
			E.onCombatToggle(v)
		end))
		sec:Switch("Kill Vicious Bee", E.S.kill_vicious == true, safe(function(v)
			E.S.kill_vicious = v
			E.onCombatToggle(v)
		end))
		sec:Switch("Kill Mondo Chick", E.S.kill_mondo == true, safe(function(v)
			E.S.kill_mondo = v
			E.onCombatToggle(v)
		end))
		sec:Switch("Collect Mondo Chick tokens", E.S.mondo_loot ~= false, safe(function(v)
			E.S.mondo_loot = v
		end))
		sec:Info("Coconut Crab tweens itself (hover fight). No need to change Travel mode.")
		sec:Divider("Respawn timers")
		sec:Live(function() return "King Beetle: " .. read(function() return E.bossTimer("King") end) end)
		sec:Live(function() return "Coconut Crab: " .. read(function() return E.bossTimer("Coconut") end) end)
		sec:Live(function() return "Tunnel Bear: " .. read(function() return E.bossTimer("Tunnel") end) end)
		sec:Live(function() return "Vicious Bee: " .. read(function() return E.bossTimer("Vicious") end) end)
		sec:Live(function() return "Mondo Chick: " .. read(function() return E.bossTimer("Mondo") end) end)
	end },
	{ label = "Hazards", build = function(sec)
		sec:Switch("Catch falling coconuts", E.S.catch_coconuts == true, safe(function(v) E.S.catch_coconuts = v end))
		sec:Switch("Catch star showers", E.S.catch_stars == true, safe(function(v) E.S.catch_stars = v end))
		sec:Switch("Farm active sprouts", E.S.farm_sprouts == true, safe(function(v) E.S.farm_sprouts = v end))
		sec:Switch("Auto-collect loot tokens", E.S.collect_tokens == true, safe(function(v) E.S.collect_tokens = v end))
		sec:Switch("Convert when a balloon is near", E.S.convert_balloon == true, safe(function(v) E.S.convert_balloon = v end))
	end },
})

local miscEntries = {}
pcall(function() miscEntries = E.miscList() end)
if type(miscEntries) ~= "table" then miscEntries = {} end

local misc = makeSection("Misc", {
	{ label = "Toys", build = function(sec)
		if #miscEntries == 0 then
			sec:Info("The engine did not report its toy list.")
		else
			for _, entry in ipairs(miscEntries) do
				local key = entry.key
				local on = E.S.misc and E.S.misc[key] == true
				sec:Switch(tostring(entry.label or key), on, safe(function(v)
					E.setMisc(key, v)
				end))
			end
		end
	end },
	{ label = "Cooldowns", build = function(sec)
		sec:Live(function() return "Last: " .. read(E.miscStatus) end)
		sec:Slider("Gap between toys", E.S.misc_gap or 12, 1, 3, 120, "s", safe(function(v)
			E.S.misc_gap = v
		end))
		sec:Divider("Ready")
		for _, entry in ipairs(miscEntries) do
			local key, label = entry.key, tostring(entry.label or entry.key)
			sec:Live(function() return label .. ": " .. read(function() return E.miscReady(key) end) end)
		end
		sec:Info("Hybrid fires each toy's own remote; Standard stands on it and presses E. The Coconut Dispenser waits until the Coconut Crab is down. Cooldowns last for the session - reloading the script clears them.")
	end },
})

makeSection("Hive", {
	{ label = "Detection", build = function(sec)
		sec:Button("Auto detect hive (instant)", safe(function() E.detectHive() end))
		sec:Button("Claim unclaimed hive", safe(function() E.claimHive() end))
		sec:Button("Fast pad sweep", safe(function() E.fastSweep() end))
		sec:Button("Set hive (manual pad)", safe(function() E.setHive() end))
		sec:Divider("Live")
		sec:Live(function() return "Assigned: " .. read(E.hiveName) end)
	end },
	{ label = "Actions", build = function(sec)
		sec:Button("Force return to hive now", safe(function() E.forceReturn() end))
		sec:Live(function() return "State: " .. read(E.execState) end)
	end },
})

local travelModes = {}
pcall(function() travelModes = E.travelModes() end)
if type(travelModes) ~= "table" or #travelModes == 0 then travelModes = { "Pathfinding" } end

makeSection("Movement", {
	{ label = "Locomotion", build = function(sec)
		forceSpd = sec:Slider("Force tween speed", E.S.force_tween or 1400, 1, 600, 3000, "", safe(function(v)
			E.S.force_tween = v
		end))
		sec:Button("Reset speeds", function()
			if forceSpd then forceSpd:Set(1400) end
		end)
	end },
	{ label = "Travel", build = function(sec)
		if #travelModes > 1 then
			sec:Dropdown("Travel mode", { E.travelMode and E.travelMode() or travelModes[1] }, travelModes, false, safe(function(v)
				E.setTravelMode(type(v) == "table" and v[1] or v)
			end))
		else
			sec:Info("Travel: " .. tostring(travelModes[1] or "Pathfinding") .. " - this build has one travel mode")
		end
		walkMethodRow = sec:Dropdown("Walk method", { E.walkMethod and E.walkMethod() or "Offsets" }, { "Offsets", "Keyboard" }, false, safe(function(v)
			E.setWalkMethod(type(v) == "table" and v[1] or v)
		end))
		_G.__lolcatWalkMethodSync = function(name)
			pcall(function() walkMethodRow:Set({ name }) end)
		end
		sec:Switch("Force WalkSpeed (may rubber-band)", E.S.speed_override == true, safe(function(v)
			E.S.speed_override = v and true or false
			if not v then
				E.setWalkSpeed(0)
				if E.stopSpeedWrite then E.stopSpeedWrite() end
			end
		end))
		sec:Slider("Walk speed override", E.S.walk_speed or 0, 1, 0, 100, "", safe(function(v)
			E.setWalkSpeed(v)
		end))
		sec:Info("Offsets walk at the game's own speed is the fastest, steady setting. Only raise the slider with Force WalkSpeed on.")
		sec:Live(function()
			return "Travel: " .. read(E.travelMode) .. " / " .. read(E.walkMethod)
		end)
	end },
	{ label = "World", build = function(sec)
		sec:Live(function() return "Locomotion: " .. read(E.movement) end)
	end },
})

if hybrid then
	local Nav = E.nav or _G.__lolcatNav or {}

	makeSection("Quests", {
		{ label = "Automation", build = function(sec)
			sec:Switch("Auto quests", E.S.quests_auto == true, safe(function(v)
				E.setQuests(v)
			end))
			sec:Dropdown("Quest mode", { E.S.quest_mode or "Farm + quests" }, { "Farm + quests", "Quests only" }, false, safe(function(v)
				E.S.quest_mode = type(v) == "table" and v[1] or v
				E.questPhase, E.questPhaseAt = "farm", tick()
			end))

			local chosen = E.questGiverList()
			if type(chosen) ~= "table" or #chosen == 0 then chosen = { "All enabled" } end
			local names = E.questNames()
			if type(names) ~= "table" or #names == 0 then names = { "All enabled" } end
			sec:Dropdown("Givers", chosen, names, true, safe(function(v)
				local map = {}
				for _, name in ipairs(v) do
					if name ~= "All enabled" then map[name] = true end
				end
				E.S.quest_givers = map
			end))

			sec:Switch("Farm the quest's field", E.S.quest_follow ~= false, safe(function(v) E.S.quest_follow = v and true or false end))
			sec:Switch("Pollen tasks", E.S.qk_pollen ~= false, safe(function(v) E.S.qk_pollen = v and true or false end))
			sec:Switch("Defeat tasks", E.S.qk_mobs ~= false, safe(function(v) E.S.qk_mobs = v and true or false end))
			sec:Switch("Puffshroom tasks", E.S.qk_puff ~= false, safe(function(v) E.S.qk_puff = v and true or false end))
			sec:Switch("Token tasks", E.S.qk_tokens ~= false, safe(function(v) E.S.qk_tokens = v and true or false end))
			sec:Switch("Quest bears", E.S.quest_bears ~= false, safe(function(v) E.S.quest_bears = v and true or false end))
			sec:Switch("Quest bees and others", E.S.quest_others == true, safe(function(v) E.S.quest_others = v and true or false end))
			sec:Slider("Check every", E.S.quest_check or 25, 5, 10, 120, "s", safe(function(v)
				E.S.quest_check = v
			end))
			sec:Switch("Bypass quest (no travel)", E.S.quest_bypass ~= false, safe(function(v) E.S.quest_bypass = v and true or false end))
		end },
		{ label = "Progress", build = function(sec)
			sec:Live(function()
				local list = E.questLog()
				if type(list) ~= "table" or #list == 0 then return "Quest: no quest held" end
				return "Quest: " .. tostring(Nav.questTrack or "none")
			end)
			sec:Live(function() return tostring(Nav.questTaskLine or "-") end)

			local function taskAt(index)
				local list = E.questLog()
				if type(list) ~= "table" or #list < 1 then return "-" end
				local entry = nil
				for _, candidate in ipairs(list) do
					if candidate.title == (Nav.questTrack or "") then entry = candidate break end
				end
				if not entry then entry = list[1] end
				if not entry then return "no active quest" end
				local tasks = type(entry.tasks) == "table" and entry.tasks or {}
				local task = tasks[index]
				if not task then return "" end

				local label
				if task.done then
					label = "done"
				elseif task.kind == "pollen" then
					label = "pollen " .. tostring(task.field or "?")
				elseif task.kind == "mobs" then
					label = "kill " .. tostring(task.mob or "?")
				elseif task.kind == "puff" then
					label = "puffshrooms"
				elseif task.kind == "tokens" then
					label = "tokens " .. tostring(task.field or "")
				elseif task.kind == "planters" then
					label = "planters"
				elseif task.kind == "nectar" then
					label = "nectar"
				else
					label = string.sub(tostring(task.text or ""), 1, 30)
				end
				if task.have and task.need then
					label = label .. " " .. tostring(task.have) .. "/" .. tostring(task.need)
				end
				return tostring(entry.quest or "") .. ": " .. label
			end

			for index = 1, 3 do
				sec:Live(function() return taskAt(index) end)
			end

			sec:Live(function()
				if E.S.quest_mode == "Quests only" then return "Cycle: quests only" end
				local phase = E.inQuestPhase() and "quests" or "farming"
				local left = math.max(0, math.floor((E.questPhaseAt or 0) - tick()))
				return "Cycle: " .. phase .. " - " .. math.floor(left / 60) .. "m " .. (left % 60) .. "s left"
			end)
			sec:Live(function() return "Last: " .. read(E.questLine) end)
			sec:Live(function() return read(E.questMode) end)
			sec:Button("Turn in + accept now", safe(function() E.questNow() end))
			sec:Info("Bypass on: the game's own quest remotes are fired from anywhere. Bypass off: the character travels to the giver first, with the Travel method selected, then fires them at the bear.")
		end },
	})
end

home:Select()

-- Live rows share one timer instead of one connection each.
local liveToken = {}
_G.XYNX_LIVE_TOKEN = liveToken
task.spawn(function()
	local frame = 0
	while _G.XYNX_LIVE_TOKEN == liveToken do
		frame = frame + 1
		local list = _G.XYNX_LIVE
		if type(list) == "table" then
			for _, item in ipairs(list) do
				if item.label and item.label.Parent then
					local ok, text = pcall(item.fn)
					item.label.Text = ok and tostring(text) or "-"
				end
			end
		end
		if frame % 4 == 0 then
			pcall(function() if farmRow then farmRow:Set(E.S.farm_on == true) end end)
			pcall(function() if nectarRow then nectarRow:Set(E.S.nectar_farm == true) end end)
		end
		task.wait(0.5)
	end
end)
