-- Last Signal : ce qui se passe dans le monde autour du joueur.
-- 1. Clic droit sur le monde : relais AmeriGlobe, ordinateurs du jeu, lampes connectées.
-- 2. Tâches régulières : alimentation des relais, capteurs, traceurs, leurres, brouilleurs.
require "LastSignal_Config"
require "LastSignal_World"
require "TimedActions/LS_Action"
require "ISUI/ISContextMenu"
require "ISUI/ISToolTip"

local W = LastSignal.World

-- ---------- Reconnaître les objets ----------
local function spriteName(obj)
    local sprite = obj and obj:getSprite()
    return sprite and sprite:getName() or nil
end

local function customName(obj)
    local props = LastSignal.call(LastSignal.call(obj, "getSprite"), "getProperties")
    -- Build 42 : props:get(...) ; Build 41 : props:Val(...).
    return LastSignal.call(props, "get", "CustomName")
        or LastSignal.call(props, "Val", "CustomName")
end

-- Les ordinateurs de bureau du jeu de base.
function LastSignal.isComputer(obj)
    local name = customName(obj)
    if name and string.find(string.lower(name), "computer") then return true end
    local sprite = spriteName(obj)
    return sprite ~= nil and string.find(sprite, "appliances_com_01_7") ~= nil
end

-- Les armoires des locaux techniques : sprites "appris" (voir l'option [Test] en mode debug).
local function isRelaySprite(obj)
    local sprite = spriteName(obj)
    return sprite ~= nil and W.data().sprites[sprite] == true
end

-- ---------- Relais ----------
local function relayStatus(r)
    if r.off then return "\195\169teint" end
    if (r.disabledUntil or 0) > LastSignal.hours() then return "coup\195\169 (piratage)" end
    if W.ameriGlobeUp() and r.kind ~= "private" then return "en service (r\195\169seau d'origine)" end
    if not r.repaired and r.kind ~= "private" then return "en panne" end
    if not r.powered then return "sans courant" end
    return "en marche"
end
LastSignal.relayStatus = relayStatus

local function repairRelay(player, r)
    local inv = player:getInventory()
    LastSignal.doAction(player, 600, "Craft", function(p)
        local scrap = 0
        local list = inv:getAllTypeRecurse("Base.ElectronicsScrap")
        for i = list:size() - 1, 0, -1 do
            if scrap < 2 then
                local it = list:get(i)
                if it:getContainer() then it:getContainer():Remove(it) end
                scrap = scrap + 1
            end
        end
        LastSignal.addXP(p, Perks.Electricity, 25)
        LastSignal.send(p, "relayRepair", { id = r.id })
        -- On vérifie aussi le courant tout de suite.
        local sq = getCell():getGridSquare(r.x, r.y, r.z)
        if sq then LastSignal.send(p, "relayPower", { id = r.id, powered = LastSignal.hasPower(sq) }) end
    end)
end
LastSignal.repairRelay = repairRelay

-- Ce qu'il faut pour réparer un relais (nil = tout est là).
function LastSignal.repairMissing(player)
    local inv = player:getInventory()
    if inv:containsTypeRecurse("Base.Screwdriver")
        and inv:getCountTypeRecurse("Base.ElectronicsScrap") >= 2
        and LastSignal.perkLevel(player, Perks.Electricity) >= 2 then
        return nil
    end
    return "Il faut : \195\137lectricit\195\169 niveau 2, un tournevis et 2 ferrailles \195\169lectroniques."
end

-- Clic droit près d'un relais : tout se gère dans le panneau du relais (LastSignal_RelayPanel.lua).
local function addRelayMenu(context, player, r)
    local opt = context:addOption("Panneau du relais : " .. r.name, r, function(relay)
        if LastSignal.openRelayPanel then LastSignal.openRelayPanel(relay.id, player) end
    end)
    local tip = ISToolTip:new()
    tip:initialise()
    tip.description = "\195\137tat : " .. relayStatus(r) .. ". Allumer, r\195\169gler, verrouiller, r\195\169parer."
    opt.toolTip = tip
end

-- ---------- Menu du clic droit sur le monde ----------
local function onFillWorldMenu(playerNum, context, worldobjects, test)
    if test then return end
    local player = getSpecificPlayer(playerNum)
    local square = nil
    for _, o in ipairs(worldobjects) do
        if o.getSquare and o:getSquare() then square = o:getSquare() break end
    end
    if not square then return end

    -- Tous les objets de la case cliquée.
    local objects = {}
    local list = square:getObjects()
    for i = 0, list:size() - 1 do table.insert(objects, list:get(i)) end

    -- Relais connus ou armoire reconnue.
    local relay = W.relayNear(square:getX(), square:getY(), 12)
    if not relay then
        for _, obj in ipairs(objects) do
            if isRelaySprite(obj) then
                LastSignal.send(player, "relayRegister", { x = square:getX(), y = square:getY(), z = square:getZ(),
                    name = "Local technique (" .. square:getX() .. ", " .. square:getY() .. ")", kind = "minor" })
                break
            end
        end
    end
    if relay then addRelayMenu(context, player, relay) end

    for _, obj in ipairs(objects) do
        -- Ordinateur de bureau du jeu : son système est tiré au premier allumage (Bastion OS près des relais).
        if LastSignal.isComputer(obj) and LastSignal.openComputer then
            local md = obj:getModData()
            local label = "Utiliser l'ordinateur"
            if md.lsOS and LastSignal.OS then label = label .. " (" .. LastSignal.OS.label(md.lsOS) .. ")" end
            local opt = context:addOption(label, obj, function(o)
                if LastSignal.PCItems then LastSignal.PCItems.walkAndOpen(player, o) else LastSignal.openComputer(o, player) end
            end)
            if not LastSignal.hasPower(square) then
                opt.notAvailable = true
                local tip = ISToolTip:new()
                tip:initialise()
                tip.description = "Pas d'\195\169lectricit\195\169."
                opt.toolTip = tip
            end
        end
        -- Interrupteur : brancher une prise connectée (app Maison).
        if instanceof(obj, "IsoLightSwitch") and player:getInventory():containsTypeRecurse("LastSignal.SmartPlug") then
            context:addOption("Connecter la lumi\195\168re \195\160 l'app Maison", obj, function()
                LastSignal.askText(player, "Nom de la lumi\195\168re :", "Salon", function(name)
                    local plug = player:getInventory():getFirstTypeRecurse("LastSignal.SmartPlug")
                    if plug then plug:getContainer():Remove(plug) end
                    LastSignal.send(player, "lightAdd", { x = square:getX(), y = square:getY(), z = square:getZ(), name = name })
                end)
            end)
        end
    end

    -- Outils de test (mode debug) : pour repérer les noms des armoires et créer des relais.
    if isDebugEnabled() then
        local sub = ISContextMenu:getNew(context)
        context:addSubMenu(context:addOption("[Test] Last Signal"), sub)
        for _, obj in ipairs(objects) do
            local name = spriteName(obj)
            if name then
                sub:addOption("Sprite : " .. name .. " (en faire un relais)", obj, function()
                    print("[LastSignal] Sprite relais : " .. name)
                    LastSignal.send(player, "relayRegister", { test = true, x = square:getX(), y = square:getY(), z = square:getZ(),
                        name = "Local technique (" .. square:getX() .. ", " .. square:getY() .. ")", kind = "minor", sprite = name })
                end)
            end
        end
        sub:addOption("Cr\195\169er ici le si\195\168ge AmeriGlobe", nil, function()
            LastSignal.send(player, "relayRegister", { test = true, x = square:getX(), y = square:getY(), z = square:getZ(),
                name = "Si\195\168ge AmeriGlobe", kind = "hq" })
        end)
        sub:addOption("Cr\195\169er ici un grand relais", nil, function()
            LastSignal.send(player, "relayRegister", { test = true, x = square:getX(), y = square:getY(), z = square:getZ(),
                name = "Relais (" .. square:getX() .. ", " .. square:getY() .. ")", kind = "major" })
        end)
        sub:addOption("Ouvrir un ordinateur ici", nil, function()
            if LastSignal.openComputer then LastSignal.openComputer(objects[1], player) end
        end)
    end
end
Events.OnFillWorldObjectContextMenu.Add(onFillWorldMenu)

-- ---------- Tâches régulières (toutes les 10 minutes de jeu) ----------
local function countZombies(x, y, radius)
    local n = 0
    for _, z in ipairs(LastSignal.toTable(LastSignal.call(getCell(), "getZombieList"))) do
        if LastSignal.distance(x, y, z:getX(), z:getY()) <= radius then n = n + 1 end
    end
    return n
end
LastSignal.countZombies = countZombies

local function everyTenMinutes()
    local player = getPlayer()
    if not player then return end
    local px, py = player:getX(), player:getY()
    local d = W.data()

    -- Relais proches : on note s'ils ont du courant.
    for _, r in pairs(d.relays) do
        if LastSignal.distance(px, py, r.x, r.y) < 60 then
            local sq = getCell():getGridSquare(r.x, r.y, r.z)
            if sq then
                local powered = LastSignal.hasPower(sq)
                if powered ~= (r.powered == true) then
                    LastSignal.send(player, "relayPower", { id = r.id, powered = powered })
                end
            end
        end
    end

    -- Capteurs proches : on compte les zombies autour.
    for id, s in pairs(d.sensors) do
        if not s.kind and LastSignal.distance(px, py, s.x, s.y) < 80 then
            local count = countZombies(s.x, s.y, 10)
            if count ~= s.lastCount or count > 0 then
                LastSignal.send(player, "sensorAlert", { id = id, count = count })
            end
        end
    end

    -- Traceurs GPS : position des véhicules suivis.
    for _, v in ipairs(LastSignal.loadedVehicles()) do
        local key = LastSignal.vehicleKey and LastSignal.vehicleKey(v)
        for id, t in pairs(d.trackers) do
            if t.vehicle == key and LastSignal.distance(t.x or 0, t.y or 0, v:getX(), v:getY()) > 5 then
                LastSignal.send(player, "trackerPos", { id = id, x = v:getX(), y = v:getY() })
            end
        end
    end

    -- Brouilleurs portés : on renouvelle leur position, et ils consomment leur pile.
    local jammers = player:getInventory():getAllTypeRecurse("LastSignal.Jammer")
    for i = 0, jammers:size() - 1 do
        local j = jammers:get(i)
        local data = j:getModData()
        if data.on then
            data.charge = (data.charge or 1) - 0.02
            if data.charge <= 0 then
                data.on = false
                player:Say("Le brouilleur n'a plus de pile.")
            end
            LastSignal.send(player, "jammer", { id = data.id, on = data.on, x = px, y = py })
        end
    end
end
Events.EveryTenMinutes.Add(everyTenMinutes)

-- Leurres : un téléphone posé qui sonne fort et attire les zombies.
local function everyMinute()
    local player = getPlayer()
    if not player then return end
    local d = W.data()
    for i = #d.decoys, 1, -1 do
        local dec = d.decoys[i]
        if LastSignal.hours() >= dec.atH and LastSignal.distance(player:getX(), player:getY(), dec.x, dec.y) < 120 then
            if not pcall(addSound, nil, dec.x, dec.y, dec.z, 60, 80) then
                pcall(addSound, player, dec.x, dec.y, dec.z, 60, 80)
            end
            LastSignal.notify(player, "Le t\195\169l\195\169phone leurre sonne !")
            LastSignal.send(player, "decoyDone", { index = i })
        end
    end
end
Events.EveryOneMinute.Add(everyMinute)

-- "Dernier signal" : à la mort, le téléphone envoie la position aux autres joueurs.
local function onDeath(player)
    if player ~= getPlayer() then return end
    if LastSignal.hasChargedPhone(player) and LastSignal.isNetworkUp(player) then
        LastSignal.send(player, "lastSignal", { name = LastSignal.playerName(player), x = player:getX(), y = player:getY() })
    end
end
Events.OnPlayerDeath.Add(onDeath)
