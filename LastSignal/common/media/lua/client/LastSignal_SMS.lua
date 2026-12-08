-- Last Signal : les SMS.
-- Chaque personnage garde ses messages dans ses propres données (ModData), sauvegardées avec la partie.
-- Deux sortes de messages :
--   1. les messages "d'histoire" envoyés par AmeriGlobe et des inconnus au début de l'épidémie ;
--   2. les messages entre joueurs (en multijoueur, ils passent par le serveur).
require "LastSignal_Config"
require "LastSignal_World"

LastSignal.SMS = LastSignal.SMS or {}
local SMS = LastSignal.SMS

local MAX_MESSAGES = 80

-- Messages d'histoire. "h" = heures de survie du personnage avant l'arrivée du message.
SMS.STORY = {
    { id = "welcome",  h = 0.1, from = "AmeriGlobe", text = "Bienvenue sur le r\195\169seau AmeriGlobe. Votre forfait Libert\195\169 93 est actif. Bonne journ\195\169e dans le Kentucky !" },
    { id = "alert1",   h = 3,   from = "ALERTE KNOX", text = "Alerte du comt\195\169 de Knox : restez chez vous, fermez portes et fen\195\170tres. Attendez les consignes officielles." },
    { id = "stranger", h = 11,  from = "Inconnu", text = "Si quelqu'un lit \195\167a : on est coinc\195\169s dans le supermarch\195\169. Ne venez pas, ils sont partout." },
    { id = "traffic",  h = 26,  from = "AmeriGlobe", text = "Le r\195\169seau est tr\195\168s charg\195\169. Vos appels et messages peuvent \195\169chouer. Merci de votre patience." },
    { id = "army",     h = 50,  from = "ALERTE KNOX", text = "Zone de quarantaine militaire. Personne n'entre, personne ne sort. Rationnez l'eau." },
    { id = "maint",    h = 84,  from = "AmeriGlobe", text = "Maintenance d'urgence : le service peut s'arr\195\170ter. Gardez votre t\195\169l\195\169phone charg\195\169. Nous reviendrons." },
    -- Alertes de la conception (jour 1 18:00, jour 2 09:30, jour 3 22:10 ; la partie commence vers 9 h).
    { id = "rush",     h = 9,   from = "AmeriGlobe", text = "AmeriGlobe : forte affluence sur le r\195\169seau. Merci de limiter vos appels aux urgences." },
    { id = "official", h = 24.5, from = "ALERTE OFFICIELLE", text = "ALERTE OFFICIELLE : restez chez vous. Ne vous approchez pas des personnes malades. Attendez les consignes." },
    { id = "disturb",  h = 61,  from = "AmeriGlobe", text = "AmeriGlobe : le service est perturb\195\169 dans tout le comt\195\169. Nos \195\169quipes sont mobilis\195\169es." },
    -- Le dernier message, coupé en plein milieu, juste avant la grande panne.
    { id = "cutoff",   cut = true, from = "AmeriGlobe", text = "AmeriGlobe : le r\195\169seau va \195\170tre interrom..." },
}

-- Messages qui arrivent APRÈS la grande panne, dès que le téléphone capte de nouveau
-- (relais réparé, réseau privé...). "days" = jours de jeu minimum.
SMS.LATE = {
    { id = "mission", afterCut = true, from = "AmeriGlobe (automate)", text = "Message automatique : relais hors service. Technicien demand\195\169 au relais de Riverside (4844, 6281). Il faut un tournevis, de la ferraille \195\169lectronique et du courant (g\195\169n\195\169rateur)." },
    { id = "comeback", comeback = true, from = "AmeriGlobe", text = "Service temporairement r\195\169tabli depuis le si\195\168ge. Envoyez vos messages maintenant : la liaison ne tiendra que quelques heures." },
}

-- Les données SMS du personnage.
function SMS.getData(player)
    local md = player:getModData()
    if not md.LastSignalSMS then
        md.LastSignalSMS = { msgs = {}, story = {} }
    end
    return md.LastSignalSMS
end

local function playBeep(player)
    local phone = LastSignal.hasChargedPhone(player)
    if phone and not LastSignal.getSettings(phone).silent then
        getSoundManager():playUISound("UIToggleTickBox")
        -- Sans écouteurs, la sonnerie s'entend autour (les zombies proches viennent voir).
        if not player:getInventory():containsTypeRecurse("LastSignal.Earphones") then
            pcall(function() addSound(player, player:getX(), player:getY(), player:getZ(), 8, 8) end)
        end
    end
end

-- Petit texte au-dessus de la tête du personnage (seul le joueur le voit).
function LastSignal.notify(player, text)
    -- pcall = "essaie sans planter" : si la fonction du jeu a changé, on parle à la place.
    local ok = HaloTextHelper and HaloTextHelper.addText
        and pcall(HaloTextHelper.addText, player, text, HaloTextHelper.getColorWhite())
    if not ok then player:Say(text) end
end

-- Ajoute un message dans la conversation avec "contact".
-- mine = true si c'est le joueur qui l'a envoyé.
function SMS.add(player, contact, text, mine)
    local data = SMS.getData(player)
    table.insert(data.msgs, {
        c = contact,
        x = text,
        h = getGameTime():getWorldAgeHours(),
        me = mine and true or false,
        r = mine and true or false, -- "lu"
    })
    while #data.msgs > MAX_MESSAGES do table.remove(data.msgs, 1) end
    if not mine then
        playBeep(player)
        LastSignal.notify(player, "SMS de " .. contact)
    end
end

-- Liste des conversations, la plus récente en premier.
function SMS.conversations(player)
    local data = SMS.getData(player)
    local byName, list = {}, {}
    for _, m in ipairs(data.msgs) do
        local conv = byName[m.c]
        if not conv then
            conv = { name = m.c, unread = 0 }
            byName[m.c] = conv
            table.insert(list, conv)
        end
        conv.last = m.x
        conv.lastH = m.h
        if not m.r then conv.unread = conv.unread + 1 end
    end
    table.sort(list, function(a, b) return a.lastH > b.lastH end)
    return list
end

function SMS.thread(player, contact)
    local result = {}
    for _, m in ipairs(SMS.getData(player).msgs) do
        if m.c == contact then table.insert(result, m) end
    end
    return result
end

function SMS.markRead(player, contact)
    for _, m in ipairs(SMS.getData(player).msgs) do
        if m.c == contact then m.r = true end
    end
end

function SMS.unreadCount(player)
    local n = 0
    for _, m in ipairs(SMS.getData(player).msgs) do
        if not m.r then n = n + 1 end
    end
    return n
end

-- Nom du joueur tel qu'il apparaît dans les contacts des autres.
function SMS.myName(player)
    return LastSignal.playerName(player)
end

-- Les contacts : le service AmeriGlobe + les autres joueurs connectés (en multijoueur).
function SMS.contacts(player)
    local list = { "AmeriGlobe" }
    if isClient() then
        local players = getOnlinePlayers()
        if players then
            for i = 0, players:size() - 1 do
                local p = players:get(i)
                if p ~= player then table.insert(list, p:getUsername()) end
            end
        end
    end
    return list
end

-- Envoyer un SMS. Renvoie false et une raison si c'est impossible.
-- Sans réseau, le serveur essaie quand même le "mode direct" (destinataire à moins de 300 m).
function SMS.send(player, contact, text)
    if not text or text == "" then return false, "Message vide" end
    local phone = LastSignal.hasChargedPhone(player)
    local hidden = phone and LastSignal.getSettings(phone).hiddenNumber or false
    if contact == "AmeriGlobe" then
        if not LastSignal.isNetworkUp(player) then return false, "Pas de r\195\169seau" end
        SMS.add(player, contact, text, true)
        -- Le service client répond automatiquement (en solo, ça permet de tester l'envoi).
        SMS.add(player, "AmeriGlobe", "Merci pour votre message. Nos bureaux sont ferm\195\169s jusqu'\195\160 nouvel ordre.", false)
        return true
    end
    SMS.add(player, contact, text, true)
    LastSignal.send(player, "sms", { to = contact, text = text, hidden = hidden })
    return true
end

-- Réception d'un SMS envoyé par un autre joueur (via le serveur).
local function onServerCommand(module, command, args)
    if module ~= "LastSignal" then return end
    local player = getPlayer()
    if not player then return end
    if command == "sms" then
        SMS.add(player, args.from, args.text, false)
    elseif command == "notify" then
        LastSignal.notify(player, args.text)
    elseif command == "key" and LastSignal.Keys then
        LastSignal.Keys.receive(player, args.keyId, args.name, args.from)
    end
end
Events.OnServerCommand.Add(onServerCommand)

-- Toutes les 10 minutes de jeu : arrivée des messages d'histoire.
local function deliverStory()
    local player = getPlayer()
    if not player then return end
    local data = SMS.getData(player)
    local hours = player:getHoursSurvived()
    local cutH = LastSignal.option("NetworkCutDays", 4) * 24
    for _, s in ipairs(SMS.STORY) do
        local due = s.cut and (LastSignal.hours() >= cutH - 0.3) or (not s.cut and hours >= s.h)
        if not data.story[s.id] and due then
            if not LastSignal.World.ameriGlobeUp() then
                data.story[s.id] = "perdu" -- le réseau est tombé : ce message n'arrivera jamais
            elseif LastSignal.hasChargedPhone(player) then
                data.story[s.id] = "re\195\167u"
                SMS.add(player, s.from, s.text, false)
            end
            -- sinon : téléphone vide ou absent, le message attend qu'on en ait un allumable
        end
    end
    -- Messages d'après la panne.
    local W = LastSignal.World
    for _, s in ipairs(SMS.LATE) do
        if not data.story[s.id] and LastSignal.hasChargedPhone(player) then
            local ok = false
            if s.afterCut then ok = LastSignal.hours() > cutH and LastSignal.isNetworkUp(player) and not W.ameriGlobeUp() end
            if s.comeback then ok = LastSignal.hours() > cutH and W.ameriGlobeUp() end
            if ok then
                data.story[s.id] = "re\195\167u"
                SMS.add(player, s.from, s.text, false)
            end
        end
    end
end
Events.EveryTenMinutes.Add(deliverStory)
