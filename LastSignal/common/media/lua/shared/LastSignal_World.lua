-- Last Signal : l'état du monde partagé par tous les joueurs.
-- Relais, réseaux privés, brouilleurs, capteurs, traceurs, forum, photos, annonces...
-- Tout est rangé dans la "ModData globale" nommée "LastSignal", sauvegardée avec la partie.
-- En multijoueur, seul le serveur la modifie, puis il l'envoie à tous les joueurs.
-- En solo, c'est le même code : le "serveur" est simplement dans le jeu.
require "LastSignal_Config"
require "LastSignal_Sim"

LastSignal.World = LastSignal.World or {}
local W = LastSignal.World

W.KEY = "LastSignal"

-- Les relais connus d'avance (repérés sur la carte par Adi). Les autres locaux techniques
-- sont ajoutés automatiquement quand un joueur en trouve un (voir LastSignal_Relays.lua).
W.KNOWN_RELAYS = {
    { x = 4844,  y = 6281, z = 0, name = "Relais de Riverside", kind = "major" },
    { x = 10633, y = 9195, z = 0, name = "Local technique (Muldraugh)", kind = "minor" },
}

-- Portée de chaque sorte de relais, en cases (1 case = environ 1 m).
-- antenna = antenne construite par les joueurs, satellite = parabole (partout, mais 1 barre),
-- exchange = central téléphonique (cabines et téléphones fixes du quartier, pas de mobile).
-- broadcast = station de radio ou de télévision : elle envoie alertes et météo (pas de mobile).
W.RADIUS = { major = 1800, minor = 450, private = 400, hq = 99999, antenna = 1200, satellite = 99999, exchange = 600, broadcast = 99999, mobile = 1200 }

function W.data()
    local d = ModData.getOrCreate(W.KEY)
    d.relays   = d.relays   or {}
    d.jammers  = d.jammers  or {}
    d.sensors  = d.sensors  or {}
    d.lights   = d.lights   or {}
    d.trackers = d.trackers or {}
    d.decoys   = d.decoys   or {}
    d.forum    = d.forum    or {}
    d.feed     = d.feed     or {}
    d.reports  = d.reports  or {}
    d.market   = d.market   or {}
    d.sprites  = d.sprites  or {}   -- noms de sprites "appris" comme armoires relais
    d.paySprites = d.paySprites or {} -- noms de sprites "appris" comme cabines téléphoniques
    d.sos      = d.sos      or {}   -- appels SOS (vrais et faux)
    d.voices   = d.voices   or {}   -- messages du dictaphone laissés dans le monde
    d.groups   = d.groups   or {}   -- groupes de discussion (factions)
    d.cameras  = d.cameras  or {}   -- caméras de surveillance
    d.servers  = d.servers  or {}   -- serveurs de données (photos, forum, troc)
    d.bridges  = d.bridges  or {}   -- ponts radio (talkies-walkies <-> téléphones)
    d.phones   = d.phones   or {}   -- dernière position connue de chaque téléphone (Localiser)
    d.machines = d.machines or {}   -- répondeurs
    d.generators = d.generators or {} -- générateurs pilotés par l'app Maison
    d.garages  = d.garages  or {}   -- portes de garage pilotées par l'app Maison
    d.files    = d.files    or {}   -- documents publiés sur le serveur de fichiers (ordinateurs)
    d.nextId   = d.nextId   or 1
    return d
end

function W.newId(prefix)
    local d = W.data()
    local id = prefix .. d.nextId
    d.nextId = d.nextId + 1
    return id
end

function W.relayId(x, y, z)
    return math.floor(x) .. "," .. math.floor(y) .. "," .. math.floor(z or 0)
end

-- Ajoute les relais connus s'ils ne sont pas encore dans la sauvegarde.
function W.ensureKnownRelays()
    local relays = W.data().relays
    for _, r in ipairs(W.KNOWN_RELAYS) do
        local id = W.relayId(r.x, r.y, r.z)
        if not relays[id] then
            relays[id] = { id = id, x = r.x, y = r.y, z = r.z, name = r.name, kind = r.kind,
                radius = W.RADIUS[r.kind], repaired = false, powered = false, members = {}, log = {} }
        end
    end
end

-- Un relais existe-t-il près de (x, y) ? Renvoie le plus proche dans "maxDist" cases.
function W.relayNear(x, y, maxDist)
    local best, bestD = nil, maxDist
    for _, r in pairs(W.data().relays) do
        local d = LastSignal.distance(x, y, r.x, r.y)
        if d <= bestD then best, bestD = r, d end
    end
    return best, bestD
end

-- ===================== LE RÉSEAU =====================

-- Le réseau AmeriGlobe d'origine marche-t-il encore (avant la grande panne) ?
function W.ameriGlobeUp()
    if LastSignal.debugNetworkDown then return false end
    local days = LastSignal.hours() / 24
    local cut = LastSignal.option("NetworkCutDays", 4)
    if days < cut then return true end
    -- Retour temporaire du réseau (événement), quelques heures seulement.
    local back = LastSignal.option("NetworkComebackDays", 12)
    if back > 0 and days >= back and days < back + 0.25 then return true end
    return false
end

-- Puissance d'émission réglée dans le panneau du relais : 1 = faible, 2 = normale, 3 = forte.
W.POWER = { 0.5, 1, 1.3 }

-- Portée réelle d'un relais (en cases), selon sa sorte et sa puissance d'émission.
function W.relayRadius(r)
    local base = r.radius or W.RADIUS[r.kind] or 400
    if base >= 99999 then return base end
    return base * (W.POWER[r.power or 2] or 1)
end

-- Un relais est-il réservé à ses membres ? (réseau privé, ou relais verrouillé par mot de passe)
function W.relayLocked(r)
    return r.kind == "private" or r.locked == true
end

-- Un joueur gère-t-il ce relais ? (responsable ou administrateur)
function W.canManage(r, name)
    return r.owner ~= nil and (r.owner == name or (r.admins ~= nil and r.admins[name] == true))
end

-- Un relais fonctionne-t-il en ce moment ?
function W.relayActive(r)
    if r.off then return false end
    if (r.disabledUntil or 0) > LastSignal.hours() then return false end
    if r.kind == "private" then return r.powered == true end
    return r.repaired == true and r.powered == true
end

-- Le joueur "name" a-t-il accès à ce relais ? (les réseaux privés ont un mot de passe)
function W.canUse(r, name)
    if not W.relayLocked(r) then return true end
    if r.owner == name then return true end
    return r.members ~= nil and r.members[name] == true
end

-- Un brouilleur allumé près de (x, y) ? Portable : 40 cases. Fixe (sur courant) : 150 cases.
function W.jammed(x, y)
    local now = LastSignal.hours()
    for _, j in pairs(W.data().jammers) do
        local on = (j.fixed and j.powered) or (not j.fixed and (j.untilH or 0) > now)
        if on and LastSignal.distance(x, y, j.x, j.y) <= (j.radius or 40) then return true end
    end
    return false
end

-- Un serveur de données marche-t-il ? (photos, forum, troc après la grande panne)
function W.dataServerUp()
    if W.ameriGlobeUp() then return true end
    for _, sv in pairs(W.data().servers) do
        if sv.powered then return true end
    end
    return false
end

-- Les prévisions météo arrivent-elles ? (réseau d'origine, parabole ou station de radio en marche)
function W.forecastUp()
    if W.ameriGlobeUp() then return true end
    for _, r in pairs(W.data().relays) do
        if (r.kind == "satellite" or r.kind == "broadcast") and W.relayActive(r) then return true end
    end
    return false
end

-- Une cabine ou un téléphone fixe marche-t-il en (x, y) ? Au début oui, ensuite il faut un central réparé.
function W.landlineUp(x, y)
    if W.ameriGlobeUp() then return true end
    for _, r in pairs(W.data().relays) do
        if r.kind == "exchange" and W.relayActive(r) and LastSignal.distance(x, y, r.x, r.y) <= W.relayRadius(r) then
            return true
        end
    end
    return false
end

-- Un relais sert-il une SIM de l'opérateur "op" ? (op = nil : n'importe quelle SIM)
-- Les relais privés suivent leurs membres (voir W.canUse), pas les opérateurs.
function W.relayServes(r, op)
    if op == nil or W.relayLocked(r) then return true end
    local rop = LastSignal.Sim.relayOperator(r)
    if rop == nil or rop == op then return true end
    return r.roaming == true
end

-- L'opérateur de la SIM que porte un joueur (noté par le serveur quand son téléphone se signale).
function W.opOf(name)
    local ops = W.data().simOps
    return ops and ops[name] or nil
end

-- Couverture réseau à la position (x, y) pour le joueur "name" avec une SIM de l'opérateur "op".
-- op = nil : on ne regarde pas l'opérateur (détecteur de signal, joueurs sans SIM connue).
-- op = "none" : le joueur n'a pas de SIM utilisable (noté par le serveur).
-- Renvoie : nombre de barres (0 à 4), nom du réseau, relais utilisé (ou nil).
function W.coverage(x, y, name, op)
    if op == "none" then return 0, "Pas de carte SIM", nil end
    if W.jammed(x, y) then return 0, "Brouill\195\169", nil end
    if W.ameriGlobeUp() then
        -- Avant la grande panne, chaque opérateur a encore son réseau national.
        return 2 + (getGameTime():getHour() % 3), LastSignal.Sim.opName(op or LastSignal.Sim.mainOperator()), nil
    end
    local bestBars, bestNet, bestRelay = 0, nil, nil
    for _, r in pairs(W.data().relays) do
        if r.kind ~= "exchange" and r.kind ~= "broadcast" and W.relayActive(r) and W.canUse(r, name) and W.relayServes(r, op) then
            local d = LastSignal.distance(x, y, r.x, r.y)
            local radius = W.relayRadius(r)
            if d <= radius then
                local bars = math.max(1, math.min(4, math.ceil(4 * (1 - d / radius) + 0.5)))
                if r.kind == "hq" then bars = 3 end
                if r.kind == "satellite" then bars = 1 end
                if bars > bestBars then
                    bestBars = bars
                    bestRelay = r
                    local rop = LastSignal.Sim.relayOperator(r)
                    if W.relayLocked(r) or r.kind == "antenna" then bestNet = r.name
                    elseif r.kind == "satellite" then bestNet = "Satellite"
                    elseif rop == nil then bestNet = r.name
                    elseif op ~= nil and rop ~= op then bestNet = LastSignal.Sim.opName(rop) .. " (itin.)"
                    else bestNet = LastSignal.Sim.opName(rop) end
                end
            end
        end
    end
    return bestBars, bestNet, bestRelay
end

-- Couverture d'un autre joueur, vue du serveur : avec l'opérateur de sa SIM s'il est connu.
function W.reach(p)
    local name = LastSignal.playerName(p)
    return W.coverage(p:getX(), p:getY(), name, W.opOf(name))
end

function W.playerCoverage(player)
    if not player then return 0, nil, nil end
    -- Le téléphone qui compte : celui dont l'écran est ouvert, sinon le premier qui s'allume.
    local phone = LastSignal.hasChargedPhone(player)
    local win = LastSignal.window
    if win and win.player == player and win.phone and LastSignal.getBattery(win.phone) > 0 then phone = win.phone end
    -- Mode avion : plus rien ne passe.
    if phone and LastSignal.getSettings(phone).airplane then return 0, "Mode avion", nil end
    local name = LastSignal.playerName(player)
    local op = nil
    if phone then
        -- Côté joueur, Sim.get décide la SIM d'un téléphone jamais ouvert ; le serveur seul ne fait que lire.
        local sim, noSim
        if LastSignal.Sim.get then sim = LastSignal.Sim.get(phone) ; noSim = sim == nil
        else sim, noSim = LastSignal.Sim.peek(phone) end
        if noSim then return 0, "Pas de carte SIM", nil end
        if sim then
            local problem = LastSignal.Sim.problem(sim)
            if problem then return 0, problem, nil end
            op = sim.op
        else
            op = W.opOf(name)
        end
    end
    return W.coverage(player:getX(), player:getY(), name, op)
end

-- Raccourcis utilisés partout dans le mod.
function LastSignal.isNetworkUp(player)
    player = player or (getPlayer and getPlayer())
    return (W.playerCoverage(player)) > 0
end

function LastSignal.signalBars(player)
    player = player or (getPlayer and getPlayer())
    return (W.playerCoverage(player))
end

function LastSignal.networkName(player)
    player = player or (getPlayer and getPlayer())
    local bars, net = W.playerCoverage(player)
    if bars > 0 then return net end
    return nil
end

-- Pourquoi il n'y a pas de réseau, quand c'est la faute du téléphone (SIM, mode avion, brouillage).
function LastSignal.noNetworkReason(player)
    player = player or (getPlayer and getPlayer())
    local bars, net = W.playerCoverage(player)
    if bars > 0 then return nil end
    return net
end

-- ===================== ENVOI D'ORDRES AU SERVEUR =====================
-- Le client demande, le serveur décide. En solo, on appelle directement le serveur.
function LastSignal.send(player, command, args)
    args = args or {}
    if isClient() then
        sendClientCommand(player, "LastSignal", command, args)
    elseif LastSignal.Server and LastSignal.Server.handle then
        LastSignal.Server.handle(player, command, args)
    end
end

-- En multijoueur : le client reçoit la ModData globale envoyée par le serveur.
local function onReceiveGlobalModData(key, data)
    if key == W.KEY and data then
        ModData.add(key, data)
    end
end
if Events.OnReceiveGlobalModData then
    Events.OnReceiveGlobalModData.Add(onReceiveGlobalModData)
end

local function onConnected()
    if isClient() then ModData.request(W.KEY) end
end
Events.OnGameStart.Add(onConnected)
