-- Last Signal : les écrans du partage de position (iPhone et Pixel).
--   Position (depuis une conversation) : envoyer ma position, un de mes points, un endroit de la
--     carte ; partager en direct (1 heure, jusqu'au matin, toujours).
--   Localiser > Personnes : mes amis (distance, direction, vu il y a...), une fiche par ami.
--   Mes partages : qui me voit, mode fantôme ; Zones d'alerte.
--   Flipper Zero : écouter les positions (Électricité 3), fausse position (Électricité 5).
require "LastSignal_UI_Smartphone"
require "LastSignal_PosClient"
require "LastSignal_Gadgets"

local APPS = LastSignal.SmartApps
local U = LastSignal.SmartUI
local P = LastSignal.Pos
local SMS = LastSignal.SMS
local c = U.c

local UI = {}
LastSignal.PosUI = UI

local GREY = c(0.55, 0.56, 0.58)

-- Les directions en mots, pour la fiche d'un ami.
local WORDS = { N = "au nord", NE = "au nord-est", E = "\195\160 l'est", SE = "au sud-est", S = "au sud",
                SO = "au sud-ouest", O = "\195\160 l'ouest", NO = "au nord-ouest" }

-- Plusieurs boutons côte à côte (une seule rangée). items = { {label, fn, color}, ... }
local function buttonRow(win, st, pal, y, items)
    local n = #items
    local gap = 6
    local w = (st.sw - 28 - gap * (n - 1)) / n
    for i, it in ipairs(items) do
        local x = st.sx + 14 + (i - 1) * (w + gap)
        win:img(pal.card, x, y, w, 40)
        win:text(win:ellipsis(it[1], UIFont.Small, w - 8), x + w / 2, y + 11, it[3] or st.accent, UIFont.Small, "center")
        win:zone(x, y, w, 40, it[2])
    end
    return y + 46
end
UI.buttonRow = buttonRow

-- Ouvre la carte (app Route) sur un ami, une épingle ou un endroit.
function UI.showOnMap(win, item)
    local R = LastSignal.Route
    if not R then return end
    local rt = R.state(win)
    rt.view = "map"
    rt.follow = item == nil
    if item then
        rt.sel = item
        rt.centerTo = { x = item.x, y = item.y }
    end
    win:open("route")
end

-- L'élément "ami" tel que la carte de Route le comprend.
function UI.friendItem(player, pr)
    return { type = "friend", name = P.label(player, pr), who = pr.name, x = pr.x, y = pr.y, h = pr.h,
             approx = pr.approx, stale = P.isStale(pr), off = pr.off, sos = pr.sos, via = pr.via, number = pr.number }
end

-- La petite carte d'une position dans une bulle de conversation (LastSignal_UI_Smartphone.lua).
-- m = le message (m.p = la position), contact = l'autre personne de la conversation.
function UI.bubbleCard(win, st, m, contact, x, y, w, h, dark)
    local pos = m.p
    if type(pos) ~= "table" or not pos.x or not pos.y then return end
    local player = win.player
    -- Partage en direct reçu : on montre la position la plus récente de l'ami, si on la connaît.
    local friend = pos.live and not m.me and P.personByNumber(player, contact) or nil
    local px, py = pos.x, pos.y
    local approx = pos.approx
    if friend then px, py, approx = friend.x, friend.y, friend.approx end
    win:rect(x, y, w, h, dark and c(0.20, 0.22, 0.24) or c(0.88, 0.86, 0.78))
    win:rect(x, y + h / 2, w, 1, dark and c(0.28, 0.30, 0.33) or c(0.80, 0.78, 0.68))
    win:rect(x + w * 0.62, y, 1, h, dark and c(0.28, 0.30, 0.33) or c(0.80, 0.78, 0.68))
    local col = pos.sos and c(0.90, 0.22, 0.20) or (pos.live and c(0.20, 0.68, 0.32) or st.accent)
    if friend and P.isStale(friend) then col = GREY end
    win:imgTint("map_pin", x + 8, y + 6, 22, 26, col)
    win:imgTint("map_dot", x + 15, y + 12, 8, 8, U.WHITE)
    local title = pos.sos and "SOS" or (pos.live and "Position en direct" or tostring(pos.name or "Position"))
    local tcol = dark and c(0.95, 0.95, 0.95) or c(0.07, 0.07, 0.07)
    win:text(win:ellipsis(title, UIFont.Small, w - 44), x + 36, y + 3, tcol, UIFont.Small)
    local sub = P.whereText(player, px, py, approx)
    if friend then sub = sub .. " - " .. P.ago(friend.h) end
    win:text(win:ellipsis(sub, UIFont.Small, w - 44), x + 36, y + h - 3 - win:fontHeight(UIFont.Small), GREY, UIFont.Small)
    local item
    if friend then
        item = UI.friendItem(player, friend)
    else
        item = { type = "drop", name = title, x = px, y = py, approx = approx }
    end
    win:zone(x, y, w, h, function(w2, it) UI.showOnMap(w2, it) end, item)
end

-- =====================================================================
-- Position (ouvert depuis une conversation, touche "+")
-- =====================================================================
local function backToThread(w2)
    w2:back()
    if w2.app == "sharepos" or w2.app == "sharepoint" then w2:back() end
end

APPS.sharepos = { label = "Position", draw = function(win, st, pal)
    local p = win.player
    local to = win.contact
    local who = SMS.displayName(p, to)
    local y = U.header(win, st, pal, "Position")
    if not LastSignal.isNumber(to) then
        U.note(win, st, pal, y + 10, "On ne peut envoyer une position qu'\195\160 un num\195\169ro de t\195\169l\195\169phone.", true)
        return
    end
    y = U.note(win, st, pal, y, "Avec " .. who)
    y = U.button(win, st, pal, y, "Envoyer ma position", function(w2)
        local ok, why = P.sendMyPos(w2.player, w2.contact)
        w2:toast(ok and "Position envoy\195\169e" or why)
        if ok then backToThread(w2) end
    end)
    y = U.button(win, st, pal, y, "Envoyer un de mes points", function(w2) w2:open("sharepoint") end)
    y = U.button(win, st, pal, y, "Choisir sur la carte", function(w2)
        local R = LastSignal.Route
        if not R then return end
        local rt = R.state(w2)
        rt.pick = { to = w2.contact, label = SMS.displayName(w2.player, w2.contact) }
        rt.sel, rt.view, rt.follow = nil, "map", true
        w2:open("route")
    end)
    y = U.section(win, st, pal, y + 6, "En direct")
    local cur = P.shareWith(p, "n:" .. to)
    if cur then
        y = U.row(win, st, pal, y, "Partage en cours", P.untilText(cur.untilH))
        y = U.button(win, st, pal, y, "Arr\195\170ter le partage", function(w2)
            P.share(w2.player, w2.contact, "stop")
            w2:toast("Partage arr\195\170t\195\169")
        end, nil, U.RED)
    end
    local function live(mode, label)
        return { label, function(w2)
            local ok, why = P.share(w2.player, w2.contact, mode)
            w2:toast(ok and "Position partag\195\169e" or why)
        end }
    end
    y = buttonRow(win, st, pal, y, { live("hour", "1 heure"), live("morning", "Jusqu'\195\160 8 h"), live("always", "Toujours") })
    U.note(win, st, pal, y + 2, "Le partage en direct vide la batterie plus vite. Il faut du r\195\169seau pour que ta position arrive.")
end }

-- Choisir un de mes points enregistrés (app Route).
APPS.sharepoint = { label = "Mes points", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Mes points")
    if not LastSignal.isNumber(win.contact) then
        U.note(win, st, pal, y + 10, "Ouvre d'abord une conversation avec un num\195\169ro.", true)
        return
    end
    local R = LastSignal.Route
    local rows = {}
    for _, pt in ipairs(R and R.points(win.player) or {}) do
        table.insert(rows, { title = pt.name, sub = P.whereText(win.player, pt.x, pt.y), fn = function(w2, point)
            local ok, why = P.sendPos(w2.player, w2.contact, point, "Rendez-vous : " .. tostring(point.name))
            w2:toast(ok and "Point envoy\195\169" or why)
            if ok then backToThread(w2) end
        end, arg = pt })
    end
    U.list(win, st, pal, y, rows, "Aucun point enregistr\195\169. Enregistre des lieux dans l'app Route.")
end }

-- =====================================================================
-- Localiser > Personnes
-- =====================================================================
local function initial(s)
    return string.upper(string.sub(tostring(s), 1, 1))
end

local function personRow(win, st, pal, y, pr)
    local p = win.player
    local h = 58
    U.card(win, st, pal, y, h)
    local stale = P.isStale(pr)
    local col = pr.sos and U.RED or (stale and GREY or st.accent)
    win:imgTint("map_dot", st.sx + 26, y + 12, 34, 34, col)
    win:text(initial(P.label(p, pr)), st.sx + 43, y + 29 - win:fontHeight(UIFont.Medium) / 2, U.WHITE, UIFont.Medium, "center")
    local right = pr.sos and "SOS" or (pr.via == "spy" and "capt\195\169" or nil)
    local maxW = st.sw - 110 - (right and win:textWidth(right) + 8 or 0)
    win:text(win:ellipsis(P.label(p, pr), UIFont.Small, maxW), st.sx + 72, y + 10, stale and pal.sub or pal.text, UIFont.Small)
    local sub = pr.off and ("T\195\169l\195\169phone \195\169teint \194\183 " .. P.ago(pr.h)) or (P.whereText(p, pr.x, pr.y, pr.approx) .. " \194\183 " .. P.ago(pr.h))
    win:text(win:ellipsis(sub, UIFont.Small, st.sw - 110), st.sx + 72, y + 31, pal.sub, UIFont.Small)
    if right then win:text(right, st.sx + st.sw - 28, y + 10, pr.sos and U.RED or pal.sub, UIFont.Small, "right") end
    win:zone(st.sx + 14, y, st.sw - 28, h, function(w2, name)
        w2.personName = name
        w2:open("person")
    end, pr.name)
    return y + h + 6
end

-- Dessine l'onglet Personnes de Localiser à partir de la hauteur y.
function UI.peopleTab(win, st, pal, y)
    local p = win.player
    P.refresh(p)
    local v = P.view(p)
    local m = v.mine
    -- Ma position : partagée ou non (toucher = gérer).
    local shares = P.myShares(p)
    local status
    if m.ghostAll then status = "Mode fant\195\180me : personne ne te voit"
    elseif #shares > 0 then status = "Partag\195\169e avec " .. #shares .. " (toucher pour g\195\169rer)"
    else status = "Pas partag\195\169e (toucher pour g\195\169rer)" end
    y = U.row(win, st, pal, y, "Ma position", status, nil, function(w2) w2:open("myshares") end)
    if m.sosUntil and P.active(m.sosUntil) then
        y = U.button(win, st, pal, y, "Balise SOS active : arr\195\170ter", function(w2)
            LastSignal.send(w2.player, "posSos", { stop = true })
        end, nil, U.RED)
    end
    -- Les amis, du plus proche au plus loin (les SOS en premier).
    local list = {}
    for _, pr in ipairs(v.people) do table.insert(list, pr) end
    local px, py = p:getX(), p:getY()
    table.sort(list, function(a, b)
        if (a.sos ~= nil) ~= (b.sos ~= nil) then return a.sos ~= nil end
        return LastSignal.distance(px, py, a.x, a.y) < LastSignal.distance(px, py, b.x, b.y)
    end)
    local bottom = U.bottom(st) - 52
    if #list == 0 then
        y = U.note(win, st, pal, y + 8, "Personne ne partage sa position avec toi. Demande \195\160 un ami de partager la sienne (dans une conversation, touche +), ou partagez-la dans un groupe.", true)
    else
        if win.scroll > #list - 1 then win.scroll = math.max(0, #list - 1) end
        for i = win.scroll + 1, #list do
            if y + 58 > bottom then
                win:text("molette : voir la suite", st.sx + st.sw / 2, bottom - 2, pal.sub, UIFont.Small, "center")
                break
            end
            y = personRow(win, st, pal, y, list[i])
        end
    end
    if not LastSignal.isNetworkUp(p) then
        win:text("Pas de r\195\169seau : derni\195\168res positions connues", st.sx + st.sw / 2, bottom + 2 - 20, pal.sub, UIFont.Small, "center")
    end
    buttonRow(win, st, pal, bottom + 6, {
        { "Carte", function(w2) UI.showOnMap(w2, nil) end },
        { "Zones", function(w2) w2:open("zones") end },
        { "SOS", function(w2)
            w2:askText("Balise SOS : ton groupe et ceux qui te suivent re\195\167oivent ta position. Message :", "Besoin d'aide", function(text)
                local ok, why = P.sos(w2.player, text)
                if not ok then w2:toast(why) end
            end)
        end, U.RED },
    })
end

-- Fiche d'un ami.
APPS.person = { label = "Ami", draw = function(win, st, pal)
    local p = win.player
    local pr = P.person(p, win.personName or "")
    local y = U.header(win, st, pal, pr and P.label(p, pr) or tostring(win.personName))
    if not pr then
        U.note(win, st, pal, y + 10, "Cette personne ne partage plus sa position avec toi.", true)
        return
    end
    local stale = P.isStale(pr)
    -- Grande carte : flèche, distance, direction.
    U.card(win, st, pal, y, 104)
    local d = LastSignal.distance(p:getX(), p:getY(), pr.x, pr.y)
    local dir = LastSignal.direction(p:getX(), p:getY(), pr.x, pr.y)
    local col = pr.sos and U.RED or (stale and GREY or st.accent)
    if d >= 3 then
        win:imgTint("nav_" .. dir, st.sx + 30, y + 22, 60, 60, col)
    else
        win:text("Ici", st.sx + 60, y + 40, col, UIFont.Large, "center")
    end
    win:text((pr.approx and "env. " or "") .. LastSignal.distanceText(d), st.sx + 108, y + 18, pal.text, UIFont.Large)
    win:text(d >= 3 and (WORDS[dir] or dir) or "tout pr\195\168s", st.sx + 108, y + 18 + win:fontHeight(UIFont.Large) + 2, pal.sub, UIFont.Small)
    win:text(pr.off and ("\195\169teint \194\183 " .. P.ago(pr.h)) or ("vu " .. P.ago(pr.h)), st.sx + 108, y + 18 + win:fontHeight(UIFont.Large) + 20, stale and U.RED or pal.sub, UIFont.Small)
    y = y + 112
    local notes = {}
    if pr.sos then table.insert(notes, "SOS ! " .. (pr.sos ~= "" and pr.sos or "Besoin d'aide")) end
    if pr.approx then table.insert(notes, "Position \195\160 " .. pr.approx .. " m pr\195\168s (t\195\169l\195\169phone sans GPS).") end
    if pr.via == "spy" then table.insert(notes, "Position capt\195\169e au Flipper Zero : il ne le sait pas.") end
    if pr.via == "group" then table.insert(notes, "Partag\195\169e avec ton groupe.") end
    for _, n in ipairs(notes) do y = U.note(win, st, pal, y, n) end
    y = buttonRow(win, st, pal, y + 2, {
        { "Voir sur la carte", function(w2)
            local q = P.person(w2.player, w2.personName or "")
            if q then UI.showOnMap(w2, UI.friendItem(w2.player, q)) end
        end },
        { "Itin\195\169raire", function(w2)
            local q = P.person(w2.player, w2.personName or "")
            if q and LastSignal.Route then
                LastSignal.Route.setNav(w2.player, UI.friendItem(w2.player, q))
                UI.showOnMap(w2, nil)
            end
        end },
    })
    local following = P.followed(p) == pr.name
    y = U.toggleRow(win, st, pal, y, "Suivre sur la montre", following, function(w2)
        P.setFollow(w2.player, P.followed(w2.player) ~= w2.personName and w2.personName or nil)
    end)
    if following and not (LastSignal.wearsSmartWatch and LastSignal.wearsSmartWatch(p)) then
        y = U.note(win, st, pal, y, "Mets ta montre connect\195\169e au poignet pour voir la fl\195\168che.")
    end
    local hidden = false
    for _, n in ipairs(P.view(p).mine.hidden or {}) do if n == pr.name then hidden = true end end
    y = U.toggleRow(win, st, pal, y, "Me cacher de lui (fant\195\180me)", hidden, function(w2)
        LastSignal.send(w2.player, "posGhost", { name = w2.personName, hide = not hidden })
    end)
    if pr.number then
        U.button(win, st, pal, y, "Envoyer un message", function(w2)
            local q = P.person(w2.player, w2.personName or "")
            if q and q.number then
                w2.contact = q.number
                w2:open("thread")
            end
        end)
    end
end }

-- =====================================================================
-- Mes partages : qui me voit, mode fantôme
-- =====================================================================
APPS.myshares = { label = "Ma position", draw = function(win, st, pal)
    local p = win.player
    P.refresh(p)
    local m = P.view(p).mine
    local y = U.header(win, st, pal, "Ma position")
    local rows = {}
    y = U.toggleRow(win, st, pal, y, "Mode fant\195\180me (tout cacher)", m.ghostAll == true, function(w2)
        LastSignal.send(w2.player, "posGhost", { all = not (P.view(w2.player).mine.ghostAll == true) })
    end)
    local group = LastSignal.myGroup and LastSignal.myGroup(p)
    if group then
        local on = P.shareWith(p, "g:" .. group.name) ~= nil
        y = U.toggleRow(win, st, pal, y, "Partager avec \194\171 " .. group.name .. " \194\187", on, function(w2)
            local ok, why = P.shareGroup(w2.player, group.name, not on)
            if not ok then w2:toast(why) end
        end)
    end
    for _, s in ipairs(P.myShares(p)) do
        local kind, target = string.sub(s.key, 1, 1), string.sub(s.key, 3)
        local title = kind == "g" and ("Groupe " .. target) or SMS.displayName(p, target)
        table.insert(rows, { title = title, sub = P.untilText(s.untilH), right = "Arr\195\170ter", fn = function(w2, key)
            local k, t = string.sub(key, 1, 1), string.sub(key, 3)
            if k == "g" then P.shareGroup(w2.player, t, false) else P.share(w2.player, t, "stop") end
        end, arg = s.key })
    end
    for _, n in ipairs(m.hidden or {}) do
        table.insert(rows, { title = "Cach\195\169e \195\160 " .. n, right = "Montrer", fn = function(w2, name)
            LastSignal.send(w2.player, "posGhost", { name = name, hide = false })
        end, arg = n })
    end
    if m.fakeUntil and P.active(m.fakeUntil) then
        table.insert(rows, { title = "Fausse position (Flipper Zero)", sub = P.untilText(m.fakeUntil), right = "Arr\195\170ter",
            fn = function(w2) LastSignal.send(w2.player, "posFake", { stop = true }) end })
    end
    y = U.section(win, st, pal, y + 4, "Qui me voit")
    y = U.list(win, st, pal, y, rows, "Personne. Pour partager avec un contact : ouvre sa conversation dans Messages et touche +.")
end }

-- =====================================================================
-- Zones d'alerte
-- =====================================================================
APPS.zones = { label = "Zones", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Zones d'alerte", "+", function(w2)
        w2:askText("Nom de la zone (ici, " .. P.ZONE_RADIUS .. " m autour de toi) :", "Base", function(name)
            if not name or name == "" then return end
            local ok, why = P.addZone(w2.player, name, w2.player:getX(), w2.player:getY())
            w2:toast(ok and "Zone ajout\195\169e" or why)
        end)
    end)
    y = U.note(win, st, pal, y, "Tu re\195\167ois un message quand un ami qui partage sa position entre dans une zone ou en sort.")
    local rows = {}
    local zoneAt = {}
    for _, z in ipairs(P.zones(p)) do
        zoneAt[z.x .. "," .. z.y] = true
        table.insert(rows, { title = z.name, sub = P.whereText(p, z.x, z.y) .. " \194\183 rayon " .. z.r .. " m", right = "Retirer",
            fn = function(w2, id) P.removeZone(w2.player, id) end, arg = z.id })
    end
    local R = LastSignal.Route
    for _, pt in ipairs(R and R.points(p) or {}) do
        if not zoneAt[math.floor(pt.x) .. "," .. math.floor(pt.y)] then
            table.insert(rows, { title = "+ " .. pt.name, sub = "Point de l'app Route : toucher pour surveiller", fn = function(w2, point)
                local ok, why = P.addZone(w2.player, point.name, point.x, point.y)
                w2:toast(ok and "Zone ajout\195\169e" or why)
            end, arg = pt })
        end
    end
    U.list(win, st, pal, y, rows, "Aucune zone. Touche + pour surveiller l'endroit o\195\185 tu es.")
end }

-- =====================================================================
-- Flipper Zero : écouter les positions, fausse position
-- =====================================================================
local F = LastSignal.Gadgets and LastSignal.Gadgets.flipper
if F then
    local function level(g) return LastSignal.perkLevel(g.player, Perks.Electricity) end

    function F.pos(g)
        local m = P.view(g.player).mine
        local items = {}
        if m.spyUntil and P.active(m.spyUntil) then
            for _, pr in ipairs(P.view(g.player).people) do
                if pr.via == "spy" then
                    table.insert(items, { label = pr.name .. " " .. P.whereText(g.player, pr.x, pr.y, pr.approx) })
                end
            end
            if #items == 0 then table.insert(items, { label = "(rien pour l'instant)" }) end
            table.insert(items, { label = "> Arr\195\170ter l'\195\169coute", fn = function(x) LastSignal.send(x.player, "posSpy", { stop = true }) end })
        else
            table.insert(items, { label = "> \195\137couter le relais", fn = function(x)
                if level(x) < P.SPY_LEVEL then x:toast("\195\137lectricit\195\169 " .. P.SPY_LEVEL .. " requise") return end
                LastSignal.send(x.player, "posSpy", {})
            end })
            table.insert(items, { label = "(capte les positions partag\195\169es)" })
        end
        g:menuList("Positions (\195\137lec. " .. P.SPY_LEVEL .. ")", items)
    end

    function F.fakepos(g)
        local items = {}
        local function fake(x, y)
            return function(gg)
                if level(gg) < P.FAKE_LEVEL then gg:toast("\195\137lectricit\195\169 " .. P.FAKE_LEVEL .. " requise") return end
                LastSignal.send(gg.player, "posFake", { x = x, y = y })
            end
        end
        local px, py = g.player:getX(), g.player:getY()
        table.insert(items, { label = "> D\195\169caler de 500 m", fn = function(gg)
            local a = ZombRand(8) * math.pi / 4
            fake(math.floor(px + math.cos(a) * 500), math.floor(py + math.sin(a) * 500))(gg)
        end })
        local R = LastSignal.Route
        for _, pt in ipairs(R and R.points(g.player) or {}) do
            table.insert(items, { label = "> " .. pt.name, fn = fake(pt.x, pt.y) })
        end
        local m = P.view(g.player).mine
        if m.fakeUntil and P.active(m.fakeUntil) then
            table.insert(items, { label = "> Arr\195\170ter", fn = function(gg) LastSignal.send(gg.player, "posFake", { stop = true }) end })
        end
        g:menuList("Fausse pos. (\195\137lec. " .. P.FAKE_LEVEL .. ")", items)
    end
end
