-- Last Signal : le panneau du relais (une baie télécom, avec voyants et écran vert).
-- On l'ouvre par clic droit près d'un relais, ou à distance (app Mes antennes, console de l'ordinateur)
-- pour les relais que l'on gère. Cinq touches sous l'écran :
--   ÉTAT      : marche / panne, courant, portée, téléphones à portée, messages du jour
--   RÉGLAGES  : allumer / éteindre, puissance d'émission, nom
--   ACCÈS     : responsable, mot de passe, membres, pare-feu
--   JOURNAL   : pannes, coupures, connexions, intrusions
--   ENTRETIEN : réparer, vérifier le courant, démonter
-- Les décisions sont prises par le serveur (ordre "relayAdmin", voir server/LastSignal_RelayAdmin.lua).
require "ISUI/ISPanel"
require "LastSignal_PhoneUI"
require "LastSignal_Keyboard"
require "LastSignal_World"

local W = LastSignal.World
local K = LastSignal.Keyboard

LS_RelayPanel = ISPanel:derive("LS_RelayPanel")

-- Les outils de dessin de la fenêtre du téléphone servent aussi ici.
for _, name in ipairs({ "img", "rect", "text", "textWidth", "fontHeight", "wrap", "ellipsis", "zone",
    "onMouseDown", "toast", "currentToast", "askText" }) do
    LS_RelayPanel[name] = LS_Phone[name]
end

local function c(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
local GREEN  = c(0.42, 1, 0.55)
local DIM    = c(0.2, 0.55, 0.3)
local FAINT  = c(0.12, 0.3, 0.17)
local AMBER  = c(1, 0.76, 0.28)
local RED    = c(1, 0.38, 0.32)
local WHITE  = c(0.92, 0.93, 0.95)
local GREY   = c(0.55, 0.58, 0.62)
local KEY_HI = c(0.4, 0.42, 0.46)
local KEY    = c(0.29, 0.31, 0.34)
local KEY_LO = c(0.16, 0.17, 0.19)
local LED_OFF = c(0.2, 0.21, 0.22)

local PW, PH = 720, 480
local SX, SY, SW, SH = 48, 68, 464, 340      -- écran vert
local LX, LW = 62, 436                        -- marges du texte dans l'écran
local VALUE_X = 200                           -- colonne des valeurs
local ROW = 22
local ON_SITE = 8

local TABS = {
    { id = "state", label = "\195\137TAT" },
    { id = "settings", label = "R\195\137GLAGES" },
    { id = "access", label = "ACC\195\136S" },
    { id = "log", label = "JOURNAL" },
    { id = "service", label = "ENTRETIEN" },
}

local KINDS = {
    minor = "Relais secondaire", major = "Grand relais", hq = "Si\195\168ge",
    private = "R\195\169seau priv\195\169", antenna = "Antenne construite", satellite = "Parabole satellite",
    exchange = "Central t\195\169l\195\169phonique", broadcast = "Station de radio", mobile = "Relais mobile (camion)",
}

local POWER_LABELS = { "Faible", "Normale", "Forte" }

-- Le modèle de l'appareil affiché en haut de l'écran.
local MODELS = {
    private = "RELAIS PRIV\195\137  RP-2", antenna = "MONTAGE MAISON  AM-1", satellite = "PARABOLE  SAT-40",
    mobile = "R\195\137GIE MOBILE  RM-7",
}

-- =====================================================================
-- Création
-- =====================================================================
function LS_RelayPanel:new(x, y, relayId, player)
    local o = ISPanel.new(self, x, y, PW, PH)
    o.relayId = relayId
    o.player = player
    o.tab = "state"
    o.scroll = 0
    o.zones = {}
    o.moveWithMouse = true
    o.background = false
    return o
end

function LS_RelayPanel:relay()
    return W.data().relays[self.relayId]
end

function LS_RelayPanel:me()
    return LastSignal.playerName(self.player)
end

function LS_RelayPanel:onSite(r)
    return LastSignal.distance(self.player:getX(), self.player:getY(), r.x, r.y) <= ON_SITE
end

-- Peut-on changer les réglages ? (responsable, admin, ou relais sans responsable quand on est devant)
function LS_RelayPanel:canEdit(r)
    return W.canManage(r, self:me()) or (r.owner == nil and self:onSite(r))
end

function LS_RelayPanel:send(op, args)
    args = args or {}
    args.id = self.relayId
    args.op = op
    LastSignal.send(self.player, "relayAdmin", args)
end

-- =====================================================================
-- Petits éléments de dessin
-- =====================================================================
function LS_RelayPanel:isPressed(x, y)
    local p = self.pressed
    return p ~= nil and getTimestampMs() < (self.pressedUntil or 0) and p.x == x and p.y == y
end

-- Touche en relief (sous l'écran et à droite).
function LS_RelayPanel:key(x, y, w, h, label, fn, arg, lit)
    local down = self:isPressed(x, y)
    self:rect(x, y, w, h, KEY_LO)
    self:rect(x, y + (down and 1 or 0), w - 1, h - 1 - (down and 1 or 0), down and KEY or KEY_HI)
    self:rect(x + 1, y + 1 + (down and 1 or 0), w - 3, h - 3 - (down and 1 or 0), KEY)
    if lit then self:rect(x + 8, y + 4, w - 16, 3, GREEN) end
    self:text(label, x + w / 2, y + (h - self:fontHeight(UIFont.Small)) / 2 + 2, lit and GREEN or WHITE, UIFont.Small, "center")
    if fn then self:zone(x, y, w, h, fn, arg) end
end

-- Bouton dans l'écran vert : [ Texte ]. Renvoie sa largeur.
function LS_RelayPanel:lcdButton(x, y, label, fn, arg, col, align)
    col = col or GREEN
    local w = self:textWidth(label, UIFont.Small) + 16
    if align == "right" then x = x - w end
    local h = self:fontHeight(UIFont.Small) + 4
    if self:isPressed(x, y - 2) then self:rect(x, y - 2, w, h, col, 0.35) end
    self:rect(x, y - 2, w, 1, col)
    self:rect(x, y - 3 + h, w, 1, col)
    self:rect(x, y - 2, 1, h, col)
    self:rect(x + w - 1, y - 2, 1, h, col)
    self:text(label, x + w / 2, y, col, UIFont.Small, "center")
    if fn then self:zone(x, y - 2, w, h, fn, arg) end
    return w
end

-- Bouton grisé (avec la raison en dessous si on la donne).
function LS_RelayPanel:lcdDisabled(x, y, label)
    return self:lcdButton(x, y, label, nil, nil, FAINT)
end

function LS_RelayPanel:line(label, value, y, col)
    self:text(label, LX, y, DIM, UIFont.Small)
    self:text(self:ellipsis(value or "", UIFont.Small, LX + LW - VALUE_X), VALUE_X, y, col or GREEN, UIFont.Small)
    return y + ROW
end

function LS_RelayPanel:note(text, y, col)
    for _, l in ipairs(self:wrap(text, UIFont.Small, LW)) do
        self:text(l, LX, y, col or DIM, UIFont.Small)
        y = y + 18
    end
    return y + 4
end

function LS_RelayPanel:led(x, y, on, col, label)
    local t = LastSignal.tex("led")
    local glow = LastSignal.tex("led_glow")
    local cc = on and col or LED_OFF
    if on and glow then self:drawTextureScaled(glow, x - 8, y - 8, 32, 32, 0.55, cc.r, cc.g, cc.b) end
    if t then
        self:drawTextureScaled(t, x, y, 16, 16, 1, cc.r, cc.g, cc.b)
    else
        self:rect(x + 2, y + 2, 12, 12, cc)
    end
    self:text(label, x + 26, y, on and WHITE or GREY, UIFont.Small)
end

local function blink(ms)
    return LastSignal.mod(getTimestampMs(), ms * 2) < ms
end

-- =====================================================================
-- Ce que l'on affiche
-- =====================================================================
local function powerSource(r, short)
    if r.kind == "mobile" then return r.powered and "Batterie et moteur du camion" or "Camion \195\160 l'arr\195\170t" end
    if not r.powered then return short and "Aucune" or "Aucune : il faut un g\195\169n\195\169rateur" end
    if LastSignal.call(getWorld(), "isHydroPowerOn") == true then return "R\195\169seau \195\169lectrique" end
    return "G\195\169n\195\169rateur"
end

local function rangeText(r)
    local radius = W.relayRadius(r)
    if radius >= 99999 then return "Tout le comt\195\169" end
    return LastSignal.distanceText(radius)
end

local function phonesInRange(r)
    local n, now, radius = 0, LastSignal.hours(), W.relayRadius(r)
    for _, ph in pairs(W.data().phones) do
        if now - (ph.h or 0) <= 1 and LastSignal.distance(ph.x, ph.y, r.x, r.y) <= radius then n = n + 1 end
    end
    return n
end

local function statusColor(r)
    if W.relayActive(r) or (W.ameriGlobeUp() and not r.off and r.kind ~= "private") then return GREEN end
    if r.off then return AMBER end
    return RED
end

local function memberList(r)
    local list = {}
    for name, ok in pairs(r.members or {}) do
        if ok then table.insert(list, name) end
    end
    if r.owner and not (r.members and r.members[r.owner]) then table.insert(list, r.owner) end
    table.sort(list, function(a, b)
        if a == r.owner then return true end
        if b == r.owner then return false end
        return a < b
    end)
    return list
end

-- ---------- ÉTAT ----------
function LS_RelayPanel:drawState(r, y)
    y = self:line("\195\137tat", string.upper(LastSignal.relayStatus(r)), y, statusColor(r))
    y = self:line("Type", KINDS[r.kind] or r.kind, y)
    y = self:line("Position", math.floor(r.x) .. ", " .. math.floor(r.y) .. "  (" .. LastSignal.distanceText(
        LastSignal.distance(self.player:getX(), self.player:getY(), r.x, r.y)) .. " " ..
        LastSignal.direction(self.player:getX(), self.player:getY(), r.x, r.y) .. ")", y)
    y = self:line("Courant", powerSource(r), y, r.powered and GREEN or AMBER)
    y = self:line("Port\195\169e", rangeText(r) .. "  (puissance " .. string.lower(POWER_LABELS[r.power or 2]) .. ")", y)
    local traffic = (r.traffic and r.traffic.day == LastSignal.survivalDays()) and r.traffic.n or 0
    y = self:line("T\195\169l\195\169phones", phonesInRange(r) .. " \195\160 port\195\169e (derni\195\168re heure)", y)
    y = self:line("Messages", traffic .. " aujourd'hui", y)
    local rop = LastSignal.Sim.relayOperator(r)
    if rop and not W.relayLocked(r) then
        y = self:line("Op\195\169rateur", LastSignal.Sim.opName(rop) .. (r.roaming and "  (itin\195\169rance ouverte)" or ""), y)
    end
    y = self:line("Responsable", r.owner and (r.owner == self:me() and r.owner .. " (toi)" or r.owner) or "personne", y)
    y = self:line("Acc\195\168s", W.relayLocked(r) and "r\195\169serv\195\169 aux membres" or "public", y, W.relayLocked(r) and AMBER or GREEN)
    y = y + 6
    if W.ameriGlobeUp() and r.kind ~= "private" then
        y = self:note("Le r\195\169seau d'origine marche encore : ce relais servira apr\195\168s la grande panne.", y)
    elseif not r.repaired and r.kind ~= "private" then
        y = self:note("Le relais est en panne : touche ENTRETIEN pour le r\195\169parer.", y, AMBER)
    elseif not r.powered then
        y = self:note("Pas de courant : branche un g\195\169n\195\169rateur \195\160 c\195\180t\195\169, puis ENTRETIEN > V\195\169rifier le courant.", y, AMBER)
    end
end

-- ---------- RÉGLAGES ----------
function LS_RelayPanel:locked(r, y)
    y = self:note("VERROUILL\195\137. Ce relais est g\195\169r\195\169 par " .. tostring(r.owner) .. ".", y, AMBER)
    y = self:note("Seuls son responsable et ses administrateurs peuvent le r\195\169gler. Un Flipper Zero permet d'\195\169couter, d'infiltrer ou de couper un r\195\169seau priv\195\169 (app Signal).", y)
    return y
end

function LS_RelayPanel:drawSettings(r, y)
    if not self:canEdit(r) then return self:locked(r, y) end
    -- Émission.
    self:text("\195\137mission", LX, y, DIM, UIFont.Small)
    self:text(r.off and "\195\137TEINTE" or "EN MARCHE", VALUE_X, y, r.off and AMBER or GREEN, UIFont.Small)
    self:lcdButton(LX + LW, y, r.off and "Allumer" or "\195\137teindre", function(win) win:send("toggle") end, nil, nil, "right")
    y = y + ROW + 8

    -- Puissance d'émission : trois positions.
    self:text("Puissance", LX, y, DIM, UIFont.Small)
    local x = VALUE_X
    for level = 1, 3 do
        local active = (r.power or 2) == level
        x = x + self:lcdButton(x, y, (active and "> " or "") .. POWER_LABELS[level], function(win, lv)
            win:send("power", { value = lv })
        end, level, active and GREEN or DIM) + 8
    end
    y = y + ROW
    local base = r.radius or W.RADIUS[r.kind] or 400
    if base >= 99999 then
        y = self:note("Port\195\169e : tout le comt\195\169, quelle que soit la puissance.", y)
    else
        local help = {
            "Port\195\169e " .. LastSignal.distanceText(base * W.POWER[1]) .. ". Discret : on le capte seulement de pr\195\168s.",
            "Port\195\169e " .. LastSignal.distanceText(base * W.POWER[2]) .. ". R\195\169glage d'usine.",
            "Port\195\169e " .. LastSignal.distanceText(base * W.POWER[3]) .. ". Il chauffe : environ 1 risque sur 10 par jour de tomber en panne.",
        }
        y = self:note(help[r.power or 2], y, (r.power or 2) == 3 and AMBER or DIM)
    end
    y = y + 6

    -- Itinérance : accepter aussi les SIM des autres opérateurs.
    local rop = LastSignal.Sim.relayOperator(r)
    if rop and not W.relayLocked(r) then
        self:text("Itin\195\169rance", LX, y, DIM, UIFont.Small)
        self:text(r.roaming and "OUVERTE" or "FERM\195\137E", VALUE_X, y, r.roaming and GREEN or AMBER, UIFont.Small)
        self:lcdButton(LX + LW, y, r.roaming and "Fermer" or "Ouvrir", function(win) win:send("roaming") end, nil, nil, "right")
        y = y + ROW
        y = self:note(r.roaming and ("Toutes les cartes SIM captent ce relais.")
            or ("Seules les SIM " .. LastSignal.Sim.opName(rop) .. " captent ce relais."), y)
        y = y + 6
    end

    -- Nom.
    self:text("Nom", LX, y, DIM, UIFont.Small)
    self:text(self:ellipsis(r.name, UIFont.Small, 160), VALUE_X, y, GREEN, UIFont.Small)
    self:lcdButton(LX + LW, y, "Renommer", function(win)
        local relay = win:relay()
        win:askText("Nouveau nom du relais :", relay and relay.name or "", function(text)
            win:send("rename", { name = text })
        end, false)
    end, nil, nil, "right")
    y = y + ROW + 8
    if r.kind == "mobile" then
        y = self:note("Relais mobile : il s'arr\195\170te si le camion roule ou n'a plus de batterie.", y)
    end
end

-- ---------- ACCÈS ----------
function LS_RelayPanel:drawAccess(r, y)
    local me = self:me()
    -- Responsable.
    self:text("Responsable", LX, y, DIM, UIFont.Small)
    if r.owner then
        self:text(r.owner == me and (r.owner .. " (toi)") or r.owner, VALUE_X, y, GREEN, UIFont.Small)
    else
        self:text("personne", VALUE_X, y, AMBER, UIFont.Small)
        if self:onSite(r) then
            self:lcdButton(LX + LW, y, "Devenir responsable", function(win) win:send("claim") end, nil, nil, "right")
        end
    end
    y = y + ROW + 4
    if not self:canEdit(r) then return self:locked(r, y) end

    -- Mot de passe.
    self:text("Acc\195\168s", LX, y, DIM, UIFont.Small)
    if r.kind == "private" then
        self:text("r\195\169seau priv\195\169", VALUE_X, y, AMBER, UIFont.Small)
        self:lcdButton(LX + LW, y, "Changer le mot de passe", function(win)
            win:askText("Nouveau mot de passe :", "", function(pw) win:send("lock", { password = pw }) end, false)
        end, nil, nil, "right")
    elseif r.locked then
        self:text("membres seulement", VALUE_X, y, AMBER, UIFont.Small)
        local w = self:lcdButton(LX + LW, y, "Ouvrir \195\160 tous", function(win) win:send("unlock") end, nil, nil, "right")
        self:lcdButton(LX + LW - w - 8, y, "Mot de passe", function(win)
            win:askText("Nouveau mot de passe :", "", function(pw) win:send("lock", { password = pw }) end, false)
        end, nil, nil, "right")
    else
        self:text("public", VALUE_X, y, GREEN, UIFont.Small)
        self:lcdButton(LX + LW, y, "Verrouiller", function(win)
            win:askText("Mot de passe pour se connecter au relais :", "", function(pw) win:send("lock", { password = pw }) end, false)
        end, nil, nil, "right")
    end
    y = y + ROW + 4

    -- Pare-feu.
    self:text("Pare-feu", LX, y, DIM, UIFont.Small)
    local fw = r.firewall or 0
    self:text("niveau " .. fw .. " sur 3", VALUE_X, y, fw > 0 and GREEN or AMBER, UIFont.Small)
    if fw < 3 then
        if LastSignal.perkLevel(self.player, Perks.Electricity) >= 3 then
            self:lcdButton(LX + LW, y, "Renforcer", function(win) win:send("firewall") end, nil, nil, "right")
        else
            self:lcdButton(LX + LW, y, "\195\137lectricit\195\169 3", nil, nil, FAINT, "right")
        end
    end
    y = y + ROW + 6

    -- Membres.
    local list = memberList(r)
    self:text("Membres (" .. #list .. ")", LX, y, DIM, UIFont.Small)
    y = y + ROW
    self:rect(LX, y - 4, LW, 1, FAINT)
    local maxRows = math.floor((SY + SH - 12 - y) / ROW)
    self.scroll = math.max(0, math.min(self.scroll, #list - maxRows))
    for i = self.scroll + 1, math.min(#list, self.scroll + maxRows) do
        local name = list[i]
        local role = name == r.owner and "responsable" or ((r.admins and r.admins[name]) and "admin" or "membre")
        self:text(self:ellipsis(name, UIFont.Small, 150), LX, y, GREEN, UIFont.Small)
        self:text(role, VALUE_X, y, DIM, UIFont.Small)
        if name ~= r.owner then
            local w = self:lcdButton(LX + LW, y, "Retirer", function(win, who) win:send("kick", { who = who }) end, name, RED, "right")
            if r.owner == self:me() then
                self:lcdButton(LX + LW - w - 8, y, role == "admin" and "Retirer admin" or "Admin",
                    function(win, who) win:send("admin", { who = who }) end, name, nil, "right")
            end
        end
        y = y + ROW
    end
    if #list == 0 then
        self:note(W.relayLocked(r) and "Personne pour l'instant." or "Relais public : tout le monde peut s'y connecter.", y)
    end
end

-- ---------- JOURNAL ----------
function LS_RelayPanel:drawLog(r, y)
    local events = {}
    for i = #(r.events or {}), 1, -1 do table.insert(events, r.events[i]) end
    if #events == 0 then
        self:note("Rien \195\160 signaler. Le journal note les pannes, les coupures de courant, les connexions et les intrusions.", y)
        return
    end
    local maxRows = math.floor((SY + SH - 12 - y) / ROW)
    self.scroll = math.max(0, math.min(self.scroll, #events - maxRows))
    for i = self.scroll + 1, math.min(#events, self.scroll + maxRows) do
        local e = events[i]
        local alert = string.find(e.text, "^ALERTE") or string.find(e.text, "^SURCHAUFFE") or string.find(e.text, "^Coupure")
        self:text(e.t or "", LX, y, DIM, UIFont.Small)
        self:text(self:ellipsis(e.text, UIFont.Small, LX + LW - 140), 140, y, alert and RED or GREEN, UIFont.Small)
        y = y + ROW
    end
    if #events > maxRows then
        self:text("Molette : faire d\195\169filer", LX + LW, SY + SH - 22, FAINT, UIFont.Small, "right")
    end
end

-- ---------- ENTRETIEN ----------
function LS_RelayPanel:drawService(r, y)
    local site = self:onSite(r)
    local me = self:me()
    if not site then
        y = self:note("\195\128 DISTANCE : l'entretien se fait sur place, devant l'armoire ou l'antenne.", y, AMBER)
    end
    -- Matériel.
    self:text("Mat\195\169riel", LX, y, DIM, UIFont.Small)
    local broken = not r.repaired and r.kind ~= "private"
    self:text(broken and "EN PANNE" or "en bon \195\169tat", VALUE_X, y, broken and RED or GREEN, UIFont.Small)
    if broken and site then
        local missing = LastSignal.repairMissing and LastSignal.repairMissing(self.player)
        if missing then
            self:lcdButton(LX + LW, y, "R\195\169parer", nil, nil, FAINT, "right")
            y = y + ROW
            y = self:note(missing, y, AMBER)
        else
            self:lcdButton(LX + LW, y, "R\195\169parer", function(win)
                local relay = win:relay()
                if relay and LastSignal.repairRelay then LastSignal.repairRelay(win.player, relay) end
            end, nil, nil, "right")
            y = y + ROW
        end
    else
        y = y + ROW
    end
    y = y + 4

    -- Courant.
    self:text("Courant", LX, y, DIM, UIFont.Small)
    self:text(self:ellipsis(powerSource(r, true), UIFont.Small, 150), VALUE_X, y, r.powered and GREEN or AMBER, UIFont.Small)
    if site and r.kind ~= "mobile" then
        self:lcdButton(LX + LW, y, "V\195\169rifier", function(win)
            local relay = win:relay()
            if not relay then return end
            local sq = getCell():getGridSquare(relay.x, relay.y, relay.z or 0)
            local powered = sq and LastSignal.hasPower(sq) or false
            LastSignal.send(win.player, "relayPower", { id = relay.id, powered = powered })
            win:toast(powered and "Courant : OK" or "Pas de courant")
        end, nil, nil, "right")
    end
    y = y + ROW + 8

    -- Démonter / supprimer (installations des joueurs).
    if r.owner == me and (r.kind == "antenna" or r.kind == "satellite" or r.kind == "private") then
        local label = (r.kind == "private" and not r.placed) and "Supprimer le r\195\169seau" or "D\195\169monter et reprendre"
        if not site then
            self:lcdButton(LX, y, label, nil, nil, FAINT)
        elseif self.confirm == "remove" then
            local w = self:lcdButton(LX, y, "Confirmer : " .. string.lower(label), function(win)
                win.confirm = nil
                local relay = win:relay()
                if not relay then return end
                if relay.kind == "private" and not relay.placed then
                    win:send("remove")
                    return
                end
                -- Appareil posé : le serveur retire l'objet du monde et le rend.
                if relay.placed then
                    local rid = relay.id
                    LastSignal.doAction(win.player, 300, "Craft", function(p)
                        LastSignal.send(p, "relayAdmin", { id = rid, op = "remove" })
                    end)
                    return
                end
                local kit = relay.kind == "satellite" and "LastSignal.SatelliteDish" or "LastSignal.AntennaKit"
                local id = relay.id
                LastSignal.doAction(win.player, 600, "Craft", function(p)
                    LastSignal.send(p, "relayAdmin", { id = id, op = "remove" })
                    p:getInventory():AddItem(kit)
                end)
            end, nil, RED)
            self:lcdButton(LX + w + 8, y, "Annuler", function(win) win.confirm = nil end)
        else
            self:lcdButton(LX, y, label, function(win) win.confirm = "remove" end, nil, AMBER)
        end
        y = y + ROW + 8
    end

    if r.kind == "private" then
        y = self:note("Un r\195\169seau priv\195\169 ne tombe pas en panne : il lui faut seulement du courant.", y)
    elseif r.kind == "mobile" then
        y = self:note("Relais mobile : pour le replier, clic droit sur le camion.", y)
    end
end

-- =====================================================================
-- Saisie de texte : une invite dans l'écran vert (le clavier du PC sert à taper)
-- =====================================================================
function LS_RelayPanel:drawAsk()
    local a = self.asking
    self:rect(SX, SY, SW, SH, c(0.024, 0.063, 0.035))
    self:zone(SX, SY, SW, SH, function() end)
    local y = SY + 40
    for _, l in ipairs(self:wrap(a.title, UIFont.Small, LW)) do
        self:text(l, LX, y, GREEN, UIFont.Small)
        y = y + 18
    end
    y = y + 10
    self:text(">", LX, y + 3, GREEN, UIFont.Medium)
    local h = K.place(self, LX + 18, y, LW - 18, UIFont.Medium, GREEN)
    self:rect(LX + 18, y + h, LW - 18, 1, DIM)
    y = y + h + 24
    local w = self:lcdButton(LX, y, "Valider (Entr\195\169e)", function(win) K.finish(win, true) end)
    self:lcdButton(LX + w + 10, y, "Annuler (\195\137chap)", function(win) K.finish(win, false) end, nil, DIM)
end

-- =====================================================================
-- Image par image
-- =====================================================================
function LS_RelayPanel:prerender()
    self.zones = {}
    local r = self:relay()
    if not r then
        self:close()
        return
    end
    -- Sur place : on ferme si on s'éloigne, sauf si on gère le relais (on reste connecté à distance).
    local site = self:onSite(r)
    if not site and not W.canManage(r, self:me()) then
        self:close()
        return
    end
    if not site and self.confirm then self.confirm = nil end

    -- Façade.
    if LastSignal.tex("relay_panel") then
        self:img("relay_panel", 0, 0, PW, PH)
    else
        self:rect(0, 0, PW, PH, c(0.23, 0.24, 0.26))
        self:rect(SX, SY, SW, SH, c(0.02, 0.06, 0.03))
    end

    -- Plaque du nom.
    self:text(self:ellipsis(r.name, UIFont.Medium, 300), 52, 22, WHITE, UIFont.Medium)
    self:text(site and "SUR PLACE" or "\195\128 DISTANCE", 508, 25, site and GREY or AMBER, UIFont.Small, "right")

    -- Haut de l'écran : onglet + heure.
    local tabLabel = "?"
    for _, t in ipairs(TABS) do if t.id == self.tab then tabLabel = t.label end end
    local model = MODELS[r.kind] or (LastSignal.Sim.brand(LastSignal.Sim.relayOperator(r)) .. "  RX-93")
    self:text(model .. "  >  " .. tabLabel, LX, SY + 8, DIM, UIFont.Small)
    self:text(LastSignal.clockText(), LX + LW, SY + 8, DIM, UIFont.Small, "right")
    self:rect(LX, SY + 28, LW, 1, FAINT)
    local y = SY + 40

    if self.tab == "state" then self:drawState(r, y)
    elseif self.tab == "settings" then self:drawSettings(r, y)
    elseif self.tab == "access" then self:drawAccess(r, y)
    elseif self.tab == "log" then self:drawLog(r, y)
    elseif self.tab == "service" then self:drawService(r, y)
    end

    local t = self:currentToast()
    if t then
        local w = self:textWidth(t, UIFont.Small) + 24
        self:rect(SX + (SW - w) / 2, SY + SH - 34, w, 24, c(0.02, 0.06, 0.03))
        self:rect(SX + (SW - w) / 2, SY + SH - 34, w, 1, GREEN)
        self:text(t, SX + SW / 2, SY + SH - 30, GREEN, UIFont.Small, "center")
    end

    -- Touches sous l'écran.
    for i, tab in ipairs(TABS) do
        self:key(46 + (i - 1) * 94, 428, 88, 30, tab.label, function(win, id)
            if win.asking then K.finish(win, false) end
            win.tab = id
            win.scroll = 0
            win.confirm = nil
        end, tab.id, self.tab == tab.id)
    end

    -- Voyants.
    self:text("VOYANTS", 612, 18, GREY, UIFont.Small, "center")
    local active = W.relayActive(r) or (W.ameriGlobeUp() and not r.off and r.kind ~= "private")
    local now = LastSignal.hours()
    local lastIntrusion = r.intrusions and r.intrusions[#r.intrusions]
    local alarm = (not r.repaired and r.kind ~= "private") or (r.disabledUntil or 0) > now
        or (lastIntrusion ~= nil and now - (lastIntrusion.h or 0) < 24)
    self:led(552, 46, r.powered == true, GREEN, "COURANT")
    self:led(552, 84, active and blink(500), GREEN, "SIGNAL")
    self:led(552, 122, alarm and blink(300), RED, "ALARME")
    self:led(552, 160, W.relayLocked(r), AMBER, "ACC\195\136S PRIV\195\137")

    -- Interrupteur Marche / Arrêt.
    self:text("MARCHE / ARR\195\138T", 612, 222, GREY, UIFont.Small, "center")
    local canEdit = self:canEdit(r)
    local bx, by = 586, 248
    self:rect(bx - 2, by - 2, 56, 84, KEY_LO)
    self:rect(bx, by, 52, 80, c(0.1, 0.11, 0.12))
    local on = not r.off
    local lever = on and by + 4 or by + 40
    self:rect(bx + 4, lever, 44, 36, on and c(0.75, 0.2, 0.18) or KEY)
    self:rect(bx + 4, lever, 44, 3, on and c(0.95, 0.4, 0.35) or KEY_HI)
    self:text("I", bx + 26, by + 12, on and WHITE or GREY, UIFont.Medium, "center")
    self:text("O", bx + 26, by + 48, on and GREY or WHITE, UIFont.Medium, "center")
    if canEdit then
        self:zone(bx, by, 52, 80, function(win) win:send("toggle") end)
    end

    -- Fermer.
    self:key(544, 428, 136, 30, "FERMER", function(win) win:close() end)

    -- Saisie en cours (renommer, mot de passe).
    K.draw(self)
end

function LS_RelayPanel:render()
end

function LS_RelayPanel:onMouseWheel(del)
    self.scroll = math.max(0, self.scroll + del)
    return true
end

function LS_RelayPanel:close()
    if self.asking then K.finish(self, false) end
    self:setVisible(false)
    self:removeFromUIManager()
    if LastSignal.relayPanel == self then LastSignal.relayPanel = nil end
end

-- Ouvre le panneau du relais "id". Sur place : tout le monde. À distance : seulement ceux qui le gèrent,
-- avec du réseau (ou depuis un ordinateur allumé).
function LastSignal.openRelayPanel(id, player)
    local r = W.data().relays[id]
    if not r or not player then return end
    local name = LastSignal.playerName(player)
    local site = LastSignal.distance(player:getX(), player:getY(), r.x, r.y) <= ON_SITE
    if not site then
        if not W.canManage(r, name) then
            player:Say("Je ne g\195\168re pas ce relais : il faut aller sur place.")
            return
        end
        if W.playerCoverage(player) == 0 and not LastSignal.computer then
            player:Say("Pas de r\195\169seau pour joindre le relais.")
            return
        end
    end
    if LastSignal.relayPanel then LastSignal.relayPanel:close() end
    local win = LS_RelayPanel:new(getCore():getScreenWidth() / 2 - PW / 2, getCore():getScreenHeight() / 2 - PH / 2, id, player)
    win:initialise()
    win:addToUIManager()
    LastSignal.relayPanel = win
end
