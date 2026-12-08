-- Last Signal : les apps du Nokia 2110 ajoutées au lot 8 (version texte des apps des smartphones).
--   Appeler      : numéros connus + joueurs, appel simulé (comme l'app Téléphone).
--   Livres audio : cartouches mémoire (les mêmes objets que les livres audio des smartphones).
--   Minuteur     : 5 à 120 minutes de jeu.
--   SOS          : envoie sa position à tous les téléphones couverts.
-- Touches : 2 / 8 = monter / descendre, touche de gauche = Choisir, touche de droite = Retour.
require "LastSignal_UI_Nokia"
require "LastSignal_Calls"
require "LastSignal_Apps_Media"

local Nokia = LastSignal.UI.nokia
local Calls = LastSignal.Calls
local M = LastSignal.Media
local line, list, softLabels = Nokia.line, Nokia.list, Nokia.softLabels

-- Lignes de texte coupées à la largeur de l'écran vert.
local function para(win, text, first, last)
    local n = first
    for _, l in ipairs(win:wrap(text, UIFont.Medium, Nokia.SW - 8)) do
        if n > last then break end
        line(win, l, n)
        n = n + 1
    end
    return n
end

-- ---------- Appeler ----------
local function callTargets(win)
    local t = {}
    local nums = {}
    for num, label in pairs(Calls.knownNumbers(win.player)) do table.insert(nums, { num = num, label = label }) end
    table.sort(nums, function(a, b) return a.num < b.num end)
    for _, n in ipairs(nums) do table.insert(t, { label = n.label, who = n.num }) end
    for _, ct in ipairs(LastSignal.SMS.contacts(win.player)) do
        if not ct.service then table.insert(t, { label = ct.name, who = ct.number }) end
    end
    table.insert(t, { label = "Composer...", dial = true })
    return t
end

Nokia.apps.n_call = {
    draw = function(win)
        local c = Calls.current
        if c then
            Calls.advance(c)
            line(win, win:ellipsis(Calls.label(win.player, c.who), UIFont.Medium, Nokia.SW - 8), 0, "center")
            local status = ({ out = "Appel...", incoming = "Appel entrant", talk = Calls.duration(c), ended = "Termin\195\169" })[c.state]
            line(win, status, 1, "center")
            local last = c.lines[#c.lines]
            if last then para(win, last, 2, 5) end
            if c.state == "incoming" then softLabels(win, "R\195\169pondre", "Refuser")
            elseif c.state == "talk" and not c.recorded then softLabels(win, "Parler", "Fin")
            else softLabels(win, nil, "Fin") end
            return
        end
        local items = {}
        for i, t in ipairs(callTargets(win)) do items[i] = t.label end
        list(win, "APPELER", items)
        softLabels(win, "Appeler", "Retour")
    end,
    left = function(win)
        local c = Calls.current
        if c then
            if c.state == "incoming" then Calls.answer(win.player)
            elseif c.state == "talk" and not c.recorded then
                win:askText("Tu dis :", "", function(t) Calls.say(win.player, t) end)
            end
            return
        end
        local t = callTargets(win)[win.sel]
        if not t then return end
        if t.dial then
            win:askText("Composer un num\195\169ro :", "555-", function(num) Calls.start(win.player, num) end, true)
        else
            Calls.start(win.player, t.who)
        end
    end,
    -- Touche de droite : raccroche d'abord, puis retour.
    key = function(win, key) return false end,
}

-- La touche de droite raccroche pendant un appel (on enveloppe la fonction d'origine).
local softRight = Nokia.softRight
function Nokia.softRight(win)
    if win.app == "n_call" and Calls.current then Calls.hangup(win.player) return end
    softRight(win)
end

-- ---------- Journal des appels ----------
-- Comme le "Journal" des vrais Nokia : manqués, reçus, composés. Choisir = rappeler.
-- Signes devant le nom : ! manqué, < reçu, > composé, x refusé.
local SHORT = { out = "> ", ["in"] = "< ", missed = "! ", declined = "x " }

Nokia.apps.n_log = {
    draw = function(win)
        Calls.seen(win.player)
        local items = {}
        for i, e in ipairs(Calls.history(win.player)) do
            local name = Calls.label(win.player, e.num)
            local rec = Calls.NUMBERS[e.num]
            if rec and name == e.num then name = rec.label end
            items[i] = (SHORT[e.dir] or "") .. name .. " " .. Calls.whenText(e)
        end
        list(win, "JOURNAL", items, "Aucun appel")
        softLabels(win, #items > 0 and "Appeler" or nil, "Retour")
    end,
    left = function(win)
        local e = Calls.history(win.player)[win.sel]
        if e then
            Calls.start(win.player, e.num)
            win:open("n_call")
        end
    end,
}

-- ---------- Livres audio ----------
local function books(win)
    local t = {}
    local inv = win.player:getInventory()
    for fullType, book in pairs(M.BOOKS) do
        if inv:containsTypeRecurse(fullType) then table.insert(t, { id = fullType, label = book.label }) end
    end
    table.sort(t, function(a, b) return a.label < b.label end)
    return t
end

Nokia.apps.n_books = {
    draw = function(win)
        local s = M.state(win.player)
        if s.kind then
            line(win, s.kind == "book" and "EN \195\137COUTE" or "MUSIQUE", 0, "center")
            line(win, win:ellipsis(s.label or "", UIFont.Medium, Nokia.SW - 8), 1, "center")
            line(win, math.floor((s.progress or 0) * 100) .. " %", 2, "center")
            if not win.player:getInventory():containsTypeRecurse("LastSignal.Earphones") then
                line(win, "Sans \195\169couteurs !", 4, "center")
            end
            softLabels(win, "Stop", "Retour")
            return
        end
        local items = {}
        for i, b in ipairs(books(win)) do
            items[i] = b.label .. (s.listened[b.id] and " *" or "")
        end
        list(win, "LIVRES AUDIO", items, "Aucune cartouche")
        softLabels(win, #items > 0 and "\195\137couter" or nil, "Retour")
    end,
    left = function(win)
        local s = M.state(win.player)
        if s.kind then M.stop(win.player) return end
        local b = books(win)[win.sel]
        if b then M.playBook(win.player, b.id) end
    end,
}

-- ---------- Minuteur ----------
Nokia.apps.n_timer = {
    draw = function(win)
        local s = win:settings()
        line(win, "MINUTEUR", 0, "center")
        if s.timerEndH then
            local left = math.max(0, math.ceil((s.timerEndH - LastSignal.hours()) * 60))
            win:text(left .. " min", Nokia.SX + Nokia.SW / 2, Nokia.SY + 40, Nokia.INK, UIFont.Large, "center")
            line(win, "restantes", 4, "center")
            softLabels(win, "Stop", "Retour")
        else
            win:text((s.timerMin or 15) .. " min", Nokia.SX + Nokia.SW / 2, Nokia.SY + 40, Nokia.INK, UIFont.Large, "center")
            line(win, "2 / 8 : changer", 4, "center")
            softLabels(win, "Lancer", "Retour")
        end
    end,
    left = function(win)
        local s = win:settings()
        if s.timerEndH then s.timerEndH = nil else s.timerEndH = LastSignal.hours() + (s.timerMin or 15) / 60 end
    end,
    key = function(win, key)
        local s = win:settings()
        if s.timerEndH then return false end
        if key == "2" then s.timerMin = math.min(120, (s.timerMin or 15) + 5) return true end
        if key == "8" then s.timerMin = math.max(5, (s.timerMin or 15) - 5) return true end
        return false
    end,
}

-- ---------- SOS ----------
Nokia.apps.n_sos = {
    draw = function(win)
        line(win, "SOS", 0, "center")
        para(win, "Envoie ta position \195\160 tous les t\195\169l\195\169phones qui ont du r\195\169seau.", 1, 4)
        softLabels(win, "Envoyer", "Retour")
    end,
    left = function(win)
        if not LastSignal.isNetworkUp(win.player) then win:toast("Pas de r\195\169seau") return end
        LastSignal.send(win.player, "sos", { x = win.player:getX(), y = win.player:getY(), text = "Besoin d'aide" })
        win:toast("SOS envoy\195\169")
    end,
}
