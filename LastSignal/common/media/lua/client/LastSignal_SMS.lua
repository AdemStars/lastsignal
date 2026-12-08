-- Last Signal : les SMS.
-- Chaque téléphone a son numéro et garde ses messages et ses contacts dans ses données (ModData) :
-- si on donne son téléphone, on donne aussi ses messages. Les messages vers un téléphone éteint,
-- loin ou sans réseau attendent sur la messagerie du réseau (côté serveur).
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

-- =====================================================================
-- Numéros de téléphone : chaque téléphone a le sien (comme une carte SIM)
-- =====================================================================
-- Format 555-XXXX (les numéros 555-01XX sont réservés aux messages enregistrés de l'histoire).
function LastSignal.isNumber(s)
    return type(s) == "string" and string.match(s, "^%d%d%d%-%d%d%d%d$") ~= nil
end

-- Numéro du téléphone (créé la première fois). Le serveur note qui le possède.
function LastSignal.phoneNumber(phone, player)
    local d = phone:getModData()
    if not d.number then
        local used = LastSignal.World.data().numbers or {}
        local n
        for _ = 1, 50 do
            n = "555-" .. tostring(2000 + ZombRand(8000))
            if not used[n] then break end
        end
        d.number = n
    end
    if player and not d.numberSent then
        d.numberSent = true
        LastSignal.send(player, "numberRegister", { number = d.number })
    end
    return d.number
end

-- Les données du personnage : avancée des messages d'histoire, messages en attente d'un téléphone.
function SMS.getData(player)
    local md = player:getModData()
    if not md.LastSignalSMS then
        md.LastSignalSMS = { msgs = {}, story = {} }
    end
    return md.LastSignalSMS
end

-- Les données d'un téléphone : ses messages et ses contacts.
function SMS.phoneData(phone)
    local d = phone:getModData()
    if not d.sms then d.sms = { msgs = {}, contacts = {} } end
    d.sms.contacts = d.sms.contacts or {}
    return d.sms
end

-- Le téléphone "actif" : celui dont l'écran est ouvert, sinon le premier qui s'allume, sinon le premier.
function SMS.activePhone(player)
    local w = LastSignal.window
    local phone
    if w and w.player == player and w.phone then phone = w.phone end
    phone = phone or LastSignal.hasChargedPhone(player) or LastSignal.findPhones(player)[1]
    if not phone then return nil end
    LastSignal.phoneNumber(phone, player)
    -- Anciens messages rangés sur le personnage (versions d'avant) ou en attente : ils passent sur ce téléphone.
    local pd = SMS.getData(player)
    if (pd.msgs and #pd.msgs > 0) or (pd.pending and #pd.pending > 0) then
        local data = SMS.phoneData(phone)
        for _, m in ipairs(pd.msgs or {}) do table.insert(data.msgs, m) end
        for _, m in ipairs(pd.pending or {}) do table.insert(data.msgs, m) end
        pd.msgs, pd.pending = {}, {}
        while #data.msgs > MAX_MESSAGES do table.remove(data.msgs, 1) end
    end
    return phone
end

-- Le téléphone de ce numéro, s'il est sur le personnage.
function SMS.phoneByNumber(player, number)
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        if phone:getModData().number == number then return phone end
    end
    return nil
end

-- Les messages du téléphone actif (liste vide sans téléphone).
function SMS.messages(player)
    local phone = SMS.activePhone(player)
    return phone and SMS.phoneData(phone).msgs or {}
end

local function playBeep(player, phone)
    phone = phone or LastSignal.hasChargedPhone(player)
    if phone and LastSignal.getBattery(phone) > 0 and not LastSignal.getSettings(phone).silent then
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

-- ---------- Contacts ----------
-- Nom affiché pour un numéro : le nom du contact s'il est enregistré, sinon le numéro.
function SMS.displayName(player, key, phone)
    phone = phone or SMS.activePhone(player)
    if phone and LastSignal.isNumber(key) then
        for _, c in ipairs(SMS.phoneData(phone).contacts) do
            if c.number == key then return c.name end
        end
    end
    return key
end

-- Les contacts du téléphone actif : { name, number }. AmeriGlobe est toujours là.
function SMS.contacts(player)
    local list = { { name = "AmeriGlobe", number = "AmeriGlobe", service = true } }
    local phone = SMS.activePhone(player)
    if phone then
        local own = {}
        for _, c in ipairs(SMS.phoneData(phone).contacts) do table.insert(own, c) end
        table.sort(own, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
        for _, c in ipairs(own) do table.insert(list, c) end
    end
    return list
end

function SMS.addContact(player, name, number)
    local phone = SMS.activePhone(player)
    if not phone or not name or name == "" or not number then return false end
    local list = SMS.phoneData(phone).contacts
    for _, c in ipairs(list) do
        if c.number == number then c.name = name ; return true end
    end
    table.insert(list, { name = name, number = number })
    return true
end

function SMS.removeContact(player, number)
    local phone = SMS.activePhone(player)
    if not phone then return end
    local list = SMS.phoneData(phone).contacts
    for i = #list, 1, -1 do
        if list[i].number == number then table.remove(list, i) end
    end
end

-- Donner son numéro aux joueurs tout proches (ils le reçoivent comme une carte de visite).
function SMS.shareNumber(player)
    local phone = SMS.activePhone(player)
    if not phone then return end
    LastSignal.send(player, "shareNumber", { number = LastSignal.phoneNumber(phone, player), name = SMS.myName(player) })
end

function SMS.receiveCard(player, args)
    if SMS.addContact(player, args.name, args.number) then
        LastSignal.notify(player, "Contact re\195\167u : " .. tostring(args.name) .. " (" .. tostring(args.number) .. ")")
    end
end

-- ---------- Messages ----------
-- Ajoute un message dans la conversation avec "contact" (un numéro ou un service comme "AmeriGlobe").
-- mine = true si c'est le joueur qui l'a envoyé. phone : le téléphone visé (sinon le téléphone actif).
function SMS.add(player, contact, text, mine, phone)
    phone = phone or SMS.activePhone(player)
    local msg = {
        c = contact,
        x = text,
        h = getGameTime():getWorldAgeHours(),
        me = mine and true or false,
        r = mine and true or false, -- "lu"
    }
    if not phone then
        -- Pas de téléphone sur soi : le message attend le prochain téléphone.
        local pd = SMS.getData(player)
        pd.pending = pd.pending or {}
        table.insert(pd.pending, msg)
        return
    end
    local data = SMS.phoneData(phone)
    table.insert(data.msgs, msg)
    while #data.msgs > MAX_MESSAGES do table.remove(data.msgs, 1) end
    if not mine then
        playBeep(player, phone)
        LastSignal.notify(player, "SMS de " .. SMS.displayName(player, contact, phone))
    end
end

-- Liste des conversations, la plus récente en premier. conv.name = numéro ou service ; conv.label = nom affiché.
function SMS.conversations(player)
    local phone = SMS.activePhone(player)
    if not phone then return {} end
    local byName, list = {}, {}
    for _, m in ipairs(SMS.phoneData(phone).msgs) do
        local conv = byName[m.c]
        if not conv then
            conv = { name = m.c, label = SMS.displayName(player, m.c, phone), unread = 0 }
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
    for _, m in ipairs(SMS.messages(player)) do
        if m.c == contact then table.insert(result, m) end
    end
    return result
end

function SMS.markRead(player, contact)
    for _, m in ipairs(SMS.messages(player)) do
        if m.c == contact then m.r = true end
    end
end

function SMS.unreadCount(player)
    local n = 0
    for _, m in ipairs(SMS.messages(player)) do
        if not m.r then n = n + 1 end
    end
    return n
end

-- Nom du joueur tel qu'il apparaît sur sa carte de visite.
function SMS.myName(player)
    return LastSignal.playerName(player)
end

-- Envoyer un SMS à un numéro (ou à AmeriGlobe). Renvoie false et une raison si c'est impossible.
-- Sans réseau, le serveur essaie quand même le "mode direct" (destinataire à moins de 300 m).
function SMS.send(player, to, text)
    if not text or text == "" then return false, "Message vide" end
    local phone = SMS.activePhone(player)
    if not phone then return false, "Pas de t\195\169l\195\169phone" end
    local hidden = LastSignal.getSettings(phone).hiddenNumber or false
    if to == "AmeriGlobe" then
        if not LastSignal.isNetworkUp(player) then return false, "Pas de r\195\169seau" end
        SMS.add(player, to, text, true, phone)
        -- Le service client répond automatiquement (en solo, ça permet de tester l'envoi).
        SMS.add(player, "AmeriGlobe", "Merci pour votre message. Nos bureaux sont ferm\195\169s jusqu'\195\160 nouvel ordre.", false, phone)
        return true
    end
    if to == "Num\195\169ro masqu\195\169" then return false, "Impossible de r\195\169pondre \195\160 un num\195\169ro masqu\195\169" end
    SMS.add(player, to, text, true, phone)
    LastSignal.send(player, "sms", { to = to, text = text, hidden = hidden, from = LastSignal.phoneNumber(phone, player) })
    return true
end

-- Réception d'un SMS (envoyé par le serveur). args.to = numéro visé (absent pour les messages du réseau).
function SMS.receive(player, args)
    local phone = nil
    if args.to then
        phone = SMS.phoneByNumber(player, args.to)
        if not phone then
            -- Ce téléphone n'est plus sur moi : le message retourne à la messagerie du réseau.
            LastSignal.send(player, "smsKeep", args)
            return
        end
    end
    SMS.add(player, args.from, args.text, false, phone)
end

-- Relever la messagerie du réseau pour tous les téléphones qu'on porte.
function SMS.fetch(player)
    local numbers = {}
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        if LastSignal.getBattery(phone) > 0 then table.insert(numbers, LastSignal.phoneNumber(phone, player)) end
    end
    if #numbers > 0 then LastSignal.send(player, "smsFetch", { numbers = numbers }) end
end

local function onServerCommand(module, command, args)
    if module ~= "LastSignal" then return end
    local player = getPlayer()
    if not player then return end
    if command == "sms" then
        SMS.receive(player, args)
    elseif command == "contactCard" then
        SMS.receiveCard(player, args)
    elseif command == "notify" then
        LastSignal.notify(player, args.text)
    elseif command == "key" and LastSignal.Keys then
        LastSignal.Keys.receive(player, args.keyId, args.name, args.from)
    end
end
Events.OnServerCommand.Add(onServerCommand)

Events.EveryTenMinutes.Add(function()
    local player = getPlayer()
    if player then SMS.fetch(player) end
end)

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
