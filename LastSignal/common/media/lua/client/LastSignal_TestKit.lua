-- Last Signal : PROVISOIRE, pour les tests.
-- Le personnage reçoit une fois les objets du mod (téléphones chargés, chargeurs, gadgets).
-- On supprimera ce fichier avant la publication : tout se trouve aussi dans le monde.
require "LastSignal_Config"

local KIT_VERSION = 9 -- on l'augmente quand on veut redonner le kit (nouveaux objets à tester)

local KIT = {
    "LastSignal.Nokia2110", "LastSignal.IPhone", "LastSignal.PixelPhone",
    "LastSignal.PhoneCharger", "LastSignal.CrankCharger", "LastSignal.Earphones",
    "LastSignal.AudioBook_Cooking", "LastSignal.AudioBook_Electricity", "LastSignal.AudioBook_Carpentry",
    "LastSignal.PrivateRelay", "LastSignal.FlipperZero", "LastSignal.Jammer",
    "LastSignal.MotionSensor", "LastSignal.SmartPlug", "LastSignal.GPSTracker",
    "Base.Screwdriver",
    -- Lot 8
    "LastSignal.Pager", "LastSignal.SignalDetector", "LastSignal.PowerBank", "LastSignal.SolarCharger",
    "LastSignal.BikeDynamo", "LastSignal.PhoneCase", "LastSignal.PhoneScreen", "LastSignal.PhoneBattery",
    "LastSignal.CircuitBoard", "LastSignal.SmallAntenna", "LastSignal.DoorSensor", "LastSignal.SecurityCamera",
    "LastSignal.RadioBridge", "LastSignal.DataServer", "LastSignal.JammerStation", "LastSignal.AntennaKit",
    "LastSignal.SatelliteDish", "LastSignal.AnsweringMachine", "LastSignal.BusinessCard", "LastSignal.PostIt",
    "LastSignal.SmartPlug", "Base.WalkieTalkie2",
    -- Lot 10
    "LastSignal.CarBox", "LastSignal.SmartWatch_Left",
    -- Cartes SIM : une Knox Cellular avec le code PIN 1234, une Riverside Mobile sans code
    "LastSignal.SimCard", "LastSignal.SimCard",
    -- Lot 11 : les 4 portables (batterie pleine, sans mot de passe) et un Macintosh à poser
    "LastSignal.Laptop486", "LastSignal.PowerBook", "LastSignal.Laptop2026", "LastSignal.MacBook",
    "LastSignal.DesktopCompact",
    "LastSignal.ServerRack",
}

local function giveTestKit()
    local player = getPlayer()
    if not player then return end
    local md = player:getModData()
    if (md.LastSignalKit or 0) >= KIT_VERSION then return end
    md.LastSignalKit = KIT_VERSION
    local inv = player:getInventory()
    local wanted = {}
    for _, fullType in ipairs(KIT) do
        wanted[fullType] = (wanted[fullType] or 0) + 1
        if inv:getCountTypeRecurse(fullType) < wanted[fullType] then
            local item = inv:AddItem(fullType)
            if item and LastSignal.getModel(item) then
                LastSignal.setBattery(item, 1.0)
                item:getModData().lsOrigin = "kit" -- pas d'anciens messages sur les téléphones du kit
            end
            if item and fullType == "LastSignal.PowerBank" then item:getModData().charge = 1 end
            if item and LastSignal.OS and LastSignal.OS.MODELS[fullType] then
                item:getModData().lsOrigin = "kit" -- pas de mot de passe ni de virus, batterie pleine
                item:getModData().lsCharge = 1
            end
            if item and fullType == "LastSignal.SimCard" and LastSignal.Sim then
                local first = wanted[fullType] == 1
                local sim = LastSignal.Sim.new(first and "knoxcell" or "riverside", false)
                if first then sim.pin = "1234" end
                item:getModData().sim = sim
                LastSignal.Sim.nameItem(item)
            end
        end
    end
    player:Say("Kit de test Last Signal re\195\167u.")
end

Events.OnGameStart.Add(giveTestKit)
