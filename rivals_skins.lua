-- Rivals skin changer for LinusWare (experimental port).
-- Save as scripts/rivals_skins.lua in the LinusWare folder, then enable it.
-- The original rivals_shit.lua swaps the same ViewModel templates through raw
-- memory; this port does the same swap through the Instance API.
-- Every weapon (gun, melee or utility) gets its own dropdown listing all of
-- its skins. RightShift toggles this window while the LinusWare menu is open.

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

-- The weapon categories the game itself ships with (taken from the original
-- rivals_shit.lua), so a weapon is never guessed into the wrong tab.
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

local S = {
    root = nil,
    weapons = {},
    wset = {},
    skins = {},
    byWeapon = {},
    cat = {},
    byCategory = { Guns = {}, Melee = {}, Utility = {} },
    unassigned = 0,
    unassignedSamples = {},
    charms = {},
    finishers = {},
    enabled = true,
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

local function resolve()
    local lp = Players.LocalPlayer
    if lp == nil then
        return nil
    end
    local scripts = childOf(lp, 'PlayerScripts')
    local assets = scripts and childOf(scripts, 'Assets')
    if assets == nil then
        local starter = StarterPlayer and childOf(StarterPlayer, 'StarterPlayerScripts')
        scripts = starter
        assets = starter and childOf(starter, 'Assets')
    end
    local vms = assets and childOf(assets, 'ViewModels')
    local weapons = vms and childOf(vms, 'Weapons')
    if vms == nil or weapons == nil then
        return nil
    end
    return { scripts = scripts, assets = assets, viewmodels = vms, weapons = weapons }
end

local function isWordChar(ch)
    if ch == '' then
        return false
    end
    return string.find(ch, '%w') ~= nil
end

-- True when word appears in text as its own word, so 'Assault Rifle' matches
-- "Neon Assault Rifle" and "Assault Rifle Gold", but 'Bow' misses "Bowling".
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

local function scan()
    local r = resolve()
    S.root = r
    S.weapons = {}
    S.wset = {}
    S.skins = {}
    S.byWeapon = {}
    S.cat = {}
    S.byCategory = { Guns = {}, Melee = {}, Utility = {} }
    S.unassigned = 0
    S.unassignedSamples = {}
    if r == nil then
        return false
    end

    local weapons = {}
    local wset = {}

    local okList, list = pcall(function()
        return r.weapons:GetChildren()
    end)
    if not okList or type(list) ~= 'table' then
        return false
    end
    for _, obj in ipairs(list) do
        if obj.Name ~= 'Unobtainable' and obj.Name ~= 'WIP' then
            weapons[#weapons + 1] = obj.Name
            wset[obj.Name] = true
        end
    end
    table.sort(weapons)

    -- longest weapon name first, so 'Assault Rifle' wins over 'Rifle'
    local order = {}
    for i = 1, #weapons do
        order[i] = weapons[i]
    end
    table.sort(order, function(a, b)
        if #a ~= #b then
            return #a > #b
        end
        return a < b
    end)

    local skins = {}
    local seen = {}
    local samples = {}

    local function addSkin(obj, folderName, containerName)
        local name = obj.Name
        local weapon = nil
        if wset[folderName] then
            weapon = folderName
        elseif containerName ~= nil and wset[containerName] then
            weapon = containerName
        else
            local low = string.lower(name)
            for i = 1, #order do
                local w = order[i]
                if wordIn(low, string.lower(w)) then
                    weapon = w
                    break
                end
            end
        end
        if weapon == nil then
            S.unassigned = S.unassigned + 1
            if #samples < 40 then
                samples[#samples + 1] = name .. ' [' .. folderName .. ']'
            end
            return
        end
        local key = weapon .. '::' .. name
        if seen[key] == nil then
            seen[key] = true
            skins[#skins + 1] = { name = name, folder = folderName, obj = obj, weapon = weapon }
        end
    end

    local okFolders, folders = pcall(function()
        return r.viewmodels:GetChildren()
    end)
    if not okFolders or type(folders) ~= 'table' then
        return false
    end

    for _, folder in ipairs(folders) do
        local fname = folder.Name
        if fname ~= 'Weapons' and fname ~= 'WIP' and fname ~= 'Unobtainable' then
            local okKids, kids = pcall(function()
                return folder:GetChildren()
            end)
            if okKids and type(kids) == 'table' then
                for _, obj in ipairs(kids) do
                    local nested = (not wset[fname]) and wset[obj.Name] and obj.ClassName == 'Folder'
                    if nested then
                        local okSub, subs = pcall(function()
                            return obj:GetChildren()
                        end)
                        if okSub and type(subs) == 'table' then
                            for _, sub in ipairs(subs) do
                                addSkin(sub, fname, obj.Name)
                            end
                        end
                    else
                        addSkin(obj, fname, nil)
                    end
                end
            end
        end
    end

    table.sort(skins, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        end
        local x = a.folder == a.weapon and 1 or 0
        local y = b.folder == b.weapon and 1 or 0
        return x > y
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
    S.wset = wset
    S.skins = skins
    S.byWeapon = byWeapon
    S.cat = cats
    S.byCategory = byCategory
    S.unassignedSamples = samples
    return true
end

local function signature()
    return string.format('%d/%d', #S.weapons, #S.skins)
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
    local ak = a:GetChildren()
    local bk = b:GetChildren()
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

local function restoreWeapon(weapon)
    local rec = S.applied[weapon]
    if rec == nil then
        return false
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
    local target = root and childOf(root.weapons, weapon)
    if target == nil then
        setStatus('weapon template missing: ' .. tostring(weapon))
        return
    end
    if S.applied[weapon] ~= nil then
        restoreWeapon(weapon)
    end
    local moves = swapChildren(target, entry.obj)
    if moves == nil then
        setStatus('swap refused: ' .. skinName)
        return
    end
    S.applied[weapon] = { skin = skinName, moves = moves }
    setStatus(weapon .. ' -> ' .. skinName .. ' (respawn or re-equip)')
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
    lines[#lines + 1] = string.format('weapons=%d skins=%d unassigned=%d charms=%d finishers=%d', #S.weapons, #S.skins, S.unassigned, #S.charms, #S.finishers)
    for i = 1, #S.unassignedSamples do
        lines[#lines + 1] = 'unassigned: ' .. S.unassignedSamples[i]
    end
    return table.concat(lines, string.char(10))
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

local function dumpTree()
    local r = S.root
    if r == nil then
        setStatus('no root to dump')
        return
    end
    local lines = { '=== ViewModels ===' }
    for _, folder in ipairs(r.viewmodels:GetChildren()) do
        lines[#lines + 1] = string.format('%s [%s]', folder.Name, folder.ClassName)
        for _, obj in ipairs(folder:GetChildren()) do
            lines[#lines + 1] = '  ' .. obj.Name .. ' [' .. obj.ClassName .. ']'
        end
    end
    local ok = pcall(writefile, 'rivals_skins_tree.txt', table.concat(lines, string.char(10)))
    if ok then
        setStatus('tree saved to workspace file')
    else
        setStatus('tree write failed')
    end
end

local function probeFunctions()
    task.spawn(function()
        local ok, list = pcall(function()
            return lw.functions('Skin', 'ViewModel')
        end)
        if not ok or type(list) ~= 'table' then
            setStatus('function probe failed')
            return
        end
        local lines = {}
        for i = 1, math.min(#list, 200) do
            local f = list[i]
            lines[#lines + 1] = string.format('%s | %s', tostring(f.name), tostring(f.source))
        end
        pcall(writefile, 'rivals_skins_functions.txt', table.concat(lines, string.char(10)))
        setStatus(string.format('probe: %d functions saved', #list))
    end)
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

    win = lw.ui.window('Rivals Skins', { size = Vector2.new(680, 560) })

    for _, catName in ipairs(CATEGORIES) do
        local tab = win:tab(catName)
        local left = tab:section('Skins', 'left')
        local right = tab:section('Info', 'right')

        local countLabel = right:label('counting')
        S.refreshHooks[#S.refreshHooks + 1] = function()
            local group = S.byCategory[catName] or {}
            local total = 0
            for i = 1, #group do
                total = total + #(S.byWeapon[group[i]] or {})
            end
            countLabel.Value = safe(string.format('%d weapons, %d skins', #group, total), 60)
        end

        local group = S.byCategory[catName] or {}
        local shown = 0

        for i = 1, #group do
            local weapon = group[i]
            local skins = S.byWeapon[weapon] or {}
            if #skins == 0 then
                left:label(safe(weapon .. ': no skins found', 60))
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
                    left:dropdown(safe(caption, 60), choices, KEEP, function(_, index)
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

        if shown == 0 then
            left:label('No skins in this group yet.')
        end

        right:separator()
        local statusLabel = right:label(safe(S.status, 60))
        S.statusLabels[#S.statusLabels + 1] = statusLabel
        right:separator()
        right:button('Restore ' .. string.lower(catName), function()
            restoreCategory(catName)
        end)
        right:button('Restore all', restoreAll)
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
    local charmStatus = cr:label(safe(S.status, 60))
    S.statusLabels[#S.statusLabels + 1] = charmStatus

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
    local finisherStatus = fr:label(safe(S.status, 60))
    S.statusLabels[#S.statusLabels + 1] = finisherStatus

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
    local countsLabel = tr:label('scanning')
    local unassignedLabel = tr:label('0 unassigned')
    S.refreshHooks[#S.refreshHooks + 1] = function()
        if S.root ~= nil then
            rootLabel.Value = 'root: ViewModels found'
        else
            rootLabel.Value = 'root: missing'
        end
        countsLabel.Value = safe(string.format('%d weapons, %d skins', #S.weapons, #S.skins), 60)
        unassignedLabel.Value = safe(string.format('%d skins not matched to a weapon', S.unassigned), 60)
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
    tr:separator()
    tr:button('Copy catalog', copyCatalog)
    tr:button('Save catalog', dumpCatalog)
    tr:button('Save tree', dumpTree)
    tr:button('Probe functions', probeFunctions)

    local toolsStatus = tr:label(safe(S.status, 60))
    S.statusLabels[#S.statusLabels + 1] = toolsStatus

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