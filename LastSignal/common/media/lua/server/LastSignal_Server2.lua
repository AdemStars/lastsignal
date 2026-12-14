-- Last Signal : les ordres du serveur ajoutés au lot 8.
-- SOS (vrais et faux), pare-feu, installations (antenne, parabole, serveur de données, pont radio,
-- brouilleur fixe, caméras), dictaphone, groupes et tableau de faction, appels, clés retirées,
-- position des téléphones (Localiser), générateurs et portes de garage de l'app Maison.
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_Server"

local S = LastSignal.Server
local H = S.H
local W = LastSignal.World
local save, notify, trim = S.save, S.notify, S.trim

local function round(v) return math.floor(v + 0.5) end

-- ---------- SOS ----------
-- Un SOS part vers tous les joueurs couverts par le réseau. Un faux SOS (Flipper Zero) aussi :
-- seul un Flipper Zero sait les reconnaître.
function H.sos(player, args)
    local name = LastSignal.playerName(player)
    local sos = { from = args.fake and "Inconnu" or name, by = name, x = round(args.x), y = round(args.y),
        h = LastSignal.hours(), fake = args.fake == true, text = args.text }
    table.insert(W.data().sos, sos)
    trim(W.data().sos, 12)
    save()
    local msg = "SOS ! Position " .. sos.x .. ", " .. sos.y .. (args.text and (" : " .. args.text) or "")
    for _, p in ipairs(S.allPlayers()) do
        if p ~= player and W.reach(p) > 0 then
            S.deliver(p, "SOS " .. sos.from, msg)
        end
    end
    notify(player, args.fake and "Faux SOS envoy\195\169" or "SOS envoy\195\169")
end

-- ---------- Pare-feu (depuis un ordinateur) ----------
function H.firewall(player, args)
    local r = W.data().relays[args.id]
    if not r then return end
    if r.owner and r.owner ~= LastSignal.playerName(player) then notify(player, "Ce r\195\169seau n'est pas \195\160 toi") return end
    r.firewall = math.min(3, (r.firewall or 0) + 1)
    save()
    notify(player, "Pare-feu niveau " .. r.firewall .. " sur " .. r.name)
end

-- ---------- Installations posées par les joueurs ----------
-- Antenne relais construite (publique, grande portée) ou parabole satellite.
function H.installRelay(player, args)
    local kind = args.kind
    if kind ~= "antenna" and kind ~= "satellite" then return end
    local id = W.relayId(args.x, args.y, args.z)
    W.data().relays[id] = { id = id, x = args.x, y = args.y, z = args.z or 0, name = args.name or "Antenne",
        kind = kind, radius = W.RADIUS[kind], repaired = true, powered = false,
        owner = LastSignal.playerName(player), members = {}, log = {} }
    save()
    notify(player, (kind == "satellite" and "Parabole install\195\169e : " or "Antenne install\195\169e : ") .. (args.name or ""))
end

-- Tables génériques : serveurs de données, ponts radio, caméras, brouilleurs fixes,
-- générateurs et portes de garage connectés.
local TABLES = { servers = true, bridges = true, cameras = true, jammers = true, generators = true, garages = true }

function H.installAdd(player, args)
    if not TABLES[args.tbl] then return end
    local id = W.newId(args.tbl)
    W.data()[args.tbl][id] = { id = id, x = args.x, y = args.y, z = args.z or 0, name = args.name,
        owner = LastSignal.playerName(player), powered = false, fixed = args.tbl == "jammers" or nil,
        radius = args.tbl == "jammers" and 150 or nil, h = LastSignal.hours() }
    save()
    notify(player, "Install\195\169 : " .. (args.name or args.tbl))
end

function H.installRemove(player, args)
    if not TABLES[args.tbl] then return end
    W.data()[args.tbl][args.id] = nil
    save()
end

-- Le joueur qui est à côté indique si l'installation a du courant (et pour les caméras, ce qu'elles voient).
function H.installState(player, args)
    if not TABLES[args.tbl] then return end
    local t = W.data()[args.tbl][args.id]
    if not t then return end
    local changed = false
    for _, k in ipairs({ "powered", "zombies", "players", "running", "open" }) do
        if args[k] ~= nil and t[k] ~= args[k] then t[k] = args[k]; changed = true end
    end
    t.seenH = LastSignal.hours()
    -- Alerte d'une caméra : beaucoup de zombies dans le champ.
    if args.tbl == "cameras" and (args.zombies or 0) >= 5 and (LastSignal.hours() - (t.alertH or 0)) >= 1 then
        t.alertH = LastSignal.hours()
        local owner = t.owner and S.findPlayer(t.owner)
        local text = (t.name or "Cam\195\169ra") .. " : " .. args.zombies .. " zombies dans le champ."
        if owner then S.deliver(owner, "Cam\195\169ra", text)
        elseif LastSignal.Companion then LastSignal.Companion.offlineAlert(t.owner, "Cam\195\169ra", text) end
    end
    if changed then save() end
end

-- ---------- Dictaphone : messages vocaux laissés dans le monde ----------
function H.voiceAdd(player, args)
    table.insert(W.data().voices, { author = LastSignal.playerName(player), text = args.text,
        x = round(args.x), y = round(args.y), z = args.z or 0, h = LastSignal.hours() })
    trim(W.data().voices, 60)
    save()
    notify(player, "Message vocal enregistr\195\169 ici")
end

-- ---------- Groupes (factions) et tableau du groupe ----------
local function group(name) return W.data().groups[name] end

function H.groupNew(player, args)
    if not args.name or group(args.name) then notify(player, "Ce nom de groupe est d\195\169j\195\160 pris") return end
    local me = LastSignal.playerName(player)
    W.data().groups[args.name] = { name = args.name, leader = me, password = args.password,
        members = { [me] = true }, board = {} }
    save()
    notify(player, "Groupe \194\171 " .. args.name .. " \194\187 cr\195\169\195\169")
end

function H.groupJoin(player, args)
    local g = group(args.name)
    if not g then notify(player, "Groupe introuvable") return end
    if g.password and g.password ~= args.password then notify(player, "Mauvais code") return end
    g.members[LastSignal.playerName(player)] = true
    save()
    notify(player, "Tu as rejoint \194\171 " .. g.name .. " \194\187")
end

function H.groupLeave(player, args)
    local g = group(args.name)
    if not g then return end
    local me = LastSignal.playerName(player)
    local target = args.kick or me
    if target ~= me and g.leader ~= me then return end
    g.members[target] = nil
    if next(g.members) == nil then W.data().groups[args.name] = nil
    elseif g.leader == target then g.leader = next(g.members) end
    save()
end

function H.groupSend(player, args)
    local g = group(args.name)
    if not g then return end
    local me = LastSignal.playerName(player)
    if not g.members[me] then return end
    g.chat = g.chat or {}
    table.insert(g.chat, { from = me, text = args.text, h = LastSignal.hours() })
    trim(g.chat, 40)
    save()
    for _, p in ipairs(S.allPlayers()) do
        local pn = LastSignal.playerName(p)
        if pn ~= me and g.members[pn] and W.reach(p) > 0 then
            S.deliver(p, "[" .. g.name .. "] " .. me, args.text)
        end
    end
end

function H.boardAdd(player, args)
    local g = group(args.name)
    if not g or not g.members[LastSignal.playerName(player)] then return end
    table.insert(g.board, { kind = args.kind, text = args.text, author = LastSignal.playerName(player), h = LastSignal.hours() })
    trim(g.board, 30)
    save()
end

function H.boardRemove(player, args)
    local g = group(args.name)
    if not g or not g.members[LastSignal.playerName(player)] then return end
    table.remove(g.board, args.index)
    save()
end

-- ---------- Appels (simulés) ----------
-- L'appel sonne chez l'autre joueur ; les paroles passent comme des messages marqués "appel".
function H.call(player, args)
    -- On appelle un numéro : le serveur trouve qui porte ce téléphone.
    local entry = S.numbers and S.numbers()[args.to]
    local target = entry and S.findPlayer(entry.owner) or S.findPlayer(args.to)
    local me = args.from or LastSignal.playerName(player)
    if not target then notify(player, tostring(args.to) .. " ne r\195\169pond pas") return end
    if W.reach(target) == 0 then notify(player, tostring(args.to) .. " n'a pas de r\195\169seau") return end
    local payload = { from = me, state = args.state or "ring", text = args.text }
    if isServer() then
        sendServerCommand(target, "LastSignal", "call", payload)
    elseif LastSignal.Calls then
        LastSignal.Calls.receive(target, payload)
    end
end

-- ---------- Clés partagées : retirer une clé ----------
function H.keyRevoke(player, args)
    local target = S.findPlayer(args.to)
    if not target then return end
    if isServer() then
        sendServerCommand(target, "LastSignal", "keyRevoke", { keyId = args.keyId })
    elseif LastSignal.Keys and LastSignal.Keys.revoke then
        LastSignal.Keys.revoke(target, args.keyId)
    end
    S.deliver(target, LastSignal.playerName(player), "J'ai retir\195\169 ta cl\195\169 : " .. tostring(args.name))
end

-- ---------- Voitures : boîtier connecté, portes, démarrage ----------
local function carById(id)
    return id and getVehicleById and getVehicleById(id) or nil
end

-- Installer / retirer le boîtier (le client a déjà pris / rendu l'objet).
function H.carBox(player, args)
    local v = carById(args.vehicle)
    if not v then return end
    v:getModData().lsBox = args.on == true or nil
    LastSignal.call(v, "transmitModData")
    notify(player, args.on and "Bo\195\174tier connect\195\169 install\195\169" or "Bo\195\174tier connect\195\169 retir\195\169")
end

-- Verrouiller / déverrouiller toutes les portes (comme le fait le jeu, porte par porte).
function H.carLock(player, args)
    local v = carById(args.vehicle)
    if not v then return end
    local lock = args.lock == true
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        local door = part and part:getDoor()
        if door and not door:isLockBroken() then
            door:setLocked(lock)
            LastSignal.call(v, "transmitPartDoor", part)
        end
    end
end

-- Démarrer (ou couper) le moteur avec la clé du téléphone : il faut être au volant.
function H.carStart(player, args)
    local v = carById(args.vehicle)
    if not v or player:getVehicle() ~= v or not v:isDriver(player) then return end
    if args.stop then
        if v:isEngineRunning() then LastSignal.call(v, "shutOff") end
        return
    end
    if not (v:getModData().lsBox == true) then
        notify(player, "Pas de bo\195\174tier connect\195\169 dans cette voiture")
        return
    end
    if not v:isEngineRunning() then v:tryStartEngine(true) end
end

-- ---------- Localiser mon téléphone ----------
function H.phonePos(player, args)
    W.data().phones[args.id] = { owner = LastSignal.playerName(player), label = args.label,
        x = round(args.x), y = round(args.y), h = LastSignal.hours() }
    save()
end

-- ---------- Pont radio : un talkie-walkie parle au réseau téléphonique ----------
function H.radioSay(player, args)
    local me = LastSignal.playerName(player)
    local bridge = nil
    for _, b in pairs(W.data().bridges) do
        if b.powered and LastSignal.distance(player:getX(), player:getY(), b.x, b.y) <= 1500 then bridge = b break end
    end
    if not bridge then notify(player, "Aucun pont radio en marche \195\160 port\195\169e") return end
    for _, p in ipairs(S.allPlayers()) do
        if p ~= player and W.reach(p) > 0 then
            S.deliver(p, "Radio (" .. me .. ")", args.text)
        end
    end
    notify(player, "Message pass\195\169 sur le r\195\169seau")
end

-- ---------- Cabines téléphoniques : sprites "appris" en mode debug ----------
function H.paySprite(player, args)
    if not args.sprite then return end
    W.data().paySprites[args.sprite] = true
    save()
    notify(player, "Sprite de cabine enregistr\195\169")
end

-- ---------- Stations de radio remises en marche : météo et alertes chaque matin ----------
local function weatherText()
    local cm = getClimateManager and getClimateManager()
    if not cm then return "M\195\169t\195\169o indisponible." end
    local temp = LastSignal.call(cm, "getTemperature") or 0
    local rain = LastSignal.call(cm, "getPrecipitationIntensity") or 0
    local fog = LastSignal.call(cm, "getFogIntensity") or 0
    local sky = rain > 0.2 and "pluie" or (fog > 0.3 and "brouillard" or "temps sec")
    return "Bulletin du matin : " .. math.floor(temp + 0.5) .. " degr\195\169s, " .. sky .. ". Restez \195\160 l'abri des hordes."
end

local function morningBroadcast()
    if isClient() then return end
    if getGameTime():getHour() ~= 8 then return end
    local station = nil
    for _, r in pairs(W.data().relays) do
        if r.kind == "broadcast" and W.relayActive(r) then station = r break end
    end
    if not station then return end
    for _, p in ipairs(S.allPlayers()) do
        if W.reach(p) > 0 then
            S.deliver(p, station.name or "Radio Knox", weatherText())
        end
    end
end
Events.EveryHours.Add(morningBroadcast)

-- ---------- Ordinateurs (lot 11) ----------
-- Serveur de fichiers : un document publié par un joueur, lisible sur tous les ordinateurs en ligne.
function H.fileShare(player, args)
    if type(args.title) ~= "string" or type(args.text) ~= "string" then return end
    local d = W.data()
    table.insert(d.files, { title = string.sub(args.title, 1, 60), text = string.sub(args.text, 1, 2000),
        author = LastSignal.playerName(player), h = LastSignal.hours() })
    trim(d.files, 40)
    save()
end

-- Au premier allumage d'un PC du jeu verrouillé, son mot de passe est noté sur un post-it
-- rangé dans un meuble proche (même étage, 8 cases au plus). Pas de meuble : rien.
function H.pcPostIt(player, args)
    local cell = getCell()
    if not cell or not args.pass then return end
    local x, y, z = math.floor(args.x or 0), math.floor(args.y or 0), math.floor(args.z or 0)
    local best, bestDist = nil, 999
    for dx = -8, 8 do
        for dy = -8, 8 do
            local sq = cell:getGridSquare(x + dx, y + dy, z)
            if sq then
                local objects = sq:getObjects()
                for i = 0, objects:size() - 1 do
                    local obj = objects:get(i)
                    local cont = LastSignal.call(obj, "getContainer")
                    local dist = math.abs(dx) + math.abs(dy)
                    if cont and dist > 0 and dist < bestDist then best, bestDist = cont, dist end
                end
            end
        end
    end
    if not best then return end
    local item = best:AddItem("LastSignal.PostIt")
    if not item then return end
    item:getModData().pcPass = args.pass
    item:getModData().pcOwner = args.owner
    if isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, best, item) end
end
