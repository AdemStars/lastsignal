-- Last Signal : les options du clic droit sur le téléphone.
require "LastSignal_Config"
require "ISUI/ISToolTip"

-- Y a-t-il de l'électricité là où se trouve le joueur ? (réseau de la ville ou générateur)
local function hasPower(player)
    local square = player:getCurrentSquare()
    if square and square:haveElectricity() then return true end
    if square and square:getRoom() and getWorld():isHydroPowerOn() then return true end
    return false
end

local function onTurnOn(phone, playerNum)
    LastSignal.openPhone(phone, getSpecificPlayer(playerNum))
end

local function onCharge(phone, playerNum)
    local player = getSpecificPlayer(playerNum)
    -- Version provisoire : la recharge est instantanée.
    LastSignal.setBattery(phone, 1.0)
    player:Say("Téléphone rechargé.")
end

local function onFillMenu(playerNum, context, items)
    local player = getSpecificPlayer(playerNum)
    for _, entry in ipairs(items) do
        -- "items" mélange des objets seuls et des piles d'objets : on récupère l'objet.
        local item = entry
        if not instanceof(entry, "InventoryItem") then item = entry.items[1] end

        if item and item:getFullType() == LastSignal.PHONE_TYPE then
            local percent = math.floor(LastSignal.getBattery(item) * 100)
            context:addOption("Allumer le téléphone (" .. percent .. " %)", item, onTurnOn, playerNum)

            local hasCharger = player:getInventory():containsTypeRecurse(LastSignal.CHARGER_TYPE)
            local option = context:addOption("Recharger le téléphone", item, onCharge, playerNum)
            if not hasCharger or not hasPower(player) then
                option.notAvailable = true
                local tooltip = ISToolTip:new()
                tooltip:initialise()
                tooltip.description = "Il faut un chargeur et de l'électricité."
                option.toolTip = tooltip
            end
            return
        end
    end
end

Events.OnFillInventoryObjectContextMenu.Add(onFillMenu)
