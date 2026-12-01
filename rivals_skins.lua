-- Rivals skin changer for LinusWare (experimental port).
-- Save as scripts/rivals_skins.lua in the LinusWare folder, then enable it.
-- Everything is done with the Instance API, since LinusWare has no memory API.
--
-- What a report from the game told us and what this build does about it:
--   * Modules/ViewModels/<Weapon> is one folder per weapon with a handful of
--     children, so there are no per-skin code modules to rename. The skin's
--     sounds and animations live in the weapon viewmodel module's tables, so
--     this build requires that module and copies the chosen skin's SoundId /
--     AnimationId onto the entries the game actually plays.
--   * The skin models hold no Sound objects, so swapping model children can
--     only change the look - the audio has to come from those config tables.
--   * Skins per weapon: Modules.ViewModels[Base<Weapon>] plus the public skin
--     list from the Rivals skin site, resolved to models in
--     Assets.ViewModels.<case folder>.<skin>.
-- RightShift toggles the window. Tools -> Probe module dumps the real shape of
-- the viewmodel module so the audio step can be finished if it misses.

if type(lw) ~= 'table' or type(lw.ui) ~= 'table' then
    warn('[RivalsSkins] LinusWare API not found.')
    return
end

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local StarterPlayer = game:GetService('StarterPlayer')
local MAX_OPTIONS = 64
local KEEP = 'Keep current'
local CATEGORIES = { 'Guns', 'Melee', 'Utility' }
local SITE_URL = 'https://martinikaws.github.io/rivals-skins/skin_icon_map.json'

local KNOWN_CATEGORY = {}
local function cat(list, name)
    for w in string.gmatch(list, '[^|]+') do
        KNOWN_CATEGORY[w] = name
    end
end

cat('Assault Rifle|Burst Rifle|Energy Rifle|Permafrost|Wildcat|Distortion|Gunblade|Paintball Gun|Flamethrower', 'Guns')
cat('Sniper|Bow|Crossbow', 'Guns')
cat('Shotgun|Shorty', 'Guns')
cat('Handgun|Energy Pistols|Revolver|Uzi|Spray|Flare Gun|Exogun|Slingshot|Warper|Daggers|Glass Cannon', 'Guns')
cat('Minigun|RPG|Grenade Launcher', 'Guns')
cat('Knife|Katana|Fists|Battle Axe|Maul|Chainsaw|Scythe|Spear|Trowel|Riot Shield', 'Melee')

local GUN_WORDS = { 'rifle', 'shotgun', 'sniper', 'pistol', 'revolver', 'minigun', 'launcher', 'smg', 'gun', 'bow', 'uzi', 'rpg', 'carbine' }
local MELEE_WORDS = { 'knife', 'sword', 'katana', 'scythe', 'spear', 'chainsaw', 'maul', 'axe', 'dagger', 'hammer', 'shield', 'fist', 'staff', 'halberd' }

local EFFECT_PATHS = {
    'Misc/MuzzleFlashes', 'Misc/SmokeClouds', 'Misc/BurningEffects',
    'Misc/MolotovExplosionEffects', 'Misc/FlamethrowerFlames',
    'Misc/FlamethrowerAirblasts', 'Misc/DeflectHitEffects',
    'Misc/DeflectActiveEffects', 'Misc/BlipEffects', 'Misc/ChainsawParticles',
    'Misc/WarHornEffects', 'Projectiles', 'Throwables',
}

local MODEL_ALIAS = {
    ['squid flare'] = 'Banana Flare',
    ['shuriken'] = 'Shurikens',
    ['candy bucket'] = 'Bucket Of Candy',
}

local S = {
    root = nil,
    weapons = {},
    skins = {},
    byWeapon = {},
    modelIndex = {},
    modelIndexNorm = {},
    cat = {},
    byCategory = { Guns = {}, Melee = {}, Utility = {} },
    unassigned = 0,
    unassignedSamples = {},
    unresolved = {},
    charms = {},
    finishers = {},
    enabled = true,
    codeOn = true,
    visible = true,
    applied = {},
    charmApplied = {},
    finisherApplied = {},
    status = 'starting',
    ready = false,
    rebuilds = 0,
    builtSignature = '',
    dropdowns = 0,
    statusLabels = {},
    refreshHooks = {},
    last = nil,
    siteAdded = 0,
    siteMissing = 0,
}

local win

local function safe(text, limit)
    limit = limit or 60
    local out = tostring(text or '')
    out = string.gsub(out, '[|\r\n]', ' ')
    if #out > limit then
        out = string.sub(out, 1, limit - 3) .. '...'
    end
    if #out == 0 then
        out = '-'
    end
    return out
end

local function log(text)
    print('[RivalsSkins] ' .. tostring(text))
end

local function setStatus(text)
    S.status = tostring(text)
    log(S.status)
    local shown = safe(S.status, 60)
    for i = 1, #S.statusLabels do
        pcall(function()
            S.statusLabels[i].Value = shown
        end)
    end
end

local function childOf(parent, name)
    if parent == nil then
        return nil
    end
    local ok, child = pcall(function()
        return parent:FindFirstChild(name)
    end)
    if ok then
        return child
    end
    return nil
end

local function normName(text)
    local out = string.lower(tostring(text or ''))
    out = string.gsub(out, '[^%w]', '')
    return out
end

local function classNameOf(value)
    local ok, class = pcall(function()
        return value.ClassName
    end)
    if ok and type(class) == 'string' then
        return class
    end
    return nil
end

local function resolve()
    local lp = Players.LocalPlayer
    if lp == nil then
        return nil
    end
    local scripts = childOf(lp, 'PlayerScripts')
    local assets = scripts and childOf(scripts, 'Assets')
    local modules = scripts and childOf(scripts, 'Modules')
    if assets == nil then
        local starter = StarterPlayer and childOf(StarterPlayer, 'StarterPlayerScripts')
        if starter ~= nil then
            scripts = starter
            assets = childOf(starter, 'Assets')
            modules = childOf(starter, 'Modules')
        end
    end
    local vms = assets and childOf(assets, 'ViewModels')
    local weapons = vms and childOf(vms, 'Weapons')
    if vms == nil or weapons == nil then
        return nil
    end
    return {
        scripts = scripts,
        assets = assets,
        viewmodels = vms,
        weapons = weapons,
        modules = modules,
        codeVms = modules and childOf(modules, 'ViewModels'),
    }
end

local function isWordChar(ch)
    if ch == '' then
        return false
    end
    return string.find(ch, '%w') ~= nil
end

local function wordIn(text, word)
    if #word == 0 then
        return false
    end
    local at = 1
    while at <= #text do
        local found = string.find(text, word, at, true)
        if found == nil then
            return false
        end
        local before = ''
        if found > 1 then
            before = string.sub(text, found - 1, found - 1)
        end
        local after = ''
        if found + #word <= #text then
            after = string.sub(text, found + #word, found + #word)
        end
        if not isWordChar(before) and not isWordChar(after) then
            return true
        end
        at = found + 1
    end
    return false
end

local function categoryOf(weapon)
    local known = KNOWN_CATEGORY[weapon]
    if known ~= nil then
        return known
    end
    local low = string.lower(tostring(weapon or ''))
    for i = 1, #GUN_WORDS do
        if string.find(low, GUN_WORDS[i], 1, true) ~= nil then
            return 'Guns'
        end
    end
    for i = 1, #MELEE_WORDS do
        if string.find(low, MELEE_WORDS[i], 1, true) ~= nil then
            return 'Melee'
        end
    end
    return 'Utility'
end

local function findModel(name)
    local key = string.lower(tostring(name or ''))
    local hit = S.modelIndex[key]
    if hit ~= nil then
        return hit
    end
    local alias = MODEL_ALIAS[key]
    if alias ~= nil then
        hit = S.modelIndex[string.lower(alias)]
        if hit ~= nil then
            return hit
        end
    end
    return S.modelIndexNorm[normName(alias or name)]
end

local function buildModelIndex(r)
    local index = {}
    local indexNorm = {}
    local okFolders, folders = pcall(function()
        return r.viewmodels:GetChildren()
    end)
    if not okFolders or type(folders) ~= 'table' then
        return index, indexNorm
    end
    for _, folder in ipairs(folders) do
        local fname = folder.Name
        if fname ~= 'Weapons' and fname ~= 'WIP' and fname ~= 'Unobtainable' then
            local okKids, kids = pcall(function()
                return folder:GetChildren()
            end)
            if okKids and type(kids) == 'table' then
                for _, obj in ipairs(kids) do
                    local lower = string.lower(obj.Name)
                    if index[lower] == nil then
                        index[lower] = { obj = obj, name = obj.Name, folder = fname }
                    end
                    local norm = normName(obj.Name)
                    if indexNorm[norm] == nil then
                        indexNorm[norm] = index[lower]
                    end
                end
            end
        end
    end
    return index, indexNorm
end

local function countSounds(inst)
    if inst == nil then
        return 0
    end
    local ok, kids = pcall(function()
        return inst:GetChildren()
    end)
    if not ok or type(kids) ~= 'table' then
        return 0
    end
    local n = 0
    for _, obj in ipairs(kids) do
        if obj.ClassName == 'Sound' then
            n = n + 1
        end
        local ok2, subs = pcall(function()
            return obj:GetChildren()
        end)
        if ok2 and type(subs) == 'table' then
            for _, sub in ipairs(subs) do
                if sub.ClassName == 'Sound' then
                    n = n + 1
                end
            end
        end
    end
    return n
end

-- The held viewmodel names, used to find out which skin the game is rendering.
local function heldNames()
    local out = {}
    local ws = game:GetService('Workspace')
    local vms = ws and childOf(ws, 'ViewModels')
    local fp = vms and childOf(vms, 'FirstPerson')
    if fp == nil then
        return out
    end
    local ok, kids = pcall(function()
        return fp:GetChildren()
    end)
    if not ok or type(kids) ~= 'table' then
        return out
    end
    for _, obj in ipairs(kids) do
        out[#out + 1] = obj.Name
        if #out >= 6 then
            break
        end
    end
    return out
end

-- The skin you have equipped, read from the held viewmodel's name
-- ("<part> - <weapon> - <skin>"), like the original changer does.
local function equippedSkin(weapon)
    local ws = game:GetService('Workspace')
    local vms = ws and childOf(ws, 'ViewModels')
    local fp = vms and childOf(vms, 'FirstPerson')
    if fp == nil then
        return nil
    end
    local ok, kids = pcall(function()
        return fp:GetChildren()
    end)
    if not ok or type(kids) ~= 'table' then
        return nil
    end
    local want = string.lower(weapon)
    for _, obj in ipairs(kids) do
        local name = obj.Name
        local parts = {}
        local start = 1
        while true do
            local a, b = string.find(name, ' - ', start, true)
            if a == nil then
                parts[#parts + 1] = string.sub(name, start)
                break
            end
            parts[#parts + 1] = string.sub(name, start, a - 1)
            start = b + 1
        end
        if #parts >= 2 then
            for i = 1, #parts do
                if string.lower(parts[i]) == want then
                    local cosmetic = parts[i + 1]
                    if cosmetic ~= nil and cosmetic ~= '' and string.lower(cosmetic) ~= want then
                        return cosmetic
                    end
                    return nil
                end
            end
        end
    end
    return nil
end

local function scan()
    local r = resolve()
    S.root = r
    S.weapons = {}
    S.skins = {}
    S.byWeapon = {}
    S.modelIndex = {}
    S.modelIndexNorm = {}
    S.cat = {}
    S.byCategory = { Guns = {}, Melee = {}, Utility = {} }
    S.unassigned = 0
    S.unassignedSamples = {}
    S.unresolved = {}
    if r == nil then
        return false
    end

    local okW, wlist = pcall(function()
        return r.weapons:GetChildren()
    end)
    if not okW or type(wlist) ~= 'table' then
        return false
    end

    local weapons = {}
    for _, obj in ipairs(wlist) do
        local n = obj.Name
        if n ~= 'Unobtainable' and n ~= 'WIP' then
            weapons[#weapons + 1] = n
        end
    end
    table.sort(weapons)

    local index, indexNorm = buildModelIndex(r)
    S.modelIndex = index
    S.modelIndexNorm = indexNorm

    local skins = {}
    local seen = {}
    local used = {}
    local samples = {}
    local unresolved = {}
    local codeVms = r.codeVms

    for wi = 1, #weapons do
        local weapon = weapons[wi]
        local lowWeapon = string.lower(weapon)
        local found = {}

        local folder = nil
        if codeVms ~= nil then
            folder = childOf(codeVms, 'Base' .. weapon)
            if folder == nil then
                folder = childOf(codeVms, weapon)
            end
        end
        if folder ~= nil then
            local okKids, kids = pcall(function()
                return folder:GetChildren()
            end)
            if okKids and type(kids) == 'table' then
                for _, obj in ipairs(kids) do
                    local hit = findModel(obj.Name)
                    if hit ~= nil then
                        found[hit.name] = hit
                    elseif obj.Name ~= weapon and #unresolved < 60 then
                        unresolved[#unresolved + 1] = obj.Name .. ' (' .. weapon .. ')'
                    end
                end
            end
        end

        for lname, hit in pairs(index) do
            if found[hit.name] == nil and wordIn(lname, lowWeapon) then
                found[hit.name] = hit
            end
        end

        local names = {}
        for name in pairs(found) do
            names[#names + 1] = name
        end
        table.sort(names)

        for i = 1, #names do
            local name = names[i]
            if name ~= weapon then
                local key = weapon .. '::' .. name
                if seen[key] == nil then
                    seen[key] = true
                    used[string.lower(name)] = true
                    local hit = found[name]
                    skins[#skins + 1] = { name = name, folder = hit.folder, obj = hit.obj, weapon = weapon }
                end
            end
        end
    end

    for lname, hit in pairs(index) do
        if used[lname] == nil then
            S.unassigned = S.unassigned + 1
            if #samples < 40 then
                samples[#samples + 1] = hit.name .. ' [' .. hit.folder .. ']'
            end
        end
    end

    table.sort(skins, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.weapon < b.weapon
    end)

    local byWeapon = {}
    for _, sk in ipairs(skins) do
        local group = byWeapon[sk.weapon]
        if group == nil then
            group = {}
            byWeapon[sk.weapon] = group
        end
        group[#group + 1] = sk
    end

    local cats = {}
    local byCategory = { Guns = {}, Melee = {}, Utility = {} }
    for _, weapon in ipairs(weapons) do
        local catName = categoryOf(weapon)
        cats[weapon] = catName
        local group = byCategory[catName]
        group[#group + 1] = weapon
    end

    S.weapons = weapons
    S.skins = skins
    S.byWeapon = byWeapon
    S.cat = cats
    S.byCategory = byCategory
    S.unassignedSamples = samples
    S.unresolved = unresolved
    return true
end

local function signature()
    return string.format('%d/%d', #S.weapons, #S.skins)
end

-- The public skin list (weapon -> skins) from the site the other changer uses.
-- The file is pretty printed, so a weapon is a key at the smallest indent and
-- each skin is a key one level deeper.
local function parseSiteList(text)
    local out = {}
    local baseIndent = nil
    local weapon = nil
    for line in string.gmatch(text, '[^\r\n]+') do
        local pad = string.match(line, '^(%s*)"[^"]+":%s*{%s*$')
        if pad ~= nil then
            local indent = #pad
            local name = string.match(line, '^%s*"([^"]+)":')
            if name ~= nil then
                if baseIndent == nil or indent < baseIndent then
                    baseIndent = indent
                end
                if indent == baseIndent then
                    weapon = name
                    if out[weapon] == nil then
                        out[weapon] = {}
                    end
                elseif weapon ~= nil then
                    out[weapon][#out[weapon] + 1] = name
                end
            end
        end
    end
    return out
end

local function mergeSiteList(text)
    local list = parseSiteList(text)
    local added = 0
    local missing = 0
    local known = {}
    for _, w in ipairs(S.weapons) do
        known[w] = true
    end
    for weapon, names in pairs(list) do
        if known[weapon] == true then
            local group = S.byWeapon[weapon]
            if group == nil then
                group = {}
                S.byWeapon[weapon] = group
            end
            local have = {}
            for _, sk in ipairs(group) do
                have[sk.name] = true
            end
            for i = 1, #names do
                local name = names[i]
                if name ~= 'Standard' and name ~= 'Default' and name ~= weapon and have[name] ~= true then
                    local hit = findModel(name)
                    if hit ~= nil then
                        have[name] = true
                        local entry = { name = hit.name, folder = hit.folder, obj = hit.obj, weapon = weapon }
                        group[#group + 1] = entry
                        S.skins[#S.skins + 1] = entry
                        added = added + 1
                    else
                        missing = missing + 1
                    end
                end
            end
            table.sort(group, function(a, b)
                return a.name < b.name
            end)
        end
    end
    S.siteAdded = added
    S.siteMissing = missing
    return added, missing
end

local function loadSiteList()
    local ok, body = pcall(function()
        return game:HttpGet(SITE_URL)
    end)
    if not ok or type(body) ~= 'string' or #body < 200 then
        return false, 0, 0
    end
    local okMerge, added, missing = pcall(mergeSiteList, body)
    if not okMerge then
        return false, 0, 0
    end
    return true, added, missing
end

local function scanCosmetics()
    local charms = {}
    local finishers = {}
    local r = S.root
    if r ~= nil then
        local cf = childOf(r.assets, 'Charms')
        if cf ~= nil then
            local ok, kids = pcall(function()
                return cf:GetChildren()
            end)
            if ok and type(kids) == 'table' then
                for _, obj in ipairs(kids) do
                    charms[#charms + 1] = obj.Name
                end
            end
        end
    end
    local modules = childOf(ReplicatedStorage, 'Modules')
    local ff = modules and childOf(modules, 'Finishers')
    if ff ~= nil then
        local ok, kids = pcall(function()
            return ff:GetChildren()
        end)
        if ok and type(kids) == 'table' then
            for _, obj in ipairs(kids) do
                finishers[#finishers + 1] = obj.Name
            end
        end
    end
    table.sort(charms)
    table.sort(finishers)
    S.charms = charms
    S.finishers = finishers
end

local function swapChildren(a, b)
    if a == nil or b == nil or a == b then
        return nil
    end
    local okA, ak = pcall(function()
        return a:GetChildren()
    end)
    local okB, bk = pcall(function()
        return b:GetChildren()
    end)
    if not okA or not okB or type(ak) ~= 'table' or type(bk) ~= 'table' then
        return nil
    end
    if #ak == 0 or #bk == 0 then
        return nil
    end
    local moves = {}
    local function move(child, from, to)
        local ok = pcall(function()
            child.Parent = to
        end)
        if not ok then
            return false
        end
        moves[#moves + 1] = { child = child, from = from, to = to }
        return true
    end
    for _, child in ipairs(ak) do
        if not move(child, a, b) then
            for i = #moves, 1, -1 do
                pcall(function()
                    moves[i].child.Parent = moves[i].from
                end)
            end
            return nil
        end
    end
    for _, child in ipairs(bk) do
        if not move(child, b, a) then
            for i = #moves, 1, -1 do
                pcall(function()
                    moves[i].child.Parent = moves[i].from
                end)
            end
            return nil
        end
    end
    return moves
end

local function undoMoves(moves)
    for i = #moves, 1, -1 do
        local m = moves[i]
        pcall(function()
            m.child.Parent = m.from
        end)
    end
end

local function renamePair(a, b)
    if a == nil or b == nil or a == b then
        return nil
    end
    local an = a.Name
    local bn = b.Name
    if an == bn then
        return nil
    end
    local okA = pcall(function()
        a.Name = bn
    end)
    if not okA then
        return nil
    end
    local okB = pcall(function()
        b.Name = an
    end)
    if not okB then
        pcall(function()
            a.Name = an
        end)
        return nil
    end
    return { a = a, b = b, an = an, bn = bn }
end

local function renameOne(inst, name)
    if inst == nil then
        return nil
    end
    local old = inst.Name
    if old == name then
        return nil
    end
    local ok = pcall(function()
        inst.Name = name
    end)
    if not ok then
        return nil
    end
    return { one = inst, old = old }
end

local function undoRename(rec)
    if rec.one ~= nil then
        pcall(function()
            rec.one.Name = rec.old
        end)
        return
    end
    pcall(function()
        rec.a.Name = rec.an
    end)
    pcall(function()
        rec.b.Name = rec.bn
    end)
end

local function undoAudio(list)
    if list == nil then
        return
    end
    for i = #list, 1, -1 do
        local a = list[i]
        pcall(function()
            a.inst[a.prop] = a.old
        end)
    end
end

local function restoreWeapon(weapon)
    local rec = S.applied[weapon]
    if rec == nil then
        return false
    end
    undoAudio(rec.audio)
    if rec.names ~= nil then
        for i = #rec.names, 1, -1 do
            undoRename(rec.names[i])
        end
    end
    undoMoves(rec.moves)
    S.applied[weapon] = nil
    return true
end

local function restoreCosmetic(kind, from)
    local map = S.charmApplied
    if kind == 'finisher' then
        map = S.finisherApplied
    end
    local rec = map[from]
    if rec == nil then
        return false
    end
    undoMoves(rec.moves)
    map[from] = nil
    return true
end

local function restoreAll()
    local weapons = {}
    for w in pairs(S.applied) do
        weapons[#weapons + 1] = w
    end
    for i = 1, #weapons do
        restoreWeapon(weapons[i])
    end
    for _, kind in ipairs({ 'charm', 'finisher' }) do
        local map = S.charmApplied
        if kind == 'finisher' then
            map = S.finisherApplied
        end
        local keys = {}
        for k in pairs(map) do
            keys[#keys + 1] = k
        end
        for i = 1, #keys do
            restoreCosmetic(kind, keys[i])
        end
    end
    setStatus('restored everything')
end

local function restoreCategory(catName)
    local restored = 0
    for i = 1, #S.weapons do
        local weapon = S.weapons[i]
        if S.applied[weapon] ~= nil and S.cat[weapon] == catName then
            if restoreWeapon(weapon) then
                restored = restored + 1
            end
        end
    end
    if restored == 0 then
        setStatus('nothing to restore in ' .. catName)
    else
        setStatus(string.format('restored %d in %s', restored, catName))
    end
end

local function codeFolder(weapon)
    local r = S.root
    local vms = r and r.codeVms
    if vms == nil then
        return nil
    end
    local folder = childOf(vms, 'Base' .. weapon)
    if folder == nil then
        folder = childOf(vms, weapon)
    end
    return folder
end

-- Put the skin's viewmodel module where the game looks up the code for the
-- name it currently renders (the equipped skin, or the weapon when none).
local function redirectCode(weapon, key, skinName, names)
    local folder = codeFolder(weapon)
    if folder == nil then
        return false, 'no code folder'
    end
    local defaultMod = childOf(folder, key)
    local skinMod = childOf(folder, skinName)
    if skinMod == nil then
        local hit = findModel(skinName)
        if hit ~= nil and hit.name ~= skinName then
            skinMod = childOf(folder, hit.name)
        end
    end
    if skinMod == nil then
        return false, 'no skin module'
    end
    if defaultMod ~= nil then
        local rec = renamePair(defaultMod, skinMod)
        if rec == nil then
            return false, 'rename refused'
        end
        names[#names + 1] = rec
        return true, 'swapped with ' .. key
    end
    local rec = renameOne(skinMod, key)
    if rec == nil then
        return false, 'rename refused'
    end
    names[#names + 1] = rec
    return true, 'skin module named ' .. key
end

local function effectFolder(path)
    local r = S.root
    local at = r and r.assets
    if at == nil then
        return nil
    end
    for part in string.gmatch(path, '[^/]+') do
        at = childOf(at, part)
        if at == nil then
            return nil
        end
    end
    return at
end

local function redirectEffects(key, skinName, names)
    local count = 0
    for i = 1, #EFFECT_PATHS do
        local folder = effectFolder(EFFECT_PATHS[i])
        if folder ~= nil then
            local rec = renamePair(childOf(folder, key), childOf(folder, skinName))
            if rec ~= nil then
                names[#names + 1] = rec
                count = count + 1
            end
        end
    end
    return count
end

-- The viewmodel modules of one weapon: each ModuleScript's required table.
local function requireTables(folder)
    local out = {}
    if folder == nil then
        return out
    end
    local ok, kids = pcall(function()
        return folder:GetChildren()
    end)
    if not ok or type(kids) ~= 'table' then
        return out
    end
    for _, obj in ipairs(kids) do
        if obj.ClassName == 'ModuleScript' then
            local okReq, value = pcall(require, obj)
            if okReq and type(value) == 'table' then
                out[#out + 1] = { name = obj.Name, value = value }
            end
        end
    end
    return out
end

local function collectAudio(value, depth, path, out, budget)
    if value == nil or depth > 4 or budget.n > 700 then
        return
    end
    local class = classNameOf(value)
    if class ~= nil then
        if class == 'Sound' then
            out[#out + 1] = { inst = value, prop = 'SoundId', path = path }
        elseif class == 'Animation' then
            out[#out + 1] = { inst = value, prop = 'AnimationId', path = path }
        end
        return
    end
    if type(value) ~= 'table' then
        return
    end
    for k, v in pairs(value) do
        budget.n = budget.n + 1
        if budget.n > 700 then
            return
        end
        collectAudio(v, depth + 1, path .. '.' .. tostring(k), out, budget)
    end
end

local function findTable(root, name, depth, budget)
    if type(root) ~= 'table' or depth > 3 or budget.n > 900 then
        return nil
    end
    local want = normName(name)
    for k, v in pairs(root) do
        budget.n = budget.n + 1
        if type(v) == 'table' and normName(k) == want then
            return v
        end
    end
    for _, v in pairs(root) do
        if type(v) == 'table' then
            local hit = findTable(v, name, depth + 1, budget)
            if hit ~= nil then
                return hit
            end
        end
    end
    return nil
end

-- Copy the chosen skin's sound and animation ids onto the config the game
-- actually plays, which is the one belonging to the name it renders.
local function applyAudio(weapon, key, skinName, rec)
    local folder = codeFolder(weapon)
    if folder == nil then
        return 0, { 'no code folder' }
    end
    local tables = requireTables(folder)
    if #tables == 0 then
        return 0, { 'no readable module in ' .. folder.Name }
    end
    local changed = 0
    local notes = {}
    for _, entry in ipairs(tables) do
        local skinCfg = findTable(entry.value, skinName, 0, { n = 0 })
        local baseCfg = findTable(entry.value, key, 0, { n = 0 })
        if skinCfg == nil then
            notes[#notes + 1] = entry.name .. ': no ' .. skinName
        elseif baseCfg == nil then
            notes[#notes + 1] = entry.name .. ': no ' .. key
        elseif skinCfg == baseCfg then
            notes[#notes + 1] = entry.name .. ': same config'
        else
            local skinAssets = {}
            collectAudio(skinCfg, 0, skinName, skinAssets, { n = 0 })
            local baseAssets = {}
            collectAudio(baseCfg, 0, key, baseAssets, { n = 0 })
            local pairsCount = math.min(#skinAssets, #baseAssets)
            for i = 1, pairsCount do
                local from = skinAssets[i]
                local to = baseAssets[i]
                if from.prop == to.prop and from.inst.ClassName == to.inst.ClassName then
                    local okOld, old = pcall(function()
                        return to.inst[to.prop]
                    end)
                    if okOld then
                        local okSet = pcall(function()
                            to.inst[to.prop] = from.inst[from.prop]
                        end)
                        if okSet then
                            rec.audio[#rec.audio + 1] = { inst = to.inst, prop = to.prop, old = old }
                            changed = changed + 1
                        end
                    end
                end
            end
            notes[#notes + 1] = string.format('%s: %d ids', entry.name, pairsCount)
        end
    end
    return changed, notes
end

local function applySkin(weapon, skinName)
    if not S.enabled then
        setStatus('enable the changer first')
        return
    end
    local group = S.byWeapon[weapon]
    if group == nil then
        setStatus('no skins for ' .. tostring(weapon))
        return
    end
    local entry = nil
    for _, sk in ipairs(group) do
        if sk.name == skinName then
            entry = sk
            break
        end
    end
    if entry == nil then
        setStatus('skin not found: ' .. tostring(skinName))
        return
    end

    local root = S.root
    if root == nil then
        setStatus('no root')
        return
    end

    local busy = {}
    for w, rec in pairs(S.applied) do
        if w ~= weapon and rec.skin == skinName then
            busy[#busy + 1] = w
        end
    end
    for i = 1, #busy do
        restoreWeapon(busy[i])
    end
    if S.applied[weapon] ~= nil then
        restoreWeapon(weapon)
    end

    -- the game renders the equipped skin's template, not the bare weapon
    local key = weapon
    local target = childOf(root.weapons, weapon)
    local held = equippedSkin(weapon)
    if held ~= nil and string.lower(held) ~= string.lower(weapon) then
        local hit = findModel(held)
        if hit ~= nil then
            target = hit.obj
            key = held
        end
    end
    if target == nil then
        setStatus('weapon template missing: ' .. tostring(weapon))
        return
    end
    if string.lower(key) == string.lower(skinName) then
        setStatus(weapon .. ' already shows ' .. skinName)
        return
    end

    local model = entry.obj
    local okParent, parented = pcall(function()
        return model.Parent ~= nil
    end)
    if not okParent or not parented then
        model = nil
    end
    if model == nil then
        local hit = findModel(skinName)
        model = hit and hit.obj or nil
    end
    if model == nil then
        setStatus(skinName .. ': model not loaded yet')
        return
    end
    if model == target then
        setStatus(weapon .. ' already shows ' .. skinName)
        return
    end

    local moves = swapChildren(target, model)
    if moves == nil then
        setStatus('swap refused: ' .. skinName)
        return
    end

    local names = {}
    local record = { skin = skinName, moves = moves, names = names, base = key, audio = {} }
    S.applied[weapon] = record

    local coded = false
    local note = 'off'
    local audioCount = 0
    local audioNotes = {}
    if S.codeOn then
        coded, note = redirectCode(weapon, key, skinName, names)
        audioCount, audioNotes = applyAudio(weapon, key, skinName, record)
    end
    local effects = redirectEffects(key, skinName, names)

    S.last = {
        weapon = weapon,
        skin = skinName,
        base = key,
        code = note,
        folder = codeFolder(weapon) ~= nil and codeFolder(weapon).Name or '?',
        audio = audioCount,
        audioNotes = audioNotes,
        effects = effects,
    }

    local extra = ''
    if audioCount > 0 then
        extra = extra .. string.format(' + %d audio ids', audioCount)
    end
    if effects > 0 then
        extra = extra .. string.format(' + %d effects', effects)
    end
    if coded then
        extra = extra .. ' + code'
    end
    setStatus(weapon .. ' -> ' .. skinName .. extra)
end

local function cosmeticFolder(kind)
    if kind == 'charm' then
        local r = S.root
        if r == nil then
            return nil
        end
        return childOf(r.assets, 'Charms')
    end
    local modules = childOf(ReplicatedStorage, 'Modules')
    if modules == nil then
        return nil
    end
    return childOf(modules, 'Finishers')
end

local function applyCosmetic(kind, from, to)
    local folder = cosmeticFolder(kind)
    if folder == nil then
        setStatus('no ' .. kind .. ' folder')
        return
    end
    if from == nil or to == nil or from == '' or to == '' then
        setStatus('type both ' .. kind .. ' names')
        return
    end
    local map = S.charmApplied
    if kind == 'finisher' then
        map = S.finisherApplied
    end
    if map[from] ~= nil then
        undoMoves(map[from].moves)
        map[from] = nil
    end
    if from == to then
        setStatus('restored ' .. from)
        return
    end
    local a = childOf(folder, from)
    local b = childOf(folder, to)
    if a == nil or b == nil then
        setStatus(kind .. ' model not found')
        return
    end
    local moves = swapChildren(a, b)
    if moves == nil then
        setStatus('swap refused')
        return
    end
    map[from] = { to = to, moves = moves }
    setStatus(from .. ' -> ' .. to .. ' (respawn)')
end

local function readBox(box, fallback)
    if box == nil then
        return fallback
    end
    local ok, value = pcall(function()
        return box.Value
    end)
    if ok and type(value) == 'string' then
        return value
    end
    return fallback
end

local function catalogText()
    local lines = { '=== Rivals skins ===' }
    for _, catName in ipairs(CATEGORIES) do
        local group = S.byCategory[catName] or {}
        lines[#lines + 1] = '--- ' .. catName .. ' ---'
        for _, weapon in ipairs(group) do
            local skins = S.byWeapon[weapon] or {}
            lines[#lines + 1] = string.format('%s (%d)', weapon, #skins)
            for _, sk in ipairs(skins) do
                lines[#lines + 1] = '  ' .. sk.name .. '  [' .. sk.folder .. ']'
            end
        end
    end
    lines[#lines + 1] = string.format('weapons=%d skins=%d unassigned=%d site+%d site-missing=%d', #S.weapons, #S.skins, S.unassigned, S.siteAdded, S.siteMissing)
    for i = 1, #S.unassignedSamples do
        lines[#lines + 1] = 'unassigned: ' .. S.unassignedSamples[i]
    end
    return table.concat(lines, string.char(10))
end

local function folderChildren(folder, limit)
    if folder == nil then
        return 'missing'
    end
    local ok, kids = pcall(function()
        return folder:GetChildren()
    end)
    if not ok or type(kids) ~= 'table' then
        return 'unreadable'
    end
    local out = {}
    for _, obj in ipairs(kids) do
        out[#out + 1] = obj.Name .. ' [' .. tostring(obj.ClassName) .. ']'
        if #out >= (limit or 8) then
            break
        end
    end
    if #out == 0 then
        return 'empty'
    end
    return table.concat(out, ', ')
end

local function reportText()
    local lines = { '=== RivalsSkins report ===' }
    local r = S.root
    if r == nil then
        lines[#lines + 1] = 'root: missing'
    else
        lines[#lines + 1] = 'root: ok'
        lines[#lines + 1] = 'code: ' .. (r.codeVms ~= nil and 'Modules/ViewModels ok' or 'Modules/ViewModels missing')
        local folder = codeFolder(S.weapons[1] or '')
        if folder ~= nil then
            lines[#lines + 1] = string.format('first code folder: %s (%d children)', folder.Name, select('#', folder:GetChildren()))
            lines[#lines + 1] = '  ' .. folderChildren(folder, 8)
        end
    end
    local held = heldNames()
    lines[#lines + 1] = 'held viewmodels: ' .. (#held > 0 and table.concat(held, ', ') or 'none')
    lines[#lines + 1] = string.format('weapons=%d skins=%d unresolved=%d site+%d site-missing=%d', #S.weapons, #S.skins, #S.unresolved, S.siteAdded, S.siteMissing)
    for i = 1, math.min(#S.unresolved, 25) do
        lines[#lines + 1] = 'no model for code entry: ' .. S.unresolved[i]
    end
    local last = S.last
    if last ~= nil then
        lines[#lines + 1] = string.format('last: %s -> %s (base %s)', last.weapon, last.skin, last.base)
        lines[#lines + 1] = string.format('code: %s [folder %s]', last.code, last.folder)
        lines[#lines + 1] = string.format('audio ids copied: %d, effects renamed: %d', last.audio or 0, last.effects or 0)
        local notes = last.audioNotes or {}
        for i = 1, math.min(#notes, 6) do
            lines[#lines + 1] = 'audio: ' .. notes[i]
        end
    end
    return table.concat(lines, string.char(10))
end

local function describeValue(value, depth, indent, lines, budget)
    if #lines > 380 or budget.n > 900 then
        return
    end
    local class = classNameOf(value)
    if class ~= nil and depth > 0 then
        local extra = ''
        if class == 'Sound' then
            extra = ' SoundId=' .. safe(tostring(value.SoundId), 50)
        elseif class == 'Animation' then
            extra = ' AnimationId=' .. safe(tostring(value.AnimationId), 50)
        end
        lines[#lines + 1] = indent .. class .. ' "' .. safe(tostring(value.Name or '?'), 40) .. '"' .. extra
        return
    end
    if type(value) ~= 'table' then
        return
    end
    for k, v in pairs(value) do
        budget.n = budget.n + 1
        if #lines > 380 then
            return
        end
        local childClass = classNameOf(v)
        if childClass ~= nil then
            local extra = ''
            if childClass == 'Sound' then
                extra = ' SoundId=' .. safe(tostring(v.SoundId), 50)
            elseif childClass == 'Animation' then
                extra = ' AnimationId=' .. safe(tostring(v.AnimationId), 50)
            end
            lines[#lines + 1] = indent .. tostring(k) .. ' -> ' .. childClass .. ' "' .. safe(tostring(v.Name or '?'), 40) .. '"' .. extra
        elseif type(v) == 'table' then
            lines[#lines + 1] = indent .. tostring(k) .. ' -> table'
            if depth < 3 then
                describeValue(v, depth + 1, indent .. '  ', lines, budget)
            end
        elseif type(v) == 'string' then
            lines[#lines + 1] = indent .. tostring(k) .. ' = "' .. safe(v, 50) .. '"'
        else
            lines[#lines + 1] = indent .. tostring(k) .. ' = ' .. tostring(v)
        end
    end
end

local function moduleDump()
    local weapon = (S.last and S.last.weapon) or S.weapons[1]
    local lines = { '=== ViewModels module dump: ' .. tostring(weapon) .. ' ===' }
    local folder = codeFolder(weapon or '')
    if folder == nil then
        lines[#lines + 1] = 'code folder: missing'
        return table.concat(lines, string.char(10))
    end
    lines[#lines + 1] = string.format('folder %s (%d children)', folder.Name, select('#', folder:GetChildren()))
    lines[#lines + 1] = '  ' .. folderChildren(folder, 12)
    local tables = requireTables(folder)
    lines[#lines + 1] = string.format('readable modules: %d', #tables)
    for _, entry in ipairs(tables) do
        lines[#lines + 1] = '--- module ' .. entry.name .. ' ---'
        describeValue(entry.value, 1, '  ', lines, { n = 0 })
    end
    return table.concat(lines, string.char(10))
end

local function copyModuleDump()
    local ok = pcall(setclipboard, moduleDump())
    if ok then
        setStatus('module dump copied - paste it in chat')
    else
        setStatus('copy failed')
    end
end

local function dumpCatalog()
    local ok = pcall(writefile, 'rivals_skins_catalog.txt', catalogText())
    if ok then
        setStatus('catalog saved to workspace file')
    else
        setStatus('catalog write failed')
    end
end

local function copyCatalog()
    local ok = pcall(setclipboard, catalogText())
    if ok then
        setStatus('catalog copied - paste it in chat')
    else
        setStatus('copy failed')
    end
end

local function copyReport()
    local ok = pcall(setclipboard, reportText())
    if ok then
        setStatus('report copied - paste it in chat')
    else
        setStatus('copy failed')
    end
end

local function dumpTree()
    local r = S.root
    if r == nil then
        setStatus('no root to dump')
        return
    end
    local lines = { '=== ViewModels ===' }
    local okF, folders = pcall(function()
        return r.viewmodels:GetChildren()
    end)
    if okF and type(folders) == 'table' then
        for _, folder in ipairs(folders) do
            lines[#lines + 1] = string.format('%s [%s]', folder.Name, folder.ClassName)
            local okK, kids = pcall(function()
                return folder:GetChildren()
            end)
            if okK and type(kids) == 'table' then
                for _, obj in ipairs(kids) do
                    lines[#lines + 1] = '  ' .. obj.Name .. ' [' .. obj.ClassName .. ']'
                end
            end
        end
    end
    lines[#lines + 1] = '=== Modules/ViewModels ==='
    if r.codeVms ~= nil then
        local okC, codeKids = pcall(function()
            return r.codeVms:GetChildren()
        end)
        if okC and type(codeKids) == 'table' then
            for _, folder in ipairs(codeKids) do
                local okK, kids = pcall(function()
                    return folder:GetChildren()
                end)
                local count = 0
                if okK and type(kids) == 'table' then
                    count = #kids
                end
                lines[#lines + 1] = string.format('%s [%s] (%d children)', folder.Name, folder.ClassName, count)
            end
        end
    else
        lines[#lines + 1] = 'missing'
    end
    local ok = pcall(writefile, 'rivals_skins_tree.txt', table.concat(lines, string.char(10)))
    if ok then
        setStatus('tree saved to workspace file')
    else
        setStatus('tree write failed')
    end
end

local function refreshAll()
    for i = 1, #S.refreshHooks do
        local ok, err = pcall(S.refreshHooks[i])
        if not ok then
            log('refresh error: ' .. tostring(err))
        end
    end
    local shown = safe(S.status, 60)
    for i = 1, #S.statusLabels do
        pcall(function()
            S.statusLabels[i].Value = shown
        end)
    end
end

local buildUI

local function rebuildUI()
    if win ~= nil then
        pcall(function()
            win:destroy()
        end)
    end
    buildUI()
end

buildUI = function()
    S.statusLabels = {}
    S.refreshHooks = {}
    S.dropdowns = 0
    S.ready = false

    win = lw.ui.window('Rivals Skins', { size = Vector2.new(760, 560) })

    for _, catName in ipairs(CATEGORIES) do
        local tab = win:tab(catName)
        local left = tab:section('Skins', 'left')
        local right = tab:section('Skins 2', 'right')

        local statusLabel = left:label(safe(S.status, 60))
        S.statusLabels[#S.statusLabels + 1] = statusLabel

        local countLabel = left:label('counting')
        S.refreshHooks[#S.refreshHooks + 1] = function()
            local group = S.byCategory[catName] or {}
            local total = 0
            for i = 1, #group do
                total = total + #(S.byWeapon[group[i]] or {})
            end
            countLabel.Value = safe(string.format('%d weapons, %d skins', #group, total), 60)
        end

        local group = S.byCategory[catName] or {}
        local half = math.ceil(#group / 2)

        local function addWeapons(sec, from, to)
            local shown = 0
            for i = from, to do
                local weapon = group[i]
                local skins = S.byWeapon[weapon] or {}
                if #skins == 0 then
                    sec:label(safe(weapon .. ': no skins', 55))
                else
                    shown = shown + 1
                    local perPage = MAX_OPTIONS - 1
                    local pages = math.ceil(#skins / perPage)
                    for page = 1, pages do
                        local base = (page - 1) * perPage
                        local choices = { KEEP }
                        for n = 1, perPage do
                            local sk = skins[base + n]
                            if sk == nil then
                                break
                            end
                            choices[#choices + 1] = safe(sk.name, 60)
                        end
                        local caption = weapon
                        if pages > 1 then
                            caption = string.format('%s %d/%d', weapon, page, pages)
                        end
                        S.dropdowns = S.dropdowns + 1
                        sec:dropdown(safe(caption, 60), choices, KEEP, function(_, index)
                            if not S.ready then
                                return
                            end
                            if type(index) ~= 'number' or index <= 1 then
                                return
                            end
                            local sk = skins[base + index - 1]
                            if sk == nil then
                                setStatus('nothing picked')
                                return
                            end
                            applySkin(weapon, sk.name)
                        end)
                    end
                end
            end
            return shown
        end

        local shown = addWeapons(left, 1, half)
        shown = shown + addWeapons(right, half + 1, #group)
        if shown == 0 then
            right:label('(no skins found)')
        end
        right:separator()
        right:button('Restore ' .. string.lower(catName), function()
            restoreCategory(catName)
        end)
    end

    local charmsTab = win:tab('Charms')
    local cl = charmsTab:section('Charms', 'left')
    local cr = charmsTab:section('Info', 'right')
    local charmFromBox = cl:textbox('Equipped', 'equipped charm name', function(text)
        S.charmFrom = text or ''
    end)
    local charmToBox = cl:textbox('Show as', 'charm to show', function(text)
        S.charmTo = text or ''
    end)
    cl:button('Apply charm', function()
        applyCosmetic('charm', readBox(charmFromBox, S.charmFrom), readBox(charmToBox, S.charmTo))
    end)
    cl:button('Restore charm', function()
        if S.charmFrom ~= nil and restoreCosmetic('charm', S.charmFrom) then
            setStatus('charm restored')
        else
            setStatus('nothing to restore')
        end
    end)
    cr:label(string.format('%d charms found', #S.charms))
    cr:label('Swaps the two models children.')

    local finishersTab = win:tab('Finishers')
    local fl = finishersTab:section('Finishers', 'left')
    local fr = finishersTab:section('Info', 'right')
    local finisherFromBox = fl:textbox('Equipped', 'equipped finisher name', function(text)
        S.finisherFrom = text or ''
    end)
    local finisherToBox = fl:textbox('Show as', 'finisher to show', function(text)
        S.finisherTo = text or ''
    end)
    fl:button('Apply finisher', function()
        applyCosmetic('finisher', readBox(finisherFromBox, S.finisherFrom), readBox(finisherToBox, S.finisherTo))
    end)
    fl:button('Restore finisher', function()
        if S.finisherFrom ~= nil and restoreCosmetic('finisher', S.finisherFrom) then
            setStatus('finisher restored')
        else
            setStatus('nothing to restore')
        end
    end)
    fr:label(string.format('%d finishers found', #S.finishers))
    fr:label('Swaps the two models children.')

    local toolsTab = win:tab('Tools')
    local tl = toolsTab:section('Changer', 'left')
    local tr = toolsTab:section('Scan', 'right')

    tl:toggle('Enabled', true, function(on)
        S.enabled = on
        if not on then
            restoreAll()
            setStatus('disabled - restored')
        else
            setStatus('enabled')
        end
    end)
    tl:toggle('Skin sounds and animations', true, function(on)
        S.codeOn = on
        if not on then
            restoreAll()
        end
        setStatus(on and 'audio on - re-pick the skin' or 'audio off - re-pick the skin')
    end)
    tl:keybind('Toggle window', Enum.KeyCode.RightShift, function()
        if S.visible then
            win:hide()
        else
            win:show()
        end
        S.visible = not S.visible
    end)
    tl:button('Restore all', restoreAll)

    local rootLabel = tr:label('root: ?')
    local codeLabel = tr:label('code: ?')
    local countsLabel = tr:label('scanning')
    local unassignedLabel = tr:label('0 unassigned')
    local toolsStatus = tr:label(safe(S.status, 60))
    S.statusLabels[#S.statusLabels + 1] = toolsStatus

    S.refreshHooks[#S.refreshHooks + 1] = function()
        if S.root ~= nil then
            rootLabel.Value = 'root: ViewModels found'
        else
            rootLabel.Value = 'root: missing'
        end
        if S.root ~= nil and S.root.codeVms ~= nil then
            codeLabel.Value = 'code: Modules/ViewModels found'
        else
            codeLabel.Value = 'code: Modules/ViewModels missing'
        end
        countsLabel.Value = safe(string.format('%d weapons, %d skins', #S.weapons, #S.skins), 60)
        unassignedLabel.Value = safe(string.format('%d not matched, website added %d, %d without model', S.unassigned, S.siteAdded, S.siteMissing), 60)
    end

    tr:button('Rescan', function()
        scan()
        scanCosmetics()
        if signature() ~= S.builtSignature and S.rebuilds < 2 then
            S.rebuilds = S.rebuilds + 1
            rebuildUI()
            return
        end
        refreshAll()
        setStatus(string.format('rescanned: %d weapons, %d skins', #S.weapons, #S.skins))
    end)
    tr:button('Web skin list', function()
        task.spawn(function()
            setStatus('reading the website skin list...')
            local ok, added, missing = loadSiteList()
            if not ok then
                setStatus('website list failed')
                return
            end
            if S.rebuilds < 2 then
                S.rebuilds = S.rebuilds + 1
                rebuildUI()
                return
            end
            refreshAll()
            setStatus(string.format('website list: +%d skins, %d without model', added, missing))
        end)
    end)
    tr:separator()
    tr:button('Copy report', copyReport)
    tr:button('Copy module dump', copyModuleDump)
    tr:button('Copy catalog', copyCatalog)
    tr:button('Save catalog', dumpCatalog)
    tr:button('Save tree', dumpTree)

    win:show()
    S.visible = true
    S.ready = true
    S.builtSignature = signature()
    refreshAll()
end

task.spawn(function()
    local waited = 0
    local last = nil
    local stable = 0
    while waited < 90 do
        local ok = scan()
        local sig = signature()
        if ok and sig == last and #S.weapons > 0 then
            stable = stable + 1
        else
            stable = 0
        end
        last = sig
        if stable >= 1 and (#S.weapons >= 4 or waited >= 45) then
            break
        end
        task.wait(1)
        waited = waited + 1
    end
    scan()
    scanCosmetics()
    if S.root ~= nil and #S.weapons > 0 then
        local okWeb, added, missing = loadSiteList()
        if okWeb then
            S.status = string.format('website list: +%d skins, %d without model.', added, missing)
        end
    end
    if S.root == nil then
        S.status = 'No ViewModels root yet. Join a match, then Rescan.'
    elseif #S.weapons == 0 then
        S.status = 'No weapons yet. Wait for the match, then Rescan.'
    else
        S.status = string.format('Ready: %d weapons, %d skins.', #S.weapons, #S.skins)
    end
    local ok, err = pcall(buildUI)
    if not ok then
        warn('[RivalsSkins] UI error: ' .. tostring(err))
    end
end)