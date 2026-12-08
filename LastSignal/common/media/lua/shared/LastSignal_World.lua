-- Last Signal : l'état du monde partagé par tous les joueurs.
-- Relais, réseaux privés, brouilleurs, capteurs, traceurs, forum, photos, annonces...
-- Tout est rangé dans la "ModData globale" nommée "LastSignal", sauvegardée avec la partie.
-- En multijoueur, seul le serveur la modifie, puis il l'envoie à tous les joueurs.
-- En solo, c'est le même code : le "serveur" est simplement dans le jeu.
require "LastSignal_Config"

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
W.RADIUS = { major = 1800, minor = 450, private = 400, hq = 99999 }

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

-- Un relais fonctionne-t-il en ce moment ?
function W.relayActive(r)
    if (r.disabledUntil or 0) > LastSignal.hours() then return false end
    if r.kind == "private" then return r.powered == true end
    return r.repaired == true and r.powered == true
end

-- Le joueur "name" a-t-il accès à ce relais ? (les réseaux privés ont un mot de passe)
function W.canUse(r, name)
    if r.kind ~= "private" then return true end
    return r.members and r.members[name] == true
end

-- Un brouilleur allumé près de (x, y) ?
function W.jammed(x, y)
    local now = LastSignal.hours()
    for _, j in pairs(W.data().jammers) do
        if j.untilH > now and LastSignal.distance(x, y, j.x, j.y) <= 40 then return true end
    end
    return false
end

-- Couverture réseau à la position (x, y) pour le joueur "name".
-- Renvoie : nombre de barres (0 à 4), nom du réseau, relais utilisé (ou nil).
function W.coverage(x, y, name)
    if W.jammed(x, y) then return 0, "Brouillé", nil end
    if W.ameriGlobeUp() then
        return 2 + (getGameTime():getHour() % 3), "AmeriGlobe", nil
    end
    local bestBars, bestNet, bestRelay = 0, nil, nil
    for _, r in pairs(W.data().relays) do
        if W.relayActive(r) and W.canUse(r, name) then
            local d = LastSignal.distance(x, y, r.x, r.y)
            local radius = r.radius or W.RADIUS[r.kind] or 400
            if d <= radius then
                local bars = math.max(1, math.min(4, math.ceil(4 * (1 - d / radius) + 0.5)))
                if r.kind == "hq" then bars = 3 end
                if bars > bestBars then
                    bestBars = bars
                    bestRelay = r
                    bestNet = r.kind == "private" and r.name or "AmeriGlobe"
                end
            end
        end
    end
    return bestBars, bestNet, bestRelay
end

function W.playerCoverage(player)
    if not player then return 0, nil, nil end
    -- Mode avion : plus rien ne passe.
    local phone = LastSignal.hasChargedPhone(player)
    if phone and LastSignal.getSettings(phone).airplane then return 0, "Mode avion", nil end
    return W.coverage(player:getX(), player:getY(), LastSignal.playerName(player))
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
