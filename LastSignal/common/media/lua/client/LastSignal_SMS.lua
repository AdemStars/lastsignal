-- Last Signal : les SMS.
-- Chaque personnage garde ses messages dans ses propres données (ModData), sauvegardées avec la partie.
-- Deux sortes de messages :
--   1. les messages "d'histoire" envoyés par AmeriGlobe et des inconnus au début de l'épidémie ;
--   2. les messages entre joueurs (en multijoueur, ils passent par le serveur).
require "LastSignal_Config"

LastSignal.SMS = LastSignal.SMS or {}
local SMS = LastSignal.SMS

local MAX_MESSAGES = 80

-- Messages d'histoire. "h" = heures de survie du personnage avant l'arrivée du message.
SMS.STORY = {
    { id = "welcome",  h = 0.1, from = "AmeriGlobe", text = "Bienvenue sur le réseau AmeriGlobe. Votre forfait Liberté 93 est actif. Bonne journée dans le Kentucky !" },
    { id = "alert1",   h = 3,   from = "ALERTE KNOX", text = "Alerte du comté de Knox : restez chez vous, fermez portes et fenêtres. Attendez les consignes officielles." },
    { id = "stranger", h = 11,  from = "Inconnu", text = "Si quelqu'un lit ça : on est coincés dans le supermarché. Ne venez pas, ils sont partout." },
    { id = "traffic",  h = 26,  from = "AmeriGlobe", text = "Le réseau est très chargé. Vos appels et messages peuvent échouer. Merci de votre patience." },
    { id = "army",     h = 50,  from = "ALERTE KNOX", text = "Zone de quarantaine militaire. Personne n'entre, personne ne sort. Rationnez l'eau." },
    { id = "maint",    h = 84,  from = "AmeriGlobe", text = "Maintenance d'urgence : le service peut s'arrêter. Gardez votre téléphone chargé. Nous reviendrons." },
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
    local name = player:getUsername()
    if not name or name == "" then
        name = player:getDescriptor():getForename() .. " " .. player:getDescriptor():getSurname()
    end
    return name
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
function SMS.send(player, contact, text)
    if not text or text == "" then return false, "Message vide" end
    if not LastSignal.isNetworkUp() then return false, "Pas de réseau" end
    SMS.add(player, contact, text, true)
    if contact == "AmeriGlobe" then
        -- Le service client répond automatiquement (en solo, ça permet de tester l'envoi).
        SMS.add(player, "AmeriGlobe", "Merci pour votre message. Nos bureaux sont fermés jusqu'à nouvel ordre.", false)
    elseif isClient() then
        sendClientCommand(player, "LastSignal", "sms", { to = contact, text = text })
    end
    return true
end

-- Réception d'un SMS envoyé par un autre joueur (via le serveur).
local function onServerCommand(module, command, args)
    if module ~= "LastSignal" then return end
    local player = getPlayer()
    if not player then return end
    if command == "sms" then
        SMS.add(player, args.from, args.text, false)
    elseif command == "smsFail" then
        LastSignal.notify(player, "Message non distribué à " .. tostring(args.to))
    end
end
Events.OnServerCommand.Add(onServerCommand)

-- Toutes les 10 minutes de jeu : arrivée des messages d'histoire.
local function deliverStory()
    local player = getPlayer()
    if not player then return end
    local data = SMS.getData(player)
    local hours = player:getHoursSurvived()
    for _, s in ipairs(SMS.STORY) do
        if not data.story[s.id] and hours >= s.h then
            if not LastSignal.isNetworkUp() then
                data.story[s.id] = "perdu" -- le réseau est tombé : ce message n'arrivera jamais
            elseif LastSignal.hasChargedPhone(player) then
                data.story[s.id] = "reçu"
                SMS.add(player, s.from, s.text, false)
            end
            -- sinon : téléphone vide ou absent, le message attend qu'on en ait un allumable
        end
    end
end
Events.EveryTenMinutes.Add(deliverStory)
