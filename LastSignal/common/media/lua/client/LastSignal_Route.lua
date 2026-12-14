-- Last Signal : l'app Route, pensée comme Waze / Google Maps (smartphones).
--  - La vraie carte du jeu s'affiche dans l'écran (même moteur que la mini-carte : UIWorldMap).
--  - Barre "Où aller ?" : choisir une destination (points enregistrés, traceurs, signalements).
--  - Un appui sur la carte pose une épingle ; "Itinéraire" lance le guidage.
--  - Guidage : bandeau vert avec flèche et consigne, ligne bleue, temps restant, heure d'arrivée.
--    Le trajet suit les rues (LastSignal_RouteGraph.lua) ; sans plan des rues, c'est une ligne droite.
--  - Bouton orange : signaler une horde, un danger, du ravitaillement, un refuge (partagé avec tous).
--  - La carte est entièrement découverte (décision d'Adi : un smartphone a toute la carte).
--  - Partage de position (LastSignal_PosClient.lua) : les amis qui me partagent leur position, leur
--    trajet, les épingles du groupe ; "Choisir sur la carte" pour envoyer un endroit par SMS.
-- Si la carte du jeu ne peut pas s'afficher, une vue simplifiée (quadrillage) la remplace.
require "ISUI/ISUIElement"
require "LastSignal_UI_Smartphone"
require "LastSignal_World"
require "LastSignal_RouteGraph"

local G = LastSignal.RouteGraph
local APPS = LastSignal.SmartApps
local U = LastSignal.SmartUI
local W = LastSignal.World
local c = U.c

local R = {}
LastSignal.Route = R

local BLUE = c(0.24, 0.52, 0.96)
local NAV_GREEN = c(0.05, 0.43, 0.27)
local PIN_RED = c(0.86, 0.22, 0.18)
local POINT_COL = c(0.93, 0.45, 0.12)
local TRACK_COL = c(0.55, 0.3, 0.85)
local ORANGE = c(0.99, 0.62, 0.08)
local BLACK = c(0, 0, 0)
local SHEET = 118          -- hauteur de la feuille du bas

R.REPORTS = {
    { kind = "Horde", icon = "rep_horde", col = c(0.85, 0.2, 0.2) },
    { kind = "Danger", icon = "rep_danger", col = c(0.95, 0.55, 0.1) },
    { kind = "Ravitaillement", short = "Ravito", icon = "rep_supply", col = c(0.2, 0.62, 0.3) },
    { kind = "Refuge", icon = "rep_refuge", col = c(0.22, 0.45, 0.9) },
}
local REPORT_BY = {}
for _, r in ipairs(R.REPORTS) do REPORT_BY[r.kind] = r end

local WORDS = { N = "Nord", NE = "Nord-Est", E = "Est", SE = "Sud-Est", S = "Sud", SO = "Sud-Ouest", O = "Ouest", NO = "Nord-Ouest" }

-- =====================================================================
-- Données : points, destination, lieux affichés
-- =====================================================================
function R.points(player)
    local md = player:getModData()
    md.LastSignalPoints = md.LastSignalPoints or {}
    return md.LastSignalPoints
end

-- La destination reste en mémoire même si on range le téléphone (comme un vrai GPS).
function R.nav(player)
    return player:getModData().LastSignalNav
end

function R.setNav(player, it)
    if it then
        -- Vers un ami : la destination suit sa position (who = son nom de joueur).
        player:getModData().LastSignalNav = { name = it.name, x = math.floor(it.x), y = math.floor(it.y),
            who = it.type == "friend" and it.who or nil }
    else
        player:getModData().LastSignalNav = nil
    end
end

function R.state(win)
    win.rt = win.rt or { follow = true, zoom = 17, view = "map" }
    return win.rt
end

-- Tout ce qu'on peut voir sur la carte ou choisir comme destination.
function R.items(player)
    local list = {}
    for i, pt in ipairs(R.points(player)) do
        table.insert(list, { type = "point", name = pt.name, x = pt.x, y = pt.y, index = i })
    end
    for _, t in pairs(W.data().trackers) do
        if t.x then table.insert(list, { type = "tracker", name = t.name or "Traceur", x = t.x, y = t.y, seenH = t.seenH }) end
    end
    -- Les signalements arrivent par le réseau.
    if LastSignal.isNetworkUp(player) then
        for _, r in ipairs(W.data().reports) do
            table.insert(list, { type = "report", name = r.kind, kind = r.kind, author = r.author, note = r.note,
                x = r.x, y = r.y, h = r.h, ok = r.ok })
        end
    end
    -- Partage de position : les amis (dernière position connue) et les épingles du groupe.
    local P = LastSignal.Pos
    local UIP = LastSignal.PosUI
    if P and P.view and UIP then
        local v = P.view(player)
        for _, pr in ipairs(v.people) do
            if pr.x then table.insert(list, UIP.friendItem(player, pr)) end
        end
        for _, pin in ipairs(v.pins) do
            table.insert(list, { type = "gpin", name = pin.kind, kind = pin.kind, note = pin.note, author = pin.author,
                x = pin.x, y = pin.y, h = pin.h, id = pin.id })
        end
    end
    return list
end

local function ago(h)
    local d = LastSignal.hours() - (h or 0)
    if d < 1 then return "il y a " .. math.max(1, math.floor(d * 60)) .. " min" end
    return "il y a " .. math.floor(d) .. " h"
end

function R.describe(player, it)
    local px, py = player:getX(), player:getY()
    local s = LastSignal.distanceText(LastSignal.distance(px, py, it.x, it.y)) .. " " .. LastSignal.direction(px, py, it.x, it.y)
    if it.type == "tracker" then
        s = s .. " \194\183 vu " .. ago(it.seenH)
    elseif it.type == "report" or it.type == "gpin" then
        s = s .. " \194\183 " .. tostring(it.author or "?") .. ", " .. ago(it.h)
        if it.note and it.note ~= "" and it.note ~= it.kind then s = s .. " \194\183 " .. it.note end
    elseif it.type == "friend" then
        if it.approx then s = "env. " .. s end
        if it.sos then s = "SOS \194\183 " .. s end
        s = s .. " \194\183 " .. (it.off and "t\195\169l\195\169phone \195\169teint, " or "") .. LastSignal.Pos.ago(it.h)
    end
    return s
end

function R.savePoint(win, x, y, default)
    win:askText("Nom de ce point :", default or "Base", function(name)
        if not name or name == "" then return end
        table.insert(R.points(win.player), { name = name, x = math.floor(x), y = math.floor(y) })
        win:toast("Point enregistr\195\169")
    end)
end

local function removePoint(player, it)
    local pts = R.points(player)
    for i = #pts, 1, -1 do
        if pts[i].x == it.x and pts[i].y == it.y and pts[i].name == it.name then
            table.remove(pts, i)
            return
        end
    end
end

-- =====================================================================
-- Vitesse, temps restant, consigne
-- =====================================================================
local function dayMinutes()
    local so = getSandboxOptions and getSandboxOptions()
    local v = so and LastSignal.call(so, "getDayLengthMinutes")
    if type(v) ~= "number" or v <= 0 then v = 60 end
    return v
end

-- Vitesse "normale" (en cases par heure de jeu) tant que la vraie n'est pas mesurée.
local function defaultSpeed(player)
    local perSecond = player:getVehicle() and 14 or 2.2
    return perSecond * dayMinutes() * 60 / 24
end

-- Mesure la vitesse et la direction du joueur (une mesure par seconde).
local function track(rt, player)
    local now = getTimestampMs()
    local x, y, h = player:getX(), player:getY(), LastSignal.hours()
    local s = rt.last
    if not s or now - s.t > 10000 then
        rt.last = { t = now, x = x, y = y, h = h }
        return
    end
    if now - s.t < 1000 then return end
    local d = LastSignal.distance(s.x, s.y, x, y)
    local dh = h - s.h
    if dh > 0 then
        local v = d / dh
        rt.speed = rt.speed and (rt.speed * 0.6 + v * 0.4) or v
    end
    if d >= 1.5 then
        rt.heading = LastSignal.atan2(y - s.y, x - s.x)
        rt.headingT = now
    end
    rt.last = { t = now, x = x, y = y, h = h }
end

local function etaText(hours)
    local m = math.floor(hours * 60 + 0.5)
    if m < 1 then return "< 1 min" end
    if m < 60 then return m .. " min" end
    return math.floor(m / 60) .. " h " .. LastSignal.twoDigits(m % 60)
end

local function arrivalClock(hours)
    local gt = getGameTime()
    local total = gt:getHour() * 60 + gt:getMinutes() + math.floor(hours * 60 + 0.5)
    total = LastSignal.mod(total, 1440)
    return LastSignal.twoDigits(math.floor(total / 60)) .. ":" .. LastSignal.twoDigits(total % 60)
end

-- Consigne : relative à la direction de marche si on bouge ("Tournez à droite"),
-- sinon un cap ("Cap au Nord-Est"). Renvoie le texte et le dessin de la flèche.
local function instruction(rt, px, py, tx, ty)
    local bearing = LastSignal.atan2(ty - py, tx - px)
    if rt.heading and rt.headingT and getTimestampMs() - rt.headingT < 4000 then
        local d = math.deg(bearing - rt.heading)
        d = LastSignal.mod(d + 180, 360) - 180
        local a = math.abs(d)
        local right = d > 0
        local side = right and "droite" or "gauche"
        if a <= 25 then return "Tout droit", "nav_N" end
        if a <= 70 then return "Serrez \195\160 " .. side, right and "nav_NE" or "nav_NO" end
        if a <= 140 then return "Tournez \195\160 " .. side, right and "nav_E" or "nav_O" end
        return "Faites demi-tour", "nav_S"
    end
    local dir = LastSignal.direction(px, py, tx, ty)
    return "Cap au " .. (WORDS[dir] or dir), "nav_" .. dir
end

-- =====================================================================
-- La vraie carte du jeu, posée dans l'écran du téléphone
-- =====================================================================
LS_PhoneMap = ISUIElement:derive("LS_PhoneMap")

function LS_PhoneMap:new(x, y, w, h, win)
    local o = ISUIElement.new(self, x, y, w, h)
    o.win = win
    return o
end

-- Même recette que la mini-carte du jeu (ISMiniMap.lua).
function LS_PhoneMap:instantiate()
    self.javaObject = UIWorldMap.new(self)
    self.mapAPI = self.javaObject:getAPIv3()
    if MapItem and MapItem.getSingleton then self.mapAPI:setMapItem(MapItem.getSingleton()) end
    self.javaObject:setX(self.x)
    self.javaObject:setY(self.y)
    self.javaObject:setWidth(self.width)
    self.javaObject:setHeight(self.height)
    self.javaObject:setAnchorLeft(true)
    self.javaObject:setAnchorRight(false)
    self.javaObject:setAnchorTop(true)
    self.javaObject:setAnchorBottom(false)
    self:createChildren()
end

function LS_PhoneMap:loadData()
    local api = self.mapAPI
    local dirs = getLotDirectories()
    for i = 1, dirs:size() do
        local dir = "media/maps/" .. dirs:get(i - 1)
        local file = dir .. "/worldmap.xml"
        if fileExists(file) then api:addData(file) end
        api:endDirectoryData()
        api:addImages(dir)
    end
    api:setBoundsFromWorld()
    if MapUtils and MapUtils.initDefaultStreetData then pcall(MapUtils.initDefaultStreetData, self) end
    -- Options de la carte (une option inconnue de cette version du jeu ne bloque pas les autres).
    local function opt(name, value) pcall(function() api:setBoolean(name, value) end) end
    opt("Isometric", false)
    opt("HideUnvisited", false)   -- toute la carte, même les zones jamais visitées
    opt("Players", false)         -- on dessine notre propre point bleu
    opt("RemotePlayers", false)
    opt("Symbols", false)
    opt("MiniMapSymbols", false)
    opt("ShowStreetNames", true)
    opt("PlaceNames", true)
    if MapUtils and MapUtils.initDefaultStyleV1 then MapUtils.initDefaultStyleV1(self) end
    opt("HideUnvisited", false)   -- (le style peut remettre des valeurs par défaut)
    api:setZoom(17)
end

function LS_PhoneMap:prerender()
end

-- Appelé après le dessin de la carte : on dessine par-dessus (épingles, boutons, feuille du bas).
function LS_PhoneMap:render()
    local win = self.win
    if win and win.mapOverlay then win.mapOverlay(win) end
end

function LS_PhoneMap:onMouseDown(x, y)
    local win = self.win
    -- Les boutons dessinés par-dessus la carte passent en premier.
    if win:hitZone(x + self:getX(), y + self:getY()) then return true end
    local api = self.mapAPI
    self.dragging = true
    self.dragMoved = false
    self.dragStartX, self.dragStartY = x, y
    self.dragStartCX = api:getCenterWorldX()
    self.dragStartCY = api:getCenterWorldY()
    self.dragStartZoomF = api:getZoomF()
    self.dragStartWorldX = api:uiToWorldX(x, y)
    self.dragStartWorldY = api:uiToWorldY(x, y)
    return true
end

function LS_PhoneMap:onMouseMove(dx, dy)
    if not self.dragging then return false end
    local mx, my = self:getMouseX(), self:getMouseY()
    if not self.dragMoved and math.abs(mx - self.dragStartX) <= 4 and math.abs(my - self.dragStartY) <= 4 then return true end
    self.dragMoved = true
    local api = self.mapAPI
    local wx = api:uiToWorldX(mx, my, self.dragStartZoomF, self.dragStartCX, self.dragStartCY)
    local wy = api:uiToWorldY(mx, my, self.dragStartZoomF, self.dragStartCX, self.dragStartCY)
    api:centerOn(self.dragStartCX + self.dragStartWorldX - wx, self.dragStartCY + self.dragStartWorldY - wy)
    R.state(self.win).follow = false
    return true
end

-- Hors de la carte : on ne répond que pendant un glissement commencé sur la carte.
-- Ne rien renvoyer sinon : comme la mini-carte du jeu (ISMiniMapInner), pour ne pas
-- "garder" un mouvement ou un relâchement de souris destiné au jeu (tir, visée).
function LS_PhoneMap:onMouseMoveOutside(dx, dy)
    if self.dragging then self:onMouseMove(dx, dy) end
end

function LS_PhoneMap:onMouseUp(x, y)
    if not self.dragging then return true end
    self.dragging = false
    if not self.dragMoved then R.tap(self.win, x + self:getX(), y + self:getY()) end
    return true
end

function LS_PhoneMap:onMouseUpOutside(x, y)
    self.dragging = false
end

function LS_PhoneMap:onMouseWheel(del)
    R.zoom(self.win, del)
    return true
end

function LS_PhoneMap:onRightMouseDown(x, y)
    return true
end

-- Liste des fonctions de la carte : sert à préparer un vrai calcul d'itinéraire par les rues.
-- Écrit une fois par partie dans Zomboid\Lua\LastSignal_rues.txt.
local function methodNames(obj)
    local names = {}
    local mt = obj and getmetatable(obj)
    local idx = mt and mt.__index
    if type(idx) == "table" then
        for k in pairs(idx) do table.insert(names, tostring(k)) end
    end
    table.sort(names)
    return table.concat(names, ", ")
end

function R.probe(mv)
    if R.probed or not getFileWriter then return end
    R.probed = true
    local api = mv.mapAPI
    local streets = LastSignal.call(api, "getStreetsAPI")
    local w = getFileWriter("LastSignal_rues.txt", true, false)
    if not w then return end
    w:write("mapAPI : " .. methodNames(api) .. "\n\n")
    w:write("streetsAPI : " .. methodNames(streets) .. "\n")
    w:close()
end

-- Crée (une fois) la carte dans la fenêtre du téléphone, ou la remet à sa place.
function R.mapView(win, M)
    local mv = win.mapView
    if mv then
        if mv:getX() ~= M.x or mv:getY() ~= M.y or mv:getWidth() ~= M.w or mv:getHeight() ~= M.h then
            mv:setX(M.x)
            mv:setY(M.y)
            mv:setWidth(M.w)
            mv:setHeight(M.h)
        end
        return mv
    end
    if win.mapFailed or R.disabled or not UIWorldMap then return nil end
    local view
    local okNew, errNew = pcall(function()
        view = LS_PhoneMap:new(M.x, M.y, M.w, M.h, win)
        view:initialise()
        win:addChild(view)      -- crée la carte du jeu (instantiate)
    end)
    if not okNew or not view or not view.mapAPI then
        if view then pcall(function() win:removeChild(view) end) end
        win.mapFailed = true
        print("[LastSignal] Carte du t\195\169l\195\169phone indisponible : " .. tostring(errNew))
        return nil
    end
    local okData, err = pcall(function() view:loadData() end)
    if not okData then
        pcall(function() win:removeChild(view) end)
        win.mapFailed = true
        print("[LastSignal] Carte du t\195\169l\195\169phone indisponible : " .. tostring(err))
        return nil
    end
    view:setVisible(false)
    win.mapView = view
    R.probe(view)
    return view
end

-- Passage coordonnées du monde <-> écran du téléphone.
local function realProj(mv)
    local api = mv.mapAPI
    local ox, oy = mv:getX(), mv:getY()
    return {
        toUI = function(wx, wy) return ox + api:worldToUIX(wx, wy), oy + api:worldToUIY(wx, wy) end,
        toWorld = function(ux, uy) return api:uiToWorldX(ux - ox, uy - oy), api:uiToWorldY(ux - ox, uy - oy) end,
    }
end

local function flatProj(rt, M)
    local s = 0.6 * 2 ^ (rt.zoom - 17)
    local cx, cy = rt.cx, rt.cy
    local ox, oy = M.x + M.w / 2, M.y + (M.sheetY - M.y) / 2
    return {
        scale = s,
        toUI = function(wx, wy) return ox + (wx - cx) * s, oy + (wy - cy) * s end,
        toWorld = function(ux, uy) return cx + (ux - ox) / s, cy + (uy - oy) / s end,
    }
end

-- Zoom : del > 0 = dézoomer (comme la molette).
function R.zoom(win, del)
    local rt = R.state(win)
    rt.zoom = math.max(12, math.min(20, rt.zoom - del * 0.5))
    local mv = win.mapView
    if mv and mv:getIsVisible() then
        mv.mapAPI:zoomAt(mv:getWidth() / 2, mv:getHeight() / 2, del)
    end
    return true
end

-- Appui sur la carte (sans glisser) : choisir une épingle, ou en poser une.
function R.tap(win, ux, uy)
    local rt = R.state(win)
    if rt.view == "report" then rt.view = "map" return end
    local proj = win.rtProj
    if not proj then return end
    local best, bestD = nil, 20
    for _, it in ipairs(R.items(win.player)) do
        local x, y = proj.toUI(it.x, it.y)
        if it.type ~= "report" and it.type ~= "friend" and it.type ~= "gpin" then y = y - 14 end   -- on vise la tête de l'épingle
        local d = math.sqrt((x - ux) ^ 2 + (y - uy) ^ 2)
        if d < bestD then best, bestD = it, d end
    end
    if best then
        rt.sel = best
    else
        local wx, wy = proj.toWorld(ux, uy)
        rt.sel = { type = "drop", name = "Point sur la carte", x = math.floor(wx), y = math.floor(wy) }
    end
end

-- =====================================================================
-- Dessins
-- =====================================================================
-- Coupe le segment au rectangle visible (pour ne dessiner que la partie à l'écran).
local function clip(x1, y1, x2, y2, l, t, r, b)
    local t0, t1 = 0, 1
    local dx, dy = x2 - x1, y2 - y1
    local checks = { { -dx, x1 - l }, { dx, r - x1 }, { -dy, y1 - t }, { dy, b - y1 } }
    for _, pq in ipairs(checks) do
        local p, q = pq[1], pq[2]
        if p == 0 then
            if q < 0 then return nil end
        else
            local u = q / p
            if p < 0 then
                if u > t1 then return nil end
                if u > t0 then t0 = u end
            else
                if u < t0 then return nil end
                if u < t1 then t1 = u end
            end
        end
    end
    return x1 + dx * t0, y1 + dy * t0, x1 + dx * t1, y1 + dy * t1
end

-- Ligne du trajet : une suite de petits carrés bleus serrés.
local function routeLine(win, x1, y1, x2, y2, M)
    local a, b, cc, d = clip(x1, y1, x2, y2, M.x + 3, M.y + 3, M.x + M.w - 3, M.sheetY - 3)
    if not a then return end
    local len = math.sqrt((cc - a) ^ 2 + (d - b) ^ 2)
    local n = math.min(300, math.floor(len / 6))
    for i = 0, n do
        local t = n > 0 and i / n or 0
        local x, y = a + (cc - a) * t, b + (d - b) * t
        win:rect(x - 3, y - 3, 7, 7, c(0.13, 0.35, 0.78))
        win:rect(x - 2, y - 2, 5, 5, BLUE)
    end
end

local function pin(win, x, y, col, big)
    local w = big and 30 or 22
    local h = math.floor(w * 42 / 36)
    win:imgTint("map_pin", x - w / 2, y - h * 0.86, w, h, col)
    local d = w * 0.36
    win:imgTint("map_dot", x - d / 2, y - h * 0.86 + h * 0.38 - d / 2, d, d, U.WHITE)
end

local function reportIcon(win, kind, x, y, size)
    local d = REPORT_BY[kind] or R.REPORTS[2]
    win:imgTint("map_dot", x - size / 2 - 2, y - size / 2 - 2, size + 4, size + 4, U.WHITE)
    win:imgTint("map_dot", x - size / 2, y - size / 2, size, size, d.col)
    local iw = size * 0.62
    win:imgTint(d.icon, x - iw / 2, y - iw * 0.46, iw, iw * 22 / 24, U.WHITE)
end

-- Un ami : rond de couleur avec son initiale (vert, gris s'il est éteint ou sans nouvelles, rouge = SOS).
local FRIEND_COL = c(0.20, 0.68, 0.32)
local SOS_COL = c(0.90, 0.20, 0.18)
local GREY_COL = c(0.55, 0.56, 0.58)
local function friendMarker(win, it, x, y, selected)
    local col = it.sos and SOS_COL or (it.stale and GREY_COL or FRIEND_COL)
    if it.approx then
        -- Nokia : position à 150 m près, un grand halo pâle.
        win:imgTint("map_halo", x - 40, y - 40, 80, 80, col, 0.30)
    end
    local s = selected and 30 or 24
    win:imgTint("map_dot", x - s / 2 - 2, y - s / 2 - 2, s + 4, s + 4, U.WHITE)
    win:imgTint("map_dot", x - s / 2, y - s / 2, s, s, col)
    win:text(string.upper(string.sub(tostring(it.name or "?"), 1, 1)), x, y - win:fontHeight(UIFont.Small) / 2, U.WHITE, UIFont.Small, "center")
    local label = it.sos and ("SOS " .. tostring(it.name)) or tostring(it.name)
    local tw = win:textWidth(label) + 8
    win:imgTint("map_round", x - tw / 2, y + s / 2 + 3, tw, 18, it.sos and SOS_COL or U.WHITE, 0.92)
    win:text(label, x, y + s / 2 + 4, it.sos and U.WHITE or c(0.15, 0.15, 0.16), UIFont.Small, "center")
end

-- Épingle du groupe : comme un signalement, avec un liseré de la couleur du groupe.
local function groupPin(win, it, x, y, selected)
    local P = LastSignal.Pos
    local d = P and P.PIN_BY[it.kind] or { icon = "rep_refuge", col = c(0.22, 0.45, 0.9) }
    local size = selected and 30 or 24
    win:imgTint("map_dot", x - size / 2 - 3, y - size / 2 - 3, size + 6, size + 6, c(0.55, 0.3, 0.85))
    win:imgTint("map_dot", x - size / 2, y - size / 2, size, size, c(d.col.r, d.col.g, d.col.b))
    local iw = size * 0.62
    win:imgTint(d.icon, x - iw / 2, y - iw * 0.46, iw, iw * 22 / 24, U.WHITE)
end

-- Le trajet récent d'un ami : une suite de petits points.
local function trailLine(win, pts, proj, M)
    if not pts or #pts < 2 then return end
    local col = c(0.20, 0.68, 0.32)
    for i = 2, #pts do
        local x1, y1 = proj.toUI(pts[i - 1].x, pts[i - 1].y)
        local x2, y2 = proj.toUI(pts[i].x, pts[i].y)
        local a, b, cc, d = clip(x1, y1, x2, y2, M.x + 3, M.y + 3, M.x + M.w - 3, M.sheetY - 3)
        if a then
            local len = math.sqrt((cc - a) ^ 2 + (d - b) ^ 2)
            local n = math.min(120, math.floor(len / 9))
            for k = 0, n do
                local t = n > 0 and k / n or 0
                win:rect(a + (cc - a) * t - 2, b + (d - b) * t - 2, 4, 4, col, 0.85)
            end
        end
    end
end

local function drawItem(win, it, x, y, selected)
    if it.type == "report" then
        reportIcon(win, it.kind, x, y, selected and 30 or 24)
    elseif it.type == "friend" then
        friendMarker(win, it, x, y, selected)
    elseif it.type == "gpin" then
        groupPin(win, it, x, y, selected)
    else
        pin(win, x, y, it.type == "tracker" and TRACK_COL or POINT_COL, selected)
    end
end

-- Bouton rond flottant (blanc, ou de couleur) avec une icône ou un signe.
local function roundButton(win, x, y, size, col, icon, iconCol, fn, label)
    win:imgTint("map_btn", x, y, size, size, col)
    if icon then
        local s = math.floor(size * 0.5)
        win:imgTint(icon, x + (size - s) / 2, y + (size - s) / 2 - 1, s, s, iconCol)
    elseif label then
        win:text(label, x + size / 2, y + size / 2 - win:fontHeight(UIFont.Large) / 2 - 1, iconCol, UIFont.Large, "center")
    end
    win:zone(x, y, size, size, fn)
end

-- Bouton en forme de pilule dans la feuille du bas.
local function pill(win, x, y, w, label, col, textCol, fn, arg)
    win:imgTint("map_round", x, y, w, 32, col)
    win:text(label, x + w / 2, y + 16 - win:fontHeight(UIFont.Small) / 2, textCol, UIFont.Small, "center")
    win:zone(x, y, w, 32, fn, arg)
end

-- Feuille arrondie du bas (top = haut de la feuille).
local function sheet(win, st, top, col)
    local tex = st.name == "iphone" and "map_sheet_ios" or "map_sheet_px"
    local bottom = st.sy + st.sh
    if bottom - top <= SHEET + 2 then
        win:imgTint(tex, st.sx, top - 6, st.sw, bottom - top + 6, col)
        return
    end
    -- Plus haute que d'habitude : bas arrondi + haut arrondi + un rectangle entre les deux.
    win:imgTint(tex, st.sx, bottom - SHEET - 6, st.sw, SHEET + 6, col)
    win:imgTint(tex, st.sx, top - 6, st.sw, SHEET + 6, col)
    win:rect(st.sx, top + 30, st.sw, bottom - top - 80, col)
end

-- Vue simplifiée (si la carte du jeu n'est pas disponible).
function R.drawFlatMap(win, M, proj, dark)
    local h = M.sheetY + 18 - M.y
    win:rect(M.x, M.y, M.w, h, dark and c(0.16, 0.17, 0.19) or c(0.86, 0.84, 0.75))
    local lineCol = dark and c(0.24, 0.25, 0.28) or c(0.78, 0.76, 0.66)
    local wx1, wy1 = proj.toWorld(M.x, M.y)
    local wx2, wy2 = proj.toWorld(M.x + M.w, M.y + h)
    local step = proj.scale >= 0.5 and 100 or 300
    local gx = math.floor(wx1 / step) * step
    while gx <= wx2 do
        local x = proj.toUI(gx, wy1)
        if x >= M.x and x < M.x + M.w then win:rect(x, M.y, 1, h, lineCol) end
        gx = gx + step
    end
    local gy = math.floor(wy1 / step) * step
    while gy <= wy2 do
        local _, y = proj.toUI(wx1, gy)
        if y >= M.y and y < M.y + h then win:rect(M.x, y, M.w, 1, lineCol) end
        gy = gy + step
    end
end

-- Bandeau de guidage (en haut, vert).
-- Consigne d'un virage du trajet (angle en degrés, + = droite).
local function turnText(d)
    local a = math.abs(d)
    local right = d > 0
    local side = right and "droite" or "gauche"
    if a < 60 then return "Serrez \195\160 " .. side, right and "nav_NE" or "nav_NO" end
    if a <= 140 then return "Tournez \195\160 " .. side, right and "nav_E" or "nav_O" end
    return "Faites demi-tour", "nav_S"
end

-- Ce que dit le bandeau : par la route si le trajet est calculé, sinon la direction à vol d'oiseau.
local function guidance(win, rt, nav)
    local p = win.player
    local px, py = p:getX(), p:getY()
    local cur = rt.cur
    local q = cur and cur.q
    if q and q.state == "found" then
        local turn = G.nextTurn(cur, px, py)
        local left = G.remaining(cur, px, py) or 0
        if turn then
            local text, arrow = turnText(turn.turn)
            local sub = turn.dist <= 15 and "maintenant" or ("dans " .. LastSignal.distanceText(turn.dist))
            if turn.street and turn.street ~= "" then sub = sub .. " \194\183 " .. turn.street end
            return text, arrow, sub
        end
        local street = G.streetHere(cur)
        return "Continuez tout droit", "nav_N", "arriv\195\169e dans " .. LastSignal.distanceText(left) .. (street and (" \194\183 " .. street) or "")
    end
    local text, arrow = instruction(rt, px, py, nav.x, nav.y)
    local dist = LastSignal.distance(px, py, nav.x, nav.y)
    local status = G.status()
    local sub
    if (q and q.state == "search") or status == "collect" or status == "nodes" or status == "link" then
        sub = "Calcul de l'itin\195\169raire... " .. math.floor(G.progress() * 100) .. " %"
    else
        sub = LastSignal.distanceText(dist) .. " \194\183 vers " .. tostring(nav.name)
    end
    return text, arrow, sub
end

local function banner(win, M, rt, nav)
    local text, arrow, sub = guidance(win, rt, nav)
    local x, y, w, h = M.x + 10, M.y + 8, M.w - 20, 74
    win:imgTint("map_round", x + 1, y + 3, w, h, BLACK, 0.22)
    win:imgTint("map_round", x, y, w, h, NAV_GREEN)
    win:imgTint(arrow, x + 12, y + 15, 44, 44, U.WHITE)
    win:text(win:ellipsis(text, UIFont.Medium, w - 80), x + 66, y + 14, U.WHITE, UIFont.Medium)
    win:text(win:ellipsis(sub, UIFont.Small, w - 80), x + 66, y + 44, c(0.82, 0.95, 0.86), UIFont.Small)
end

-- Barre de recherche (en haut).
local function searchBar(win, st, pal, M, dark)
    local x, y, w, h = M.x + 12, M.y + 10, M.w - 24, 44
    win:imgTint("map_round", x + 1, y + 2, w, h, BLACK, 0.18)
    win:imgTint("map_round", x, y, w, h, dark and c(0.17, 0.17, 0.19) or U.WHITE)
    win:imgTint("map_search", x + 14, y + 11, 22, 22, pal.sub)
    win:text("O\195\185 aller ?", x + 46, y + h / 2 - win:fontHeight(UIFont.Medium) / 2, pal.sub, UIFont.Medium)
    win:zone(x, y, w, h, function(w2)
        R.state(w2).view = "search"
        w2.scroll = 0
    end)
end

-- "Choisir sur la carte" (depuis une conversation) : bandeau du haut et feuille du bas.
local function pickBar(win, st, pal, M, rt, dark)
    local x, y, w, h = M.x + 12, M.y + 10, M.w - 24, 44
    win:imgTint("map_round", x + 1, y + 2, w, h, BLACK, 0.18)
    win:imgTint("map_round", x, y, w, h, dark and c(0.17, 0.17, 0.19) or U.WHITE)
    win:text(win:ellipsis("Endroit \195\160 envoyer \195\160 " .. tostring(rt.pick.label), UIFont.Small, w - 90),
        x + 14, y + h / 2 - win:fontHeight(UIFont.Small) / 2, pal.text, UIFont.Small)
    win:text("Annuler", x + w - 12, y + h / 2 - win:fontHeight(UIFont.Small) / 2, st.accent, UIFont.Small, "right")
    win:zone(x + w - 80, y, 80, h, function(w2)
        local r = R.state(w2)
        r.pick, r.sel = nil, nil
        w2:back()
    end)
end

local function pickSheet(win, st, pal, M, rt)
    local p = win.player
    local top = M.sheetY
    local X = st.sx + 22
    local W2 = st.sw - 44
    local light = c(pal.line.r, pal.line.g, pal.line.b)
    win:rect(st.sx + st.sw / 2 - 18, top + 7, 36, 4, pal.line)
    local sel = rt.sel
    local title = sel and (sel.type == "drop" and LastSignal.Pos.placeText(sel.x, sel.y) or sel.name) or "Ma position"
    win:text(win:ellipsis(tostring(title), UIFont.Medium, W2), X, top + 18, pal.text, UIFont.Medium)
    win:text(win:ellipsis(sel and R.describe(p, sel) or "Ou touche un endroit de la carte", UIFont.Small, W2), X, top + 44, pal.sub, UIFont.Small)
    pill(win, X, top + 68, 118, "Envoyer", st.accent, U.WHITE, function(w2)
        local r = R.state(w2)
        local pick, s = r.pick, r.sel
        if not pick then return end
        local ok, why
        if s then
            local name = s.type == "drop" and LastSignal.Pos.placeText(s.x, s.y) or s.name
            ok, why = LastSignal.Pos.sendPos(w2.player, pick.to, { x = s.x, y = s.y, name = name })
        else
            ok, why = LastSignal.Pos.sendMyPos(w2.player, pick.to)
        end
        if not ok then w2:toast(why or "Impossible") return end
        r.pick, r.sel = nil, nil
        r.follow = true
        -- Retour à la conversation (Route -> Position -> conversation).
        w2:back()
        if w2.app == "sharepos" then w2:back() end
        w2:toast("Position envoy\195\169e")
    end)
    pill(win, X + 126, top + 68, 118, "Annuler", light, st.accent, function(w2)
        local r = R.state(w2)
        r.pick, r.sel = nil, nil
        w2:back()
    end)
end

-- Contenu de la feuille du bas.
local function sheetContent(win, st, pal, M, rt, nav, net)
    local p = win.player
    local top = M.sheetY
    local X = st.sx + 22
    local W2 = st.sw - 44
    win:rect(st.sx + st.sw / 2 - 18, top + 7, 36, 4, pal.line)
    local btnY = top + 68
    local light = c(pal.line.r, pal.line.g, pal.line.b)

    if nav then
        local road = G.remaining(rt.cur, p:getX(), p:getY())
        local dist = road or LastSignal.distance(p:getX(), p:getY(), nav.x, nav.y)
        local speed = rt.speed
        if not speed or speed < 30 then speed = defaultSpeed(p) end
        local hours = dist / speed
        win:text(etaText(hours), X, top + 18, c(0.1, 0.6, 0.3), UIFont.Large)
        win:text("Arriv\195\169e " .. arrivalClock(hours), X + W2, top + 22, pal.sub, UIFont.Small, "right")
        local how = p:getVehicle() and "en voiture" or "\195\160 pied"
        win:text(win:ellipsis(LastSignal.distanceText(dist) .. (road and " par la route" or " \195\160 vol d'oiseau") .. " \194\183 " .. how, UIFont.Small, W2), X, top + 46, pal.sub, UIFont.Small)
        pill(win, X, btnY, 120, "Arr\195\170ter", c(0.85, 0.2, 0.18), U.WHITE, function(w2)
            R.setNav(w2.player, nil)
            G.clear()
            w2:toast("Guidage arr\195\170t\195\169")
        end)
        pill(win, X + 130, btnY, 120, "Recentrer", light, st.accent, function(w2) R.state(w2).follow = true end)
        return
    end

    local sel = rt.sel
    if sel then
        win:text(win:ellipsis(sel.name or "?", UIFont.Medium, W2 - 30), X, top + 18, pal.text, UIFont.Medium)
        win:text("\195\151", X + W2, top + 14, pal.sub, UIFont.Large, "right")
        win:zone(X + W2 - 34, top + 10, 40, 34, function(w2) R.state(w2).sel = nil end)
        win:text(win:ellipsis(R.describe(p, sel), UIFont.Small, W2), X, top + 44, pal.sub, UIFont.Small)
        pill(win, X, btnY, 118, "Itin\195\169raire", st.accent, U.WHITE, function(w2)
            local r = R.state(w2)
            if r.sel then R.setNav(w2.player, r.sel) end
            r.sel = nil
            r.follow = true
        end)
        local bx = X + 126
        if sel.type == "drop" then
            pill(win, bx, btnY, 118, "Enregistrer", light, st.accent, function(w2)
                local s = R.state(w2).sel
                if s then R.savePoint(w2, s.x, s.y, "Point") end
                R.state(w2).sel = nil
            end)
        elseif sel.type == "point" then
            pill(win, bx, btnY, 118, "Effacer", light, U.RED, function(w2)
                local s = R.state(w2).sel
                if s then removePoint(w2.player, s) end
                R.state(w2).sel = nil
            end)
        elseif sel.type == "report" then
            local vote = function(w2, still)
                local s = R.state(w2).sel
                if s and LastSignal.isNetworkUp(w2.player) then
                    LastSignal.send(w2.player, "reportVote", { x = s.x, y = s.y, h = s.h, still = still })
                    w2:toast("Merci !")
                end
                R.state(w2).sel = nil
            end
            pill(win, bx, btnY, 56, "L\195\160", light, c(0.1, 0.6, 0.3), vote, true)
            pill(win, bx + 62, btnY, 56, "Parti", light, U.RED, vote, false)
        elseif sel.type == "friend" then
            local P = LastSignal.Pos
            local following = P.followed(p) == sel.who
            pill(win, bx, btnY, 118, following and "Ne plus suivre" or "Suivre", light, st.accent, function(w2, who)
                local P2 = LastSignal.Pos
                if P2.followed(w2.player) == who then
                    P2.setFollow(w2.player, nil)
                    w2:toast("Suivi arr\195\170t\195\169")
                else
                    P2.setFollow(w2.player, who)
                    w2:toast("Fl\195\168che sur la montre connect\195\169e")
                end
            end, sel.who)
        elseif sel.type == "gpin" then
            pill(win, bx, btnY, 118, "Retirer", light, U.RED, function(w2, id)
                LastSignal.send(w2.player, "posPinRemove", { id = id })
                R.state(w2).sel = nil
            end, sel.id)
        end
        return
    end

    -- Rien de choisi : ma position.
    win:text("Ma position", X, top + 18, pal.text, UIFont.Medium)
    win:text(net and "En ligne" or "Hors ligne", X + W2, top + 22, net and c(0.1, 0.6, 0.3) or c(0.9, 0.5, 0.1), UIFont.Small, "right")
    local sq = p:getCurrentSquare()
    local room = sq and sq:getRoom()
    local place = room and LastSignal.call(room, "getName")
    if not place or place == "" then place = "Ext\195\169rieur" end
    win:text(win:ellipsis(math.floor(p:getX()) .. ", " .. math.floor(p:getY()) .. " \194\183 " .. place, UIFont.Small, W2), X, top + 44, pal.sub, UIFont.Small)
    pill(win, X, btnY, 150, "Enregistrer ici", st.accent, U.WHITE, function(w2)
        R.savePoint(w2, w2.player:getX(), w2.player:getY())
    end)
end

-- Feuille "Signaler ici" (bouton orange).
local function reportSheet(win, st, pal, M, sheetCol)
    local top = M.sheetY - 120
    sheet(win, st, top, sheetCol)
    local X = st.sx + 22
    local W2 = st.sw - 44
    win:rect(st.sx + st.sw / 2 - 18, top + 7, 36, 4, pal.line)
    local rt = R.state(win)
    local group = LastSignal.myGroup and LastSignal.myGroup(win.player)
    if not group then rt.reportGroup = nil end
    win:text(rt.reportGroup and "\195\137pingle du groupe" or "Signaler ici", X, top + 18, pal.text, UIFont.Medium)
    win:text("Annuler", X + W2, top + 20, st.accent, UIFont.Small, "right")
    win:zone(X + W2 - 70, top + 12, 76, 30, function(w2) R.state(w2).view = "map" end)
    if group and LastSignal.Pos then
        -- Public (tout le monde) ou Groupe (seulement mon groupe, l'épingle disparaît après 3 jours).
        local sx = X + 150
        local sw2 = 62
        win:imgTint("map_round", sx, top + 14, sw2 * 2 + 4, 26, pal.line)
        win:imgTint("map_round", sx + 2 + (rt.reportGroup and sw2 or 0), top + 16, sw2, 22, st.accent)
        win:text("Public", sx + 2 + sw2 / 2, top + 18, rt.reportGroup and pal.text or U.WHITE, UIFont.Small, "center")
        win:text("Groupe", sx + 2 + sw2 * 1.5, top + 18, rt.reportGroup and U.WHITE or pal.text, UIFont.Small, "center")
        win:zone(sx, top + 12, sw2 * 2 + 4, 30, function(w2) local r = R.state(w2) ; r.reportGroup = not r.reportGroup end)
    end
    local tw = (W2 - 10) / 2
    if rt.reportGroup and group then
        for i, d in ipairs(LastSignal.Pos.PIN_KINDS) do
            local col = (i - 1) % 2
            local row = math.floor((i - 1) / 2)
            local x = X + col * (tw + 10)
            local y = top + 52 + row * 66
            win:imgTint("map_round", x, y, tw, 58, pal.line)
            groupPin(win, d, x + 28, y + 29, true)
            win:text(d.short or d.kind, x + 52, y + 29 - win:fontHeight(UIFont.Small) / 2, pal.text, UIFont.Small)
            win:zone(x, y, tw, 58, function(w2, k)
                local r = R.state(w2)
                r.view = "map"
                if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de r\195\169seau") return end
                -- Sur l'endroit choisi de la carte, sinon là où je suis.
                local pl = w2.player
                local px, py = pl:getX(), pl:getY()
                if r.sel and r.sel.type == "drop" then px, py = r.sel.x, r.sel.y end
                w2:askText("\195\137pingle " .. k .. " (note facultative) :", "", function(note)
                    LastSignal.send(pl, "posPin", { kind = k, note = (note ~= "" and note) or nil, x = math.floor(px), y = math.floor(py) })
                    R.state(w2).sel = nil
                    w2:toast("\195\137pingle partag\195\169e avec le groupe")
                end)
            end, d.kind)
        end
        return
    end
    for i, d in ipairs(R.REPORTS) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local x = X + col * (tw + 10)
        local y = top + 52 + row * 66
        win:imgTint("map_round", x, y, tw, 58, pal.line)
        reportIcon(win, d.kind, x + 28, y + 29, 34)
        win:text(d.short or d.kind, x + 52, y + 29 - win:fontHeight(UIFont.Small) / 2, pal.text, UIFont.Small)
        win:zone(x, y, tw, 58, function(w2, k)
            R.state(w2).view = "map"
            if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de r\195\169seau") return end
            w2:askText("Signaler : " .. k .. " (note facultative) :", "", function(note)
                local pl = w2.player
                LastSignal.send(pl, "reportAdd", { kind = k, note = (note ~= "" and note) or nil,
                    x = math.floor(pl:getX()), y = math.floor(pl:getY()) })
                w2:toast("Signalement envoy\195\169")
            end)
        end, d.kind)
    end
end

-- Tout ce qui se dessine par-dessus la carte.
function R.overlay(win)
    local ctx = win.rtCtx
    local proj = win.rtProj
    if not ctx or not proj then return end
    local st, pal, M, dark = ctx.st, ctx.pal, ctx.M, ctx.dark
    local rt = R.state(win)
    local p = win.player
    local net = LastSignal.isNetworkUp(p)
    local nav = R.nav(p)

    -- Mode sombre : on assombrit la vraie carte.
    if dark and win.mapView and win.mapWanted then
        win:rect(M.x, M.y, M.w, M.h, BLACK, 0.38)
    end

    local function inside(x, y)
        return x >= M.x + 4 and x <= M.x + M.w - 4 and y >= M.y + 4 and y <= M.sheetY
    end
    local px, py = proj.toUI(p:getX(), p:getY())
    if nav then
        local q = rt.cur and rt.cur.q
        if q and q.state == "found" then
            -- Le trajet par les rues, depuis l'endroit où en est le joueur.
            local pts = q.path
            local ax, ay = px, py
            for i = math.min(#pts, rt.cur.idx + 1), #pts do
                local bx, by = proj.toUI(pts[i].x, pts[i].y)
                routeLine(win, ax, ay, bx, by, M)
                ax, ay = bx, by
            end
        else
            local nx, ny = proj.toUI(nav.x, nav.y)
            routeLine(win, px, py, nx, ny, M)
        end
    end
    local items = R.items(p)
    -- L'ami choisi : on suit sa dernière position, et on montre son trajet.
    for _, it in ipairs(items) do
        if it.type == "friend" and rt.sel and rt.sel.type == "friend" and rt.sel.who == it.who then
            rt.sel = it
            local pr = LastSignal.Pos.person(p, it.who)
            if pr then trailLine(win, pr.trail, proj, M) end
        end
    end
    for _, it in ipairs(items) do
        local x, y = proj.toUI(it.x, it.y)
        local selected = rt.sel ~= nil and rt.sel.type == it.type and
            ((it.who ~= nil and rt.sel.who == it.who) or (it.who == nil and rt.sel.x == it.x and rt.sel.y == it.y))
        if inside(x, y) then drawItem(win, it, x, y, selected) end
    end
    if rt.sel and rt.sel.type == "drop" then
        local x, y = proj.toUI(rt.sel.x, rt.sel.y)
        if inside(x, y) then pin(win, x, y, PIN_RED, true) end
    end
    if nav then
        local x, y = proj.toUI(nav.x, nav.y)
        if inside(x, y) then pin(win, x, y, PIN_RED, true) end
    end
    -- Moi : point bleu avec un halo.
    if inside(px, py) then
        win:imgTint("map_halo", px - 22, py - 22, 44, 44, BLUE, 0.55)
        win:imgTint("map_dot", px - 9, py - 9, 18, 18, U.WHITE)
        win:imgTint("map_dot", px - 6, py - 6, 12, 12, BLUE)
    end

    -- En haut : bandeau de guidage, ou barre de recherche (ou le choix d'un endroit à envoyer).
    if rt.pick then pickBar(win, st, pal, M, rt, dark)
    elseif nav then banner(win, M, rt, nav) else searchBar(win, st, pal, M, dark) end

    -- Boutons ronds à droite : zoom, recentrer, signaler.
    local base = dark and c(0.2, 0.2, 0.22) or U.WHITE
    local ink = dark and U.WHITE or c(0.25, 0.25, 0.27)
    local bx = M.x + M.w - 54
    local by = M.sheetY - 62
    if rt.view ~= "report" then
        roundButton(win, bx - 2, by, 50, ORANGE, "map_report", U.WHITE, function(w2)
            if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de r\195\169seau") return end
            R.state(w2).view = "report"
        end)
        roundButton(win, bx + 2, by - 50, 42, base, "map_locate", rt.follow and BLUE or ink, function(w2)
            R.state(w2).follow = true
        end)
        roundButton(win, bx + 2, by - 146, 42, base, nil, ink, function(w2) R.zoom(w2, -1) end, "+")
        roundButton(win, bx + 2, by - 100, 42, base, nil, ink, function(w2) R.zoom(w2, 1) end, "-")
    end

    -- En bas : la feuille (ma position, lieu choisi, ou guidage).
    local sheetCol = dark and c(0.11, 0.11, 0.12) or U.WHITE
    if rt.view == "report" then
        reportSheet(win, st, pal, M, sheetCol)
    else
        sheet(win, st, M.sheetY, sheetCol)
        if rt.pick then pickSheet(win, st, pal, M, rt) else sheetContent(win, st, pal, M, rt, nav, net) end
    end
    U.homeBar(win, st, pal.text)
    U.drawToast(win, st, M.sheetY - (rt.view == "report" and 160 or 40))
end

-- Écran "Où aller ?" : liste des lieux, triés du plus proche au plus loin.
local function drawSearch(win, st, pal, rt)
    local p = win.player
    local X, Y = st.sx, st.sy
    win:text(st.name == "iphone" and "< Carte" or "<-", X + 16, Y + 44, st.name == "iphone" and st.accent or pal.text, UIFont.Medium)
    win:zone(X + 8, Y + 38, 100, 30, function(w2) R.state(w2).view = "map" end)
    local fy = Y + 78
    U.card(win, st, pal, fy, 42)
    win:imgTint("map_search", X + 28, fy + 10, 22, 22, pal.sub)
    win:text(rt.filter or "O\195\185 aller ?", X + 58, fy + 21 - win:fontHeight(UIFont.Medium) / 2, rt.filter and pal.text or pal.sub, UIFont.Medium)
    win:zone(X + 14, fy, st.sw - 90, 42, function(w2)
        w2:askText("Rechercher :", R.state(w2).filter or "", function(t)
            R.state(w2).filter = (t and t ~= "") and t or nil
            w2.scroll = 0
        end)
    end)
    if rt.filter then
        win:text("\195\151", X + st.sw - 32, fy + 21 - win:fontHeight(UIFont.Large) / 2, pal.sub, UIFont.Large, "right")
        win:zone(X + st.sw - 70, fy, 56, 42, function(w2) R.state(w2).filter = nil end)
    end
    local y = fy + 54

    local rows = {}
    if not rt.filter then
        table.insert(rows, { title = "Enregistrer ma position", sub = "Ajoute un point \195\160 ta liste", fn = function(w2)
            R.savePoint(w2, w2.player:getX(), w2.player:getY())
        end })
    end
    local list = R.items(p)
    local px, py = p:getX(), p:getY()
    for _, it in ipairs(list) do it.d = LastSignal.distance(px, py, it.x, it.y) end
    table.sort(list, function(a, b) return a.d < b.d end)
    local filter = rt.filter and string.lower(rt.filter)
    local prefix = { point = "", tracker = "Traceur : ", report = "Signalement : ", friend = "Ami : ", gpin = "Groupe : " }
    for _, it in ipairs(list) do
        local title = (prefix[it.type] or "") .. tostring(it.name)
        if not filter or string.find(string.lower(title), filter, 1, true) then
            table.insert(rows, { title = title, sub = R.describe(p, it), fn = function(w2, item)
                local r = R.state(w2)
                r.view = "map"
                r.sel = item
                r.follow = false
                r.centerTo = { x = item.x, y = item.y }
            end, arg = it })
        end
    end
    U.list(win, st, pal, y, rows, rt.filter and "Aucun r\195\169sultat." or "Aucun lieu pour l'instant.")
end

APPS.route = { label = "Route", ownBackground = true, draw = function(win, st, pal, dark)
    local rt = R.state(win)
    local p = win.player
    win:img(dark and st.bgDark or st.bgLight, st.sx, st.sy, st.sw, st.sh)
    U.statusBar(win, st, pal.text)
    track(rt, p)

    -- Partage de position : redemander la vue (amis, épingles) de temps en temps.
    local P = LastSignal.Pos
    if P and P.refresh and LastSignal.isNetworkUp(p) then P.refresh(p) end
    -- Arrivé à destination ?
    local nav = R.nav(p)
    -- Guidage vers un ami : la destination suit sa dernière position connue.
    if nav and nav.who and P and P.person then
        local pr = P.person(p, nav.who)
        if pr and pr.x and (math.abs(pr.x - nav.x) > 5 or math.abs(pr.y - nav.y) > 5) then
            nav.x, nav.y = math.floor(pr.x), math.floor(pr.y)
        end
    end
    if nav and LastSignal.distance(p:getX(), p:getY(), nav.x, nav.y) < 12 then
        R.setNav(p, nil)
        G.clear()
        nav = nil
        win:toast("Vous \195\170tes arriv\195\169")
        getSoundManager():playUISound("UIToggleTickBox")
    end
    -- Trajet par les rues (calculé petit à petit, voir LastSignal_RouteGraph.lua).
    if nav then
        rt.cur = G.route(p:getX(), p:getY(), nav.x, nav.y)
        G.follow(rt.cur, p:getX(), p:getY())
    else
        rt.cur = nil
        G.clear()
    end

    if rt.view == "search" then
        drawSearch(win, st, pal, rt)
        return
    end

    local M = { x = st.sx, y = st.sy + 42, w = st.sw }
    M.sheetY = st.sy + st.sh - SHEET
    M.h = M.sheetY + 18 - M.y      -- la carte passe un peu sous la feuille du bas (coins arrondis)
    win.rtCtx = { st = st, pal = pal, dark = dark, M = M }
    win.wheelHook = R.zoom

    local mv = R.mapView(win, M)
    if mv then
        local api = mv.mapAPI
        G.ensure(LastSignal.call(api, "getStreetsAPI"))
        if rt.centerTo then
            api:centerOn(rt.centerTo.x, rt.centerTo.y)
            rt.centerTo = nil
        elseif rt.follow then
            local v = p:getVehicle()
            api:centerOn(v and v:getX() or p:getX(), v and v:getY() or p:getY())
        end
        win.rtProj = realProj(mv)
        win.mapWanted = true
        win.mapOverlay = R.overlay
    else
        if rt.centerTo then
            rt.cx, rt.cy = rt.centerTo.x, rt.centerTo.y
            rt.centerTo = nil
        elseif rt.follow or not rt.cx then
            rt.cx, rt.cy = p:getX(), p:getY()
        end
        win.rtProj = flatProj(rt, M)
        R.drawFlatMap(win, M, win.rtProj, dark)
        -- Appui sur la vue simplifiée : comme sur la vraie carte (épingle).
        win:zone(M.x, M.y, M.w, M.sheetY - M.y, function(w2) R.tap(w2, w2.clickX or 0, w2.clickY or 0) end)
        R.overlay(win)
    end
end }
