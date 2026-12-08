-- Last Signal : PROVISOIRE, pour les tests.
-- Le personnage reçoit une fois les objets du mod (téléphones chargés, chargeurs, gadgets).
-- On supprimera ce fichier avant la publication : tout se trouve aussi dans le monde.
require "LastSignal_Config"

local KIT_VERSION = 3 -- on l'augmente quand on veut redonner le kit (nouveaux objets à tester)

local KIT = {
    "LastSignal.Nokia2110", "LastSignal.IPhone", "LastSignal.PixelPhone",
    "LastSignal.PhoneCharger", "LastSignal.CrankCharger", "LastSignal.Earphones",
    "LastSignal.AudioBook_Cooking", "LastSignal.AudioBook_Electricity", "LastSignal.AudioBook_Carpentry",
    "LastSignal.PrivateRelay", "LastSignal.FlipperZero", "LastSignal.Jammer",
    "LastSignal.MotionSensor", "LastSignal.SmartPlug", "LastSignal.GPSTracker",
    "Base.Screwdriver",
}

local function giveTestKit()
    local player = getPlayer()
    if not player then return end
    local md = player:getModData()
    if (md.LastSignalKit or 0) >= KIT_VERSION then return end
    md.LastSignalKit = KIT_VERSION
    local inv = player:getInventory()
    for _, fullType in ipairs(KIT) do
        if not inv:containsTypeRecurse(fullType) then
            local item = inv:AddItem(fullType)
            if item and LastSignal.getModel(item) then LastSignal.setBattery(item, 1.0) end
        end
    end
    player:Say("Kit de test Last Signal reçu.")
end

Events.OnGameStart.Add(giveTestKit)
