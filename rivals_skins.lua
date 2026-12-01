-- Rivals skin changer for LinusWare (experimental port).
-- Save as scripts/rivals_skins.lua in the LinusWare folder, then enable it.
-- The original rivals_shit.lua is built on memory_read/memory_write and raw
-- offsets, which LinusWare does not expose. This port instead swaps the
-- children of the game's ViewModel templates through the Instance API.
-- RightShift toggles this window while the LinusWare menu is open.

if type(lw) ~= 'table' or type(lw.ui) ~= 'table' then
    warn('[RivalsSkins] LinusWare API not found.')
    return
end

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local StarterPlayer = game:GetService('StarterPlayer')
local ROWS = 6

local S = {
    root = nil,
    weapons = {},
    wset = {},
    skins = {},
    byWeapon = {},
    unassigned = 0,
    charms = {},
    finishers = {},
    weapon = nil,
    page = 1,
    query = '',
    enabled = true,
    visible = true,
    applied = {},
    charmApplied = {},
    finisherApplied = {},
    status = 'starting',
}

local win, statusLabel, countLabel, rootLabel, pageLabel, queryBox
local charmFromBox, charmToBox, finisherFromBox, finisherToBox
local rowLabels = {}
local rowButtons = {}

local function fit(text, limit)
    text = tostring(text or '')
    limit = limit or 64
    if #text > limit then
        return string.sub(text, 1, limit - 3) .. '...'
    end
    return text
end

local function log(text)
    print('[RivalsSkins] ' .. tostring(text))
end

local function setStatus(text)
    S.status = tostring(text)
    log(S.status)
    if statusLabel ~= nil then
        statusLabel.Value = fit(S.status)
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
    S.weapons = weapons
    S.wset = wset
    S.skins = skins
    S.byWeapon = byWeapon
    if S.weapon == nil then
        S.weapon = weapons[1]
    end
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

local function options(list)
    local out = {}
    for i = 1, math.min(#list, 64) do
        out[i] = list[i]
    end
    if #out == 0 then
        out[1] = '(none)'
    end
    return out
end

local function currentList()
    return S.byWeapon[S.weapon] or {}
end

local function refreshRows()
    if rowLabels[1] == nil then
        return
    end
    local list = currentList()
    local pages = math.max(1, math.ceil(#list / ROWS))
    if S.page > pages then
        S.page = pages
    end
    if S.page < 1 then
        S.page = 1
    end
    for i = 1, ROWS do
        local sk = list[(S.page - 1) * ROWS + i]
        if rowLabels[i] ~= nil then
            rowLabels[i].Value = sk and fit(sk.name, 58) or '-'
        end
    end
    if pageLabel ~= nil then
        pageLabel.Value = fit(string.format('%d/%d (%d)', S.page, pages, #list))
    end
end

local function refreshAll()
    if countLabel ~= nil then
        countLabel.Value = fit(string.format('%d weapons, %d skins', #S.weapons, #S.skins))
    end
    if rootLabel ~= nil then
        rootLabel.Value = fit(S.root ~= nil and 'root: ViewModels found' or 'root: missing')
    end
    if statusLabel ~= nil then
        statusLabel.Value = fit(S.status)
    end
    refreshRows()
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

local function applyQuery()
    local text = S.query
    if queryBox ~= nil then
        local ok, value = pcall(function()
            return queryBox.Value
        end)
        if ok and type(value) == 'string' and #value > 0 then
            text = value
        end
    end
    text = tostring(text or '')
    if #text == 0 then
        setStatus('type a skin name')
        return
    end
    local needle = string.lower(text)
    local exact = nil
    local partial = nil
    for _, sk in ipairs(S.skins) do
        local low = string.lower(sk.name)
        if low == needle then
            exact = sk
            break
        end
        if partial == nil and string.find(low, needle, 1, true) ~= nil then
            partial = sk
        end
    end
    local pick = exact or partial
    if pick == nil then
        setStatus('no skin matches ' .. text)
        return
    end
    S.weapon = pick.weapon
    S.page = 1
    refreshRows()
    applySkin(pick.weapon, pick.name)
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

local function applyCharm()
    applyCosmetic('charm', readBox(charmFromBox, S.charmFrom), readBox(charmToBox, S.charmTo))
end

local function applyFinisher()
    applyCosmetic('finisher', readBox(finisherFromBox, S.finisherFrom), readBox(finisherToBox, S.finisherTo))
end

local function dumpCatalog()
    local lines = { '=== Rivals skins ===' }
    for _, w in ipairs(S.weapons) do
        local list = S.byWeapon[w] or {}
        lines[#lines + 1] = string.format('%s (%d)', w, #list)
        for _, sk in ipairs(list) do
            lines[#lines + 1] = '  ' .. sk.name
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

local function buildUI()
    win = lw.ui.window('Rivals Skins', { size = Vector2.new(620, 500) })
    local skinsTab = win:tab('Skins')
    local left = skinsTab:section('Apply', 'left')
    local right = skinsTab:section('Status', 'right')

    left:toggle('Enabled', true, function(on)
        S.enabled = on
        if not on then
            restoreAll()
            setStatus('disabled - restored')
        else
            setStatus('enabled')
        end
    end)

    left:dropdown('Weapon', options(S.weapons), S.weapon or '(none)', function(name)
        if name == '(none)' then
            return
        end
        S.weapon = name
        S.page = 1
        refreshRows()
        setStatus('weapon: ' .. name)
    end)

    queryBox = left:textbox('Skin', 'name or part of it', function(text)
        S.query = text or ''
    end)
    left:button('Apply typed', applyQuery)
    left:button('< Prev', function()
        if S.page > 1 then
            S.page = S.page - 1
            refreshRows()
        end
    end)
    left:button('Next >', function()
        local pages = math.max(1, math.ceil(#currentList() / ROWS))
        if S.page < pages then
            S.page = S.page + 1
            refreshRows()
        end
    end)
    pageLabel = left:label('1/1')

    for i = 1, ROWS do
        rowLabels[i] = left:label('-')
        local idx = i
        rowButtons[i] = left:button('Use ' .. i, function()
            local list = currentList()
            local sk = list[(S.page - 1) * ROWS + idx]
            if sk == nil then
                setStatus('empty row')
            else
                applySkin(sk.weapon, sk.name)
            end
        end)
    end

    countLabel = right:label('scanning')
    rootLabel = right:label('root: ?')
    statusLabel = right:label('starting')
    right:separator()
    right:button('Rescan', function()
        scan()
        scanCosmetics()
        refreshAll()
        setStatus('rescanned')
    end)
    right:button('Restore weapon', function()
        if S.weapon ~= nil and restoreWeapon(S.weapon) then
            setStatus('restored ' .. S.weapon)
        else
            setStatus('nothing to restore')
        end
    end)
    right:button('Restore all', restoreAll)
    right:separator()
    right:button('Save catalog', dumpCatalog)
    right:button('Save tree', dumpTree)
    right:button('Probe functions', probeFunctions)
    right:keybind('Toggle window', Enum.KeyCode.RightShift, function()
        if S.visible then
            win:hide()
        else
            win:show()
        end
        S.visible = not S.visible
    end)

    local charmsTab = win:tab('Charms')
    local cl = charmsTab:section('Charms', 'left')
    local cr = charmsTab:section('Info', 'right')
    charmFromBox = cl:textbox('Equipped', 'equipped charm name', function(text)
        S.charmFrom = text or ''
    end)
    charmToBox = cl:textbox('Show as', 'charm to show', function(text)
        S.charmTo = text or ''
    end)
    cl:button('Apply charm', applyCharm)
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
    finisherFromBox = fl:textbox('Equipped', 'equipped finisher name', function(text)
        S.finisherFrom = text or ''
    end)
    finisherToBox = fl:textbox('Show as', 'finisher to show', function(text)
        S.finisherTo = text or ''
    end)
    fl:button('Apply finisher', applyFinisher)
    fl:button('Restore finisher', function()
        if S.finisherFrom ~= nil and restoreCosmetic('finisher', S.finisherFrom) then
            setStatus('finisher restored')
        else
            setStatus('nothing to restore')
        end
    end)
    fr:label(string.format('%d finishers found', #S.finishers))
    fr:label('Swaps the two models children.')

    win:show()
    S.visible = true
    refreshAll()
end

task.spawn(function()
    local waited = 0
    while waited < 60 do
        if resolve() ~= nil then
            break
        end
        task.wait(0.5)
        waited = waited + 0.5
    end
    scan()
    scanCosmetics()
    if S.root == nil then
        S.status = 'No ViewModels root. Join a match, then reload this script.'
    elseif #S.weapons == 0 then
        S.status = 'No weapons found. Wait for the match, then Rescan.'
    else
        S.status = string.format('Ready: %d weapons, %d skins.', #S.weapons, #S.skins)
    end
    local ok, err = pcall(buildUI)
    if not ok then
        warn('[RivalsSkins] UI error: ' .. tostring(err))
    end
end)
