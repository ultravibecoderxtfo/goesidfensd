-- Rivals skin changer for LinusWare (experimental port).
-- Save as scripts/rivals_skins.lua in the LinusWare folder, then enable it.
-- The original rivals_shit.lua is built on memory_read/memory_write and raw
-- offsets, which LinusWare does not expose. This port instead swaps the
-- children of the game's ViewModel templates through the Instance API.
-- Every weapon - gun, melee or utility - gets its own dropdown listing all of
-- its skins, grouped into Guns / Melee / Utility / Other tabs.
-- RightShift toggles this window while the LinusWare menu is open.

if type(lw) ~= 'table' or type(lw.ui) ~= 'table' then
    warn('[RivalsSkins] LinusWare API not found.')
    return
end

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local StarterPlayer = game:GetService('StarterPlayer')

local MAX_OPTIONS = 64
local KEEP = 'Keep current'
local CATEGORIES = { 'Guns', 'Melee', 'Utility', 'Other' }

-- Name keywords used to sort a weapon into a tab. Anything that matches
-- nothing lands in Other, so no weapon or skin is ever hidden.
local KEYWORDS = {
    Guns = {
        'rifle', 'smg', 'shotgun', 'sniper', 'pistol', 'revolver', 'lmg',
        'machine', 'carbine', 'dmr', 'bow', 'launcher', 'minigun', 'musket',
        'railgun', 'blaster', 'tommy', 'vector', 'scout', 'magnum', 'deagle',
        'm4', 'mp5', 'uzi', 'awp', 'gun', 'semi', 'burst', 'auto', 'nailgun',
        'bazooka', 'rpg', 'cannon', 'flame',
    },
    Melee = {
        'knife', 'sword', 'katana', 'scythe', 'axe', 'hammer', 'bat', 'club',
        'mace', 'dagger', 'spear', 'lance', 'glaive', 'fist', 'gauntlet',
        'wrench', 'crowbar', 'shovel', 'pickaxe', 'blade', 'saber', 'rapier',
        'machete', 'sickle', 'staff', 'trident', 'halberd', 'cleaver', 'pan',
        'shuriken', 'chakram', 'knuckle',
    },
    Utility = {
        'grenade', 'molotov', 'medkit', 'bandage', 'flash', 'smoke', 'frag',
        'bomb', 'trap', 'turret', 'drone', 'beacon', 'stim', 'ammo', 'kit',
        'potion', 'bottle', 'flare', 'shield', 'deployable', 'spawner',
    },
}

local S = {
    root = nil,
    weapons = {},
    wset = {},
    skins = {},
    byWeapon = {},
    cat = {},
    byCategory = { Guns = {}, Melee = {}, Utility = {}, Other = {} },
    unassigned = 0,
    charms = {},
    finishers = {},
    enabled = true,
    visible = true,
    applied = {},
    charmApplied = {},
    finisherApplied = {},
    status = 'starting',
    ready = false,
    rebuilt = false,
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

local function categoryOf(weapon)
    local low = string.lower(tostring(weapon or ''))
    for _, catName in ipairs({ 'Utility', 'Melee', 'Guns' }) do
        local words = KEYWORDS[catName]
        for i = 1, #words do
            if string.find(low, words[i], 1, true) ~= nil then
                return catName
            end
        end
    end
    return 'Other'
end

local function inferWeapon(skinName, folderName, wset)
    if wset[folderName] then
        return folderName
    end
    local best = nil
    for weapon in pairs(wset) do
        if string.sub(skinName, 1, #weapon) == weapon then
            if best == nil or #weapon > #best then
                best = weapon
            end
        end
    end
    return best
end

local function scan()
    local r = resolve()
    S.root = r
    S.weapons = {}
    S.wset = {}
    S.skins = {}
    S.byWeapon = {}
    S.cat = {}
    S.byCategory = { Guns = {}, Melee = {}, Utility = {}, Other = {} }
    S.unassigned = 0
    if r == nil then
        return false
    end

    local weapons = {}
    local wset = {}

    for _, obj in ipairs(r.weapons:GetChildren()) do
        if obj.Name ~= 'Unobtainable' and obj.Name ~= 'WIP' then
            weapons[#weapons + 1] = obj.Name
            wset[obj.Name] = true
        end
    end
    table.sort(weapons)

    local skins = {}
    local seen = {}

    for _, folder in ipairs(r.viewmodels:GetChildren()) do
        local fname = folder.Name
        if fname ~= 'Weapons' and fname ~= 'WIP' and fname ~= 'Unobtainable' then
            for _, obj in ipairs(folder:GetChildren()) do
                local name = obj.Name
                if not seen[name] then
                    local weapon = inferWeapon(name, fname, wset)
                    if weapon == nil then
                        S.unassigned = S.unassigned + 1
                    else
                        seen[name] = true
                        skins[#skins + 1] = { name = name, folder = fname, obj = obj, weapon = weapon }
                    end
                end
            end
        end
    end

    table.sort(skins, function(a, b)
        return a.name < b.name
    end)

    local byWeapon = {}
    for _, sk in ipairs(skins) do
        local list = byWeapon[sk.weapon]
        if list == nil then
            list = {}
            byWeapon[sk.weapon] = list
        end
        list[#list + 1] = sk
    end

    local cat = {}
    local byCategory = { Guns = {}, Melee = {}, Utility = {}, Other = {} }
    for _, weapon in ipairs(weapons) do
        local catName = categoryOf(weapon)
        cat[weapon] = catName
        local group = byCategory[catName]
        group[#group + 1] = weapon
    end

    S.weapons = weapons
    S.wset = wset
    S.skins = skins
    S.byWeapon = byWeapon
    S.cat = cat
    S.byCategory = byCategory
    return true
end

local function scanCosmetics()
    local charms = {}
    local finishers = {}
    local r = S.root
    if r ~= nil then
        local cf = childOf(r.assets, 'Charms')
        if cf ~= nil then
            for _, obj in ipairs(cf:GetChildren()) do
                charms[#charms + 1] = obj.Name
            end
        end
    end
    local modules = childOf(ReplicatedStorage, 'Modules')
    local ff = modules and childOf(modules, 'Finishers')
    if ff ~= nil then
        for _, obj in ipairs(ff:GetChildren()) do
            finishers[#finishers + 1] = obj.Name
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
    local list = S.byWeapon[weapon]
    if list == nil then
        setStatus('no skins for ' .. tostring(weapon))
        return
    end
    local entry = nil
    for _, sk in ipairs(list) do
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

local function dumpCatalog()
    local lines = { '=== Rivals skins ===' }
    for _, catName in ipairs(CATEGORIES) do
        local group = S.byCategory[catName] or {}
        lines[#lines + 1] = ('--- ' .. catName .. ' ---')
        for _, weapon in ipairs(group) do
            local list = S.byWeapon[weapon] or {}
            lines[#lines + 1] = string.format('%s (%d)', weapon, #list)
            for _, sk in ipairs(list) do
                lines[#lines + 1] = '  ' .. sk.name
            end
        end
    end
    lines[#lines + 1] = string.format('weapons=%d skins=%d unassigned=%d charms=%d finishers=%d', #S.weapons, #S.skins, S.unassigned, #S.charms, #S.finishers)
    local ok = pcall(writefile, 'rivals_skins_catalog.txt', table.concat(lines, string.char(10)))
    if ok then
        setStatus('catalog saved to workspace file')
    else
        setStatus('catalog write failed')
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
    if S.rebuilt then
        return false
    end
    S.rebuilt = true
    if win ~= nil then
        pcall(function()
            win:destroy()
        end)
    end
    buildUI()
    return true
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
        local status = right:label(safe(S.status, 60))
        S.statusLabels[#S.statusLabels + 1] = status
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
        if S.dropdowns == 0 and #S.weapons > 0 then
            if rebuildUI() then
                return
            end
        end
        refreshAll()
        setStatus(string.format('rescanned: %d weapons, %d skins', #S.weapons, #S.skins))
    end)
    tr:separator()
    tr:button('Save catalog', dumpCatalog)
    tr:button('Save tree', dumpTree)
    tr:button('Probe functions', probeFunctions)

    local toolsStatus = tr:label(safe(S.status, 60))
    S.statusLabels[#S.statusLabels + 1] = toolsStatus

    win:show()
    S.visible = true
    S.ready = true
    refreshAll()
end

task.spawn(function()
    local waited = 0
    while waited < 120 do
        if resolve() ~= nil then
            break
        end
        task.wait(0.5)
        waited = waited + 0.5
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