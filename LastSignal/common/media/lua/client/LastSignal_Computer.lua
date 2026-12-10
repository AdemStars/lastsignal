-- Last Signal : les ordinateurs (lot 6, refait au lot 11).
-- Une seule fenêtre pour tous les ordinateurs : les PC du jeu de base, les PC fixes posés et les portables.
-- Chaque machine a son système (voir LastSignal_OS.lua : Windows, Mac et Linux en 1993 et 2026, Bastion OS),
-- démarre, demande parfois un mot de passe, puis montre son bureau et ses apps.
-- Les apps sont enregistrées avec LastSignal.PC.register (ici les anciennes : Web 93, Bloc-notes, Démineur,
-- Antennes, Jeux ; les nouvelles sont dans LastSignal_PCApps.lua).
-- Il faut du courant (PC fixes) ou de la batterie (portables). Le Web et les messages demandent du réseau.
require "ISUI/ISPanel"
require "LastSignal_PhoneUI"
require "LastSignal_World"
require "LastSignal_OS"

local W = LastSignal.World
local OS = LastSignal.OS
local c = OS.c

LS_Computer = ISPanel:derive("LS_Computer")

-- On réutilise les outils de dessin de la fenêtre du téléphone.
for _, name in ipairs({ "img", "imgTint", "rect", "text", "textWidth", "fontHeight", "wrap", "ellipsis", "zone",
    "onMouseDown", "onMouseWheel", "toast", "currentToast" }) do
    LS_Computer[name] = LS_Phone[name]
end

local WHITE, BLACK = c(1, 1, 1), c(0, 0, 0)
local WIDTH, HEIGHT = OS.W, OS.H

LastSignal.PC = LastSignal.PC or {}
local PC = LastSignal.PC
PC.APPS = PC.APPS or {}
PC.BOOT_MS = 2500

-- Ajouter une app. def = { id, label, icon, color, order, draw = function(win, r) end,
--   when = function(win) return true end (facultatif), bastion = true (aussi sur Bastion OS), pin = true (barre/dock) }
function PC.register(def)
    for i, a in ipairs(PC.APPS) do
        if a.id == def.id then PC.APPS[i] = def return end
    end
    table.insert(PC.APPS, def)
    table.sort(PC.APPS, function(a, b) return (a.order or 50) < (b.order or 50) end)
end

function PC.app(id)
    for _, a in ipairs(PC.APPS) do if a.id == id then return a end end
    return nil
end

-- Un relais d'AmeriGlobe tout près : l'ordinateur est celui du local technique (Bastion OS).
local function nearRelay(x, y)
    for _, r in pairs(W.data().relays) do
        if (r.kind == "hq" or r.kind == "major" or r.kind == "minor" or r.kind == "exchange")
            and LastSignal.distance(x, y, r.x, r.y) <= 25 then return true end
    end
    return false
end

-- =====================================================================
-- Création
-- =====================================================================
-- obj : objet du monde (PC du jeu, ou PC posé = IsoWorldInventoryObject) ; opts.item : l'objet du mod.
function LS_Computer:new(x, y, obj, player, opts)
    opts = opts or {}
    local o = ISPanel.new(self, x, y, WIDTH, HEIGHT)
    o.obj = obj
    o.player = player
    o.item = opts.item
    if not o.item and obj and LastSignal.call(obj, "getItem") then o.item = obj:getItem() end
    o.model = o.item and OS.modelOf(o.item) or nil
    o.md = o.item and o.item:getModData() or (obj and obj:getModData()) or {}
    local px, py = o:pos()
    o.firstBoot = OS.setup(o.md, { model = o.model, bastion = not o.item and nearRelay(px, py), kit = o.md.lsOrigin == "kit" })
    o.th = OS.theme(o.md.lsOS)
    o.app = "desktop"
    o.page = "portail"
    o.scroll = 0
    o.zones = {}
    o.stage = "boot"
    o.bootStart = getTimestampMs()
    o.bootLen = o.firstBoot and PC.BOOT_MS + 1500 or PC.BOOT_MS
    o.moveWithMouse = true
    o.background = false
    return o
end

-- Où est la machine (pour le réseau et la distance).
function LS_Computer:pos()
    local sq = self.obj and LastSignal.call(self.obj, "getSquare")
    if sq then return sq:getX(), sq:getY(), sq:getZ() end
    return self.player:getX(), self.player:getY(), self.player:getZ()
end

-- Enregistrer les données de la machine (en multijoueur, les PC du jeu les envoient au serveur).
function LS_Computer:save()
    if self.obj and not self.item then pcall(function() self.obj:transmitModData() end) end
end

function LS_Computer:isLaptop()
    return self.model ~= nil and self.model.laptop == true
end

-- Le réseau d'un ordinateur : la ligne téléphonique (modem) ou une antenne à portée, sans carte SIM.
function LS_Computer:online()
    local x, y = self:pos()
    if W.jammed and W.jammed(x, y) then return false end
    if W.landlineUp(x, y) then return true end
    return W.coverage(x, y, LastSignal.playerName(self.player), nil) > 0
end

-- Texte de la barre du système : réseau et batterie.
function LS_Computer:statusText()
    local s = self:online() and "R\195\169seau" or "Hors ligne"
    if self:isLaptop() then s = s .. "  " .. math.floor((self.md.lsCharge or 0) * 100) .. " %" end
    return s
end

function LS_Computer:apps()
    local list = {}
    local bastion = self.th.id == "bastion"
    for _, a in ipairs(PC.APPS) do
        local ok = (not bastion and not a.bastionOnly) or (bastion and (a.bastion or a.bastionOnly))
        if ok and a.when and not a.when(self) then ok = false end
        if ok then table.insert(list, a) end
    end
    return list
end

-- Les apps de la barre des tâches / du dock.
function LS_Computer:pinned(apps, n)
    local list = {}
    for _, a in ipairs(apps) do
        if a.pin and #list < n then table.insert(list, a) end
    end
    return list
end

function LS_Computer:openApp(id)
    if id == "off" then self:close() return end
    -- Un virus fait parfois planter les programmes.
    if self.md.lsVirus and id ~= "antivirus" and ZombRand(100) < 20 then
        self.crash = getTimestampMs() + 2500
        return
    end
    self.app = id
    self.scroll = 0
end

function LS_Computer:closeApp()
    self.app = "desktop"
    self.scroll = 0
end

-- =====================================================================
-- Outils de dessin pour les apps
-- =====================================================================
-- Écrit des lignes dans la zone r ; une ligne "> Texte|cible" est un lien.
function LS_Computer:lines(list, onLink, r, top)
    local th = self.th
    top = top or r.y
    local lh = self:fontHeight(th.font) + 4
    local y = top + 6 - self.scroll * lh
    for _, raw in ipairs(list) do
        local label, target = string.match(raw, "^> (.-)|(.+)$")
        if label then
            if y >= top and y < r.y + r.h - lh then
                self:text("> " .. label, r.x + 8, y, th.link, th.font)
                self:zone(r.x + 8, y, self:textWidth("> " .. label, th.font) + 10, lh, onLink, target)
            end
            y = y + lh + 2
        else
            local wrapped = raw == "" and { "" } or self:wrap(raw, th.font, r.w - 20)
            for _, l in ipairs(wrapped) do
                if y >= top and y < r.y + r.h - lh then self:text(l, r.x + 8, y, th.fg, th.font) end
                y = y + lh
            end
        end
    end
    return y
end

-- Un bouton dans le style du système.
function LS_Computer:button(x, y, w, h, label, fn, arg, primary)
    OS.button(self, x, y, w, h, label, fn, arg, primary)
end

-- Une ligne de liste cliquable (titre à gauche, détail à droite).
function LS_Computer:row(r, y, title, right, fn, arg, selected)
    local th = self.th
    local lh = self:fontHeight(th.font) + 6
    if selected then self:rect(r.x + 2, y, r.w - 4, lh, th.sel) end
    local col = selected and th.selText or th.fg
    self:text(self:ellipsis(title, th.font, r.w - 40 - (right and self:textWidth(right, th.font) or 0)), r.x + 8, y + 3, col, th.font)
    if right then self:text(right, r.x + r.w - 8, y + 3, selected and th.selText or th.dim, th.font, "right") end
    if fn then self:zone(r.x, y, r.w, lh, fn, arg) end
    return y + lh
end

-- Message de l'app : demande du réseau.
function LS_Computer:needOnline(r)
    if self:online() then return true end
    self:lines({ "Pas de r\195\169seau : branche le PC sur une ligne t\195\169l\195\169phonique qui marche (central r\195\169par\195\169)",
        "ou approche-toi d'une antenne en marche." }, nil, r)
    return false
end

-- =====================================================================
-- Écran de session (mot de passe)
-- =====================================================================
local function hasFlipper(player)
    return player:getInventory():containsTypeRecurse("LastSignal.FlipperZero")
end

function LS_Computer:unlock()
    self.md.lsKnown = self.md.lsKnown or {}
    self.md.lsKnown[LastSignal.playerName(self.player)] = true
    self:save()
    self.stage = "desk"
end

function LS_Computer:needsLogin()
    if not self.md.lsPass then return false end
    return not (self.md.lsKnown and self.md.lsKnown[LastSignal.playerName(self.player)])
end

function LS_Computer:drawLogin()
    local th, md = self.th, self.md
    OS.drawWall(self)
    local owner = md.lsOwner and md.lsOwner.name or "Utilisateur"
    local user = md.lsOwner and md.lsOwner.user or "user"
    local cx, cy = WIDTH / 2, HEIGHT / 2
    local bw, bh = 420, 230
    local bx, by = cx - bw / 2, cy - bh / 2
    if th.era == 1993 then
        if th.family == "linux" then
            self:rect(0, 0, WIDTH, HEIGHT, BLACK)
            self:text("Linux 0.99.11 (knox) (tty1)", 20, 20, th.fg, th.font)
            self:text("knox login: " .. user, 20, 56, th.fg, th.font)
            self:text("Password:", 20, 76, th.fg, th.font)
            bx, by = 20, 120
        else
            OS.bevel(self, bx, by, bw, bh, th.btn)
            self:rect(bx + 3, by + 3, bw - 6, 20, th.family == "mac" and WHITE or th.accent)
            self:text("Connexion", bx + bw / 2, by + 5, th.family == "mac" and BLACK or WHITE, UIFont.Small, "center")
            self:text("Ordinateur de " .. owner, bx + 20, by + 36, BLACK, UIFont.Small)
            self:text("Nom d'utilisateur : " .. user, bx + 20, by + 60, BLACK, UIFont.Small)
            self:text("Mot de passe : ********", bx + 20, by + 82, BLACK, UIFont.Small)
            bx, by = bx + 20, by + 112
        end
    else
        self:rect(0, 0, WIDTH, HEIGHT, c(0, 0, 0, 0.35))
        OS.dot(self, cx - 40, cy - 150, 80, c(1, 1, 1, 0.85))
        self:text(string.upper(string.sub(user, 1, 1)), cx, cy - 128, c(0.2, 0.2, 0.25), UIFont.Large, "center")
        self:text(owner, cx, cy - 56, WHITE, UIFont.Medium, "center")
        bx, by = cx - 140, cy - 20
    end
    -- L'indice s'écrit sous les boutons.
    if self.hintShown and md.lsHint then
        self:text("Indice : " .. md.lsHint, bx, by + 76, th.era == 1993 and th.family ~= "linux" and BLACK or (th.family == "linux" and th.fg or WHITE), UIFont.Small)
    end
    local w2 = th.era == 1993 and th.family ~= "linux" and 120 or 136
    self:button(bx, by + 4, w2, 26, "Mot de passe", function(win)
        win:askText("Mot de passe de " .. owner .. " :", "", function(text)
            if string.lower(text or "") == string.lower(win.md.lsPass or "") then
                win:unlock()
            else
                win:toast("Mot de passe incorrect")
            end
        end, false)
    end, nil, true)
    self:button(bx + w2 + 8, by + 4, 90, 26, "Indice", function(win) win.hintShown = true end)
    local canHack = LastSignal.perkLevel(self.player, Perks.Electricity) >= 4
        or (hasFlipper(self.player) and LastSignal.perkLevel(self.player, Perks.Electricity) >= 2)
    if canHack then
        self:button(bx, by + 40, w2, 26, "Pirater", function(win)
            LastSignal.doAction(win.player, 900, "Craft", function(p)
                LastSignal.addXP(p, Perks.Electricity, 10)
                if LastSignal.computer == win then win:unlock() end
                p:Say("Mot de passe contourn\195\169 : " .. tostring(win.md.lsPass))
            end)
            win:toast("Piratage en cours...")
        end)
    end
    self:button(bx + w2 + 8, by + 40, 90, 26, "\195\137teindre", function(win) win:close() end)
end

-- =====================================================================
-- Virus : fenêtres qui surgissent ou lettres qui tombent
-- =====================================================================
function LS_Computer:drawVirus()
    local v = self.md.lsVirus
    if not v then return end
    local now = getTimestampMs()
    if v == "cascade" then
        self.fall = self.fall or {}
        if #self.fall < 30 and ZombRand(8) == 0 then
            table.insert(self.fall, { x = ZombRand(WIDTH - 20) + 10, y = 30, ch = string.char(65 + ZombRand(26)), v = 1 + ZombRand(3) })
        end
        for _, f in ipairs(self.fall) do
            f.y = math.min(HEIGHT - 20, f.y + f.v)
            self:text(f.ch, f.x, f.y, c(0.2, 1, 0.3), UIFont.Medium)
        end
    elseif v == "popup" then
        self.popupAt = self.popupAt or (now + 8000)
        if now >= self.popupAt then
            self.popup = self.popup or { x = 60 + ZombRand(WIDTH - 420), y = 60 + ZombRand(HEIGHT - 260) }
            local p = self.popup
            OS.bevel(self, p.x, p.y, 300, 130, c(0.75, 0.75, 0.75))
            self:rect(p.x + 3, p.y + 3, 294, 20, c(0.6, 0, 0))
            self:text("!!! GAGNANT !!!", p.x + 150, p.y + 5, WHITE, UIFont.Small, "center")
            self:text("VOUS AVEZ GAGN\195\137 UN VOYAGE", p.x + 150, p.y + 40, BLACK, UIFont.Small, "center")
            self:text("Cliquez ici pour recevoir votre prix !", p.x + 150, p.y + 60, BLACK, UIFont.Small, "center")
            self:zone(p.x, p.y, 300, 130, function() end)
            self:button(p.x + 110, p.y + 92, 80, 24, "Fermer", function(win)
                win.popup = nil
                win.popupAt = getTimestampMs() + 15000 + ZombRand(15000)
            end)
        end
    end
end

-- =====================================================================
-- Affichage
-- =====================================================================
function LS_Computer:stillThere()
    local p = self.player
    if self.item and not self.obj then
        -- Portable dans l'inventaire : il doit y rester, avec de la batterie.
        if not p:getInventory():containsRecursive(self.item) then return false end
        if self:isLaptop() and (self.md.lsCharge or 0) <= 0 then return false, "Batterie vide" end
        return true
    end
    local sq = self.obj and LastSignal.call(self.obj, "getSquare")
    if not sq then return self.obj == nil end
    if LastSignal.distance(p:getX(), p:getY(), sq:getX(), sq:getY()) > 3 then return false end
    -- Un portable posé marche sur batterie ; le reste a besoin de courant.
    if self:isLaptop() and (self.md.lsCharge or 0) > 0 then return true end
    if not LastSignal.hasPower(sq) then return false, "Coupure de courant" end
    return true
end

function LS_Computer:prerender()
    self.zones = {}
    local ok, why = self:stillThere()
    if not ok then
        if why then LastSignal.notify(self.player, why .. " : l'ordinateur s'\195\169teint.") end
        self:close()
        return
    end
    self:rect(0, 0, WIDTH, HEIGHT, c(0.08, 0.08, 0.08))
    if self.stage == "boot" then
        local t = (getTimestampMs() - self.bootStart) / self.bootLen
        OS.drawBoot(self, t)
        if t >= 1 then
            self.stage = self:needsLogin() and "login" or "desk"
        end
        self:zone(0, 0, WIDTH, HEIGHT, function(win) win.bootStart = win.bootStart - 400 end)
    elseif self.stage == "login" then
        self:drawLogin()
    else
        OS.drawWall(self)
        local apps = self:apps()
        if self.app == "desktop" or not PC.app(self.app) then
            self.app = "desktop"
            OS.drawDesktop(self, apps)
        else
            local app = PC.app(self.app)
            local r = OS.frame(self, app.title or app.label)
            app.draw(self, r)
        end
        OS.drawChrome(self, apps)
        self:drawVirus()
        if self.crash and getTimestampMs() < self.crash then
            local bx, by = WIDTH / 2 - 190, HEIGHT / 2 - 50
            OS.bevel(self, bx, by, 380, 90, c(0.75, 0.75, 0.75))
            self:text("Erreur g\195\169n\195\169rale : le programme a cess\195\169 de r\195\169pondre.", WIDTH / 2, by + 24, BLACK, UIFont.Small, "center")
            self:text("(Un virus ? Essaie l'Antivirus.)", WIDTH / 2, by + 48, BLACK, UIFont.Small, "center")
            self:zone(0, 0, WIDTH, HEIGHT, function(win) win.crash = nil end)
        end
    end
    local t = self:currentToast()
    if t then
        local tw = self:textWidth(t, UIFont.Small) + 24
        self:rect(WIDTH / 2 - tw / 2, HEIGHT - 96, tw, 24, c(0, 0, 0, 0.8))
        self:text(t, WIDTH / 2, HEIGHT - 92, WHITE, UIFont.Small, "center")
    end
    -- Saisie de texte en cours : boîte dans l'écran (LastSignal_Keyboard.lua).
    if LastSignal.Keyboard then LastSignal.Keyboard.draw(self) end
end

function LS_Computer:render()
end

function LS_Computer:close()
    if self.asking and LastSignal.Keyboard then LastSignal.Keyboard.finish(self, false) end
    self:save()
    self:setVisible(false)
    self:removeFromUIManager()
    if LastSignal.computer == self then LastSignal.computer = nil end
end

-- opts.item : un objet du mod (portable dans l'inventaire). Pour un PC posé, obj = l'objet au sol.
function LastSignal.openComputer(obj, player, opts)
    if LastSignal.computer then LastSignal.computer:close() end
    local win = LS_Computer:new(getCore():getScreenWidth() / 2 - WIDTH / 2, getCore():getScreenHeight() / 2 - HEIGHT / 2, obj, player, opts)
    win:initialise()
    win:addToUIManager()
    LastSignal.computer = win
    -- PC du jeu verrouillé : au premier allumage, son mot de passe est caché sur un post-it dans les meubles autour.
    if win.firstBoot and win.md.lsPass and obj and not win.item then
        local x, y, z = win:pos()
        LastSignal.send(player, "pcPostIt", { x = x, y = y, z = z, pass = win.md.lsPass,
            owner = win.md.lsOwner and win.md.lsOwner.name or "?" })
    end
    win:save()
    return win
end

-- =====================================================================
-- Web 93 : pages fictives (Kentucky). Sur Project France, le Minitel les remplace (LastSignal_PCApps.lua).
-- =====================================================================
local PAGES = {}

PAGES.portail = { title = "Kentucky En Ligne", body = {
    "Bienvenue sur Kentucky En Ligne, votre portail depuis 1993 !",
    "",
    "> AmeriGlobe Communications|ameriglobe",
    "> Nouvelles du comt\195\169 de Knox|knox",
    "> La Gazette de Knox County|gazette",
    "> Le coin de Bob (radioamateur)|bob",
    "> Forum des survivants|forum",
    "> Encyclop\195\169die du survivant|encyclo",
} }

-- La Gazette : trois éditions, puis plus rien (le journal s'arrête au jour 2).
PAGES.gazette = { title = "La Gazette de Knox County", body = function()
    local day = LastSignal.survivalDays()
    local body = {
        "\195\137dition du jour 1 : GRIPPE : LES AUTORIT\195\137S SE VEULENT RASSURANTES",
        "Le sh\195\169rif demande de ne pas c\195\169der \195\160 la panique. Les h\195\180pitaux de Louisville sont",
        "\194\171 parfaitement en mesure \194\187 d'accueillir les malades. Lavez-vous les mains.",
        "",
    }
    if day >= 1 then
        table.insert(body, "\195\137dition du jour 2 : QUARANTAINE SUR TOUT LE COMT\195\137")
        table.insert(body, "L'arm\195\169e boucle les routes. Les lignes t\195\169l\195\169phoniques sont satur\195\169es : AmeriGlobe")
        table.insert(body, "demande de r\195\169server les appels aux urgences. Notre r\195\169daction continue tant qu'elle peut.")
        table.insert(body, "")
    end
    if day >= 2 then
        table.insert(body, "(Aucune mise \195\160 jour depuis. Derni\195\168re connexion du serveur : jour 2, 23 h 58.)")
        table.insert(body, "")
    end
    table.insert(body, "> Retour au portail|portail")
    return body
end }

-- Le coin de Bob : un radioamateur qui note les fréquences et les relais, jusqu'au jour 3.
PAGES.bob = { title = "Le coin de Bob, radioamateur", body = function()
    local day = LastSignal.survivalDays()
    local body = {
        "Bienvenue sur ma page ! Ici je note ce que j'entends sur les ondes. 73 \195\160 tous.",
        "Mon r\195\169pondeur : 555-0193 (je rappelle toujours).",
        "",
        "Jour 1 : beaucoup de trafic. Les relais AmeriGlobe saturent le soir.",
        "  Fr\195\169quences actives : 89.4, 91.2, 98.0, 103.5.",
    }
    if day >= 1 then
        table.insert(body, "Jour 2 : le relais de Riverside (4844, 6281) tient bon. Celui de Pigtail Road aussi,")
        table.insert(body, "  il a sa propre cuve de carburant. Les petits locaux techniques le long des routes")
        table.insert(body, "  sont des relais secondaires : ils tombent d\195\168s que le courant saute.")
    end
    if day >= 2 then
        table.insert(body, "Jour 3 : plus que 91.2 et 103.5. Un technicien, Ray, dit que le si\195\168ge d'AmeriGlobe")
        table.insert(body, "  (Lower River Road) a un g\195\169n\195\169rateur pour deux jours. Apr\195\168s, plus rien.")
        table.insert(body, "  Je coupe mon \195\169metteur pour \195\169conomiser la batterie. Bonne chance.")
    end
    table.insert(body, "")
    table.insert(body, "> Retour au portail|portail")
    return body
end }

PAGES.ameriglobe = { title = "AmeriGlobe Communications", body = function()
    local relays, ok = 0, 0
    for _, r in pairs(W.data().relays) do
        relays = relays + 1
        if W.relayActive(r) then ok = ok + 1 end
    end
    local status = W.ameriGlobeUp() and "Service normal (forte affluence)." or
        ("Service interrompu. Relais r\195\169pondant au si\195\168ge : " .. ok .. " sur " .. relays .. ".")
    return {
        "AmeriGlobe Communications : le Kentucky connect\195\169.",
        "Forfait Libert\195\169 93 : appels et messages illimit\195\169s le soir et le week-end.",
        "",
        "\195\137tat du r\195\169seau : " .. status,
        "",
        "Note interne (technicien) : les armoires des locaux techniques peuvent fonctionner",
        "seules si on les remet en \195\169tat (tournevis, ferraille \195\169lectronique) et si elles ont du",
        "courant. Le si\195\168ge, sur Lower River Road, peut relayer tout le comt\195\169.",
        "",
        "> Retour au portail|portail",
    }
end }

PAGES.knox = { title = "Nouvelles du comt\195\169 de Knox", body = function()
    local day = LastSignal.survivalDays()
    local news = {
        "Jour 0 : des cas de fi\195\168vre violente signal\195\169s \195\160 West Point. L'h\195\180pital refuse du monde.",
        "Jour 1 : quarantaine d\195\169cr\195\169t\195\169e sur Muldraugh, West Point et Riverside.",
        "Jour 2 : l'arm\195\169e ferme la route 31. Restez chez vous.",
        "Jour 3 : coupures d'eau et d'\195\169lectricit\195\169 \195\160 pr\195\169voir. Faites des r\195\169serves.",
        "Jour 4 : derni\195\168re \195\169dition. Que Dieu prot\195\168ge le comt\195\169 de Knox.",
    }
    local body = { "Les derni\195\168res nouvelles (mises \195\160 jour automatiquement) :", "" }
    for i = 1, math.min(#news, day + 1) do table.insert(body, news[i]) end
    table.insert(body, "")
    table.insert(body, "> Retour au portail|portail")
    return body
end }

PAGES.encyclo = { title = "Encyclop\195\169die du survivant", body = {
    "> Remettre le r\195\169seau en marche|e_reseau",
    "> R\195\169seaux priv\195\169s et piratage|e_prive",
    "> Recharger son t\195\169l\195\169phone|e_charge",
    "> Apprendre avec les livres audio|e_audio",
    "",
    "> Retour au portail|portail",
} }

PAGES.e_reseau = { title = "Remettre le r\195\169seau en marche", body = {
    "Le r\195\169seau AmeriGlobe tombe quelques jours apr\195\168s le d\195\169but de l'\195\169pid\195\169mie.",
    "Pour le faire revenir pr\195\168s de chez vous :",
    "1. Trouvez un relais ou un local technique (app Signal : distance et direction).",
    "2. Clic droit dans le local : R\195\169parer le relais (\195\137lectricit\195\169 2, tournevis,",
    "   2 ferrailles \195\169lectroniques).",
    "3. Apportez du courant : un g\195\169n\195\169rateur allum\195\169 \195\160 c\195\180t\195\169.",
    "Un local couvre environ 450 m, un grand relais pr\195\168s de 2 km, le si\195\168ge tout le comt\195\169.",
    "",
    "> Retour|encyclo",
} }

PAGES.e_prive = { title = "R\195\169seaux priv\195\169s et piratage", body = {
    "Un relais radio portatif cr\195\169e votre propre r\195\169seau, prot\195\169g\195\169 par un mot de passe.",
    "Il lui faut du courant (g\195\169n\195\169rateur). Partagez le mot de passe avec votre groupe.",
    "Avec un Flipper Zero et de l'\195\137lectricit\195\169 : niveau 3 pour \195\169couter les messages,",
    "niveau 5 pour entrer sans mot de passe, niveau 7 pour couper l'antenne 24 heures.",
    "Un brouilleur d'ondes coupe tout signal autour de lui (environ 40 m).",
    "",
    "> Retour|encyclo",
} }

PAGES.e_charge = { title = "Recharger son t\195\169l\195\169phone", body = {
    "Chargeur + \195\169lectricit\195\169 : recharge compl\195\168te. Chaque recharge use un peu la batterie.",
    "Chargeur \195\160 manivelle : lent, mais marche partout.",
    "Batterie de voiture : recharge compl\195\168te, vide un peu la batterie de la voiture.",
    "Astuce : mode avion et \195\169conomie d'\195\169nergie dans Param\195\168tres.",
    "",
    "> Retour|encyclo",
} }

PAGES.e_audio = { title = "Apprendre avec les livres audio", body = {
    "Les livres audio s'\195\169coutent sur un smartphone (app Livres audio), en 3 heures.",
    "La premi\195\168re \195\169coute donne un peu d'exp\195\169rience. Les suivantes ne font que distraire.",
    "Sans \195\169couteurs, le son attire les zombies !",
    "",
    "> Retour|encyclo",
} }


PC.PAGES = PAGES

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


-- =====================================================================
-- Les apps d'origine, dessinées dans la fenêtre du système
-- =====================================================================
local function openPage(win, page)
    win.page = page
    win.scroll = 0
    win.thread = nil
end
PC.openPage = openPage

local function drawForum(win, r, back)
    local forum = W.data().forum
    if win.thread and forum[win.thread] then
        local t = forum[win.thread]
        local list = { "Sujet : " .. t.title, "" }
        for _, p in ipairs(t.posts) do
            table.insert(list, p.author .. " a \195\169crit :")
            table.insert(list, p.text)
            table.insert(list, "")
        end
        table.insert(list, "> R\195\169pondre|__reply")
        table.insert(list, "> Retour au forum|" .. (back or "forum"))
        win:lines(list, function(w2, target)
            if target == "__reply" then
                w2:askText("Ta r\195\169ponse :", "", function(text)
                    LastSignal.send(w2.player, "forumReply", { index = w2.thread, text = text })
                end)
            else
                w2.thread = nil
                openPage(w2, target)
            end
        end, r)
        return
    end
    local list = { "Forum des survivants : entraide, troc, groupes. Soyez prudents.", "", "> Nouveau sujet|__new", "" }
    for i = #forum, 1, -1 do
        table.insert(list, "> " .. forum[i].title .. " (" .. forum[i].author .. ", " .. #forum[i].posts .. " messages)|__t" .. i)
    end
    if #forum == 0 then table.insert(list, "Aucun sujet pour l'instant. Soyez le premier !") end
    table.insert(list, "")
    table.insert(list, "> Retour|portail")
    win:lines(list, function(w2, target)
        if target == "__new" then
            w2:askText("Titre du sujet :", "", function(title)
                w2:askText("Ton message :", "", function(text)
                    LastSignal.send(w2.player, "forumNew", { title = title, text = text })
                end)
            end)
        elseif string.sub(target, 1, 3) == "__t" then
            w2.thread = tonumber(string.sub(target, 4))
        else
            openPage(w2, target)
        end
    end, r)
end
PC.drawForum = drawForum

-- Le forum demande du réseau et un serveur de données en marche.
function PC.forumReady(win, r)
    if not win:online() then
        win:lines({ "Impossible de joindre le serveur du forum : pas de r\195\169seau.", "", "> Retour|portail" }, openPage, r)
        return false
    end
    if not W.dataServerUp() then
        win:lines({ "Le serveur du forum ne r\195\169pond plus (serveurs AmeriGlobe tomb\195\169s).",
            "Installez un serveur de donn\195\169es avec du courant pour le faire revivre.", "", "> Retour|portail" }, openPage, r)
        return false
    end
    return true
end

PC.register({ id = "browser", label = "Web 93", title = "Navigateur Web 93", icon = "globe", color = c(0.2, 0.45, 0.85),
    order = 30, pin = true, bastion = true, tex = "bos_web",
    when = function(win) return win.th.id == "bastion" or not OS.france() end,
    draw = function(win, r)
        local th = win.th
        -- Barre d'adresse.
        win:rect(r.x, r.y, r.w, 22, th.era == 1993 and WHITE or th.btn)
        OS.box(win, r.x, r.y, r.w, 22, th.dim)
        win:text("http://www." .. win.page .. ".ky", r.x + 6, r.y + 3, th.era == 1993 and BLACK or th.fg, th.font)
        win:text("Accueil", r.x + r.w - 6, r.y + 3, th.link, th.font, "right")
        win:zone(r.x + r.w - 70, r.y, 70, 22, function(w2) openPage(w2, "portail") end)
        local body = { x = r.x, y = r.y + 26, w = r.w, h = r.h - 26 }
        if win.page == "forum" then
            if PC.forumReady(win, body) then drawForum(win, body) end
            return
        end
        local page = PC.PAGES[win.page] or PC.PAGES.portail
        local lines = type(page.body) == "function" and page.body() or page.body
        local list = { page.title, "" }
        if not win:online() and win.page ~= "portail" and string.sub(win.page, 1, 2) ~= "e_" and win.page ~= "encyclo" then
            table.insert(list, "(version en cache : pas de r\195\169seau)")
            table.insert(list, "")
        end
        for _, l in ipairs(lines) do table.insert(list, l) end
        win:lines(list, openPage, body)
    end })

PC.register({ id = "notes", label = "Bloc-notes", icon = "pencil", color = c(0.95, 0.75, 0.2), order = 72, bastion = true, tex = "bos_notes",
    draw = function(win, r)
        local md = win.md
        md.LastSignalNotes = md.LastSignalNotes or {}
        local list = { "> Ajouter une note|__add", "" }
        for i, n in ipairs(md.LastSignalNotes) do table.insert(list, i .. ". " .. n) end
        if #md.LastSignalNotes == 0 then table.insert(list, "Aucune note sur cet ordinateur.") end
        win:lines(list, function(w2)
            w2:askText("Nouvelle note :", "", function(text)
                table.insert(w2.md.LastSignalNotes, text)
                w2:save()
            end)
        end, r)
    end })

PC.register({ id = "mines", label = "D\195\169mineur", icon = "mine", color = c(0.5, 0.5, 0.55), order = 82, bastion = true, tex = "bos_mines",
    draw = function(win, r)
        local th = win.th
        if not win.mines then win.mines = newMines() end
        local g = win.mines
        local size = math.min(34, math.floor((r.h - 60) / MS))
        local gx, gy = r.x + (r.w - size * MS) / 2, r.y + 10
        local closed = th.era == 1993 and c(0.6, 0.6, 0.6) or th.btn
        for y = 0, MS - 1 do
            for x = 0, MS - 1 do
                local cell = g.cells[y * MS + x + 1]
                local px, py = gx + x * size, gy + y * size
                if cell.open then
                    win:rect(px, py, size - 2, size - 2, cell.mine and c(0.8, 0.15, 0.15) or th.bg)
                    OS.box(win, px, py, size - 2, size - 2, th.dim)
                    if not cell.mine and cell.n > 0 then win:text(tostring(cell.n), px + size / 2 - 1, py + size / 2 - 10, th.accent, UIFont.Medium, "center") end
                else
                    if th.era == 1993 then OS.bevel(win, px, py, size - 2, size - 2, closed) else win:rect(px, py, size - 2, size - 2, closed) end
                    if cell.flag then win:text("!", px + size / 2 - 1, py + size / 2 - 10, c(0.8, 0.1, 0.1), UIFont.Medium, "center") end
                end
                if not g.over and not g.won then
                    win:zone(px, py, size - 2, size - 2, function(w2, pos)
                        local m = w2.mines
                        if w2.flagMode then
                            local cl = m.cells[pos.y * MS + pos.x + 1]
                            if not cl.open then cl.flag = not cl.flag end
                        else
                            reveal(m, pos.x, pos.y)
                            if m.over then LastSignal.reduceBoredom(w2.player, 10) end
                            if not m.over and m.revealed >= MS * MS - MINES then
                                m.won = true
                                LastSignal.reduceBoredom(w2.player, 25)
                            end
                        end
                    end, { x = x, y = y })
                end
            end
        end
        local by = gy + size * MS + 10
        local msg = g.won and "Gagn\195\169 !" or (g.over and "Boum ! Perdu." or (win.flagMode and "Mode drapeau" or "Mode creuser"))
        win:text(msg, r.x + r.w / 2, by + 4, th.fg, UIFont.Medium, "center")
        win:button(r.x + 20, by, 150, 26, "Drapeau / Creuser", function(w2) w2.flagMode = not w2.flagMode end)
        win:button(r.x + r.w - 170, by, 150, 26, "Nouvelle partie", function(w2) w2.mines = newMines() end)
    end })

PC.register({ id = "console", label = "Antennes", title = "Console r\195\169seau", icon = "antenna", color = c(0.2, 0.7, 0.4),
    order = 10, pin = true, bastion = true, tex = "bos_console",
    draw = function(win, r)
        local th = win.th
        local mono = UIFont.Code or UIFont.Small
        local term = th.era == 1993 or th.id == "linux26"
        local bg = term and BLACK or th.bg
        local fg = term and c(0.3, 1, 0.3) or th.fg
        win:rect(r.x, r.y, r.w, r.h, bg)
        local list, ids = {}, {}
        for _, n in ipairs(LastSignal.relaysByDistance and LastSignal.relaysByDistance(win.player) or {}) do
            local rel = n.r
            local op = LastSignal.Sim and LastSignal.Sim.relayOperator(rel)
            table.insert(list, { rel.name, LastSignal.relayStatus(rel), LastSignal.distanceText(n.d), op and LastSignal.Sim.opName(op) or "" })
            table.insert(ids, rel.id)
        end
        local y = r.y + 6
        local cols = { r.x + 8, r.x + r.w * 0.42, r.x + r.w * 0.7, r.x + r.w * 0.84 }
        win:text("RELAIS", cols[1], y, fg, mono)
        win:text("\195\137TAT", cols[2], y, fg, mono)
        win:text("OP\195\137RATEUR", cols[3], y, fg, mono)
        win:text("DISTANCE", cols[4], y, fg, mono)
        y = y + 22
        local maxY = r.y + r.h - 120
        if #list == 0 then win:text("Aucun relais enregistr\195\169.", cols[1], y, fg, mono) end
        for i = win.scroll + 1, #list do
            if y > maxY then break end
            local e = list[i]
            win:text(win:ellipsis(e[1], mono, cols[2] - cols[1] - 8), cols[1], y, fg, mono)
            win:text(win:ellipsis(e[2], mono, cols[3] - cols[2] - 8), cols[2], y, fg, mono)
            win:text(win:ellipsis(e[4], mono, cols[4] - cols[3] - 8), cols[3], y, fg, mono)
            win:text(e[3], cols[4], y, fg, mono)
            -- Un clic sur un relais que l'on gère ouvre son panneau (à distance).
            if ids[i] and LastSignal.openRelayPanel then
                win:zone(r.x, y, r.w, 18, function(w2, id) LastSignal.openRelayPanel(id, w2.player) end, ids[i])
            end
            y = y + 18
        end
        -- Mes réseaux privés : pare-feu et journal des intrusions.
        y = r.y + r.h - 110
        win:rect(r.x, y - 4, r.w, 1, fg)
        win:text("MES R\195\137SEAUX (clic sur un relais ci-dessus : son panneau)", r.x + 8, y, fg, UIFont.Small)
        y = y + 20
        local me = LastSignal.playerName(win.player)
        local mine = 0
        for _, rel in pairs(W.data().relays) do
            if W.canManage(rel, me) and y < r.y + r.h - 18 then
                mine = mine + 1
                local last = rel.intrusions and rel.intrusions[#rel.intrusions]
                local info = last and ("derni\195\168re alerte : " .. last.action .. " il y a " .. math.floor(LastSignal.hours() - last.h) .. " h") or "aucune intrusion"
                win:text(rel.name .. "  [pare-feu " .. (rel.firewall or 0) .. "/3]  " .. info, r.x + 8, y, fg, UIFont.Small)
                if (rel.firewall or 0) < 3 then
                    win:text("[Renforcer]", r.x + r.w - 8, y, c(1, 0.85, 0.3), UIFont.Small, "right")
                    win:zone(r.x + r.w - 90, y, 82, 18, function(w2, id)
                        if LastSignal.perkLevel(w2.player, Perks.Electricity) < 3 then
                            w2:toast("\195\137lectricit\195\169 3 requise")
                            return
                        end
                        LastSignal.send(w2.player, "firewall", { id = id })
                    end, rel.id)
                end
                y = y + 18
            end
        end
        if mine == 0 then win:text("Tu n'as pas de r\195\169seau priv\195\169 ou d'antenne.", r.x + 8, y, fg, UIFont.Small) end
    end })

-- ---------- Jeux ----------
PC.register({ id = "games", label = "Jeux", icon = "gamepad", color = c(0.85, 0.35, 0.3), order = 80, pin = true, bastion = true, tex = "bos_games",
    draw = function(win, r)
        local th = win.th
        local Games = LastSignal.Games
        if not Games then return end
        local y = r.y + 10
        for _, g in ipairs(Games.PC_LIST or Games.LIST) do
            local sel = win.gameIdWanted == g.id
            if sel then win:rect(r.x + 8, y, 140, 30, th.sel) end
            win:button(r.x + 10, y + 2, 136, 26, g.label, function(w2, id) w2.gameIdWanted = id end, g.id, sel)
            y = y + 34
        end
        win:text("Une partie termin\195\169e", r.x + 78, y + 8, th.dim, UIFont.Small, "center")
        win:text("chasse l'ennui.", r.x + 78, y + 26, th.dim, UIFont.Small, "center")
        if win.gameIdWanted then
            Games.drawGame(win, win.gameIdWanted, r.x + 160, r.y + 6, r.w - 170, r.h - 12,
                { button = th.btn, buttonText = th.btnText, text = th.fg })
        end
    end })

PC.register({ id = "off", label = "\195\137teindre", icon = "power", color = c(0.8, 0.2, 0.2), order = 99, bastion = true, tex = "bos_power",
    draw = function(win) win:close() end })
