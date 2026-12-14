-- Last Signal : dans l'inventaire, une jauge de charge pour nos appareils, comme pour les piles du jeu.
-- Le jeu dessine "Restant : [barre]" pour les objets qui s'usent (piles, briquets...).
-- Nos téléphones gardent leur charge dans leurs données (ModData) : on dessine donc la barre nous-mêmes.
require "ISUI/ISInventoryPane"
require "LastSignal_Config"

-- Charge (0 à 1) et état d'un de nos appareils, ou nil si ce n'est pas un appareil du mod.
local function deviceState(item)
    local ft = item and item.getFullType and item:getFullType()
    if not ft then return nil end
    local d = item:getModData()
    if LastSignal.MODELS[ft] then
        local state, level = nil, 0
        if d.broken then state, level = "cass\195\169", 2
        elseif (d.wetUntil or 0) > LastSignal.hours() then state, level = "mouill\195\169", 2
        elseif d.cracked then state, level = "fissur\195\169", 1 end
        return LastSignal.getBattery(item), state, level
    elseif ft == "LastSignal.PowerBank" then
        local charge = LastSignal.powerBankCharge and LastSignal.powerBankCharge(item) or (d.charge or 0)
        return charge, nil, 0
    elseif ft == "LastSignal.Jammer" then
        return d.charge or 1, nil, 0
    end
    return nil
end
LastSignal.deviceState = deviceState

local GREEN = { r = 0.35, g = 0.8, b = 0.35, a = 1 }
local ORANGE = { r = 0.95, g = 0.65, b = 0.2, a = 1 }
local RED = { r = 0.9, g = 0.25, b = 0.2, a = 1 }

local original = ISInventoryPane.drawItemDetails

function ISInventoryPane:drawItemDetails(item, y, xoff, yoff, red)
    local charge, state, level = deviceState(item)
    if charge == nil then
        return original(self, item, y, xoff, yoff, red)
    end
    local top = self.headerHgt + y * self.itemHgt + yoff
    local label = "Batterie"
    if state then label = label .. " (" .. state .. ")" end
    label = label .. " :"
    local textCol = { r = 0.6, g = 0.8, b = 0.5, a = 0.6 }
    if level == 1 then textCol = { r = 0.95, g = 0.7, b = 0.3, a = 0.9 } end
    if level == 2 then textCol = { r = 0.95, g = 0.35, b = 0.3, a = 0.9 } end
    local x = 40 + 30 + xoff
    self:drawText(label, x, top + (self.itemHgt - self.fontHgt) / 2, textCol.a, textCol.r, textCol.g, textCol.b, self.font)

    local textWid = getTextManager():MeasureStringX(self.font, label)
    local barX = 40 + math.max(120, 30 + textWid + 20) + xoff
    local barW = LastSignal.call(self, "getProgressBarWidth") or 100
    local barH = LastSignal.call(self, "getProgressBarHeight") or 4
    local barCol = charge > 0.5 and GREEN or (charge > 0.2 and ORANGE or RED)
    if self.drawProgressBar then
        self:drawProgressBar(barX, top + (self.itemHgt / 2) - 1, barW, barH, charge, barCol)
    end
    local pct = math.floor(charge * 100 + 0.5) .. " %"
    self:drawText(pct, barX + barW + 8, top + (self.itemHgt - self.fontHgt) / 2, 0.8, 0.85, 0.85, 0.85, self.font)
end
