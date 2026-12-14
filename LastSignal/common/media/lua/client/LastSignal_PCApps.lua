-- Last Signal : les apps des ordinateurs (lot 11). Les mêmes sur les six systèmes, habillées par le système.
-- Réseau : Messagerie (les SMS du téléphone), Serveur de fichiers, Surveillance, Scanner radio.
-- Histoire : Archives à déchiffrer, Courrier de l'ancien propriétaire, Minitel (Project France).
-- Outils : Encyclopédie (+XP une fois), Tableur d'inventaire, Agenda et journal, Graveur, Antivirus.
-- Détente : Thèmes et fonds (les jeux sont dans LastSignal_Computer.lua et LastSignal_Games.lua).
require "LastSignal_Computer"

local PC = LastSignal.PC
local OS = LastSignal.OS
local W = LastSignal.World
local c = OS.c
local WHITE, BLACK = c(1, 1, 1), c(0, 0, 0)

local function ago(h)
    local d = LastSignal.hours() - (h or 0)
    if d < 1 then return "il y a " .. math.max(1, math.floor(d * 60)) .. " min" end
    if d < 48 then return "il y a " .. math.floor(d) .. " h" end
    return "il y a " .. math.floor(d / 24) .. " j"
end

local function stamp()
    return "Jour " .. (LastSignal.survivalDays() + 1) .. ", " .. LastSignal.clockText()
end

-- Deux colonnes : une liste à gauche (largeur lw), le détail à droite.
local function split(r, lw)
    return { x = r.x, y = r.y, w = lw, h = r.h }, { x = r.x + lw + 8, y = r.y, w = r.w - lw - 8, h = r.h }
end

local function separator(win, r)
    win:rect(r.x - 5, r.y, 1, r.h, win.th.dim)
end

-- =====================================================================
-- Messagerie : les SMS du téléphone qu'on porte, lus et écrits au clavier
-- =====================================================================
PC.register({ id = "messages", label = "Messagerie", icon = "bubble", color = c(0.2, 0.75, 0.35), order = 12, pin = true,
    draw = function(win, r)
        local SMS = LastSignal.SMS
        local phone = SMS and SMS.activePhone(win.player)
        if not phone then
            win:lines({ "La Messagerie affiche les SMS de ton t\195\169l\195\169phone.", "Aucun t\195\169l\195\169phone sur toi." }, nil, r)
            return
        end
        local sim = LastSignal.Sim and LastSignal.Sim.get(phone)
        if not sim then
            win:lines({ "Ton t\195\169l\195\169phone n'a pas de carte SIM : pas de num\195\169ro, pas de messages." }, nil, r)
            return
        end
        local left, right = split(r, 230)
        local th = win.th
        win:button(left.x + 4, left.y + 4, left.w - 8, 26, "Nouveau message", function(w2)
            w2:askText("Num\195\169ro du destinataire :", "555-", function(num)
                w2:askText("Message \195\160 " .. num .. " :", "", function(text)
                    local ok, why = SMS.send(w2.player, num, text)
                    w2:toast(ok and "Message envoy\195\169" or (why or "Envoi impossible"))
                    if ok then w2.conv = num end
                end)
            end, true)
        end, nil, true)
        local y = left.y + 38
        local convs = SMS.conversations(win.player)
        if #convs == 0 then win:text("Aucune conversation.", left.x + 8, y, th.dim, th.font) end
        for _, conv in ipairs(convs) do
            if y > left.y + left.h - 24 then break end
            local right2 = conv.unread > 0 and ("(" .. conv.unread .. ")") or nil
            y = win:row(left, y, conv.label, right2, function(w2, name) w2.conv = name end, conv.name, win.conv == conv.name)
        end
        separator(win, right)
        if not win.conv then
            win:lines({ "Num\195\169ro de ton t\195\169l\195\169phone : " .. sim.number, "", "Choisis une conversation \195\160 gauche." }, nil, right)
            return
        end
        SMS.markRead(win.player, win.conv)
        local msgs = SMS.thread(win.player, win.conv)
        local lh = win:fontHeight(th.font) + 4
        local bottom = right.y + right.h - 40
        -- Les messages les plus récents en bas.
        local blocks = {}
        local total = 0
        for i = #msgs, 1, -1 do
            local m = msgs[i]
            local lines = win:wrap(m.x, th.font, right.w * 0.7)
            total = total + #lines * lh + 10
            if total > bottom - right.y then break end
            table.insert(blocks, 1, { m = m, lines = lines })
        end
        y = bottom - total
        for _, b in ipairs(blocks) do
            local bw = 0
            for _, l in ipairs(b.lines) do bw = math.max(bw, win:textWidth(l, th.font)) end
            bw = bw + 16
            local bx = b.m.me and (right.x + right.w - bw - 4) or (right.x + 4)
            win:rect(bx, y, bw, #b.lines * lh + 6, b.m.me and th.accent or th.btn)
            for i, l in ipairs(b.lines) do
                win:text(l, bx + 8, y + 3 + (i - 1) * lh, b.m.me and WHITE or th.btnText, th.font)
            end
            y = y + #b.lines * lh + 10
        end
        win:button(right.x + right.w - 130, right.y + right.h - 30, 126, 26, "R\195\169pondre", function(w2)
            w2:askText("Message \195\160 " .. SMS.displayName(w2.player, w2.conv) .. " :", "", function(text)
                local ok, why = SMS.send(w2.player, w2.conv, text)
                if not ok then w2:toast(why or "Envoi impossible") end
            end)
        end, nil, true)
    end })

-- =====================================================================
-- Serveur de fichiers : des documents partagés entre survivants (réseau + serveur de données)
-- =====================================================================
PC.register({ id = "files", label = "Serveur de fichiers", icon = "server", color = c(0.45, 0.45, 0.6), order = 14,
    draw = function(win, r)
        if not win:needOnline(r) then return end
        if not W.dataServerUp() then
            win:lines({ "Le serveur de fichiers ne r\195\169pond pas.", "Il faut un serveur de donn\195\169es aliment\195\169 quelque part sur le r\195\169seau." }, nil, r)
            return
        end
        local files = W.data().files or {}
        local left, right = split(r, 260)
        win:button(left.x + 4, left.y + 4, left.w - 8, 26, "Publier un document", function(w2)
            w2:askText("Titre du document :", "", function(title)
                w2:askText("Texte du document :", "", function(text)
                    LastSignal.send(w2.player, "fileShare", { title = title, text = text })
                    w2:toast("Document publi\195\169")
                end)
            end)
        end, nil, true)
        local notes = win.md.LastSignalNotes or {}
        if #notes > 0 then
            win:button(left.x + 4, left.y + 34, left.w - 8, 26, "Publier mes notes du PC", function(w2)
                LastSignal.send(w2.player, "fileShare", { title = "Notes de " .. LastSignal.playerName(w2.player), text = table.concat(w2.md.LastSignalNotes, " / ") })
                w2:toast("Notes publi\195\169es")
            end)
        end
        local y = left.y + 68
        if #files == 0 then win:text("Aucun document.", left.x + 8, y, win.th.dim, win.th.font) end
        for i = #files, 1, -1 do
            if y > left.y + left.h - 24 then break end
            local f = files[i]
            y = win:row(left, y, f.title, f.author, function(w2, idx) w2.fileIdx = idx ; w2.scroll = 0 end, i, win.fileIdx == i)
        end
        separator(win, right)
        local f = win.fileIdx and files[win.fileIdx]
        if f then
            win:lines({ f.title, "Par " .. f.author .. ", " .. ago(f.h), "", f.text }, nil, right)
        else
            win:lines({ "Les documents publi\195\167s ici se lisent depuis tous les ordinateurs reli\195\169s au r\195\169seau." }, nil, right)
        end
    end })

-- =====================================================================
-- Surveillance : caméras et capteurs posés par le joueur
-- =====================================================================
PC.register({ id = "watch", label = "Surveillance", icon = "camera", color = c(0.85, 0.5, 0.15), order = 16,
    draw = function(win, r)
        if not win:needOnline(r) then return end
        local me = LastSignal.playerName(win.player)
        local th = win.th
        local y = r.y + 6
        win:text("CAM\195\137RAS", r.x + 8, y, th.dim, th.font)
        y = y + 22
        local cams, n = W.data().cameras or {}, 0
        local cw = (r.w - 24) / 2
        for id, cam in pairs(cams) do
            if cam.owner == me then
                local col, row = n % 2, math.floor(n / 2)
                local x, cy = r.x + 8 + col * (cw + 8), y + row * 96
                if cy < r.y + r.h - 200 then
                    win:rect(x, cy, cw, 88, c(0.08, 0.1, 0.09))
                    local alert = (cam.zombies or 0) >= 5
                    win:text(cam.name or id, x + 8, cy + 6, WHITE, UIFont.Small)
                    win:text(cam.powered == false and "Pas de courant" or ((cam.zombies or 0) .. " zombie(s), " .. (cam.players or 0) .. " joueur(s)"),
                        x + 8, cy + 30, alert and c(1, 0.6, 0.3) or c(0.4, 1, 0.5), UIFont.Small)
                    win:text(cam.seenH and ago(cam.seenH) or "jamais", x + 8, cy + 54, c(0.7, 0.7, 0.7), UIFont.Small)
                end
                n = n + 1
            end
        end
        if n == 0 then win:text("Aucune cam\195\169ra. Pose une cam\195\169ra de surveillance (clic droit sur l'objet).", r.x + 8, y, th.fg, th.font) ; n = 1 end
        y = y + math.ceil(n / 2) * 96 + 10
        win:text("CAPTEURS", r.x + 8, y, th.dim, th.font)
        y = y + 22
        local any = false
        for _, s in pairs(W.data().sensors or {}) do
            if s.owner == me and y < r.y + r.h - 20 then
                any = true
                local kindLabel = ({ door = "Porte", alarm = "Alarme" })[s.kind or ""] or "Capteur"
                local state = (s.lastCount or 0) .. " zombie(s)"
                if s.kind == "door" then state = (s.lastCount or 0) > 0 and "ouverte" or "ferm\195\169e" end
                if s.kind == "alarm" then state = (s.lastCount or 0) > 0 and "INTRUSION" or "calme" end
                y = win:row(r, y, kindLabel .. " : " .. s.name, state .. " (" .. (s.seenH and ago(s.seenH) or "jamais") .. ")")
            end
        end
        if not any then win:text("Aucun capteur.", r.x + 8, y, th.fg, th.font) end
    end })

-- =====================================================================
-- Scanner radio : les fréquences qu'on capte encore (pas besoin de réseau)
-- =====================================================================
local STATIONS = {
    kentucky = {
        { f = "89.4", name = "Radio Knox", lines = { "...et maintenant un peu de country pour bien commencer la journ\195\169e...",
            "Bulletin sp\195\169cial : restez chez vous, fermez portes et fen\195\170tres.", "Nous continuons d'\195\169mettre tant que nous le pouvons.", "(silence)" } },
        { f = "91.2", name = "Bob (radioamateur)", lines = { "Ici Bob. Beaucoup de trafic ce soir, les relais saturent.",
            "Le relais de Riverside tient bon. Pigtail Road aussi.", "Je coupe pour \195\169conomiser la batterie. 73.", "(porteuse vide)" } },
        { f = "98.0", name = "Diffusion d'urgence", lines = { "Ceci est un message du syst\195\168me de diffusion d'urgence.",
            "Les habitants du comt\195\169 doivent rester chez eux jusqu'\195\160 nouvel ordre.", "Ceci est un message du syst\195\168me de diffusion d'urgence.", "(bip continu)" } },
        { f = "103.5", name = "Militaire (cod\195\169)", lines = { "...Cl\195\180ture, secteur 4, n\195\169gatif, je r\195\169p\195\168te n\195\169gatif...",
            "...repli sur le point Charlie, fin...", "...plus aucun contact avec Louisville...", "(friture)" } },
    },
    france = {
        { f = "87.8", name = "Radio Yvelines", lines = { "...un peu de vari\195\169t\195\169 fran\195\167aise pour bien commencer la journ\195\169e...",
            "Flash sp\195\169cial : la pr\195\169fecture demande de rester chez soi.", "Nous \195\169mettons tant que le groupe \195\169lectrog\195\168ne tient.", "(silence)" } },
        { f = "92.0", name = "F6KXR (radioamateur)", lines = { "Ici F6KXR. Beaucoup de trafic ce soir, les relais saturent.",
            "Le relais de Marly tient bon.", "Je coupe pour \195\169conomiser la batterie. 73.", "(porteuse vide)" } },
        { f = "104.5", name = "Pr\195\169fecture (urgence)", lines = { "Message de la pr\195\169fecture des Yvelines : restez \195\160 votre domicile.",
            "Les rassemblements sont interdits. Rationnez l'eau.", "Message de la pr\195\169fecture des Yvelines.", "(bip continu)" } },
        { f = "106.1", name = "Militaire (cod\195\169)", lines = { "...secteur 4, n\195\169gatif, je r\195\169p\195\168te n\195\169gatif...",
            "...repli sur Versailles, fin...", "...plus aucun contact avec Paris...", "(friture)" } },
    },
}

PC.register({ id = "scanner", label = "Scanner radio", icon = "radio", color = c(0.55, 0.35, 0.8), order = 18,
    draw = function(win, r)
        local th = win.th
        local region = OS.france() and "france" or "kentucky"
        local list = {}
        for _, s in ipairs(STATIONS[region]) do table.insert(list, s) end
        for _, b in pairs(W.data().bridges or {}) do
            table.insert(list, { f = "PONT", name = "Pont radio de " .. tostring(b.owner or "?"), bridge = b })
        end
        local left, right = split(r, 280)
        local y = left.y + 6
        for i, s in ipairs(list) do
            y = win:row(left, y, s.f .. "  " .. s.name, nil, function(w2, idx) w2.freq = idx end, i, win.freq == i)
        end
        separator(win, right)
        local s = win.freq and list[win.freq]
        if not s then
            win:lines({ "Choisis une fr\195\169quence \195\160 gauche.", "", "Le scanner \195\169coute les ondes : il marche sans r\195\169seau." }, nil, right)
            return
        end
        local text
        if s.bridge then
            text = s.bridge.powered and "Le pont relaie les talkies-walkies vers les t\195\169l\195\169phones." or "(pont \195\169teint)"
        else
            local day = LastSignal.survivalDays()
            text = s.lines[math.min(#s.lines, day + 1)]
        end
        win:lines({ "\195\137coute du " .. s.f .. " : " .. s.name, "", text }, nil, right)
        win:button(right.x + 8, right.y + right.h - 34, 160, 26, "\195\137couter un moment", function(w2)
            if (w2.listenedAt or 0) + 30000 > getTimestampMs() then w2:toast("Rien de nouveau pour l'instant") return end
            w2.listenedAt = getTimestampMs()
            LastSignal.reduceBoredom(w2.player, 4)
            w2:toast("Tu \195\169coutes les ondes un moment.")
        end)
    end })

-- =====================================================================
-- Archives à déchiffrer
-- =====================================================================
PC.register({ id = "archives", label = "Archives", icon = "lock", color = c(0.35, 0.35, 0.4), order = 32,
    draw = function(win, r)
        local th = win.th
        local arch = win.md.lsArch or {}
        if #arch == 0 then
            win:lines({ "Aucun fichier chiffr\195\169 sur ce disque." }, nil, r)
            return
        end
        local left, right = split(r, 280)
        local y = left.y + 6
        for i, a in ipairs(arch) do
            local def = OS.archive(a.id)
            if def then
                y = win:row(left, y, def.file, a.enc and "Chiffr\195\169" or "D\195\169chiffr\195\169", function(w2, idx) w2.archIdx = idx end, i, win.archIdx == i)
            end
        end
        separator(win, right)
        local a = win.archIdx and arch[win.archIdx]
        local def = a and OS.archive(a.id)
        if not def then
            win:lines({ "Des fichiers chiffr\195\169s laiss\195\169s par l'ancien propri\195\169taire.", "D\195\169chiffrer demande \195\137lectricit\195\169 2 et un peu de temps." }, nil, right)
            return
        end
        if not a.enc then
            win:lines({ def.title, "", def.text }, nil, right)
            return
        end
        -- Un aperçu brouillé.
        local scrambled = string.gsub(def.text, "%a", function(ch) return ZombRand(3) == 0 and "#" or ch end)
        win:lines({ def.file, "", "Contenu chiffr\195\169 :", string.sub(scrambled, 1, 90) .. "..." }, nil, right)
        win:button(right.x + 8, right.y + right.h - 34, 220, 26, "D\195\169chiffrer (\195\137lectricit\195\169 2)", function(w2, entry)
            local lvl = LastSignal.perkLevel(w2.player, Perks.Electricity)
            if lvl < 2 then w2:toast("Il faut \195\137lectricit\195\169 2") return end
            w2:toast("D\195\169chiffrement en cours...")
            LastSignal.doAction(w2.player, 600, "Craft", function(p)
                if lvl >= 4 or ZombRand(100) < 70 then
                    entry.enc = false
                    LastSignal.addXP(p, Perks.Electricity, 8)
                    w2:save()
                    LastSignal.notify(p, "Fichier d\195\169chiffr\195\169")
                else
                    LastSignal.notify(p, "Cl\195\169 incorrecte : r\195\169essaie")
                end
            end)
        end, a, true)
    end })

-- =====================================================================
-- Courrier de l'ancien propriétaire
-- =====================================================================
PC.register({ id = "mail", label = "Courrier", icon = "mail", color = c(0.25, 0.55, 0.9), order = 34, pin = true,
    draw = function(win, r)
        local th = win.th
        local mails = win.md.lsMail or {}
        local owner = win.md.lsOwner and win.md.lsOwner.name or "?"
        local top = { x = r.x, y = r.y, w = r.w, h = math.min(170, r.h / 2) }
        win:text("Bo\195\174te de " .. owner, r.x + 8, r.y + 4, th.dim, th.font)
        local y = r.y + 26
        win:rect(r.x, y, r.w, 1, th.dim)
        y = y + 2
        if #mails == 0 then win:text("Aucun message.", r.x + 8, y + 4, th.fg, th.font) end
        for i, m in ipairs(mails) do
            if y > top.y + top.h then break end
            local label = (m.read and "  " or "* ") .. m.from .. " : " .. m.subj
            y = win:row(r, y, label, m.date, function(w2, idx) w2.mailIdx = idx ; w2.scroll = 0 end, i, win.mailIdx == i)
        end
        local body = { x = r.x, y = top.y + top.h + 10, w = r.w, h = r.h - top.h - 10 }
        win:rect(r.x, body.y - 4, r.w, 1, th.dim)
        local m = win.mailIdx and mails[win.mailIdx]
        if not m then return end
        if not m.read then
            m.read = true
            if m.learn and LastSignal.Calls then
                LastSignal.Calls.learn(win.player, m.learn)
                LastSignal.notify(win.player, "Num\195\169ro not\195\169 : " .. m.learn)
            end
            win:save()
        end
        win:lines({ "De : " .. m.from .. "      Date : " .. m.date, "Objet : " .. m.subj, "", m.body }, nil, body)
    end })

-- =====================================================================
-- Minitel 3615 SURVIE (Project France : il remplace le Web de 1993)
-- =====================================================================
local MINI_CYAN, MINI_GREEN, MINI_MAGENTA, MINI_YELLOW = c(0, 1, 1), c(0, 1, 0), c(1, 0, 1), c(1, 1, 0)

local MINITEL_MENU = {
    { id = "msg", label = "Messagerie entre survivants" },
    { id = "meteo", label = "M\195\169t\195\169o des Yvelines" },
    { id = "annuaire", label = "Annuaire des num\195\169ros" },
    { id = "consignes", label = "Consignes de la Pr\195\169fecture" },
    { id = "troc", label = "Troc et petites annonces" },
    { id = "relais", label = "Carte des relais France T\195\169l\195\169com" },
}

local function miniWeather()
    local lines = {}
    pcall(function()
        local cm = getClimateManager()
        local t = cm:getTemperature()
        table.insert(lines, "Temp\195\169rature : " .. math.floor(t + 0.5) .. " \194\176C")
        local rain = cm:getRainIntensity()
        table.insert(lines, rain > 0.1 and "Pluie en cours." or "Pas de pluie.")
        local fc = cm:getClimateForecaster()
        local day = fc and fc:getForecast(1)
        if day then
            table.insert(lines, "Demain : de " .. math.floor(day:getTemperature():getTotalMin() + 0.5) .. " \195\160 "
                .. math.floor(day:getTemperature():getTotalMax() + 0.5) .. " \194\176C")
        end
    end)
    if #lines == 0 then lines = { "Pas de relev\195\169 disponible." } end
    return lines
end

local CONSIGNES = {
    "Restez \195\160 votre domicile. Fermez portes et volets.",
    "Ne vous approchez pas des personnes malades, m\195\170me de votre famille.",
    "Rationnez l'eau : les coupures sont pr\195\169vues.",
    "Les urgences r\195\169pondent au 15, 17, 18 et 112. Les lignes sont satur\195\169es.",
    "Les r\195\169seaux mobiles seront coup\195\169s pour \195\169viter la panique. (Message non confirm\195\169.)",
}

PC.register({ id = "minitel", label = "Minitel", title = "Minitel : 3615 SURVIE", icon = "minitel", color = c(0.6, 0.45, 0.3), order = 30, pin = true,
    when = function(win) return OS.france() end,
    draw = function(win, r)
        local mono = UIFont.Code or UIFont.Small
        win:rect(r.x, r.y, r.w, r.h, BLACK)
        -- Bandeau en mosaïque.
        local cols = { MINI_CYAN, MINI_GREEN, MINI_MAGENTA, WHITE }
        for i = 0, 15 do win:rect(r.x + 10 + i * 12, r.y + 10, 10, 8, cols[i % 4 + 1]) end
        win:text("3615 SURVIE", r.x + r.w / 2, r.y + 26, MINI_YELLOW, UIFont.Large, "center")
        win:text("Le service des survivants des Yvelines", r.x + r.w / 2, r.y + 60, MINI_CYAN, mono, "center")
        local body = { x = r.x + 20, y = r.y + 90, w = r.w - 40, h = r.h - 140 }
        local online = win:online()
        local page = win.miniPage
        if not online and page ~= "relais" and page ~= "consignes" then
            win:text("Pas de tonalit\195\169 : la ligne t\195\169l\195\169phonique est coup\195\169e.", body.x, body.y, MINI_MAGENTA, mono)
            win:text("R\195\169parez le central, ou approchez-vous d'une antenne.", body.x, body.y + 22, WHITE, mono)
            page = nil
        end
        if not page then
            if online then
                for i, it in ipairs(MINITEL_MENU) do
                    local y = body.y + (i - 1) * 30
                    win:rect(body.x, y, 26, 22, MINI_CYAN)
                    win:text(tostring(i), body.x + 13, y + 2, BLACK, mono, "center")
                    win:text(it.label, body.x + 40, y + 2, WHITE, mono)
                    win:zone(body.x, y, body.w, 26, function(w2, id) w2.miniPage = id ; w2.scroll = 0 ; w2.thread = nil end, it.id)
                end
            end
        elseif page == "msg" then
            local saved = win.th
            win.th = { fg = WHITE, bg = BLACK, dim = MINI_CYAN, link = MINI_YELLOW, font = mono, era = 1993 }
            if PC.forumReady(win, body) then PC.drawForum(win, body, "msg") end
            win.th = saved
        else
            local lines = {}
            if page == "meteo" then
                lines = miniWeather()
            elseif page == "annuaire" then
                for num, n in pairs(LastSignal.Calls and LastSignal.Calls.knownNumbers(win.player) or {}) do
                    table.insert(lines, num .. "  " .. n)
                end
                if #lines == 0 then lines = { "Aucun num\195\169ro connu." } end
            elseif page == "consignes" then
                for i = 1, math.min(#CONSIGNES, LastSignal.survivalDays() + 2) do table.insert(lines, "- " .. CONSIGNES[i]) end
            elseif page == "troc" then
                local market = W.data().market or {}
                for i = #market, math.max(1, #market - 8), -1 do
                    table.insert(lines, market[i].author .. " : " .. market[i].text)
                end
                if #lines == 0 then lines = { "Aucune annonce. Publiez la v\195\180tre depuis l'app Troc du t\195\169l\195\169phone." } end
            elseif page == "relais" then
                for _, n in ipairs(LastSignal.relaysByDistance and LastSignal.relaysByDistance(win.player) or {}) do
                    if #lines < 9 then
                        table.insert(lines, n.r.name .. " : " .. LastSignal.relayStatus(n.r) .. " (" .. LastSignal.distanceText(n.d) .. ")")
                    end
                end
                if #lines == 0 then lines = { "Aucun relais connu." } end
            end
            local y = body.y
            for _, l in ipairs(lines) do
                for _, w in ipairs(win:wrap(l, mono, body.w)) do
                    if y < body.y + body.h then win:text(w, body.x, y, WHITE, mono) end
                    y = y + 20
                end
            end
        end
        -- Les touches du Minitel.
        local ky = r.y + r.h - 38
        for i, k in ipairs({ { "Sommaire", nil }, { "Retour", "back" } }) do
            local kx = r.x + 20 + (i - 1) * 130
            win:rect(kx, ky, 120, 26, c(0.75, 0.75, 0.75))
            win:text(k[1], kx + 60, ky + 4, BLACK, mono, "center")
            win:zone(kx, ky, 120, 26, function(w2) w2.miniPage = nil ; w2.thread = nil end)
        end
    end })

-- =====================================================================
-- Encyclopédie : des articles pratiques. Étudier un article donne un peu d'XP, une fois par personnage.
-- =====================================================================
local ENCYCLO = {
    { id = "cooking", label = "Cuisine", perk = "Cooking", text = {
        "Les conserves se gardent des ann\195\169es ; la viande fra\195\174che deux jours sans r\195\169frig\195\169rateur.",
        "Cuire les aliments les rend plus nourrissants et \195\169vite les maladies. Une soupe utilise les restes.",
        "Faites bouillir l'eau de pluie ou de rivi\195\168re avant de la boire." } },
    { id = "electricity", label = "\195\137lectricit\195\169", perk = "Electricity", text = {
        "Un g\195\169n\195\169rateur se branche sur le tableau par un inverseur : sans lui, le courant repart dans la ligne.",
        "Il alimente les pi\195\168ces dans un rayon d'environ 20 cases. Il s'use : pr\195\169voyez des pi\195\168ces de rechange.",
        "Les appareils d\195\169mont\195\169s donnent des composants et de l'exp\195\169rience." } },
    { id = "mechanics", label = "M\195\169canique", perk = "Mechanics", text = {
        "Une voiture qui ne d\195\169marre pas : batterie, bougies ou r\195\169servoir vide.",
        "Les pneus et les freins s'usent vite sur les routes ab\195\174m\195\169es. Gardez un cric dans le coffre.",
        "Les garages et les parkings de concessionnaires cachent souvent des pi\195\168ces neuves." } },
    { id = "farming", label = "Agriculture", perk = "Farming", text = {
        "Labourez avant de semer, arrosez sans noyer : une plante trop arros\195\169e pourrit.",
        "Les pommes de terre et les choux poussent vite ; les tomates demandent plus de soin.",
        "Gardez des graines pour la saison suivante." } },
    { id = "medicine", label = "M\195\169decine", perk = "Doctor", text = {
        "Nettoyez une plaie avant de la bander ; changez les pansements sales.",
        "Une attelle aide une fracture \195\160 gu\195\169rir. Les antibiotiques soignent les infections, pas les morsures.",
        "Reposez-vous : le sommeil acc\195\169l\195\168re la gu\195\169rison." } },
    { id = "fishing", label = "P\195\170che et chasse", perk = "Fishing", text = {
        "P\195\170chez t\195\180t le matin ou le soir ; les vers font de bons app\195\162ts.",
        "Un filet laiss\195\169 dans l'eau p\195\170che tout seul pendant que vous dormez.",
        "Les pi\195\168ges \195\160 lapins se posent pr\195\168s des buissons et des arbres." } },
    { id = "carpentry", label = "Menuiserie", perk = "Woodwork", text = {
        "Barricadez les fen\195\170tres du rez-de-chauss\195\169e en premier.",
        "Un mur en bois se construit avec des planches et des clous ; il faut un marteau.",
        "D\195\169monter les meubles donne des planches : utile quand la for\195\170t est loin." } },
    { id = "guide", label = "Guide du r\195\169seau", text = {
        "Le r\195\169seau tombe quelques jours apr\195\168s le d\195\169but de l'\195\169pid\195\169mie. Un local technique r\195\169par\195\169 (tournevis,",
        "ferraille \195\169lectronique, courant) couvre environ 450 m. Le si\195\168ge couvre tout le comt\195\169.",
        "Chaque op\195\169rateur a ses relais : l'itin\195\169rance s'ouvre dans le panneau du relais." } },
}

PC.register({ id = "encyclo", label = "Encyclop\195\169die", icon = "book", color = c(0.75, 0.3, 0.3), order = 40,
    draw = function(win, r)
        local th = win.th
        local left, right = split(r, 200)
        local y = left.y + 6
        local pmd = win.player:getModData()
        pmd.LastSignalEncyclo = pmd.LastSignalEncyclo or {}
        for i, e in ipairs(ENCYCLO) do
            y = win:row(left, y, e.label, pmd.LastSignalEncyclo[e.id] and "lu" or nil, function(w2, idx) w2.encIdx = idx ; w2.scroll = 0 end, i, win.encIdx == i)
        end
        separator(win, right)
        local e = win.encIdx and ENCYCLO[win.encIdx]
        if not e then
            win:lines({ "Choisis un article \195\160 gauche.", "", "\195\137tudier un article prend une heure et donne un peu d'exp\195\169rience,",
                "une seule fois par article et par personnage (moins qu'un vrai livre)." }, nil, right)
            return
        end
        local list = { e.label, "" }
        for _, l in ipairs(e.text) do table.insert(list, l) end
        win:lines(list, nil, { x = right.x, y = right.y, w = right.w, h = right.h - 40 })
        if not e.perk then return end
        if pmd.LastSignalEncyclo[e.id] then
            win:text("Article d\195\169j\195\160 \195\169tudi\195\169.", right.x + 8, right.y + right.h - 28, th.dim, th.font)
            return
        end
        win:button(right.x + 8, right.y + right.h - 34, 240, 26, "\195\137tudier l'article (+XP, 1 h)", function(w2, entry)
            LastSignal.doAction(w2.player, 900, "Craft", function(p)
                local done = p:getModData().LastSignalEncyclo or {}
                p:getModData().LastSignalEncyclo = done
                if done[entry.id] then return end
                done[entry.id] = true
                local perk = LastSignal.try(function() return Perks[entry.perk] end)
                if perk then LastSignal.addXP(p, perk, 30) end
                LastSignal.reduceBoredom(p, 5)
                LastSignal.notify(p, "Article \195\169tudi\195\169 : " .. entry.label .. " (+XP)")
            end)
        end, e, true)
    end })

-- =====================================================================
-- Tableur d'inventaire : ce qu'il y a dans les meubles autour de l'ordinateur
-- =====================================================================
local function categoryName(cat)
    local key = "IGUI_ItemCat_" .. cat
    local ok, txt = pcall(getText, key)
    if ok and txt and txt ~= key then return txt end
    return cat
end

local function scanAround(win)
    local x0, y0, z = win:pos()
    x0, y0 = math.floor(x0), math.floor(y0)
    local counts, where, total = {}, {}, 0
    local cell = getCell()
    for dx = -12, 12 do
        for dy = -12, 12 do
            local sq = cell:getGridSquare(x0 + dx, y0 + dy, z)
            if sq then
                local objs = sq:getObjects()
                for i = 0, objs:size() - 1 do
                    local cont = LastSignal.call(objs:get(i), "getContainer")
                    if cont then
                        local items = cont:getItems()
                        local room = LastSignal.call(sq, "getRoom")
                        local place = room and LastSignal.call(room, "getName") or "dehors"
                        for k = 0, items:size() - 1 do
                            local it = items:get(k)
                            local cat = LastSignal.call(it, "getDisplayCategory") or "Item"
                            counts[cat] = (counts[cat] or 0) + 1
                            where[cat] = where[cat] or {}
                            where[cat][place] = (where[cat][place] or 0) + 1
                            total = total + 1
                        end
                    end
                end
            end
        end
    end
    local rows = {}
    for cat, n in pairs(counts) do
        local best, bestN = "?", 0
        for place, k in pairs(where[cat]) do if k > bestN then best, bestN = place, k end end
        table.insert(rows, { cat = categoryName(cat), n = n, where = best })
    end
    table.sort(rows, function(a, b) return a.n > b.n end)
    return { rows = rows, total = total, at = stamp() }
end

PC.register({ id = "sheet", label = "Tableur", icon = "grid", color = c(0.2, 0.6, 0.35), order = 42,
    draw = function(win, r)
        local th = win.th
        if not win.sheet then
            local ok, res = pcall(scanAround, win)
            win.sheet = ok and res or { rows = {}, total = 0, at = stamp() }
        end
        local sh = win.sheet
        local cols = { r.x + 4, r.x + r.w * 0.45, r.x + r.w * 0.62 }
        local lh = win:fontHeight(th.font) + 6
        local y = r.y + 4
        win:rect(r.x, y, r.w, lh, th.btn)
        win:text("Cat\195\169gorie", cols[1] + 4, y + 3, th.btnText, th.font)
        win:text("Quantit\195\169", cols[2] + 4, y + 3, th.btnText, th.font)
        win:text("Surtout rang\195\169 o\195\185", cols[3] + 4, y + 3, th.btnText, th.font)
        y = y + lh
        local maxRows = math.floor((r.h - 90) / lh)
        for i = 1 + win.scroll, math.min(#sh.rows, win.scroll + maxRows) do
            local row = sh.rows[i]
            win:rect(r.x, y + lh - 1, r.w, 1, th.dim)
            win:text(win:ellipsis(row.cat, th.font, cols[2] - cols[1] - 8), cols[1] + 4, y + 3, th.fg, th.font)
            win:text(tostring(row.n), cols[2] + 4, y + 3, th.fg, th.font)
            win:text(win:ellipsis(row.where, th.font, r.x + r.w - cols[3] - 8), cols[3] + 4, y + 3, th.fg, th.font)
            y = y + lh
        end
        for _, cx in ipairs({ cols[2], cols[3] }) do win:rect(cx, r.y + 4, 1, y - r.y - 4, th.dim) end
        win:text("Total : " .. sh.total .. " objets dans les meubles \195\160 12 cases autour (relev\195\169 : " .. sh.at .. ")",
            r.x + 4, r.y + r.h - 54, th.fg, th.font)
        win:button(r.x + 4, r.y + r.h - 30, 140, 26, "Actualiser", function(w2) w2.sheet = nil end, nil, true)
    end })

-- =====================================================================
-- Agenda et journal
-- =====================================================================
PC.register({ id = "agenda", label = "Agenda", title = "Agenda et journal", icon = "calendar", color = c(0.9, 0.35, 0.3), order = 44,
    draw = function(win, r)
        local th = win.th
        local tab = win.agendaTab or "journal"
        win:button(r.x + 4, r.y + 4, 120, 26, "Journal", function(w2) w2.agendaTab = "journal" end, nil, tab == "journal")
        win:button(r.x + 132, r.y + 4, 120, 26, "Agenda", function(w2) w2.agendaTab = "agenda" end, nil, tab == "agenda")
        local body = { x = r.x, y = r.y + 40, w = r.w, h = r.h - 40 }
        if tab == "agenda" then
            local list = { "Aujourd'hui : " .. LastSignal.dateText(true), "", "Agenda de " .. (win.md.lsOwner and win.md.lsOwner.name or "l'ancien propri\195\169taire") .. " :" }
            for _, a in ipairs(win.md.lsAgenda or {}) do table.insert(list, "- " .. a) end
            if #(win.md.lsAgenda or {}) == 0 then table.insert(list, "(vide)") end
            win:lines(list, nil, body)
            return
        end
        local journal = win.md.lsJournal or {}
        local list = { "> Nouvelle entr\195\169e|__add", "" }
        for i = #journal, 1, -1 do
            table.insert(list, journal[i].t .. " : " .. journal[i].text)
        end
        if #journal == 0 then table.insert(list, "Le journal est vide. \195\137cris ce qui s'est pass\195\169 aujourd'hui.") end
        win:lines(list, function(w2)
            w2:askText("Entr\195\169e du journal :", "", function(text)
                w2.md.lsJournal = w2.md.lsJournal or {}
                table.insert(w2.md.lsJournal, { t = stamp(), text = text })
                w2:save()
            end)
        end, body)
    end })

-- =====================================================================
-- Graveur : copier les notes et le journal entre le PC et le téléphone
-- =====================================================================
local function burn(win, label, fn)
    win:toast("Gravure en cours...")
    LastSignal.doAction(win.player, 200, "Craft", function(p)
        local n = fn(p)
        LastSignal.notify(p, label .. " : " .. n .. " copi\195\169(s)")
    end)
end

PC.register({ id = "burner", label = "Graveur", icon = "disc", color = c(0.4, 0.4, 0.45), order = 46,
    draw = function(win, r)
        local SMS = LastSignal.SMS
        local phone = SMS and SMS.activePhone(win.player)
        local list = { "Le graveur copie tes textes entre cet ordinateur et ton t\195\169l\195\169phone (app Notes).", "" }
        if not phone then
            table.insert(list, "Aucun t\195\169l\195\169phone sur toi.")
            win:lines(list, nil, r)
            return
        end
        table.insert(list, "T\195\169l\195\169phone : " .. phone:getDisplayName())
        win:lines(list, nil, r)
        local y = r.y + 90
        win:button(r.x + 8, y, 340, 28, "Notes du PC vers le t\195\169l\195\169phone", function(w2)
            burn(w2, "Notes", function()
                local d = phone:getModData()
                d.notes = d.notes or {}
                local n = 0
                for _, t in ipairs(w2.md.LastSignalNotes or {}) do
                    table.insert(d.notes, { text = t, day = LastSignal.survivalDays() })
                    n = n + 1
                end
                return n
            end)
        end, nil, true)
        y = y + 38
        win:button(r.x + 8, y, 340, 28, "Journal du PC vers le t\195\169l\195\169phone", function(w2)
            burn(w2, "Journal", function()
                local d = phone:getModData()
                d.notes = d.notes or {}
                local n = 0
                for _, e in ipairs(w2.md.lsJournal or {}) do
                    table.insert(d.notes, { text = e.t .. " : " .. e.text, day = LastSignal.survivalDays() })
                    n = n + 1
                end
                return n
            end)
        end)
        y = y + 38
        win:button(r.x + 8, y, 340, 28, "Notes du t\195\169l\195\169phone vers le PC", function(w2)
            burn(w2, "Notes", function()
                w2.md.LastSignalNotes = w2.md.LastSignalNotes or {}
                local n = 0
                for _, note in ipairs(phone:getModData().notes or {}) do
                    table.insert(w2.md.LastSignalNotes, note.text)
                    n = n + 1
                end
                w2:save()
                return n
            end)
        end)
    end })

-- =====================================================================
-- Antivirus
-- =====================================================================
local VIRUS_NAMES = { popup = "Gagnant.exe (fen\195\170tres qui surgissent)", cascade = "Cascade (lettres qui tombent)" }

PC.register({ id = "antivirus", label = "Antivirus", icon = "shield", color = c(0.2, 0.65, 0.3), order = 48,
    draw = function(win, r)
        local v = win.md.lsVirus
        if not v then
            win:lines({ "Analyse termin\195\169e : aucune menace.", "", "Garde ce PC loin des pi\195\168ces jointes douteuses." }, nil, r)
            return
        end
        win:lines({ "Virus d\195\169tect\195\169 : " .. (VIRUS_NAMES[v] or v), "", "Le nettoyage prend du temps.",
            "Avec \195\137lectricit\195\169 2 ou plus, il r\195\169ussit toujours ; sinon, une fois sur deux." }, nil, r)
        win:button(r.x + 8, r.y + 130, 220, 28, "Nettoyer le disque", function(w2)
            w2:toast("Nettoyage en cours...")
            LastSignal.doAction(w2.player, 900, "Craft", function(p)
                if LastSignal.perkLevel(p, Perks.Electricity) >= 2 or ZombRand(100) < 50 then
                    w2.md.lsVirus = nil
                    w2.fall, w2.popup = nil, nil
                    LastSignal.addXP(p, Perks.Electricity, 5)
                    w2:save()
                    LastSignal.notify(p, "Virus supprim\195\169")
                else
                    LastSignal.notify(p, "Le virus r\195\169siste : r\195\169essaie")
                end
            end)
        end, nil, true)
    end })

-- =====================================================================
-- Thèmes et fonds d'écran
-- =====================================================================
PC.register({ id = "themes", label = "Th\195\168mes", title = "Th\195\168mes et fonds d'\195\169cran", icon = "palette", color = c(0.85, 0.45, 0.7), order = 84,
    draw = function(win, r)
        local th = win.th
        win:text("Syst\195\168me : " .. th.name .. (th.era == 2026 and " (2026)" or " (1993)"), r.x + 8, r.y + 6, th.fg, th.font)
        for i, wall in ipairs(th.walls) do
            local x, y = r.x + 8 + (i - 1) * 190, r.y + 40
            OS.gradient(win, x, y, 170, 110, wall.top, wall.bottom, 12)
            OS.box(win, x, y, 170, 110, (win.md.lsWall or 1) == i and th.accent or th.dim, (win.md.lsWall or 1) == i and 3 or 1)
            win:text(wall.label, x + 85, y + 118, th.fg, th.font, "center")
            win:zone(x, y, 170, 140, function(w2, idx) w2.md.lsWall = idx ; w2:save() end, i)
        end
    end })
