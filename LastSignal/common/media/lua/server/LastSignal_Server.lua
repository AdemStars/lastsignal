-- Last Signal : la partie "serveur".
-- Toutes les décisions qui touchent plusieurs joueurs passent ici : SMS, relais, réseaux privés,
-- piratage, capteurs, forum, photos... En solo, ce fichier tourne aussi (le jeu est son propre serveur).
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_Pos"

LastSignal.Server = LastSignal.Server or {}
local S = LastSignal.Server
local W = LastSignal.World

local DIRECT_RANGE = 300 -- "mode direct" : deux téléphones proches se parlent sans antenne

-- ---------- Outils ----------
local function save()
    if isServer() then ModData.transmit(W.KEY) end
end

local function allPlayers()
    local list = {}
    local players = getOnlinePlayers and getOnlinePlayers()
    if players and players:size() > 0 then
        for i = 0, players:size() - 1 do table.insert(list, players:get(i)) end
    elseif getPlayer and getPlayer() then
        table.insert(list, getPlayer())
    end
    return list
end

function S.findPlayer(name)
    for _, p in ipairs(allPlayers()) do
        if LastSignal.playerName(p) == name then return p end
    end
    return nil
end

-- Envoie un SMS au client de "target" (payload : from, text, et to = numéro visé si c'est un SMS de joueur).
function S.sendSms(target, payload)
    if isServer() then
        sendServerCommand(target, "LastSignal", "sms", payload)
    elseif LastSignal.SMS then
        LastSignal.SMS.receive(target, payload)
    end
end

-- Fait arriver un message du réseau (alerte, groupe, capteur...) sur le téléphone de "target".
function S.deliver(target, from, text)
    S.sendSms(target, { from = from, text = text })
end

-- Annuaire des numéros (qui a quel téléphone) et messagerie du réseau.
-- La messagerie n'est pas envoyée aux joueurs : elle reste sur le serveur (messages privés).
function S.numbers()
    local d = W.data()
    d.numbers = d.numbers or {}
    return d.numbers
end

function S.mailbox()
    return ModData.getOrCreate("LastSignalMail")
end

-- Dépose un SMS chez le porteur du numéro s'il a du réseau, sinon sur la messagerie. Renvoie true si livré.
function S.deliverNumber(number, payload)
    local entry = S.numbers()[number]
    local target = entry and S.findPlayer(entry.owner)
    payload.to = number
    if target and W.reach(target) > 0 then
        S.sendSms(target, payload)
        return true
    end
    local box = S.mailbox()
    box[number] = box[number] or {}
    table.insert(box[number], payload)
    while #box[number] > 30 do table.remove(box[number], 1) end
    return false
end

local function notify(player, text)
    if isServer() then
        sendServerCommand(player, "LastSignal", "notify", { text = text })
    elseif LastSignal.notify then
        LastSignal.notify(player, text)
    end
end

local function trim(list, max)
    while #list > max do table.remove(list, 1) end
end

-- ---------- Les ordres ----------
local H = {}
-- Les autres fichiers serveur (LastSignal_Server2.lua...) ajoutent leurs ordres ici.
S.H = H
S.save, S.notify, S.allPlayers, S.trim = save, notify, allPlayers, trim

-- SMS entre joueurs : on écrit à un NUMÉRO (celui du téléphone), pas à un joueur.
function H.sms(player, args)
    local name = LastSignal.playerName(player)
    local from = args.hidden and "Num\195\169ro masqu\195\169" or (args.from or name)
    local entry = S.numbers()[args.to]
    -- Ancien format (nom de joueur) : on cherche le joueur directement.
    local target = entry and S.findPlayer(entry.owner) or S.findPlayer(args.to)
    if not entry and not target then
        notify(player, "Le num\195\169ro " .. tostring(args.to) .. " n'est pas attribu\195\169")
        return
    end
    local bars, _, relay = W.playerCoverage(player)
    -- Une position peut voyager avec le message (LastSignal_Pos.lua).
    local payload = { from = from, text = args.text, pos = LastSignal.Pos and LastSignal.Pos.clean(args.pos) or nil }
    if bars == 0 then
        -- Pas d'antenne : on tente le mode direct si le destinataire est tout proche.
        if target and not W.jammed(player:getX(), player:getY())
            and LastSignal.distance(player:getX(), player:getY(), target:getX(), target:getY()) <= DIRECT_RANGE then
            payload.to = entry and args.to or nil
            S.sendSms(target, payload)
        else
            notify(player, "Pas de r\195\169seau : message non envoy\195\169")
        end
        return
    end
    if entry then
        if not S.deliverNumber(args.to, payload) then
            notify(player, "Message en attente : " .. args.to .. " est hors r\195\169seau")
        end
    else
        if W.reach(target) == 0 then
            notify(player, tostring(args.to) .. " n'a pas de r\195\169seau")
            return
        end
        S.sendSms(target, payload)
    end
    -- Les messages qui passent par un réseau privé laissent une trace (piratage niveau 3).
    if relay and W.relayLocked(relay) then
        relay.log = relay.log or {}
        table.insert(relay.log, { from = from, to = args.to, text = args.text, h = LastSignal.hours() })
        trim(relay.log, 15)
        save()
    end
end

-- Un téléphone reçoit son numéro : on note qui le porte.
function H.numberRegister(player, args)
    if not LastSignal.isNumber(args.number) then return end
    local name = LastSignal.playerName(player)
    S.numbers()[args.number] = { owner = name, h = LastSignal.hours(), op = args.op }
    if args.op then
        W.data().simOps = W.data().simOps or {}
        W.data().simOps[name] = args.op
    end
    save()
end

-- La SIM du téléphone actif a changé (mise, retirée, code PIN) : on note son opérateur.
-- Sans opérateur = pas de SIM utilisable ("none") : le joueur ne reçoit plus rien.
function H.simState(player, args)
    W.data().simOps = W.data().simOps or {}
    W.data().simOps[LastSignal.playerName(player)] = args.op or "none"
    save()
end

-- Le téléphone visé n'est plus sur ce joueur : le message retourne sur la messagerie.
function H.smsKeep(player, args)
    if not LastSignal.isNumber(args.to) then return end
    local box = S.mailbox()
    box[args.to] = box[args.to] or {}
    table.insert(box[args.to], { from = args.from, text = args.text, to = args.to, pos = LastSignal.Pos and LastSignal.Pos.clean(args.pos) or nil })
end

-- Relever la messagerie : le joueur porte ces téléphones (il devient leur porteur pour l'annuaire).
function H.smsFetch(player, args)
    local name = LastSignal.playerName(player)
    local changed = false
    if args.op then
        W.data().simOps = W.data().simOps or {}
        if W.data().simOps[name] ~= args.op then W.data().simOps[name] = args.op ; changed = true end
    end
    for _, n in ipairs(args.numbers or {}) do
        if LastSignal.isNumber(n) then
            local entry = S.numbers()[n]
            if not entry or entry.owner ~= name then
                S.numbers()[n] = { owner = name, h = LastSignal.hours(), op = entry and entry.op or nil }
                changed = true
            end
        end
    end
    if changed then save() end
    if W.reach(player) == 0 then return end
    local box = S.mailbox()
    for _, n in ipairs(args.numbers or {}) do
        local list = box[n]
        if list and #list > 0 then
            box[n] = nil
            for _, p in ipairs(list) do
                p.to = n
                S.sendSms(player, p)
            end
        end
    end
end

-- Donner son numéro aux joueurs à moins de 6 m.
function H.shareNumber(player, args)
    local count = 0
    for _, p in ipairs(allPlayers()) do
        if p ~= player and LastSignal.distance(player:getX(), player:getY(), p:getX(), p:getY()) <= 6 then
            local card = { name = args.name, number = args.number }
            if isServer() then
                sendServerCommand(p, "LastSignal", "contactCard", card)
            elseif LastSignal.SMS then
                LastSignal.SMS.receiveCard(p, card)
            end
            count = count + 1
        end
    end
    if count > 0 then
        notify(player, "Num\195\169ro donn\195\169 \195\160 " .. count .. " personne(s)")
    else
        notify(player, "Personne n'est assez pr\195\168s pour prendre ton num\195\169ro")
    end
end

-- Relais : enregistrement automatique d'un local technique découvert.
function H.relayRegister(player, args)
    -- On retient le sprite même si un relais existe déjà tout près.
    if args.sprite then W.data().sprites[args.sprite] = true end
    local near, d = W.relayNear(args.x, args.y, args.test and 3 or 25)
    if near then
        -- Menu [Test] : on change la sorte du relais déjà là (ex. local technique -> siège AmeriGlobe).
        if args.test and args.kind and near.kind ~= args.kind then
            near.kind, near.name, near.radius = args.kind, args.name or near.name, W.RADIUS[args.kind]
            notify(player, "[Test] " .. near.name .. " : relais modifi\195\169 (" .. near.x .. ", " .. near.y .. ")")
        elseif args.test then
            notify(player, "[Test] D\195\169j\195\160 un relais ici : " .. tostring(near.name) .. " \195\160 " .. math.floor(d) .. " m")
        end
        save()
        return
    end
    local id = W.relayId(args.x, args.y, args.z)
    W.data().relays[id] = { id = id, x = args.x, y = args.y, z = args.z or 0,
        name = args.name or "Local technique", kind = args.kind or "minor",
        radius = W.RADIUS[args.kind or "minor"], repaired = false, powered = false, members = {}, log = {} }
    if args.test then notify(player, "[Test] Relais cr\195\169\195\169 : " .. W.data().relays[id].name .. " (" .. args.x .. ", " .. args.y .. ")") end
    save()
end

function H.relayRepair(player, args)
    local r = W.data().relays[args.id]
    if not r then return end
    r.repaired = true
    save()
    notify(player, r.name .. " : r\195\169par\195\169")
    if r.kind == "hq" or r.kind == "major" then
        S.deliver(player, "AmeriGlobe", "Merci, technicien. " .. r.name .. " r\195\169pond de nouveau. Le r\195\169seau revient autour de vous.")
    end
end

function H.relayPower(player, args)
    local r = W.data().relays[args.id]
    if not r or r.powered == args.powered then return end
    r.powered = args.powered
    save()
end

function H.relayPrivate(player, args)
    local id = W.relayId(args.x, args.y, args.z)
    local name = LastSignal.playerName(player)
    W.data().relays[id] = { id = id, x = args.x, y = args.y, z = args.z or 0, name = args.name,
        kind = "private", radius = W.RADIUS.private, repaired = true, powered = args.powered == true,
        owner = name, password = args.password, members = { [name] = true }, log = {} }
    save()
    notify(player, "R\195\169seau priv\195\169 \194\171 " .. args.name .. " \194\187 cr\195\169\195\169")
end

function H.relayJoin(player, args)
    local r = W.data().relays[args.id]
    if not r then return end
    if r.password == args.password then
        r.members[LastSignal.playerName(player)] = true
        save()
        notify(player, "Connect\195\169 \195\160 " .. r.name)
    else
        notify(player, "Mot de passe incorrect")
    end
end

function H.relayRemove(player, args)
    local r = W.data().relays[args.id]
    if r and r.owner == LastSignal.playerName(player) then
        W.data().relays[args.id] = nil
        save()
        notify(player, "R\195\169seau supprim\195\169")
    end
end

-- Piratage avec le Flipper Zero : le serveur vérifie la compétence en Électricité.
function H.relayHack(player, args)
    local r = W.data().relays[args.id]
    if not r then return end
    local level = LastSignal.perkLevel(player, Perks.Electricity)
    -- Un pare-feu (installé depuis un ordinateur) rend le piratage plus difficile.
    local extra = r.firewall or 0
    local need = ({ listen = 3, join = 5, cut = 7 })[args.action] or 99
    if level < need + extra then
        notify(player, "Comp\195\169tence insuffisante (\195\137lectricit\195\169 " .. (need + extra) .. " requise)")
        return
    end
    local name = LastSignal.playerName(player)
    if args.action == "join" then
        r.members[name] = true
        notify(player, "Infiltr\195\169 dans " .. r.name)
    elseif args.action == "cut" then
        r.disabledUntil = LastSignal.hours() + 24
        notify(player, r.name .. " coup\195\169 pour 24 heures")
    end
    -- Le journal du réseau garde la trace, et le propriétaire reçoit une alerte.
    r.intrusions = r.intrusions or {}
    table.insert(r.intrusions, { h = LastSignal.hours(), action = args.action })
    trim(r.intrusions, 10)
    local owner = r.owner and S.findPlayer(r.owner)
    if owner and owner ~= player then
        local what = ({ listen = "\195\169coute", join = "connexion pirate", cut = "coupure \195\160 distance" })[args.action] or "intrusion"
        S.deliver(owner, r.name, "Alerte du r\195\169seau : " .. what .. " d\195\169tect\195\169e.")
    elseif r.owner and r.owner ~= LastSignal.playerName(player) and LastSignal.Companion then
        local what = ({ listen = "\195\169coute", join = "connexion pirate", cut = "coupure \195\160 distance" })[args.action] or "intrusion"
        LastSignal.Companion.offlineAlert(r.owner, r.name, "Alerte du r\195\169seau : " .. what .. " d\195\169tect\195\169e.")
    end
    save()
end

-- Brouilleur : position et durée envoyées toutes les 10 minutes par le joueur qui le porte.
function H.jammer(player, args)
    local j = W.data().jammers
    if args.on then
        j[args.id] = { x = args.x, y = args.y, untilH = LastSignal.hours() + 0.5 }
    else
        j[args.id] = nil
    end
    save()
end

-- Capteurs de mouvement (alarmes de la maison).
function H.sensorAdd(player, args)
    local id = W.newId("capteur")
    W.data().sensors[id] = { id = id, x = args.x, y = args.y, z = args.z, name = args.name,
        owner = LastSignal.playerName(player), lastCount = 0, lastH = 0, kind = args.kind }
    save()
end

function H.sensorAlert(player, args)
    local s = W.data().sensors[args.id]
    if not s then return end
    local now = LastSignal.hours()
    s.lastCount = args.count
    s.seenH = now
    if args.count > 0 and now - (s.lastH or 0) >= 1 then
        s.lastH = now
        local owner = S.findPlayer(s.owner)
        if owner then
            local text = s.name .. " : " .. args.count .. " zombie(s) d\195\169tect\195\169(s) !"
            if s.kind == "door" then text = s.name .. " : la porte vient de s'ouvrir !" end
            if s.kind == "alarm" then text = s.name .. " : intrusion ! (" .. args.count .. " pr\195\169sence(s))" end
            S.deliver(owner, "Maison", text)
        elseif LastSignal.Companion then
            -- Propriétaire déconnecté : seule l'app compagnon le prévient.
            local text = s.name .. " : " .. args.count .. " zombie(s) d\195\169tect\195\169(s) !"
            if s.kind == "door" then text = s.name .. " : la porte vient de s'ouvrir !" end
            if s.kind == "alarm" then text = s.name .. " : intrusion ! (" .. args.count .. " pr\195\169sence(s))" end
            LastSignal.Companion.offlineAlert(s.owner, "Maison", text)
        end
    end
    save()
end

function H.sensorRemove(player, args)
    W.data().sensors[args.id] = nil
    save()
end

-- Lampes connectées (prises intelligentes).
function H.lightAdd(player, args)
    local id = W.newId("lampe")
    W.data().lights[id] = { id = id, x = args.x, y = args.y, z = args.z, name = args.name,
        owner = LastSignal.playerName(player) }
    save()
end

-- Traceurs GPS cachés dans les véhicules.
function H.trackerAdd(player, args)
    local id = W.newId("traceur")
    W.data().trackers[id] = { id = id, vehicle = args.vehicle, name = args.name, x = args.x, y = args.y,
        owner = LastSignal.playerName(player), seenH = LastSignal.hours() }
    save()
end

function H.trackerPos(player, args)
    local t = W.data().trackers[args.id]
    if not t then return end
    t.x, t.y, t.seenH = args.x, args.y, LastSignal.hours()
    save()
end

-- Téléphone leurre : il sonnera plus tard pour attirer les zombies.
function H.decoyAdd(player, args)
    table.insert(W.data().decoys, { x = args.x, y = args.y, z = args.z, atH = args.atH })
    save()
end

function H.decoyDone(player, args)
    table.remove(W.data().decoys, args.index)
    save()
end

-- Forum des survivants (ordinateurs).
function H.forumNew(player, args)
    table.insert(W.data().forum, { title = args.title, author = LastSignal.playerName(player),
        posts = { { author = LastSignal.playerName(player), text = args.text, h = LastSignal.hours() } } })
    trim(W.data().forum, 30)
    save()
end

function H.forumReply(player, args)
    local t = W.data().forum[args.index]
    if not t then return end
    table.insert(t.posts, { author = LastSignal.playerName(player), text = args.text, h = LastSignal.hours() })
    trim(t.posts, 40)
    save()
end

-- Instants : photos partagées.
function H.feedPost(player, args)
    -- Photo : seulement un nom de fichier de l'appareil photo du mod (lastsignal_<nombre>.png).
    local photo = type(args.photo) == "string" and string.match(args.photo, "^lastsignal_%d+%.png$") or nil
    table.insert(W.data().feed, { author = LastSignal.playerName(player), caption = args.caption,
        x = args.x, y = args.y, zombies = args.zombies, place = args.place, photo = photo, h = LastSignal.hours(), likes = {} })
    trim(W.data().feed, 40)
    save()
end

function H.feedLike(player, args)
    local p = W.data().feed[args.index]
    if not p then return end
    p.likes[LastSignal.playerName(player)] = true
    save()
end

-- Route : signalements partagés (horde, danger, ravitaillement, refuge).
function H.reportAdd(player, args)
    table.insert(W.data().reports, { kind = args.kind, note = args.note, x = args.x, y = args.y,
        author = LastSignal.playerName(player), h = LastSignal.hours() })
    trim(W.data().reports, 30)
    save()
end

-- App Route : "toujours là" / "parti" sur un signalement (comme dans Waze).
-- "Toujours là" le garde 48 h de plus ; il disparaît si son auteur ou deux personnes disent "parti".
function H.reportVote(player, args)
    local list = W.data().reports
    local me = LastSignal.playerName(player)
    for i = #list, 1, -1 do
        local r = list[i]
        if r.x == args.x and r.y == args.y and math.abs((r.h or 0) - (tonumber(args.h) or 0)) < 0.01 then
            r.voters = r.voters or {}
            if r.voters[me] and r.author ~= me then return end
            r.voters[me] = true
            if args.still then
                r.h = LastSignal.hours()
                r.ok = (r.ok or 0) + 1
            else
                r.gone = (r.gone or 0) + 1
                if r.author == me or r.gone >= 2 then table.remove(list, i) end
            end
            save()
            return
        end
    end
end

-- Troc : petites annonces.
function H.marketAdd(player, args)
    table.insert(W.data().market, { author = LastSignal.playerName(player), text = args.text, h = LastSignal.hours() })
    trim(W.data().market, 30)
    save()
end

function H.marketRemove(player, args)
    local m = W.data().market[args.index]
    if m and m.author == LastSignal.playerName(player) then
        table.remove(W.data().market, args.index)
        save()
    end
end

-- Partage d'une clé de voiture numérique.
function H.keyShare(player, args)
    local target = S.findPlayer(args.to)
    if not target then notify(player, "Joueur introuvable") return end
    if isServer() then
        sendServerCommand(target, "LastSignal", "key", { keyId = args.keyId, name = args.name, from = LastSignal.playerName(player) })
    elseif LastSignal.Keys then
        LastSignal.Keys.receive(target, args.keyId, args.name, LastSignal.playerName(player))
    end
    S.deliver(target, LastSignal.playerName(player), "Je t'ai partag\195\169 la cl\195\169 : " .. args.name)
end

-- Démarrer une voiture avec la clé du téléphone (sans clé physique).
function H.hotwire(player, args)
    local vehicle = getVehicleById and getVehicleById(args.vehicle)
    if vehicle then
        LastSignal.call(vehicle, "setHotwired", true)
    end
end

-- "Dernier signal" : quand un joueur meurt avec un téléphone, tout le monde reçoit sa position.
function H.lastSignal(player, args)
    local name = args.name or LastSignal.playerName(player)
    for _, p in ipairs(allPlayers()) do
        if LastSignal.playerName(p) ~= name then
            S.deliver(p, name, "Dernier signal de " .. name .. " : position " .. math.floor(args.x) .. ", " .. math.floor(args.y) .. ".")
        end
    end
end

function S.handle(player, command, args)
    local fn = H[command]
    if fn then fn(player, args or {}) end
end

local function onClientCommand(module, command, player, args)
    if module ~= "LastSignal" then return end
    S.handle(player, command, args)
end
Events.OnClientCommand.Add(onClientCommand)

-- ---------- Tâches régulières du serveur ----------
local function onInit()
    W.data()
    W.ensureKnownRelays()
end
Events.OnInitGlobalModData.Add(onInit)

local function cleanup()
    if isClient() then return end
    local d = W.data()
    local now = LastSignal.hours()
    for id, j in pairs(d.jammers) do
        if not j.fixed and (j.untilH or 0) < now then d.jammers[id] = nil end
    end
    for i = #d.reports, 1, -1 do
        if now - d.reports[i].h > 48 then table.remove(d.reports, i) end
    end
end
Events.EveryHours.Add(cleanup)
