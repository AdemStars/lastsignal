-- Last Signal : version française des objets (carte Project France) et baie de serveurs.
-- Sur une carte française, les mêmes objets prennent un autre modèle 3D et une autre icône :
-- chargeur et prise connectée à prise ronde, répondeur en français avec prise en T, bipeur,
-- carte de visite. Option de la partie "Version française des objets" (LastSignal.FranceMode) :
-- 1 = automatique (carte ou mod "France" actif), 2 = toujours, 3 = jamais.
require "LastSignal_Config"

-- ---------- Baie de serveurs : n'accepte que les serveurs de données ----------
AcceptItemFunction = AcceptItemFunction or {}
function AcceptItemFunction.LastSignalServerRack(container, item)
    return item ~= nil and item:getFullType() == "LastSignal.DataServer"
end

-- ---------- Carte française ? ----------
local function hasFrance(text)
    return text ~= nil and string.find(string.lower(tostring(text)), "france", 1, true) ~= nil
end

function LastSignal.isFrance()
    local mode = LastSignal.option("FranceMode", 1)
    if mode == 2 then return true end
    if mode == 3 then return false end
    local world = getWorld and getWorld()
    if world and hasFrance(LastSignal.call(world, "getMap")) then return true end
    local mods = getActivatedMods and getActivatedMods()
    if mods then
        for i = 0, mods:size() - 1 do
            if hasFrance(mods:get(i)) then return true end
        end
    end
    return false
end

-- Objet -> { modèle au sol, modèle en main (ou nil), icône }
local FR = {
    PhoneCharger     = { "PhoneCharger_FR_Ground", nil, "PhoneCharger_FR" },
    SmartPlug        = { "SmartPlug_FR_Ground", nil, "SmartPlug_FR" },
    AnsweringMachine = { "AnsweringMachine_FR_Ground", nil, "AnsweringMachine_FR" },
    BusinessCard     = { "BusinessCard_FR_Ground", nil, "BusinessCard_FR" },
    Pager            = { "Pager_FR_Ground", "Pager_FR_Hand", "Pager_FR" },
}

local applied = false
local function applyFrance()
    if applied or not LastSignal.isFrance() then return end
    applied = true
    local sm = getScriptManager()
    for name, v in pairs(FR) do
        local item = sm:getItem("LastSignal." .. name)
        if item then
            item:DoParam("WorldStaticModel = LastSignal." .. v[1])
            if v[2] then item:DoParam("StaticModel = LastSignal." .. v[2]) end
            item:DoParam("Icon = " .. v[3])
        end
    end
    print("Last Signal : objets en version fran\195\167aise")
end

-- Avant le chargement des objets de la sauvegarde, et encore au début de la partie (par sécurité).
Events.OnInitWorld.Add(applyFrance)
Events.OnGameStart.Add(applyFrance)
