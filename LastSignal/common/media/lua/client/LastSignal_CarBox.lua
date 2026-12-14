-- Last Signal : le boîtier connecté des voitures.
-- Sans boîtier, la clé copiée dans le téléphone ne sert à rien : il faut d'abord en installer un
-- dans la voiture (clic droit sur la voiture, boîtier + tournevis, Électricité 1).
-- Avec le boîtier : ouvrir / fermer à distance (30 m), démarrer au volant sans la vraie clé,
-- retrouver la voiture (dernière position connue).
require "LastSignal_Config"
require "LastSignal_World"
require "Vehicles/ISUI/ISVehicleMenu"
require "ISUI/ISToolTip"
require "TimedActions/LS_Action"

LastSignal.CarBox = LastSignal.CarBox or {}
local B = LastSignal.CarBox

B.ITEM = "LastSignal.CarBox"
B.REACH = 4      -- pour installer : tout contre la voiture
B.REMOTE = 30    -- portée de la télécommande (ouvrir / fermer)

function B.has(vehicle)
    if not vehicle then return false end
    local md = LastSignal.call(vehicle, "getModData")
    return md ~= nil and md.lsBox == true
end

-- Le joueur a-t-il cette clé dans un de ses téléphones (copiée ou partagée) ?
function B.phoneHasKey(player, keyId)
    if not keyId or keyId == -1 then return false end
    for _, ph in ipairs(LastSignal.findPhones(player)) do
        if LastSignal.getBattery(ph) > 0 then
            for _, k in ipairs(ph:getModData().keys or {}) do
                if k.id == keyId then return true end
            end
        end
    end
    for _, k in ipairs(player:getModData().LastSignalSharedKeys or {}) do
        if k.id == keyId then return true end
    end
    return false
end

-- La voiture de cette clé, si elle est chargée autour du joueur (dans "maxDist" cases).
function B.vehicleFor(player, keyId, maxDist)
    local inside = LastSignal.call(player, "getVehicle")
    if inside and inside:getKeyId() == keyId then return inside, 0 end
    local best, bestD = nil, maxDist or B.REMOTE
    for _, v in ipairs(LastSignal.loadedVehicles()) do
        if v:getKeyId() == keyId then
            local d = LastSignal.distance(player:getX(), player:getY(), v:getX(), v:getY())
            if d <= bestD then best, bestD = v, d end
        end
    end
    return best, bestD
end

-- ---------- Clic droit sur la voiture : installer / retirer le boîtier ----------
local function install(player, vehicle)
    LastSignal.doAction(player, 450, "VehicleWorkOnMid", function(p)
        local box = p:getInventory():getFirstTypeRecurse(B.ITEM)
        if not box then return end
        box:getContainer():Remove(box)
        LastSignal.send(p, "carBox", { vehicle = vehicle:getId(), on = true })
        LastSignal.addXP(p, Perks.Electricity, 5)
    end)
end

local function uninstall(player, vehicle)
    LastSignal.doAction(player, 300, "VehicleWorkOnMid", function(p)
        p:getInventory():AddItem(B.ITEM)
        LastSignal.send(p, "carBox", { vehicle = vehicle:getId(), on = false })
    end)
end

local function disable(opt, text)
    opt.notAvailable = true
    local tip = ISToolTip:new()
    tip:initialise()
    tip.description = text
    opt.toolTip = tip
end

local original = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(player, context, vehicle, test)
    local result = original(player, context, vehicle, test)
    if test then return result end
    local p = getSpecificPlayer(player)
    if not p or LastSignal.distance(p:getX(), p:getY(), vehicle:getX(), vehicle:getY()) > B.REACH then return result end
    local inv = p:getInventory()
    if B.has(vehicle) then
        local opt = context:addOption("Retirer le bo\195\174tier connect\195\169", p, uninstall, vehicle)
        if not inv:containsTypeRecurse("Base.Screwdriver") then disable(opt, "Il faut un tournevis.") end
    elseif inv:containsTypeRecurse(B.ITEM) then
        local opt = context:addOption("Installer le bo\195\174tier connect\195\169", p, install, vehicle)
        if not inv:containsTypeRecurse("Base.Screwdriver") or LastSignal.perkLevel(p, Perks.Electricity) < 1 then
            disable(opt, "Il faut un tournevis et \195\137lectricit\195\169 1.")
        else
            local tip = ISToolTip:new()
            tip:initialise()
            tip.description = "Permet d'ouvrir, fermer, d\195\169marrer et retrouver la voiture avec l'app Cl\195\169s du t\195\169l\195\169phone."
            opt.toolTip = tip
        end
    end
    return result
end

-- ---------- Démarrer au volant avec la clé du téléphone (touche de démarrage du jeu) ----------
-- Le jeu demande la vraie clé : si la voiture a un boîtier et que le téléphone a sa clé, ça suffit.
-- (ISStartVehicleEngine est dans "shared" : il est déjà chargé quand ce fichier client se lit.)
if ISStartVehicleEngine and ISStartVehicleEngine.complete then
    local complete = ISStartVehicleEngine.complete
    function ISStartVehicleEngine:complete()
        local v = self.character and self.character:getVehicle()
        if v and v:isDriver(self.character) and not v:isHotwired() and B.has(v)
            and not self.character:getInventory():haveThisKeyId(v:getKeyId())
            and B.phoneHasKey(self.character, v:getKeyId()) then
            v:tryStartEngine(true)
            return true
        end
        return complete(self)
    end
end

-- ---------- Dernière position connue des voitures équipées ----------
-- Toutes les 10 minutes de jeu : les voitures chargées autour du joueur donnent leur position.
local function remember()
    local p = getPlayer()
    if not p then return end
    local md = p:getModData()
    md.LastSignalCars = md.LastSignalCars or {}
    for _, v in ipairs(LastSignal.loadedVehicles()) do
        if B.has(v) then
            md.LastSignalCars[tostring(v:getKeyId())] = { x = math.floor(v:getX()), y = math.floor(v:getY()), h = LastSignal.hours() }
        end
    end
end
B.remember = remember
Events.EveryTenMinutes.Add(remember)

function B.lastPosition(player, keyId)
    local cars = player:getModData().LastSignalCars
    return cars and cars[tostring(keyId)] or nil
end
