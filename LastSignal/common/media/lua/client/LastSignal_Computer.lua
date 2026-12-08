-- Last Signal : Bastion OS, le système des ordinateurs de bureau du jeu de base (lot 6).
-- Un bureau façon 1993 avec : Navigateur Web 93 (pages fictives + forum des survivants),
-- Bloc-notes, Démineur, Console réseau AmeriGlobe.
-- Il faut de l'électricité. Le Web (forum, nouvelles en direct) demande aussi du réseau.
require "ISUI/ISPanel"
require "LastSignal_PhoneUI"
require "LastSignal_World"

local W = LastSignal.World

LS_Computer = ISPanel:derive("LS_Computer")

-- On réutilise les outils de dessin de la fenêtre du téléphone.
for _, name in ipairs({ "img", "rect", "text", "textWidth", "fontHeight", "wrap", "ellipsis", "zone",
    "onMouseDown", "onMouseWheel", "toast", "currentToast" }) do
    LS_Computer[name] = LS_Phone[name]
end

local function c(r, g, b) return { r = r, g = g, b = b, a = 1 } end
local DESK   = c(0.18, 0.42, 0.45)   -- bureau bleu-vert
local GREY   = c(0.78, 0.78, 0.76)   -- fenêtres grises
local DARK   = c(0.35, 0.35, 0.35)
local TITLE  = c(0.12, 0.2, 0.45)    -- barre de titre bleu foncé
local WHITE  = c(1, 1, 1)
local BLACK  = c(0, 0, 0)
local LINK   = c(0.1, 0.1, 0.7)
local RED    = c(0.7, 0.1, 0.1)

local WIDTH, HEIGHT = 660, 500
local CX, CY, CW, CH = 14, 58, 632, 402   -- zone de contenu d'une fenêtre

function LS_Computer:new(x, y, obj, player)
    local o = ISPanel.new(self, x, y, WIDTH, HEIGHT)
    o.obj = obj
    o.player = player
    o.app = "desktop"
    o.page = "portail"
    o.scroll = 0
    o.zones = {}
    o.moveWithMouse = true
    o.background = false
    return o
end

-- ---------- Pages du Web 93 (textes écrits pour le mod) ----------
local PAGES = {}

PAGES.portail = { title = "Kentucky En Ligne", body = {
    "Bienvenue sur Kentucky En Ligne, votre portail depuis 1993 !",
    "",
    "> AmeriGlobe Communications|ameriglobe",
    "> Nouvelles du comté de Knox|knox",
    "> Forum des survivants|forum",
    "> Encyclopédie du survivant|encyclo",
} }

PAGES.ameriglobe = { title = "AmeriGlobe Communications", body = function()
    local relays, ok = 0, 0
    for _, r in pairs(W.data().relays) do
        relays = relays + 1
        if W.relayActive(r) then ok = ok + 1 end
    end
    local status = W.ameriGlobeUp() and "Service normal (forte affluence)." or
        ("Service interrompu. Relais répondant au siège : " .. ok .. " sur " .. relays .. ".")
    return {
        "AmeriGlobe Communications : le Kentucky connecté.",
        "Forfait Liberté 93 : appels et messages illimités le soir et le week-end.",
        "",
        "État du réseau : " .. status,
        "",
        "Note interne (technicien) : les armoires des locaux techniques peuvent fonctionner",
        "seules si on les remet en état (tournevis, ferraille électronique) et si elles ont du",
        "courant. Le siège, sur Lower River Road, peut relayer tout le comté.",
        "",
        "> Retour au portail|portail",
    }
end }

PAGES.knox = { title = "Nouvelles du comté de Knox", body = function()
    local day = LastSignal.survivalDays()
    local news = {
        "Jour 0 : des cas de fièvre violente signalés à West Point. L'hôpital refuse du monde.",
        "Jour 1 : quarantaine décrétée sur Muldraugh, West Point et Riverside.",
        "Jour 2 : l'armée ferme la route 31. Restez chez vous.",
        "Jour 3 : coupures d'eau et d'électricité à prévoir. Faites des réserves.",
        "Jour 4 : dernière édition. Que Dieu protège le comté de Knox.",
    }
    local body = { "Les dernières nouvelles (mises à jour automatiquement) :", "" }
    for i = 1, math.min(#news, day + 1) do table.insert(body, news[i]) end
    table.insert(body, "")
    table.insert(body, "> Retour au portail|portail")
    return body
end }

PAGES.encyclo = { title = "Encyclopédie du survivant", body = {
    "> Remettre le réseau en marche|e_reseau",
    "> Réseaux privés et piratage|e_prive",
    "> Recharger son téléphone|e_charge",
    "> Apprendre avec les livres audio|e_audio",
    "",
    "> Retour au portail|portail",
} }

PAGES.e_reseau = { title = "Remettre le réseau en marche", body = {
    "Le réseau AmeriGlobe tombe quelques jours après le début de l'épidémie.",
    "Pour le faire revenir près de chez vous :",
    "1. Trouvez un relais ou un local technique (app Signal : distance et direction).",
    "2. Clic droit dans le local : Réparer le relais (Électricité 2, tournevis,",
    "   2 ferrailles électroniques).",
    "3. Apportez du courant : un générateur allumé à côté.",
    "Un local couvre environ 450 m, un grand relais près de 2 km, le siège tout le comté.",
    "",
    "> Retour|encyclo",
} }

PAGES.e_prive = { title = "Réseaux privés et piratage", body = {
    "Un relais radio portatif crée votre propre réseau, protégé par un mot de passe.",
    "Il lui faut du courant (générateur). Partagez le mot de passe avec votre groupe.",
    "Avec un Flipper Zero et de l'Électricité : niveau 3 pour écouter les messages,",
    "niveau 5 pour entrer sans mot de passe, niveau 7 pour couper l'antenne 24 heures.",
    "Un brouilleur d'ondes coupe tout signal autour de lui (environ 40 m).",
    "",
    "> Retour|encyclo",
} }

PAGES.e_charge = { title = "Recharger son téléphone", body = {
    "Chargeur + électricité : recharge complète. Chaque recharge use un peu la batterie.",
    "Chargeur à manivelle : lent, mais marche partout.",
    "Batterie de voiture : recharge complète, vide un peu la batterie de la voiture.",
    "Astuce : mode avion et économie d'énergie dans Paramètres.",
    "",
    "> Retour|encyclo",
} }

PAGES.e_audio = { title = "Apprendre avec les livres audio", body = {
    "Les livres audio s'écoutent sur un smartphone (app Livres audio), en 3 heures.",
    "La première écoute donne un peu d'expérience. Les suivantes ne font que distraire.",
    "Sans écouteurs, le son attire les zombies !",
    "",
    "> Retour|encyclo",
} }

-- ---------- Démineur ----------
local MS = 9
local MINES = 10

local countMines

local function newMines()
    local g = { cells = {}, over = false, won = false, revealed = 0 }
    for i = 1, MS * MS do g.cells[i] = { mine = false, open = false, flag = false, n = 0 } end
    local placed = 0
    while placed < MINES do
        local i = ZombRand(MS * MS) + 1
        if not g.cells[i].mine then g.cells[i].mine = true ; placed = placed + 1 end
    end
    return countMines(g)
end

-- Recalcule le nombre de mines voisines de chaque case.
countMines = function(g)
    for y = 0, MS - 1 do
        for x = 0, MS - 1 do
            local n = 0
            for dy = -1, 1 do for dx = -1, 1 do
                local nx, ny = x + dx, y + dy
                if nx >= 0 and ny >= 0 and nx < MS and ny < MS and g.cells[ny * MS + nx + 1].mine then n = n + 1 end
            end end
            g.cells[y * MS + x + 1].n = n
        end
    end
    return g
end

local function reveal(g, x, y)
    if x < 0 or y < 0 or x >= MS or y >= MS then return end
    local cell = g.cells[y * MS + x + 1]
    if cell.open or cell.flag then return end
    -- Le premier clic ne tombe jamais sur une mine : on la déplace.
    if g.revealed == 0 and cell.mine then
        for i = 1, MS * MS do
            if not g.cells[i].mine and g.cells[i] ~= cell then g.cells[i].mine = true ; break end
        end
        cell.mine = false
        countMines(g)
    end
    cell.open = true
    g.revealed = g.revealed + 1
    if cell.mine then g.over = true return end
    if cell.n == 0 then
        for dy = -1, 1 do for dx = -1, 1 do reveal(g, x + dx, y + dy) end end
    end
end

-- ---------- Dessin ----------
function LS_Computer:window(title)
    self:rect(8, 30, WIDTH - 16, HEIGHT - 38, GREY)
    self:rect(8, 30, WIDTH - 16, 22, TITLE)
    self:text(title, 16, 32, WHITE, UIFont.Small)
    self:text("[X]", WIDTH - 16, 32, WHITE, UIFont.Small, "right")
    self:zone(WIDTH - 50, 30, 42, 22, function(win) win.app = "desktop" ; win.scroll = 0 end)
end

-- Écrit des lignes ; une ligne "> Texte|page" est un lien.
function LS_Computer:lines(list, onLink, top)
    top = top or CY
    local y = top + 6 - self.scroll * 18
    for _, raw in ipairs(list) do
        local label, target = string.match(raw, "^> (.-)|(.+)$")
        if label then
            if y > top and y < CY + CH - 18 then
                self:text("> " .. label, CX + 8, y, LINK, UIFont.Small)
                self:zone(CX + 8, y, self:textWidth("> " .. label) + 10, 18, onLink, target)
            end
            y = y + 20
        else
            local wrapped = raw == "" and { "" } or self:wrap(raw, UIFont.Small, CW - 20)
            for _, l in ipairs(wrapped) do
                if y > top and y < CY + CH - 18 then self:text(l, CX + 8, y, BLACK, UIFont.Small) end
                y = y + 18
            end
        end
    end
    return y
end

local function openPage(win, page)
    win.page = page
    win.scroll = 0
    win.thread = nil
end

function LS_Computer:drawBrowser()
    self:window("Navigateur Web 93")
    -- Barre d'adresse.
    self:rect(CX, 56, CW, 20, WHITE)
    self:text("http://www." .. self.page .. ".ky", CX + 6, 58, BLACK, UIFont.Small)
    self:text("Accueil", CX + CW - 6, 58, LINK, UIFont.Small, "right")
    self:zone(CX + CW - 70, 56, 70, 20, function(win) openPage(win, "portail") end)
    self:rect(CX, 80, CW, CH - 22, WHITE)
    local online = LastSignal.isNetworkUp(self.player)

    if self.page == "forum" then
        if not online then
            self:lines({ "Impossible de joindre le serveur du forum : pas de réseau.", "", "> Retour au portail|portail" }, openPage, 80)
            return
        end
        local forum = W.data().forum
        if self.thread and forum[self.thread] then
            local t = forum[self.thread]
            local list = { "Sujet : " .. t.title, "" }
            for _, p in ipairs(t.posts) do
                table.insert(list, p.author .. " a écrit :")
                table.insert(list, p.text)
                table.insert(list, "")
            end
            table.insert(list, "> Répondre|__reply")
            table.insert(list, "> Retour au forum|forum")
            self:lines(list, function(win, target)
                if target == "__reply" then
                    LastSignal.askText(win.player, "Ta réponse :", "", function(text)
                        LastSignal.send(win.player, "forumReply", { index = win.thread, text = text })
                    end)
                else
                    openPage(win, target)
                end
            end, 80)
            return
        end
        local list = { "Forum des survivants : entraide, troc, groupes. Soyez prudents.", "", "> Nouveau sujet|__new", "" }
        for i = #forum, 1, -1 do
            table.insert(list, "> " .. forum[i].title .. " (" .. forum[i].author .. ", " .. #forum[i].posts .. " messages)|__t" .. i)
        end
        if #forum == 0 then table.insert(list, "Aucun sujet pour l'instant. Soyez le premier !") end
        table.insert(list, "")
        table.insert(list, "> Retour au portail|portail")
        self:lines(list, function(win, target)
            if target == "__new" then
                LastSignal.askText(win.player, "Titre du sujet :", "", function(title)
                    LastSignal.askText(win.player, "Ton message :", "", function(text)
                        LastSignal.send(win.player, "forumNew", { title = title, text = text })
                    end)
                end)
            elseif string.sub(target, 1, 3) == "__t" then
                win.thread = tonumber(string.sub(target, 4))
            else
                openPage(win, target)
            end
        end, 80)
        return
    end

    local page = PAGES[self.page] or PAGES.portail
    local body = type(page.body) == "function" and page.body() or page.body
    local list = { page.title, "" }
    if not online and self.page ~= "portail" and string.sub(self.page, 1, 2) ~= "e_" and self.page ~= "encyclo" then
        table.insert(list, "(version en cache : pas de réseau)")
        table.insert(list, "")
    end
    for _, l in ipairs(body) do table.insert(list, l) end
    self:lines(list, openPage, 80)
end

function LS_Computer:drawNotes()
    self:window("Bloc-notes")
    local md = self.obj and self.obj:getModData() or {}
    md.LastSignalNotes = md.LastSignalNotes or {}
    self:rect(CX, 56, CW, CH, WHITE)
    local list = { "> Ajouter une note|__add", "" }
    for i, n in ipairs(md.LastSignalNotes) do table.insert(list, i .. ". " .. n) end
    if #md.LastSignalNotes == 0 then table.insert(list, "Aucune note sur cet ordinateur.") end
    self:lines(list, function(win)
        LastSignal.askText(win.player, "Nouvelle note :", "", function(text)
            table.insert(md.LastSignalNotes, text)
            if win.obj then pcall(function() win.obj:transmitModData() end) end
        end)
    end)
end

function LS_Computer:drawMines()
    self:window("Démineur")
    if not self.mines then self.mines = newMines() end
    local g = self.mines
    local size = 34
    local gx, gy = (WIDTH - size * MS) / 2, 70
    for y = 0, MS - 1 do
        for x = 0, MS - 1 do
            local cell = g.cells[y * MS + x + 1]
            local px, py = gx + x * size, gy + y * size
            if cell.open then
                self:rect(px, py, size - 2, size - 2, cell.mine and RED or WHITE)
                if not cell.mine and cell.n > 0 then self:text(tostring(cell.n), px + size / 2 - 1, py + 8, TITLE, UIFont.Medium, "center") end
            else
                self:rect(px, py, size - 2, size - 2, DARK)
                if cell.flag then self:text("!", px + size / 2 - 1, py + 6, RED, UIFont.Medium, "center") end
            end
            if not g.over and not g.won then
                self:zone(px, py, size - 2, size - 2, function(win, pos)
                    local m = win.mines
                    if win.flagMode then
                        local cl = m.cells[pos.y * MS + pos.x + 1]
                        if not cl.open then cl.flag = not cl.flag end
                    else
                        reveal(m, pos.x, pos.y)
                        if m.over then LastSignal.reduceBoredom(win.player, 10) end
                        if not m.over and m.revealed >= MS * MS - MINES then
                            m.won = true
                            LastSignal.reduceBoredom(win.player, 25)
                        end
                    end
                end, { x = x, y = y })
            end
        end
    end
    local by = gy + size * MS + 10
    local msg = g.won and "Gagné !" or (g.over and "Boum ! Perdu." or (self.flagMode and "Mode drapeau" or "Mode creuser"))
    self:text(msg, WIDTH / 2, by, BLACK, UIFont.Medium, "center")
    self:text("[Drapeau / Creuser]", 40, by, LINK, UIFont.Small)
    self:zone(40, by, 150, 20, function(win) win.flagMode = not win.flagMode end)
    self:text("[Nouvelle partie]", WIDTH - 40, by, LINK, UIFont.Small, "right")
    self:zone(WIDTH - 180, by, 140, 20, function(win) win.mines = newMines() end)
end

function LS_Computer:drawConsole()
    self:window("Console réseau AmeriGlobe")
    self:rect(CX, 56, CW, CH, BLACK)
    local list = {}
    for _, n in ipairs(LastSignal.relaysByDistance and LastSignal.relaysByDistance(self.player) or {}) do
        local r = n.r
        table.insert(list, string.format("%-34s %-24s %s", r.name, LastSignal.relayStatus(r), LastSignal.distanceText(n.d)))
    end
    if #list == 0 then list = { "Aucun relais enregistré." } end
    local y = CY + 6
    self:text("RELAIS                             ÉTAT                     DISTANCE", CX + 8, y, c(0.3, 1, 0.3), UIFont.Code or UIFont.Small)
    y = y + 22
    for i = self.scroll + 1, #list do
        if y > CY + CH - 20 then break end
        self:text(list[i], CX + 8, y, c(0.3, 1, 0.3), UIFont.Code or UIFont.Small)
        y = y + 18
    end
end

local ICONS = {
    { id = "browser", label = "Navigateur Web 93", tex = "bos_web" },
    { id = "notes",   label = "Bloc-notes",        tex = "bos_notes" },
    { id = "mines",   label = "Démineur",          tex = "bos_mines" },
    { id = "console", label = "Console réseau",    tex = "bos_console" },
    { id = "off",     label = "Éteindre",          tex = "bos_power" },
}

function LS_Computer:prerender()
    self.zones = {}
    -- On ferme si le joueur s'éloigne ou si le courant est coupé.
    local sq = self.obj and self.obj:getSquare()
    if sq and (LastSignal.distance(self.player:getX(), self.player:getY(), sq:getX(), sq:getY()) > 3 or not LastSignal.hasPower(sq)) then
        self:close()
        return
    end
    -- Écran et bureau.
    self:rect(0, 0, WIDTH, HEIGHT, c(0.1, 0.1, 0.1))
    self:rect(4, 4, WIDTH - 8, HEIGHT - 8, DESK)
    self:rect(4, 4, WIDTH - 8, 22, GREY)
    self:text("Bastion OS 1.0", 12, 6, BLACK, UIFont.Small)
    self:text(LastSignal.clockText() .. "   " .. (LastSignal.networkName(self.player) or "Hors ligne"), WIDTH - 12, 6, BLACK, UIFont.Small, "right")

    if self.app == "desktop" then
        for i, ic in ipairs(ICONS) do
            local x, y = 56, 40 + (i - 1) * 80
            if LastSignal.tex(ic.tex) then
                self:img(ic.tex, x + 4, y, 40, 40)
            else
                self:rect(x, y, 48, 40, GREY)
                self:rect(x + 6, y + 6, 36, 22, TITLE)
            end
            self:text(ic.label, x + 24, y + 46, WHITE, UIFont.Small, "center")
            self:zone(x - 10, y, 120, 64, function(win, id)
                if id == "off" then win:close() return end
                win.app = id
                win.scroll = 0
            end, ic.id)
        end
        self:text("Un clic suffit pour ouvrir un programme.", WIDTH - 20, HEIGHT - 26, WHITE, UIFont.Small, "right")
    elseif self.app == "browser" then self:drawBrowser()
    elseif self.app == "notes" then self:drawNotes()
    elseif self.app == "mines" then self:drawMines()
    elseif self.app == "console" then self:drawConsole()
    end
end

function LS_Computer:render()
end

function LS_Computer:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if LastSignal.computer == self then LastSignal.computer = nil end
end

function LastSignal.openComputer(obj, player)
    if LastSignal.computer then LastSignal.computer:close() end
    local win = LS_Computer:new(getCore():getScreenWidth() / 2 - WIDTH / 2, getCore():getScreenHeight() / 2 - HEIGHT / 2, obj, player)
    win:initialise()
    win:addToUIManager()
    LastSignal.computer = win
end
