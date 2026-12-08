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

-- Usure : la batterie perd un peu de capacité à chaque recharge complète (minimum 60 %).
function LastSignal.getCapacity(item)
    return item:getModData().capacity or 1.0
end

function LastSignal.setBattery(phone, value)
    local cap = LastSignal.getCapacity(phone)
    if value < 0 then value = 0 end
    if value > cap then value = cap end
    phone:getModData().battery = value
end

-- Le téléphone marche-t-il ? (écran cassé ou téléphone mouillé = il ne s'allume pas)
function LastSignal.phoneWorks(phone)
    local d = phone:getModData()
    if d.broken then return false, "L'écran est cassé : il faut un écran de rechange." end
    if (d.wetUntil or 0) > LastSignal.hours() then return false, "Le téléphone a pris l'eau : laisse-le sécher quelques heures." end
    return true
end

-- Y a-t-il sur le joueur un téléphone allumable (batterie > 0, en état de marche) ?
function LastSignal.hasChargedPhone(player)
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        if LastSignal.getBattery(phone) > 0 and LastSignal.phoneWorks(phone) then return phone end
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

-- ===================== OUTILS =====================

-- Lance une fonction "sans planter" : si une fonction du jeu a changé de nom entre deux
-- versions, on récupère false au lieu d'une erreur rouge.
function LastSignal.try(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then return result end
    return nil
end

-- Options de la partie (menu "Options de bac à sable"). Valeurs par défaut si absentes.
function LastSignal.option(name, default)
    local vars = SandboxVars and SandboxVars.LastSignal
    if vars and vars[name] ~= nil then return vars[name] end
    return default
end

-- Heures de jeu écoulées depuis le début du monde.
function LastSignal.hours()
    return getGameTime():getWorldAgeHours()
end

-- Distance entre deux points (en cases, 1 case = environ 1 mètre).
function LastSignal.distance(x1, y1, x2, y2)
    return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end

-- Direction (N, NE, E...) pour aller de (x1, y1) vers (x2, y2). Dans le jeu, le nord est vers y négatif.
local DIRS = { "E", "SE", "S", "SO", "O", "NO", "N", "NE" }
-- atan2 existe dans le Lua du jeu (Kahlua) ; repli au cas où.
LastSignal.atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

function LastSignal.direction(x1, y1, x2, y2)
    local angle = LastSignal.atan2(y2 - y1, x2 - x1)
    local index = math.floor((angle / (2 * math.pi)) * 8 + 0.5) % 8
    return DIRS[index + 1]
end

function LastSignal.distanceText(d)
    if d < 1000 then return math.floor(d) .. " m" end
    return string.format("%.1f km", d / 1000)
end

-- Gagner de l'XP dans une compétence (le nom de la fonction a changé avec la Build 42).
function LastSignal.addXP(player, perk, amount)
    if addXp and pcall(addXp, player, perk, amount) then return end
    pcall(function() player:getXp():AddXP(perk, amount) end)
end

-- Faire baisser l'ennui (et un peu la tristesse). amount : environ 0 à 100.
function LastSignal.reduceBoredom(player, amount)
    local stats = player:getStats()
    if CharacterStat and pcall(function()
        stats:remove(CharacterStat.BOREDOM, amount)
        stats:remove(CharacterStat.UNHAPPINESS, amount / 2)
    end) then return end
    pcall(function()
        local bd = player:getBodyDamage()
        bd:setBoredomLevel(math.max(0, bd:getBoredomLevel() - amount))
        bd:setUnhappynessLevel(math.max(0, bd:getUnhappynessLevel() - amount / 2))
    end)
end

-- Niveau d'une compétence (0 à 10).
function LastSignal.perkLevel(player, perk)
    return LastSignal.try(function() return player:getPerkLevel(perk) end) or 0
end

-- Nom du joueur tel qu'il apparaît chez les autres.
function LastSignal.playerName(player)
    local name = player:getUsername()
    if not name or name == "" then
        name = player:getDescriptor():getForename() .. " " .. player:getDescriptor():getSurname()
    end
    return name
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
