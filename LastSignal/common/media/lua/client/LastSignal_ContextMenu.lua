-- Last Signal : les options du clic droit sur les objets du mod (dans l'inventaire).
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_SMS"
require "ISUI/ISToolTip"
require "ISUI/ISTextBox"
require "TimedActions/LS_Action"

local W = LastSignal.World

-- ---------- Outils ----------

-- Y a-t-il de l'électricité là où se trouve le joueur ? (réseau de la ville ou générateur)
function LastSignal.hasPower(square)
    if square and square:haveElectricity() then return true end
    if square and square:getRoom() and getWorld():isHydroPowerOn() then return true end
    return false
end

local function disable(option, text)
    option.notAvailable = true
    local tooltip = ISToolTip:new()
    tooltip:initialise()
    tooltip.description = text
    option.toolTip = tooltip
end

-- Boîte de texte : demande un texte au joueur puis appelle callback(texte).
function LastSignal.askText(player, title, default, callback)
    local function onDone(_, button)
        if button.internal ~= "OK" then return end
        local text = button.parent.entry:getText()
        if text and text ~= "" then callback(text) end
    end
    local box = ISTextBox:new(getCore():getScreenWidth() / 2 - 160, getCore():getScreenHeight() / 2 - 80,
        320, 160, title, default or "", nil, onDone, player:getPlayerNum())
    box:initialise()
    box:addToUIManager()
end

-- Charge d'une batterie de voiture (le nom de la fonction a changé avec la Build 42).
local function carBatteryCharge(item)
    return LastSignal.try(function() return item:getCurrentUsesFloat() end)
        or LastSignal.try(function() return item:getUsedDelta() end) or 0
end

local function setCarBatteryCharge(item, value)
    if not pcall(function() item:setCurrentUsesFloat(value) end) then
        pcall(function() item:setUsedDelta(value) end)
    end
end

local function findCarBattery(player)
    for _, t in ipairs({ "Base.CarBattery1", "Base.CarBattery2", "Base.CarBattery3" }) do
        local b = player:getInventory():getFirstTypeRecurse(t)
        if b and carBatteryCharge(b) > 0.05 then return b end
    end
    return nil
end

-- Recharge : remplit la batterie et use un peu la capacité (1 % par recharge, minimum 60 %).
local function recharge(phone, amount)
    local data = phone:getModData()
    local before = LastSignal.getBattery(phone)
    if amount >= 1 then
        data.capacity = math.max(0.6, LastSignal.getCapacity(phone) - 0.01)
    end
    LastSignal.setBattery(phone, before + amount)
end
LastSignal.rechargePhone = recharge
LastSignal.disableOption = disable

-- Pose un objet par terre, aux pieds du joueur.
local function dropHere(player, item)
    if item:getContainer() then item:getContainer():Remove(item) else player:getInventory():Remove(item) end
    local sq = player:getCurrentSquare()
    if sq then sq:AddWorldInventoryItem(item, 0.5, 0.5, 0) end
end

-- ---------- Démontage (tous les appareils du mod) ----------
-- Nombre de ferrailles électroniques rendues par appareil.
local PARTS = {
    ["LastSignal.Nokia2110"] = 2, ["LastSignal.IPhone"] = 3, ["LastSignal.PixelPhone"] = 3,
    ["LastSignal.PhoneCharger"] = 1, ["LastSignal.CrankCharger"] = 2, ["LastSignal.Earphones"] = 1,
    ["LastSignal.PrivateRelay"] = 5, ["LastSignal.FlipperZero"] = 3, ["LastSignal.Jammer"] = 3,
    ["LastSignal.MotionSensor"] = 1, ["LastSignal.SmartPlug"] = 1, ["LastSignal.GPSTracker"] = 2,
    ["LastSignal.Pager"] = 1, ["LastSignal.SignalDetector"] = 2, ["LastSignal.PowerBank"] = 1,
    ["LastSignal.SolarCharger"] = 2, ["LastSignal.BikeDynamo"] = 2, ["LastSignal.DoorSensor"] = 1,
    ["LastSignal.SecurityCamera"] = 2, ["LastSignal.RadioBridge"] = 4, ["LastSignal.DataServer"] = 6,
    ["LastSignal.JammerStation"] = 4, ["LastSignal.AntennaKit"] = 6, ["LastSignal.SatelliteDish"] = 6,
    ["LastSignal.AnsweringMachine"] = 2,
}
LastSignal.PARTS = PARTS

-- Pièces récupérées en plus (elles servent à réparer et à fabriquer, voir LastSignal_Items2.lua).
local SPECIAL = {
    ["LastSignal.Nokia2110"]  = { "LastSignal.PhoneScreen", "LastSignal.PhoneBattery", "LastSignal.SmallAntenna" },
    ["LastSignal.IPhone"]     = { "LastSignal.PhoneScreen", "LastSignal.PhoneBattery", "LastSignal.CircuitBoard" },
    ["LastSignal.PixelPhone"] = { "LastSignal.PhoneScreen", "LastSignal.PhoneBattery", "LastSignal.CircuitBoard" },
    ["LastSignal.PrivateRelay"] = { "LastSignal.CircuitBoard", "LastSignal.SmallAntenna", "LastSignal.SmallAntenna" },
    ["LastSignal.FlipperZero"] = { "LastSignal.CircuitBoard", "LastSignal.SmallAntenna" },
    ["LastSignal.Jammer"]      = { "LastSignal.CircuitBoard", "LastSignal.SmallAntenna" },
    ["LastSignal.GPSTracker"]  = { "LastSignal.CircuitBoard" },
    ["LastSignal.Pager"]       = { "LastSignal.SmallAntenna" },
    ["LastSignal.SignalDetector"] = { "LastSignal.CircuitBoard", "LastSignal.SmallAntenna" },
    ["LastSignal.PowerBank"]   = { "LastSignal.PhoneBattery", "LastSignal.PhoneBattery" },
    ["LastSignal.SecurityCamera"] = { "LastSignal.CircuitBoard" },
    ["LastSignal.RadioBridge"] = { "LastSignal.CircuitBoard", "LastSignal.SmallAntenna", "LastSignal.SmallAntenna" },
    ["LastSignal.DataServer"]  = { "LastSignal.CircuitBoard", "LastSignal.CircuitBoard", "LastSignal.CircuitBoard" },
    ["LastSignal.JammerStation"] = { "LastSignal.CircuitBoard", "LastSignal.CircuitBoard", "LastSignal.SmallAntenna" },
    ["LastSignal.AntennaKit"]  = { "LastSignal.SmallAntenna", "LastSignal.SmallAntenna", "LastSignal.SmallAntenna", "LastSignal.CircuitBoard" },
    ["LastSignal.SatelliteDish"] = { "LastSignal.CircuitBoard", "LastSignal.CircuitBoard", "LastSignal.SmallAntenna" },
    ["LastSignal.AnsweringMachine"] = { "LastSignal.CircuitBoard" },
}

LastSignal.dropHere = dropHere

local function dismantle(item, player)
    local hasTool = player:getInventory():containsTypeRecurse("Base.Screwdriver")
    if not hasTool then player:Say("Il me faut un tournevis.") return end
    LastSignal.doAction(player, 250, "Craft", function(p)
        local inv = p:getInventory()
        local n = PARTS[item:getFullType()] or 1
        local ft = item:getFullType()
        local data = item:getModData()
        if item:getContainer() then item:getContainer():Remove(item) else inv:Remove(item) end
        for _ = 1, n do inv:AddItem("Base.ElectronicsScrap") end
        local got = 0
        for _, part in ipairs(SPECIAL[ft] or {}) do
            -- Un écran fissuré ou une batterie usée ne se récupèrent pas.
            local skip = (part == "LastSignal.PhoneScreen" and data.cracked)
                or (part == "LastSignal.PhoneBattery" and (data.capacity or 1) < 0.8)
            if not skip and (ZombRand(100) < 70 + LastSignal.perkLevel(p, Perks.Electricity) * 5) then
                inv:AddItem(part)
                got = got + 1
            end
        end
        LastSignal.addXP(p, Perks.Electricity, 4 * n + 3 * got)
        p:Say("Démonté : " .. n .. " ferraille(s)" .. (got > 0 and (" et " .. got .. " pièce(s)") or "") .. ".")
    end)
end

-- ---------- Téléphones ----------
local function phoneOptions(item, player, context)
    local playerNum = player:getPlayerNum()
    local percent = math.floor(LastSignal.getBattery(item) * 100)
    context:addOption("Allumer le téléphone (" .. percent .. " %)", item, function(phone) LastSignal.openPhone(phone, player) end)

    -- Recharge au chargeur (prend un peu de temps).
    local opt = context:addOption("Recharger le téléphone", item, function(phone)
        LastSignal.doAction(player, 400, "Craft", function() recharge(phone, 1) ; player:Say("Téléphone rechargé.") end)
    end)
    if not player:getInventory():containsTypeRecurse(LastSignal.CHARGER_TYPE) or not LastSignal.hasPower(player:getCurrentSquare()) then
        disable(opt, "Il faut un chargeur et de l'électricité.")
    end

    -- Chargeur à manivelle : lent mais marche partout.
    if player:getInventory():containsTypeRecurse("LastSignal.CrankCharger") then
        context:addOption("Recharger à la manivelle (+15 %)", item, function(phone)
            LastSignal.doAction(player, 600, "Craft", function() recharge(phone, 0.15) end)
        end)
    end

    -- Batterie de voiture : recharge complète, vide un peu la batterie de voiture.
    local carBattery = findCarBattery(player)
    if carBattery then
        context:addOption("Recharger avec la batterie de voiture", item, function(phone)
            LastSignal.doAction(player, 300, "Craft", function()
                recharge(phone, 1)
                setCarBatteryCharge(carBattery, math.max(0, carBatteryCharge(carBattery) - 0.05))
            end)
        end)
    end

    -- Leurre : poser le téléphone avec une sonnerie programmée dans 30 minutes.
    context:addOption("Poser en leurre (sonne dans 30 min)", item, function(phone)
        local sq = player:getCurrentSquare()
        if not sq then return end
        LastSignal.send(player, "decoyAdd", { x = sq:getX(), y = sq:getY(), z = sq:getZ(), atH = LastSignal.hours() + 0.5 })
        dropHere(player, phone)
        player:Say("Il sonnera dans 30 minutes.")
    end)

    -- Options de test, visibles seulement en mode debug (-debug au lancement).
    if isDebugEnabled() then
        local label = LastSignal.debugNetworkDown and "[Test] Rétablir le réseau" or "[Test] Couper le réseau"
        context:addOption(label, nil, function() LastSignal.debugNetworkDown = not LastSignal.debugNetworkDown end)
        context:addOption("[Test] Recevoir un SMS", nil, function()
            LastSignal.SMS.add(player, "Marc", "Tu as du réseau ? Le relais de Pigtail Road tourne encore.", false)
        end)
        context:addOption("[Test] Batterie à 100 %", item, function(phone) LastSignal.setBattery(phone, 1.0) end)
    end
end

-- ---------- Autres objets ----------
local function otherOptions(item, player, context)
    local ft = item:getFullType()
    local sq = player:getCurrentSquare()

    if ft == "LastSignal.PrivateRelay" then
        context:addOption("Installer le relais privé ici", item, function(relay)
            LastSignal.askText(player, "Nom de ton réseau privé :", "Réseau de " .. LastSignal.playerName(player), function(name)
                LastSignal.askText(player, "Mot de passe du réseau :", "", function(password)
                    LastSignal.send(player, "relayPrivate", { x = sq:getX(), y = sq:getY(), z = sq:getZ(),
                        name = name, password = password, powered = LastSignal.hasPower(sq) })
                    dropHere(player, relay)
                end)
            end)
        end)
    elseif ft == "LastSignal.MotionSensor" then
        context:addOption("Installer le capteur ici", item, function(sensor)
            LastSignal.askText(player, "Nom du capteur :", "Entrée", function(name)
                LastSignal.send(player, "sensorAdd", { x = sq:getX(), y = sq:getY(), z = sq:getZ(), name = name })
                dropHere(player, sensor)
            end)
        end)
    elseif ft == "LastSignal.Jammer" then
        local on = item:getModData().on
        context:addOption(on and "Éteindre le brouilleur" or "Allumer le brouilleur", item, function(j)
            local data = j:getModData()
            data.on = not data.on
            if not data.id then data.id = "brouilleur" .. ZombRand(1000000) end
            LastSignal.send(player, "jammer", { id = data.id, on = data.on, x = player:getX(), y = player:getY() })
            player:Say(data.on and "Brouilleur allumé : plus aucun signal autour." or "Brouilleur éteint.")
        end)
    elseif ft == "LastSignal.GPSTracker" then
        local vehicle = LastSignal.nearestVehicle(player, 4)
        local opt = context:addOption("Cacher le traceur dans ce véhicule", item, function(tracker)
            local v = LastSignal.nearestVehicle(player, 4)
            if not v then return end
            LastSignal.askText(player, "Nom du traceur :", "Voiture", function(name)
                LastSignal.send(player, "trackerAdd", { vehicle = LastSignal.vehicleKey(v), name = name, x = v:getX(), y = v:getY() })
                player:getInventory():Remove(tracker)
            end)
        end)
        if not vehicle then disable(opt, "Approche-toi d'un véhicule.") end
    elseif ft == "LastSignal.FlipperZero" then
        context:addOption("Allumer le Flipper Zero", item, function(f) LastSignal.openGadget("flipper", f, player) end)
    end

    if PARTS[ft] then
        context:addOption("Démonter (ferraille + Électricité)", item, dismantle, player)
    end
end

-- Véhicule le plus proche du joueur (ou nil).
function LastSignal.nearestVehicle(player, maxDist)
    local best, bestD = nil, maxDist
    local vehicles = getCell():getVehicles()
    for i = 0, vehicles:size() - 1 do
        local v = vehicles:get(i)
        local d = LastSignal.distance(player:getX(), player:getY(), v:getX(), v:getY())
        if d <= bestD then best, bestD = v, d end
    end
    return best
end

-- Identifiant stable d'un véhicule (garde le même numéro après une sauvegarde).
function LastSignal.vehicleKey(v)
    return LastSignal.try(function() return v:getSqlId() end) or v:getId()
end

local function onFillMenu(playerNum, context, items)
    local player = getSpecificPlayer(playerNum)
    for _, entry in ipairs(items) do
        -- "items" mélange des objets seuls et des piles d'objets : on récupère l'objet.
        local item = entry
        if not instanceof(entry, "InventoryItem") then item = entry.items[1] end
        if item then
            if LastSignal.getModel(item) then
                phoneOptions(item, player, context)
                if PARTS[item:getFullType()] then
                    context:addOption("Démonter (ferraille + Électricité)", item, dismantle, player)
                end
                return
            elseif string.sub(item:getFullType(), 1, 11) == "LastSignal." then
                otherOptions(item, player, context)
                return
            end
        end
    end
end

Events.OnFillInventoryObjectContextMenu.Add(onFillMenu)
