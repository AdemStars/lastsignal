-- Last Signal : la fenêtre du téléphone (style Nokia 2110, dessinée par nous).
require "ISUI/ISPanel"
require "ISUI/ISButton"
require "LastSignal_Config"
require "TimedActions/ISTimedActionQueue"
require "TimedActions/ISEquipWeaponAction"

LS_PhoneWindow = ISPanel:derive("LS_PhoneWindow")

-- Couleurs (rouge, vert, bleu entre 0 et 1)
local BODY   = { r = 0.13, g = 0.14, b = 0.16 }  -- coque gris foncé
local SCREEN = { r = 0.55, g = 0.70, b = 0.35 }  -- écran vert rétroéclairé
local INK    = { r = 0.10, g = 0.16, b = 0.08 }  -- texte de l'écran

local SCREEN_X, SCREEN_Y, SCREEN_W, SCREEN_H = 20, 50, 180, 150

function LS_PhoneWindow:new(x, y, phone, player)
    local o = ISPanel.new(self, x, y, 220, 380)
    o.phone = phone
    o.player = player
    o.app = "home"         -- l'écran affiché : "home", "clock" ou "lamp"
    o.moveWithMouse = true -- on peut déplacer la fenêtre à la souris
    o.background = false
    return o
end

function LS_PhoneWindow:createChildren()
    ISPanel.createChildren(self)
    local y = 215
    self.btnClock = ISButton:new(20, y, 85, 28, "Horloge", self, LS_PhoneWindow.onClock)
    self.btnLamp  = ISButton:new(115, y, 85, 28, "Lampe", self, LS_PhoneWindow.onLamp)
    self.btnBack  = ISButton:new(20, y + 38, 85, 28, "Retour", self, LS_PhoneWindow.onBack)
    self.btnOff   = ISButton:new(115, y + 38, 85, 28, "Éteindre", self, LS_PhoneWindow.onPowerOff)
    for _, b in ipairs({ self.btnClock, self.btnLamp, self.btnBack, self.btnOff }) do
        b:initialise()
        self:addChild(b)
    end
end

-- Dessin de la coque et de l'écran, appelé à chaque image.
function LS_PhoneWindow:prerender()
    self:drawRect(0, 0, self.width, self.height, 1, BODY.r, BODY.g, BODY.b)
    self:drawRectBorder(0, 0, self.width, self.height, 1, 0.3, 0.3, 0.3)
    self:drawTextCentre("LAST SIGNAL", self.width / 2, 18, 0.7, 0.7, 0.7, 1, UIFont.Small)
    self:drawRect(SCREEN_X, SCREEN_Y, SCREEN_W, SCREEN_H, 1, SCREEN.r, SCREEN.g, SCREEN.b)
end

local function screenText(self, text, line, centre)
    local y = SCREEN_Y + 8 + line * 18
    if centre then
        self:drawTextCentre(text, SCREEN_X + SCREEN_W / 2, y, INK.r, INK.g, INK.b, 1, UIFont.Small)
    else
        self:drawText(text, SCREEN_X + 8, y, INK.r, INK.g, INK.b, 1, UIFont.Small)
    end
end

function LS_PhoneWindow:render()
    ISPanel.render(self)
    local battery = LastSignal.getBattery(self.phone)

    -- Téléphone vide ou plus dans l'inventaire : on ferme.
    if battery <= 0 or not self.player:getInventory():containsRecursive(self.phone) then
        self:close()
        return
    end

    -- Barre d'état : réseau (pas encore géré) et batterie.
    local gt = getGameTime()
    local clock = LastSignal.twoDigits(gt:getHour()) .. ":" .. LastSignal.twoDigits(gt:getMinutes())
    screenText(self, "Réseau ?", 0, false)
    self:drawTextRight(math.floor(battery * 100) .. " %", SCREEN_X + SCREEN_W - 8, SCREEN_Y + 8,
        INK.r, INK.g, INK.b, 1, UIFont.Small)

    if self.app == "home" then
        screenText(self, clock, 2, true)
        screenText(self, "AmeriGlobe", 4, true)
        screenText(self, "Menu : choisis une app", 6, true)
    elseif self.app == "clock" then
        local date = LastSignal.twoDigits(gt:getDay() + 1) .. "/" .. LastSignal.twoDigits(gt:getMonth() + 1)
            .. "/" .. tostring(gt:getYear())
        local days = math.floor(gt:getWorldAgeHours() / 24)
        screenText(self, "HORLOGE", 1, true)
        screenText(self, clock, 3, true)
        screenText(self, date, 4, true)
        screenText(self, "Jours de survie : " .. days, 6, true)
    elseif self.app == "lamp" then
        screenText(self, "LAMPE", 1, true)
        if self.phone:isActivated() then
            screenText(self, "Allumée", 3, true)
        else
            screenText(self, "Éteinte", 3, true)
        end
        screenText(self, "Appuie sur Lampe", 5, true)
        screenText(self, "pour allumer/éteindre", 6, true)
    end
end

function LS_PhoneWindow:onClock()
    self.app = "clock"
end

-- Dans Project Zomboid, une lampe n'éclaire que si l'objet est tenu en main.
-- Donc quand on allume la lampe, on met le téléphone dans la main secondaire
-- (comme une lampe torche), sauf s'il est déjà dans une main.
local function isInHand(player, item)
    return player:getPrimaryHandItem() == item or player:getSecondaryHandItem() == item
end

function LS_PhoneWindow:onLamp()
    self.app = "lamp"
    local turnOn = not self.phone:isActivated()
    self.phone:setActivated(turnOn)
    getSoundManager():playUISound("UIToggleTickBox")
    if turnOn and not isInHand(self.player, self.phone) then
        ISTimedActionQueue.add(ISEquipWeaponAction:new(self.player, self.phone, 50, false, false))
    end
end

function LS_PhoneWindow:onBack()
    self.app = "home"
end

function LS_PhoneWindow:onPowerOff()
    self:close()
end

function LS_PhoneWindow:close()
    self.phone:getModData().screenOn = false
    self:setVisible(false)
    self:removeFromUIManager()
    LastSignal.window = nil
end

-- Ouvre l'écran du téléphone. Appelé par le menu clic droit.
function LastSignal.openPhone(phone, player)
    if LastSignal.window then LastSignal.window:close() end
    if LastSignal.getBattery(phone) <= 0 then
        player:Say("Le téléphone est déchargé.")
        return
    end
    phone:getModData().screenOn = true
    local win = LS_PhoneWindow:new(getCore():getScreenWidth() - 300, 150, phone, player)
    win:initialise()
    win:addToUIManager()
    LastSignal.window = win
end
