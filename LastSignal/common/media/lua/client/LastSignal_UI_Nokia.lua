-- Last Signal : l'interface du Nokia 2110 (écran vert, menus en liste, clavier).
-- Navigation comme sur le vrai : touche de gauche = Choisir, touche de droite = Retour,
-- 2 et 8 = monter / descendre, 5 = valider, les chiffres = accès direct dans le menu.
require "LastSignal_PhoneUI"

local INK    = { r = 0.10, g = 0.16, b = 0.06 }   -- texte de l'écran
local SCREEN = { r = 0.62, g = 0.75, b = 0.42 }   -- vert de l'écran
local WHITE  = { r = 1, g = 1, b = 1 }

-- Zone d'affichage à l'intérieur de l'écran vert (coordonnées de la fenêtre).
local SX, SY, SW, SH = 32, 116, 186, 164
local LINE = 21

-- Positions des touches dessinées sur l'image nokia_body.png
local SOFT_L = { x = 55, y = 306, w = 64, h = 26 }
local SOFT_R = { x = 131, y = 306, w = 64, h = 26 }
local KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#" }
local KEY_W, KEY_H, KEY_GAP, KEY_X, KEY_Y = 61.3, 30, 9, 24, 350

local MENU = {
    { label = "Messages", app = "messages" },
    { label = "Noms",     app = "contacts" },
    { label = "Horloge",  app = "clock" },
    { label = "Lampe",    app = "lamp" },
    { label = "Signal",   app = "signal" },
    { label = "Appeler",  app = "n_call" },
    { label = "Journal",  app = "n_log" },
    { label = "Position", app = "n_pos" },
    { label = "Serpent",  app = "snake" },
    { label = "Livres audio", app = "n_books" },
    { label = "Minuteur", app = "n_timer" },
    { label = "SOS",      app = "n_sos" },
    { label = "R\195\169glages", app = "settings" },
    { label = "\195\137teindre", app = "off" },
}

local Nokia = { width = 250, height = 640 }
LastSignal.UI.nokia = Nokia
-- Apps ajoutées par d'autres fichiers (LastSignal_Nokia2.lua) : Nokia.apps.x = { draw, left, key }
Nokia.apps = Nokia.apps or {}

-- ---------- Petits outils ----------
local function line(win, str, n, align)
    local y = SY + 4 + n * LINE
    if align == "center" then
        win:text(str, SX + SW / 2, y, INK, UIFont.Medium, "center")
    else
        win:text(str, SX + 4, y, INK, UIFont.Medium)
    end
end

-- Ligne sélectionnée : fond foncé, texte vert (comme l'écran inversé du Nokia).
local function selectedLine(win, str, n)
    local y = SY + 4 + n * LINE
    win:rect(SX, y - 1, SW, LINE, INK)
    win:text(str, SX + 4, y, SCREEN, UIFont.Medium)
end

local function softLabels(win, left, right)
    local y = SY + SH - LINE
    if left then win:text(left, SX + 4, y, INK, UIFont.Medium) end
    if right then win:text(right, SX + SW - 4, y, INK, UIFont.Medium, "right") end
end

-- Liste avec défilement : 5 lignes visibles sous le titre.
local function list(win, title, items, emptyText)
    line(win, title, 0, "center")
    if #items == 0 then
        line(win, emptyText or "(vide)", 2, "center")
        return
    end
    if win.sel > #items then win.sel = #items end
    local first = math.max(1, math.min(win.sel - 2, #items - 4))
    for i = first, math.min(#items, first + 4) do
        local n = i - first + 1
        if i == win.sel then selectedLine(win, items[i], n) else line(win, items[i], n) end
    end
end

Nokia.line, Nokia.selectedLine, Nokia.softLabels, Nokia.list = line, selectedLine, softLabels, list
Nokia.INK, Nokia.SCREEN, Nokia.SX, Nokia.SY, Nokia.SW, Nokia.SH, Nokia.LINE = INK, SCREEN, SX, SY, SW, SH, LINE

-- Barres verticales (réseau à gauche, batterie à droite), comme sur l'écran du 2110.
local function bars(win, x, count, alignRight)
    for i = 1, 4 do
        local w = 4 + i * 3
        local y = SY + 90 - i * 8
        local bx = alignRight and (x - w) or x
        if i <= count then win:rect(bx, y, w, 5, INK) end
    end
end

-- ---------- Écrans ----------
local function drawHome(win)
    local up = LastSignal.isNetworkUp(win.player)
    bars(win, SX + 2, LastSignal.signalBars(win.player), false)
    bars(win, SX + SW - 2, math.ceil(LastSignal.getBattery(win.phone) * 4), true)
    line(win, up and (LastSignal.networkName(win.player) or "AmeriGlobe") or (LastSignal.noNetworkReason(win.player) or "Pas de r\195\169seau"), 0, "center")
    win:text(LastSignal.clockText(), SX + SW / 2, SY + 40, INK, UIFont.Large, "center")
    local unread = LastSignal.SMS.unreadCount(win.player)
    if unread > 0 then line(win, unread .. " message(s)", 4, "center") end
    local missed = LastSignal.Calls and LastSignal.Calls.missedCount and LastSignal.Calls.missedCount(win.player) or 0
    if missed > 0 then line(win, missed .. " appel(s) manqu\195\169(s)", unread > 0 and 3 or 4, "center") end
    softLabels(win, "Menu", "Noms")
end

local function menuItems()
    local t = {}
    for i, m in ipairs(MENU) do t[i] = i .. " " .. m.label end
    return t
end

local function conversations(win)
    return LastSignal.SMS.conversations(win.player)
end

local function draw(win)
    -- Le corps du téléphone (image) puis l'écran.
    win:img("nokia_body", 0, 0, Nokia.width, Nokia.height)

    local app = win.app
    if app == "home" then
        drawHome(win)
    elseif app == "menu" then
        list(win, "MENU", menuItems())
        softLabels(win, "Choisir", "Retour")
    elseif app == "messages" then
        local items = {}
        for i, c in ipairs(conversations(win)) do
            items[i] = c.label .. (c.unread > 0 and (" (" .. c.unread .. ")") or "")
        end
        list(win, "MESSAGES", items, "Aucun message")
        softLabels(win, #items > 0 and "Lire" or nil, "Retour")
    elseif app == "read" then
        -- Texte de la conversation, du plus ancien au plus récent, en lignes courtes.
        local lines = {}
        for _, m in ipairs(LastSignal.SMS.thread(win.player, win.contact)) do
            table.insert(lines, m.me and "> Moi :" or (LastSignal.SMS.displayName(win.player, m.c) .. " :"))
            for _, l in ipairs(win:wrap(m.x, UIFont.Medium, SW - 8)) do table.insert(lines, l) end
            -- Une position jointe : le Nokia n'a pas de carte, il l'écrit (rue, distance, direction).
            local P = LastSignal.Pos
            if type(m.p) == "table" and m.p.x and P and P.whereText then
                local where = "@ " .. P.placeText(m.p.x, m.p.y) .. ", " .. P.whereText(win.player, m.p.x, m.p.y, m.p.approx)
                for _, l in ipairs(win:wrap(where, UIFont.Medium, SW - 8)) do table.insert(lines, l) end
            end
        end
        local maxFirst = math.max(1, #lines - 5)
        if win.sel > maxFirst then win.sel = maxFirst end
        for i = 0, 5 do
            local l = lines[win.sel + i]
            if l then line(win, l, i) end
        end
        softLabels(win, "R\195\169pondre", "Retour")
    elseif app == "contacts" then
        local names = {}
        for i, ct in ipairs(LastSignal.SMS.contacts(win.player)) do names[i] = ct.name end
        list(win, "NOMS", names)
        softLabels(win, "\195\137crire", "Retour")
    elseif app == "clock" then
        local gt = getGameTime()
        line(win, "HORLOGE", 0, "center")
        win:text(LastSignal.clockText(), SX + SW / 2, SY + 30, INK, UIFont.Large, "center")
        line(win, LastSignal.twoDigits(gt:getDay() + 1) .. "/" .. LastSignal.twoDigits(gt:getMonth() + 1)
            .. "/" .. gt:getYear(), 3, "center")
        line(win, "Jour de survie " .. LastSignal.survivalDays(), 4, "center")
        softLabels(win, nil, "Retour")
    elseif app == "lamp" then
        line(win, "LAMPE", 0, "center")
        line(win, win.phone:isActivated() and "Allum\195\169e" or "\195\137teinte", 2, "center")
        softLabels(win, win.phone:isActivated() and "\195\137teindre" or "Allumer", "Retour")
    elseif app == "signal" then
        line(win, "SIGNAL", 0, "center")
        local b = LastSignal.signalBars(win.player)
        if b > 0 then
            line(win, "R\195\169seau : " .. (LastSignal.networkName(win.player) or "?"), 1)
            line(win, "Force : " .. string.rep("#", b) .. string.rep(".", 4 - b), 2)
        else
            line(win, LastSignal.noNetworkReason(win.player) or "Aucun r\195\169seau", 1)
        end
        -- Relais le plus proche : distance et direction (pour aller le réparer).
        local list = LastSignal.relaysByDistance and LastSignal.relaysByDistance(win.player) or {}
        if list[1] then
            local r, d = list[1].r, list[1].d
            line(win, "Relais :", 3)
            line(win, LastSignal.distanceText(d) .. " " .. LastSignal.direction(win.player:getX(), win.player:getY(), r.x, r.y), 4)
        end
        softLabels(win, nil, "Retour")
    elseif app == "snake" then
        -- Serpent sur l'écran vert : 18 x 10 cases de 10 pixels.
        if not win.snake then win.snake = LastSignal.Snake.new(18, 10) end
        local s = win.snake
        LastSignal.Snake.update(s, win.player)
        local gx, gy = SX + 3, SY + 24
        win:rect(gx - 1, gy - 1, 182, 102, INK, 0.15)
        if s.food then win:rect(gx + s.food.x * 10 + 3, gy + s.food.y * 10 + 3, 4, 4, INK) end
        for _, c in ipairs(s.cells) do win:rect(gx + c.x * 10 + 1, gy + c.y * 10 + 1, 8, 8, INK) end
        line(win, "SERPENT  " .. s.score, 0, "center")
        softLabels(win, s.alive and nil or "Rejouer", "Retour")
    elseif app == "settings" then
        local s = win:settings()
        local num = LastSignal.phoneNumber(win.phone, win.player)
        list(win, "R\195\137GLAGES", { "Silencieux : " .. (s.silent and "oui" or "non"),
            num and ("Mon n\194\176 " .. num) or "Pas de carte SIM",
            "SIM : " .. LastSignal.Sim.stateText(win.phone),
            "Batterie : " .. math.floor(LastSignal.getBattery(win.phone) * 100) .. " %" })
        softLabels(win, "Changer", "Retour")
    elseif Nokia.apps[app] then
        Nokia.apps[app].draw(win)
    end

    local toast = win:currentToast()
    if toast then
        win:rect(SX, SY + SH / 2 - 14, SW, 28, INK)
        win:text(toast, SX + SW / 2, SY + SH / 2 - 10, SCREEN, UIFont.Medium, "center")
    end

    -- Zones cliquables : les deux touches du haut et le clavier.
    win:zone(SOFT_L.x, SOFT_L.y, SOFT_L.w, SOFT_L.h, Nokia.softLeft)
    win:zone(SOFT_R.x, SOFT_R.y, SOFT_R.w, SOFT_R.h, Nokia.softRight)
    for i, key in ipairs(KEYS) do
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        win:zone(KEY_X + col * (KEY_W + KEY_GAP), KEY_Y + row * (KEY_H + KEY_GAP), KEY_W, KEY_H, Nokia.key, key)
    end

    -- Touche enfoncée : petit éclair blanc.
    if win.pressed and getTimestampMs() < (win.pressedUntil or 0) then
        local z = win.pressed
        if z.y >= SOFT_L.y then win:rect(z.x, z.y, z.w, z.h, WHITE, 0.25) end
    end
end
Nokia.draw = draw

-- ---------- Touches ----------
local function openMenuEntry(win, index)
    local entry = MENU[index]
    if not entry then return end
    if entry.app == "off" then win:powerOff() return end
    win:open(entry.app)
end

function Nokia.softLeft(win)
    if win.asking then return LastSignal.Keyboard.nokiaLeft(win) end
    local app = win.app
    if app == "home" then
        win:open("menu")
    elseif app == "menu" then
        openMenuEntry(win, win.sel)
    elseif app == "messages" then
        local conv = conversations(win)[win.sel]
        if conv then
            win.contact = conv.name
            LastSignal.SMS.markRead(win.player, conv.name)
            win:open("read")
            win.sel = 99999 -- on commence en bas (messages les plus récents)
        end
    elseif app == "read" then
        win:writeTo(win.contact)
    elseif app == "contacts" then
        local ct = LastSignal.SMS.contacts(win.player)[win.sel]
        if ct then win:writeTo(ct.number, ct.name) end
    elseif app == "lamp" then
        win:toggleLamp()
    elseif app == "snake" then
        if win.snake and not win.snake.alive then win.snake = LastSignal.Snake.new(18, 10) end
    elseif app == "settings" then
        if win.sel == 1 then win:toggleSilent() end
        -- "Changer" sur mon numéro : je le donne aux joueurs tout proches.
        if win.sel == 2 then LastSignal.SMS.shareNumber(win.player) end
        -- "Changer" sur la ligne SIM : taper le code PIN.
        if win.sel == 3 then LastSignal.Sim.askPin(win) end
    elseif Nokia.apps[app] and Nokia.apps[app].left then
        Nokia.apps[app].left(win)
    end
end

function Nokia.softRight(win)
    if win.asking then return LastSignal.Keyboard.nokiaRight(win) end
    if win.app == "home" then
        win:open("contacts")
    else
        win:back()
    end
end

function Nokia.key(win, key)
    if win.asking then return LastSignal.Keyboard.nokiaKey(win, key) end
    if Nokia.apps[win.app] and Nokia.apps[win.app].key and Nokia.apps[win.app].key(win, key) then return end
    -- Dans le Serpent : 2 = haut, 8 = bas, 4 = gauche, 6 = droite.
    if win.app == "snake" and win.snake then
        local dirs = { ["2"] = "N", ["8"] = "S", ["4"] = "O", ["6"] = "E" }
        if dirs[key] then LastSignal.Snake.turn(win.snake, dirs[key]) return end
    end
    if key == "2" then
        win.sel = math.max(1, win.sel - 1)
    elseif key == "8" then
        win.sel = win.sel + 1
    elseif key == "5" then
        Nokia.softLeft(win)
    elseif key == "*" then
        win:toggleLamp()
    elseif win.app == "menu" and tonumber(key) then
        openMenuEntry(win, tonumber(key))
    end
end
