-- Last Signal : la batterie se vide toutes les minutes de jeu.
require "LastSignal_Config"

local function drainPhones()
    local player = getPlayer()
    if not player then return end

    -- On cherche tous les téléphones dans l'inventaire (y compris dans les sacs).
    local phones = player:getInventory():getAllTypeRecurse(LastSignal.PHONE_TYPE)
    for i = 0, phones:size() - 1 do
        local phone = phones:get(i)
        local data = phone:getModData()
        local battery = LastSignal.getBattery(phone)

        local drain = LastSignal.DRAIN_STANDBY
        if data.screenOn then drain = drain + LastSignal.DRAIN_SCREEN_ON end
        if phone:isActivated() then drain = drain + LastSignal.DRAIN_LAMP_ON end

        LastSignal.setBattery(phone, battery - drain)

        -- Batterie vide : tout s'éteint.
        if LastSignal.getBattery(phone) <= 0 then
            data.screenOn = false
            if phone:isActivated() then phone:setActivated(false) end
        end
    end
end

Events.EveryOneMinute.Add(drainPhones)
