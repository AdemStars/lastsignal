-- Last Signal : PROVISOIRE, pour les tests.
-- Le personnage reçoit une fois les trois téléphones chargés et un chargeur.
-- On supprimera ce fichier plus tard : les téléphones se trouvent aussi dans les maisons.
require "LastSignal_Config"

local KIT_VERSION = 2 -- on l'augmente quand on veut redonner le kit (nouveaux objets à tester)

local function giveTestKit()
    local player = getPlayer()
    if not player then return end
    local md = player:getModData()
    if (md.LastSignalKit or 0) >= KIT_VERSION then return end
    md.LastSignalKit = KIT_VERSION
    local inv = player:getInventory()
    for _, fullType in ipairs({ "LastSignal.Nokia2110", "LastSignal.IPhone", "LastSignal.PixelPhone" }) do
        if not inv:containsTypeRecurse(fullType) then
            local phone = inv:AddItem(fullType)
            if phone then LastSignal.setBattery(phone, 1.0) end
        end
    end
    if not inv:containsTypeRecurse(LastSignal.CHARGER_TYPE) then inv:AddItem(LastSignal.CHARGER_TYPE) end
    player:Say("Kit de test Last Signal reçu.")
end

Events.OnGameStart.Add(giveTestKit)
