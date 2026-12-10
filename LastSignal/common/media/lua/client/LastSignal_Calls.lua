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
    ["555-0100"] = { label = "AmeriGlobe", region = "kentucky", text = "AmeriGlobe, bonjour. Tous nos conseillers sont occup\195\169s. En cas de panne de r\195\169seau, nos techniciens interviennent depuis le si\195\168ge de Lower River Road. Merci de votre patience.", always = true },
    ["911"]      = { label = "Urgences", region = "kentucky", emergency = true, text = "Vous \195\170tes bien au 911. Toutes les lignes sont satur\195\169es. Restez chez vous, fermez vos portes. Ne vous approchez pas des personnes malades.", always = true },
    ["555-0142"] = { label = "Linda", text = "Ici Linda. Si tu entends \195\167a, on est partis vers le nord. J'ai laiss\195\169 des conserves dans la cave, la cl\195\169 est sous le pot de fleurs. Prends tout." },
    ["555-0177"] = { label = "Garage Harlan", text = "Garage Harlan, Muldraugh. Nous sommes ferm\195\169s jusqu'\195\160 nouvel ordre. Les pi\195\168ces de rechange sont dans l'atelier derri\195\168re, servez-vous si c'est la fin du monde." },
    ["555-0193"] = { label = "Bob (radio)", text = "Bob \195\160 l'appareil, enfin, mon r\195\169pondeur. Fr\195\169quences encore actives au jour 3 : 91.2 et 103.5. Le relais de Riverside tient. Le si\195\168ge d'AmeriGlobe a un g\195\169n\195\169rateur, il para\195\174t." },
    ["555-0118"] = { label = "Ray (AmeriGlobe)", text = "C'est Ray, technicien AmeriGlobe. Le g\195\169n\195\169rateur du si\195\168ge tiendra deux jours. Apr\195\168s, plus rien. Les armoires des locaux techniques repartent avec un tournevis et un peu de ferraille. Si quelqu'un entend \195\167a..." },
    -- Project France : les numéros d'urgence français et l'agence France Télécom (le 14 en 1993).
    ["112"] = { label = "Urgences (112)", region = "france", emergency = true, always = true, text = "Vous \195\170tes bien au 112, num\195\169ro d'urgence europ\195\169en. Toutes les lignes sont satur\195\169es. Restez chez vous et fermez vos volets." },
    ["15"]  = { label = "SAMU", region = "france", emergency = true, always = true, text = "SAMU des Yvelines. Nous ne pouvons plus envoyer d'ambulance. Ne touchez pas les personnes mordues. Isolez-les." },
    ["17"]  = { label = "Police secours", region = "france", emergency = true, always = true, text = "Police secours. Toutes les patrouilles sont engag\195\169es. Barricadez-vous et attendez les consignes de la Pr\195\169fecture." },
    ["18"]  = { label = "Pompiers", region = "france", emergency = true, always = true, text = "Sapeurs-pompiers, centre de traitement de l'alerte. Plus aucun camion disponible. Si un incendie se d\195\169clare, quittez les lieux." },
    ["14"]  = { label = "France T\195\169l\195\169com", region = "france", always = true, text = "France T\195\169l\195\169com, votre agence commerciale. Suite \195\160 des incidents, le r\195\169seau est perturb\195\169. Nos techniciens interviennent depuis les centraux et les relais. Merci de votre patience." },
}

-- La région du jeu : "france" avec Project France, sinon "kentucky".
local function region()
    return LastSignal.Sim and LastSignal.Sim.region() or "kentucky"
end

-- Un numéro enregistré, seulement s'il existe dans la région (pas de 911 en France, pas de 112 au Kentucky).
function Calls.number(num)
    local n = Calls.NUMBERS[num]
    if n and n.region and n.region ~= region() then return nil end
    return n
end

-- Numéros que le joueur connaît (trouvés dans le monde, plus les numéros publics).
function Calls.knownNumbers(player)
    local md = player:getModData()
    md.LastSignalNumbers = md.LastSignalNumbers or {}
    local list = {}
    for num, n in pairs(Calls.NUMBERS) do
        if Calls.number(num) and (n.always or md.LastSignalNumbers[num]) then list[num] = n.label end
    end
    return list
end

function Calls.learn(player, num)
    local md = player:getModData()
    md.LastSignalNumbers = md.LastSignalNumbers or {}
    md.LastSignalNumbers[num] = true
end

function Calls.recorded(num)
    local n = Calls.number(num)
    return n and n.text or nil
end

-- ---------- État de l'appel en cours (un seul à la fois) ----------
-- Calls.current = { who, num, state = "out" | "incoming" | "talk" | "ended", start, lines = {}, recorded, entry, player }
local function now() return getTimestampMs() end

-- ---------- Journal des appels ----------
-- Rangé dans le téléphone (comme les SMS) : chaque appel donne une ligne.
--   { num, dir = "out" | "in" | "missed" | "declined", fail = texte ou nil, dur = secondes, h, clock, date }
local MAX_LOG = 40

local function phoneLog(player)
    local phone = LastSignal.SMS and LastSignal.SMS.activePhone(player)
    if not phone then return nil end
    local d = LastSignal.SMS.phoneData(phone)
    d.calls = d.calls or {}
    return d
end

-- Liste des appels, le plus récent en premier.
function Calls.history(player)
    local d = phoneLog(player)
    local t = {}
    if not d then return t end
    for i = #d.calls, 1, -1 do table.insert(t, d.calls[i]) end
    return t
end

-- Appels manqués pas encore vus (pastille rouge sur l'app Téléphone).
function Calls.missedCount(player)
    local d = phoneLog(player)
    return d and (d.missed or 0) or 0
end

function Calls.seen(player)
    local d = phoneLog(player)
    if d then d.missed = 0 end
end

function Calls.clearHistory(player)
    local d = phoneLog(player)
    if d then d.calls, d.missed = {}, 0 end
end

local function logCall(player, num, dir)
    local d = phoneLog(player)
    if not d then return nil end
    local e = { num = num, dir = dir, dur = 0, h = LastSignal.hours(), clock = LastSignal.clockText(), date = LastSignal.dateText() }
    table.insert(d.calls, e)
    while #d.calls > MAX_LOG do table.remove(d.calls, 1) end
    return e
end

-- Fin d'un appel : durée de la conversation, ou raison de l'échec.
local function finish(c, fail)
    local e = c.entry
    if not e or e.done then return end
    e.done = true
    if c.state == "talk" then
        e.dur = math.floor((now() - c.start) / 1000)
    elseif c.state == "incoming" then
        -- Pas décroché : appel manqué (ou refusé si on a appuyé sur Refuser).
        if fail == "declined" then
            e.dir = "declined"
        else
            e.dir = "missed"
            local d = c.player and phoneLog(c.player)
            if d then d.missed = (d.missed or 0) + 1 end
            if c.player then LastSignal.notify(c.player, "Appel manqu\195\169 : " .. Calls.label(c.player, c.num)) end
            if LastSignal.window then LastSignal.window.callTab = "recent" end
        end
    elseif fail then
        e.fail = fail
    end
end
Calls.finish = finish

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
    if not who or who == "" then return end
    local rec = Calls.number(who)
    local entry = logCall(player, who, "out")
    if not LastSignal.isNetworkUp(player) and not (rec and rec.emergency) then
        -- La raison exacte quand elle vient du téléphone (pas de SIM, code PIN, mode avion...).
        local why = LastSignal.noNetworkReason(player) or "Pas de r\195\169seau"
        Calls.current = { who = who, num = who, state = "ended", start = now(), lines = { why .. "." }, entry = entry, player = player }
        finish(Calls.current, why)
        return
    end
    if rec then
        Calls.current = { who = rec.label .. " (" .. who .. ")", num = who, state = "out", start = now(), lines = {}, recorded = rec.text, entry = entry, player = player }
    else
        Calls.current = { who = who, num = who, state = "out", start = now(), lines = {}, entry = entry, player = player }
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
    finish(c, c.state == "incoming" and "declined" or (c.state == "out" and "Annul\195\169" or nil))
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
            -- Double appel : il apparaît quand même comme manqué.
            local e = logCall(player, p.from, "missed")
            local d = e and phoneLog(player)
            if d then d.missed = (d.missed or 0) + 1 end
            return
        end
        Calls.current = { who = p.from, num = p.from, state = "incoming", start = now(), lines = {}, player = player,
            entry = logCall(player, p.from, "in") }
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
        elseif p.state == "hangup" then
            finish(c)
            table.insert(c.lines, c.state == "incoming" and "Appel manqu\195\169." or "Appel termin\195\169.")
            c.state = "ended"
        elseif p.state == "busy" then
            finish(c, "Occup\195\169")
            c.state = "ended" ; table.insert(c.lines, "Ligne occup\195\169e.")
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
            -- On prévient l'autre téléphone, sinon il sonnerait sans fin.
            if c.player then LastSignal.send(c.player, "call", { to = c.who, state = "hangup", from = myNumber(c.player) }) end
            finish(c, "Pas de r\195\169ponse")
            c.state = "ended"
            table.insert(c.lines, "Pas de r\195\169ponse.")
        end
    elseif c.state == "incoming" and now() - c.start > 25000 then
        finish(c)
        c.state = "ended"
        table.insert(c.lines, "Appel manqu\195\169.")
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
    -- Deux onglets, comme sur les vrais téléphones : Récents (journal) et Contacts.
    local p = win.player
    if not win.callTab then win.callTab = (#Calls.history(p) > 0) and "recent" or "contacts" end
    if win.callTab == "recent" then Calls.seen(p) end
    y = Calls.tabs(win, st, pal, y)
    if win.callTab == "recent" then
        Calls.drawRecents(win, st, pal, y)
        return
    end
    local rows = {}
    local nums = {}
    for num, label in pairs(Calls.knownNumbers(p)) do table.insert(nums, { num = num, label = label }) end
    table.sort(nums, function(a, b) return a.num < b.num end)
    for _, n in ipairs(nums) do
        table.insert(rows, { title = n.label, sub = n.num, fn = function(w2, num) Calls.start(w2.player, num) end, arg = n.num })
    end
    for _, ct in ipairs(LastSignal.SMS.contacts(p)) do
        if not ct.service then
            table.insert(rows, { title = ct.name, sub = ct.number, fn = function(w2, who) Calls.start(w2.player, who) end, arg = ct.number })
        end
    end
    y = U.list(win, st, pal, y, rows)
    U.note(win, st, pal, y + 6, "# : composer un num\195\169ro. Les num\195\169ros cach\195\169s se trouvent sur des cartes de visite et des post-it.", true)
end

-- Onglets Récents / Contacts (avec le nombre d'appels manqués).
local function setTab(win, tab) win.callTab, win.scroll = tab, 0 end

function Calls.tabs(win, st, pal, y)
    local x, w = st.sx + 14, st.sw - 28
    local half = w / 2
    local dark = win:settings().dark
    local back = dark and U.c(0.18, 0.18, 0.2) or U.c(0.89, 0.89, 0.91)
    local front = dark and U.c(0.36, 0.36, 0.39) or U.WHITE
    win:imgTint("map_round", x, y, w, 30, back)
    local missed = Calls.missedCount(win.player)
    local tabs = {
        { id = "recent", label = missed > 0 and ("R\195\169cents (" .. missed .. ")") or "R\195\169cents" },
        { id = "contacts", label = "Contacts" },
    }
    for i, t in ipairs(tabs) do
        local tx = x + (i - 1) * half
        if win.callTab == t.id then win:imgTint("map_round", tx + 2, y + 2, half - 4, 26, front) end
        local col = (t.id == "recent" and missed > 0 and win.callTab ~= "recent") and U.RED or pal.text
        win:text(t.label, tx + half / 2, y + 15 - win:fontHeight(UIFont.Small) / 2, col, UIFont.Small, "center")
        win:zone(tx, y, half, 30, setTab, t.id)
    end
    return y + 40
end

-- Texte court pour une ligne du journal.
local DIR = { out = "Sortant", ["in"] = "Entrant", missed = "Manqu\195\169", declined = "Refus\195\169" }

local function durText(secs)
    if secs < 60 then return secs .. " s" end
    return math.floor(secs / 60) .. " min " .. LastSignal.twoDigits(secs % 60)
end

function Calls.entryText(e)
    local s = DIR[e.dir] or "Appel"
    if e.fail then s = s .. " \194\183 " .. e.fail
    elseif (e.dur or 0) > 0 then s = s .. " \194\183 " .. durText(e.dur) end
    return s
end

-- Heure si c'est aujourd'hui, "Hier", sinon la date.
function Calls.whenText(e)
    if e.date == LastSignal.dateText() then return e.clock or "" end
    if LastSignal.hours() - (e.h or 0) < 48 then return "Hier" end
    return e.date or ""
end

function Calls.drawRecents(win, st, pal, y)
    local list = Calls.history(win.player)
    if #list == 0 then
        U.note(win, st, pal, y + 10, "Aucun appel pour l'instant.", true)
        return
    end
    if win.scroll > #list - 1 then win.scroll = math.max(0, #list - 1) end
    for i = win.scroll + 1, #list do
        local e = list[i]
        if y + 54 > U.bottom(st) - 46 then
            win:text("molette : voir la suite", st.sx + st.sw / 2, U.bottom(st) - 50, pal.sub, UIFont.Small, "center")
            break
        end
        U.card(win, st, pal, y, 48)
        local right = Calls.whenText(e)
        local maxW = st.sw - 70 - win:textWidth(right)
        local name = label(win.player, e.num)
        local rec = Calls.number(e.num)
        if rec and name == e.num then name = rec.label end
        local red = e.dir == "missed"
        win:text(win:ellipsis(name, UIFont.Small, maxW), st.sx + 28, y + 8, red and U.RED or pal.text, UIFont.Small)
        win:text(win:ellipsis(Calls.entryText(e), UIFont.Small, st.sw - 60), st.sx + 28, y + 27, pal.sub, UIFont.Small)
        win:text(right, st.sx + st.sw - 28, y + 8, pal.sub, UIFont.Small, "right")
        -- Toucher une ligne : on rappelle.
        win:zone(st.sx + 14, y, st.sw - 28, 48, function(w2, num) Calls.start(w2.player, num) end, e.num)
        y = y + 54
    end
    U.button(win, st, pal, U.bottom(st) - 44, "Effacer l'historique", function(w2)
        Calls.clearHistory(w2.player)
    end, nil, U.RED)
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
