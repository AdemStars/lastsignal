-- Last Signal : où trouver les objets du mod dans le monde.
-- Chaque ligne ajoute des objets dans un type de meuble (tiroirs de chambre, bureaux, magasins...).
-- Le nombre est la chance d'apparition (plus il est grand, plus c'est fréquent).
-- Options de partie (sandbox) prises en compte :
--   "Époque stricte 1993" : pas d'iPhone, de Pixel Phone, de Flipper Zero ni d'ordinateur de 2026.
--   "Multiplicateur de butin" : multiplie toutes les chances (0 = rien dans le monde).
require "Items/ProceduralDistributions"

local PHONES = { "LastSignal.Nokia2110", 2, "LastSignal.IPhone", 1.5, "LastSignal.PixelPhone", 1.5, "LastSignal.PhoneCharger", 3, "LastSignal.Earphones", 1.5 }

local BOOKS = {}
for _, b in ipairs({ "Carpentry", "Cooking", "Farming", "FirstAid", "Electricity", "Mechanics",
                     "Tailoring", "Fishing", "Trapping", "Foraging", "Metalwork" }) do
    table.insert(BOOKS, "LastSignal.AudioBook_" .. b)
    table.insert(BOOKS, 0.6)
end

local LOOT = {
    -- Maisons
    { "BedroomDresser",      PHONES },
    { "BedroomSideTable",    PHONES, { "LastSignal.AudioBook_Cooking", 0.5, "LastSignal.AudioBook_Farming", 0.5 } },
    { "LivingRoomSideTable", { "LastSignal.Nokia2110", 1, "LastSignal.IPhone", 0.8, "LastSignal.PixelPhone", 0.8, "LastSignal.PhoneCharger", 2 } },
    { "LivingRoomShelf",     BOOKS },
    { "DeskGeneric",         { "LastSignal.Nokia2110", 1.5, "LastSignal.IPhone", 1, "LastSignal.PixelPhone", 1, "LastSignal.PhoneCharger", 2, "LastSignal.Earphones", 1 } },
    { "OfficeDesk",          PHONES },
    { "OfficeDeskHome",      PHONES, { "LastSignal.SmartPlug", 0.5 } },
    -- Livres audio : librairies et bibliothèques
    { "BookstoreBooks",      BOOKS },
    { "LibraryBooks",        BOOKS },
    { "CrateBooks",          BOOKS },
    -- Magasins et caisses d'électronique
    { "ElectronicStoreMisc", { "LastSignal.Nokia2110", 8, "LastSignal.IPhone", 6, "LastSignal.PixelPhone", 6, "LastSignal.PhoneCharger", 10,
                               "LastSignal.Earphones", 8, "LastSignal.CrankCharger", 3, "LastSignal.MotionSensor", 3, "LastSignal.SmartPlug", 4,
                               "LastSignal.GPSTracker", 1.5, "LastSignal.PrivateRelay", 1, "LastSignal.Jammer", 0.5, "LastSignal.FlipperZero", 0.3 } },
    { "CrateElectronics",    { "LastSignal.Nokia2110", 6, "LastSignal.IPhone", 4, "LastSignal.PixelPhone", 4, "LastSignal.PhoneCharger", 8,
                               "LastSignal.Earphones", 5, "LastSignal.CrankCharger", 2, "LastSignal.MotionSensor", 2, "LastSignal.SmartPlug", 3,
                               "LastSignal.GPSTracker", 1, "LastSignal.PrivateRelay", 0.8, "LastSignal.Jammer", 0.4, "LastSignal.FlipperZero", 0.2 } },
    -- Camping, outils, armée, police
    { "CampingStoreGear",    { "LastSignal.CrankCharger", 4, "LastSignal.PrivateRelay", 1 } },
    { "GarageTools",         { "LastSignal.CrankCharger", 1, "LastSignal.GPSTracker", 0.5 } },
    { "ArmyStorageElectronics", { "LastSignal.PrivateRelay", 3, "LastSignal.Jammer", 2, "LastSignal.CrankCharger", 3 } },
    { "PoliceStorageGuns",   { "LastSignal.GPSTracker", 1, "LastSignal.Jammer", 0.5 } },
    { "SecurityLockers",     { "LastSignal.MotionSensor", 3, "LastSignal.Nokia2110", 1, "LastSignal.DoorSensor", 3, "LastSignal.SecurityCamera", 1.5 } },
    -- Lot 8 : gadgets, pièces, installations, histoire
    { "BedroomDresser",      { "LastSignal.Pager", 1, "LastSignal.PhoneCase", 0.8, "LastSignal.PostIt", 1 } },
    { "LivingRoomSideTable", { "LastSignal.AnsweringMachine", 1.2, "LastSignal.BusinessCard", 1.5, "LastSignal.PostIt", 1.5 } },
    { "KitchenCounter",      { "LastSignal.PostIt", 1 } },
    { "DeskGeneric",         { "LastSignal.BusinessCard", 2, "LastSignal.PostIt", 2, "LastSignal.Pager", 1, "LastSignal.PowerBank", 0.8 } },
    { "OfficeDesk",          { "LastSignal.BusinessCard", 3, "LastSignal.Pager", 1.5, "LastSignal.AnsweringMachine", 0.8 } },
    { "ElectronicStoreMisc", { "LastSignal.Pager", 6, "LastSignal.PowerBank", 5, "LastSignal.SolarCharger", 2, "LastSignal.PhoneCase", 5,
                               "LastSignal.PhoneScreen", 3, "LastSignal.PhoneBattery", 4, "LastSignal.CircuitBoard", 4, "LastSignal.SmallAntenna", 3,
                               "LastSignal.DoorSensor", 3, "LastSignal.SecurityCamera", 2, "LastSignal.SignalDetector", 1.5,
                               "LastSignal.AnsweringMachine", 3, "LastSignal.RadioBridge", 0.5 } },
    { "CrateElectronics",    { "LastSignal.PhoneScreen", 3, "LastSignal.PhoneBattery", 3, "LastSignal.CircuitBoard", 5, "LastSignal.SmallAntenna", 4,
                               "LastSignal.PowerBank", 2, "LastSignal.DataServer", 0.3, "LastSignal.SatelliteDish", 0.2, "LastSignal.AntennaKit", 0.2,
                               "LastSignal.ServerRack", 0.1 } },
    { "CampingStoreGear",    { "LastSignal.SolarCharger", 3, "LastSignal.PowerBank", 2, "LastSignal.PhoneCase", 2 } },
    { "BikeStore",           { "LastSignal.BikeDynamo", 5 } },
    { "GarageTools",         { "LastSignal.BikeDynamo", 0.8, "LastSignal.SmallAntenna", 0.5 } },
    { "ArmyStorageElectronics", { "LastSignal.SatelliteDish", 1.5, "LastSignal.RadioBridge", 2, "LastSignal.JammerStation", 1,
                               "LastSignal.SignalDetector", 2, "LastSignal.AntennaKit", 1, "LastSignal.SolarCharger", 2 } },
    { "PoliceStorageGuns",   { "LastSignal.SignalDetector", 1, "LastSignal.Pager", 2 } },
    -- Lot 10 : boîtier connecté des voitures, montre connectée
    { "ElectronicStoreMisc", { "LastSignal.CarBox", 3, "LastSignal.SmartWatch_Left", 3 } },
    { "CrateElectronics",    { "LastSignal.CarBox", 2, "LastSignal.SmartWatch_Left", 1.5 } },
    { "GarageTools",         { "LastSignal.CarBox", 1 } },
    { "BedroomDresser",      { "LastSignal.SmartWatch_Left", 0.4 } },
    { "BedroomSideTable",    { "LastSignal.SmartWatch_Left", 0.4 } },
    -- Cartes SIM : magasins d'électronique, bureaux, tiroirs (souvent avec un code PIN)
    { "ElectronicStoreMisc", { "LastSignal.SimCard", 8 } },
    { "CrateElectronics",    { "LastSignal.SimCard", 4 } },
    { "DeskGeneric",         { "LastSignal.SimCard", 1.5 } },
    { "OfficeDesk",          { "LastSignal.SimCard", 1.5 } },
    { "BedroomDresser",      { "LastSignal.SimCard", 0.8 } },
    -- Lot 11 : ordinateurs (portables dans les bureaux, PC fixes dans les magasins et les réserves)
    { "ElectronicStoreMisc", { "LastSignal.Laptop486", 2, "LastSignal.PowerBook", 1.5, "LastSignal.Laptop2026", 0.8, "LastSignal.MacBook", 0.6,
                               "LastSignal.DesktopPC486", 1.5, "LastSignal.DesktopCompact", 1, "LastSignal.DesktopTower2026", 0.4,
                               "LastSignal.DesktopAllInOne2026", 0.3 } },
    { "CrateElectronics",    { "LastSignal.Laptop486", 1, "LastSignal.PowerBook", 0.8, "LastSignal.Laptop2026", 0.4, "LastSignal.MacBook", 0.3,
                               "LastSignal.DesktopPC486", 1, "LastSignal.DesktopCompact", 0.6 } },
    { "OfficeDesk",          { "LastSignal.Laptop486", 0.6, "LastSignal.PowerBook", 0.4, "LastSignal.Laptop2026", 0.2, "LastSignal.MacBook", 0.15 } },
    { "OfficeDeskHome",      { "LastSignal.Laptop486", 0.5, "LastSignal.PowerBook", 0.4, "LastSignal.Laptop2026", 0.2, "LastSignal.MacBook", 0.2 } },
    { "SchoolLockers",       { "LastSignal.PowerBook", 0.2 } },
}

-- Dans les poches des zombies : téléphones, bipeurs, écouteurs, numéros griffonnés.
local ZOMBIE = { "LastSignal.Nokia2110", 1.2, "LastSignal.IPhone", 0.7, "LastSignal.PixelPhone", 0.7,
    "LastSignal.Earphones", 0.6, "LastSignal.Pager", 0.6, "LastSignal.BusinessCard", 0.8, "LastSignal.PostIt", 0.6,
    "LastSignal.PhoneCharger", 0.2, "LastSignal.PowerBank", 0.2, "LastSignal.SmartWatch_Left", 0.3, "LastSignal.SimCard", 0.5 }

-- Boîtes à gants : chargeurs, téléphone oublié, traceur GPS.
local GLOVEBOX = { "LastSignal.PhoneCharger", 3, "LastSignal.Nokia2110", 1, "LastSignal.IPhone", 0.6, "LastSignal.PixelPhone", 0.6,
    "LastSignal.Earphones", 1, "LastSignal.GPSTracker", 0.3, "LastSignal.BusinessCard", 1, "LastSignal.CarBox", 0.3 }

-- Objets impossibles en 1993 (retirés si l'option "Époque stricte" est cochée).
local MODERN = { ["LastSignal.IPhone"] = true, ["LastSignal.PixelPhone"] = true, ["LastSignal.FlipperZero"] = true,
    ["LastSignal.PowerBank"] = true, ["LastSignal.SmartWatch_Left"] = true,
    ["LastSignal.Laptop2026"] = true, ["LastSignal.MacBook"] = true, ["LastSignal.DesktopTower2026"] = true,
    ["LastSignal.DesktopAllInOne2026"] = true }

local function addLoot()
    local vars = SandboxVars and SandboxVars.LastSignal
    local strict = vars and vars.StrictEra == true
    local mult = (vars and vars.LootMultiplier) or 1.0
    if mult <= 0 then
        print("[LastSignal] Multiplicateur de butin \195\160 0 : aucun objet ajout\195\169.")
        return
    end
    local found = {}
    for _, row in ipairs(LOOT) do
        local list = ProceduralDistributions.list[row[1]]
        if list and list.items then
            for r = 2, #row do
                local entries = row[r]
                for i = 1, #entries, 2 do
                    if not (strict and MODERN[entries[i]]) then
                        table.insert(list.items, entries[i])
                        table.insert(list.items, entries[i + 1] * mult)
                    end
                end
            end
            table.insert(found, row[1])
        end
    end
    -- Sur les zombies (poches) et dans les boîtes à gants des voitures.
    local function addTo(tbl, name, entries)
        if not (tbl and tbl.items) then return end
        for i = 1, #entries, 2 do
            if not (strict and MODERN[entries[i]]) then
                table.insert(tbl.items, entries[i])
                table.insert(tbl.items, entries[i + 1] * mult)
            end
        end
        table.insert(found, name)
    end
    local all = SuburbsDistributions and SuburbsDistributions.all
    if all then
        addTo(all.inventorymale, "zombies (hommes)", ZOMBIE)
        addTo(all.inventoryfemale, "zombies (femmes)", ZOMBIE)
    end
    if VehicleDistributions then
        addTo(VehicleDistributions.GloveBox, "bo\195\174tes \195\160 gants", GLOVEBOX)
    end
    print("[LastSignal] Butin ajout\195\169 dans : " .. table.concat(found, ", ") .. (strict and " (\195\169poque stricte 1993)" or ""))
end

-- Les options de partie ne sont connues qu'au moment de la fusion des listes de butin.
if Events.OnPreDistributionMerge then
    Events.OnPreDistributionMerge.Add(addLoot)
else
    addLoot()
end
