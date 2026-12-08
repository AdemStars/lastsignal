-- Last Signal : réglages partagés par tous les fichiers du mod.
-- "LastSignal" est une table : une sorte de boîte où l'on range nos valeurs et nos fonctions.

LastSignal = LastSignal or {}

LastSignal.CHARGER_TYPE = "LastSignal.PhoneCharger"
LastSignal.PHONE_TYPE   = "LastSignal.Nokia2110" -- le téléphone du kit de test

-- Les trois téléphones. "model" choisit l'interface (voir les fichiers LastSignal_UI_*.lua).
-- screenDrain : batterie perdue par minute de jeu quand l'écran est allumé.
LastSignal.MODELS = {
    ["LastSignal.Nokia2110"]  = { model = "nokia",  name = "Nokia 2110",  screenDrain = 0.0003 },
    ["LastSignal.IPhone"]     = { model = "iphone", name = "iPhone",      screenDrain = 0.0005 },
    ["LastSignal.PixelPhone"] = { model = "pixel",  name = "Pixel Phone", screenDrain = 0.0005 },
}

-- Combien de batterie (sur 1.0 = 100 %) on perd par minute de jeu.
LastSignal.DRAIN_LAMP_ON = 0.0006  -- lampe allumée : environ 1 jour de jeu
LastSignal.DRAIN_STANDBY = 0.0001  -- en veille : environ 7 jours de jeu

-- Est-ce un de nos téléphones ? Renvoie sa fiche (ou nil).
function LastSignal.getModel(item)
    if not item then return nil end
    return LastSignal.MODELS[item:getFullType()]
end

-- Liste de tous nos téléphones dans l'inventaire du joueur (sacs compris).
function LastSignal.findPhones(player)
    local result = {}
    for fullType, _ in pairs(LastSignal.MODELS) do
        local list = player:getInventory():getAllTypeRecurse(fullType)
        for i = 0, list:size() - 1 do
            table.insert(result, list:get(i))
        end
    end
    return result
end

-- Lit la batterie d'un téléphone (entre 0 et 1).
-- On la range dans les "données de l'objet" (ModData) : elles sont sauvegardées avec la partie.
function LastSignal.getBattery(phone)
    local data = phone:getModData()
    if data.battery == nil then
        -- Un téléphone trouvé dans le monde a une batterie à moitié vide (entre 10 et 70 %).
        data.battery = ZombRandFloat(0.1, 0.7)
    end
    return data.battery
end

function LastSignal.setBattery(phone, value)
    if value < 0 then value = 0 end
    if value > 1 then value = 1 end
    phone:getModData().battery = value
end

-- Y a-t-il sur le joueur un téléphone allumable (batterie > 0) ?
function LastSignal.hasChargedPhone(player)
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        if LastSignal.getBattery(phone) > 0 then return phone end
    end
    return nil
end

-- Réglages propres à chaque téléphone : fond d'écran, mode sombre, volume, silencieux.
function LastSignal.getSettings(phone)
    local data = phone:getModData()
    if data.wallpaper == nil then data.wallpaper = 1 end
    if data.dark == nil then data.dark = false end
    if data.volume == nil then data.volume = 0.6 end
    if data.silent == nil then data.silent = false end
    return data
end

-- Petit outil : "07" au lieu de "7" pour l'affichage de l'heure.
function LastSignal.twoDigits(n)
    if n < 10 then return "0" .. tostring(n) end
    return tostring(n)
end

function LastSignal.clockText()
    local gt = getGameTime()
    return LastSignal.twoDigits(gt:getHour()) .. ":" .. LastSignal.twoDigits(gt:getMinutes())
end

local DAYS = { "Dim.", "Lun.", "Mar.", "Mer.", "Jeu.", "Ven.", "Sam." }
local MONTHS = { "janvier", "février", "mars", "avril", "mai", "juin", "juillet",
    "août", "septembre", "octobre", "novembre", "décembre" }

-- "Ven. 9 juillet" : calcul du jour de la semaine (formule de Zeller simplifiée).
function LastSignal.dateText(withYear)
    local gt = getGameTime()
    local d, m, y = gt:getDay() + 1, gt:getMonth() + 1, gt:getYear()
    local mm, yy = m, y
    if mm < 3 then mm = mm + 12; yy = yy - 1 end
    local k, j = yy % 100, math.floor(yy / 100)
    local h = (d + math.floor(13 * (mm + 1) / 5) + k + math.floor(k / 4) + math.floor(j / 4) + 5 * j) % 7
    local weekday = (h + 6) % 7 -- 0 = dimanche
    local text = DAYS[weekday + 1] .. " " .. d .. " " .. MONTHS[m]
    if withYear then text = text .. " " .. y end
    return text
end

function LastSignal.survivalDays()
    return math.floor(getGameTime():getWorldAgeHours() / 24)
end

-- ===================== RÉSEAU AMERIGLOBE =====================
-- Le réseau marche au début, puis tombe en panne au bout de quelques jours.
-- Plus tard, les joueurs pourront le réparer avec les antennes relais.
LastSignal.NETWORK_CUT_DAYS = 4   -- le réseau tombe après 4 jours de jeu

-- Le réseau marche-t-il en ce moment ?
function LastSignal.isNetworkUp()
    -- En mode debug, on peut forcer la panne pour tester (menu clic droit).
    if LastSignal.debugNetworkDown then return false end
    return getGameTime():getWorldAgeHours() / 24 < LastSignal.NETWORK_CUT_DAYS
end

-- Nombre de barres de réseau (0 à 4). Ça varie un peu avec l'heure, comme en vrai.
function LastSignal.signalBars()
    if not LastSignal.isNetworkUp() then return 0 end
    local hour = getGameTime():getHour()
    return 2 + (hour % 3)
end

-- Découpe un texte en lignes courtes pour qu'il tienne sur l'écran.
function LastSignal.wrapText(text, maxChars)
    local lines, current = {}, ""
    for word in string.gmatch(text, "%S+") do
        if current == "" then
            current = word
        elseif #current + 1 + #word <= maxChars then
            current = current .. " " .. word
        else
            table.insert(lines, current)
            current = word
        end
    end
    if current ~= "" then table.insert(lines, current) end
    return lines
end
