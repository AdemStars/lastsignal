-- Last Signal : la batterie des téléphones se vide toutes les minutes de jeu.
require "LastSignal_Config"

local function drainPhones()
    local player = getPlayer()
    if not player then return end
    -- Partage de position en direct : le téléphone qui partage se vide plus vite (LastSignal_PosClient.lua).
    local P = LastSignal.Pos
    local sharer = P and P.isSharing and P.isSharing(player) and P.phone(player) or nil

    -- Tous nos téléphones dans l'inventaire (y compris dans les sacs).
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        local data = phone:getModData()
        local info = LastSignal.getModel(phone)
        local settings = LastSignal.getSettings(phone)
        local drain = LastSignal.DRAIN_STANDBY
        if settings.airplane then drain = drain / 2 end
        if data.screenOn then
            -- Économie d'énergie : l'écran consomme deux fois moins.
            drain = drain + (settings.saver and info.screenDrain / 2 or info.screenDrain)
        end
        if phone:isActivated() then drain = drain + LastSignal.DRAIN_LAMP_ON end
        if phone == sharer then drain = drain + P.DRAIN_SHARE end

        LastSignal.setBattery(phone, LastSignal.getBattery(phone) - drain)

        -- Batterie vide : tout s'éteint.
        if LastSignal.getBattery(phone) <= 0 then
            data.screenOn = false
            if phone:isActivated() then phone:setActivated(false) end
        end
    end
end

Events.EveryOneMinute.Add(drainPhones)

-- Réveil : à l'heure choisie, le téléphone sonne et réveille le personnage s'il dort.
local function checkAlarms()
    local player = getPlayer()
    if not player then return end
    local gt = getGameTime()
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        local s = LastSignal.getSettings(phone)
        if s.alarmOn and LastSignal.getBattery(phone) > 0
            and gt:getHour() == (s.alarmH or 6) and gt:getMinutes() == (s.alarmM or 30) then
            if player:isAsleep() then pcall(function() player:forceAwake() end) end
            if not s.silent then getSoundManager():playUISound("UIToggleTickBox") end
            LastSignal.notify(player, "R\195\169veil ! " .. LastSignal.clockText())
            return
        end
        -- Minuteur terminé.
        if s.timerEndH and LastSignal.hours() >= s.timerEndH then
            s.timerEndH = nil
            if not s.silent then getSoundManager():playUISound("UIToggleTickBox") end
            LastSignal.notify(player, "Minuteur termin\195\169 !")
        end
    end
end
Events.EveryOneMinute.Add(checkAlarms)
