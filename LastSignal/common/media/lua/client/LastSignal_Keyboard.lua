-- Last Signal : écrire DANS l'écran de l'appareil (fini la petite fenêtre au milieu de l'écran).
-- Une vraie zone de texte du jeu (ISTextEntryBox) est posée dans l'écran :
--   * on tape avec le clavier du PC (accents compris, Entrée = valider) ;
--   * ou on clique sur le clavier dessiné (AZERTY sur iPhone et Pixel, touches à lettres sur le Nokia).
-- L'ordinateur (Bastion OS) affiche une boîte de saisie dans sa propre fenêtre.
require "LastSignal_PhoneUI"
require "LastSignal_Computer"
require "ISUI/ISTextEntryBox"

LastSignal.Keyboard = LastSignal.Keyboard or {}
local K = LastSignal.Keyboard

local function c(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
local BLACK, WHITE = c(0, 0, 0), c(1, 1, 1)

-- =====================================================================
-- Démarrer et finir une saisie
-- =====================================================================
-- opts : title, text (texte de départ), onDone(texte), onCancel(), numeric (pavé de chiffres),
--        chat (barre de message en bas, comme dans Messages), sendLabel, allowEmpty
function K.start(win, opts)
    win.asking = {
        title = opts.title or "", onDone = opts.onDone, onCancel = opts.onCancel,
        numeric = opts.numeric, chat = opts.chat, sendLabel = opts.sendLabel, allowEmpty = opts.allowEmpty,
        page = "abc", shift = false, caps = 0,
    }
    local entry = win.kbEntry
    if not entry then
        entry = ISTextEntryBox:new("", 0, 0, 100, 24)
        entry.font = UIFont.Medium
        entry:initialise()
        entry:instantiate()
        entry.backgroundColor = c(0, 0, 0, 0)
        entry.borderColor = c(0, 0, 0, 0)
        -- Entrée au clavier = valider.
        entry.onCommandEntered = function() K.finish(win, true) end
        -- Échap = annuler.
        entry.onOtherKey = function(_, key)
            if Keyboard and key == Keyboard.KEY_ESCAPE then K.finish(win, false) end
        end
        win:addChild(entry)
        win.kbEntry = entry
    end
    K.setText(win, opts.text or "")
    entry:setVisible(true)
    entry:focus()
end

function K.text(win)
    return win.kbEntry and win.kbEntry:getText() or ""
end

function K.setText(win, text)
    local e = win.kbEntry
    if not e then return end
    e:setText(text)
    LastSignal.call(e, "setCursorPos", string.len(text))
end

function K.hide(win)
    local e = win.kbEntry
    if e then
        LastSignal.call(e, "unfocus")
        e:setVisible(false)
    end
end

-- submit = true : on valide ; false : on annule.
function K.finish(win, submit)
    local a = win.asking
    if not a then return end
    local text = K.text(win)
    K.hide(win)
    win.asking = nil
    if submit then
        if (text ~= "" or a.allowEmpty) and a.onDone then a.onDone(text) end
    elseif a.onCancel then
        a.onCancel()
    end
end

-- Ajoute un caractère (clavier dessiné).
function K.type(win, ch)
    local a = win.asking
    if not a then return end
    if a.page == "abc" and (a.shift or a.caps == 2) then ch = string.upper(ch) end
    if a.shift and a.caps ~= 2 then a.shift = false end
    K.setText(win, K.text(win) .. ch)
    if win.kbEntry then win.kbEntry:focus() end
end

function K.backspace(win)
    local t = K.text(win)
    if string.len(t) > 0 then K.setText(win, string.sub(t, 1, string.len(t) - 1)) end
    if win.kbEntry then win.kbEntry:focus() end
end

-- Place la zone de texte du jeu (coordonnées de la fenêtre) et règle sa police et sa couleur.
function K.place(win, x, y, w, font, col)
    local e = win.kbEntry
    if not e then return end
    local h = win:fontHeight(font) + 6
    if e.font ~= font then
        e.font = font
        LastSignal.call(e, "setFont", font)
    end
    e:setX(x)
    e:setY(y)
    e:setWidth(w)
    e:setHeight(h)
    if e.lsColor ~= col then
        e.lsColor = col
        LastSignal.call(e, "setTextRGBA", col.r, col.g, col.b, 1)
    end
    return h
end

-- Les fenêtres : ouvrir une saisie avec la même forme que l'ancienne boîte (titre, texte de départ, suite).
local function askText(self, title, default, callback, numeric)
    -- Les codes se tapent sur un pavé de chiffres.
    if numeric == nil then
        numeric = string.find(title, "^Code") ~= nil or string.find(title, "^Nouveau code") ~= nil
    end
    K.start(self, { title = title, text = default, onDone = callback, numeric = numeric })
end
LS_Phone.askText = askText
LS_Computer.askText = askText

function LS_Phone:writeTo(contact, label)
    local win = self
    K.start(self, {
        title = "Message \195\160 " .. (label or contact), chat = self.model ~= "nokia", sendLabel = "Envoyer",
        onDone = function(text)
            local ok, reason = LastSignal.SMS.send(win.player, contact, text)
            if ok then win:toast("Message envoy\195\169") else win:toast(reason) end
        end,
    })
end

-- Changer d'écran annule la saisie en cours.
for _, name in ipairs({ "open", "back", "home" }) do
    local original = LS_Phone[name]
    LS_Phone[name] = function(self, ...)
        if self.asking then K.finish(self, false) end
        return original(self, ...)
    end
end

-- Dessin d'une image teintée (les touches sont blanches, on leur donne la couleur du thème).
local function tint(win, name, x, y, w, h, col, alpha)
    local t = LastSignal.tex(name)
    if not t then
        win:rect(x, y, w, h, col, alpha)
        return
    end
    win:drawTextureScaled(t, x, y, w, h, alpha or 1, col.r, col.g, col.b)
end

-- Touche arrondie : deux bouts arrondis et un milieu plein.
local function keyShape(win, x, y, w, h, col, alpha)
    local cap = math.min(w / 2, math.floor(h * 14 / 80 + 0.5))
    tint(win, "kb_capl", x, y, cap, h, col, alpha)
    if w - 2 * cap > 0 then win:rect(x + cap - 1, y, w - 2 * cap + 2, h, col, alpha) end
    tint(win, "kb_capr", x + w - cap, y, cap, h, col, alpha)
end
K.keyShape = keyShape

-- =====================================================================
-- iPhone et Pixel : clavier AZERTY dessiné en bas de l'écran
-- =====================================================================
local ROWS = {
    abc = {
        { "a", "z", "e", "r", "t", "y", "u", "i", "o", "p" },
        { "q", "s", "d", "f", "g", "h", "j", "k", "l", "m" },
        { "SHIFT", "w", "x", "c", "v", "b", "n", "'", "DEL" },
        { "123", "SPACE", "OK" },
    },
    num = {
        { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" },
        { "-", "/", ":", ";", "(", ")", "&", "@", "\"", "+" },
        { "\195\169", "\195\168", "\195\160", "\195\167", ".", ",", "?", "!", "DEL" },
        { "ABC", "SPACE", "OK" },
    },
    pad = {
        { "1", "2", "3" }, { "4", "5", "6" }, { "7", "8", "9" }, { "-", "0", "DEL" },
    },
}
local WIDE = { SHIFT = 1.4, DEL = 1.4, ["123"] = 2.2, ABC = 2.2, SPACE = 4.6, OK = 2.7 }

local THEMES = {
    iphone = {
        light = { bg = c(0.82, 0.83, 0.86), key = c(1, 1, 1), fn = c(0.67, 0.69, 0.73), ink = c(0.05, 0.05, 0.05), shadow = c(0.53, 0.54, 0.57) },
        dark = { bg = c(0.17, 0.17, 0.18), key = c(0.42, 0.42, 0.43), fn = c(0.27, 0.27, 0.28), ink = c(1, 1, 1), shadow = c(0.05, 0.05, 0.05) },
    },
    pixel = {
        light = { bg = c(0.91, 0.93, 0.89), key = c(1, 1, 1), fn = c(0.8, 0.86, 0.78), ink = c(0.12, 0.16, 0.12), shadow = c(0.75, 0.78, 0.73) },
        dark = { bg = c(0.1, 0.12, 0.1), key = c(0.24, 0.27, 0.24), fn = c(0.17, 0.21, 0.18), ink = c(0.92, 0.95, 0.92), shadow = c(0.03, 0.04, 0.03) },
    },
}

-- Champ de saisie arrondi (bord + intérieur), aux couleurs du téléphone.
local FIELDS = {
    iphone = { light = { c(0.78, 0.78, 0.8), c(1, 1, 1) }, dark = { c(0.3, 0.3, 0.32), c(0.11, 0.11, 0.12) } },
    pixel = { light = { c(0.72, 0.78, 0.7), c(0.98, 0.99, 0.97) }, dark = { c(0.27, 0.32, 0.28), c(0.14, 0.16, 0.14) } },
}
function K.field(win, st, x, y, w, h)
    local f = FIELDS[st.name][win:settings().dark and "dark" or "light"]
    keyShape(win, x, y, w, h, f[1])
    keyShape(win, x + 1, y + 1, w - 2, h - 2, f[2])
end

local KB_H = { text = 226, pad = 214 }

-- Haut du clavier (coordonnées de la fenêtre).
function K.keyboardTop(win, st)
    local h = (win.asking and win.asking.numeric) and KB_H.pad or KB_H.text
    return st.sy + st.sh - 22 - h
end

-- Où mettre la barre de message dans une conversation (au-dessus du clavier).
function K.chatBarY(win, st, barH)
    return K.keyboardTop(win, st) - barH - 8
end

local function keyLabel(win, key)
    local a = win.asking
    if key == "SHIFT" then return (a.caps == 2) and "MAJ" or "maj" end
    if key == "DEL" then return "<-" end
    if key == "SPACE" then return "espace" end
    if key == "OK" then return a.sendLabel or "OK" end
    if a.page == "abc" and (a.shift or a.caps == 2) and string.len(key) == 1 then return string.upper(key) end
    return key
end

local function pressKey(win, key)
    local a = win.asking
    if not a then return end
    if key == "SHIFT" then
        -- Un appui : une majuscule ; deux appuis rapides : verrouillage des majuscules.
        local now = getTimestampMs()
        if a.caps == 2 then a.caps, a.shift = 0, false
        elseif a.shift and now - (a.shiftAt or 0) < 400 then a.caps, a.shift = 2, true
        else a.shift = not a.shift end
        a.shiftAt = now
        if win.kbEntry then win.kbEntry:focus() end
    elseif key == "DEL" then K.backspace(win)
    elseif key == "SPACE" then K.type(win, " ")
    elseif key == "OK" then K.finish(win, true)
    elseif key == "123" then a.page = "num" ; if win.kbEntry then win.kbEntry:focus() end
    elseif key == "ABC" then a.page = "abc" ; if win.kbEntry then win.kbEntry:focus() end
    else K.type(win, key) end
end

local function drawKeys(win, st, th, rows, top, accent)
    local pad, gap = 4, 5
    local unitCount = 10
    if rows == ROWS.pad then unitCount = 3 end
    local unit = (st.sw - 2 * pad - (unitCount - 1) * gap) / unitCount
    local keyH = rows == ROWS.pad and 44 or 40
    local y = top + 10
    local pressed = win.pressed and getTimestampMs() < (win.pressedUntil or 0) and win.pressed.kbKey or nil
    for _, row in ipairs(rows) do
        local total = -gap
        for _, key in ipairs(row) do total = total + (WIDE[key] or 1) * unit + gap end
        if rows == ROWS.pad then total = st.sw - 2 * pad end
        local x = st.sx + (st.sw - total) / 2
        for _, key in ipairs(row) do
            local w = (rows == ROWS.pad) and unit or (WIDE[key] or 1) * unit
            local special = WIDE[key] ~= nil or key == "DEL"
            local col = special and th.fn or th.key
            local ink = th.ink
            if key == "OK" then col, ink = accent, WHITE end
            if key == "SHIFT" and (win.asking.shift or win.asking.caps == 2) then col = th.key end
            if pressed == key then col = th.fn end
            keyShape(win, x, y + 1, w, keyH, th.shadow)
            keyShape(win, x, y, w, keyH, col)
            local label = keyLabel(win, key)
            local font = (string.len(label) > 1 and key ~= "\"" and rows ~= ROWS.pad) and UIFont.Small or UIFont.Medium
            win:text(label, x + w / 2, y + (keyH - win:fontHeight(font)) / 2, ink, font, "center")
            win:zone(x, y, w, keyH, pressKey, key)
            win.zones[#win.zones].kbKey = key
            x = x + w + gap
        end
        y = y + keyH + 11
    end
end

function K.drawSmart(win, st)
    local a = win.asking
    local dark = win:settings().dark
    local th = THEMES[st.name][dark and "dark" or "light"]
    local pal = LastSignal.SmartUI.palette(win, st)
    local top = K.keyboardTop(win, st)

    if not a.chat then
        -- Boîte de saisie en haut de l'écran, le reste assombri.
        win:rect(st.sx, st.sy, st.sw, top - st.sy, BLACK, 0.35)
        win:zone(st.sx, st.sy, st.sw, st.sh, function() end) -- bloque les clics sur l'app derrière
        local x, w = st.sx + 14, st.sw - 28
        local lines = win:wrap(a.title, UIFont.Medium, w - 32)
        while #lines > 3 do table.remove(lines) end
        local lineH = win:fontHeight(UIFont.Medium)
        local cardH = 24 + #lines * lineH + 12 + 40 + 14 + 30 + 10
        local y = math.max(st.sy + 56, top - cardH - 16)
        win:img(pal.card, x, y, w, cardH)
        for i, l in ipairs(lines) do
            win:text(l, x + 16, y + 14 + (i - 1) * lineH, pal.text, UIFont.Medium)
        end
        local fy = y + 14 + #lines * lineH + 10
        K.field(win, st, x + 12, fy, w - 24, 40)
        local eh = win:fontHeight(UIFont.Medium) + 6
        K.place(win, x + 24, fy + (40 - eh) / 2, w - 48, UIFont.Medium, pal.text)
        win:zone(x + 12, fy, w - 24, 40, function(w2) if w2.kbEntry then w2.kbEntry:focus() end end)
        local by = fy + 40 + 12
        win:text("Annuler", x + 24, by + 4, st.accent, UIFont.Medium)
        win:zone(x, by - 4, w / 2, 36, function(w2) K.finish(w2, false) end)
        win:text(a.sendLabel or "OK", x + w - 24, by + 4, st.accent, UIFont.Medium, "right")
        win:zone(x + w / 2, by - 4, w / 2, 36, function(w2) K.finish(w2, true) end)
    end

    -- Le clavier.
    win:rect(st.sx, top, st.sw, st.sy + st.sh - top, th.bg)
    win:zone(st.sx, top, st.sw, st.sy + st.sh - top, function() end)
    local rows = a.numeric and ROWS.pad or ROWS[a.page == "num" and "num" or "abc"]
    drawKeys(win, st, th, rows, top, st.accent)
end

-- =====================================================================
-- Nokia : l'écran vert affiche le texte, les touches 2 à 9 donnent les lettres (appuis répétés)
-- =====================================================================
local TAPS = {
    ["1"] = { ".", ",", "?", "!", "'", "-", "1" },
    ["2"] = { "a", "b", "c", "2", "\195\160", "\195\167" },
    ["3"] = { "d", "e", "f", "3", "\195\169", "\195\168" },
    ["4"] = { "g", "h", "i", "4" },
    ["5"] = { "j", "k", "l", "5" },
    ["6"] = { "m", "n", "o", "6" },
    ["7"] = { "p", "q", "r", "s", "7" },
    ["8"] = { "t", "u", "v", "8", "\195\185" },
    ["9"] = { "w", "x", "y", "z", "9" },
    ["0"] = { " ", "0" },
}

function K.nokiaKey(win, key)
    local a = win.asking
    if not a then return end
    if a.numeric or a.page == "num" then
        if key == "*" then K.type(win, a.numeric and "-" or "*")
        elseif key == "#" then if not a.numeric then a.page = "abc" end
        else K.type(win, key) end
        a.lastKey = nil
        return
    end
    if key == "*" then
        -- abc -> Abc -> ABC
        a.caps = (a.caps + 1) % 3
        a.shift = a.caps == 1
        a.lastKey = nil
        return
    end
    if key == "#" then a.page = "num" ; a.lastKey = nil ; return end
    local list = TAPS[key]
    if not list then return end
    local now = getTimestampMs()
    if a.lastKey == key and now - (a.lastAt or 0) < 900 then
        -- Même touche tout de suite : on remplace la lettre par la suivante.
        a.tapIndex = a.tapIndex % #list + 1
        local t = K.text(win)
        local ch = list[a.tapIndex]
        if a.tapUpper then ch = string.upper(ch) end
        K.setText(win, string.sub(t, 1, string.len(t) - 1) .. ch)
    else
        a.tapIndex = 1
        a.tapUpper = a.caps == 2 or a.shift
        local ch = list[1]
        if a.tapUpper then ch = string.upper(ch) end
        K.setText(win, K.text(win) .. ch)
        if a.caps == 1 then a.caps, a.shift = 0, false end
    end
    a.lastKey, a.lastAt = key, now
    if win.kbEntry then win.kbEntry:focus() end
end

function K.nokiaLeft(win) K.finish(win, true) end

function K.nokiaRight(win)
    if K.text(win) == "" then K.finish(win, false) else K.backspace(win) end
    if win.asking then win.asking.lastKey = nil end
end

function K.drawNokia(win)
    local N = LastSignal.UI.nokia
    local a = win.asking
    win:rect(N.SX, N.SY, N.SW, N.SH, N.SCREEN)
    win:text(win:ellipsis(a.title, UIFont.Small, N.SW - 44), N.SX + 4, N.SY + 4, N.INK, UIFont.Small)
    local mode = (a.numeric or a.page == "num") and "123" or (a.caps == 2 and "ABC" or (a.caps == 1 and "Abc" or "abc"))
    win:text(mode, N.SX + N.SW - 4, N.SY + 4, N.INK, UIFont.Small, "right")
    win:rect(N.SX + 2, N.SY + 24, N.SW - 4, 1, N.INK)
    K.place(win, N.SX + 2, N.SY + 34, N.SW - 4, UIFont.Medium, N.INK)
    N.softLabels(win, "OK", K.text(win) == "" and "Retour" or "Effacer")
end

-- =====================================================================
-- Ordinateur : boîte de saisie de Bastion OS (le PC a un vrai clavier)
-- =====================================================================
function K.drawComputer(win)
    local a = win.asking
    local W, H = win.width, win.height
    local GREY, TITLE, DARK = c(0.78, 0.78, 0.76), c(0.12, 0.2, 0.45), c(0.35, 0.35, 0.35)
    win:zone(0, 0, W, H, function() end)
    local w, lines = 440, win:wrap(a.title, UIFont.Small, 410)
    local h = 70 + #lines * 18 + 60
    local x, y = (W - w) / 2, (H - h) / 2
    win:rect(x + 4, y + 4, w, h, BLACK, 0.4)
    win:rect(x, y, w, h, GREY)
    win:rect(x, y, w, 22, TITLE)
    win:text("Saisie", x + 8, y + 3, WHITE, UIFont.Small)
    for i, l in ipairs(lines) do win:text(l, x + 14, y + 30 + (i - 1) * 18, BLACK, UIFont.Small) end
    local fy = y + 36 + #lines * 18
    win:rect(x + 14, fy, w - 28, 26, DARK)
    win:rect(x + 15, fy + 1, w - 30, 24, WHITE)
    K.place(win, x + 18, fy + 2, w - 36, UIFont.Small, BLACK)
    local by = fy + 38
    for i, b in ipairs({ { "OK", true }, { "Annuler", false } }) do
        local bx = x + w - 14 - i * 96
        win:rect(bx, by, 86, 24, DARK)
        win:rect(bx, by, 85, 23, WHITE)
        win:rect(bx + 1, by + 1, 84, 22, GREY)
        win:text(b[1], bx + 43, by + 4, BLACK, UIFont.Small, "center")
        win:zone(bx, by, 86, 24, function(w2, ok) K.finish(w2, ok) end, b[2])
    end
end

-- Appelé par la boucle d'affichage de chaque fenêtre, après l'app.
function K.draw(win)
    if not win.asking then
        if win.kbEntry and win.kbEntry:getIsVisible() then K.hide(win) end
        return
    end
    -- Si un clic ailleurs a retiré le curseur, on le rend dès que la souris revient sur le téléphone.
    local e = win.kbEntry
    if e and LastSignal.call(e, "isFocused") == false and LastSignal.call(win, "isMouseOver") == true then
        e:focus()
    end
    -- Une fenêtre peut dessiner sa propre invite (panneau du relais).
    if win.drawAsk then
        win:drawAsk()
    elseif win.model == "nokia" then
        K.drawNokia(win)
    elseif win.model then
        local st = LastSignal.UI[win.model]
        -- En conversation, la barre de message est dessinée par l'app ; sinon on la dessine ici.
        K.drawSmart(win, st)
    else
        K.drawComputer(win)
    end
end
