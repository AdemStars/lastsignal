-- Last Signal : les apps du réseau (lots 2 et 5).
--   Signal       : force du réseau, relais le plus proche, réseaux à portée, piratage (Flipper Zero).
--   Mes antennes : tous les relais connus, leur état, et les réseaux privés du joueur.
require "LastSignal_UI_Smartphone"
require "LastSignal_World"

local APPS = LastSignal.SmartApps
local U = LastSignal.SmartUI
local W = LastSignal.World

-- Relais triés du plus proche au plus lointain.
local function relaysByDistance(player)
    local list = {}
    for _, r in pairs(W.data().relays) do
        local d = LastSignal.distance(player:getX(), player:getY(), r.x, r.y)
        table.insert(list, { r = r, d = d })
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    return list
end
LastSignal.relaysByDistance = relaysByDistance

local function whereText(player, r, d)
    return LastSignal.distanceText(d) .. " " .. LastSignal.direction(player:getX(), player:getY(), r.x, r.y)
end

-- Écran "journal piraté" d'un réseau privé (niveau 3).
APPS.hacklog = { label = "Écoute", draw = function(win, st, pal)
    local r = W.data().relays[win.hackId or ""]
    local y = U.header(win, st, pal, "Écoute")
    if not r then return end
    y = U.note(win, st, pal, y, "Messages captés sur « " .. r.name .. " » :")
    local rows = {}
    for i = #(r.log or {}), 1, -1 do
        local m = r.log[i]
        table.insert(rows, { title = m.from .. " > " .. m.to, sub = m.text })
    end
    U.list(win, st, pal, y, rows, "Aucun message capté pour l'instant.")
end }

APPS.signal = { label = "Signal", draw = function(win, st, pal)
    local player = win.player
    local y = U.header(win, st, pal, "Signal")
    if win.scroll > 0 then y = y - win.scroll * 50 end
    -- Force du signal.
    local bars, net = W.playerCoverage(player)
    U.card(win, st, pal, y, 100)
    for i = 1, 4 do
        local h = 10 + i * 12
        win:rect(st.sx + 36 + (i - 1) * 20, y + 78 - h, 14, h, i <= bars and st.accent or pal.line)
    end
    local title = bars > 0 and net or (net == "Brouillé" and "Signal brouillé" or (net or "Aucun réseau"))
    win:text(title, st.sx + 136, y + 26, pal.text, UIFont.Medium)
    win:text(bars > 0 and (bars .. " barres sur 4") or "Pas de service", st.sx + 136, y + 52, pal.sub, UIFont.Small)
    y = y + 108

    -- Relais le plus proche (même en panne : c'est là qu'il faut aller).
    local list = relaysByDistance(player)
    if list[1] then
        y = U.section(win, st, pal, y, "Relais le plus proche")
        local n = list[1]
        y = U.row(win, st, pal, y, n.r.name, LastSignal.relayStatus(n.r), whereText(player, n.r, n.d))
    end

    -- Réseaux à portée (relais en marche dont on est dans le rayon).
    y = U.section(win, st, pal, y, "Réseaux à portée")
    local flipper = U.has(win, "LastSignal.FlipperZero")
    local level = LastSignal.perkLevel(player, Perks.Electricity)
    local name = LastSignal.playerName(player)
    local any = false
    for _, n in ipairs(list) do
        local r = n.r
        if W.relayActive(r) and n.d <= (r.radius or 400) and y < U.bottom(st) - 40 then
            any = true
            if r.kind == "private" then
                local member = W.canUse(r, name)
                y = U.row(win, st, pal, y, r.name .. " (privé)", member and "Connecté" or "Touche pour entrer le mot de passe",
                    LastSignal.distanceText(n.d), function(w2, relay)
                        if not W.canUse(relay, LastSignal.playerName(w2.player)) then
                            LastSignal.askText(w2.player, "Mot de passe de « " .. relay.name .. " » :", "", function(pw)
                                LastSignal.send(w2.player, "relayJoin", { id = relay.id, password = pw })
                            end)
                        end
                    end, r)
                -- Piratage avec le Flipper Zero.
                if flipper and r.owner ~= name and y < U.bottom(st) - 40 then
                    local half = (st.sw - 28) / 3 - 4
                    U.card(win, st, pal, y, 40)
                    local labels = { { "Écouter (3)", 3, "listen" }, { "Infiltrer (5)", 5, "join" }, { "Couper (7)", 7, "cut" } }
                    for i, l in ipairs(labels) do
                        local x = st.sx + 14 + (i - 1) * (half + 6)
                        local ok = level >= l[2] + (r.firewall or 0)
                        win:text(l[1], x + half / 2, y + 11, ok and U.RED or pal.sub, UIFont.Small, "center")
                        if ok then
                            win:zone(x, y, half, 40, function(w2, a)
                                if a == "listen" then
                                    LastSignal.send(w2.player, "relayHack", { id = r.id, action = "listen" })
                                    w2.hackId = r.id
                                    w2:open("hacklog")
                                else
                                    LastSignal.send(w2.player, "relayHack", { id = r.id, action = a })
                                end
                            end, l[3])
                        end
                    end
                    y = y + 46
                end
            else
                y = U.row(win, st, pal, y, r.name, "AmeriGlobe", LastSignal.distanceText(n.d))
            end
        end
    end
    if not any then
        if W.ameriGlobeUp() then
            y = U.note(win, st, pal, y, "Le réseau d'origine AmeriGlobe fonctionne encore partout.")
        else
            y = U.note(win, st, pal, y, "Aucun relais en marche autour de toi.")
        end
    end
    if flipper then
        U.note(win, st, pal, y, "Flipper Zero détecté. Électricité " .. level .. " : 3 = écouter, 5 = s'infiltrer, 7 = couper.")
    end
end }

APPS.antennas = { label = "Mes antennes", draw = function(win, st, pal)
    local player = win.player
    local name = LastSignal.playerName(player)
    local y = U.header(win, st, pal, "Mes antennes")
    local list = relaysByDistance(player)
    local working = 0
    for _, n in ipairs(list) do if W.relayActive(n.r) then working = working + 1 end end
    y = U.note(win, st, pal, y, working .. " relais en marche sur " .. #list .. " connus.")
    local rows = {}
    for _, n in ipairs(list) do
        local r = n.r
        local sub = LastSignal.relayStatus(r) .. " · " .. whereText(player, r, n.d)
        local fn, title = nil, r.name
        if r.kind == "private" and r.owner == name then
            title = r.name .. " (à toi)"
            fn = function(w2, relay)
                LastSignal.askText(w2.player, "Écris SUPPRIMER pour retirer « " .. relay.name .. " » :", "", function(t)
                    if t == "SUPPRIMER" then LastSignal.send(w2.player, "relayRemove", { id = relay.id }) end
                end)
            end
        end
        table.insert(rows, { title = title, sub = sub, fn = fn, arg = r })
    end
    y = U.list(win, st, pal, y, rows, "Aucun relais connu. Clic droit dans un local technique pour le repérer.")
end }
