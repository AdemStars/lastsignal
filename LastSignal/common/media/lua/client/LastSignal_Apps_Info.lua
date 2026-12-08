-- Last Signal : Météo, Route (GPS) et Instants (photos partagées) — lot 4.
require "LastSignal_UI_Smartphone"
require "LastSignal_World"

local APPS = LastSignal.SmartApps
local U = LastSignal.SmartUI
local W = LastSignal.World

-- =====================================================================
-- Météo : temps actuel et prévisions (données envoyées par le réseau).
-- =====================================================================
local function climate()
    return getClimateManager and getClimateManager()
end

local function weatherWord(rain, fog, clouds)
    if rain > 0.5 then return "Forte pluie" end
    if rain > 0.05 then return "Pluie" end
    if fog > 0.4 then return "Brouillard" end
    if clouds > 0.6 then return "Nuageux" end
    if clouds > 0.25 then return "Éclaircies" end
    return "Ensoleillé"
end

APPS.weather = { label = "Météo", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Météo")
    if not U.needNetwork(win, st, pal, y) then return end
    local cm = climate()
    if not cm then return end
    local temp = LastSignal.try(function() return cm:getTemperature() end) or 0
    local rain = LastSignal.try(function() return cm:getPrecipitationIntensity() end) or 0
    local wind = LastSignal.try(function() return cm:getWindspeedKph() end) or 0
    local fog = LastSignal.try(function() return cm:getFogIntensity() end) or 0
    local clouds = LastSignal.try(function() return cm:getCloudIntensity() end) or 0
    local snow = LastSignal.try(function() return cm:isSnowing() end)

    U.card(win, st, pal, y, 130)
    win:text(math.floor(temp + 0.5) .. "°", st.sx + 30, y + 12, pal.text, UIFont.Massive)
    win:text(snow and "Neige" or weatherWord(rain, fog, clouds), st.sx + 150, y + 22, pal.text, UIFont.Medium)
    win:text("Vent " .. math.floor(wind) .. " km/h", st.sx + 150, y + 48, pal.sub, UIFont.Small)
    win:text("Comté de Knox", st.sx + 150, y + 68, pal.sub, UIFont.Small)
    win:text("Pluie " .. math.floor(rain * 100) .. " % · Brouillard " .. math.floor(fog * 100) .. " %", st.sx + 30, y + 100, pal.sub, UIFont.Small)
    y = y + 138

    -- Prévisions des jours suivants (si le jeu les fournit).
    y = U.section(win, st, pal, y, "Prévisions")
    local forecaster = LastSignal.World.forecastUp() and LastSignal.try(function() return cm:getClimateForecaster() end)
    local shown = 0
    if forecaster then
        for day = 1, 3 do
            local f = LastSignal.try(function() return forecaster:getForecast(day) end)
            if f then
                local mean = LastSignal.try(function() return f:getTemperature():getTotalMean() end)
                local rainy = LastSignal.try(function() return f:isHasHeavyRain() end) or LastSignal.try(function() return f:isChanceOnRain() end)
                local fogDay = LastSignal.try(function() return f:isHasFog() end)
                local label = day == 1 and "Demain" or ("Dans " .. day .. " jours")
                local txt = rainy and "Pluie probable" or (fogDay and "Brouillard" or "Sec")
                y = U.row(win, st, pal, y, label, nil, (mean and (math.floor(mean + 0.5) .. "° · ") or "") .. txt)
                shown = shown + 1
            end
        end
    end
    if shown == 0 then U.note(win, st, pal, y, "Prévisions indisponibles : il faut une parabole satellite ou une station de radio remise en marche.") end
end }

-- =====================================================================
-- Route : position GPS, points enregistrés, signalements partagés, traceurs.
-- =====================================================================
local REPORTS = { "Horde", "Danger", "Ravitaillement", "Refuge" }

local function points(player)
    local md = player:getModData()
    md.LastSignalPoints = md.LastSignalPoints or {}
    return md.LastSignalPoints
end

APPS.route = { label = "Route", draw = function(win, st, pal)
    local p = win.player
    local px, py = p:getX(), p:getY()
    local y = U.header(win, st, pal, "Route", "+", function(w2)
        LastSignal.askText(w2.player, "Nom de ce point :", "Base", function(name)
            table.insert(points(w2.player), { name = name, x = math.floor(w2.player:getX()), y = math.floor(w2.player:getY()) })
        end)
    end)
    -- Position actuelle (le GPS marche sans réseau : il utilise les satellites).
    U.card(win, st, pal, y, 44)
    win:text("Ma position : " .. math.floor(px) .. ", " .. math.floor(py), st.sx + 28, y + 13, pal.text, UIFont.Small)
    y = y + 50

    local rows = {}
    -- Points enregistrés (bouton +).
    for i, pt in ipairs(points(p)) do
        table.insert(rows, { title = "Point : " .. pt.name,
            sub = LastSignal.distanceText(LastSignal.distance(px, py, pt.x, pt.y)) .. " " .. LastSignal.direction(px, py, pt.x, pt.y),
            right = "Effacer", fn = function(w2, index) table.remove(points(w2.player), index) end, arg = i })
    end
    -- Traceurs GPS.
    for _, t in pairs(W.data().trackers) do
        if t.x then
            local ago = math.floor(LastSignal.hours() - (t.seenH or 0))
            table.insert(rows, { title = "Traceur : " .. t.name,
                sub = LastSignal.distanceText(LastSignal.distance(px, py, t.x, t.y)) .. " " .. LastSignal.direction(px, py, t.x, t.y)
                    .. " · vu il y a " .. ago .. " h" })
        end
    end
    -- Signalements des autres survivants (il faut du réseau pour les recevoir).
    if LastSignal.isNetworkUp(p) then
        for _, r in ipairs(W.data().reports) do
            table.insert(rows, { title = r.kind .. " (" .. r.author .. ")",
                sub = LastSignal.distanceText(LastSignal.distance(px, py, r.x, r.y)) .. " " .. LastSignal.direction(px, py, r.x, r.y)
                    .. (r.note and (" · " .. r.note) or "") })
        end
    end
    y = U.list(win, st, pal, y, rows, "Aucun point. Touche + pour enregistrer ta position.")

    -- Signaler quelque chose ici (partagé avec tout le monde).
    local by = U.bottom(st) - 44
    local w = (st.sw - 28) / 4 - 4
    for i, kind in ipairs(REPORTS) do
        local x = st.sx + 14 + (i - 1) * (w + 5)
        win:img(pal.card, x, by, w, 36)
        win:text(kind == "Ravitaillement" and "Ravito" or kind, x + w / 2, by + 9, st.accent, UIFont.Small, "center")
        win:zone(x, by, w, 36, function(w2, k)
            if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de réseau") return end
            LastSignal.askText(w2.player, "Signaler : " .. k .. " (note facultative) :", k, function(note)
                LastSignal.send(w2.player, "reportAdd", { kind = k, note = note, x = math.floor(w2.player:getX()), y = math.floor(w2.player:getY()) })
                w2:toast("Signalement envoyé")
            end)
        end, kind)
    end
end }

-- =====================================================================
-- Instants : des "photos" partagées entre survivants (repérage).
-- Une photo indique le lieu, l'heure, la météo et les zombies visibles autour.
-- =====================================================================
local STORY_POSTS = {
    { author = "lena_k", caption = "Le lac de Muldraugh ce matin. Calme plat.", place = "Muldraugh", zombies = 0, h = -20 },
    { author = "dave.rosewood", caption = "Bouchon énorme sur la 31, l'armée bloque tout.", place = "Route 31", zombies = 0, h = -6 },
    { author = "kate_ww", caption = "Quelqu'un sait pourquoi l'hôpital est fermé ??", place = "West Point", zombies = 3, h = -2 },
}

local function placeName(player)
    local sq = player:getCurrentSquare()
    local room = sq and sq:getRoom()
    local name = room and LastSignal.try(function() return room:getName() end)
    if name and name ~= "" then return name end
    return "Extérieur"
end

APPS.instants = { label = "Instants", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Instants", "+", function(w2)
        if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de réseau") return end
        LastSignal.askText(w2.player, "Légende de la photo :", "", function(caption)
            local pl = w2.player
            LastSignal.send(pl, "feedPost", { caption = caption, x = math.floor(pl:getX()), y = math.floor(pl:getY()),
                zombies = LastSignal.countZombies and LastSignal.countZombies(pl:getX(), pl:getY(), 25) or 0, place = placeName(pl) })
            w2:toast("Photo publiée")
        end)
    end)
    if not U.needServer(win, st, pal, y) then return end
    -- Le fil : photos des joueurs (les plus récentes d'abord) puis souvenirs d'avant.
    local posts = {}
    local feed = W.data().feed
    for i = #feed, 1, -1 do table.insert(posts, { p = feed[i], index = i }) end
    for _, sp in ipairs(STORY_POSTS) do table.insert(posts, { p = sp }) end
    if win.scroll > #posts - 1 then win.scroll = #posts - 1 end
    for i = win.scroll + 1, #posts do
        local post, index = posts[i].p, posts[i].index
        if y + 150 > U.bottom(st) then break end
        U.card(win, st, pal, y, 144)
        win:text(post.author, st.sx + 28, y + 8, pal.text, UIFont.Small)
        -- La "photo" : un cadre sombre avec ce qu'on voit.
        win:rect(st.sx + 28, y + 28, st.sw - 56, 70, U.c(0.15, 0.17, 0.2))
        win:text(post.place or "?", st.sx + 38, y + 36, U.WHITE, UIFont.Small)
        local z = post.zombies or 0
        win:text(z == 0 and "Aucun zombie en vue" or (z .. " zombie(s) en vue"), st.sx + 38, y + 56, z > 0 and U.RED or U.c(0.6, 0.85, 0.6), UIFont.Small)
        if post.x then
            local d = LastSignal.distance(p:getX(), p:getY(), post.x, post.y)
            win:text(LastSignal.distanceText(d) .. " " .. LastSignal.direction(p:getX(), p:getY(), post.x, post.y), st.sx + 38, y + 76, U.c(0.8, 0.8, 0.8), UIFont.Small)
        end
        win:text(win:ellipsis(post.caption or "", UIFont.Small, st.sw - 60), st.sx + 28, y + 104, pal.text, UIFont.Small)
        local likes = 0
        for _ in pairs(post.likes or {}) do likes = likes + 1 end
        win:text("J'aime " .. likes, st.sx + st.sw - 28, y + 122, st.accent, UIFont.Small, "right")
        if index then
            win:zone(st.sx + st.sw - 100, y + 118, 80, 22, function(w2, n) LastSignal.send(w2.player, "feedLike", { index = n }) end, index)
        end
        y = y + 150
    end
end }
