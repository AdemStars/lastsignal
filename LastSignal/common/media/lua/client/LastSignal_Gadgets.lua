-- Last Signal : les petits appareils à écran (lot 8).
--   Flipper Zero      : outil de piratage de poche (réseaux, portes de garage, voitures, traceurs,
--                       brouilleurs, vrais et faux SOS).
--   Bipeur            : reçoit les messages courts, capte plus loin qu'un téléphone.
--   Détecteur de signal : force du signal et direction du relais le plus proche, même en panne.
--   Cabine téléphonique : appeler un numéro (messages enregistrés).
-- Tous partagent la même petite fenêtre : un écran, une croix (haut, bas, OK) et un bouton retour.
require "ISUI/ISPanel"
require "LastSignal_PhoneUI"
require "LastSignal_World"

local W = LastSignal.World

LS_Gadget = ISPanel:derive("LS_Gadget")
for _, name in ipairs({ "img", "rect", "text", "textWidth", "fontHeight", "wrap", "ellipsis", "zone",
    "onMouseDown", "onMouseWheel", "toast", "currentToast" }) do
    LS_Gadget[name] = LS_Phone[name]
end

local function c(r, g, b) return { r = r, g = g, b = b, a = 1 } end

-- Habillage de chaque appareil : taille, image du boîtier, écran, couleurs.
local STYLES = {
    flipper  = { w = 420, h = 200, body = "flipper_body", sx = 34, sy = 34, sw = 256, sh = 132,
                 bg = c(1.0, 0.55, 0.15), ink = c(0.12, 0.05, 0.0), pad = { x = 352, y = 100, r = 44 }, title = "Flipper Zero" },
    pager    = { w = 320, h = 170, body = "pager_body", sx = 26, sy = 30, sw = 200, sh = 96,
                 bg = c(0.55, 0.65, 0.5), ink = c(0.06, 0.1, 0.05), pad = { x = 272, y = 84, r = 34 }, title = "Bipeur" },
    detector = { w = 300, h = 200, body = "detector_body", sx = 24, sy = 30, sw = 180, sh = 120,
                 bg = c(0.1, 0.12, 0.1), ink = c(0.35, 1.0, 0.45), pad = { x = 252, y = 100, r = 34 }, title = "D\195\169tecteur de signal" },
    payphone = { w = 320, h = 200, body = "payphone_body", sx = 26, sy = 30, sw = 200, sh = 120,
                 bg = c(0.08, 0.1, 0.14), ink = c(0.95, 0.75, 0.3), pad = { x = 272, y = 100, r = 34 }, title = "Cabine" },
}

local LINE = 16
LastSignal.Gadgets = LastSignal.Gadgets or {}
local G = LastSignal.Gadgets

function LS_Gadget:new(x, y, kind, item, player, data)
    local st = STYLES[kind]
    local o = ISPanel.new(self, x, y, st.w, st.h)
    o.kind, o.st, o.item, o.player, o.data = kind, st, item, player, data or {}
    o.screen = "menu"
    o.sel = 1
    o.scroll = 0
    o.stack = {}
    o.zones = {}
    o.moveWithMouse = true
    o.background = false
    return o
end

-- ---------- Écran ----------
function LS_Gadget:line(n, str, selected, align)
    local st = self.st
    local y = st.sy + 4 + n * LINE
    if y + LINE > st.sy + st.sh then return end
    if selected then self:rect(st.sx + 2, y - 1, st.sw - 4, LINE, st.ink) end
    local col = selected and st.bg or st.ink
    str = self:ellipsis(str, UIFont.Small, st.sw - 12)
    if align == "center" then
        self:text(str, st.sx + st.sw / 2, y, col, UIFont.Small, "center")
    else
        self:text(str, st.sx + 6, y, col, UIFont.Small)
    end
end

-- Texte long coupé en lignes, à partir de la ligne n.
function LS_Gadget:para(n, str)
    for _, l in ipairs(self:wrap(str, UIFont.Small, self.st.sw - 12)) do
        self:line(n, l)
        n = n + 1
    end
    return n
end

function LS_Gadget:go(screen, extra)
    table.insert(self.stack, { screen = self.screen, sel = self.sel, extra = self.extra })
    self.screen, self.sel, self.scroll, self.extra = screen, 1, 0, extra
end

function LS_Gadget:goBack()
    local prev = table.remove(self.stack)
    if not prev then self:close() return end
    self.screen, self.sel, self.extra, self.scroll = prev.screen, prev.sel, prev.extra, 0
end

-- Liste avec sélection : items = { {label, fn}, ... }. Les lignes visibles dépendent de la taille de l'écran.
function LS_Gadget:menuList(title, items, empty)
    self:line(0, title, false, "center")
    local rows = math.floor((self.st.sh - 8) / LINE) - 1
    if #items == 0 then
        self:para(1, empty or "Rien ici.")
        self.items = {}
        return
    end
    if self.sel > #items then self.sel = #items end
    local first = math.max(1, math.min(self.sel - math.floor(rows / 2), #items - rows + 1))
    for i = first, math.min(#items, first + rows - 1) do
        local n = i - first + 1
        self:line(n, items[i].label, i == self.sel)
        self:zone(self.st.sx, self.st.sy + 4 + n * LINE, self.st.sw, LINE, function(g, idx)
            g.sel = idx
            local it = g.items and g.items[idx]
            if it and it.fn then it.fn(g) end
        end, i)
    end
    self.items = items
end

-- ---------- Boutons : croix + OK + retour ----------
function LS_Gadget:press(key)
    if key == "up" then self.sel = math.max(1, self.sel - 1)
    elseif key == "down" then self.sel = self.sel + 1
    elseif key == "ok" then
        local it = self.items and self.items[self.sel]
        if it and it.fn then it.fn(self) end
    elseif key == "back" then self:goBack()
    end
end

function LS_Gadget:drawPad()
    local p = self.st.pad
    local r = p.r
    local s = math.floor(r * 0.7)
    local keys = {
        { "up", p.x - s / 2, p.y - r - 2, s, s },
        { "down", p.x - s / 2, p.y + r - s + 2, s, s },
        { "ok", p.x - s / 2, p.y - s / 2, s, s },
        { "back", p.x + r - 6, p.y + r - 2, s, s },
    }
    if not LastSignal.tex(self.st.body) then
        local label = { up = "^", down = "v", ok = "OK", back = "<" }
        for _, k in ipairs(keys) do
            self:rect(k[2], k[3], k[4], k[5], c(0.3, 0.3, 0.32))
            self:text(label[k[1]], k[2] + k[4] / 2, k[3] + 4, c(1, 1, 1), UIFont.Small, "center")
        end
    end
    for _, k in ipairs(keys) do
        self:zone(k[2], k[3], k[4], k[5], function(g, key) g:press(key) end, k[1])
    end
end

function LS_Gadget:prerender()
    self.zones = {}
    self.items = nil
    local st = self.st
    if self.item and not self.player:getInventory():containsRecursive(self.item) then self:close() return end
    if LastSignal.tex(st.body) then
        self:img(st.body, 0, 0, st.w, st.h)
    else
        self:rect(0, 0, st.w, st.h, c(0.85, 0.85, 0.82))
        self:text(st.title, 12, 8, c(0.2, 0.2, 0.2), UIFont.Small)
    end
    self:rect(st.sx, st.sy, st.sw, st.sh, st.bg)
    local def = G[self.kind]
    local fn = def and def[self.screen]
    if fn then fn(self) end
    local toast = self:currentToast()
    if toast then
        self:rect(st.sx, st.sy + st.sh - LINE - 2, st.sw, LINE + 2, st.ink)
        self:text(self:ellipsis(toast, UIFont.Small, st.sw - 8), st.sx + 4, st.sy + st.sh - LINE, st.bg, UIFont.Small)
    end
    self:drawPad()
    -- Fermer : coin en haut à droite.
    self:text("x", st.w - 14, 4, c(0.3, 0.3, 0.3), UIFont.Small, "center")
    self:zone(st.w - 26, 0, 26, 22, function(g) g:close() end)
end

function LS_Gadget:render() end

function LS_Gadget:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if LastSignal.gadget == self then LastSignal.gadget = nil end
end

function LastSignal.openGadget(kind, item, player, data)
    if LastSignal.gadget then LastSignal.gadget:close() end
    local st = STYLES[kind]
    local win = LS_Gadget:new(getCore():getScreenWidth() / 2 - st.w / 2, getCore():getScreenHeight() / 2 - st.h / 2, kind, item, player, data)
    win:initialise()
    win:addToUIManager()
    LastSignal.gadget = win
    return win
end

-- =====================================================================
-- Flipper Zero
-- =====================================================================
local F = {}
G.flipper = F

local function level(g) return LastSignal.perkLevel(g.player, Perks.Electricity) end

function F.menu(g)
    g:menuList("Flipper Zero", {
        { label = "Sub-GHz : r\195\169seaux", fn = function(x) x:go("nets") end },
        { label = "Portes de garage", fn = function(x) x:go("garage") end },
        { label = "Voiture", fn = function(x) x:go("car") end },
        { label = "D\195\169tecteur", fn = function(x) x:go("detect") end },
        { label = "SOS re\195\167us", fn = function(x) x:go("sos") end },
        { label = "Envoyer un faux SOS", fn = function(x) x:go("fakesos") end },
        -- Partage de position (LastSignal_Apps_Pos.lua) : écouter les positions, fausse position.
        { label = "Positions", fn = function(x) if F.pos then x:go("pos") end end },
        { label = "Fausse position", fn = function(x) if F.fakepos then x:go("fakepos") end end },
        { label = "Infos", fn = function(x) x:go("about") end },
    })
end

-- Réseaux privés à portée, avec écoute / infiltration / coupure.
function F.nets(g)
    local items = {}
    local px, py = g.player:getX(), g.player:getY()
    for _, r in pairs(W.data().relays) do
        if W.relayLocked(r) and W.relayActive(r) and LastSignal.distance(px, py, r.x, r.y) <= W.relayRadius(r) then
            table.insert(items, { label = r.name .. " (" .. LastSignal.distanceText(LastSignal.distance(px, py, r.x, r.y)) .. ")",
                fn = function(x) x:go("net", r.id) end })
        end
    end
    g:menuList("R\195\169seaux priv\195\169s", items, "Aucun r\195\169seau priv\195\169 \195\160 port\195\169e.")
end

function F.net(g)
    local r = W.data().relays[g.extra or ""]
    if not r then g:goBack() return end
    local fw = r.firewall or 0
    local lv = level(g)
    local function act(a, need)
        return { label = ({ listen = "\195\137couter", join = "S'infiltrer", cut = "Couper 24 h" })[a] .. " (\195\137lec. " .. (need + fw) .. ")",
            fn = function(x)
                if lv < need + fw then x:toast("\195\137lectricit\195\169 trop faible") return end
                LastSignal.send(x.player, "relayHack", { id = r.id, action = a })
                if a == "listen" then x:go("log", r.id) end
            end }
    end
    g:menuList(r.name .. (fw > 0 and (" [pare-feu " .. fw .. "]") or ""),
        { act("listen", 3), act("join", 5), act("cut", 7) })
end

function F.log(g)
    local r = W.data().relays[g.extra or ""]
    g:line(0, "Messages capt\195\169s", false, "center")
    local n = 1
    local log = r and r.log or {}
    if #log == 0 then g:para(1, "Rien capt\195\169 pour l'instant.") return end
    for i = #log, 1, -1 do
        n = g:para(n, log[i].from .. " > " .. log[i].to .. " : " .. log[i].text)
        if n > 7 then break end
    end
end

-- Portes de garage et barrières électriques à moins de 10 cases.
local function isGarageDoor(o)
    if not o then return false end
    local sprite = LastSignal.call(LastSignal.call(o, "getSprite"), "getName") or ""
    local s = string.lower(sprite)
    if string.find(s, "garage") or string.find(s, "barrier") or string.find(s, "gate") then return true end
    local props = LastSignal.call(o, "getProperties")
    return props ~= nil and ((LastSignal.call(props, "has", "GarageDoor") or LastSignal.call(props, "Is", "GarageDoor")) == true)
end

G.isGarageDoor = isGarageDoor

function G.findGarageDoors(player, radius)
    local found = {}
    local cell = getCell()
    local px, py, pz = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    for dx = -radius, radius do
        for dy = -radius, radius do
            local sq = cell:getGridSquare(px + dx, py + dy, pz)
            if sq then
                local objs = sq:getObjects()
                for i = 0, objs:size() - 1 do
                    local o = objs:get(i)
                    if (instanceof(o, "IsoDoor") or instanceof(o, "IsoThumpable")) and isGarageDoor(o) then
                        table.insert(found, { obj = o, x = px + dx, y = py + dy, z = pz })
                    end
                end
            end
        end
    end
    return found
end

function G.toggleDoor(player, o)
    local ok = pcall(function() o:ToggleDoor(player) end)
    if not ok then ok = pcall(function() o:ToggleDoorSilent() end) end
    return ok
end

function F.garage(g)
    local items = {}
    for _, d in ipairs(G.findGarageDoors(g.player, 10)) do
        table.insert(items, { label = "Porte " .. d.x .. "," .. d.y, fn = function(x)
            if level(x) < 2 then x:toast("\195\137lectricit\195\169 2 requise") return end
            x:toast(G.toggleDoor(x.player, d.obj) and "Signal envoy\195\169" or "La porte ne r\195\169pond pas")
        end })
    end
    g:menuList("Portes de garage", items, "Aucune porte de garage ou barri\195\168re \195\160 moins de 10 m.")
end

-- Voiture la plus proche : déverrouiller, démarrer, copier la clé.
function F.car(g)
    local v = LastSignal.nearestVehicle(g.player, 5)
    if not v then g:line(0, "Voiture", false, "center"); g:para(1, "Aucune voiture \195\160 moins de 5 m.") return end
    local lv = level(g)
    g:menuList("Voiture \195\160 port\195\169e", {
        { label = "D\195\169verrouiller (\195\137lec. 5)", fn = function(x)
            if lv < 5 then x:toast("\195\137lectricit\195\169 5 requise") return end
            if LastSignal.Keys and LastSignal.Keys.setLocks then LastSignal.Keys.setLocks(x.player, v, false) end
            LastSignal.addXP(x.player, Perks.Electricity, 3)
            x:toast("Portes d\195\169verrouill\195\169es")
        end },
        { label = "D\195\169marrer (\195\137lec. 7)", fn = function(x)
            if lv < 7 then x:toast("\195\137lectricit\195\169 7 requise") return end
            LastSignal.send(x.player, "hotwire", { vehicle = v:getId() })
            x:toast("Moteur pr\195\170t \195\160 d\195\169marrer")
        end },
        { label = "Copier la cl\195\169 (\195\137lec. 6)", fn = function(x)
            if lv < 6 then x:toast("\195\137lectricit\195\169 6 requise") return end
            local phone = LastSignal.hasChargedPhone(x.player)
            if not phone or LastSignal.getModel(phone).model == "nokia" then x:toast("Il faut un smartphone") return end
            local data = phone:getModData()
            data.keys = data.keys or {}
            table.insert(data.keys, { id = v:getKeyId(), name = "Cl\195\169 pirat\195\169e" })
            x:toast("Cl\195\169 copi\195\169e dans le t\195\169l\195\169phone")
        end },
    })
end

-- Traceurs GPS cachés à proximité et brouilleurs allumés (avec direction).
function F.detect(g)
    local px, py = g.player:getX(), g.player:getY()
    local me = LastSignal.playerName(g.player)
    local items = {}
    for _, t in pairs(W.data().trackers) do
        local d = LastSignal.distance(px, py, t.x or 0, t.y or 0)
        if d <= 15 and t.owner ~= me then
            table.insert(items, { label = "Traceur cach\195\169 \195\160 " .. LastSignal.distanceText(d) })
        end
    end
    local now = LastSignal.hours()
    for _, j in pairs(W.data().jammers) do
        local on = (j.fixed and j.powered) or (not j.fixed and (j.untilH or 0) > now)
        local d = LastSignal.distance(px, py, j.x, j.y)
        if on and d <= 500 then
            table.insert(items, { label = "Brouilleur " .. LastSignal.distanceText(d) .. " " .. LastSignal.direction(px, py, j.x, j.y) })
        end
    end
    g:menuList("D\195\169tecteur", items, "Aucun traceur sur toi ni brouilleur dans les 500 m.")
end

-- Les SOS reçus : le Flipper sait dire lesquels sont faux.
function F.sos(g)
    local items = {}
    local list = W.data().sos
    for i = #list, 1, -1 do
        local s = list[i]
        table.insert(items, { label = (s.fake and "FAUX " or "VRAI ") .. s.from .. " " .. s.x .. "," .. s.y })
    end
    g:menuList("SOS re\195\167us", items, "Aucun SOS pour l'instant.")
end

function F.fakesos(g)
    g:menuList("Faux SOS (\195\137lec. 3)", {
        { label = "> Envoyer depuis ici", fn = function(x)
            if level(x) < 3 then x:toast("\195\137lectricit\195\169 3 requise") return end
            LastSignal.send(x.player, "sos", { x = x.player:getX(), y = x.player:getY(), fake = true, text = "Bless\195\169, venez vite" })
            x:toast("Faux SOS envoy\195\169")
        end },
        { label = "(attire les autres joueurs ici : un pi\195\168ge)" },
    })
end

function F.about(g)
    g:line(0, "Infos", false, "center")
    g:para(1, "\195\137lectricit\195\169 : " .. level(g) .. ". \195\137couter 3, s'infiltrer 5, couper 7 (+ pare-feu). Garage 2, voiture 5 \195\160 7.")
end

-- =====================================================================
-- Bipeur : les derniers messages, en gros.
-- =====================================================================
local P = {}
G.pager = P
function P.menu(g)
    local items = {}
    local msgs = LastSignal.SMS and LastSignal.SMS.messages(g.player) or {}
    for i = #msgs, 1, -1 do
        local m = msgs[i]
        if not m.me then
            table.insert(items, { label = LastSignal.SMS.displayName(g.player, m.c) .. " : " .. m.x, fn = function(x) x:go("read", m) end })
        end
        if #items >= 10 then break end
    end
    g:menuList("Bipeur", items, "Aucun message.")
end
function P.read(g)
    local m = g.extra
    if not m then g:goBack() return end
    g:line(0, LastSignal.SMS.displayName(g.player, m.c), false, "center")
    g:para(1, m.x)
end

-- =====================================================================
-- Détecteur de signal : barres, relais le plus proche (même en panne) et direction.
-- =====================================================================
local D = {}
G.detector = D
function D.menu(g)
    local p = g.player
    local px, py = p:getX(), p:getY()
    local bars, net = W.coverage(px, py, LastSignal.playerName(p))
    g:line(0, "Signal : " .. string.rep("|", bars) .. string.rep(".", 4 - bars) .. "  " .. (net or "aucun"))
    local best, bestD = nil, 999999
    for _, r in pairs(W.data().relays) do
        local d = LastSignal.distance(px, py, r.x, r.y)
        if d < bestD then best, bestD = r, d end
    end
    if best then
        g:line(1, "Relais le plus proche :")
        g:line(2, LastSignal.distanceText(bestD) .. " " .. LastSignal.direction(px, py, best.x, best.y))
        g:line(3, best.name)
        g:line(4, LastSignal.relayStatus and LastSignal.relayStatus(best) or "")
    else
        g:line(1, "Aucun relais connu.")
    end
    -- Les armoires de locaux techniques à moins de 30 cases sont repérées et ajoutées.
    g:line(6, "OK : balayer les environs")
    g.items = { { fn = function(x)
        local n = LastSignal.scanRelays and LastSignal.scanRelays(x.player, 30) or 0
        x:toast(n > 0 and (n .. " local(aux) rep\195\169r\195\169(s)") or "Rien de nouveau")
    end } }
    g.sel = 1
end

-- =====================================================================
-- Cabine téléphonique : composer un numéro (messages enregistrés).
-- =====================================================================
local C = {}
G.payphone = C
function C.menu(g)
    local up = W.landlineUp(g.player:getX(), g.player:getY())
    if not up then
        g:line(0, "Cabine t\195\169l\195\169phonique", false, "center")
        g:para(1, "Pas de tonalit\195\169. Il faut r\195\169parer le central t\195\169l\195\169phonique du quartier.")
        return
    end
    g:menuList("Cabine : tonalit\195\169", {
        { label = "Composer un num\195\169ro", fn = function(x)
            LastSignal.askText(x.player, "Num\195\169ro :", "555-", function(num)
                local rec = LastSignal.Calls and LastSignal.Calls.recorded(num)
                x:go("msg", rec or "Ce num\195\169ro n'est plus attribu\195\169.")
            end)
        end },
        { label = "Num\195\169ros connus", fn = function(x) x:go("known") end },
    })
end
function C.known(g)
    local items = {}
    for num, label in pairs(LastSignal.Calls and LastSignal.Calls.knownNumbers(g.player) or {}) do
        table.insert(items, { label = num .. " " .. label, fn = function(x)
            x:go("msg", LastSignal.Calls.recorded(num) or "Pas de r\195\169ponse.")
        end })
    end
    table.sort(items, function(a, b) return a.label < b.label end)
    g:menuList("Num\195\169ros connus", items, "Aucun num\195\169ro. Cherche des cartes de visite et des post-it.")
end
function C.msg(g)
    g:line(0, "Message enregistr\195\169", false, "center")
    g:para(1, g.extra or "")
end
