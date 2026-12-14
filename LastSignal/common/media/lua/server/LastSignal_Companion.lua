-- Last Signal : l'app compagnon, lot A (les fichiers).
-- Le Lua du jeu ne peut pas aller sur Internet, mais il peut écrire des fichiers texte dans Zomboid/Lua/.
-- Ce fichier écrit deux fichiers que le programme compagnon (lot B) lira pour remplir la page web :
--   LastSignal_compagnon_etat.txt    : l'état de chaque joueur (téléphone, batterie, SMS, relais, capteurs)
--   LastSignal_compagnon_alertes.txt : les 200 dernières alertes, numérotées
-- Tout tourne côté serveur (en solo aussi : le jeu est son propre serveur).
-- Rien n'est écrit si l'option de bac à sable "App compagnon" est désactivée (c'est le réglage de base).
--
-- Format : une ligne par information, les champs séparés par "|".
-- Dans les textes, "|" et les retours à la ligne sont remplacés par des espaces.
-- La dernière ligne de chaque fichier est "FIN" : si elle manque, le fichier était en cours d'écriture.
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_Server"

LastSignal.Companion = LastSignal.Companion or {}
local C = LastSignal.Companion
local S = LastSignal.Server
local W = LastSignal.World

C.FILE_STATE  = "LastSignal_compagnon_etat.txt"
C.FILE_ALERTS = "LastSignal_compagnon_alertes.txt"
C.FORMAT      = 1    -- version du format, pour le programme compagnon
C.MAX_ALERTS  = 200
C.KEY         = "LastSignalCompanion"

-- ---------- Outils ----------
function C.enabled()
    return LastSignal.option("Companion", false) == true
end

-- Les données gardées avec la partie : numéro de la prochaine alerte, alertes, dernier état des téléphones.
function C.data()
    local d = ModData.getOrCreate(C.KEY)
    d.nextId = d.nextId or 1
    d.alerts = d.alerts or {}
    d.phones = d.phones or {}
    return d
end

-- Un champ propre : jamais de "|" ni de retour à la ligne.
function C.clean(value)
    if value == nil then return "" end
    if value == true then return "1" end
    if value == false then return "0" end
    local s = tostring(value)
    s = string.gsub(s, "[|\r\n]", " ")
    return s
end

-- Une ligne à partir de plusieurs champs (les champs vides sont permis).
function C.line(...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do
        parts[i] = C.clean((select(i, ...)))
    end
    return table.concat(parts, "|")
end

local function realTime()
    if getTimestamp then return getTimestamp() end
    return 0
end

local function round(v) return math.floor((v or 0) + 0.5) end

local function writeFile(name, lines)
    local w = getFileWriter(name, true, false)
    if not w then return false end
    for _, l in ipairs(lines) do w:write(l .. "\n") end
    w:write("FIN\n")
    w:close()
    return true
end

-- ---------- Alertes ----------
-- Règle d'Adi : plus de batterie, plus de téléphone. Le téléphone connu du joueur doit marcher.
-- Un joueur dont on ne connaît pas encore le téléphone reçoit l'alerte (premier lancement).
function C.phoneAlive(name)
    local p = C.data().phones[name]
    if not p then return true end
    return p.model ~= "" and (p.battery or 0) > 0 and p.works ~= false
end

-- kind : sms, capteur, camera, relais, reseau. from : qui envoie. text : le message.
function C.alert(name, kind, from, text)
    if not C.enabled() or isClient() or not name then return end
    if not C.phoneAlive(name) then return end
    local d = C.data()
    local id = d.nextId
    d.nextId = id + 1
    table.insert(d.alerts, C.line("A", id, realTime(), round(LastSignal.hours() * 60), name, kind, from, text))
    while #d.alerts > C.MAX_ALERTS do table.remove(d.alerts, 1) end
    C.alertsDirty = true
end

-- Sorte d'alerte d'après l'expéditeur d'un message du réseau.
local function kindOf(from)
    if from == "Maison" then return "capteur" end
    if from == "Cam\195\169ra" then return "camera" end
    for _, r in pairs(W.data().relays) do
        if r.name == from then return "relais" end
    end
    return "reseau"
end

-- On se branche sur l'envoi des messages : chaque message qui arrive au téléphone devient aussi une alerte.
-- SMS d'un joueur (payload.to) = "sms" ; message du réseau (S.deliver) = capteur, caméra, relais...
local baseSendSms = S.sendSms
function S.sendSms(target, payload)
    baseSendSms(target, payload)
    if payload and payload.to then
        C.alert(LastSignal.playerName(target), "sms", payload.from, payload.text)
    end
end

local baseDeliver = S.deliver
function S.deliver(target, from, text)
    baseDeliver(target, from, text)
    C.alert(LastSignal.playerName(target), kindOf(from), from, text)
end

-- Joueur déconnecté : le SMS attend sur la messagerie du réseau, mais le vrai téléphone est prévenu.
local baseDeliverNumber = S.deliverNumber
function S.deliverNumber(number, payload)
    local delivered = baseDeliverNumber(number, payload)
    if not delivered then
        local entry = S.numbers()[number]
        if entry and entry.owner and not S.findPlayer(entry.owner) then
            C.alert(entry.owner, "sms", payload.from, payload.text)
        end
    end
    return delivered
end

-- Alerte pour un propriétaire déconnecté (capteurs, caméras, relais) : appelée par le code serveur.
function C.offlineAlert(ownerName, from, text)
    if ownerName and not S.findPlayer(ownerName) then
        C.alert(ownerName, kindOf(from), from, text)
    end
end

-- ---------- État des téléphones ----------
-- Chaque joueur envoie l'état de son téléphone (voir client/LastSignal_CompanionClient.lua).
function S.H.companionState(player, args)
    if not C.enabled() or not args then return end
    local name = LastSignal.playerName(player)
    local msgs = {}
    for i, m in ipairs(args.msgs or {}) do
        if i > 10 then break end
        table.insert(msgs, { c = m.c, me = m.me and true or false, h = m.h, x = m.x })
    end
    C.data().phones[name] = {
        model = args.model or "", battery = args.battery or 0, works = args.works ~= false,
        bars = args.bars or 0, net = args.net, number = args.number, unread = args.unread or 0,
        msgs = msgs, seenH = LastSignal.hours(),
    }
    C.stateDirty = true
end

-- ---------- Écriture des fichiers ----------
function C.stateLines()
    local d = C.data()
    local wd = W.data()
    local lines = {}
    table.insert(lines, C.line("ETAT", C.FORMAT, realTime(), round(LastSignal.hours() * 60),
        LastSignal.dateText(true), LastSignal.clockText(), LastSignal.survivalDays()))
    -- Joueurs et leur téléphone.
    local names = {}
    for name, _ in pairs(d.phones) do table.insert(names, name) end
    table.sort(names)
    for _, name in ipairs(names) do
        local p = d.phones[name]
        table.insert(lines, C.line("J", name, S.findPlayer(name) ~= nil, p.model, p.battery, p.works,
            p.bars, p.net, p.number, p.unread, round((p.seenH or 0) * 60)))
        for _, m in ipairs(p.msgs or {}) do
            table.insert(lines, C.line("M", name, m.c, m.me, round((m.h or 0) * 60), m.x))
        end
    end
    -- Relais avec un propriétaire.
    for id, r in pairs(wd.relays or {}) do
        if r.owner then
            table.insert(lines, C.line("R", r.owner, id, r.name, W.relayActive(r)))
        end
    end
    -- Capteurs (porte, mouvement, alarme).
    for id, s in pairs(wd.sensors or {}) do
        if s.owner then
            table.insert(lines, C.line("D", s.owner, id, s.kind or "motion", s.name, s.lastCount or 0))
        end
    end
    -- Caméras et groupes électrogènes de l'app Maison.
    for id, t in pairs(wd.cameras or {}) do
        if t.owner then
            table.insert(lines, C.line("K", t.owner, id, t.name, t.zombies or 0, t.powered))
        end
    end
    for id, t in pairs(wd.generators or {}) do
        if t.owner then
            table.insert(lines, C.line("G", t.owner, id, t.name, t.running))
        end
    end
    return lines
end

local minutes = 0
local function everyMinute()
    if isClient() or not C.enabled() then return end
    minutes = minutes + 1
    -- L'état est réécrit dès qu'un téléphone change, et au moins toutes les 10 minutes de jeu (l'heure avance).
    if C.stateDirty or minutes >= 10 then
        C.stateDirty = false
        minutes = 0
        writeFile(C.FILE_STATE, C.stateLines())
    end
    if C.alertsDirty then
        C.alertsDirty = false
        writeFile(C.FILE_ALERTS, C.data().alerts)
    end
end
Events.EveryOneMinute.Add(everyMinute)

-- Au chargement de la partie : on écrit tout de suite, pour que le programme voie la partie.
local function onLoad()
    if isClient() or not C.enabled() then return end
    C.stateDirty = true
    C.alertsDirty = true
end
Events.OnInitGlobalModData.Add(onLoad)
