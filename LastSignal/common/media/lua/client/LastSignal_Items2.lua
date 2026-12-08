-- Last Signal : les objets ajoutés au lot 8 (clic droit dans l'inventaire).
--   * Téléphone fragile : écran fissuré en combat, eau de pluie, coque étanche, écran et batterie à changer.
--   * Recharges de survie : batterie externe, panneau solaire, dynamo de vélo.
--   * Gadgets : bipeur, détecteur de signal, talkie-walkie relié au réseau (pont radio).
--   * Installations : antenne, parabole, serveur de données, pont radio, brouilleur fixe, caméra.
--   * Histoire : messages des téléphones trouvés, cartes de visite, post-it, répondeurs.
--   * Fabrication : avec les pièces de démontage (carte électronique, petite antenne, écran, batterie).
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_SMS"
require "LastSignal_ContextMenu"
require "ISUI/ISContextMenu"
require "ISUI/ISToolTip"
require "TimedActions/LS_Action"

local W = LastSignal.World

-- ---------- Petits outils ----------
local function count(player, fullType)
    return player:getInventory():getCountTypeRecurse(fullType)
end

local function has(player, fullType)
    return player:getInventory():containsTypeRecurse(fullType)
end

-- Retire "n" objets de ce type de l'inventaire (sacs compris).
local function take(player, fullType, n)
    local list = player:getInventory():getAllTypeRecurse(fullType)
    for i = list:size() - 1, 0, -1 do
        if n <= 0 then return end
        local it = list:get(i)
        if it:getContainer() then it:getContainer():Remove(it) end
        n = n - 1
    end
end
LastSignal.takeItems = take

local function removeItem(player, item)
    if item:getContainer() then item:getContainer():Remove(item) else player:getInventory():Remove(item) end
end

local function disable(opt, text)
    if LastSignal.disableOption then LastSignal.disableOption(opt, text) else opt.notAvailable = true end
end

local function level(player) return LastSignal.perkLevel(player, Perks.Electricity) end

-- =====================================================================
-- Histoire : téléphones trouvés, cartes de visite, post-it, répondeurs
-- =====================================================================
-- Messages restés sur les téléphones des morts (textes de la conception, relus par Adi).
local OLD_MESSAGES = {
    { from = "Lucie", text = "Maman, je suis bloquée à l'école, les profs ne nous laissent pas sortir. Viens vite." },
    { from = "Dan", text = "Ils ont fermé le pont de Muldraugh. On passe par la forêt, retrouve-nous au relais de Pigtail Road." },
    { from = "Sarah", text = "Paul a été mordu. Il dit que ça va. Je ne crois pas que ça va." },
    { from = "Dr Hale", text = "Ne viens pas à l'hôpital. Je répète : NE VIENS PAS." },
    { from = "Papa", text = "J'ai mis les vivres dans la cave. La clé est sous le pot de fleurs. Si tu lis ça, prends tout." },
    { from = "Messagerie vocale", text = "… c'est Ray, d'AmeriGlobe. Le générateur du siège tiendra deux jours. Après, plus rien. Si quelqu'un entend ça… (rappeler le 555-0118)", learn = "555-0118" },
    { from = "Linda", text = "Mon répondeur marche encore si tu as besoin : 555-0142. Je t'y laisse des nouvelles.", learn = "555-0142" },
}

-- Premier allumage d'un téléphone trouvé dans le monde : ses anciens messages arrivent dans Messages.
function LastSignal.onPhoneOpen(phone, player)
    local d = phone:getModData()
    if d.lsOrigin then return end
    d.lsOrigin = "found"
    local first = ZombRand(#OLD_MESSAGES) + 1
    local second = ((first + ZombRand(#OLD_MESSAGES - 1)) % #OLD_MESSAGES) + 1
    for _, i in ipairs({ first, second }) do
        local m = OLD_MESSAGES[i]
        LastSignal.SMS.add(player, m.from, m.text, false)
        if m.learn and LastSignal.Calls then LastSignal.Calls.learn(player, m.learn) end
    end
    LastSignal.notify(player, "Ce téléphone contient d'anciens messages.")
end

-- Cartes de visite et post-it : un numéro caché à appeler (app Téléphone, cabine).
local CARDS = {
    { num = "555-0177", text = "Garage Harlan, Muldraugh. Réparations toutes marques. Tél. 555-0177" },
    { num = "555-0193", text = "Bob, radioamateur. « Si ça capte, je l'entends. » Tél. 555-0193" },
    { num = "555-0118", text = "Ray Dawson, technicien réseau, AmeriGlobe Communications. Tél. 555-0118" },
    { num = "555-0142", text = "Linda : 555-0142. Rappeler avant samedi !" },
}

local function readCard(item, player)
    local d = item:getModData()
    if not d.card then d.card = ZombRand(#CARDS) + 1 end
    local c = CARDS[d.card]
    player:Say(c.text)
    if LastSignal.Calls then LastSignal.Calls.learn(player, c.num) end
    LastSignal.notify(player, "Numéro noté : " .. c.num)
end

-- Répondeurs : des messages laissés avant la fin du monde (et ceux des joueurs).
local MACHINE_MESSAGES = {
    "Bip. Salut, c'est Tom. On se retrouve au relais de Riverside, apporte des piles.",
    "Bip. Ici le cabinet du docteur Hale : toutes les consultations sont annulées jusqu'à nouvel ordre.",
    "Bip. … (des bruits) … ne sors pas, ils sont dans la rue … ne sors pas …",
    "Bip. AmeriGlobe : votre facture de novembre est disponible. Merci de votre confiance.",
    "Bip. C'est Bob. Note mon numéro, 555-0193. Je garde un œil sur les ondes.",
    "Bip. Maman, c'est moi. On est chez tante Rose à Riverside. Ne t'inquiète pas.",
}

local function listenMachine(item, player)
    local d = item:getModData()
    if not d.msgs then
        d.msgs = {}
        local n = 1 + ZombRand(2)
        for _ = 1, n do table.insert(d.msgs, MACHINE_MESSAGES[ZombRand(#MACHINE_MESSAGES) + 1]) end
    end
    if #d.msgs == 0 then player:Say("Aucun message.") return end
    for _, m in ipairs(d.msgs) do
        LastSignal.SMS.add(player, "Répondeur", m, false)
        if string.find(m, "555%-0193") and LastSignal.Calls then LastSignal.Calls.learn(player, "555-0193") end
    end
    LastSignal.notify(player, #d.msgs .. " message(s) : voir Messages > Répondeur")
end

-- =====================================================================
-- Fabrication (avec les pièces de démontage)
-- =====================================================================
local CB, SA, SCR, BAT, SCRAP = "LastSignal.CircuitBoard", "LastSignal.SmallAntenna", "LastSignal.PhoneScreen",
    "LastSignal.PhoneBattery", "Base.ElectronicsScrap"

LastSignal.RECIPES = {
    { out = "LastSignal.DoorSensor",     label = "Capteur d'ouverture",  perk = 1, need = { [CB] = 1, [SCRAP] = 1 } },
    { out = "LastSignal.MotionSensor",   label = "Capteur de mouvement", perk = 2, need = { [CB] = 1, [SCRAP] = 2 } },
    { out = "LastSignal.PowerBank",      label = "Batterie externe",     perk = 2, need = { [BAT] = 2, [CB] = 1 } },
    { out = "LastSignal.SignalDetector", label = "Détecteur de signal",  perk = 3, need = { [CB] = 1, [SA] = 1, [SCR] = 1 } },
    { out = "LastSignal.BikeDynamo",     label = "Dynamo de vélo",       perk = 3, need = { [CB] = 1, [SCRAP] = 3 } },
    { out = "LastSignal.SecurityCamera", label = "Caméra de surveillance", perk = 3, need = { [CB] = 1, [SCR] = 1, [SA] = 1 } },
    { out = "LastSignal.GPSTracker",     label = "Traceur GPS",          perk = 4, need = { [CB] = 1, [SA] = 1, [BAT] = 1 } },
    { out = "LastSignal.Jammer",         label = "Brouilleur portable",  perk = 4, need = { [CB] = 2, [SA] = 1, ["Base.Battery"] = 1 } },
    { out = "LastSignal.PrivateRelay",   label = "Relais privé",         perk = 5, need = { [CB] = 3, [SA] = 2, [SCRAP] = 2 } },
    { out = "LastSignal.RadioBridge",    label = "Pont radio",           perk = 5, need = { [CB] = 3, [SA] = 2 } },
    { out = "LastSignal.JammerStation",  label = "Brouilleur fixe",      perk = 6, need = { ["LastSignal.Jammer"] = 1, [CB] = 2, [SA] = 1 } },
    { out = "LastSignal.DataServer",     label = "Serveur de données",   perk = 6, need = { [CB] = 4, [BAT] = 2, [SCRAP] = 4 } },
    { out = "LastSignal.AntennaKit",     label = "Kit d'antenne relais", perk = 6, need = { [SA] = 4, [CB] = 2, [SCRAP] = 6 } },
}

local PART_NAMES = { [CB] = "carte électronique", [SA] = "petite antenne", [SCR] = "écran de téléphone",
    [BAT] = "batterie de téléphone", [SCRAP] = "ferraille électronique", ["Base.Battery"] = "pile",
    ["LastSignal.Jammer"] = "brouilleur portable" }

local function canCraft(player, r)
    if level(player) < r.perk then return false end
    if not has(player, "Base.Screwdriver") then return false end
    for ft, n in pairs(r.need) do
        if count(player, ft) < n then return false end
    end
    return true
end

local function recipeText(r)
    local parts = {}
    for ft, n in pairs(r.need) do table.insert(parts, n .. " " .. (PART_NAMES[ft] or ft)) end
    table.sort(parts)
    return "Il faut : Électricité " .. r.perk .. ", un tournevis, " .. table.concat(parts, ", ") .. "."
end

local function craft(player, r)
    LastSignal.doAction(player, 400, "Craft", function(p)
        if not canCraft(p, r) then return end
        for ft, n in pairs(r.need) do take(p, ft, n) end
        p:getInventory():AddItem(r.out)
        LastSignal.addXP(p, Perks.Electricity, 10 + r.perk * 5)
        p:Say("Fabriqué : " .. r.label)
    end)
end

local CRAFT_TRIGGERS = { [CB] = true, [SA] = true, [SCR] = true, [BAT] = true, [SCRAP] = true }

local function addCraftMenu(context, player)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(context:addOption("Fabriquer (Last Signal)"), sub)
    for _, r in ipairs(LastSignal.RECIPES) do
        local opt = sub:addOption(r.label, player, craft, r)
        local tip = ISToolTip:new()
        tip:initialise()
        tip.description = recipeText(r)
        opt.toolTip = tip
        if not canCraft(player, r) then opt.notAvailable = true end
    end
end

-- =====================================================================
-- Recharges de survie
-- =====================================================================
local function powerBankCharge(pb)
    local d = pb:getModData()
    if d.charge == nil then d.charge = 0.3 + ZombRand(70) / 100 end
    return d.charge
end

local function isDaylight()
    local h = getGameTime():getHour()
    return h >= 8 and h <= 18
end

local function isRaining()
    return LastSignal.try(function() return getClimateManager():getPrecipitationIntensity() > 0.2 end)
        or LastSignal.try(function() return RainManager.isRaining() end) or false
end
LastSignal.isRaining = isRaining

local function isOutside(player)
    return LastSignal.try(function() return player:isOutside() end) == true
end

local function tire(player, amount)
    if pcall(function() player:getStats():remove(CharacterStat.ENDURANCE, amount) end) then return end
    pcall(function() local s = player:getStats() ; s:setEndurance(math.max(0, s:getEndurance() - amount)) end)
end

local function phoneMenu(item, player, context)
    local d = item:getModData()
    local info = LastSignal.getModel(item)
    local recharge = LastSignal.rechargePhone or function(p, a) LastSignal.setBattery(p, LastSignal.getBattery(p) + a) end

    -- État de l'appareil.
    if d.broken or d.cracked or (d.wetUntil or 0) > LastSignal.hours() or d.case then
        local parts = {}
        if d.broken then table.insert(parts, "écran cassé") elseif d.cracked then table.insert(parts, "écran fissuré") end
        if (d.wetUntil or 0) > LastSignal.hours() then table.insert(parts, "mouillé") end
        if d.case then table.insert(parts, "coque étanche") end
        local o = context:addOption(info.name .. " : " .. table.concat(parts, ", "), nil, function() end)
        o.notAvailable = true
    end

    -- Coque étanche : protège de la pluie et de la moitié des chocs.
    if not d.case and has(player, "LastSignal.PhoneCase") then
        context:addOption("Mettre la coque étanche", item, function(phone)
            take(player, "LastSignal.PhoneCase", 1)
            phone:getModData().case = true
            player:Say("Coque posée : le téléphone craint moins l'eau et les chocs.")
        end)
    end

    -- Changer l'écran.
    if d.cracked or d.broken then
        local opt = context:addOption("Changer l'écran", item, function(phone)
            LastSignal.doAction(player, 400, "Craft", function(p)
                if not has(p, "LastSignal.PhoneScreen") then return end
                take(p, "LastSignal.PhoneScreen", 1)
                local pd = phone:getModData()
                pd.cracked, pd.broken = nil, nil
                LastSignal.addXP(p, Perks.Electricity, 8)
                p:Say("Écran changé.")
            end)
        end)
        if not has(player, "LastSignal.PhoneScreen") or not has(player, "Base.Screwdriver") then
            disable(opt, "Il faut un écran de téléphone (en démontant un autre téléphone) et un tournevis.")
        end
    end

    -- Changer la batterie usée (chaque recharge l'use un peu).
    local cap = LastSignal.getCapacity(item)
    if cap < 1 then
        local opt = context:addOption("Changer la batterie (usée à " .. math.floor(cap * 100) .. " %)", item, function(phone)
            LastSignal.doAction(player, 300, "Craft", function(p)
                if not has(p, "LastSignal.PhoneBattery") then return end
                take(p, "LastSignal.PhoneBattery", 1)
                phone:getModData().capacity = 1
                LastSignal.addXP(p, Perks.Electricity, 5)
                p:Say("Batterie neuve.")
            end)
        end)
        if not has(player, "LastSignal.PhoneBattery") or not has(player, "Base.Screwdriver") then
            disable(opt, "Il faut une batterie de téléphone (pièce de démontage) et un tournevis.")
        end
    end

    -- Batterie externe.
    local pb = player:getInventory():getFirstTypeRecurse("LastSignal.PowerBank")
    if pb then
        local c = powerBankCharge(pb)
        local opt = context:addOption("Recharger avec la batterie externe (" .. math.floor(c * 100) .. " %)", item, function(phone)
            LastSignal.doAction(player, 200, "Craft", function()
                local need = 1 - LastSignal.getBattery(phone)
                local give = math.min(need, powerBankCharge(pb) * 2) -- une batterie externe pleine = 2 recharges
                recharge(phone, give)
                pb:getModData().charge = math.max(0, powerBankCharge(pb) - give / 2)
            end)
        end)
        if c < 0.05 then disable(opt, "La batterie externe est vide. Recharge-la sur une prise.") end
    end

    -- Panneau solaire : dehors, en journée, sans pluie.
    if has(player, "LastSignal.SolarCharger") then
        local opt = context:addOption("Recharger au soleil (+25 %)", item, function(phone)
            LastSignal.doAction(player, 1500, nil, function() recharge(phone, 0.25) end)
        end)
        if not isOutside(player) or not isDaylight() or isRaining() then
            disable(opt, "Il faut être dehors, en journée, sans pluie.")
        end
    end

    -- Dynamo de vélo : on pédale, ça fatigue.
    if has(player, "LastSignal.BikeDynamo") then
        context:addOption("Pédaler sur la dynamo (+30 %, fatigant)", item, function(phone)
            LastSignal.doAction(player, 900, "Craft", function(p)
                recharge(phone, 0.3)
                tire(p, 0.25)
            end)
        end)
    end
end

-- =====================================================================
-- Installations posées par les joueurs
-- =====================================================================
LastSignal.INSTALL_ITEMS = {
    cameras  = "LastSignal.SecurityCamera",
    bridges  = "LastSignal.RadioBridge",
    servers  = "LastSignal.DataServer",
    jammers  = "LastSignal.JammerStation",
    generators = "LastSignal.SmartPlug",
    garages  = "LastSignal.SmartPlug",
}

local INSTALLS = {
    ["LastSignal.SecurityCamera"] = { tbl = "cameras", label = "Installer la caméra ici", name = "Caméra", perk = 2,
        tip = "Elle filme 15 m autour (app Caméras). Il faut du courant." },
    ["LastSignal.RadioBridge"]    = { tbl = "bridges", label = "Installer le pont radio ici", name = "Pont radio", perk = 4,
        tip = "Les talkies-walkies à 1,5 km pourront écrire sur le réseau. Il faut du courant." },
    ["LastSignal.DataServer"]     = { tbl = "servers", label = "Installer le serveur de données ici", name = "Serveur", perk = 4,
        tip = "Fait revivre le forum, Instants et le Troc après la coupure. Il faut du courant." },
    ["LastSignal.JammerStation"]  = { tbl = "jammers", label = "Installer le brouilleur fixe ici", name = "Brouilleur fixe", perk = 5,
        tip = "Coupe tout signal dans 150 m tant qu'il a du courant." },
}

local function installMenu(item, player, context, inst)
    local sq = player:getCurrentSquare()
    local opt = context:addOption(inst.label, item, function(it)
        LastSignal.askText(player, "Nom :", inst.name, function(name)
            LastSignal.doAction(player, 500, "Craft", function(p)
                local s = p:getCurrentSquare()
                removeItem(p, it)
                LastSignal.send(p, "installAdd", { tbl = inst.tbl, x = s:getX(), y = s:getY(), z = s:getZ(), name = name })
                LastSignal.addXP(p, Perks.Electricity, 10)
            end)
        end)
    end)
    local tip = "Électricité " .. inst.perk .. " et un tournevis. " .. inst.tip
    if level(player) < inst.perk or not has(player, "Base.Screwdriver") or not sq then
        disable(opt, tip)
    else
        local t = ISToolTip:new()
        t:initialise()
        t.description = tip
        opt.toolTip = t
    end
end

-- Le siège AmeriGlobe : s'il est connu mais pas remis en marche, la parabole ne capte rien.
local function hqBlocksSatellite()
    for _, r in pairs(W.data().relays) do
        if r.kind == "hq" and not W.relayActive(r) then return true end
    end
    return false
end

local function relayKitMenu(item, player, context, kind)
    local perk = kind == "satellite" and 5 or 4
    local label = kind == "satellite" and "Installer la parabole satellite ici" or "Monter l'antenne relais ici"
    local opt = context:addOption(label, item, function(it)
        if kind == "satellite" and hqBlocksSatellite() then
            player:Say("La parabole ne trouve aucun satellite. Il faut d'abord remettre en marche le siège AmeriGlobe.")
            return
        end
        LastSignal.askText(player, "Nom :", kind == "satellite" and "Parabole" or "Antenne de " .. LastSignal.playerName(player), function(name)
            LastSignal.doAction(player, 1500, "Craft", function(p)
                local s = p:getCurrentSquare()
                removeItem(p, it)
                LastSignal.send(p, "installRelay", { kind = kind, x = s:getX(), y = s:getY(), z = s:getZ(), name = name })
                LastSignal.addXP(p, Perks.Electricity, 40)
                -- Le courant est vérifié tout de suite.
                local id = W.relayId(s:getX(), s:getY(), s:getZ())
                LastSignal.send(p, "relayPower", { id = id, powered = LastSignal.hasPower(s) })
            end)
        end)
    end)
    if level(player) < perk or not has(player, "Base.Screwdriver") then
        disable(opt, "Électricité " .. perk .. " et un tournevis. Il faudra ensuite du courant (générateur).")
    else
        local t = ISToolTip:new()
        t:initialise()
        t.description = kind == "satellite"
            and "Relie ton secteur à tous les autres (1 barre partout). Il faut du courant."
            or "Grande antenne publique : environ 1,2 km de portée. Il faut du courant (générateur)."
        opt.toolTip = t
    end
end

-- =====================================================================
-- Le menu du clic droit
-- =====================================================================
local function otherMenu(item, player, context)
    local ft = item:getFullType()
    if ft == "LastSignal.Pager" then
        context:addOption("Allumer le bipeur", item, function(it) LastSignal.openGadget("pager", it, player) end)
    elseif ft == "LastSignal.SignalDetector" then
        context:addOption("Allumer le détecteur de signal", item, function(it) LastSignal.openGadget("detector", it, player) end)
    elseif ft == "LastSignal.PowerBank" then
        local c = powerBankCharge(item)
        local o = context:addOption("Batterie externe : " .. math.floor(c * 100) .. " %", nil, function() end)
        o.notAvailable = true
        local opt = context:addOption("Recharger la batterie externe", item, function(pb)
            LastSignal.doAction(player, 600, "Craft", function() pb:getModData().charge = 1 end)
        end)
        if not has(player, LastSignal.CHARGER_TYPE) or not LastSignal.hasPower(player:getCurrentSquare()) then
            disable(opt, "Il faut un chargeur et de l'électricité.")
        end
    elseif ft == "LastSignal.BusinessCard" or ft == "LastSignal.PostIt" then
        context:addOption("Lire", item, readCard, player)
    elseif ft == "LastSignal.AnsweringMachine" then
        context:addOption("Écouter le répondeur", item, listenMachine, player)
        context:addOption("Laisser un message sur le répondeur", item, function(it)
            LastSignal.askText(player, "Ton message :", "", function(text)
                local d = it:getModData()
                d.msgs = d.msgs or {}
                table.insert(d.msgs, "Bip. " .. LastSignal.playerName(player) .. " : " .. text)
                player:Say("Message enregistré.")
            end)
        end)
    elseif ft == "LastSignal.AntennaKit" then
        relayKitMenu(item, player, context, "antenna")
    elseif ft == "LastSignal.SatelliteDish" then
        relayKitMenu(item, player, context, "satellite")
    elseif INSTALLS[ft] then
        installMenu(item, player, context, INSTALLS[ft])
    end
end

local function isWalkie(item)
    return string.find(item:getType(), "WalkieTalkie") ~= nil
end

local function onFillMenu(playerNum, context, items)
    local player = getSpecificPlayer(playerNum)
    for _, entry in ipairs(items) do
        local item = entry
        if not instanceof(entry, "InventoryItem") then item = entry.items[1] end
        if item then
            local ft = item:getFullType()
            if LastSignal.getModel(item) then
                phoneMenu(item, player, context)
            elseif string.sub(ft, 1, 11) == "LastSignal." then
                otherMenu(item, player, context)
            elseif isWalkie(item) then
                context:addOption("Parler au réseau téléphonique (pont radio)", item, function()
                    LastSignal.askText(player, "Ton message :", "", function(text)
                        LastSignal.send(player, "radioSay", { text = text })
                    end)
                end)
            end
            if CRAFT_TRIGGERS[ft] then addCraftMenu(context, player) end
            return
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(onFillMenu)

-- =====================================================================
-- Téléphone fragile : chocs et pluie
-- =====================================================================
-- Seuls les téléphones portés sur soi (pas dans un sac) prennent les coups et la pluie.
local function phonesOnBody(player)
    local out = {}
    local items = player:getInventory():getItems()
    for i = 0, items:size() - 1 do
        local it = items:get(i)
        if LastSignal.getModel(it) then table.insert(out, it) end
    end
    return out
end

local SLOW_DAMAGE = { HUNGRY = true, THIRST = true, SICK = true, POISON = true, BLEEDING = true,
    INFECTION = true, HEAVYLOAD = true, LOWWEIGHT = true, COLD = true }
local lastHit = 0

local function onDamage(character, damageType, damage)
    if character ~= getPlayer() then return end
    if SLOW_DAMAGE[tostring(damageType)] or (damage or 0) < 1 then return end
    local now = getTimestampMs()
    if now - lastHit < 5000 then return end
    lastHit = now
    for _, phone in ipairs(phonesOnBody(character)) do
        local info = LastSignal.getModel(phone)
        local d = phone:getModData()
        local chance = info.model == "nokia" and 3 or 10  -- le Nokia est solide
        if d.case then chance = math.floor(chance / 2) end
        if ZombRand(100) < chance then
            if d.cracked then
                d.broken = true
                if LastSignal.window and LastSignal.window.phone == phone then LastSignal.window:close() end
                LastSignal.notify(character, info.name .. " : l'écran est cassé !")
            else
                d.cracked = true
                LastSignal.notify(character, info.name .. " : l'écran s'est fissuré.")
            end
        end
    end
end
if Events.OnPlayerGetDamage then Events.OnPlayerGetDamage.Add(onDamage) end

local function rainCheck()
    local player = getPlayer()
    if not player or player:getVehicle() or not isOutside(player) or not isRaining() then return end
    for _, phone in ipairs(phonesOnBody(player)) do
        local d = phone:getModData()
        if not d.case and ZombRand(100) < 15 then
            d.wetUntil = LastSignal.hours() + 6
            if LastSignal.window and LastSignal.window.phone == phone then LastSignal.window:close() end
            LastSignal.notify(player, LastSignal.getModel(phone).name .. " a pris l'eau ! (6 h pour sécher)")
        end
    end
end
Events.EveryTenMinutes.Add(rainCheck)
