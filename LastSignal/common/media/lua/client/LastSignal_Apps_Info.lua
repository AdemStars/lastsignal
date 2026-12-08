-- Last Signal : Météo et Instants (photos partagées) — lot 4. La Route est dans LastSignal_Route.lua.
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
    if clouds > 0.25 then return "\195\137claircies" end
    return "Ensoleill\195\169"
end

APPS.weather = { label = "M\195\169t\195\169o", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "M\195\169t\195\169o")
    if not U.needNetwork(win, st, pal, y) then return end
    local cm = climate()
    if not cm then return end
    local temp = LastSignal.call(cm, "getTemperature") or 0
    local rain = LastSignal.call(cm, "getPrecipitationIntensity") or 0
    local wind = LastSignal.call(cm, "getWindspeedKph") or 0
    local fog = LastSignal.call(cm, "getFogIntensity") or 0
    local clouds = LastSignal.call(cm, "getCloudIntensity") or 0
    local snow = LastSignal.call(cm, "isSnowing")

    U.card(win, st, pal, y, 130)
    win:text(math.floor(temp + 0.5) .. "\194\176", st.sx + 30, y + 12, pal.text, UIFont.Massive)
    win:text(snow and "Neige" or weatherWord(rain, fog, clouds), st.sx + 150, y + 22, pal.text, UIFont.Medium)
    win:text("Vent " .. math.floor(wind) .. " km/h", st.sx + 150, y + 48, pal.sub, UIFont.Small)
    win:text("Comt\195\169 de Knox", st.sx + 150, y + 68, pal.sub, UIFont.Small)
    win:text("Pluie " .. math.floor(rain * 100) .. " % \194\183 Brouillard " .. math.floor(fog * 100) .. " %", st.sx + 30, y + 100, pal.sub, UIFont.Small)
    y = y + 138

    -- Prévisions des jours suivants (si le jeu les fournit).
    y = U.section(win, st, pal, y, "Pr\195\169visions")
    local forecaster = LastSignal.World.forecastUp() and LastSignal.call(cm, "getClimateForecaster")
    local shown = 0
    if forecaster then
        for day = 1, 3 do
            local f = LastSignal.call(forecaster, "getForecast", day)
            if f then
                local mean = LastSignal.call(LastSignal.call(f, "getTemperature"), "getTotalMean")
                local rainy = LastSignal.call(f, "isHasHeavyRain") or LastSignal.call(f, "isChanceOnRain")
                local fogDay = LastSignal.call(f, "isHasFog")
                local label = day == 1 and "Demain" or ("Dans " .. day .. " jours")
                local txt = rainy and "Pluie probable" or (fogDay and "Brouillard" or "Sec")
                y = U.row(win, st, pal, y, label, nil, (mean and (math.floor(mean + 0.5) .. "\194\176 \194\183 ") or "") .. txt)
                shown = shown + 1
            end
        end
    end
    if shown == 0 then U.note(win, st, pal, y, "Pr\195\169visions indisponibles : il faut une parabole satellite ou une station de radio remise en marche.") end
end }

-- Route (carte façon Waze / Google Maps) : voir LastSignal_Route.lua.

-- =====================================================================
-- Instants : des "photos" partagées entre survivants (repérage).
-- Une photo indique le lieu, l'heure, la météo et les zombies visibles autour.
-- =====================================================================
local STORY_POSTS = {
    { author = "lena_k", caption = "Le lac de Muldraugh ce matin. Calme plat.", place = "Muldraugh", zombies = 0, h = -20 },
    { author = "dave.rosewood", caption = "Bouchon \195\169norme sur la 31, l'arm\195\169e bloque tout.", place = "Route 31", zombies = 0, h = -6 },
    { author = "kate_ww", caption = "Quelqu'un sait pourquoi l'h\195\180pital est ferm\195\169 ??", place = "West Point", zombies = 3, h = -2 },
}

local function placeName(player)
    local sq = player:getCurrentSquare()
    local room = sq and sq:getRoom()
    local name = room and LastSignal.call(room, "getName")
    if name and name ~= "" then return name end
    return "Ext\195\169rieur"
end

-- Vraie photo : on cache l'interface, le jeu fait une capture d'écran (LastSignal_Camera.lua),
-- puis on écrit la légende avant de publier.
local function startPhoto(win)
    local pl = win.player
    win.newPost = { state = "taking", x = math.floor(pl:getX()), y = math.floor(pl:getY()),
        zombies = LastSignal.countZombies and LastSignal.countZombies(pl:getX(), pl:getY(), 25) or 0, place = placeName(pl) }
    local post = win.newPost
    local Cam = LastSignal.Camera
    local started = Cam and Cam.take(function(name)
        post.photo = name
        post.state = name and "ready" or "failed"
    end)
    if not started and post.state == "taking" then post.state = "failed" end
end

-- Dessine une photo (ou sa fiche si l'image n'est pas sur cet ordinateur) dans un cadre.
local function photoFrame(win, x, y, w, h, post, tex)
    if tex then
        win:drawTextureScaled(tex, x, y, w, h, 1, 1, 1, 1)
        win:rect(x, y + h - 22, w, 22, U.c(0, 0, 0), 0.45)
        local z = post.zombies or 0
        local tag = (post.place or "?") .. " \194\183 " .. (z == 0 and "aucun zombie en vue" or (z .. " zombie(s) en vue"))
        win:text(win:ellipsis(tag, UIFont.Small, w - 16), x + 8, y + h - 19, U.WHITE, UIFont.Small)
        return
    end
    win:rect(x, y, w, h, U.c(0.15, 0.17, 0.2))
    win:text(post.place or "?", x + 10, y + 8, U.WHITE, UIFont.Small)
    local z = post.zombies or 0
    win:text(z == 0 and "Aucun zombie en vue" or (z .. " zombie(s) en vue"), x + 10, y + 28, z > 0 and U.RED or U.c(0.6, 0.85, 0.6), UIFont.Small)
    if post.x then
        local p = win.player
        local d = LastSignal.distance(p:getX(), p:getY(), post.x, post.y)
        win:text(LastSignal.distanceText(d) .. " " .. LastSignal.direction(p:getX(), p:getY(), post.x, post.y), x + 10, y + 48, U.c(0.8, 0.8, 0.8), UIFont.Small)
    end
end

-- Écran "Nouvelle photo" : aperçu, légende, publier.
local function drawCompose(win, st, pal)
    local post = win.newPost
    local X, Y = st.sx, st.sy
    win:text(st.name == "iphone" and "Annuler" or "<-", X + 16, Y + 44, st.name == "iphone" and st.accent or pal.text, UIFont.Medium)
    win:zone(X + 8, Y + 38, 100, 30, function(w2) w2.newPost = nil end)
    win:text("Nouvelle photo", X + 18, Y + 70, pal.text, UIFont.Large)
    local y = Y + 70 + win:fontHeight(UIFont.Large) + 12
    local fw = st.sw - 28
    local fh = math.floor(fw * 9 / 16)
    local tex = post.state == "ready" and LastSignal.Camera and LastSignal.Camera.texture(post.photo)
    if post.state == "taking" then
        win:rect(X + 14, y, fw, fh, U.c(0.08, 0.08, 0.09))
        win:text("D\195\169veloppement...", X + 14 + fw / 2, y + fh / 2 - 8, U.WHITE, UIFont.Small, "center")
    else
        photoFrame(win, X + 14, y, fw, fh, post, tex)
        if not tex then
            win:text("Photo impossible : on publiera la fiche", X + 14 + fw - 10, y + fh - 22, U.c(0.75, 0.75, 0.75), UIFont.Small, "right")
        end
    end
    y = y + fh + 10
    y = U.row(win, st, pal, y, post.caption and post.caption ~= "" and post.caption or "\195\137crire une l\195\169gende...", nil, nil, function(w2)
        local np = w2.newPost
        if not np then return end
        w2:askText("L\195\169gende de la photo :", np.caption or "", function(caption) np.caption = caption end)
    end)
    if post.state ~= "taking" then
        y = U.button(win, st, pal, y, "Publier", function(w2)
            local np = w2.newPost
            if not np then return end
            if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de r\195\169seau") return end
            LastSignal.send(w2.player, "feedPost", { caption = np.caption or "", x = np.x, y = np.y,
                zombies = np.zombies, place = np.place, photo = np.state == "ready" and np.photo or nil })
            w2.newPost = nil
            w2.scroll = 0
            w2:toast("Photo publi\195\169e")
        end)
        y = U.button(win, st, pal, y, "Reprendre la photo", function(w2) startPhoto(w2) end, nil, pal.sub)
    end
    U.note(win, st, pal, y + 4, "La photo est aussi enregistr\195\169e dans Zomboid\\Screenshots.")
end

APPS.instants = { label = "Instants", draw = function(win, st, pal)
    local p = win.player
    if win.newPost then
        drawCompose(win, st, pal)
        return
    end
    local y = U.header(win, st, pal, "Instants", "+", function(w2)
        if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de r\195\169seau") return end
        if LastSignal.Camera and LastSignal.Camera.busy() then return end
        startPhoto(w2)
    end)
    if not U.needServer(win, st, pal, y) then return end
    -- Le fil : photos des joueurs (les plus récentes d'abord) puis souvenirs d'avant.
    local posts = {}
    local feed = W.data().feed
    for i = #feed, 1, -1 do table.insert(posts, { p = feed[i], index = i }) end
    for _, sp in ipairs(STORY_POSTS) do table.insert(posts, { p = sp }) end
    if win.scroll > #posts - 1 then win.scroll = #posts - 1 end
    local fw = st.sw - 56
    for i = win.scroll + 1, #posts do
        local post, index = posts[i].p, posts[i].index
        local tex = post.photo and LastSignal.Camera and LastSignal.Camera.texture(post.photo)
        local fh = tex and math.floor(fw * 9 / 16) or 70
        local ch = fh + 74
        if y + ch + 6 > U.bottom(st) then break end
        U.card(win, st, pal, y, ch)
        win:text(post.author, st.sx + 28, y + 8, pal.text, UIFont.Small)
        photoFrame(win, st.sx + 28, y + 28, fw, fh, post, tex)
        local ty = y + 28 + fh + 6
        win:text(win:ellipsis(post.caption or "", UIFont.Small, st.sw - 60), st.sx + 28, ty, pal.text, UIFont.Small)
        local likes = 0
        for _ in pairs(post.likes or {}) do likes = likes + 1 end
        win:text("J'aime " .. likes, st.sx + st.sw - 28, ty + 18, st.accent, UIFont.Small, "right")
        if index then
            win:zone(st.sx + st.sw - 100, ty + 14, 80, 22, function(w2, n) LastSignal.send(w2.player, "feedLike", { index = n }) end, index)
        end
        y = y + ch + 6
    end
end }
