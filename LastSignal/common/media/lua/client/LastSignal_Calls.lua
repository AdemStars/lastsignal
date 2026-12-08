-- Last Signal : les appels (lot 8).
-- Le chat vocal du jeu n'est pas accessible depuis un mod : un appel est donc "simulé".
--   * Vers un numéro enregistré (AmeriGlobe, numéros cachés trouvés dans le monde) : on entend un message.
--   * Vers un joueur : ça sonne chez lui ; s'il décroche, les paroles s'écrivent à l'écran des deux côtés.
-- Sans écouteurs ni mode silencieux, une sonnerie attire les zombies proches.
require "LastSignal_UI_Smartphone"
require "LastSignal_World"

local U = LastSignal.SmartUI
local W = LastSignal.World

LastSignal.Calls = LastSignal.Calls or {}
local Calls = LastSignal.Calls

-- ---------- Numéros enregistrés ----------
-- Les numéros cachés se trouvent sur des cartes de visite et des post-it (voir LastSignal_Story.lua).
Calls.NUMBERS = {
    ["555-0100"] = { label = "AmeriGlobe", text = "AmeriGlobe, bonjour. Tous nos conseillers sont occup\195\169s. En cas de panne de r\195\169seau, nos techniciens interviennent depuis le si\195\168ge de Lower River Road. Merci de votre patience.", always = true },
    ["911"]      = { label = "Urgences", text = "Vous \195\170tes bien au 911. Toutes les lignes sont satur\195\169es. Restez chez vous, fermez vos portes. Ne vous approchez pas des personnes malades.", always = true },
    ["555-0142"] = { label = "Linda", text = "Ici Linda. Si tu entends \195\167a, on est partis vers le nord. J'ai laiss\195\169 des conserves dans la cave, la cl\195\169 est sous le pot de fleurs. Prends tout." },
    ["555-0177"] = { label = "Garage Harlan", text = "Garage Harlan, Muldraugh. Nous sommes ferm\195\169s jusqu'\195\160 nouvel ordre. Les pi\195\168ces de rechange sont dans l'atelier derri\195\168re, servez-vous si c'est la fin du monde." },
    ["555-0193"] = { label = "Bob (radio)", text = "Bob \195\160 l'appareil, enfin, mon r\195\169pondeur. Fr\195\169quences encore actives au jour 3 : 91.2 et 103.5. Le relais de Riverside tient. Le si\195\168ge d'AmeriGlobe a un g\195\169n\195\169rateur, il para\195\174t." },
    ["555-0118"] = { label = "Ray (AmeriGlobe)", text = "C'est Ray, technicien AmeriGlobe. Le g\195\169n\195\169rateur du si\195\168ge tiendra deux jours. Apr\195\168s, plus rien. Les armoires des locaux techniques repartent avec un tournevis et un peu de ferraille. Si quelqu'un entend \195\167a..." },
}

-- Numéros que le joueur connaît (trouvés dans le monde, plus les numéros publics).
function Calls.knownNumbers(player)
    local md = player:getModData()
    md.LastSignalNumbers = md.LastSignalNumbers or {}
    local list = {}
    for num, n in pairs(Calls.NUMBERS) do
        if n.always or md.LastSignalNumbers[num] then list[num] = n.label end
    end
    return list
end

function Calls.learn(player, num)
    local md = player:getModData()
    md.LastSignalNumbers = md.LastSignalNumbers or {}
    md.LastSignalNumbers[num] = true
end

function Calls.recorded(num)
    local n = Calls.NUMBERS[num]
    return n and n.text or nil
end

-- ---------- État de l'appel en cours (un seul à la fois) ----------
-- Calls.current = { who, state = "out" | "incoming" | "talk" | "ended", start, lines = {}, recorded }
local function now() return getTimestampMs() end

local function ring(player)
    local phone = LastSignal.hasChargedPhone(player)
    if not phone then return end
    local s = LastSignal.getSettings(phone)
    if s.silent then return end
    getSoundManager():playUISound("UIToggleTickBox")
    -- Sans écouteurs, la sonnerie s'entend autour : les zombies viennent voir.
    if not player:getInventory():containsTypeRecurse("LastSignal.Earphones") then
        pcall(function() addSound(player, player:getX(), player:getY(), player:getZ(), 12, 12 * (s.volume or 0.6) + 4) end)
    end
end
Calls.ring = ring

-- Mon numéro (celui du téléphone actif) : l'autre joueur le voit quand je l'appelle.
local function myNumber(player)
    local phone = LastSignal.SMS and LastSignal.SMS.activePhone(player)
    return phone and LastSignal.phoneNumber(phone, player) or nil
end

-- Nom affiché (contact enregistré) pour un numéro.
local function label(player, who)
    return LastSignal.SMS and LastSignal.SMS.displayName(player, who) or who
end
Calls.label = label

function Calls.start(player, who)
    local rec = Calls.NUMBERS[who]
    if not LastSignal.isNetworkUp(player) and not (rec and who == "911") then
        Calls.current = { who = who, state = "ended", start = now(), lines = { "Pas de r\195\169seau." } }
        return
    end
    if rec then
        Calls.current = { who = rec.label .. " (" .. who .. ")", state = "out", start = now(), lines = {}, recorded = rec.text }
    else
        Calls.current = { who = who, state = "out", start = now(), lines = {} }
        LastSignal.send(player, "call", { to = who, state = "ring", from = myNumber(player) })
    end
end

function Calls.say(player, text)
    local c = Calls.current
    if not c or c.state ~= "talk" then return end
    table.insert(c.lines, "Moi : " .. text)
    LastSignal.send(player, "call", { to = c.who, state = "text", text = text, from = myNumber(player) })
end

function Calls.hangup(player)
    local c = Calls.current
    if not c then return end
    if not c.recorded and c.state ~= "ended" then
        LastSignal.send(player, "call", { to = c.who, state = "hangup", from = myNumber(player) })
    end
    Calls.current = nil
end

function Calls.answer(player)
    local c = Calls.current
    if not c or c.state ~= "incoming" then return end
    c.state, c.start = "talk", now()
    LastSignal.send(player, "call", { to = c.who, state = "answer", from = myNumber(player) })
end

-- Ce qui arrive de l'autre joueur (par le serveur).
function Calls.receive(player, p)
    local c = Calls.current
    if p.state == "ring" then
        if c and c.state ~= "ended" then
            LastSignal.send(player, "call", { to = p.from, state = "busy", from = myNumber(player) })
            return
        end
        Calls.current = { who = p.from, state = "incoming", start = now(), lines = {} }
        ring(player)
        LastSignal.notify(player, "Appel de " .. label(player, p.from))
        if LastSignal.window then
            -- Un appel fait sortir le téléphone de la poche.
            if LastSignal.window.tucked then LastSignal.window:untuck() end
            LastSignal.window:open(LastSignal.window.model == "nokia" and "n_call" or "phone")
        end
    elseif c and c.who == p.from then
        if p.state == "answer" then c.state, c.start = "talk", now()
        elseif p.state == "text" then table.insert(c.lines, label(player, p.from) .. " : " .. (p.text or ""))
        elseif p.state == "hangup" then c.state = "ended" ; table.insert(c.lines, "Appel termin\195\169.")
        elseif p.state == "busy" then c.state = "ended" ; table.insert(c.lines, "Ligne occup\195\169e.")
        end
    end
end

local function duration(c)
    local secs = math.floor((now() - c.start) / 1000)
    return LastSignal.twoDigits(math.floor(secs / 60)) .. ":" .. LastSignal.twoDigits(secs % 60)
end

-- Un appel sortant sans réponse au bout de 20 secondes : personne ne décroche.
-- Un numéro enregistré "décroche" au bout de 3 secondes.
local function advance(c)
    if c.state == "out" then
        local waited = now() - c.start
        if c.recorded and waited > 3000 then
            c.state, c.start = "talk", now()
            table.insert(c.lines, c.recorded)
        elseif not c.recorded and waited > 20000 then
            c.state = "ended"
            table.insert(c.lines, "Pas de r\195\169ponse.")
        end
    end
end

Calls.advance, Calls.duration = advance, duration

-- ---------- L'app Téléphone des smartphones ----------
function Calls.draw(win, st, pal)
    local c = Calls.current
    if c then advance(c) end
    if c then
        local X = st.sx
        local y = st.sy + 70
        win:text(win:ellipsis(label(win.player, c.who), UIFont.Large, st.sw - 30), X + st.sw / 2, y, pal.text, UIFont.Large, "center")
        local status = ({ out = "Appel...", incoming = "Appel entrant", talk = "En cours " .. duration(c), ended = "Termin\195\169" })[c.state]
        win:text(status, X + st.sw / 2, y + 34, pal.sub, UIFont.Medium, "center")
        y = y + 74
        for i = math.max(1, #c.lines - 8), #c.lines do
            y = U.note(win, st, pal, y, c.lines[i])
            if y > U.bottom(st) - 120 then break end
        end
        local by = U.bottom(st) - 100
        if c.state == "incoming" then
            U.button(win, st, pal, by, "D\195\169crocher", function(w2) Calls.answer(w2.player) end, nil, U.c(0.2, 0.7, 0.3))
            U.button(win, st, pal, by + 46, "Refuser", function(w2) Calls.hangup(w2.player) end, nil, U.RED)
        else
            if c.state == "talk" and not c.recorded then
                U.button(win, st, pal, by, "Parler", function(w2)
                    w2:askText("Tu dis :", "", function(t) Calls.say(w2.player, t) end)
                end)
            end
            U.button(win, st, pal, by + 46, c.state == "ended" and "Fermer" or "Raccrocher", function(w2) Calls.hangup(w2.player) end, nil, U.RED)
        end
        return
    end
    local y = U.header(win, st, pal, "T\195\169l\195\169phone", "#", function(w2)
        w2:askText("Composer un num\195\169ro :", "555-", function(num) Calls.start(w2.player, num) end, true)
    end)
    local rows = {}
    local nums = {}
    for num, label in pairs(Calls.knownNumbers(win.player)) do table.insert(nums, { num = num, label = label }) end
    table.sort(nums, function(a, b) return a.num < b.num end)
    for _, n in ipairs(nums) do
        table.insert(rows, { title = n.label, sub = n.num, fn = function(w2, num) Calls.start(w2.player, num) end, arg = n.num })
    end
    for _, ct in ipairs(LastSignal.SMS.contacts(win.player)) do
        if not ct.service then
            table.insert(rows, { title = ct.name, sub = ct.number, fn = function(w2, who) Calls.start(w2.player, who) end, arg = ct.number })
        end
    end
    y = U.list(win, st, pal, y, rows)
    U.note(win, st, pal, y + 6, "# : composer un num\195\169ro. Les num\195\169ros cach\195\169s se trouvent sur des cartes de visite et des post-it.", true)
end

-- Réponses du serveur en multijoueur.
local function onServerCommand(module, command, args)
    if module ~= "LastSignal" then return end
    local player = getPlayer()
    if not player then return end
    if command == "call" then Calls.receive(player, args)
    elseif command == "keyRevoke" and LastSignal.Keys and LastSignal.Keys.revoke then LastSignal.Keys.revoke(player, args.keyId)
    end
end
Events.OnServerCommand.Add(onServerCommand)
