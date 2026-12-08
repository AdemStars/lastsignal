-- Last Signal : l'interface des smartphones (iPhone et Pixel Phone).
-- Les deux partagent les mêmes applications ; seul le "style" change :
-- formes des icônes, couleurs, disposition de l'accueil, boutons sur le côté.
-- Tout est dessiné par nous (images dans media/ui/LastSignal), sans logo ni icône officielle.
require "LastSignal_PhoneUI"

-- ---------- Couleurs ----------
local function c(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
local WHITE = c(1, 1, 1)
local BLACK = c(0, 0, 0)

-- Les applications de l'écran d'accueil, dans l'ordre des maquettes.
local APPS = {
    messages   = { label = "Messages" },
    contacts   = { label = "Contacts" },
    clock      = { label = "Horloge" },
    lamp       = { label = "Lampe" },
    audiobooks = { label = "Livres audio", soon = "Écoute des cassettes pour apprendre (lot 3)." },
    weather    = { label = "Météo",        soon = "Prévisions du jeu pour 3 jours (lot 4)." },
    route      = { label = "Route",        soon = "Carte et itinéraire GPS (lot 4)." },
    instants   = { label = "Instants",     soon = "Photos partagées entre survivants (lot 4)." },
    signal     = { label = "Signal" },
    antennas   = { label = "Mes antennes", soon = "État et carburant des relais du groupe (lot 2)." },
    music      = { label = "Musique",      soon = "Lecteur de musique avec écouteurs (lot 3)." },
    settings   = { label = "Paramètres" },
    phone      = { label = "Téléphone",    soon = "Appels vocaux entre joueurs (plus tard)." },
}

-- ---------- Les deux styles ----------
local IOS = {
    name = "iphone", width = 340, height = 700, body = "iphone_body",
    sx = 17, sy = 17, sw = 306, sh = 666,                  -- l'écran dans la fenêtre
    walls = { "ios_wall1", "ios_wall2", "ios_wall3" },
    wallDarkText = { false, false, false },
    bgLight = "ios_light", bgDark = "ios_dark", bgChatLight = "ios_white", bgChatDark = "ios_dark",
    icon = "ios_ic_", iconSize = 58,
    grid = { "messages", "contacts", "clock", "lamp", "audiobooks", "weather", "route", "instants",
             "signal", "antennas", "music", "settings" },
    gridTop = 70, rowStep = 92,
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
    walls = { "px_wall1", "px_wall2", "px_wall3" },
    wallDarkText = { true, false, false },
    bgLight = "px_light", bgDark = "px_dark", bgChatLight = "px_light", bgChatDark = "px_dark",
    icon = "px_ic_", iconSize = 54,
    grid = { "messages", "contacts", "clock", "lamp", "audiobooks", "weather", "route", "instants", "settings" },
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

-- ---------- Outils ----------
local function palette(win, st)
    return win:settings().dark and st.dark or st.light
end

local function sideAction(win, act)
    if act == "lock" then win:close()
    elseif act == "silent" then win:toggleSilent()
    elseif act == "volUp" then win:changeVolume(0.1)
    elseif act == "volDown" then win:changeVolume(-0.1)
    end
end

local function openApp(win, id)
    if APPS[id] and APPS[id].soon then
        win.soonApp = id
        win:open("soon")
    else
        win:open(id)
    end
end

-- Barres de réseau dessinées (4 petites barres de hauteur croissante).
local function drawBars(win, x, y, col)
    local n = LastSignal.signalBars()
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
    if LastSignal.isNetworkUp() then
        drawBars(win, barsX, Y + 18, col)
    else
        -- Plus de réseau : comme sur un vrai téléphone, "SOS" remplace les barres.
        win:text("SOS", barsX + 15, Y + 16, col, UIFont.Small, "right")
    end
end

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

-- En-tête d'une application : bouton retour + grand titre.
local function header(win, st, pal, title)
    local X, Y = st.sx, st.sy
    local backLabel = st.name == "iphone" and "< Retour" or "<-"
    win:text(backLabel, X + 16, Y + 46, st.name == "iphone" and st.accent or pal.text, UIFont.Medium)
    win:zone(X + 8, Y + 40, 100, 30, function(w2) w2:back() end)
    win:text(title, X + 18, Y + 74, pal.text, UIFont.Large)
    return Y + 74 + win:fontHeight(UIFont.Large) + 14
end

-- Carte arrondie (rectangle blanc) avec la largeur de l'écran.
local function card(win, st, pal, y, h)
    win:img(pal.card, st.sx + 14, y, st.sw - 28, h)
end

local function toggle(win, st, x, y, on)
    win:img(on and st.toggleOn or st.toggleOff, x, y, st.toggleW, st.toggleH)
end

-- ---------- Écran d'accueil ----------
local function iconWithLabel(win, st, id, x, y, labelCol)
    local s = st.iconSize
    win:img(st.icon .. id, x, y, s, s)
    if labelCol then
        -- Nom trop long ("Mes antennes") : on le coupe sur deux lignes.
        local label = APPS[id].label
        local space = string.find(label, " ")
        if space and win:textWidth(label) > s + 8 then
            win:text(string.sub(label, 1, space - 1), x + s / 2, y + s + 4, labelCol, UIFont.Small, "center")
            win:text(string.sub(label, space + 1), x + s / 2, y + s + 4 + win:fontHeight(UIFont.Small) - 2, labelCol, UIFont.Small, "center")
        else
            win:text(label, x + s / 2, y + s + 4, labelCol, UIFont.Small, "center")
        end
    end
    win:zone(x, y, s, s + 18, openApp, id)
end

local function gridApps(win, st, top, labelCol)
    local colW = (st.sw - 36) / 4
    for i, id in ipairs(st.grid) do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local x = st.sx + 18 + col * colW + (colW - st.iconSize) / 2
        local y = top + row * (st.rowStep or 90)
        iconWithLabel(win, st, id, x, y, labelCol)
    end
end

local function homeIOS(win, st)
    local s = win:settings()
    win:img(st.walls[s.wallpaper] or st.walls[1], st.sx, st.sy, st.sw, st.sh)
    statusBar(win, st, WHITE)
    gridApps(win, st, st.sy + st.gridTop, WHITE)
    -- "Rechercher" et le dock en bas.
    win:img("ios_search", st.sx + st.sw / 2 - 48, st.sy + st.sh - 130, 96, 26)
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
    local net = LastSignal.isNetworkUp() and "AmeriGlobe" or "Aucun réseau"
    win:text(LastSignal.dateText(false) .. " · " .. net, X, Y + 52 + win:fontHeight(UIFont.Massive), sub, UIFont.Small)
    -- Widget réseau (cliquable : ouvre Signal).
    local wy = Y + 165
    win:img(win:settings().dark and "px_widget_dark" or "px_widget", X, wy, 270, 88)
    local wcol = win:settings().dark and st.dark or st.light
    win:text("Réseau", X + 16, wy + 12, st.accent, UIFont.Small)
    if LastSignal.isNetworkUp() then
        win:text("AmeriGlobe : en service", X + 16, wy + 32, wcol.text, UIFont.Medium)
        win:text(LastSignal.signalBars() .. " barres · relais de la ville", X + 16, wy + 56, wcol.sub, UIFont.Small)
    else
        win:text("Aucun réseau", X + 16, wy + 32, wcol.text, UIFont.Medium)
        win:text("Les relais ne répondent plus", X + 16, wy + 56, wcol.sub, UIFont.Small)
    end
    win:zone(X, wy, 270, 88, openApp, "signal")
    -- Icônes rondes, barre de recherche, barre de navigation.
    gridApps(win, st, Y + st.sh - 360, col)
    win:img("px_search", X, Y + st.sh - 92, 270, 48)
    homeBar(win, st, col)
end

-- ---------- Applications ----------
local function appMessages(win, st, pal)
    local y = header(win, st, pal, "Messages")
    -- Bouton "nouveau message" en haut à droite.
    win:text("+", st.sx + st.sw - 24, st.sy + 70, st.accent, UIFont.Large, "right")
    win:zone(st.sx + st.sw - 50, st.sy + 66, 40, 34, function(w2) w2:open("contacts") end)
    local convs = LastSignal.SMS.conversations(win.player)
    if #convs == 0 then
        win:text("Aucun message", st.sx + st.sw / 2, y + 40, pal.sub, UIFont.Medium, "center")
        return
    end
    local first = math.min(win.scroll + 1, #convs)
    for i = first, #convs do
        if y > st.sy + st.sh - 90 then break end
        local conv = convs[i]
        card(win, st, pal, y, 62)
        win:img(st.avatar, st.sx + 24, y + 13, 36, 36)
        win:text(string.sub(conv.name, 1, 1), st.sx + 42, y + 21, WHITE, UIFont.Medium, "center")
        win:text(win:ellipsis(conv.name, UIFont.Medium, 170), st.sx + 70, y + 10, pal.text, UIFont.Medium)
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
end

local function appThread(win, st, pal, dark)
    win:img(dark and st.bgChatDark or st.bgChatLight, st.sx, st.sy, st.sw, st.sh)
    statusBar(win, st, pal.text)
    -- En-tête : retour + avatar + nom.
    local X, Y = st.sx, st.sy
    win:text(st.name == "iphone" and "<" or "<-", X + 16, Y + 50, st.name == "iphone" and st.accent or pal.text, UIFont.Large)
    win:zone(X + 6, Y + 44, 50, 36, function(w2) w2:back() end)
    if st.name == "iphone" then
        win:img(st.avatar, X + st.sw / 2 - 18, Y + 44, 36, 36)
        win:text(string.sub(win.contact, 1, 1), X + st.sw / 2, Y + 52, WHITE, UIFont.Medium, "center")
        win:text(win.contact, X + st.sw / 2, Y + 82, pal.text, UIFont.Small, "center")
    else
        win:img(st.avatar, X + 52, Y + 46, 36, 36)
        win:text(string.sub(win.contact, 1, 1), X + 70, Y + 54, WHITE, UIFont.Medium, "center")
        win:text(win.contact, X + 98, Y + 54, pal.text, UIFont.Medium)
    end
    local top = Y + 108
    win:rect(X, top - 6, st.sw, 1, pal.line)

    -- Barre de saisie en bas (cliquer = écrire).
    local inputY = Y + st.sh - (st.name == "iphone" and 64 or 74)
    local inputH = st.name == "iphone" and 34 or 44
    local inputW = st.sw - 40 - inputH
    win:img(st.input, X + 12, inputY, inputW, inputH)
    win:img(st.send, X + 20 + inputW, inputY, inputH - (st.name == "iphone" and 2 or 0), inputH - (st.name == "iphone" and 2 or 0))
    win:zone(X + 12, inputY, st.sw - 24, inputH, function(w2) w2:writeTo(w2.contact) end)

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
        local h = #lines * lineH + 16
        y = y - h
        if y < top then break end
        local bx = m.me and (X + st.sw - 14 - w) or (X + 14)
        local bub = m.me and st.bubbleMe or (dark and st.bubbleThemDark or st.bubbleThem)
        win:img(bub, bx, y, w, h)
        local tcol = m.me and WHITE or (dark and c(0.95, 0.95, 0.95) or c(0.07, 0.07, 0.07))
        for j, l in ipairs(lines) do
            win:text(l, bx + 13, y + 8 + (j - 1) * lineH, tcol, UIFont.Small)
        end
        y = y - 8
    end
    if not LastSignal.isNetworkUp() then
        win:text("Pas de réseau : envoi impossible", X + st.sw / 2, inputY - 22, pal.sub, UIFont.Small, "center")
    end
end

local function appContacts(win, st, pal)
    local y = header(win, st, pal, "Contacts")
    local list = LastSignal.SMS.contacts(win.player)
    for i = win.scroll + 1, #list do
        if y > st.sy + st.sh - 70 then break end
        local name = list[i]
        card(win, st, pal, y, 52)
        win:img(st.avatar, st.sx + 24, y + 8, 36, 36)
        win:text(string.sub(name, 1, 1), st.sx + 42, y + 16, WHITE, UIFont.Medium, "center")
        win:text(name, st.sx + 72, y + 15, pal.text, UIFont.Medium)
        win:zone(st.sx + 14, y, st.sw - 28, 52, function(w2, n)
            w2.contact = n
            w2:open("thread")
        end, name)
        y = y + 58
    end
    if not isClient() then
        win:text("En multijoueur, les autres", st.sx + st.sw / 2, y + 16, pal.sub, UIFont.Small, "center")
        win:text("joueurs apparaissent ici.", st.sx + st.sw / 2, y + 34, pal.sub, UIFont.Small, "center")
    end
end

local function appClock(win, st, pal)
    local y = header(win, st, pal, "Horloge")
    card(win, st, pal, y, 44)
    win:text("Jour de survie " .. LastSignal.survivalDays() .. " · " .. LastSignal.dateText(true),
        st.sx + 28, y + 12, pal.text, UIFont.Small)
    win:text(LastSignal.clockText(), st.sx + st.sw / 2, y + 80, pal.text, UIFont.Massive, "center")
    win:text("Réveils, minuteur et chrono : bientôt", st.sx + st.sw / 2, y + 190, pal.sub, UIFont.Small, "center")
end

local function appLamp(win, st, pal)
    local y = header(win, st, pal, "Lampe")
    local on = win.phone:isActivated()
    local cx = st.sx + st.sw / 2
    win:img(on and "circle_big_on" or "circle_big_off", cx - 60, y + 60, 120, 120)
    win:text(on and "ON" or "OFF", cx, y + 106, WHITE, UIFont.Large, "center")
    win:zone(cx - 60, y + 60, 120, 120, function(w2) w2:toggleLamp() end)
    win:text(on and "Allumée" or "Éteinte", cx, y + 200, pal.text, UIFont.Medium, "center")
    win:text("Appuie sur le cercle. Le téléphone", cx, y + 236, pal.sub, UIFont.Small, "center")
    win:text("se met dans ta main pour éclairer.", cx, y + 254, pal.sub, UIFont.Small, "center")
end

local function appSignal(win, st, pal)
    local y = header(win, st, pal, "Signal")
    local n = LastSignal.signalBars()
    card(win, st, pal, y, 150)
    for i = 1, 4 do
        local h = 14 + i * 14
        win:rect(st.sx + 40 + (i - 1) * 22, y + 90 - h, 16, h, i <= n and st.accent or pal.line)
    end
    win:text(n > 0 and "AmeriGlobe" or "Aucun réseau", st.sx + 150, y + 30, pal.text, UIFont.Medium)
    win:text(n > 0 and (n .. " barres sur 4") or "Les relais ne répondent plus", st.sx + 150, y + 56, pal.sub, UIFont.Small)
    win:text("Relais le plus proche : à localiser (lot 2)", st.sx + 28, y + 116, pal.sub, UIFont.Small)
end

local function settingsRow(win, st, pal, y, label, value)
    win:text(label, st.sx + 28, y + 12, pal.text, UIFont.Small)
    if value then win:text(value, st.sx + st.sw - 28, y + 12, pal.sub, UIFont.Small, "right") end
end

local function appSettings(win, st, pal)
    local s = win:settings()
    local y = header(win, st, pal, "Paramètres")
    -- Opérateur et batterie.
    card(win, st, pal, y, 80)
    settingsRow(win, st, pal, y, "Opérateur", LastSignal.isNetworkUp() and "AmeriGlobe" or "Aucun")
    win:rect(st.sx + 28, y + 40, st.sw - 56, 1, pal.line)
    settingsRow(win, st, pal, y + 40, "Batterie", math.floor(LastSignal.getBattery(win.phone) * 100) .. " %")
    y = y + 92
    -- Fonds d'écran (cliquer pour choisir).
    card(win, st, pal, y, 130)
    win:text("Fond d'écran", st.sx + 28, y + 10, pal.text, UIFont.Small)
    for i, wall in ipairs(st.walls) do
        local tx = st.sx + 28 + (i - 1) * 66
        if s.wallpaper == i then win:rect(tx - 3, y + 33, 54, 92, st.accent) end
        win:img(wall, tx, y + 36, 48, 86)
        win:zone(tx, y + 36, 48, 86, function(w2, n) w2:settings().wallpaper = n end, i)
    end
    y = y + 142
    -- Mode sombre, silencieux, volume.
    card(win, st, pal, y, 132)
    settingsRow(win, st, pal, y, "Mode sombre")
    toggle(win, st, st.sx + st.sw - 28 - st.toggleW, y + 7, s.dark)
    win:zone(st.sx + 14, y, st.sw - 28, 40, function(w2) w2:settings().dark = not w2:settings().dark end)
    win:rect(st.sx + 28, y + 42, st.sw - 56, 1, pal.line)
    settingsRow(win, st, pal, y + 44, "Mode silencieux")
    toggle(win, st, st.sx + st.sw - 28 - st.toggleW, y + 51, s.silent)
    win:zone(st.sx + 14, y + 44, st.sw - 28, 40, function(w2) w2:toggleSilent() end)
    win:rect(st.sx + 28, y + 86, st.sw - 56, 1, pal.line)
    win:text("Volume de la sonnerie", st.sx + 28, y + 92, pal.text, UIFont.Small)
    local barX, barW = st.sx + 28, st.sw - 56
    win:rect(barX, y + 116, barW, 4, pal.line)
    win:rect(barX, y + 116, barW * s.volume, 4, st.accent)
    win:zone(barX, y + 108, barW, 20, function(w2)
        local mx = w2:getMouseX() - barX
        w2:settings().volume = math.max(0, math.min(1, mx / barW))
    end)
    y = y + 144
    -- Éteindre.
    card(win, st, pal, y, 40)
    win:text("Éteindre le téléphone", st.sx + st.sw / 2, y + 11, c(0.85, 0.2, 0.2), UIFont.Small, "center")
    win:zone(st.sx + 14, y, st.sw - 28, 40, function(w2) w2:close() end)
end

local function appSoon(win, st, pal)
    local app = APPS[win.soonApp] or { label = "?", soon = "" }
    local y = header(win, st, pal, app.label)
    win:img(st.icon .. win.soonApp, st.sx + st.sw / 2 - 40, y + 40, 80, 80)
    win:text("Bientôt disponible", st.sx + st.sw / 2, y + 140, pal.text, UIFont.Medium, "center")
    local lines = win:wrap(app.soon, UIFont.Small, st.sw - 60)
    for i, l in ipairs(lines) do
        win:text(l, st.sx + st.sw / 2, y + 168 + (i - 1) * 18, pal.sub, UIFont.Small, "center")
    end
end

-- ---------- Dessin complet ----------
local function makeDraw(st)
    return function(win)
        win:img(st.body, 0, 0, st.width, st.height)
        local dark = win:settings().dark
        local pal = palette(win, st)
        local app = win.app
        if app == "home" then
            if st.name == "iphone" then homeIOS(win, st) else homePixel(win, st) end
        elseif app == "thread" then
            appThread(win, st, pal, dark)
            homeBar(win, st, pal.text)
        else
            win:img(dark and st.bgDark or st.bgLight, st.sx, st.sy, st.sw, st.sh)
            statusBar(win, st, pal.text)
            if app == "messages" then appMessages(win, st, pal)
            elseif app == "contacts" then appContacts(win, st, pal)
            elseif app == "clock" then appClock(win, st, pal)
            elseif app == "lamp" then appLamp(win, st, pal)
            elseif app == "signal" then appSignal(win, st, pal)
            elseif app == "settings" then appSettings(win, st, pal)
            else appSoon(win, st, pal) end
            homeBar(win, st, pal.text)
        end
        cameraCutout(win, st)

        -- Petit message temporaire en bas de l'écran.
        local toast = win:currentToast()
        if toast then
            local w = win:textWidth(toast) + 30
            local tx, ty = st.sx + st.sw / 2 - w / 2, st.sy + st.sh - 140
            win:rect(tx, ty, w, 30, c(0.1, 0.1, 0.1), 0.85)
            win:text(toast, st.sx + st.sw / 2, ty + 7, WHITE, UIFont.Small, "center")
        end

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
