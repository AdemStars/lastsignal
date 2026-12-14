-- Last Signal : les cartes SIM côté joueur (mettre, retirer, code PIN, menus).
-- Les données et les opérateurs sont dans shared/LastSignal_Sim.lua.
require "LastSignal_Config"
require "LastSignal_Sim"

local Sim = LastSignal.Sim

-- ---------- La SIM d'un téléphone ----------
-- Renvoie la SIM du téléphone (nil s'il n'en a pas). La première fois, on décide :
--  - téléphone d'avant les SIM (il a déjà un numéro) : il garde son numéro, sur une SIM
--    de l'opérateur principal, sans code PIN (ses contacts restent dans le téléphone) ;
--  - téléphone du kit de test : SIM sans code PIN ;
--  - téléphone trouvé dans le monde : 1 fois sur 10 pas de SIM, sinon une SIM d'un opérateur
--    au hasard, une fois sur deux avec un code PIN (parfois un ancien SMS le donne).
function Sim.get(phone)
    if not phone then return nil end
    local d = phone:getModData()
    if d.sim then return d.sim end
    if d.simInit then return nil end
    d.simInit = true
    if d.number then
        d.sim = { number = d.number, op = Sim.mainOperator(), tries = Sim.TRIES }
        d.number = nil
    elseif d.lsOrigin == "kit" then
        d.sim = Sim.new(nil, false)
    elseif ZombRand(100) >= 10 then
        d.sim = Sim.new(nil, ZombRand(100) < 50)
        local pin = d.sim.pin
        if pin and pin ~= "0000" and pin ~= "1234" and ZombRand(100) < 50 then d.pinHint = true end
    end
    return d.sim
end

-- Premier allumage d'un téléphone trouvé : l'ancien SMS qui donne le code PIN, s'il y en a un.
function Sim.initFound(phone, player)
    local sim = Sim.get(phone)
    local d = phone:getModData()
    if not d.pinHint then return end
    d.pinHint = nil
    if sim and sim.pin and LastSignal.SMS then
        LastSignal.SMS.add(player, "Maman", "Ton nouveau code PIN c'est " .. sim.pin .. ". Ne le perds pas cette fois !", false, phone)
    end
end

function Sim.number(phone)
    local sim = Sim.get(phone)
    return sim and sim.number or nil
end

-- ---------- L'objet Carte SIM ----------
-- Une carte trouvée (zombie, magasin) reçoit sa SIM au premier regard, souvent avec un code PIN.
function Sim.itemData(item)
    local d = item:getModData()
    if not d.sim then
        d.sim = Sim.new(nil, ZombRand(100) < 60)
        Sim.nameItem(item)
    end
    return d.sim
end

function Sim.label(sim)
    return Sim.opName(sim.op) .. " (" .. sim.number .. ")"
end

function Sim.nameItem(item)
    local sim = item:getModData().sim
    if sim then LastSignal.call(item, "setName", "Carte SIM " .. Sim.label(sim)) end
end

-- Prévenir le serveur : numéro de la SIM (annuaire) et opérateur utilisable (réseau).
-- Une SIM qui attend son code PIN ne capte pas : le serveur note "pas de SIM" jusqu'au bon code.
local function announce(player, sim)
    if sim then
        sim.sent = LastSignal.playerName(player)
        LastSignal.send(player, "numberRegister", { number = sim.number, op = sim.op })
    end
    if not sim or Sim.problem(sim) then
        LastSignal.send(player, "simState", {})
    elseif LastSignal.SMS then
        LastSignal.SMS.fetch(player) -- relève la messagerie de ce numéro tout de suite
    end
end

function Sim.insert(player, phone, item)
    if Sim.get(phone) then player:Say("Il y a d\195\169j\195\160 une carte SIM dans ce t\195\169l\195\169phone.") return end
    local sim = Sim.itemData(item)
    LastSignal.doAction(player, 80, "Craft", function(p)
        local d = phone:getModData()
        if d.sim then return end
        local container = item:getContainer()
        if container then container:Remove(item) else p:getInventory():Remove(item) end
        d.sim = sim
        d.simInit = true
        sim.unlocked = nil -- il faudra retaper le code PIN
        announce(p, sim)
        p:Say("Carte SIM " .. Sim.opName(sim.op) .. " en place.")
        if LastSignal.window and LastSignal.window.phone == phone then LastSignal.window:close() end
    end)
end

function Sim.remove(player, phone)
    local sim = Sim.get(phone)
    if not sim then return end
    LastSignal.doAction(player, 80, "Craft", function(p)
        local d = phone:getModData()
        if not d.sim then return end
        local item = p:getInventory():AddItem(Sim.ITEM)
        if not item then return end
        d.sim.unlocked = nil
        item:getModData().sim = d.sim
        Sim.nameItem(item)
        d.sim = nil
        d.simInit = true
        announce(p, nil)
        p:Say("Carte SIM retir\195\169e.")
    end)
end

-- ---------- Code PIN ----------
-- Renvoie true si le code est bon. Après 3 erreurs, la SIM se bloque (il faut un Flipper Zero).
function Sim.tryPin(sim, code)
    if not sim or sim.blocked then return false end
    if not sim.pin or code == sim.pin then
        sim.unlocked = true
        sim.tries = Sim.TRIES
        return true
    end
    sim.tries = (sim.tries or Sim.TRIES) - 1
    if sim.tries <= 0 then sim.blocked = true end
    return false
end

-- Demander le code PIN dans l'écran du téléphone (clavier du téléphone).
function Sim.askPin(win)
    local sim = Sim.get(win.phone)
    if not sim or not sim.pin or sim.unlocked or sim.blocked then return end
    win:askText("Code PIN de la SIM (" .. (sim.tries or Sim.TRIES) .. " essai(s)) :", "", function(code)
        if Sim.tryPin(sim, code) then
            win:toast("Code PIN accept\195\169")
            announce(win.player, sim)
        elseif sim.blocked then
            win:toast("SIM bloqu\195\169e")
        else
            win:toast("Code faux : encore " .. sim.tries .. " essai(s)")
        end
    end, true)
end

-- Débloquer une SIM bloquée avec le Flipper Zero (Électricité 3) : le code PIN est effacé.
local function unblock(player, sim, afterFn)
    if LastSignal.perkLevel(player, Perks.Electricity) < 3 then
        player:Say("Il me faut plus de connaissances en \195\169lectricit\195\169 (niveau 3).")
        return
    end
    LastSignal.doAction(player, 600, "Craft", function(p)
        sim.blocked = nil
        sim.pin = nil
        sim.unlocked = true
        sim.tries = Sim.TRIES
        LastSignal.addXP(p, Perks.Electricity, 5)
        p:Say("SIM d\195\169bloqu\195\169e, plus de code PIN.")
        if afterFn then afterFn(p) end
    end)
end

-- ---------- Menus (clic droit) ----------
local function simItems(player)
    local out = {}
    local list = player:getInventory():getAllTypeRecurse(Sim.ITEM)
    for i = 0, list:size() - 1 do table.insert(out, list:get(i)) end
    return out
end

local function hasFlipper(player)
    return player:getInventory():containsTypeRecurse("LastSignal.FlipperZero")
end

local function phoneMenu(phone, player, context)
    local sim = Sim.get(phone)
    if sim then
        context:addOption("Retirer la carte SIM (" .. Sim.label(sim) .. ")", phone, function(ph) Sim.remove(player, ph) end)
        if sim.blocked and hasFlipper(player) then
            context:addOption("D\195\169bloquer la SIM (Flipper Zero)", phone, function(ph)
                unblock(player, sim, function(p) announce(p, sim) end)
            end)
        end
    else
        local cards = simItems(player)
        if #cards == 0 then
            local opt = context:addOption("Mettre une carte SIM", nil, nil)
            opt.notAvailable = true
            local tip = ISToolTip:new()
            tip:initialise()
            tip.description = "Il faut une carte SIM (zombies, bureaux, magasins d'\195\169lectronique)."
            opt.toolTip = tip
        else
            local parent = context:addOption("Mettre une carte SIM", nil, nil)
            local sub = ISContextMenu:getNew(context)
            context:addSubMenu(parent, sub)
            for _, card in ipairs(cards) do
                local s = Sim.itemData(card)
                sub:addOption(Sim.label(s), card, function(c) Sim.insert(player, phone, c) end)
            end
        end
    end
end

local function cardMenu(card, player, context)
    local sim = Sim.itemData(card)
    local state = sim.blocked and "bloqu\195\169e" or (sim.pin and "avec code PIN" or "sans code PIN")
    context:addOption("Lire la carte : " .. Sim.label(sim) .. ", " .. state, nil, nil)
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        if not Sim.get(phone) then
            context:addOption("Mettre dans : " .. phone:getDisplayName(), card, function(c) Sim.insert(player, phone, c) end)
        end
    end
    if sim.blocked and hasFlipper(player) then
        context:addOption("D\195\169bloquer la SIM (Flipper Zero)", card, function(c)
            unblock(player, sim, function() Sim.nameItem(c) end)
        end)
    end
end

local function onFillMenu(playerNum, context, items)
    local player = getSpecificPlayer(playerNum)
    for _, entry in ipairs(items) do
        local item = entry
        if not instanceof(entry, "InventoryItem") then item = entry.items[1] end
        if item then
            if LastSignal.getModel(item) then
                phoneMenu(item, player, context)
            elseif item:getFullType() == Sim.ITEM then
                cardMenu(item, player, context)
            end
            return
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(onFillMenu)

-- Texte court de l'état de la SIM (écrans des téléphones).
function Sim.stateText(phone)
    local sim = Sim.get(phone)
    if not sim then return "aucune" end
    if sim.blocked then return "bloqu\195\169e" end
    if sim.pin and not sim.unlocked then return "code PIN" end
    return Sim.opName(sim.op)
end
