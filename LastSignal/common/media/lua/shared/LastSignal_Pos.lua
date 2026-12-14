-- Last Signal : partage de position (ce qui sert au serveur ET aux joueurs).
-- Une position peut voyager de deux façons :
--   1. dans un SMS (une seule fois) : "ma position", un point enregistré, un endroit de la carte ;
--   2. en direct : le téléphone envoie sa position tant que le partage dure (1 heure, jusqu'au
--      lendemain matin, ou toujours), à un numéro ou à tout son groupe.
-- Le serveur garde les positions pour lui (ModData "LastSignalPos", jamais envoyée en entier) :
-- chaque joueur ne reçoit que ce qu'il a le droit de voir.
require "LastSignal_Config"

LastSignal.Pos = LastSignal.Pos or {}
local P = LastSignal.Pos

P.APPROX = 150          -- Nokia (pas de GPS) : position à 150 m près, la zone du relais
P.SOS_HOURS = 2         -- durée de la balise SOS
P.PIN_DAYS = 3          -- une épingle du groupe disparaît après 3 jours
P.TRAIL_MAX = 30        -- points gardés dans la trace d'un ami
P.TRAIL_STEP = 15       -- un point de trace tous les 15 m
P.STALE_HOURS = 0.5     -- plus de nouvelles depuis 30 minutes : l'ami est grisé
P.SPY_HOURS = 1         -- écoute des positions au Flipper Zero
P.FAKE_HOURS = 3        -- fausse position (Flipper Zero)
P.SPY_LEVEL = 3         -- Électricité pour écouter les positions
P.FAKE_LEVEL = 5        -- Électricité pour envoyer une fausse position
P.ZONE_RADIUS = 30      -- rayon d'une zone d'alerte
P.ZONES_MAX = 10
P.DRAIN_SHARE = 0.0002  -- batterie en plus par minute pendant un partage en direct

-- Épingles du groupe (icônes reprises des signalements de l'app Route).
P.PIN_KINDS = {
    { kind = "Butin", icon = "rep_supply", col = { r = 0.2, g = 0.62, b = 0.3 } },
    { kind = "Horde", icon = "rep_horde", col = { r = 0.85, g = 0.2, b = 0.2 } },
    { kind = "Danger", icon = "rep_danger", col = { r = 0.95, g = 0.55, b = 0.1 } },
    { kind = "Rendez-vous", short = "RDV", icon = "rep_refuge", col = { r = 0.22, g = 0.45, b = 0.9 } },
}
P.PIN_BY = {}
for _, k in ipairs(P.PIN_KINDS) do P.PIN_BY[k.kind] = k end

-- Position "à peu près" (Nokia) : le centre d'un carré de 150 m.
function P.snap(x, y)
    local s = P.APPROX
    return math.floor(x / s) * s + s / 2, math.floor(y / s) * s + s / 2
end

-- Une date de fin encore valable ? (-1 = toujours)
function P.active(untilH)
    return untilH ~= nil and (untilH == -1 or untilH > LastSignal.hours())
end

-- Heure de jeu (en heures depuis le début de la partie) du prochain matin, 8 h.
function P.nextMorning()
    local gt = getGameTime()
    local hod = LastSignal.call(gt, "getTimeOfDay") or gt:getHour()
    local add = 8 - hod
    if add <= 0.5 then add = add + 24 end
    return LastSignal.hours() + add
end

-- Durée d'un partage : "hour", "morning" ou "always" -> date de fin (-1 = toujours).
function P.untilFor(mode)
    if mode == "always" then return -1 end
    if mode == "morning" then return P.nextMorning() end
    return LastSignal.hours() + 1
end

-- "pendant 1 heure", "jusqu'à 8:00", "sans limite".
function P.untilText(untilH)
    if untilH == -1 then return "sans limite" end
    local left = (untilH or 0) - LastSignal.hours()
    if left <= 1.05 then return "pendant " .. math.max(1, math.floor(left * 60 + 0.5)) .. " min" end
    local hod = LastSignal.call(getGameTime(), "getTimeOfDay") or getGameTime():getHour()
    local at = LastSignal.mod(hod + left, 24)
    return "jusqu'\195\160 " .. math.floor(at) .. ":" .. LastSignal.twoDigits(math.floor((at - math.floor(at)) * 60))
end

-- "il y a 5 min", "il y a 3 h".
function P.ago(h)
    local d = LastSignal.hours() - (h or 0)
    if d < 1 / 60 then return "\195\160 l'instant" end
    if d < 1 then return "il y a " .. math.max(1, math.floor(d * 60)) .. " min" end
    if d < 48 then return "il y a " .. math.floor(d) .. " h" end
    return "il y a " .. math.floor(d / 24) .. " jours"
end

-- Une position reçue d'un joueur, nettoyée (le serveur ne garde que ce qu'il connaît).
function P.clean(pos)
    if type(pos) ~= "table" then return nil end
    local x, y = tonumber(pos.x), tonumber(pos.y)
    if not x or not y then return nil end
    local out = { x = math.floor(x), y = math.floor(y) }
    if type(pos.name) == "string" and pos.name ~= "" then out.name = string.sub(pos.name, 1, 40) end
    if pos.approx then out.approx = P.APPROX end
    if pos.live then out.live = true end
    if pos.sos then out.sos = true end
    return out
end
