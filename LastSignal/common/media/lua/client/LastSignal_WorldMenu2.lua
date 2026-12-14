-- Last Signal : le monde, ajouts du lot 8.
-- 1. Clic droit sur le monde : cabines téléphoniques, générateur et porte de garage reliés à l'app Maison,
--    capteur d'ouverture sur une porte, alarme de la maison reliée au téléphone, installations posées.
-- 2. Balayage des environs (détecteur de signal) : les armoires des locaux techniques deviennent des relais.
-- 3. Toutes les 10 minutes : courant des installations, ce que voient les caméras, portes ouvertes.
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_WorldMenu"
require "TimedActions/LS_Action"
require "ISUI/ISContextMenu"
require "ISUI/ISToolTip"

local W = LastSignal.World

local function spriteName(obj)
    return LastSignal.call(LastSignal.call(obj, "getSprite"), "getName")
end

local function customName(obj)
    local props = LastSignal.call(LastSignal.call(obj, "getSprite"), "getProperties")
    return LastSignal.call(props, "get", "CustomName") or LastSignal.call(props, "Val", "CustomName")
end

local function disable(opt, text)
    if LastSignal.disableOption then LastSignal.disableOption(opt, text) else opt.notAvailable = true end
end

local function has(player, ft) return player:getInventory():containsTypeRecurse(ft) end

local function takeOne(player, ft)
    local it = player:getInventory():getFirstTypeRecurse(ft)
    if it and it:getContainer() then it:getContainer():Remove(it) end
end

-- ---------- Reconnaître les objets ----------
-- Cabines : sprites "appris" en mode debug, ou un nom d'objet qui parle de téléphone.
function LastSignal.isPayphone(obj)
    local sprite = spriteName(obj)
    if sprite and W.data().paySprites[sprite] then return true end
    local name = string.lower(customName(obj) or "")
    return string.find(name, "payphone") ~= nil or string.find(name, "phone booth") ~= nil
end

local function isGenerator(obj) return instanceof(obj, "IsoGenerator") end

local function isGarage(obj)
    return LastSignal.Gadgets and LastSignal.Gadgets.isGarageDoor and (instanceof(obj, "IsoDoor") or instanceof(obj, "IsoThumpable"))
        and LastSignal.Gadgets.isGarageDoor(obj)
end

local function isDoor(obj) return instanceof(obj, "IsoDoor") end

local function doorOpen(obj)
    return LastSignal.call(obj, "IsOpen") == true
end

-- La maison a-t-elle une alarme ? (le nom de la fonction a changé selon les versions)
local function buildingAlarmed(square)
    local building = square and square:getBuilding()
    if not building then return false end
    local def = building:getDef()
    if not def then return false end
    return LastSignal.call(def, "isAlarmed") == true
        or LastSignal.try(function() return def.bAlarmed end) == true
end

-- ---------- Balayage : armoires des locaux techniques et cabines autour du joueur ----------
function LastSignal.scanRelays(player, radius)
    local cell = getCell()
    local found = 0
    local px, py = math.floor(player:getX()), math.floor(player:getY())
    local d = W.data()
    for z = 0, 1 do
        for dx = -radius, radius do
            for dy = -radius, radius do
                local sq = cell:getGridSquare(px + dx, py + dy, z)
                if sq then
                    local objs = sq:getObjects()
                    for i = 0, objs:size() - 1 do
                        local sprite = spriteName(objs:get(i))
                        if sprite and d.sprites[sprite] and not W.relayNear(px + dx, py + dy, 12) then
                            LastSignal.send(player, "relayRegister", { x = px + dx, y = py + dy, z = z,
                                name = "Local technique (" .. (px + dx) .. ", " .. (py + dy) .. ")", kind = "minor" })
                            -- En solo la liste est déjà à jour ; en multi, on évite les doublons en attendant le serveur.
                            d.relays[W.relayId(px + dx, py + dy, z)] = d.relays[W.relayId(px + dx, py + dy, z)]
                                or { id = W.relayId(px + dx, py + dy, z), x = px + dx, y = py + dy, z = z, name = "Local technique", kind = "minor" }
                            found = found + 1
                        end
                    end
                end
            end
        end
    end
    LastSignal.addXP(player, Perks.Electricity, found * 2)
    return found
end

-- ---------- Installations déjà posées près d'une case ----------
local TABLE_LABELS = { cameras = "Cam\195\169ra", bridges = "Pont radio", servers = "Serveur de donn\195\169es",
    jammers = "Brouilleur fixe", generators = "G\195\169n\195\169rateur connect\195\169", garages = "Garage connect\195\169" }

local function installsNear(x, y, dist)
    local out = {}
    for tbl, _ in pairs(TABLE_LABELS) do
        for id, t in pairs(W.data()[tbl]) do
            if LastSignal.distance(x, y, t.x, t.y) <= dist then table.insert(out, { tbl = tbl, id = id, t = t }) end
        end
    end
    return out
end

local function addInstallMenu(context, player, e)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(context:addOption(TABLE_LABELS[e.tbl] .. " : " .. (e.t.name or "")), sub)
    local state = e.t.powered and "aliment\195\169" or "sans courant"
    if e.tbl == "generators" then state = e.t.running and "en marche" or "\195\160 l'arr\195\170t" end
    if e.tbl == "garages" then state = e.t.open and "ouverte" or "ferm\195\169e" end
    local o = sub:addOption("\195\137tat : " .. state, nil, function() end)
    o.notAvailable = true
    if e.tbl ~= "generators" and e.tbl ~= "garages" then
        sub:addOption("V\195\169rifier le courant", nil, function()
            local sq = getCell():getGridSquare(e.t.x, e.t.y, e.t.z or 0)
            local powered = sq and LastSignal.hasPower(sq) or false
            LastSignal.send(player, "installState", { tbl = e.tbl, id = e.id, powered = powered })
            player:Say(powered and "C'est aliment\195\169." or "Pas de courant : il faut un g\195\169n\195\169rateur \195\160 c\195\180t\195\169.")
        end)
    end
    sub:addOption("D\195\169monter et reprendre", nil, function()
        LastSignal.doAction(player, 300, "Craft", function(p)
            LastSignal.send(p, "installRemove", { tbl = e.tbl, id = e.id })
            -- Un appareil posé dans le monde est rendu par le serveur.
            local ft = LastSignal.INSTALL_ITEMS and LastSignal.INSTALL_ITEMS[e.tbl]
            if ft and not e.t.placed then p:getInventory():AddItem(ft) end
        end)
    end)
end

-- ---------- Le menu du clic droit sur le monde ----------
local function onFillWorldMenu(playerNum, context, worldobjects, test)
    if test then return end
    local player = getSpecificPlayer(playerNum)
    local square = nil
    for _, o in ipairs(worldobjects) do
        if o.getSquare and o:getSquare() then square = o:getSquare() break end
    end
    if not square then return end
    local x, y, z = square:getX(), square:getY(), square:getZ()

    local objects = {}
    local list = square:getObjects()
    for i = 0, list:size() - 1 do table.insert(objects, list:get(i)) end

    local plug = has(player, "LastSignal.SmartPlug")
    local doorDone = false
    for _, obj in ipairs(objects) do
        -- Cabine téléphonique.
        if LastSignal.isPayphone(obj) then
            context:addOption("Utiliser la cabine t\195\169l\195\169phonique", obj, function() LastSignal.openGadget("payphone", nil, player) end)
        end
        -- Générateur : le piloter depuis l'app Maison.
        if isGenerator(obj) then
            local opt = context:addOption("Connecter le g\195\169n\195\169rateur \195\160 l'app Maison", obj, function()
                LastSignal.askText(player, "Nom du g\195\169n\195\169rateur :", "G\195\169n\195\169rateur", function(name)
                    takeOne(player, "LastSignal.SmartPlug")
                    LastSignal.send(player, "installAdd", { tbl = "generators", x = x, y = y, z = z, name = name })
                end)
            end)
            if not plug then disable(opt, "Il faut une prise connect\195\169e.") end
        end
        -- Porte de garage : l'ouvrir depuis l'app Maison. Autre porte : capteur d'ouverture.
        if not doorDone and isGarage(obj) then
            doorDone = true
            local opt = context:addOption("Connecter la porte de garage \195\160 l'app Maison", obj, function()
                LastSignal.askText(player, "Nom de la porte :", "Garage", function(name)
                    takeOne(player, "LastSignal.SmartPlug")
                    LastSignal.send(player, "installAdd", { tbl = "garages", x = x, y = y, z = z, name = name })
                end)
            end)
            if not plug then disable(opt, "Il faut une prise connect\195\169e.") end
        elseif not doorDone and isDoor(obj) and has(player, "LastSignal.DoorSensor") then
            doorDone = true
            context:addOption("Poser un capteur d'ouverture sur la porte", obj, function()
                LastSignal.askText(player, "Nom de la porte :", "Porte d'entr\195\169e", function(name)
                    takeOne(player, "LastSignal.DoorSensor")
                    LastSignal.send(player, "sensorAdd", { x = x, y = y, z = z, name = name, kind = "door" })
                end)
            end)
        end
    end

    -- Alarme de la maison (alarmes du jeu de base) reliée au téléphone.
    if buildingAlarmed(square) then
        local opt = context:addOption("Relier l'alarme de la maison au t\195\169l\195\169phone", nil, function()
            LastSignal.doAction(player, 400, "Craft", function(p)
                LastSignal.send(p, "sensorAdd", { x = x, y = y, z = z, name = "Alarme de la maison", kind = "alarm" })
                LastSignal.addXP(p, Perks.Electricity, 6)
            end)
        end)
        if LastSignal.perkLevel(player, Perks.Electricity) < 2 or not has(player, "Base.Screwdriver") then
            disable(opt, "\195\137lectricit\195\169 2 et un tournevis.")
        end
    end

    -- Installations posées à côté.
    for _, e in ipairs(installsNear(x, y, 2)) do addInstallMenu(context, player, e) end

    -- Outils de test (mode debug) : grands sites et cabines.
    if isDebugEnabled() then
        local sub = ISContextMenu:getNew(context)
        context:addSubMenu(context:addOption("[Test] Last Signal : sites"), sub)
        sub:addOption("Cr\195\169er ici la station de Pigtail Road (grand relais)", nil, function()
            LastSignal.send(player, "relayRegister", { test = true, x = x, y = y, z = z, name = "Station relais de Pigtail Road", kind = "major" })
            print("[LastSignal] Pigtail Road : " .. x .. ", " .. y .. ", " .. z)
        end)
        sub:addOption("Cr\195\169er ici le central t\195\169l\195\169phonique (Otter Creek)", nil, function()
            LastSignal.send(player, "relayRegister", { test = true, x = x, y = y, z = z, name = "Central d'Otter Creek", kind = "exchange" })
            print("[LastSignal] Central Otter Creek : " .. x .. ", " .. y .. ", " .. z)
        end)
        sub:addOption("Cr\195\169er ici une station de radio (diffusion)", nil, function()
            LastSignal.send(player, "relayRegister", { test = true, x = x, y = y, z = z, name = "Station de radio", kind = "broadcast" })
            print("[LastSignal] Station de radio : " .. x .. ", " .. y .. ", " .. z)
        end)
        for _, obj in ipairs(objects) do
            local name = spriteName(obj)
            if name then
                sub:addOption("Sprite : " .. name .. " (en faire une cabine)", nil, function()
                    print("[LastSignal] Sprite cabine : " .. name)
                    LastSignal.send(player, "paySprite", { sprite = name })
                end)
            end
        end
        sub:addOption("Balayer 30 m (armoires de relais)", nil, function()
            player:Say(LastSignal.scanRelays(player, 30) .. " local(aux) rep\195\169r\195\169(s)")
        end)
    end
end
Events.OnFillWorldObjectContextMenu.Add(onFillWorldMenu)

-- ---------- Toutes les 10 minutes : état des installations proches ----------
local function findObject(t, test)
    local sq = getCell():getGridSquare(t.x, t.y, t.z or 0)
    if not sq then return nil, nil end
    local objs = sq:getObjects()
    for i = 0, objs:size() - 1 do
        local o = objs:get(i)
        if test(o) then return o, sq end
    end
    return nil, sq
end
LastSignal.findWorldObject = findObject
LastSignal.isGeneratorObject = isGenerator
LastSignal.isGarageObject = isGarage

local function countPlayers(x, y, radius, me)
    local n = 0
    local players = getOnlinePlayers and getOnlinePlayers()
    if not players then return 0 end
    for i = 0, players:size() - 1 do
        local p = players:get(i)
        if p ~= me and LastSignal.distance(x, y, p:getX(), p:getY()) <= radius then n = n + 1 end
    end
    return n
end

local function everyTenMinutes()
    local player = getPlayer()
    if not player then return end
    local px, py = player:getX(), player:getY()
    local d = W.data()
    for tbl, _ in pairs(TABLE_LABELS) do
        for id, t in pairs(d[tbl]) do
            if LastSignal.distance(px, py, t.x, t.y) < 60 then
                local sq = getCell():getGridSquare(t.x, t.y, t.z or 0)
                if sq then
                    local args = { tbl = tbl, id = id, powered = LastSignal.hasPower(sq) }
                    if tbl == "cameras" then
                        args.zombies = LastSignal.countZombies(t.x, t.y, 15)
                        args.players = countPlayers(t.x, t.y, 15, player)
                    elseif tbl == "generators" then
                        local g = findObject(t, isGenerator)
                        args.running = g and (LastSignal.call(g, "isActivated") == true) or false
                    elseif tbl == "garages" then
                        local g = findObject(t, isGarage)
                        args.open = g and doorOpen(g) or false
                    end
                    LastSignal.send(player, "installState", args)
                end
            end
        end
    end
    -- Capteurs d'ouverture et alarmes de maison.
    for id, s in pairs(d.sensors) do
        if (s.kind == "door" or s.kind == "alarm") and LastSignal.distance(px, py, s.x, s.y) < 80 then
            local n
            if s.kind == "door" then
                local door = findObject(s, isDoor)
                n = (door and doorOpen(door)) and 1 or 0
            else
                -- Zombies et autres joueurs (le joueur de ce PC ne déclenche pas l'alarme qu'il surveille).
                n = LastSignal.countZombies(s.x, s.y, 12) + countPlayers(s.x, s.y, 12, player)
            end
            if n ~= (s.lastCount or 0) then LastSignal.send(player, "sensorAlert", { id = id, count = n }) end
        end
    end
end
Events.EveryTenMinutes.Add(everyTenMinutes)
