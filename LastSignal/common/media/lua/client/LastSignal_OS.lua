-- Last Signal : les systèmes des ordinateurs (lot 11).
-- Six systèmes : Windows 3.1, Système 7 et Linux (1993), Windows, macOS et Linux (2026),
-- plus Bastion OS (la console d'AmeriGlobe, dans les locaux techniques).
-- Ce fichier décrit leur allure (couleurs, fenêtres, bureau, démarrage) et prépare chaque machine
-- au premier allumage (système, propriétaire, mot de passe, courrier, archives, virus).
-- Les dessins sont faits ici avec des rectangles et des pictogrammes blancs teintés : aucun logo officiel.
require "LastSignal_Config"

LastSignal.OS = LastSignal.OS or {}
local OS = LastSignal.OS

OS.W, OS.H = 800, 560

local function c(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
OS.c = c
local WHITE, BLACK = c(1, 1, 1), c(0, 0, 0)

-- ---------- Petits outils de dessin ----------
-- Dégradé vertical (bandes horizontales).
function OS.gradient(win, x, y, w, h, top, bottom, steps)
    steps = steps or 24
    local bh = h / steps
    for i = 0, steps - 1 do
        local t = i / math.max(1, steps - 1)
        win:rect(x, y + i * bh, w, bh + 1, c(top.r + (bottom.r - top.r) * t, top.g + (bottom.g - top.g) * t, top.b + (bottom.b - top.b) * t))
    end
end

-- Cadre en relief (style 1993) : clair en haut à gauche, sombre en bas à droite.
function OS.bevel(win, x, y, w, h, face, sunken)
    local light, dark = c(1, 1, 1), c(0.45, 0.45, 0.45)
    if sunken then light, dark = dark, light end
    win:rect(x, y, w, h, face)
    win:rect(x, y, w, 1, light)
    win:rect(x, y, 1, h, light)
    win:rect(x, y + h - 1, w, 1, dark)
    win:rect(x + w - 1, y, 1, h, dark)
end

-- Contour d'un rectangle.
function OS.box(win, x, y, w, h, col, t)
    t = t or 1
    win:rect(x, y, w, t, col)
    win:rect(x, y + h - t, w, t, col)
    win:rect(x, y, t, h, col)
    win:rect(x + w - t, y, t, h, col)
end

-- Pictogramme d'app (image blanche teintée) ; sans image : un carré de la couleur.
function OS.glyph(win, name, x, y, size, col)
    if LastSignal.tex("osg_" .. name) then
        win:imgTint("osg_" .. name, x, y, size, size, col)
    else
        win:rect(x + size * 0.2, y + size * 0.2, size * 0.6, size * 0.6, col)
    end
end

-- Tuile arrondie (2026).
function OS.tile(win, x, y, size, col)
    if LastSignal.tex("os_tile") then
        win:imgTint("os_tile", x, y, size, size, col)
    else
        win:rect(x, y, size, size, col)
    end
end

function OS.dot(win, x, y, size, col)
    if LastSignal.tex("os_dot") then
        win:imgTint("os_dot", x, y, size, size, col)
    else
        win:rect(x, y, size, size, col)
    end
end

-- Un bouton dans le style du système.
function OS.button(win, x, y, w, h, label, fn, arg, primary)
    local th = win.th
    if th.era == 1993 then
        OS.bevel(win, x, y, w, h, th.btn)
        win:text(label, x + w / 2, y + (h - win:fontHeight(th.font)) / 2, th.btnText, th.font, "center")
    else
        OS.tile(win, x, y, h, primary and th.accent or th.btn)
        OS.tile(win, x + w - h, y, h, primary and th.accent or th.btn)
        win:rect(x + h / 2, y, w - h, h, primary and th.accent or th.btn)
        win:text(label, x + w / 2, y + (h - win:fontHeight(th.font)) / 2, primary and WHITE or th.btnText, th.font, "center")
    end
    if fn then win:zone(x, y, w, h, fn, arg) end
end

-- =====================================================================
-- Les systèmes
-- =====================================================================
OS.THEMES = {}

local MONO = UIFont.Code or UIFont.Small

-- ----- Windows 3.1 -----
OS.THEMES.win93 = {
    id = "win93", name = "Windows 3.1", era = 1993, family = "win",
    fg = BLACK, bg = WHITE, dim = c(0.4, 0.4, 0.4), link = c(0, 0, 0.6), accent = c(0, 0, 0.5),
    sel = c(0, 0, 0.5), selText = WHITE, btn = c(0.75, 0.75, 0.75), btnText = BLACK, font = UIFont.Small,
    walls = {
        { label = "Sarcelle", top = c(0, 0.5, 0.5), bottom = c(0, 0.5, 0.5) },
        { label = "Nuit", top = c(0.05, 0.05, 0.35), bottom = c(0.05, 0.05, 0.35) },
        { label = "Briques", top = c(0.55, 0.2, 0.15), bottom = c(0.55, 0.2, 0.15), bricks = true },
    },
}

-- ----- Système 7 -----
OS.THEMES.mac93 = {
    id = "mac93", name = "Syst\195\168me 7", era = 1993, family = "mac",
    fg = BLACK, bg = WHITE, dim = c(0.4, 0.4, 0.4), link = c(0.1, 0.1, 0.7), accent = BLACK,
    sel = BLACK, selText = WHITE, btn = WHITE, btnText = BLACK, font = UIFont.Small,
    walls = {
        { label = "Gris", top = c(0.62, 0.62, 0.66), bottom = c(0.62, 0.62, 0.66) },
        { label = "Bleu-gris", top = c(0.45, 0.5, 0.62), bottom = c(0.45, 0.5, 0.62) },
        { label = "Vert d'eau", top = c(0.4, 0.6, 0.55), bottom = c(0.4, 0.6, 0.55) },
    },
}

-- ----- Linux 1993 (gestionnaire de fenêtres à l'ancienne) -----
OS.THEMES.linux93 = {
    id = "linux93", name = "Linux 0.99", era = 1993, family = "linux",
    fg = c(0.85, 0.85, 0.85), bg = c(0.05, 0.05, 0.05), dim = c(0.55, 0.55, 0.55), link = c(0.4, 0.85, 1),
    accent = c(0.4, 0.85, 1), sel = c(0.4, 0.85, 1), selText = BLACK, btn = c(0.8, 0.8, 0.8), btnText = BLACK, font = MONO,
    walls = {
        { label = "Ardoise", top = c(0.27, 0.32, 0.45), bottom = c(0.27, 0.32, 0.45), weave = true },
        { label = "Noir", top = c(0.08, 0.08, 0.1), bottom = c(0.08, 0.08, 0.1) },
        { label = "Vert", top = c(0.12, 0.3, 0.18), bottom = c(0.12, 0.3, 0.18), weave = true },
    },
}

-- ----- Windows 2026 -----
OS.THEMES.win26 = {
    id = "win26", name = "Windows", era = 2026, family = "win",
    fg = c(0.1, 0.1, 0.12), bg = c(0.98, 0.98, 0.99), dim = c(0.45, 0.45, 0.5), link = c(0, 0.4, 0.8),
    accent = c(0, 0.47, 0.84), sel = c(0.85, 0.92, 1), selText = c(0.1, 0.1, 0.12), btn = c(0.92, 0.92, 0.94),
    btnText = c(0.1, 0.1, 0.12), font = UIFont.Small,
    walls = {
        { label = "Fleur bleue", top = c(0.1, 0.25, 0.6), bottom = c(0.45, 0.65, 0.95) },
        { label = "Coucher", top = c(0.25, 0.15, 0.4), bottom = c(0.95, 0.55, 0.35) },
        { label = "Sombre", top = c(0.06, 0.07, 0.1), bottom = c(0.15, 0.17, 0.25) },
    },
}

-- ----- macOS 2026 -----
OS.THEMES.mac26 = {
    id = "mac26", name = "macOS", era = 2026, family = "mac",
    fg = c(0.1, 0.1, 0.1), bg = c(0.97, 0.97, 0.97), dim = c(0.45, 0.45, 0.47), link = c(0, 0.45, 0.9),
    accent = c(0, 0.48, 1), sel = c(0.85, 0.91, 1), selText = c(0.1, 0.1, 0.1), btn = c(0.9, 0.9, 0.92),
    btnText = c(0.1, 0.1, 0.1), font = UIFont.Small,
    walls = {
        { label = "Dunes", top = c(0.35, 0.25, 0.6), bottom = c(0.95, 0.6, 0.4) },
        { label = "Mer", top = c(0.05, 0.3, 0.5), bottom = c(0.4, 0.8, 0.85) },
        { label = "Graphite", top = c(0.2, 0.2, 0.22), bottom = c(0.4, 0.4, 0.44) },
    },
}

-- ----- Linux 2026 (bureau sombre moderne) -----
OS.THEMES.linux26 = {
    id = "linux26", name = "Linux", era = 2026, family = "linux",
    fg = c(0.92, 0.92, 0.92), bg = c(0.14, 0.14, 0.15), dim = c(0.6, 0.6, 0.62), link = c(0.47, 0.68, 1),
    accent = c(0.21, 0.52, 0.89), sel = c(0.21, 0.52, 0.89), selText = WHITE, btn = c(0.24, 0.24, 0.26),
    btnText = c(0.92, 0.92, 0.92), font = UIFont.Small,
    walls = {
        { label = "Aurore", top = c(0.1, 0.12, 0.3), bottom = c(0.2, 0.55, 0.55) },
        { label = "Braise", top = c(0.2, 0.05, 0.15), bottom = c(0.85, 0.35, 0.2) },
        { label = "Nuit", top = c(0.05, 0.05, 0.07), bottom = c(0.12, 0.12, 0.16) },
    },
}

-- ----- Bastion OS (locaux AmeriGlobe) -----
OS.THEMES.bastion = {
    id = "bastion", name = "Bastion OS 1.0", era = 1993, family = "bastion",
    fg = BLACK, bg = WHITE, dim = c(0.35, 0.35, 0.35), link = c(0.1, 0.1, 0.7), accent = c(0.12, 0.2, 0.45),
    sel = c(0.12, 0.2, 0.45), selText = WHITE, btn = c(0.78, 0.78, 0.76), btnText = BLACK, font = UIFont.Small,
    walls = { { label = "Bastion", top = c(0.18, 0.42, 0.45), bottom = c(0.18, 0.42, 0.45) } },
}

function OS.theme(id)
    return OS.THEMES[id] or OS.THEMES.win93
end

-- Le nom affiché d'un système, version française sur Project France.
function OS.label(id)
    return OS.theme(id).name
end

-- =====================================================================
-- Le fond d'écran
-- =====================================================================
function OS.drawWall(win)
    local th, W, H = win.th, OS.W, OS.H
    local idx = math.max(1, math.min(#th.walls, win.md.lsWall or 1))
    local wall = th.walls[idx]
    OS.gradient(win, 0, 0, W, H, wall.top, wall.bottom, wall.top == wall.bottom and 1 or 32)
    if wall.bricks then
        local mortar = c(0.7, 0.65, 0.6, 0.35)
        for row = 0, H / 16 do
            win:rect(0, row * 16, W, 1, mortar)
            local off = (row % 2) * 16
            for col = 0, W / 32 do win:rect(col * 32 + off, row * 16, 1, 16, mortar) end
        end
    elseif wall.weave then
        local line = c(1, 1, 1, 0.06)
        for i = 0, W / 8 do win:rect(i * 8, 0, 1, H, line) end
        for i = 0, H / 8 do win:rect(0, i * 8, W, 1, line) end
    elseif th.era == 2026 and idx < 3 then
        -- Une grande forme douce au milieu (dessin original).
        local glow = c(1, 1, 1, 0.08)
        for i = 1, 6 do
            local s = 120 + i * 40
            OS.dot(win, W * 0.62 - s / 2, H * 0.45 - s / 2, s, glow)
        end
    end
end

-- =====================================================================
-- Les fenêtres : chaque système dessine son cadre et renvoie la zone de contenu.
-- =====================================================================
local function closeApp(win) win:closeApp() end

local FRAMES = {}

FRAMES.win = function(win, title)
    local th = win.th
    if th.era == 1993 then
        local x, y, w, h = 14, 10, OS.W - 28, OS.H - 20
        OS.bevel(win, x, y, w, h, th.btn)
        OS.box(win, x + 3, y + 3, w - 6, h - 6, c(0.75, 0.75, 0.75), 1)
        win:rect(x + 4, y + 4, w - 8, 20, th.accent)
        win:text(title, x + w / 2, y + 6, WHITE, UIFont.Small, "center")
        -- Case du menu système (à gauche) : ferme la fenêtre.
        OS.bevel(win, x + 4, y + 4, 20, 20, th.btn)
        win:rect(x + 8, y + 13, 12, 3, BLACK)
        win:zone(x + 4, y + 4, 20, 20, closeApp)
        -- Boutons réduire / agrandir (décor).
        for i = 1, 2 do
            local bx = x + w - 4 - i * 20
            OS.bevel(win, bx, y + 4, 20, 20, th.btn)
            win:rect(bx + 7, y + (i == 1 and 10 or 14), 6, 3, BLACK)
        end
        -- Barre de menus.
        win:rect(x + 4, y + 24, w - 8, 20, WHITE)
        win:text("Fichier   \195\137dition   Aide", x + 10, y + 26, BLACK, UIFont.Small)
        win:rect(x + 4, y + 44, w - 8, 1, BLACK)
        return { x = x + 6, y = y + 46, w = w - 12, h = h - 52 }
    end
    -- 2026 : fenêtre claire, barre de titre et boutons à droite, barre des tâches en bas.
    local x, y, w, h = 30, 18, OS.W - 60, OS.H - 18 - 64
    win:rect(x + 3, y + 4, w, h, c(0, 0, 0, 0.25))
    win:rect(x, y, w, h, c(0.95, 0.95, 0.97))
    OS.box(win, x, y, w, h, c(0.78, 0.78, 0.82))
    win:text(title, x + 14, y + 8, th.fg, UIFont.Small)
    win:rect(x + w - 118, y + 15, 10, 1, th.fg)
    OS.box(win, x + w - 80, y + 10, 10, 10, th.fg)
    win:rect(x + w - 46, y, 46, 30, c(0.9, 0.2, 0.15))
    win:text("X", x + w - 23, y + 7, WHITE, UIFont.Small, "center")
    win:zone(x + w - 46, y, 46, 30, closeApp)
    win:rect(x + 1, y + 30, w - 2, h - 31, th.bg)
    return { x = x + 8, y = y + 34, w = w - 16, h = h - 40 }
end

FRAMES.mac = function(win, title)
    local th = win.th
    if th.era == 1993 then
        local x, y, w, h = 24, 32, OS.W - 48, OS.H - 46
        win:rect(x + 2, y + 2, w, h, BLACK)
        win:rect(x, y, w, h, WHITE)
        OS.box(win, x, y, w, h, BLACK)
        -- Barre de titre rayée.
        for i = 0, 5 do win:rect(x + 2, y + 4 + i * 2, w - 4, 1, BLACK) end
        local tw = win:textWidth(title, UIFont.Small) + 16
        win:rect(x + w / 2 - tw / 2, y + 1, tw, 18, WHITE)
        win:text(title, x + w / 2, y + 2, BLACK, UIFont.Small, "center")
        -- Case de fermeture (à gauche).
        win:rect(x + 8, y + 3, 13, 13, WHITE)
        OS.box(win, x + 8, y + 3, 13, 13, BLACK)
        win:zone(x + 4, y, 22, 20, closeApp)
        win:rect(x, y + 19, w, 1, BLACK)
        return { x = x + 4, y = y + 22, w = w - 8, h = h - 26 }
    end
    local x, y, w, h = 40, 38, OS.W - 80, OS.H - 38 - 80
    win:rect(x + 2, y + 6, w, h, c(0, 0, 0, 0.3))
    win:rect(x, y, w, h, c(0.93, 0.93, 0.94))
    OS.box(win, x, y, w, h, c(0.72, 0.72, 0.74))
    local cols = { c(1, 0.37, 0.34), c(1, 0.74, 0.18), c(0.16, 0.78, 0.25) }
    for i, col in ipairs(cols) do OS.dot(win, x + 10 + (i - 1) * 20, y + 9, 13, col) end
    win:zone(x + 6, y + 4, 22, 22, closeApp)
    win:text(title, x + w / 2, y + 7, th.fg, UIFont.Small, "center")
    win:rect(x + 1, y + 30, w - 2, h - 31, th.bg)
    return { x = x + 10, y = y + 34, w = w - 20, h = h - 40 }
end

FRAMES.linux = function(win, title)
    local th = win.th
    if th.era == 1993 then
        local x, y, w, h = 16, 14, OS.W - 32, OS.H - 28
        win:rect(x, y, w, h, BLACK)
        win:rect(x + 2, y + 2, w - 4, 18, c(0.82, 0.82, 0.82))
        win:text(title, x + 26, y + 3, BLACK, UIFont.Small)
        win:rect(x + 6, y + 5, 12, 12, c(0.82, 0.82, 0.82))
        OS.box(win, x + 6, y + 5, 12, 12, BLACK)
        win:zone(x + 2, y + 2, 22, 18, closeApp)
        win:text("[X]", x + w - 8, y + 3, BLACK, UIFont.Small, "right")
        win:zone(x + w - 40, y + 2, 38, 18, closeApp)
        win:rect(x + 2, y + 20, w - 4, h - 22, th.bg)
        return { x = x + 6, y = y + 22, w = w - 12, h = h - 26 }
    end
    local x, y, w, h = 76, 40, OS.W - 96, OS.H - 56
    win:rect(x + 2, y + 6, w, h, c(0, 0, 0, 0.35))
    win:rect(x, y, w, h, th.bg)
    win:rect(x, y, w, 36, c(0.19, 0.19, 0.2))
    win:text(title, x + w / 2, y + 10, th.fg, UIFont.Small, "center")
    OS.dot(win, x + w - 30, y + 9, 18, c(0.3, 0.3, 0.32))
    win:text("x", x + w - 21, y + 9, th.fg, UIFont.Small, "center")
    win:zone(x + w - 36, y + 4, 30, 28, closeApp)
    return { x = x + 10, y = y + 42, w = w - 20, h = h - 48 }
end

FRAMES.bastion = function(win, title)
    local x, y, w, h = 8, 30, OS.W - 16, OS.H - 38
    local th = win.th
    win:rect(x, y, w, h, th.btn)
    win:rect(x, y, w, 22, th.accent)
    win:text(title, x + 8, y + 2, WHITE, UIFont.Small)
    win:text("[X]", x + w - 8, y + 2, WHITE, UIFont.Small, "right")
    win:zone(x + w - 42, y, 42, 22, closeApp)
    return { x = x + 6, y = y + 26, w = w - 12, h = h - 30 }
end

function OS.frame(win, title)
    return (FRAMES[win.th.family] or FRAMES.bastion)(win, title)
end

-- =====================================================================
-- Les barres du système (menus, barre des tâches, dock)
-- =====================================================================
function OS.drawChrome(win, apps)
    local th, W, H = win.th, OS.W, OS.H
    local clock = LastSignal.clockText()
    local status = win:statusText()
    if th.id == "mac93" then
        win:rect(0, 0, W, 20, WHITE)
        win:rect(0, 20, W, 1, BLACK)
        OS.glyph(win, "star", 12, 2, 16, BLACK)
        win:text("Fichier   \195\137dition   Pr\195\169sentation   Sp\195\169cial", 40, 2, BLACK, UIFont.Small)
        win:text(status .. "   " .. clock, W - 12, 2, BLACK, UIFont.Small, "right")
    elseif th.id == "win26" then
        win:rect(0, H - 46, W, 46, c(0.93, 0.94, 0.96, 0.94))
        win:rect(0, H - 46, W, 1, c(0.8, 0.8, 0.84))
        local pinned = win:pinned(apps, 7)
        local total = (#pinned + 1) * 40
        local x0 = W / 2 - total / 2
        OS.glyph(win, "start", x0 + 8, H - 37, 26, c(0, 0.47, 0.84))
        win:zone(x0, H - 44, 40, 42, function(w2) w2:closeApp() end)
        for i, app in ipairs(pinned) do
            local x = x0 + i * 40
            OS.glyph(win, app.icon, x + 8, H - 37, 26, app.color)
            if win.app == app.id then win:rect(x + 14, H - 6, 12, 3, th.accent) end
            win:zone(x, H - 44, 40, 42, function(w2, id) w2:openApp(id) end, app.id)
        end
        win:text(clock, W - 14, H - 40, th.fg, UIFont.Small, "right")
        win:text(status, W - 14, H - 24, th.dim, UIFont.Small, "right")
    elseif th.id == "mac26" then
        win:rect(0, 0, W, 24, c(1, 1, 1, 0.55))
        win:text("Finder    Fichier    \195\137dition    Pr\195\169sentation    Fen\195\170tre    Aide", 18, 4, c(0.1, 0.1, 0.1), UIFont.Small)
        win:text(status .. "    " .. LastSignal.dateText() .. "  " .. clock, W - 12, 4, c(0.1, 0.1, 0.1), UIFont.Small, "right")
        local dock = win:pinned(apps, 9)
        local dw = #dock * 50 + 16
        local dx = W / 2 - dw / 2
        win:rect(dx, H - 66, dw, 58, c(1, 1, 1, 0.35))
        OS.box(win, dx, H - 66, dw, 58, c(1, 1, 1, 0.5))
        for i, app in ipairs(dock) do
            local x = dx + 8 + (i - 1) * 50
            OS.tile(win, x + 3, H - 60, 44, app.color)
            OS.glyph(win, app.icon, x + 11, H - 52, 28, WHITE)
            if win.app == app.id then OS.dot(win, x + 22, H - 13, 5, c(0.1, 0.1, 0.1)) end
            win:zone(x, H - 62, 50, 54, function(w2, id) w2:openApp(id) end, app.id)
        end
    elseif th.id == "linux26" then
        win:rect(0, 0, W, 26, c(0.05, 0.05, 0.05))
        win:text("Activit\195\169s", 12, 5, WHITE, UIFont.Small)
        win:zone(0, 0, 90, 26, function(w2) w2:closeApp() end)
        win:text(LastSignal.dateText() .. "  " .. clock, W / 2, 5, WHITE, UIFont.Small, "center")
        win:text(status, W - 12, 5, WHITE, UIFont.Small, "right")
        local dock = win:pinned(apps, 8)
        win:rect(0, 26, 64, H - 26, c(0.1, 0.1, 0.11, 0.85))
        for i, app in ipairs(dock) do
            local y = 34 + (i - 1) * 56
            OS.tile(win, 10, y, 44, app.color)
            OS.glyph(win, app.icon, 18, y + 8, 28, WHITE)
            if win.app == app.id then win:rect(2, y + 16, 4, 12, WHITE) end
            win:zone(4, y, 56, 50, function(w2, id) w2:openApp(id) end, app.id)
        end
    elseif th.id == "bastion" then
        win:rect(4, 4, W - 8, 22, th.btn)
        win:text("Bastion OS 1.0", 12, 6, BLACK, UIFont.Small)
        win:text(clock .. "   " .. status, W - 12, 6, BLACK, UIFont.Small, "right")
    end
end

-- =====================================================================
-- Le bureau : les icônes des apps, rangées à la façon de chaque système
-- =====================================================================
local function label1993(win, text, cx, y, onDesk)
    local w = win:textWidth(text, UIFont.Small) + 6
    if onDesk then win:rect(cx - w / 2, y, w, 16, WHITE) end
    win:text(text, cx, y, BLACK, UIFont.Small, "center")
end

local function iconGrid(win, apps, x0, y0, cols, cellW, cellH, drawIcon)
    for i, app in ipairs(apps) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        local x, y = x0 + col * cellW, y0 + row * cellH
        drawIcon(app, x, y)
        win:zone(x, y, cellW, cellH, function(w2, id) w2:openApp(id) end, app.id)
    end
end

function OS.drawDesktop(win, apps)
    local th, W, H = win.th, OS.W, OS.H
    if th.id == "win93" then
        -- Le Gestionnaire de programmes, avec un groupe "Last Signal".
        local x, y, w, h = 30, 20, W - 60, H - 110
        OS.bevel(win, x, y, w, h, th.btn)
        win:rect(x + 4, y + 4, w - 8, 20, th.accent)
        win:text("Gestionnaire de programmes", x + w / 2, y + 6, WHITE, UIFont.Small, "center")
        win:rect(x + 4, y + 24, w - 8, 20, WHITE)
        win:text("Fichier   Options   Fen\195\170tre   Aide", x + 10, y + 26, BLACK, UIFont.Small)
        local gx, gy, gw, gh = x + 12, y + 52, w - 24, h - 62
        win:rect(gx, gy, gw, gh, WHITE)
        OS.box(win, gx, gy, gw, gh, BLACK)
        win:rect(gx, gy, gw, 18, c(0.4, 0.4, 0.75))
        win:text("Last Signal", gx + gw / 2, gy + 1, WHITE, UIFont.Small, "center")
        iconGrid(win, apps, gx + 10, gy + 26, 7, (gw - 20) / 7, 78, function(app, ix, iy)
            local cw = (gw - 20) / 7
            OS.glyph(win, app.icon, ix + cw / 2 - 16, iy + 4, 32, app.color)
            label1993(win, win:ellipsis(app.label, UIFont.Small, cw - 4), ix + cw / 2, iy + 42, false)
        end)
        -- Groupes réduits (décor), en bas du bureau.
        for i, name in ipairs({ "Accessoires", "Jeux", "D\195\169marrage" }) do
            local ix = 40 + (i - 1) * 110
            OS.bevel(win, ix + 30, H - 80, 36, 28, th.btn)
            win:rect(ix + 36, H - 74, 24, 4, c(0.4, 0.4, 0.75))
            label1993(win, name, ix + 48, H - 46, true)
        end
    elseif th.id == "mac93" then
        -- Icônes sur le bureau, en colonnes depuis la droite (comme le Finder).
        local cols = 4
        iconGrid(win, apps, W - 30 - cols * 92, 34, cols, 92, 70, function(app, ix, iy)
            OS.glyph(win, app.icon, ix + 30, iy + 2, 32, BLACK)
            label1993(win, win:ellipsis(app.label, UIFont.Small, 88), ix + 46, iy + 40, true)
        end)
        label1993(win, "Disque dur", 60, 76, true)
        OS.glyph(win, "disc", 44, 36, 32, BLACK)
    elseif th.id == "linux93" then
        -- Un menu de commandes dans une fenêtre "xterm".
        local x, y, w, h = 30, 26, 470, 46 + math.ceil(#apps / 2) * 22
        win:rect(x, y, w, h, BLACK)
        win:rect(x + 2, y + 2, w - 4, 18, c(0.82, 0.82, 0.82))
        win:text("xterm : applications", x + 8, y + 3, BLACK, UIFont.Small)
        win:rect(x + 2, y + 20, w - 4, h - 22, c(0.05, 0.05, 0.05))
        win:text(win.md.lsOwner and (win.md.lsOwner.user .. "@knox:~$ ls /usr/local/bin") or "$ ls", x + 10, y + 24, th.fg, MONO)
        for i, app in ipairs(apps) do
            local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
            local ix, iy = x + 14 + col * 226, y + 46 + row * 22
            win:text("> " .. app.label, ix, iy, th.link, MONO)
            win:zone(ix, iy, 220, 20, function(w2, id) w2:openApp(id) end, app.id)
        end
        -- L'horloge (petite fenêtre en haut à droite).
        win:rect(W - 190, 26, 160, 70, BLACK)
        win:rect(W - 188, 28, 156, 16, c(0.82, 0.82, 0.82))
        win:text("xclock", W - 182, 28, BLACK, UIFont.Small)
        win:rect(W - 188, 44, 156, 50, WHITE)
        win:text(LastSignal.clockText(), W - 110, 52, BLACK, UIFont.Large, "center")
    elseif th.id == "win26" then
        iconGrid(win, apps, 18, 14, 8, 94, 84, function(app, ix, iy)
            OS.tile(win, ix + 25, iy + 4, 44, app.color)
            OS.glyph(win, app.icon, ix + 33, iy + 12, 28, WHITE)
            win:text(win:ellipsis(app.label, UIFont.Small, 90), ix + 47, iy + 52, c(0, 0, 0, 0.6), UIFont.Small, "center")
            win:text(win:ellipsis(app.label, UIFont.Small, 90), ix + 46, iy + 51, WHITE, UIFont.Small, "center")
        end)
    elseif th.id == "mac26" then
        -- Le tableau des apps (comme le lanceur), au-dessus du dock.
        iconGrid(win, apps, 70, 44, 7, 95, 88, function(app, ix, iy)
            OS.tile(win, ix + 22, iy + 2, 52, app.color)
            OS.glyph(win, app.icon, ix + 32, iy + 12, 32, WHITE)
            win:text(win:ellipsis(app.label, UIFont.Small, 92), ix + 48, iy + 60, WHITE, UIFont.Small, "center")
        end)
    elseif th.id == "linux26" then
        win:text("Applications", 84 + (W - 84) / 2, 40, WHITE, UIFont.Medium, "center")
        iconGrid(win, apps, 96, 72, 7, 96, 90, function(app, ix, iy)
            OS.tile(win, ix + 22, iy + 2, 52, app.color)
            OS.glyph(win, app.icon, ix + 32, iy + 12, 32, WHITE)
            win:text(win:ellipsis(app.label, UIFont.Small, 92), ix + 48, iy + 60, WHITE, UIFont.Small, "center")
        end)
    else
        -- Bastion OS : la grille d'origine.
        iconGrid(win, apps, 46, 40, 5, 150, 82, function(app, ix, iy)
            if app.tex and LastSignal.tex(app.tex) then
                win:img(app.tex, ix + 14, iy, 40, 40)
            else
                OS.bevel(win, ix + 10, iy, 48, 40, th.btn)
                OS.glyph(win, app.icon, ix + 18, iy + 4, 32, th.accent)
            end
            win:text(app.label, ix + 34, iy + 46, WHITE, UIFont.Small, "center")
        end)
        win:text("Un clic suffit pour ouvrir un programme.", W - 20, H - 26, WHITE, UIFont.Small, "right")
    end
end

-- =====================================================================
-- Démarrage : un écran propre à chaque système (2,5 secondes ; 4 au premier allumage)
-- =====================================================================
local BOOT = {}

local function bootLines(win, lines, t, col, font)
    font = font or MONO
    local shown = math.min(#lines, math.floor(t * #lines) + 1)
    for i = 1, shown do win:text(lines[i], 20, 16 + (i - 1) * 18, col, font) end
end

BOOT.win93 = function(win, t)
    win:rect(0, 0, OS.W, OS.H, BLACK)
    if t < 0.6 then
        local kb = math.floor(math.min(1, t / 0.4) * 4096)
        bootLines(win, { "BIOS (C) 1992", "Processeur 486DX 33 MHz", "M\195\169moire : " .. kb .. " Ko", "",
            "D\195\169marrage de MS-DOS...", "C:\\> win" }, t / 0.6, c(0.75, 0.75, 0.75))
    else
        win:rect(0, 0, OS.W, OS.H, c(0, 0, 0.5))
        win:text("Windows 3.1", OS.W / 2, OS.H / 2 - 30, WHITE, UIFont.Large, "center")
        win:text("Chargement...", OS.W / 2, OS.H / 2 + 10, c(0.8, 0.8, 0.9), UIFont.Small, "center")
    end
end

BOOT.mac93 = function(win, t)
    win:rect(0, 0, OS.W, OS.H, c(0.6, 0.6, 0.6))
    -- Petit ordinateur dessiné (pictogramme original).
    local cx, cy = OS.W / 2, OS.H / 2 - 60
    win:rect(cx - 30, cy - 36, 60, 72, WHITE)
    OS.box(win, cx - 30, cy - 36, 60, 72, BLACK, 2)
    win:rect(cx - 20, cy - 26, 40, 30, c(0.85, 0.85, 0.85))
    OS.box(win, cx - 20, cy - 26, 40, 30, BLACK)
    win:rect(cx - 14, cy + 18, 28, 3, BLACK)
    if t > 0.35 then
        local bx, by = cx - 150, cy + 70
        win:rect(bx, by, 300, 70, WHITE)
        OS.box(win, bx, by, 300, 70, BLACK, 2)
        win:text("Bienvenue sur Macintosh.", cx, by + 12, BLACK, UIFont.Medium, "center")
        win:rect(bx + 40, by + 44, 220, 10, WHITE)
        OS.box(win, bx + 40, by + 44, 220, 10, BLACK)
        win:rect(bx + 41, by + 45, 218 * math.min(1, (t - 0.35) / 0.6), 8, BLACK)
    end
end

BOOT.linux93 = function(win, t)
    win:rect(0, 0, OS.W, OS.H, BLACK)
    bootLines(win, { "LILO boot: linux", "Loading linux.........", "Linux version 0.99.11 (root@knox) #1 1993",
        "Console: 16 couleurs 80x25", "Memory: 7364k/8192k available", "Partition check: hda1 hda2",
        "VFS: Mounted root (ext2 filesystem).", "INIT: version 2.4 booting", "",
        "Welcome to Linux 0.99.11", "", "knox login:" }, t, c(0.8, 0.8, 0.8))
end

local function spinner(win, cx, cy, t, col)
    for i = 0, 5 do
        local a = (t * 8 + i * 0.35) % (2 * math.pi)
        OS.dot(win, cx + math.cos(a) * 18 - 3, cy + math.sin(a) * 18 - 3, 6, c(col.r, col.g, col.b, 1 - i * 0.14))
    end
end

BOOT.win26 = function(win, t)
    win:rect(0, 0, OS.W, OS.H, BLACK)
    spinner(win, OS.W / 2, OS.H / 2 + 60, t, WHITE)
    if t > 0.6 then win:text("Bonjour", OS.W / 2, OS.H / 2 - 20, WHITE, UIFont.Large, "center") end
end

BOOT.mac26 = function(win, t)
    win:rect(0, 0, OS.W, OS.H, BLACK)
    OS.glyph(win, "star", OS.W / 2 - 32, OS.H / 2 - 80, 64, WHITE)
    win:rect(OS.W / 2 - 90, OS.H / 2 + 20, 180, 5, c(0.3, 0.3, 0.3))
    win:rect(OS.W / 2 - 90, OS.H / 2 + 20, 180 * math.min(1, t * 1.1), 5, WHITE)
end

BOOT.linux26 = function(win, t)
    OS.gradient(win, 0, 0, OS.W, OS.H, c(0.12, 0.05, 0.16), c(0.05, 0.02, 0.08), 16)
    spinner(win, OS.W / 2, OS.H / 2, t, WHITE)
    win:text("D\195\169marrage...", OS.W / 2, OS.H / 2 + 50, c(0.8, 0.8, 0.85), UIFont.Small, "center")
end

BOOT.bastion = function(win, t)
    win:rect(0, 0, OS.W, OS.H, c(0.02, 0.06, 0.02))
    bootLines(win, { "BASTION OS 1.0", "(C) AMERIGLOBE COMMUNICATIONS 1993", "", "TEST DE LA MEMOIRE ... OK",
        "CARTE RESEAU ... OK", "CHARGEMENT DE LA CONSOLE ..." }, t, c(0.35, 1, 0.45))
end

function OS.drawBoot(win, t)
    (BOOT[win.th.id] or BOOT.bastion)(win, math.max(0, math.min(1, t)))
end

-- =====================================================================
-- Préparer une machine au premier allumage
-- =====================================================================
local NAMES = {
    kentucky = {
        first = { "Linda", "Tom", "Sarah", "Ray", "Dan", "Karen", "Mike", "Susan", "Bill", "Joyce", "Gary", "Debbie", "Paul", "Nancy" },
        last = { "Haskell", "Dawson", "Miller", "Turner", "Brooks", "Fowler", "Reed", "Hale", "Carter", "Price", "Walsh", "Porter" },
    },
    france = {
        first = { "Sylvie", "Jean-Marc", "Nathalie", "Patrick", "Isabelle", "Thierry", "Val\195\169rie", "Christophe", "Martine", "Didier", "Sandrine", "Pascal" },
        last = { "Martin", "Bernard", "Dubois", "Lef\195\168vre", "Moreau", "Laurent", "Girard", "Roux", "Fontaine", "Mercier" },
    },
}

-- Project France ? (option de partie ou carte ; voir LastSignal_France.lua et LastSignal_Sim.lua)
function OS.france()
    if LastSignal.isFrance then
        local ok, res = pcall(LastSignal.isFrance)
        if ok then return res == true end
    end
    return LastSignal.Sim ~= nil and LastSignal.Sim.region() == "france"
end

local function pick(list) return list[ZombRand(#list) + 1] end

-- Le système d'un ordinateur du jeu : tiré au hasard (pas de 2026 avec l'Époque stricte 1993).
function OS.pickWorld(near)
    if near then return "bastion" end
    local strict = LastSignal.option("StrictEra", false) == true
    local roll = ZombRand(100)
    if roll < 55 then return "win93" end
    if roll < 80 then return "mac93" end
    if roll < 90 or strict then return "linux93" end
    local r2 = ZombRand(10)
    if r2 < 5 then return "win26" elseif r2 < 8 then return "mac26" end
    return "linux26"
end

-- Le système de chaque modèle de PC (objets du mod).
OS.MODELS = {
    ["LastSignal.Laptop486"]           = { os = { { "win93", 80 }, { "linux93", 20 } }, laptop = true, hours = 3, label = "Portable 486" },
    ["LastSignal.PowerBook"]           = { os = { { "mac93", 100 } }, laptop = true, hours = 3, label = "PowerBook" },
    ["LastSignal.Laptop2026"]          = { os = { { "win26", 75 }, { "linux26", 25 } }, laptop = true, hours = 12, label = "Portable" },
    ["LastSignal.MacBook"]             = { os = { { "mac26", 100 } }, laptop = true, hours = 15, label = "MacBook" },
    ["LastSignal.DesktopPC486"]        = { os = { { "win93", 80 }, { "linux93", 20 } }, label = "PC 486" },
    ["LastSignal.DesktopCompact"]      = { os = { { "mac93", 100 } }, label = "Macintosh" },
    ["LastSignal.DesktopTower2026"]    = { os = { { "win26", 75 }, { "linux26", 25 } }, label = "PC tour" },
    ["LastSignal.DesktopAllInOne2026"] = { os = { { "mac26", 100 } }, label = "iMac" },
}

function OS.modelOf(item)
    return item and OS.MODELS[item:getFullType()] or nil
end

local function pickWeighted(list)
    local roll = ZombRand(100)
    local acc = 0
    for _, e in ipairs(list) do
        acc = acc + e[2]
        if roll < acc then return e[1] end
    end
    return list[1][1]
end

-- Les mots de passe les plus courants (et un indice, parfois utile).
local PASSWORDS = {
    { "1234", "1, 2, 3, 4..." }, { "0000", "Rien de rien." }, { "motdepasse", "Le mot de passe, tout simplement." },
    { "1993", "L'ann\195\169e en cours." }, { "rex", "Le nom du chien." }, { "soleil", "Ce qui brille en \195\169t\195\169." },
    { "1403", "Comme le coffre." }, { "kentucky", "Mon \195\137tat." },
}

-- Courrier de l'ancien propriétaire. {telco}, {bank}, {money}, {road}, {town} changent selon la carte.
local MAILS = {
    { from = "L.", subj = "Ne rentre pas par le pont", body = "L'arm\195\169e bloque le pont de {road}. Ils disent que c'est pour la grippe. J'ai pris les papiers et le chien, je pars chez ma soeur \195\160 {town}. Le code du coffre est dans l'agenda. Je t'aime. L.", agenda = "Code du coffre : 1403" },
    { from = "{bank}", subj = "Relev\195\169 de juin", body = "Solde de votre compte au 30 juin : 1 243,17 {money}. Merci de votre confiance." },
    { from = "Club de p\195\170che", subj = "Sortie du 10 annul\195\169e", body = "La sortie au lac est report\195\169e \195\160 cause des consignes sanitaires. Pensez \195\160 rapporter les cannes au local." },
    { from = "{telco}", subj = "Votre facture de mobile", body = "Votre forfait de juillet : 39,90 {money}. Le pr\195\169l\195\168vement aura lieu le 15 juillet." },
    { from = "Inconnu", subj = "VOUS AVEZ GAGN\195\137 !!!", body = "F\195\169licitations ! Ouvrez la pi\195\168ce jointe GAGNANT.EXE pour recevoir votre prix. (Ne l'ouvrez pas.)" },
    { from = "Ray Dawson", subj = "Groupe \195\169lectrog\195\168ne", body = "Le g\195\169n\195\169rateur du si\195\168ge tiendra deux jours. Si tu peux, passe au local technique avec un tournevis. Mon num\195\169ro : 555-0118.", learn = "555-0118" },
    { from = "Cabinet du Dr Hale", subj = "R\195\169sultats", body = "Vos analyses sont normales. \195\137vitez l'h\195\180pital cette semaine : nous sommes d\195\169bord\195\169s." },
    { from = "Maman", subj = "Samedi", body = "On f\195\170te l'anniversaire de ton p\195\168re samedi. Apporte la salade de pommes de terre, et ton fr\195\168re si tu le trouves." },
    { from = "Bob", subj = "Fr\195\169quences", body = "Si les t\195\169l\195\169phones l\195\162chent, \195\169coute le 91.2. Mon r\195\169pondeur : 555-0193. Je garde un oeil sur les ondes.", learn = "555-0193" },
    { from = "Mairie", subj = "Coupures d'eau", body = "Des coupures d'eau et d'\195\169lectricit\195\169 sont \195\160 pr\195\169voir dans les jours qui viennent. Faites des r\195\169serves." },
    { from = "Linda", subj = "Mon r\195\169pondeur", body = "Si tu as besoin, mon r\195\169pondeur marche encore : 555-0142. Je t'y laisse des nouvelles.", learn = "555-0142" },
    { from = "Coll\195\168gue", subj = "Cl\195\169s du camion", body = "J'ai laiss\195\169 les cl\195\169s du camion de livraison sous le pare-soleil. Le plein est fait." },
}

local REGION_WORDS = {
    kentucky = { telco = "AmeriGlobe", bank = "Banque de Louisville", money = "$", road = "la 31", town = "Riverside" },
    france = { telco = "France T\195\169l\195\169com", bank = "Cr\195\169dit des Yvelines", money = "F", road = "la N13", town = "Marly-le-Roi" },
}

function OS.fill(text, region)
    local words = REGION_WORDS[region] or REGION_WORDS.kentucky
    return (string.gsub(text, "{(%w+)}", function(k) return words[k] or k end))
end

-- Archives chiffrées (lettres et rapports de l'histoire). Déchiffrer demande Électricité 2.
OS.ARCHIVES = {
    { id = "cdc", file = "rapport_sante_0707.enc", title = "Rapport sanitaire du 7 juillet",
      text = "Premiers cas dans le comt\195\169 le 4 juillet. Transmission par morsure confirm\195\169e. Les malades deviennent violents apr\195\168s une forte fi\195\168vre. Recommandation : bouclage total de la zone." },
    { id = "army", file = "note_armee_0709.enc", title = "Note de l'arm\195\169e du 9 juillet",
      text = "Op\195\169ration Cl\195\180ture : les ponts sont ferm\195\169s. Les communications civiles seront coup\195\169es au jour 4 pour \195\169viter la panique. Les relais seront laiss\195\169s en l'\195\169tat." },
    { id = "lab", file = "labo_photos.enc", title = "Photos du laboratoire",
      text = "Des photos floues d'un laboratoire. Une \195\169tiquette dit : \194\171 \195\169chantillon 12, ne pas ouvrir hors de la salle B \194\187. Une autre photo montre une carte avec trois croix au sud de la ville." },
    { id = "net", file = "plan_reseau.enc", title = "Plan du r\195\169seau t\195\169l\195\169phonique",
      text = "Le si\195\168ge peut relayer tout le r\195\169seau s'il a du courant. Relais de secours : les grands relais. Chaque local technique couvre environ 450 m une fois r\195\169par\195\169 (tournevis, ferraille \195\169lectronique, courant)." },
}

-- Agenda de l'ancien propriétaire (souvenirs d'avant).
local AGENDA = {
    "Lun. 5 : dentiste 9 h", "Mar. 6 : appeler le garage", "Mer. 7 : r\195\169union au bureau 14 h",
    "Jeu. 8 : courses pour samedi", "Ven. 9 : r\195\169cup\195\169rer les enfants \195\160 16 h", "Sam. 10 : sortie p\195\170che (annul\195\169e)",
    "Dim. 11 : anniversaire de papa",
}

-- Prépare les données d'une machine (une seule fois). kind = "world" (PC du jeu) ou "item" (objet du mod).
-- Renvoie true si c'est le premier allumage.
function OS.setup(md, opts)
    if md.lsOS then return false end
    opts = opts or {}
    local region = OS.france() and "france" or "kentucky"
    if opts.model then
        md.lsOS = pickWeighted(opts.model.os)
    else
        md.lsOS = OS.pickWorld(opts.bastion)
    end
    md.lsWall = 1
    md.lsRegion = region
    if md.lsOS == "bastion" then return true end
    local names = NAMES[region]
    local first, last = pick(names.first), pick(names.last)
    md.lsOwner = { name = first .. " " .. last, user = string.lower((string.gsub(first, "[^%a]", ""))) }
    -- Mot de passe : 35 % des PC du jeu, 25 % des objets (jamais pour le kit de test).
    local lockChance = opts.kit and 0 or (opts.model and 25 or 35)
    if ZombRand(100) < lockChance then
        local p = pick(PASSWORDS)
        md.lsPass = p[1]
        md.lsHint = p[2]
        if ZombRand(100) < 30 then
            md.lsPass = string.lower((string.gsub(first, "[^%a]", "")))
            md.lsHint = "Mon pr\195\169nom."
        end
        if md.lsPass == "kentucky" and region == "france" then md.lsPass = "yvelines" ; md.lsHint = "Mon d\195\169partement." end
    end
    -- Courrier (3 à 5 messages, du plus récent au plus ancien).
    md.lsMail = {}
    local order = {}
    for i = 1, #MAILS do order[i] = i end
    for i = #order, 2, -1 do
        local j = ZombRand(i) + 1
        order[i], order[j] = order[j], order[i]
    end
    for k = 1, math.min(#MAILS, 3 + ZombRand(3)) do
        local i = order[k]
        do
            local m = MAILS[i]
            table.insert(md.lsMail, { from = OS.fill(m.from, region), subj = OS.fill(m.subj, region),
                body = OS.fill(m.body, region), date = "0" .. (2 + ZombRand(7)) .. "/07/93", learn = m.learn, agenda = m.agenda })
        end
    end
    -- Archives chiffrées (une fois sur deux).
    md.lsArch = {}
    if ZombRand(100) < 50 then
        local a = OS.ARCHIVES[ZombRand(#OS.ARCHIVES) + 1]
        table.insert(md.lsArch, { id = a.id, enc = true })
        local b = OS.ARCHIVES[ZombRand(#OS.ARCHIVES) + 1]
        if b.id ~= a.id and ZombRand(100) < 50 then table.insert(md.lsArch, { id = b.id, enc = true }) end
    end
    -- Agenda de l'ancien propriétaire.
    md.lsAgenda = {}
    for i = 1, #AGENDA do if ZombRand(100) < 50 then table.insert(md.lsAgenda, AGENDA[i]) end end
    for _, m in ipairs(md.lsMail) do if m.agenda then table.insert(md.lsAgenda, m.agenda) end end
    -- Virus : un PC sur dix (jamais sur le kit de test).
    if not opts.kit and ZombRand(100) < 10 then md.lsVirus = ZombRand(2) == 0 and "popup" or "cascade" end
    return true
end

function OS.archive(id)
    for _, a in ipairs(OS.ARCHIVES) do if a.id == id then return a end end
    return nil
end
