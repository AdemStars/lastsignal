-- Last Signal : l'interface des smartphones (iPhone et Pixel Phone).
-- Les deux partagent les mêmes applications ; seul le "style" change :
-- formes des icônes, couleurs, disposition de l'accueil, boutons sur le côté.
-- Tout est dessiné par nous (images dans media/ui/LastSignal), sans logo ni icône officielle.
--
-- Les applications sont rangées dans LastSignal.SmartApps : chaque fichier LastSignal_Apps_*.lua
-- en ajoute. Ce fichier-ci contient le cadre (accueil, barre d'état, boutons) et les apps de base.
require "LastSignal_PhoneUI"

LastSignal.SmartApps = LastSignal.SmartApps or {}
local APPS = LastSignal.SmartApps

-- ---------- Couleurs ----------
local function c(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
local WHITE = c(1, 1, 1)
local RED = c(0.85, 0.2, 0.2)

-- ---------- Les deux styles ----------
local IOS = {
    name = "iphone", width = 340, height = 700, body = "iphone_body",
    sx = 17, sy = 17, sw = 306, sh = 666,                  -- l'écran dans la fenêtre
    -- Coins arrondis de l'écran : marge à gauche et à droite pour chaque ligne du haut (et du bas),
    -- relevée sur ios_light.png. Sert aux apps qui peignent leur propre fond (Météo).
    corner = { 37, 31, 28, 25, 24, 22, 20, 18, 17, 16, 14, 13, 12, 11, 10, 10, 9, 8, 7, 7, 6, 6, 5, 4, 4, 3, 3, 3, 2, 2, 2, 2, 1, 1, 1, 1, 1 },
    walls = { "ios_wall1", "ios_wall2", "ios_wall3" },
    wallDarkText = { false, false, false },
    bgLight = "ios_light", bgDark = "ios_dark", bgChatLight = "ios_white", bgChatDark = "ios_dark",
    icon = "ios_ic_", iconSize = 58,
    grid = { "messages", "contacts", "clock", "lamp", "audiobooks", "weather", "route", "instants",
             "signal", "antennas", "music", "settings", "games", "house", "keys", "notes", "health", "market", "tools" },
    -- Le dossier "Outils" (comme un dossier d'apps sur iPhone).
    tools = { "voice", "locate", "group", "cameras", "coverage" },
    gridTop = 64, rowStep = 90,
    dock = { "phone", "messages", "instants", "music" },
    accent = c(0.18, 0.49, 0.96),
    light = { text = c(0.07, 0.07, 0.07), sub = c(0.42, 0.42, 0.44), card = "ios_card", line = c(0.9, 0.9, 0.92) },
    dark  = { text = c(1, 1, 1), sub = c(0.6, 0.6, 0.63), card = "ios_card_dark", line = c(0.2, 0.2, 0.22) },
    toggleOn = "tog_ios_on", toggleOff = "tog_ios_off", toggleW = 44, toggleH = 26,
    avatar = "circle_ios",
    bubbleMe = "bub_ios_me", bubbleThem = "bub_ios_them", bubbleThemDark = "bub_ios_them_dark",
    input = "ios_input", send = "ios_send",
    -- Boutons sur le côté (coordonnées de la fenêtre) : silencieux, volume +, volume -, verrouillage.
    side = {
        { x = 0, y = 115, w = 8, h = 30, act = "silent" },
        { x = 0, y = 170, w = 8, h = 58, act = "volUp" },
        { x = 0, y = 240, w = 8, h = 58, act = "volDown" },
        { x = 332, y = 195, w = 8, h = 92, act = "lock" },
    },
}

local PIXEL = {
    name = "pixel", width = 340, height = 700, body = "pixel_body",
    sx = 15, sy = 15, sw = 310, sh = 670,
    corner = { 26, 23, 20, 18, 16, 14, 13, 12, 10, 9, 8, 8, 7, 6, 5, 5, 4, 4, 3, 3, 2, 2, 2, 1, 1, 1, 1 },
    walls = { "px_wall1", "px_wall2", "px_wall3" },
    wallDarkText = { true, false, false },
    bgLight = "px_light", bgDark = "px_dark", bgChatLight = "px_light", bgChatDark = "px_dark",
    icon = "px_ic_", iconSize = 54,
    -- Accueil : 8 apps + le tiroir "Toutes les apps" (comme sur Android).
    grid = { "messages", "contacts", "clock", "lamp", "audiobooks", "weather", "route", "instants", "apps" },
    drawer = { "messages", "contacts", "clock", "lamp", "audiobooks", "weather", "route", "instants",
               "signal", "antennas", "music", "settings", "games", "house", "keys", "notes", "health", "market",
               "phone", "voice", "locate", "group", "cameras", "coverage" },
    tools = { "voice", "locate", "group", "cameras", "coverage" },
    rowStep = 84,
    accent = c(0.25, 0.42, 0.29),
    light = { text = c(0.12, 0.16, 0.12), sub = c(0.29, 0.35, 0.29), card = "px_card", line = c(0.84, 0.89, 0.81) },
    dark  = { text = c(0.9, 0.93, 0.9), sub = c(0.6, 0.66, 0.6), card = "px_card_dark", line = c(0.18, 0.22, 0.19) },
    toggleOn = "tog_px_on", toggleOff = "tog_px_off", toggleW = 48, toggleH = 28,
    avatar = "circle_px",
    bubbleMe = "bub_px_me", bubbleThem = "bub_px_them", bubbleThemDark = "bub_px_them_dark",
    input = "px_input", send = "px_send",
    side = {
        { x = 332, y = 155, w = 8, h = 52, act = "lock" },
        { x = 332, y = 230, w = 8, h = 55, act = "volUp" },
        { x = 332, y = 285, w = 8, h = 55, act = "volDown" },
    },
}

-- =====================================================================
-- Outils de dessin partagés par toutes les apps (LastSignal.SmartUI)
-- =====================================================================
local U = {}
LastSignal.SmartUI = U
U.c = c
U.WHITE = WHITE
U.RED = RED

-- Fond en dégradé vertical (couleur "top" en haut, "bottom" en bas) qui suit les coins arrondis de l'écran.
-- Les lignes des coins sont dessinées une par une, le milieu en grandes bandes.
function U.gradientScreen(win, st, top, bottom)
    local corner = st.corner or {}
    local R = #corner
    local function col(y)
        local k = math.max(0, math.min(1, y / st.sh))
        return U.c(top.r + (bottom.r - top.r) * k, top.g + (bottom.g - top.g) * k, top.b + (bottom.b - top.b) * k)
    end
    -- Coins : une ligne par pixel, rétrécie de la marge du coin (on regroupe les lignes de même marge).
    local function cornerRows(fromTop)
        local i = 1
        while i <= R do
            local j = i
            while j < R and corner[j + 1] == corner[i] do j = j + 1 end
            local inset, rows = corner[i], j - i + 1
            local y = fromTop and (i - 1) or (st.sh - j)
            win:rect(st.sx + inset, st.sy + y, st.sw - 2 * inset, rows, col(y))
            i = j + 1
        end
    end
    cornerRows(true)
    cornerRows(false)
    -- Milieu : bandes pleine largeur.
    -- (positions entières : avec des demi-pixels, il resterait une fine ligne entre deux bandes)
    local bands = 24
    local h = (st.sh - 2 * R) / bands
    for i = 0, bands - 1 do
        local y0 = R + math.floor(i * h)
        local y1 = (i == bands - 1) and (st.sh - R) or (R + math.floor((i + 1) * h))
        win:rect(st.sx, st.sy + y0, st.sw, y1 - y0, col((y0 + y1) / 2))
    end
end

function U.bottom(st)
    return st.sy + st.sh - 40
end

function U.openApp(win, id)
    win:open(id)
end

-- En-tête : bouton retour + grand titre (+ bouton à droite facultatif).
function U.header(win, st, pal, title, rightLabel, rightFn)
    local X, Y = st.sx, st.sy
    local backLabel = st.name == "iphone" and "< Retour" or "<-"
    win:text(backLabel, X + 16, Y + 44, st.name == "iphone" and st.accent or pal.text, UIFont.Medium)
    win:zone(X + 8, Y + 38, 100, 30, function(w2) w2:back() end)
    win:text(title, X + 18, Y + 70, pal.text, UIFont.Large)
    if rightLabel then
        win:text(rightLabel, X + st.sw - 22, Y + 70, st.accent, UIFont.Large, "right")
        win:zone(X + st.sw - 60, Y + 64, 52, 34, rightFn)
    end
    return Y + 70 + win:fontHeight(UIFont.Large) + 12
end

function U.card(win, st, pal, y, h)
    win:img(pal.card, st.sx + 14, y, st.sw - 28, h)
end

function U.toggle(win, st, x, y, on)
    win:img(on and st.toggleOn or st.toggleOff, x, y, st.toggleW, st.toggleH)
end

-- Une ligne cliquable dans une carte : titre, sous-titre, valeur à droite.
function U.row(win, st, pal, y, title, sub, right, fn, arg)
    local h = sub and 54 or 40
    U.card(win, st, pal, y, h)
    local maxW = st.sw - 60 - (right and win:textWidth(right) + 10 or 0)
    win:text(win:ellipsis(title, UIFont.Small, maxW), st.sx + 28, y + 11, pal.text, UIFont.Small)
    if sub then win:text(win:ellipsis(sub, UIFont.Small, st.sw - 60), st.sx + 28, y + 30, pal.sub, UIFont.Small) end
    if right then win:text(right, st.sx + st.sw - 28, y + 11, pal.sub, UIFont.Small, "right") end
    if fn then win:zone(st.sx + 14, y, st.sw - 28, h, fn, arg) end
    return y + h + 6
end

-- Une ligne avec un interrupteur.
function U.toggleRow(win, st, pal, y, label, on, fn)
    U.card(win, st, pal, y, 40)
    win:text(win:ellipsis(label, UIFont.Small, st.sw - 70 - st.toggleW), st.sx + 28, y + 11, pal.text, UIFont.Small)
    U.toggle(win, st, st.sx + st.sw - 28 - st.toggleW, y + 7, on)
    win:zone(st.sx + 14, y, st.sw - 28, 40, fn)
    return y + 46
end

-- Un gros bouton.
function U.button(win, st, pal, y, label, fn, arg, color)
    U.card(win, st, pal, y, 40)
    win:text(label, st.sx + st.sw / 2, y + 11, color or st.accent, UIFont.Small, "center")
    win:zone(st.sx + 14, y, st.sw - 28, 40, fn, arg)
    return y + 46
end

-- Petit texte gris, coupé sur plusieurs lignes.
function U.note(win, st, pal, y, text, centre)
    for _, l in ipairs(win:wrap(text, UIFont.Small, st.sw - 56)) do
        if centre then
            win:text(l, st.sx + st.sw / 2, y, pal.sub, UIFont.Small, "center")
        else
            win:text(l, st.sx + 28, y, pal.sub, UIFont.Small)
        end
        y = y + 17
    end
    return y + 4
end

function U.section(win, st, pal, y, text)
    win:text(text, st.sx + 22, y, st.accent, UIFont.Small)
    return y + 20
end

-- Liste qui défile (molette de la souris). rows = { {title, sub, right, fn, arg}, ... }
function U.list(win, st, pal, y, rows, emptyText)
    if #rows == 0 then
        return U.note(win, st, pal, y + 10, emptyText or "Rien pour l'instant.", true)
    end
    if win.scroll > #rows - 1 then win.scroll = math.max(0, #rows - 1) end
    for i = win.scroll + 1, #rows do
        local r = rows[i]
        local h = r.sub and 54 or 40
        if y + h > U.bottom(st) then
            win:text("molette : voir la suite", st.sx + st.sw / 2, U.bottom(st) - 4, pal.sub, UIFont.Small, "center")
            break
        end
        y = U.row(win, st, pal, y, r.title, r.sub, r.right, r.fn, r.arg)
    end
    return y
end

-- Le joueur a-t-il ce type d'objet sur lui ?
function U.has(win, fullType)
    return win.player:getInventory():containsTypeRecurse(fullType)
end

-- Apps qui gardent des données (Instants, Troc, forum) : après la coupure, il faut un serveur de données.
function U.needServer(win, st, pal, y)
    if not U.needNetwork(win, st, pal, y) then return false end
    if LastSignal.World.dataServerUp() then return true end
    U.note(win, st, pal, y + 20, "Les serveurs d'AmeriGlobe sont tomb\195\169s. Il faut installer un serveur de donn\195\169es avec du courant.", true)
    return false
end

-- Il faut du réseau : affiche un message et renvoie false sinon.
function U.needNetwork(win, st, pal, y)
    if LastSignal.isNetworkUp(win.player) then return true end
    U.note(win, st, pal, y + 20, "Pas de r\195\169seau. Approche-toi d'un relais en marche ou d'un r\195\169seau priv\195\169.", true)
    return false
end

function U.palette(win, st)
    return win:settings().dark and st.dark or st.light
end

-- =====================================================================
-- Cadre du téléphone
-- =====================================================================
local function sideAction(win, act)
    if act == "lock" then win:tuck()
    elseif act == "silent" then win:toggleSilent()
    elseif act == "volUp" then win:changeVolume(0.1)
    elseif act == "volDown" then win:changeVolume(-0.1)
    end
end

-- Barres de réseau dessinées (4 petites barres de hauteur croissante).
local function drawBars(win, x, y, col)
    local n = LastSignal.signalBars(win.player)
    for i = 1, 4 do
        local h = 2 + i * 2
        local a = i <= n and 1 or 0.3
        win:rect(x + (i - 1) * 4, y + 10 - h, 3, h, col, a)
    end
end

-- Barre d'état en haut : heure à gauche, réseau et batterie à droite.
local function statusBar(win, st, col)
    local X, Y, W = st.sx, st.sy, st.sw
    win:text(LastSignal.clockText(), X + 26, Y + 16, col, UIFont.Small)
    local pct = math.floor(LastSignal.getBattery(win.phone) * 100) .. " %"
    win:text(pct, X + W - 22, Y + 16, col, UIFont.Small, "right")
    local barsX = X + W - 30 - win:textWidth(pct) - 16
    if win:settings().airplane then
        win:text("Avion", barsX + 15, Y + 16, col, UIFont.Small, "right")
    elseif LastSignal.isNetworkUp(win.player) then
        drawBars(win, barsX, Y + 18, col)
    else
        -- Plus de réseau : comme sur un vrai téléphone, "SOS" remplace les barres.
        win:text("SOS", barsX + 15, Y + 16, col, UIFont.Small, "right")
    end
end
U.statusBar = statusBar

-- Encoche (iPhone) ou caméra (Pixel), toujours au-dessus de tout.
local function cameraCutout(win, st)
    if st.name == "iphone" then
        win:img("ios_island", st.sx + st.sw / 2 - 48, st.sy + 12, 96, 28)
    else
        win:img("px_cam", st.sx + st.sw / 2 - 6, st.sy + 16, 12, 12)
    end
end

-- Barre du bas pour revenir à l'accueil (geste "home" des vrais téléphones).
local function homeBar(win, st, col)
    local w = st.name == "iphone" and 120 or 110
    local x = st.sx + st.sw / 2 - w / 2
    local y = st.sy + st.sh - 14
    win:rect(x, y, w, 5, col)
    win:zone(x - 20, y - 12, w + 40, 24, function(w2) w2:home() end)
end

-- ---------- Écran d'accueil ----------
local function iconWithLabel(win, st, id, x, y, labelCol)
    local s = st.iconSize
    local app = APPS[id] or { label = id }
    win:img(st.icon .. id, x, y, s, s)
    if labelCol then
        -- Nom trop long ("Mes antennes") : on le coupe sur deux lignes.
        local label = app.label
        local space = string.find(label, " ")
        if space and win:textWidth(label) > s + 8 then
            win:text(string.sub(label, 1, space - 1), x + s / 2, y + s + 4, labelCol, UIFont.Small, "center")
            win:text(string.sub(label, space + 1), x + s / 2, y + s + 2 + win:fontHeight(UIFont.Small), labelCol, UIFont.Small, "center")
        else
            win:text(label, x + s / 2, y + s + 4, labelCol, UIFont.Small, "center")
        end
    end
    -- Petit badge rouge : messages non lus, appels manqués.
    local n = 0
    if id == "messages" then n = LastSignal.SMS.unreadCount(win.player)
    elseif id == "phone" and LastSignal.Calls and LastSignal.Calls.missedCount then n = LastSignal.Calls.missedCount(win.player) end
    do
        if n > 0 then
            -- Pastille ronde (une "pilule" quand il y a 2 chiffres ou plus).
            local label = n > 99 and "99+" or tostring(n)
            local h = 20
            local w = math.max(h, win:textWidth(label) + 10)
            local bx, by = x + s - w + 6, y - 6
            win:img("badge", bx, by, h, h)
            if w > h then
                win:rect(bx + h / 2, by, w - h, h, { r = 1, g = 0.23, b = 0.19 })
                win:img("badge", bx + w - h, by, h, h)
            end
            win:text(label, bx + w / 2, by + (h - win:fontHeight(UIFont.Small)) / 2, WHITE, UIFont.Small, "center")
        end
    end
    win:zone(x, y, s, s + 18, U.openApp, id)
end

local function gridApps(win, st, list, top, labelCol, rowStep)
    local colW = (st.sw - 36) / 4
    for i, id in ipairs(list) do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local x = st.sx + 18 + col * colW + (colW - st.iconSize) / 2
        local y = top + row * (rowStep or st.rowStep or 90)
        iconWithLabel(win, st, id, x, y, labelCol)
    end
end
U.gridApps = gridApps

local function homeIOS(win, st)
    local s = win:settings()
    win:img(st.walls[s.wallpaper] or st.walls[1], st.sx, st.sy, st.sw, st.sh)
    statusBar(win, st, WHITE)
    gridApps(win, st, st.grid, st.sy + st.gridTop, WHITE)
    -- "Rechercher" et le dock en bas.
    win:img("ios_search", st.sx + st.sw / 2 - 48, st.sy + st.sh - 128, 96, 26)
    local dockY = st.sy + st.sh - 96
    win:img("ios_dock", st.sx + 18, dockY, st.sw - 36, 82)
    local colW = (st.sw - 36) / 4
    for i, id in ipairs(st.dock) do
        iconWithLabel(win, st, id, st.sx + 18 + (i - 1) * colW + (colW - 58) / 2, dockY + 12, nil)
    end
end

local function homePixel(win, st)
    local s = win:settings()
    win:img(st.walls[s.wallpaper] or st.walls[1], st.sx, st.sy, st.sw, st.sh)
    local darkText = st.wallDarkText[s.wallpaper]
    local col = darkText and st.light.text or WHITE
    local sub = darkText and st.light.sub or c(0.85, 0.88, 0.85)
    statusBar(win, st, col)
    local X, Y = st.sx + 20, st.sy
    -- Grosse horloge et date.
    win:text(LastSignal.clockText(), X, Y + 52, col, UIFont.Massive)
    local net = LastSignal.networkName(win.player) or "Aucun r\195\169seau"
    win:text(LastSignal.dateText(false) .. " \194\183 " .. net, X, Y + 52 + win:fontHeight(UIFont.Massive), sub, UIFont.Small)
    -- Widget réseau (cliquable : ouvre Signal).
    local wy = Y + 165
    win:img(s.dark and "px_widget_dark" or "px_widget", X, wy, 270, 88)
    local wcol = s.dark and st.dark or st.light
    win:text("R\195\169seau", X + 16, wy + 12, st.accent, UIFont.Small)
    local bars = LastSignal.signalBars(win.player)
    if bars > 0 then
        win:text(LastSignal.networkName(win.player) .. " : en service", X + 16, wy + 32, wcol.text, UIFont.Medium)
        win:text(bars .. " barres sur 4", X + 16, wy + 56, wcol.sub, UIFont.Small)
    else
        win:text("Aucun r\195\169seau", X + 16, wy + 32, wcol.text, UIFont.Medium)
        win:text("Trouve un relais en marche", X + 16, wy + 56, wcol.sub, UIFont.Small)
    end
    win:zone(X, wy, 270, 88, U.openApp, "signal")
    -- Icônes rondes, barre de recherche, barre de navigation.
    gridApps(win, st, st.grid, Y + st.sh - 360, col)
    win:img("px_search", X, Y + st.sh - 92, 270, 48)
    homeBar(win, st, col)
end

-- =====================================================================
-- Applications de base
-- =====================================================================

-- Tiroir "Toutes les apps" du Pixel.
APPS.apps = { label = "Toutes", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Toutes les apps")
    gridApps(win, st, st.drawer or st.grid, y, pal.text, 84)
end }

-- Dossier "Outils" de l'iPhone.
APPS.tools = { label = "Outils", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Outils")
    gridApps(win, st, st.tools or {}, y, pal.text, 90)
end }

APPS.messages = { label = "Messages", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Messages", "+", function(w2) w2:open("contacts") end)
    local convs = LastSignal.SMS.conversations(win.player)
    if #convs == 0 then
        win:text("Aucun message", st.sx + st.sw / 2, y + 40, pal.sub, UIFont.Medium, "center")
        return
    end
    local first = math.min(win.scroll + 1, #convs)
    for i = first, #convs do
        if y > st.sy + st.sh - 90 then break end
        local conv = convs[i]
        U.card(win, st, pal, y, 62)
        win:img(st.avatar, st.sx + 24, y + 13, 36, 36)
        win:text(string.sub(conv.label, 1, 1), st.sx + 42, y + 21, WHITE, UIFont.Medium, "center")
        win:text(win:ellipsis(conv.label, UIFont.Medium, 170), st.sx + 70, y + 10, pal.text, UIFont.Medium)
        win:text(win:ellipsis(conv.last, UIFont.Small, st.sw - 120), st.sx + 70, y + 34, pal.sub, UIFont.Small)
        if conv.unread > 0 then
            win:text(tostring(conv.unread), st.sx + st.sw - 30, y + 22, st.accent, UIFont.Medium, "right")
        end
        win:zone(st.sx + 14, y, st.sw - 28, 62, function(w2, name)
            w2.contact = name
            LastSignal.SMS.markRead(w2.player, name)
            w2:open("thread")
        end, conv.name)
        y = y + 70
    end
end }

-- Conversation (bulles). Dessine son propre fond.
APPS.thread = { label = "Conversation", ownBackground = true, draw = function(win, st, pal, dark)
    win:img(dark and st.bgChatDark or st.bgChatLight, st.sx, st.sy, st.sw, st.sh)
    statusBar(win, st, pal.text)
    local X, Y = st.sx, st.sy
    win:text(st.name == "iphone" and "<" or "<-", X + 16, Y + 50, st.name == "iphone" and st.accent or pal.text, UIFont.Large)
    win:zone(X + 6, Y + 44, 50, 36, function(w2) w2:back() end)
    local who = LastSignal.SMS.displayName(win.player, win.contact)
    if st.name == "iphone" then
        win:img(st.avatar, X + st.sw / 2 - 18, Y + 44, 36, 36)
        win:text(string.sub(who, 1, 1), X + st.sw / 2, Y + 52, WHITE, UIFont.Medium, "center")
        win:text(win:ellipsis(who, UIFont.Small, st.sw - 140), X + st.sw / 2, Y + 82, pal.text, UIFont.Small, "center")
    else
        win:img(st.avatar, X + 52, Y + 46, 36, 36)
        win:text(string.sub(who, 1, 1), X + 70, Y + 54, WHITE, UIFont.Medium, "center")
        win:text(win:ellipsis(who, UIFont.Medium, st.sw - 170), X + 98, Y + 54, pal.text, UIFont.Medium)
    end
    -- Numéro inconnu : on peut l'enregistrer dans les contacts.
    if who == win.contact and LastSignal.isNumber(win.contact) then
        win:text("+ Contact", X + st.sw - 14, Y + 54, st.accent, UIFont.Small, "right")
        win:zone(X + st.sw - 90, Y + 44, 84, 36, function(w2)
            w2:askText("Nom pour " .. w2.contact .. " :", "", function(name)
                LastSignal.SMS.addContact(w2.player, name, w2.contact)
            end)
        end)
    end
    local top = Y + 108
    win:rect(X, top - 6, st.sw, 1, pal.line)

    -- Barre de saisie en bas (cliquer = écrire). Pendant la saisie, elle remonte au-dessus du clavier.
    local K = LastSignal.Keyboard
    local typing = win.asking and win.asking.chat
    local inputH = st.name == "iphone" and 34 or 44
    local inputY = Y + st.sh - (st.name == "iphone" and 64 or 74)
    if typing then inputY = K.chatBarY(win, st, inputH) end
    -- Bouton "+" à gauche de la saisie : envoyer une position (LastSignal_Apps_Pos.lua).
    local plusW = (APPS.sharepos and LastSignal.isNumber(win.contact)) and (inputH + 2) or 0
    local inputX = X + 12 + plusW
    local inputW = st.sw - 40 - inputH - plusW
    if plusW > 0 and not typing then
        win:imgTint("map_btn", X + 10, inputY, inputH, inputH, st.accent)
        win:text("+", X + 10 + inputH / 2, inputY + inputH / 2 - win:fontHeight(UIFont.Large) / 2 - 1, WHITE, UIFont.Large, "center")
        win:zone(X + 8, inputY, inputH + 4, inputH, function(w2) w2:open("sharepos") end)
    end
    if typing then K.field(win, st, inputX, inputY, inputW, inputH) else win:img(st.input, inputX, inputY, inputW, inputH) end
    local sendSize = inputH - (st.name == "iphone" and 2 or 0)
    win:img(st.send, inputX + 8 + inputW, inputY, sendSize, sendSize)
    if typing then
        local eh = win:fontHeight(UIFont.Small) + 6
        K.place(win, inputX + 12, inputY + (inputH - eh) / 2, inputW - 24, UIFont.Small, pal.text)
        win:zone(inputX, inputY, inputW, inputH, function(w2) if w2.kbEntry then w2.kbEntry:focus() end end)
        win:zone(inputX + 8 + inputW, inputY, sendSize, sendSize, function(w2) K.finish(w2, true) end)
    else
        win:zone(inputX, inputY, X + st.sw - 12 - inputX, inputH, function(w2) w2:writeTo(w2.contact) end)
    end

    -- Bulles, de bas en haut (les plus récentes en bas).
    local msgs = LastSignal.SMS.thread(win.player, win.contact)
    local maxW = st.sw * 0.72
    local lineH = win:fontHeight(UIFont.Small)
    local y = inputY - 10
    local last = #msgs - win.scroll
    for i = last, 1, -1 do
        local m = msgs[i]
        local lines = win:wrap(m.x, UIFont.Small, maxW - 26)
        local w = 0
        for _, l in ipairs(lines) do w = math.max(w, win:textWidth(l)) end
        w = w + 26
        -- Une position jointe : une petite carte sous le texte (toucher = la voir dans Route).
        local cardH = (m.p and LastSignal.PosUI) and 46 or 0
        if cardH > 0 then w = maxW end
        local h = #lines * lineH + 16 + cardH
        y = y - h
        if y < top then break end
        local bx = m.me and (X + st.sw - 14 - w) or (X + 14)
        local bub = m.me and st.bubbleMe or (dark and st.bubbleThemDark or st.bubbleThem)
        win:img(bub, bx, y, w, h)
        local tcol = m.me and WHITE or (dark and c(0.95, 0.95, 0.95) or c(0.07, 0.07, 0.07))
        for j, l in ipairs(lines) do
            win:text(l, bx + 13, y + 8 + (j - 1) * lineH, tcol, UIFont.Small)
        end
        if cardH > 0 then
            LastSignal.PosUI.bubbleCard(win, st, m, win.contact, bx + 8, y + 8 + #lines * lineH + 2, w - 16, 40, dark)
        end
        y = y - 8
    end
    if not LastSignal.isNetworkUp(win.player) then
        win:text("Pas de r\195\169seau : mode direct (300 m)", X + st.sw / 2, inputY - 22, pal.sub, UIFont.Small, "center")
    end
end }

APPS.contacts = { label = "Contacts", draw = function(win, st, pal)
    local SMS = LastSignal.SMS
    local y = U.header(win, st, pal, "Contacts", "+", function(w2)
        w2:askText("Nom du contact :", "", function(name)
            w2:askText("Num\195\169ro de " .. name .. " :", "555-", function(num)
                if LastSignal.isNumber(num) then SMS.addContact(w2.player, name, num) ; w2:toast("Contact ajout\195\169")
                else w2:toast("Num\195\169ro au format 555-1234") end
            end, true)
        end)
    end)
    -- Ma fiche : mon numéro, et le bouton pour le donner aux joueurs tout proches.
    local mine = LastSignal.phoneNumber(win.phone, win.player)
    if mine then
        y = U.row(win, st, pal, y, "Mon num\195\169ro : " .. mine, "Toucher pour le donner aux joueurs \195\160 moins de 6 m", nil,
            function(w2) SMS.shareNumber(w2.player) end)
    else
        y = U.row(win, st, pal, y, "Pas de carte SIM", "Clic droit sur le t\195\169l\195\169phone pour en mettre une")
    end
    local rows = {}
    for _, ct in ipairs(SMS.contacts(win.player)) do
        table.insert(rows, { title = ct.name, sub = not ct.service and ct.number or "Service client", fn = function(w2, c2)
            w2.contact = c2.number
            w2:open("thread")
        end, arg = ct })
    end
    y = U.list(win, st, pal, y, rows)
    U.note(win, st, pal, y + 10, "Ton num\195\169ro est celui de la carte SIM ; les contacts restent dans le t\195\169l\195\169phone. \195\137change ton num\195\169ro avec les joueurs proches ou note celui d'une carte de visite.", true)
end }

APPS.clock = { label = "Horloge", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Horloge")
    U.card(win, st, pal, y, 44)
    win:text("Jour de survie " .. LastSignal.survivalDays() .. " \194\183 " .. LastSignal.dateText(true),
        st.sx + 28, y + 12, pal.text, UIFont.Small)
    win:text(LastSignal.clockText(), st.sx + st.sw / 2, y + 66, pal.text, UIFont.Massive, "center")
    y = y + 150
    -- Réveil : il réveille le personnage s'il dort.
    local s = win:settings()
    local alarm = LastSignal.twoDigits(s.alarmH or 6) .. ":" .. LastSignal.twoDigits(s.alarmM or 30)
    y = U.section(win, st, pal, y, "R\195\169veil (r\195\169veille le personnage)")
    y = U.toggleRow(win, st, pal, y, "R\195\169veil \195\160 " .. alarm, s.alarmOn == true,
        function(w2) w2:settings().alarmOn = not w2:settings().alarmOn end)
    local half = (st.sw - 28) / 2 - 3
    U.card(win, st, pal, y, 40)
    win:text("Heure -", st.sx + 14 + half / 2, y + 11, st.accent, UIFont.Small, "center")
    win:text("Heure +", st.sx + 20 + half * 1.5, y + 11, st.accent, UIFont.Small, "center")
    win:zone(st.sx + 14, y, half, 40, function(w2) local t = w2:settings() ; t.alarmH = ((t.alarmH or 6) + 23) % 24 end)
    win:zone(st.sx + 20 + half, y, half, 40, function(w2) local t = w2:settings() ; t.alarmH = ((t.alarmH or 6) + 1) % 24 end)
    y = y + 46
    U.card(win, st, pal, y, 40)
    win:text("Minutes -", st.sx + 14 + half / 2, y + 11, st.accent, UIFont.Small, "center")
    win:text("Minutes +", st.sx + 20 + half * 1.5, y + 11, st.accent, UIFont.Small, "center")
    win:zone(st.sx + 14, y, half, 40, function(w2) local t = w2:settings() ; t.alarmM = ((t.alarmM or 30) + 45) % 60 end)
    win:zone(st.sx + 20 + half, y, half, 40, function(w2) local t = w2:settings() ; t.alarmM = ((t.alarmM or 30) + 15) % 60 end)
    y = y + 52
    -- Minuteur (en minutes de jeu) et chronomètre (en secondes réelles).
    y = U.section(win, st, pal, y, "Minuteur et chronom\195\168tre")
    local third = (st.sw - 28) / 3
    U.card(win, st, pal, y, 40)
    local left
    if s.timerEndH then
        left = math.max(0, math.ceil((s.timerEndH - LastSignal.hours()) * 60))
        win:text("Reste " .. left .. " min", st.sx + 28, y + 11, pal.text, UIFont.Small)
    else
        win:text("Minuteur " .. (s.timerMin or 15) .. " min", st.sx + 28, y + 11, pal.text, UIFont.Small)
    end
    win:text("+5", st.sx + 14 + third * 2 - 20, y + 11, st.accent, UIFont.Small, "center")
    win:text(s.timerEndH and "Stop" or "Go", st.sx + 14 + third * 2.6, y + 11, st.accent, UIFont.Small, "center")
    win:zone(st.sx + 14 + third * 2 - 45, y, 50, 40, function(w2)
        local t = w2:settings() ; t.timerMin = ((t.timerMin or 15) % 120) + 5
    end)
    win:zone(st.sx + 14 + third * 2.2, y, third * 0.8, 40, function(w2)
        local t = w2:settings()
        if t.timerEndH then t.timerEndH = nil else t.timerEndH = LastSignal.hours() + (t.timerMin or 15) / 60 end
    end)
    y = y + 46
    U.card(win, st, pal, y, 40)
    local elapsed = (s.chronoAcc or 0) + (s.chronoStart and (getTimestampMs() - s.chronoStart) or 0)
    local secs = math.floor(elapsed / 1000)
    win:text("Chrono " .. LastSignal.twoDigits(math.floor(secs / 60)) .. ":" .. LastSignal.twoDigits(secs % 60),
        st.sx + 28, y + 11, pal.text, UIFont.Small)
    win:text(s.chronoStart and "Pause" or "Go", st.sx + 14 + third * 2 - 20, y + 11, st.accent, UIFont.Small, "center")
    win:text("Z\195\169ro", st.sx + 14 + third * 2.6, y + 11, st.accent, UIFont.Small, "center")
    win:zone(st.sx + 14 + third * 2 - 45, y, 50, 40, function(w2)
        local t = w2:settings()
        if t.chronoStart then
            t.chronoAcc = (t.chronoAcc or 0) + getTimestampMs() - t.chronoStart ; t.chronoStart = nil
        else
            t.chronoStart = getTimestampMs()
        end
    end)
    win:zone(st.sx + 14 + third * 2.2, y, third * 0.8, 40, function(w2)
        local t = w2:settings() ; t.chronoStart = nil ; t.chronoAcc = 0
    end)
end }

APPS.lamp = { label = "Lampe", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Lampe")
    local on = win.phone:isActivated()
    local cx = st.sx + st.sw / 2
    win:img(on and "circle_big_on" or "circle_big_off", cx - 60, y + 60, 120, 120)
    win:text(on and "ON" or "OFF", cx, y + 106, WHITE, UIFont.Large, "center")
    win:zone(cx - 60, y + 60, 120, 120, function(w2) w2:toggleLamp() end)
    win:text(on and "Allum\195\169e" or "\195\137teinte", cx, y + 200, pal.text, UIFont.Medium, "center")
    U.note(win, st, pal, y + 236, "Appuie sur le cercle. Le t\195\169l\195\169phone se met dans ta main pour \195\169clairer.", true)
    -- Mode SOS : envoie sa position à tous les joueurs couverts par le réseau.
    U.button(win, st, pal, y + 300, "Envoyer un SOS (ma position)", function(w2)
        if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de r\195\169seau") return end
        w2:askText("Message du SOS (facultatif) :", "Besoin d'aide", function(text)
            LastSignal.send(w2.player, "sos", { x = w2.player:getX(), y = w2.player:getY(), text = text })
        end)
    end, nil, RED)
end }

APPS.settings = { label = "Param\195\168tres", draw = function(win, st, pal)
    local s = win:settings()
    local top = U.header(win, st, pal, "Param\195\168tres")
    -- Liste qui défile : chaque ligne est une fonction qui dessine à la hauteur y.
    local tones = { "R\195\169veil 93", "Carillon", "Bip bip" }
    local canHide = U.has(win, "LastSignal.FlipperZero") and LastSignal.perkLevel(win.player, Perks.Electricity) >= 5
    local items = {
        function(y) return U.row(win, st, pal, y, "R\195\169seau", nil, LastSignal.networkName(win.player) or "Aucun") end,
        -- La carte SIM : opérateur et numéro ; toucher pour taper le code PIN quand il le faut.
        function(y)
            local sim = LastSignal.Sim.get(win.phone)
            return U.row(win, st, pal, y, "Carte SIM", sim and sim.number or "Clic droit sur le t\195\169l\195\169phone pour en mettre une",
                LastSignal.Sim.stateText(win.phone), function(w2) LastSignal.Sim.askPin(w2) end)
        end,
        function(y) return U.row(win, st, pal, y, "Batterie", nil, math.floor(LastSignal.getBattery(win.phone) * 100)
            .. " % \194\183 sant\195\169 " .. math.floor(LastSignal.getCapacity(win.phone) * 100) .. " %") end,
        function(y) return U.toggleRow(win, st, pal, y, "Mode avion", s.airplane == true,
            function(w2) w2:settings().airplane = not w2:settings().airplane end) end,
        function(y) return U.toggleRow(win, st, pal, y, "\195\137conomie d'\195\169nergie", s.saver == true,
            function(w2) w2:settings().saver = not w2:settings().saver end) end,
        function(y)
            U.card(win, st, pal, y, 130)
            win:text("Fond d'\195\169cran", st.sx + 28, y + 10, pal.text, UIFont.Small)
            for i, wall in ipairs(st.walls) do
                local tx = st.sx + 28 + (i - 1) * 66
                if s.wallpaper == i then win:rect(tx - 3, y + 33, 54, 92, st.accent) end
                win:img(wall, tx, y + 36, 48, 86)
                win:zone(tx, y + 36, 48, 86, function(w2, n) w2:settings().wallpaper = n end, i)
            end
            return y + 136
        end,
        function(y) return U.toggleRow(win, st, pal, y, "Mode sombre", s.dark,
            function(w2) w2:settings().dark = not w2:settings().dark end) end,
        function(y) return U.toggleRow(win, st, pal, y, "Mode silencieux", s.silent, function(w2) w2:toggleSilent() end) end,
        function(y)
            U.card(win, st, pal, y, 50)
            win:text("Volume de la sonnerie", st.sx + 28, y + 8, pal.text, UIFont.Small)
            local barX, barW = st.sx + 28, st.sw - 56
            win:rect(barX, y + 34, barW, 4, pal.line)
            win:rect(barX, y + 34, barW * s.volume, 4, st.accent)
            win:zone(barX, y + 26, barW, 20, function(w2)
                w2:settings().volume = math.max(0, math.min(1, (w2:getMouseX() - barX) / barW))
            end)
            return y + 56
        end,
        function(y) return U.row(win, st, pal, y, "Sonnerie", nil, tones[s.ringtone or 1], function(w2)
            local t = w2:settings() ; t.ringtone = ((t.ringtone or 1) % 3) + 1
        end) end,
        function(y) return U.row(win, st, pal, y, "Code de verrouillage", nil, s.code and "Activ\195\169" or "Aucun", function(w2)
            w2:askText("Nouveau code (\195\169crire 0 pour aucun) :", "", function(code)
                if code == "0" then w2:settings().code = nil else w2:settings().code = code end
            end)
        end) end,
    }
    if canHide then
        table.insert(items, function(y) return U.toggleRow(win, st, pal, y, "Num\195\169ro masqu\195\169 (Flipper)", s.hiddenNumber == true,
            function(w2) w2:settings().hiddenNumber = not w2:settings().hiddenNumber end) end)
    end
    table.insert(items, function(y) return U.button(win, st, pal, y, "\195\137teindre le t\195\169l\195\169phone", function(w2) w2:powerOff() end, nil, RED) end)

    if win.scroll > #items - 1 then win.scroll = #items - 1 end
    local y = top
    for i = win.scroll + 1, #items do
        if y + 50 > U.bottom(st) then
            win:text("molette : voir la suite", st.sx + st.sw / 2, U.bottom(st) - 4, pal.sub, UIFont.Small, "center")
            break
        end
        y = items[i](y)
    end
end }

APPS.phone = { label = "T\195\169l\195\169phone", draw = function(win, st, pal)
    -- Les appels sont gérés par LastSignal_Calls.lua.
    if LastSignal.Calls and LastSignal.Calls.draw then return LastSignal.Calls.draw(win, st, pal) end
    local y = U.header(win, st, pal, "T\195\169l\195\169phone")
    U.note(win, st, pal, y + 20, "Les appels ne passent plus.", true)
end }

-- Écran verrouillé (code demandé à l'ouverture).
APPS.lock = { label = "Verrouill\195\169", ownBackground = true, draw = function(win, st, pal)
    local s = win:settings()
    win:img(st.walls[s.wallpaper] or st.walls[1], st.sx, st.sy, st.sw, st.sh)
    -- Un fond clair demande un texte foncé.
    local ink = (st.wallDarkText and st.wallDarkText[s.wallpaper or 1]) and c(0.11, 0.16, 0.12) or WHITE
    statusBar(win, st, ink)
    win:text(LastSignal.clockText(), st.sx + st.sw / 2, st.sy + 90, ink, UIFont.Massive, "center")
    win:text("Touche pour entrer le code", st.sx + st.sw / 2, st.sy + st.sh - 80, ink, UIFont.Small, "center")
    win:zone(st.sx, st.sy + 60, st.sw, st.sh - 60, function(w2)
        w2:askText("Code :", "", function(code)
            if code == w2:settings().code then w2:home() else w2:toast("Code incorrect") end
        end)
    end)
end }

-- =====================================================================
-- Dessin complet
-- =====================================================================
U.homeBar = homeBar

-- Petit message temporaire (y : hauteur facultative).
function U.drawToast(win, st, y)
    local toast = win:currentToast()
    if not toast then return end
    local w = win:textWidth(toast) + 30
    local tx, ty = st.sx + st.sw / 2 - w / 2, y or (st.sy + st.sh - 140)
    win:rect(tx, ty, w, 30, c(0.1, 0.1, 0.1), 0.85)
    win:text(toast, st.sx + st.sw / 2, ty + 7, WHITE, UIFont.Small, "center")
end

local function makeDraw(st)
    return function(win)
        win:img(st.body, 0, 0, st.width, st.height)
        local dark = win:settings().dark
        local pal = U.palette(win, st)
        local app = win.app
        if app == "home" then
            if st.name == "iphone" then homeIOS(win, st) else homePixel(win, st) end
        else
            local def = APPS[app]
            if def and def.ownBackground then
                def.draw(win, st, pal, dark)
            else
                win:img(dark and st.bgDark or st.bgLight, st.sx, st.sy, st.sw, st.sh)
                statusBar(win, st, pal.text)
                if def then def.draw(win, st, pal, dark)
                else U.header(win, st, pal, tostring(app)) end
            end
            if app ~= "lock" then homeBar(win, st, pal.text) end
        end
        cameraCutout(win, st)

        -- Petit message temporaire en bas de l'écran.
        U.drawToast(win, st)

        -- Boutons physiques sur le côté.
        for _, b in ipairs(st.side) do
            win:zone(b.x, b.y, b.w, b.h, sideAction, b.act)
        end
    end
end

IOS.draw = makeDraw(IOS)
PIXEL.draw = makeDraw(PIXEL)
LastSignal.UI.iphone = IOS
LastSignal.UI.pixel = PIXEL
