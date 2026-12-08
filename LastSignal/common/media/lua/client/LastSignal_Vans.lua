-- Last Signal : les camions de télévision (avec leur parabole) deviennent des relais mobiles.
-- Clic droit près du camion : "Déployer l'antenne". Le relais marche tant que le camion ne bouge pas
-- et qu'il a du courant (moteur allumé, ou batterie chargée à plus de 20 %).
require "LastSignal_Config"
require "LastSignal_World"
require "Vehicles/ISUI/ISVehicleMenu"
require "ISUI/ISToolTip"
require "TimedActions/LS_Action"

local W = LastSignal.World

-- Distance maximale (en cases, depuis le centre du camion) pour avoir l'option du clic droit.
-- Un camion fait environ 5 cases de long : 4 cases = on touche la carrosserie.
LastSignal.VAN_REACH = 4

-- Les camions régie du jeu de base (Base.VanRadio, Base.VanRadio_3N...).
function LastSignal.isNewsVan(vehicle)
    local name = LastSignal.call(vehicle, "getScriptName") or ""
    name = string.lower(name)
    if string.find(name, "burnt") or string.find(name, "smashed") then return false end
    return string.find(name, "vanradio") ~= nil or string.find(name, "news") ~= nil or string.find(name, "tvvan") ~= nil
end

local function relayId(vehicle)
    return "van_" .. tostring(LastSignal.vehicleKey and LastSignal.vehicleKey(vehicle) or LastSignal.call(vehicle, "getId"))
end

-- Le camion a-t-il du courant ?
local function hasPower(vehicle)
    if LastSignal.call(vehicle, "isEngineRunning") == true then return true end
    local charge = LastSignal.call(vehicle, "getBatteryCharge")
    if charge == nil then
        local part = LastSignal.call(vehicle, "getPartById", "Battery")
        local item = LastSignal.call(part, "getInventoryItem")
        charge = LastSignal.call(item, "getCurrentUsesFloat") or LastSignal.call(item, "getUsedDelta") or 0
    end
    return charge > 0.2
end
LastSignal.vanHasPower = hasPower

local function deploy(player, vehicle)
    if not hasPower(vehicle) then
        player:Say("Pas de courant : il faut d\195\169marrer le camion ou recharger sa batterie.")
        return
    end
    LastSignal.doAction(player, 300, "Craft", function()
        LastSignal.send(player, "vanRelay", { id = relayId(vehicle), on = true,
            x = math.floor(vehicle:getX()), y = math.floor(vehicle:getY()), z = 0 })
        LastSignal.notify(player, "Antenne d\195\169ploy\195\169e : relais mobile en service")
    end)
end

local function fold(player, vehicle)
    LastSignal.send(player, "vanRelay", { id = relayId(vehicle), on = false })
    LastSignal.notify(player, "Antenne repli\195\169e")
end

local original = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(player, context, vehicle, test)
    local result = original(player, context, vehicle, test)
    if test or not LastSignal.isNewsVan(vehicle) then return result end
    local playerObj = getSpecificPlayer(player)
    -- Il faut être tout contre le camion (le jeu propose le menu du véhicule même de loin).
    if not playerObj or LastSignal.distance(playerObj:getX(), playerObj:getY(), vehicle:getX(), vehicle:getY()) > LastSignal.VAN_REACH then
        return result
    end
    local r = W.data().relays[relayId(vehicle)]
    if r and r.powered then
        context:addOption("Replier l'antenne du camion", playerObj, fold, vehicle)
    else
        local opt = context:addOption("D\195\169ployer l'antenne (relais mobile)", playerObj, deploy, vehicle)
        if not hasPower(vehicle) then
            opt.notAvailable = true
            local tip = ISToolTip:new()
            tip:initialise()
            tip.description = "Il faut d\195\169marrer le camion ou une batterie charg\195\169e \195\160 plus de 20 %."
            opt.toolTip = tip
        end
    end
    return result
end

-- Toutes les 10 minutes : un camion qui a bougé ou qui n'a plus de courant coupe son relais.
local function checkVans()
    local player = getPlayer()
    if not player then return end
    local relays = W.data().relays
    for _, v in ipairs(LastSignal.loadedVehicles()) do
        local r = relays[relayId(v)]
        if r and r.powered then
            local moved = LastSignal.distance(r.x, r.y, v:getX(), v:getY()) > 4
            if moved or not hasPower(v) then
                LastSignal.send(player, "vanRelay", { id = r.id, on = false })
                LastSignal.notify(player, moved and "Le camion a boug\195\169 : relais mobile coup\195\169" or "Le camion n'a plus de courant : relais mobile coup\195\169")
            end
        end
    end
end
Events.EveryTenMinutes.Add(checkVans)
