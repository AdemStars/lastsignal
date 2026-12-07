-- Last Signal : réglages partagés par tous les fichiers du mod.
-- "LastSignal" est une table : une sorte de boîte où l'on range nos valeurs et nos fonctions.

LastSignal = LastSignal or {}

LastSignal.PHONE_TYPE   = "LastSignal.Nokia2110"
LastSignal.CHARGER_TYPE = "LastSignal.PhoneCharger"

-- Combien de batterie (sur 1.0 = 100 %) on perd par minute de jeu.
LastSignal.DRAIN_SCREEN_ON = 0.0015  -- écran allumé : environ 11 heures de jeu
LastSignal.DRAIN_LAMP_ON   = 0.0030  -- lampe allumée : environ 5 heures de jeu
LastSignal.DRAIN_STANDBY   = 0.0001  -- en veille : environ 7 jours de jeu

-- Lit la batterie d'un téléphone (entre 0 et 1).
-- On la range dans les "données de l'objet" (ModData) : elles sont sauvegardées avec la partie.
function LastSignal.getBattery(phone)
    local data = phone:getModData()
    if data.battery == nil then
        data.battery = 1.0 -- un téléphone neuf est chargé à fond
    end
    return data.battery
end

function LastSignal.setBattery(phone, value)
    if value < 0 then value = 0 end
    if value > 1 then value = 1 end
    phone:getModData().battery = value
end

-- Petit outil : "07" au lieu de "7" pour l'affichage de l'heure.
function LastSignal.twoDigits(n)
    if n < 10 then return "0" .. tostring(n) end
    return tostring(n)
end
