-- Last Signal : la fenêtre commune aux trois téléphones.
-- Chaque modèle (Nokia, iPhone, Pixel) a son propre fichier de dessin :
--   LastSignal_UI_Nokia.lua et LastSignal_UI_Smartphone.lua
-- Ce fichier-ci gère ce qui est pareil partout : ouvrir/fermer, les clics,
-- la lampe, l'écriture d'un SMS, les petits messages en bas de l'écran.
require "ISUI/ISPanel"
require "ISUI/ISTextBox"
require "TimedActions/ISTimedActionQueue"
require "TimedActions/ISEquipWeaponAction"
require "LastSignal_Config"
require "LastSignal_SMS"

LS_Phone = ISPanel:derive("LS_Phone")

-- Les "dessinateurs" de chaque modèle s'enregistrent ici : LastSignal.UI.nokia, .iphone, .pixel
LastSignal.UI = LastSignal.UI or {}

-- ---------- Images ----------
local texCache = {}
function LastSignal.tex(name)
    local t = texCache[name]
    if t == nil then
        t = getTexture("media/ui/LastSignal/" .. name .. ".png") or false
        texCache[name] = t
    end
    return t or nil
end

-- ---------- Création ----------
function LS_Phone:new(x, y, phone, player, model)
    local ui = LastSignal.UI[model]
    local o = ISPanel.new(self, x, y, ui.width, ui.height)
    o.phone = phone
    o.player = player
    o.model = model
    o.ui = ui
    o.app = "home"     -- l'application affichée
    o.history = {}     -- pour le bouton retour
    o.sel = 1          -- ligne sélectionnée (menus du Nokia)
    o.scroll = 0       -- défilement des listes
    o.contact = nil    -- conversation ouverte
    o.zones = {}       -- zones cliquables, recalculées à chaque image
    o.moveWithMouse = true
    o.background = false
    -- Le jeu garde normalement toute fenêtre entière dans l'écran (ISUIElement:setY).
    -- Le téléphone doit pouvoir descendre sous le bord (rangé, seul le haut dépasse) :
    -- on coupe cette règle, et keepInside() la remplace quand le téléphone est sorti.
    o.keepOnScreen = false
    return o
end

-- ---------- Outils de dessin (utilisés par les fichiers de chaque modèle) ----------
function LS_Phone:img(name, x, y, w, h, alpha)
    local t = LastSignal.tex(name)
    if not t then return end
    self:drawTextureScaled(t, x, y, w or t:getWidth(), h or t:getHeight(), alpha or 1, 1, 1, 1)
end

-- Image blanche teintée d'une couleur (épingles, boutons ronds de la carte...).
function LS_Phone:imgTint(name, x, y, w, h, c, alpha)
    local t = LastSignal.tex(name)
    if not t then return end
    self:drawTextureScaled(t, x, y, w or t:getWidth(), h or t:getHeight(), alpha or c.a or 1, c.r, c.g, c.b)
end

function LS_Phone:rect(x, y, w, h, c, alpha)
    self:drawRect(x, y, w, h, alpha or c.a or 1, c.r, c.g, c.b)
end

-- align : "left" (par défaut), "center" ou "right"
function LS_Phone:text(str, x, y, c, font, align)
    font = font or UIFont.Small
    local a = c.a or 1
    if align == "center" then
        self:drawTextCentre(str, x, y, c.r, c.g, c.b, a, font)
    elseif align == "right" then
        self:drawTextRight(str, x, y, c.r, c.g, c.b, a, font)
    else
        self:drawText(str, x, y, c.r, c.g, c.b, a, font)
    end
end

function LS_Phone:textWidth(str, font)
    return getTextManager():MeasureStringX(font or UIFont.Small, str)
end

function LS_Phone:fontHeight(font)
    return getTextManager():getFontHeight(font or UIFont.Small)
end

-- Coupe un texte pour qu'il tienne dans "maxW" pixels.
function LS_Phone:wrap(str, font, maxW)
    local lines, current = {}, ""
    for word in string.gmatch(str, "%S+") do
        local test = current == "" and word or (current .. " " .. word)
        if current ~= "" and self:textWidth(test, font) > maxW then
            table.insert(lines, current)
            current = word
        else
            current = test
        end
    end
    if current ~= "" then table.insert(lines, current) end
    return lines
end

-- Raccourcit un texte trop long avec "..."
function LS_Phone:ellipsis(str, font, maxW)
    if self:textWidth(str, font) <= maxW then return str end
    while #str > 1 and self:textWidth(str .. "...", font) > maxW do
        str = string.sub(str, 1, #str - 1)
    end
    return str .. "..."
end

-- Ajoute une zone cliquable : quand on clique dedans, fn(self, arg) est appelée.
function LS_Phone:zone(x, y, w, h, fn, arg)
    table.insert(self.zones, { x = x, y = y, w = w, h = h, fn = fn, arg = arg })
end

-- ---------- Navigation ----------
function LS_Phone:open(app)
    table.insert(self.history, self.app)
    self.app = app
    self.sel = 1
    self.scroll = 0
end

function LS_Phone:back()
    if #self.history > 0 then
        self.app = table.remove(self.history)
    else
        self.app = "home"
    end
    self.sel = 1
    self.scroll = 0
end

function LS_Phone:home()
    self.history = {}
    self.app = "home"
    self.sel = 1
    self.scroll = 0
end

-- Petit message temporaire (2 secondes) affiché par le modèle.
function LS_Phone:toast(text)
    self.toastText = text
    self.toastUntil = getTimestampMs() + 2000
end

function LS_Phone:currentToast()
    if self.toastText and getTimestampMs() < self.toastUntil then return self.toastText end
    return nil
end

-- ---------- Actions communes ----------
function LS_Phone:settings()
    return LastSignal.getSettings(self.phone)
end

-- Dans Project Zomboid, une lampe n'éclaire que si l'objet est tenu en main.
-- Quand on allume la lampe, on met donc le téléphone dans la main secondaire.
function LS_Phone:toggleLamp()
    local turnOn = not self.phone:isActivated()
    self.phone:setActivated(turnOn)
    getSoundManager():playUISound("UIToggleTickBox")
    local p = self.player
    if turnOn and p:getPrimaryHandItem() ~= self.phone and p:getSecondaryHandItem() ~= self.phone then
        ISTimedActionQueue.add(ISEquipWeaponAction:new(p, self.phone, 50, false, false))
    end
end

function LS_Phone:changeVolume(delta)
    local s = self:settings()
    s.volume = math.max(0, math.min(1, s.volume + delta))
    s.silent = false
    self:toast("Volume " .. math.floor(s.volume * 100 + 0.5) .. " %")
end

function LS_Phone:toggleSilent()
    local s = self:settings()
    s.silent = not s.silent
    self:toast(s.silent and "Mode silencieux" or "Sonnerie activ\195\169e")
end

-- ---------- Boucle d'affichage ----------
-- ---------- Le téléphone en bas à gauche : sorti, ou rangé avec seulement le haut qui dépasse ----------
-- Rangé, on voit le haut du téléphone (heure et réseau). Un clic dessus, ou la touche, le fait remonter.
local SLIDE_MS = 260
-- Hauteur visible quand le téléphone est rangé (jusqu'à l'heure et aux barres de réseau).
LS_Phone.PEEK = { iphone = 62, pixel = 62, nokia = 204 }

local function easeOut(t)
    return 1 - (1 - t) * (1 - t) * (1 - t)
end

local function screenH() return getCore():getScreenHeight() end

function LS_Phone:upY()
    return math.max(10, screenH() - self.height - 24)
end

function LS_Phone:tuckY()
    return screenH() - (LS_Phone.PEEK[self.model] or 62)
end

-- Glisse jusqu'à la hauteur "y" ; closeAfter = fermer la fenêtre à l'arrivée.
function LS_Phone:moveTo(y, closeAfter)
    self.slideFrom = self:getY()
    self.slideTo = y
    self.slideStart = getTimestampMs()
    self.sliding = true
    self.closeAfterSlide = closeAfter
end

-- Renvoie true si la fenêtre vient d'être fermée.
function LS_Phone:updateSlide()
    if not self.sliding then return false end
    local t = math.min(1, (getTimestampMs() - (self.slideStart or 0)) / SLIDE_MS)
    self:setY(self.slideFrom + (self.slideTo - self.slideFrom) * easeOut(t))
    if t >= 1 then
        self.sliding = false
        if self.closeAfterSlide then
            self:close()
            return true
        end
    end
    return false
end

-- Ranger : le téléphone redescend, seul le haut dépasse. L'écran se met en veille.
function LS_Phone:tuck()
    if self.tucked then return end
    if self.asking and LastSignal.Keyboard then LastSignal.Keyboard.finish(self, false) end
    self.tucked = true
    self.phone:getModData().screenOn = false
    -- Dans la poche, le téléphone se verrouille (code) ; le Nokia revient à l'écran d'accueil.
    if self.model == "nokia" then
        self:home()
    elseif self:settings().code then
        self.history = {}
        self.app = "lock"
    end
    self:moveTo(self:tuckY())
    getSoundManager():playUISound("UIToggleTickBox")
end

-- Sortir : le téléphone remonte en entier.
function LS_Phone:untuck()
    self.tucked = false
    self.phone:getModData().screenOn = true
    self.phone:getModData().lastOpen = LastSignal.hours()
    self:setX(70)
    self:moveTo(self:upY())
    getSoundManager():playUISound("UIToggleTickBox")
end

-- Ancien nom (bouton de verrouillage) : ranger.
function LS_Phone:slideAway()
    self:tuck()
end

-- Éteindre : le téléphone disparaît complètement (il ne dépasse plus jusqu'à ce qu'on le rallume).
function LS_Phone:powerOff()
    if self.asking and LastSignal.Keyboard then LastSignal.Keyboard.finish(self, false) end
    self.phone:getModData().off = true
    self.phone:getModData().screenOn = false
    self:moveTo(screenH() + 20, true)
    getSoundManager():playUISound("UIToggleTickBox")
end

-- Téléphone sorti (pas rangé, pas en train de glisser) : on le garde entier dans l'écran,
-- par exemple si on l'a déplacé à la souris trop près d'un bord.
function LS_Phone:keepInside()
    if self.sliding or self.tucked then return end
    local maxX = getCore():getScreenWidth() - self.width
    local maxY = screenH() - self.height
    local x = math.max(0, math.min(self:getX(), maxX))
    local y = math.max(0, math.min(self:getY(), maxY))
    if x ~= self:getX() then self:setX(x) end
    if y ~= self:getY() then self:setY(y) end
end

function LS_Phone:prerender()
    self.zones = {}
    if self:updateSlide() then return end
    LS_Phone.keepInside(self)
    -- Téléphone vide ou plus dans l'inventaire : on ferme.
    if LastSignal.getBattery(self.phone) <= 0 or not self.player:getInventory():containsRecursive(self.phone) then
        self:close()
        return
    end
    self.mapWanted = false
    self.mapOverlay = nil
    self.wheelHook = nil
    self.ui.draw(self)
    -- La vraie carte du jeu (app Route) : visible seulement quand l'app la demande.
    if self.mapView then
        local show = self.mapWanted and not self.asking and not self.tucked
        if show ~= self.mapView:getIsVisible() then self.mapView:setVisible(show) end
    end
    -- Saisie de texte en cours : clavier dans l'écran (LastSignal_Keyboard.lua).
    if LastSignal.Keyboard then LastSignal.Keyboard.draw(self) end
    -- Écran fissuré (coup reçu pendant un combat) : on dessine les fissures par-dessus.
    if self.phone:getModData().cracked then
        local r = LS_Phone.SCREENS[self.model]
        if r then self:img("screen_crack", r[1], r[2], r[3], r[4]) end
    end
end

-- Position de l'écran dans chaque fenêtre (pour les fissures).
LS_Phone.SCREENS = { nokia = { 32, 116, 186, 164 }, iphone = { 17, 17, 306, 666 }, pixel = { 15, 15, 310, 670 } }

function LS_Phone:render()
end

function LS_Phone:onMouseDown(x, y)
    -- Rangé : un clic n'importe où sur le haut qui dépasse fait remonter le téléphone.
    if self.tucked then
        self:untuck()
        return true
    end
    if LS_Phone.hitZone(self, x, y) then return true end   -- (forme LS_Phone.x : aussi pour les fenêtres qui copient cette fonction)
    return ISPanel.onMouseDown(self, x, y)
end

-- Cherche une zone cliquable sous (x, y) et l'active. Renvoie true si une zone a réagi.
-- (Aussi utilisé par la carte de l'app Route, qui reçoit les clics avant la fenêtre.)
function LS_Phone:hitZone(x, y)
    self.clickX, self.clickY = x, y     -- position du clic (pour les zones qui en ont besoin, comme la carte)
    for i = #self.zones, 1, -1 do
        local z = self.zones[i]
        if x >= z.x and x < z.x + z.w and y >= z.y and y < z.y + z.h then
            self.pressed = z
            self.pressedUntil = getTimestampMs() + 150
            z.fn(self, z.arg)
            return true
        end
    end
    return false
end

function LS_Phone:onMouseWheel(del)
    -- Une app peut prendre la molette pour elle (la carte de Route : zoom).
    if self.wheelHook and self.wheelHook(self, del) then return true end
    self.scroll = math.max(0, self.scroll + del)
    return true
end

function LS_Phone:close()
    if self.asking and LastSignal.Keyboard then LastSignal.Keyboard.finish(self, false) end
    self.phone:getModData().screenOn = false
    self:setVisible(false)
    self:removeFromUIManager()
    if LastSignal.window == self then LastSignal.window = nil end
end

-- Ouvre l'écran du téléphone. Appelé par le menu clic droit.
-- tucked = true : le téléphone apparaît rangé (seul le haut dépasse), sans s'allumer.
function LastSignal.openPhone(phone, player, tucked)
    local current = LastSignal.window
    if current and current.phone == phone and not tucked then
        phone:getModData().off = nil
        if current.tucked then current:untuck() end
        return
    end
    if current then current:close() end
    local info = LastSignal.getModel(phone)
    if not info then return end
    if LastSignal.getBattery(phone) <= 0 then
        player:Say("Le t\195\169l\195\169phone est d\195\169charg\195\169.")
        return
    end
    local works, why = LastSignal.phoneWorks(phone)
    if not works then
        player:Say(why)
        return
    end
    if LastSignal.onPhoneOpen then LastSignal.onPhoneOpen(phone, player) end
    -- La carte SIM (numéro, opérateur) : décidée au premier allumage, avec parfois un SMS qui donne le code PIN.
    if LastSignal.Sim and LastSignal.Sim.initFound then LastSignal.Sim.initFound(phone, player) end
    -- À l'ouverture, on relève la messagerie du numéro de la SIM.
    if LastSignal.phoneNumber then LastSignal.phoneNumber(phone, player) end
    if LastSignal.SMS and LastSignal.SMS.fetch then LastSignal.SMS.fetch(player) end
    if not tucked then
        phone:getModData().off = nil
        phone:getModData().screenOn = true
        phone:getModData().lastOpen = LastSignal.hours()
    end
    -- En bas à gauche de l'écran, comme un téléphone qu'on sort de sa poche : il monte depuis le bas.
    local win = LS_Phone:new(70, screenH() + 10, phone, player, info.model)
    -- Code de verrouillage (smartphones) : on commence par l'écran verrouillé.
    if info.model ~= "nokia" and LastSignal.getSettings(phone).code then win.app = "lock" end
    win:initialise()
    win:addToUIManager()
    LastSignal.window = win
    if tucked then
        win.tucked = true
        win:moveTo(win:tuckY())
    else
        win:moveTo(win:upY())
        getSoundManager():playUISound("UIToggleTickBox")
        -- SIM avec code PIN : on le demande à l'allumage (écran verrouillé : dans Paramètres > Carte SIM).
        if win.app ~= "lock" and LastSignal.Sim and LastSignal.Sim.askPin then LastSignal.Sim.askPin(win) end
    end
end
