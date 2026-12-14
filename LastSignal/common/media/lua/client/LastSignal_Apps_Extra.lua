-- Last Signal : apps du dossier "Outils" (lot 8).
--   Dictaphone  : laisser un message vocal à un endroit ; écouter ceux laissés autour.
--   Localiser   : Personnes (amis qui me partagent leur position, LastSignal_Apps_Pos.lua)
--                 et Appareils (dernière position connue de mes téléphones).
--   Groupe      : groupe de discussion (faction) + tableau du groupe (objectifs, gardes, stocks).
--   Caméras     : caméras de surveillance posées (zombies et joueurs vus).
--   Couverture  : petite carte des zones couvertes par les relais autour de moi.
require "LastSignal_UI_Smartphone"
require "LastSignal_World"

local APPS = LastSignal.SmartApps
local U = LastSignal.SmartUI
local W = LastSignal.World

local function ago(h)
    local d = LastSignal.hours() - (h or 0)
    if d < 1 then return "il y a " .. math.max(1, math.floor(d * 60)) .. " min" end
    return "il y a " .. math.floor(d) .. " h"
end

-- =====================================================================
-- Dictaphone
-- =====================================================================
APPS.voice = { label = "Dictaphone", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Dictaphone", "+", function(w2)
        w2:askText("Ton message vocal (laiss\195\169 ici) :", "", function(text)
            LastSignal.send(w2.player, "voiceAdd", { x = w2.player:getX(), y = w2.player:getY(), z = w2.player:getZ(), text = text })
        end)
    end)
    local rows = {}
    local px, py = p:getX(), p:getY()
    local list = W.data().voices
    for i = #list, 1, -1 do
        local v = list[i]
        local d = LastSignal.distance(px, py, v.x, v.y)
        if d <= 30 then
            table.insert(rows, { title = v.author .. " \194\183 " .. LastSignal.distanceText(d), sub = v.text,
                fn = function(w2, msg) w2.voiceMsg = msg ; w2:open("voiceplay") end, arg = v })
        end
    end
    y = U.list(win, st, pal, y, rows, "Aucun message vocal \195\160 moins de 30 m. Touche + pour en laisser un ici.")
end }

APPS.voiceplay = { label = "Message vocal", draw = function(win, st, pal)
    local v = win.voiceMsg
    local y = U.header(win, st, pal, "Message vocal")
    if not v then return end
    y = U.row(win, st, pal, y, v.author, ago(v.h))
    U.note(win, st, pal, y + 6, "\194\171 " .. v.text .. " \194\187")
end }

-- =====================================================================
-- Localiser mon téléphone
-- =====================================================================
-- Deux onglets en haut d'un écran (comme Groupe). Renvoie le y suivant.
local function tabs(win, st, pal, y, field, list)
    local n = #list
    local w = (st.sw - 28 - 6 * (n - 1)) / n
    U.card(win, st, pal, y, 40)
    local cur = win[field] or list[1][1]
    for i, t in ipairs(list) do
        local x = st.sx + 14 + (i - 1) * (w + 6)
        win:text((cur == t[1] and "> " or "") .. t[2], x + w / 2, y + 11, st.accent, UIFont.Small, "center")
        win:zone(x, y, w, 40, function(w2, id) w2[field] = id ; w2.scroll = 0 end, t[1])
    end
    return y + 46, cur
end

APPS.locate = { label = "Localiser", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Localiser")
    local PUI = LastSignal.PosUI
    if PUI then
        local tab
        y, tab = tabs(win, st, pal, y, "locateTab", { { "people", "Personnes" }, { "devices", "Appareils" } })
        if tab == "people" then
            PUI.peopleTab(win, st, pal, y)
            return
        end
    end
    if not U.needNetwork(win, st, pal, y) then return end
    local me = LastSignal.playerName(p)
    local rows = {}
    for id, ph in pairs(W.data().phones) do
        if ph.owner == me then
            local d = LastSignal.distance(p:getX(), p:getY(), ph.x, ph.y)
            local here = d < 2
            table.insert(rows, { title = ph.label or id,
                sub = here and "Sur toi" or (LastSignal.distanceText(d) .. " " .. LastSignal.direction(p:getX(), p:getY(), ph.x, ph.y) .. " \194\183 " .. ago(ph.h)),
                right = ph.x .. "," .. ph.y })
        end
    end
    y = U.list(win, st, pal, y, rows, "Aucun t\195\169l\195\169phone enregistr\195\169 pour l'instant.")
    U.note(win, st, pal, y + 6, "Chaque t\195\169l\195\169phone allum\195\169 envoie sa position toutes les 10 minutes. Un t\195\169l\195\169phone perdu garde sa derni\195\168re position.", true)
end }

-- Toutes les 10 minutes : la position de chaque téléphone porté (pour l'app Localiser).
local function sendPositions()
    local p = getPlayer()
    if not p then return end
    for _, phone in ipairs(LastSignal.findPhones(p)) do
        if LastSignal.getBattery(phone) > 0 and W.playerCoverage(p) > 0 then
            local data = phone:getModData()
            if not data.phoneId then data.phoneId = LastSignal.playerName(p) .. "-" .. ZombRand(1000000) end
            LastSignal.send(p, "phonePos", { id = data.phoneId, label = phone:getDisplayName(), x = p:getX(), y = p:getY() })
        end
    end
end
Events.EveryTenMinutes.Add(sendPositions)

-- =====================================================================
-- Groupe : discussion de faction et tableau partagé
-- =====================================================================
local function myGroup(player)
    local me = LastSignal.playerName(player)
    for name, g in pairs(W.data().groups) do
        if g.members[me] then return g end
    end
    return nil
end
LastSignal.myGroup = myGroup

APPS.group = { label = "Groupe", draw = function(win, st, pal)
    local p = win.player
    local g = myGroup(p)
    if not g then
        local y = U.header(win, st, pal, "Groupe")
        y = U.note(win, st, pal, y + 4, "Un groupe partage une discussion et un tableau : objectifs, tours de garde, stocks.")
        y = U.button(win, st, pal, y + 6, "Cr\195\169er un groupe", function(w2)
            w2:askText("Nom du groupe :", "", function(name)
                w2:askText("Code pour entrer (0 = aucun) :", "", function(code)
                    LastSignal.send(w2.player, "groupNew", { name = name, password = code ~= "0" and code or nil })
                end)
            end)
        end)
        U.button(win, st, pal, y, "Rejoindre un groupe", function(w2)
            w2:askText("Nom du groupe :", "", function(name)
                w2:askText("Code :", "", function(code)
                    LastSignal.send(w2.player, "groupJoin", { name = name, password = code })
                end)
            end)
        end)
        return
    end
    local y = U.header(win, st, pal, g.name, "+", function(w2)
        w2:askText("Message au groupe :", "", function(text)
            LastSignal.send(w2.player, "groupSend", { name = g.name, text = text })
        end)
    end)
    local n = 0
    for _ in pairs(g.members) do n = n + 1 end
    local P = LastSignal.Pos
    local half = (st.sw - 28) / 2 - 3
    U.card(win, st, pal, y, 40)
    win:text(win.groupTab == "board" and "Discussion" or "> Discussion", st.sx + 14 + half / 2, y + 11, st.accent, UIFont.Small, "center")
    win:text(win.groupTab == "board" and "> Tableau" or "Tableau", st.sx + 20 + half * 1.5, y + 11, st.accent, UIFont.Small, "center")
    win:zone(st.sx + 14, y, half, 40, function(w2) w2.groupTab = "chat" ; w2.scroll = 0 end)
    win:zone(st.sx + 20 + half, y, half, 40, function(w2) w2.groupTab = "board" ; w2.scroll = 0 end)
    y = y + 46
    local rows = {}
    if win.groupTab == "board" then
        y = U.button(win, st, pal, y, "Ajouter au tableau", function(w2)
            w2:askText("Objectif, garde ou stock :", "", function(text)
                LastSignal.send(w2.player, "boardAdd", { name = g.name, text = text })
            end)
        end)
        for i, b in ipairs(g.board or {}) do
            table.insert(rows, { title = b.text, sub = b.author .. " \194\183 " .. ago(b.h) .. " \194\183 toucher pour retirer",
                fn = function(w2, idx) LastSignal.send(w2.player, "boardRemove", { name = g.name, index = idx }) end, arg = i })
        end
        U.list(win, st, pal, y, rows, "Tableau vide.")
    else
        -- Partage de position avec tout le groupe (LastSignal_PosClient.lua).
        if P and P.shareWith and LastSignal.PosUI then
            local on = P.shareWith(p, "g:" .. g.name) ~= nil
            y = U.toggleRow(win, st, pal, y, "Partager ma position", on, function(w2)
                local ok, why = P.shareGroup(w2.player, g.name, not on)
                if not ok then w2:toast(why) end
            end)
            if on then
                y = LastSignal.PosUI.buttonRow(win, st, pal, y, {
                    { "Carte du groupe", function(w2) LastSignal.PosUI.showOnMap(w2, nil) end },
                    { "SOS", function(w2)
                        w2:askText("Balise SOS : le groupe re\195\167oit ta position. Message :", "Besoin d'aide", function(text)
                            local ok, why = P.sos(w2.player, text)
                            if not ok then w2:toast(why) end
                        end)
                    end, U.RED },
                })
            end
        end
        local chat = g.chat or {}
        for i = #chat, 1, -1 do
            table.insert(rows, { title = chat[i].from, sub = chat[i].text, right = ago(chat[i].h) })
        end
        y = U.list(win, st, pal, y, rows, n .. " membre(s). Touche + pour \195\169crire au groupe.")
    end
    -- Quitter le groupe, tout en bas.
    win:text("Quitter le groupe", st.sx + st.sw / 2, U.bottom(st) - 2, U.RED, UIFont.Small, "center")
    win:zone(st.sx + 60, U.bottom(st) - 6, st.sw - 120, 24, function(w2)
        LastSignal.send(w2.player, "groupLeave", { name = g.name })
    end)
end }

-- =====================================================================
-- Caméras de surveillance
-- =====================================================================
APPS.cameras = { label = "Cam\195\169ras", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Cam\195\169ras")
    if not U.needNetwork(win, st, pal, y) then return end
    local me = LastSignal.playerName(win.player)
    local rows = {}
    for id, cam in pairs(W.data().cameras) do
        if cam.owner == me then
            local seen = cam.seenH and ago(cam.seenH) or "jamais"
            local view = cam.powered == false and "Pas de courant" or
                ((cam.zombies or 0) .. " zombie(s), " .. (cam.players or 0) .. " joueur(s) \194\183 " .. seen)
            table.insert(rows, { title = cam.name or id, sub = view, right = "Retirer",
                fn = function(w2, cid) LastSignal.send(w2.player, "installRemove", { tbl = "cameras", id = cid }) end, arg = id })
        end
    end
    y = U.list(win, st, pal, y, rows, "Aucune cam\195\169ra. Pose une cam\195\169ra de surveillance (clic droit sur l'objet).")
    U.note(win, st, pal, y + 6, "Une cam\195\169ra envoie une alerte quand 5 zombies ou plus passent dans son champ.", true)
end }

-- =====================================================================
-- Couverture : carte des relais autour de moi (2 km)
-- =====================================================================
APPS.coverage = { label = "Couverture", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Couverture")
    local size = st.sw - 40
    local mx, my = st.sx + 20, y
    local range = 2000
    local scale = size / (range * 2)
    win:rect(mx, my, size, size, U.c(0.16, 0.2, 0.17))
    local px, py = p:getX(), p:getY()
    local name = LastSignal.playerName(p)
    local legend = 0
    for _, r in pairs(W.data().relays) do
        local active = W.relayActive(r) and W.canUse(r, name)
        local radius = math.min(W.relayRadius(r), range)
        local cx, cy = (r.x - px) * scale + size / 2, (r.y - py) * scale + size / 2
        if r.kind ~= "satellite" and cx > -radius * scale and cx < size + radius * scale and cy > -radius * scale and cy < size + radius * scale then
            -- Disque approché par des bandes horizontales.
            local col = active and U.c(0.3, 0.75, 0.4) or U.c(0.55, 0.3, 0.3)
            local rr = radius * scale
            local steps = 16
            for i = -steps, steps - 1 do
                local yy = cy + rr * i / steps
                local t = (i + 0.5) / steps
                local half = rr * math.sqrt(math.max(0, 1 - t * t))
                local x0, x1 = math.max(0, cx - half), math.min(size, cx + half)
                local y0, y1 = math.max(0, yy), math.min(size, yy + rr / steps + 1)
                if x1 > x0 and y1 > y0 then win:rect(mx + x0, my + y0, x1 - x0, y1 - y0, col, 0.25) end
            end
            if cx >= 0 and cx <= size and cy >= 0 and cy <= size then
                win:rect(mx + cx - 3, my + cy - 3, 6, 6, col)
            end
        end
    end
    -- Moi, au centre.
    win:rect(mx + size / 2 - 3, my + size / 2 - 3, 6, 6, U.c(1, 1, 1))
    win:text("N", mx + size / 2, my + 2, U.c(1, 1, 1), UIFont.Small, "center")
    y = my + size + 8
    y = U.note(win, st, pal, y, "Carr\195\169 de 4 km autour de toi. Vert : relais en marche. Rouge : en panne ou ferm\195\169. Point blanc : toi.")
    local bars, net = W.playerCoverage(p)
    U.row(win, st, pal, y, "Ici : " .. (net or "aucun r\195\169seau"), nil, bars .. " barre(s)")
end }
