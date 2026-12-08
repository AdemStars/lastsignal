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
    return o
end

-- ---------- Outils de dessin (utilisés par les fichiers de chaque modèle) ----------
function LS_Phone:img(name, x, y, w, h, alpha)
    local t = LastSignal.tex(name)
    if not t then return end
    self:drawTextureScaled(t, x, y, w or t:getWidth(), h or t:getHeight(), alpha or 1, 1, 1, 1)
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
-- ---------- Animation : le téléphone monte du bas de l'écran, et redescend quand on le range ----------
local SLIDE_MS = 260

local function easeOut(t)
    return 1 - (1 - t) * (1 - t) * (1 - t)
end

function LS_Phone:slideIn(targetY)
    self.slideToY = targetY
    self.slideDist = getCore():getScreenHeight() - targetY + 20
    self.sliding = "in"
    self.slideStart = getTimestampMs()
    self:setY(targetY + self.slideDist)
end

-- Ranger le téléphone : il redescend, puis la fenêtre se ferme.
function LS_Phone:slideAway()
    if self.sliding == "out" then return end
    if self.asking and LastSignal.Keyboard then LastSignal.Keyboard.finish(self, false) end
    self.sliding = "out"
    self.slideStart = getTimestampMs()
    self.slideFromY = self:getY()
    self.slideDist = getCore():getScreenHeight() - self.slideFromY + 20
    getSoundManager():playUISound("UIToggleTickBox")
end

-- Renvoie true si la fenêtre vient d'être fermée.
function LS_Phone:updateSlide()
    if not self.sliding then return false end
    local t = math.min(1, (getTimestampMs() - (self.slideStart or 0)) / SLIDE_MS)
    local e = easeOut(t)
    if self.sliding == "in" then
        self:setY(self.slideToY + (1 - e) * self.slideDist)
        if t >= 1 then self.sliding = nil end
    else
        self:setY(self.slideFromY + e * self.slideDist)
        if t >= 1 then
            self:close()
            return true
        end
    end
    return false
end

function LS_Phone:prerender()
    self.zones = {}
    if self:updateSlide() then return end
    -- Téléphone vide ou plus dans l'inventaire : on ferme.
    if LastSignal.getBattery(self.phone) <= 0 or not self.player:getInventory():containsRecursive(self.phone) then
        self:close()
        return
    end
    self.ui.draw(self)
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
    for i = #self.zones, 1, -1 do
        local z = self.zones[i]
        if x >= z.x and x < z.x + z.w and y >= z.y and y < z.y + z.h then
            self.pressed = z
            self.pressedUntil = getTimestampMs() + 150
            z.fn(self, z.arg)
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end

function LS_Phone:onMouseWheel(del)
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
function LastSignal.openPhone(phone, player)
    if LastSignal.window then LastSignal.window:close() end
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
    -- Chaque téléphone a son numéro ; à l'ouverture, on relève sa messagerie.
    if LastSignal.phoneNumber then LastSignal.phoneNumber(phone, player) end
    if LastSignal.SMS and LastSignal.SMS.fetch then LastSignal.SMS.fetch(player) end
    local ui = LastSignal.UI[info.model]
    phone:getModData().screenOn = true
    phone:getModData().lastOpen = LastSignal.hours()
    -- En bas à gauche de l'écran, comme un téléphone qu'on sort de sa poche.
    local x = 70
    local y = math.max(10, getCore():getScreenHeight() - ui.height - 24)
    local win = LS_Phone:new(x, y, phone, player, info.model)
    -- Code de verrouillage (smartphones) : on commence par l'écran verrouillé.
    if info.model ~= "nokia" and LastSignal.getSettings(phone).code then win.app = "lock" end
    win:initialise()
    win:addToUIManager()
    win:slideIn(y)
    getSoundManager():playUISound("UIToggleTickBox")
    LastSignal.window = win
end
