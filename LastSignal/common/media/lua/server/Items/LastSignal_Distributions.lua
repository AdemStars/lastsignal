-- Last Signal : où trouver les téléphones et les chargeurs dans le monde.
-- Chaque ligne ajoute un objet dans un type de meuble (tiroirs de chambre, bureaux, magasins...).
-- Le nombre est la chance d'apparition (plus il est grand, plus c'est fréquent).
require "Items/ProceduralDistributions"

local LOOT = {
    { "BedroomDresser",      "LastSignal.Nokia2110", 2,   "LastSignal.IPhone", 1.5, "LastSignal.PixelPhone", 1.5, "LastSignal.PhoneCharger", 3 },
    { "BedroomSideTable",    "LastSignal.Nokia2110", 2,   "LastSignal.IPhone", 1.5, "LastSignal.PixelPhone", 1.5, "LastSignal.PhoneCharger", 3 },
    { "LivingRoomSideTable", "LastSignal.Nokia2110", 1,   "LastSignal.IPhone", 0.8, "LastSignal.PixelPhone", 0.8, "LastSignal.PhoneCharger", 2 },
    { "DeskGeneric",         "LastSignal.Nokia2110", 1.5, "LastSignal.IPhone", 1,   "LastSignal.PixelPhone", 1,   "LastSignal.PhoneCharger", 2 },
    { "OfficeDesk",          "LastSignal.Nokia2110", 2,   "LastSignal.IPhone", 1.5, "LastSignal.PixelPhone", 1.5, "LastSignal.PhoneCharger", 3 },
    { "OfficeDeskHome",      "LastSignal.Nokia2110", 2,   "LastSignal.IPhone", 1.5, "LastSignal.PixelPhone", 1.5, "LastSignal.PhoneCharger", 3 },
    { "ElectronicStoreMisc", "LastSignal.Nokia2110", 8,   "LastSignal.IPhone", 6,   "LastSignal.PixelPhone", 6,   "LastSignal.PhoneCharger", 10 },
    { "CrateElectronics",    "LastSignal.Nokia2110", 6,   "LastSignal.IPhone", 4,   "LastSignal.PixelPhone", 4,   "LastSignal.PhoneCharger", 8 },
}

local found = {}
for _, row in ipairs(LOOT) do
    local list = ProceduralDistributions.list[row[1]]
    if list and list.items then
        for i = 2, #row, 2 do
            table.insert(list.items, row[i])
            table.insert(list.items, row[i + 1])
        end
        table.insert(found, row[1])
    end
end
print("[LastSignal] Butin ajouté dans : " .. table.concat(found, ", "))
