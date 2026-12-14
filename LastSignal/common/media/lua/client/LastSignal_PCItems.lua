-- Last Signal : les ordinateurs du mod (lot 11).
--   Portables (Portable 486, PowerBook, Portable 2026, MacBook) : ils s'allument depuis l'inventaire,
--   partout, tant qu'il reste de la batterie. On les recharge sur une prise (case avec du courant).
--   PC fixes (PC 486, Macintosh, PC tour, iMac) : on les pose (au sol ou sur un meuble) avec le
--   "Placer" du jeu, puis clic droit dessus. Il leur faut du courant.
-- Les PC du jeu de base passent par LastSignal_WorldMenu.lua (même fenêtre, même système d'exploitation).
require "LastSignal_Config"
require "LastSignal_OS"
require "LastSignal_Computer"

local OS = LastSignal.OS
local PCI = {}
LastSignal.PCItems = PCI

function PCI.model(item)
    return item and OS.MODELS[item:getFullType()] or nil
end

-- Batterie d'un portable (de 0 à 1). Au premier regard : entre 20 et 80 %, pleine pour le kit de test.
function PCI.charge(item)
    local md = item:getModData()
    if md.lsCharge == nil then
        md.lsCharge = md.lsOrigin == "kit" and 1 or (20 + ZombRand(61)) / 100
    end
    return md.lsCharge
end

-- "le PC 486", "le MacBook", mais "l'iMac".
function PCI.the(label)
    if string.find(string.sub(label, 1, 1), "[AEIOUaeiou]") then return "l'" .. label end
    return "le " .. label
end

local function tooltip(opt, text)
    opt.notAvailable = true
    local tip = ISToolTip:new()
    tip:initialise()
    tip.description = text
    opt.toolTip = tip
end

-- Le nom du système déjà installé (connu au premier allumage).
local function osSuffix(md)
    if md and md.lsOS then return " (" .. OS.label(md.lsOS) .. ")" end
    return ""
end

-- ---------- Inventaire ----------
local function onFillInventoryMenu(playerNum, context, items)
    local player = getSpecificPlayer(playerNum)
    for _, entry in ipairs(items) do
        local item = entry
        if not instanceof(entry, "InventoryItem") then item = entry.items[1] end
        local model = PCI.model(item)
        if model then
            local md = item:getModData()
            if model.laptop then
                local charge = PCI.charge(item)
                local opt = context:addOption("Allumer " .. PCI.the(model.label) .. osSuffix(md) .. " (batterie " .. math.floor(charge * 100) .. " %)",
                    item, function(it) LastSignal.openComputer(nil, player, { item = it }) end)
                if charge <= 0 then tooltip(opt, "Batterie vide : recharge-le sur une prise.") end
                local plug = context:addOption("Recharger sur une prise", item, function(it)
                    LastSignal.doAction(player, 600, "Craft", function(p)
                        if LastSignal.hasPower(p:getCurrentSquare()) then
                            it:getModData().lsCharge = 1
                            LastSignal.notify(p, model.label .. " : batterie pleine")
                        end
                    end)
                end)
                if charge >= 1 then
                    tooltip(plug, "La batterie est d\195\169j\195\160 pleine.")
                elseif not LastSignal.hasPower(player:getCurrentSquare()) then
                    tooltip(plug, "Il faut de l'\195\169lectricit\195\169 ici (r\195\169seau ou g\195\169n\195\169rateur).")
                end
            else
                local opt = context:addOption("Utiliser " .. PCI.the(model.label), item, function() end)
                tooltip(opt, "Pose-le d'abord (clic droit sur l'objet : Placer), dans une pi\195\168ce avec du courant.")
            end
            break
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(onFillInventoryMenu)

-- ---------- Ordinateurs posés ----------
-- Les objets posés au sol (ou sur un meuble) sur les cases cliquées.
local function placedPCs(worldobjects)
    local found, seen = {}, {}
    for _, o in ipairs(worldobjects) do
        local sq = o.getSquare and o:getSquare()
        if sq and not seen[sq] then
            seen[sq] = true
            local list = LastSignal.call(sq, "getWorldObjects")
            for i = 0, (list and list:size() or 0) - 1 do
                local wo = list:get(i)
                local item = LastSignal.call(wo, "getItem")
                if item and PCI.model(item) then table.insert(found, wo) end
            end
        end
    end
    return found
end

-- Aller à côté de l'ordinateur, puis l'allumer.
function PCI.walkAndOpen(player, obj)
    local sq = obj:getSquare()
    if not sq then return end
    if LastSignal.distance(player:getX(), player:getY(), sq:getX(), sq:getY()) > 1.5 and luautils and luautils.walkAdj then
        luautils.walkAdj(player, sq, true)
    end
    LastSignal.doAction(player, 15, nil, function(p) LastSignal.openComputer(obj, p) end)
end

local function onFillWorldMenu(playerNum, context, worldobjects, test)
    if test then return end
    local player = getSpecificPlayer(playerNum)
    for _, wo in ipairs(placedPCs(worldobjects)) do
        local item = wo:getItem()
        local model = PCI.model(item)
        local md = item:getModData()
        local label = "Utiliser " .. PCI.the(model.label) .. osSuffix(md)
        if model.laptop then label = label .. " (batterie " .. math.floor(PCI.charge(item) * 100) .. " %)" end
        local opt = context:addOption(label, wo, function(o) PCI.walkAndOpen(player, o) end)
        local powered = LastSignal.hasPower(wo:getSquare())
        if not powered and not (model.laptop and PCI.charge(item) > 0) then
            tooltip(opt, model.laptop and "Batterie vide et pas d'\195\169lectricit\195\169 ici." or "Pas d'\195\169lectricit\195\169 ici.")
        end
    end
end
Events.OnFillWorldObjectContextMenu.Add(onFillWorldMenu)

-- ---------- Batterie des portables allumés ----------
-- Chaque minute de jeu : branché sur une case avec du courant, il se recharge ; sinon il se vide
-- (3 h pour les portables de 1993, 12 à 15 h pour ceux de 2026).
local function batteryTick()
    local win = LastSignal.computer
    if not win or not win.isLaptop or not win:isLaptop() then return end
    local md = win.md
    local x, y, z = win:pos()
    local sq = getCell() and getCell():getGridSquare(x, y, z)
    local hours = (win.model and win.model.hours) or 3
    if sq and LastSignal.hasPower(sq) then
        md.lsCharge = math.min(1, (md.lsCharge or 0) + 1 / 120)
    else
        md.lsCharge = math.max(0, (md.lsCharge or 0) - 1 / (hours * 60))
    end
end
Events.EveryOneMinute.Add(batteryTick)

-- ---------- Outils de test (mode debug) : changer le système d'un ordinateur ----------
-- Pour voir les 6 bureaux sans chercher 6 PC : clic droit sur un PC > [Test] Système.
function PCI.forceOS(md, id)
    for _, k in ipairs({ "lsOS", "lsWall", "lsRegion", "lsOwner", "lsPass", "lsHint", "lsMail", "lsArch", "lsAgenda", "lsVirus", "lsKnown" }) do
        md[k] = nil
    end
    OS.setup(md, { model = { os = { { id, 100 } } }, kit = true })
end

local function onFillDebugMenu(playerNum, context, worldobjects, test)
    if test or not isDebugEnabled() then return end
    local player = getSpecificPlayer(playerNum)
    local targets = {}
    for _, wo in ipairs(placedPCs(worldobjects)) do table.insert(targets, { obj = wo, md = wo:getItem():getModData() }) end
    local seen = {}
    for _, o in ipairs(worldobjects) do
        local sq = o.getSquare and o:getSquare()
        if sq and not seen[sq] then
            seen[sq] = true
            local list = sq:getObjects()
            for i = 0, list:size() - 1 do
                local obj = list:get(i)
                if LastSignal.isComputer and LastSignal.isComputer(obj) then table.insert(targets, { obj = obj, md = obj:getModData() }) end
            end
        end
    end
    if #targets == 0 then return end
    local t = targets[1]
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(context:addOption("[Test] Syst\195\168me de l'ordinateur"), sub)
    for _, id in ipairs({ "win93", "mac93", "linux93", "win26", "mac26", "linux26", "bastion" }) do
        sub:addOption(OS.label(id), id, function(osId)
            PCI.forceOS(t.md, osId)
            LastSignal.openComputer(t.obj, player)
        end)
    end
    sub:addOption("Verrouiller (mot de passe : test)", nil, function()
        t.md.lsPass, t.md.lsHint, t.md.lsKnown = "test", "Le mot de passe du banc d'essai.", nil
    end)
    sub:addOption("Mettre un virus", nil, function() t.md.lsVirus = "popup" end)
end
Events.OnFillWorldObjectContextMenu.Add(onFillDebugMenu)
