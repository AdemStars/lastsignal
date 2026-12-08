-- Last Signal : la batterie des téléphones se vide toutes les minutes de jeu.
require "LastSignal_Config"

local function drainPhones()
    local player = getPlayer()
    if not player then return end

    -- Tous nos téléphones dans l'inventaire (y compris dans les sacs).
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        local data = phone:getModData()
        local info = LastSignal.getModel(phone)
        local drain = LastSignal.DRAIN_STANDBY
        if data.screenOn then drain = drain + info.screenDrain end
        if phone:isActivated() then drain = drain + LastSignal.DRAIN_LAMP_ON end

        LastSignal.setBattery(phone, LastSignal.getBattery(phone) - drain)

        -- Batterie vide : tout s'éteint.
        if LastSignal.getBattery(phone) <= 0 then
            data.screenOn = false
            if phone:isActivated() then phone:setActivated(false) end
        end
    end
end

Events.EveryOneMinute.Add(drainPhones)
