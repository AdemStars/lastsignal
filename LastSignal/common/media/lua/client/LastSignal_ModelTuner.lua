-- Last Signal : PROVISOIRE, pour les tests. Outil de réglage des modèles 3D.
-- Clic droit sur un objet du mod > "[Test] Régler le modèle 3D".
-- On déplace, tourne et agrandit le modèle dans la main (ou posé au sol) et on voit
-- le résultat tout de suite. Les réglages sont gardés dans la sauvegarde et écrits
-- dans console.txt (lignes "LS_MODEL") : Claude les recopie ensuite dans
-- media/scripts/LastSignal_models.txt. On supprimera ce fichier avant la publication.
require "LastSignal_Config"
require "ISUI/ISCollapsableWindow"
require "ISUI/ISButton"
require "TimedActions/ISTimedActionQueue"
require "TimedActions/ISEquipWeaponAction"

LS_ModelTuner = ISCollapsableWindow:derive("LS_ModelTuner")
local T = {}

-- ---------- Lire / écrire un réglage dans le script du modèle ----------
local function vget(v, i)
    local names = { "x", "y", "z" }
    local r = LastSignal.call(v, names[i + 1])
    if type(r) == "number" then return r end
    return LastSignal.call(v, "get", i) or 0
end

local function modelScript(name)
    if not name or name == "" then return nil end
    local sm = getScriptManager()
    local ms = LastSignal.call(sm, "getModelScript", name)
    if not ms and not string.find(name, "%.") then ms = LastSignal.call(sm, "getModelScript", "LastSignal." .. name) end
    return ms
end

local function attachment(ms, id)
    return ms and LastSignal.call(ms, "getAttachmentById", id)
end

-- Réglage lu dans le script : { o = {x,y,z}, r = {x,y,z}, s = taille }
local function read(att)
    local o, r = att:getOffset(), att:getRotate()
    return { o = { vget(o, 0), vget(o, 1), vget(o, 2) }, r = { vget(r, 0), vget(r, 1), vget(r, 2) },
             s = LastSignal.call(att, "getScale") or 1 }
end

local function write(att, t)
    att:getOffset():set(t.o[1], t.o[2], t.o[3])
    att:getRotate():set(t.r[1], t.r[2], t.r[3])
    LastSignal.call(att, "setScale", t.s)
end

-- La main gauche (Bip01_Prop2) = la main droite avec le décalage de côté inversé.
local function apply(modelName, mode, t)
    local ms = modelScript(modelName)
    if not ms then return false end
    if mode == "hand" then
        local a1, a2 = attachment(ms, "Bip01_Prop1"), attachment(ms, "Bip01_Prop2")
        if a1 then write(a1, t) end
        if a2 then write(a2, { o = { -t.o[1], t.o[2], t.o[3] }, r = t.r, s = t.s }) end
    else
        local a = attachment(ms, "world")
        if a then write(a, t) end
    end
    return true
end

local function store()
    return ModData.getOrCreate("LastSignalModelTune")
end

local function fmt(n)
    return string.format("%.4f", n)
end

local function logLine(modelName, t)
    return "LS_MODEL " .. modelName .. " offset = " .. fmt(t.o[1]) .. " " .. fmt(t.o[2]) .. " " .. fmt(t.o[3])
        .. ", rotate = " .. fmt(t.r[1]) .. " " .. fmt(t.r[2]) .. " " .. fmt(t.r[3]) .. ", scale = " .. fmt(t.s)
end

-- Au chargement de la partie : on remet les réglages déjà faits.
local function reapply()
    for name, e in pairs(store()) do
        if type(e) == "table" and e.t then apply(name, e.mode, e.t) end
    end
end
Events.OnGameStart.Add(reapply)

local function refresh(p)
    LastSignal.call(p, "resetEquippedHandsModels")
    LastSignal.call(p, "resetModelNextFrame")
end

-- ---------- La fenêtre ----------
local ROWS = {
    { "D\195\169calage X (c\195\180t\195\169)", "o", 1, 0.005 },
    { "D\195\169calage Y", "o", 2, 0.005 },
    { "D\195\169calage Z", "o", 3, 0.005 },
    { "Rotation X", "r", 1, 15 },
    { "Rotation Y", "r", 2, 15 },
    { "Rotation Z", "r", 3, 15 },
}

function LS_ModelTuner:new(item, player)
    local o = ISCollapsableWindow.new(self, 80, 120, 330, 420)
    o.item = item
    o.player = player
    o.title = "R\195\169glage du mod\195\168le 3D (test)"
    o.mode = "hand"
    o.fine = false
    o.resizable = false
    return o
end

function LS_ModelTuner:modelName()
    local n = (self.mode == "hand") and self.item:getStaticModel() or self.item:getWorldStaticModel()
    return n
end

function LS_ModelTuner:current()
    local name = self:modelName()
    local ms = modelScript(name)
    if not ms then return nil end
    local att = attachment(ms, self.mode == "hand" and "Bip01_Prop1" or "world")
    if not att then return nil end
    return read(att)
end

function LS_ModelTuner:change(fn)
    local name = self:modelName()
    local t = self:current()
    if not t then return end
    fn(t)
    apply(name, self.mode, t)
    store()[name] = { mode = self.mode, t = t }
    print(logLine(name, t))
    refresh(self.player)
end

function LS_ModelTuner:createChildren()
    ISCollapsableWindow.createChildren(self)
    local y = 26
    local function btn(x, w, label, fn)
        local b = ISButton:new(x, y, w, 22, label, self, function() fn() end)
        b:initialise()
        self:addChild(b)
        return b
    end
    self.modeBtn = btn(10, 150, "", function()
        self.mode = (self.mode == "hand") and "ground" or "hand"
    end)
    self.fineBtn = btn(170, 150, "", function() self.fine = not self.fine end)
    y = y + 30
    self.rowY = {}
    for i, row in ipairs(ROWS) do
        self.rowY[i] = y
        btn(170, 34, "-", function()
            self:change(function(t) t[row[2]][row[3]] = t[row[2]][row[3]] - row[4] * (self.fine and 0.2 or 1) end)
        end)
        btn(210, 34, "+", function()
            self:change(function(t) t[row[2]][row[3]] = t[row[2]][row[3]] + row[4] * (self.fine and 0.2 or 1) end)
        end)
        y = y + 28
    end
    self.scaleY = y
    btn(170, 34, "-", function() self:change(function(t) t.s = t.s / (self.fine and 1.05 or 1.25) end) end)
    btn(210, 34, "+", function() self:change(function(t) t.s = t.s * (self.fine and 1.05 or 1.25) end) end)
    y = y + 36
    btn(10, 150, "Prendre en main droite", function()
        ISTimedActionQueue.add(ISEquipWeaponAction:new(self.player, self.item, 10, true, false))
    end)
    btn(170, 150, "Prendre en main gauche", function()
        ISTimedActionQueue.add(ISEquipWeaponAction:new(self.player, self.item, 10, false, false))
    end)
    y = y + 28
    btn(10, 150, "Remettre \195\160 z\195\169ro", function()
        self:change(function(t) t.o = { 0, 0, 0 }; t.r = { 0, 0, 0 }; t.s = 1 end)
    end)
    btn(170, 150, "\195\137crire dans console.txt", function()
        local t = self:current()
        if t then print(logLine(self:modelName(), t)) end
        self.player:Say("R\195\169glage \195\169crit dans console.txt")
    end)
    y = y + 34
    self.helpY = y
end

function LS_ModelTuner:prerender()
    ISCollapsableWindow.prerender(self)
    self.modeBtn:setTitle(self.mode == "hand" and "R\195\169gler : dans la main" or "R\195\169gler : pos\195\169 au sol")
    self.fineBtn:setTitle(self.fine and "Pas : fin" or "Pas : normal")
end

function LS_ModelTuner:render()
    ISCollapsableWindow.render(self)
    local t = self:current()
    if not t then
        self:drawText("Pas de mod\195\168le pour cet objet.", 10, 60, 1, 0.5, 0.5, 1, UIFont.Small)
        return
    end
    for i, row in ipairs(ROWS) do
        local v = t[row[2]][row[3]]
        self:drawText(row[1] .. " : " .. (row[2] == "o" and fmt(v) or string.format("%.0f", v)), 10, self.rowY[i] + 3, 1, 1, 1, 1, UIFont.Small)
    end
    self:drawText("Taille : " .. string.format("%.3f", t.s), 10, self.scaleY + 3, 1, 1, 1, 1, UIFont.Small)
    self:drawText(tostring(self:modelName()), 10, self.helpY, 0.7, 0.7, 0.7, 1, UIFont.Small)
    self:drawText("Main : prendre l'objet en main.", 10, self.helpY + 18, 0.7, 0.7, 0.7, 1, UIFont.Small)
    self:drawText("Sol : poser l'objet par terre.", 10, self.helpY + 36, 0.7, 0.7, 0.7, 1, UIFont.Small)
end

function LS_ModelTuner.open(item, player)
    if LS_ModelTuner.instance then LS_ModelTuner.instance:close() end
    local w = LS_ModelTuner:new(item, player)
    w:initialise()
    w:addToUIManager()
    LS_ModelTuner.instance = w
end

function LS_ModelTuner:close()
    ISCollapsableWindow.close(self)
    self:removeFromUIManager()
    if LS_ModelTuner.instance == self then LS_ModelTuner.instance = nil end
end

local function onFillMenu(playerNum, context, items)
    for _, entry in ipairs(items) do
        local item = entry
        if not instanceof(entry, "InventoryItem") then item = entry.items[1] end
        if item and string.sub(item:getFullType(), 1, 11) == "LastSignal." then
            local w = item:getWorldStaticModel()
            if w and string.find(w, "LastSignal", 1, true) then
                context:addOption("[Test] R\195\169gler le mod\195\168le 3D", item, LS_ModelTuner.open, getSpecificPlayer(playerNum))
            end
            return
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(onFillMenu)
