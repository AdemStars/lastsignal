-- Last Signal : Météo et Instants (photos partagées) — lot 4. La Route est dans LastSignal_Route.lua.
require "LastSignal_UI_Smartphone"
require "LastSignal_World"

local APPS = LastSignal.SmartApps
local U = LastSignal.SmartUI
local W = LastSignal.World

-- =====================================================================
-- Météo : temps actuel, détails et prévisions sur 5 jours (données du réseau).
-- La grosse police du jeu (Massive) n'a ni le signe moins ni le degré :
-- on les dessine à part (un trait et un petit anneau).
-- =====================================================================
local function climate()
    return getClimateManager and getClimateManager()
end

local WX_WHITE = U.c(1, 1, 1)
local WX_SOFT = U.c(1, 1, 1, 0.72)

-- Celsius ou Fahrenheit selon l'option du jeu (toujours Celsius sur Project France).
local function celsius()
    if LastSignal.Sim and LastSignal.Sim.region() == "france" then return true end
    local v = LastSignal.call(getCore(), "getOptionDisplayAsCelsius")
    return v ~= false
end

local function toUnit(t)
    if celsius() then return t end
    return t * 9 / 5 + 32
end

local function deg(t) return math.floor(toUnit(t) + 0.5) .. "\194\176" end

local function isNight(cm)
    local ns = LastSignal.call(cm, "getNightStrength")
    if ns then return ns > 0.5 end
    local h = getGameTime():getHour()
    return h < 6 or h >= 21
end

-- Mot et icône du temps qu'il fait maintenant.
local function nowCondition(c)
    if c.storm then return "Orage", "wx_storm" end
    if c.snow then return "Neige", "wx_snow" end
    if c.rain > 0.5 then return "Forte pluie", "wx_heavy" end
    if c.rain > 0.05 then return "Pluie", "wx_rain" end
    if c.fog > 0.4 then return "Brouillard", "wx_fog" end
    if c.clouds > 0.6 then return "Couvert", "wx_cloud" end
    if c.clouds > 0.25 then
        if c.night then return "Nuageux", "wx_partly_night" end
        return "\195\137claircies", "wx_partly"
    end
    if c.night then return "Nuit claire", "wx_moon" end
    return "Ensoleill\195\169", "wx_sun"
end

-- Mot et icône d'une journée de prévision.
local function dayCondition(f)
    local call = LastSignal.call
    if call(f, "isHasStorm") or call(f, "isHasTropicalStorm") then return "Orage", "wx_storm" end
    if call(f, "isHasBlizzard") then return "Blizzard", "wx_snow" end
    local wet = call(f, "isWeatherStarts") == true or (call(f, "getWeatherOverlap") or false) ~= false
    if call(f, "isHasHeavyRain") then return "Forte pluie", "wx_heavy" end
    if wet then
        if call(f, "isChanceOnSnow") then return "Neige", "wx_snow" end
        return "Pluie", "wx_rain"
    end
    if call(f, "isHasFog") then return "Brouillard", "wx_fog" end
    local clouds = call(call(f, "getCloudiness"), "getTotalMean") or 0
    if clouds > 0.6 then return "Couvert", "wx_cloud" end
    if clouds > 0.3 then return "\195\137claircies", "wx_partly" end
    return "Ensoleill\195\169", "wx_sun"
end

-- Mesures du moment (nil si le jeu ne les donne pas).
local function readNow(player)
    local cm = climate()
    if not cm then return nil end
    local call = LastSignal.call
    local c = {
        temp = call(cm, "getTemperature") or 0,
        feels = call(cm, "getAirTemperatureForCharacter", player),
        rain = call(cm, "getPrecipitationIntensity") or 0,
        wind = call(cm, "getWindspeedKph") or 0,
        windDir = nil,
        fog = call(cm, "getFogIntensity") or 0,
        clouds = call(cm, "getCloudIntensity") or 0,
        humidity = call(cm, "getHumidity"),
        night = isNight(cm),
    }
    -- Direction du vent (8 points cardinaux) à partir de l'angle en degrés.
    local deg = call(cm, "getWindAngleDegrees")
    if type(deg) == "number" then
        local dirs = { "N", "NE", "E", "SE", "S", "SO", "O", "NO" }
        c.windDir = dirs[LastSignal.mod(math.floor((deg + 22.5) / 45), 8) + 1]
    end
    c.snow = (call(cm, "isSnowing") == true) or (c.rain > 0.05 and call(cm, "getPrecipitationIsSnow") == true)
    c.word, c.icon = nowCondition(c)
    return c
end

-- Prévisions : aujourd'hui (0) et les 4 jours suivants.
local function readForecast()
    local cm = climate()
    local fc = cm and LastSignal.World.forecastUp() and LastSignal.call(cm, "getClimateForecaster")
    if not fc then return nil end
    local days = {}
    for d = 0, 4 do
        local f = LastSignal.call(fc, "getForecast", d)
        if not f then break end
        local t = LastSignal.call(f, "getTemperature")
        local lo, hi = LastSignal.call(t, "getTotalMin"), LastSignal.call(t, "getTotalMax")
        local mean = LastSignal.call(t, "getTotalMean")
        if lo and hi then
            local word, icon = dayCondition(f)
            table.insert(days, { d = d, lo = lo, hi = hi, mean = mean, word = word, icon = icon })
        end
    end
    return #days > 0 and days or nil
end

-- Ciel en fond d'écran : bleu le jour, nuit bleu nuit, gris s'il pleut (coins arrondis comme l'écran).
local function sky(win, st, c)
    local top, bottom
    if c and c.night then top, bottom = U.c(0.05, 0.07, 0.17), U.c(0.17, 0.21, 0.38)
    elseif c and (c.rain > 0.05 or c.clouds > 0.6 or c.fog > 0.4) then top, bottom = U.c(0.33, 0.39, 0.48), U.c(0.55, 0.6, 0.67)
    else top, bottom = U.c(0.16, 0.45, 0.85), U.c(0.45, 0.7, 0.95) end
    U.gradientScreen(win, st, top, bottom)
end

-- Grosse température : chiffres en Massive, signe moins et degré dessinés.
local function bigTemp(win, t, cx, y)
    local n = math.floor(toUnit(t) + 0.5)
    local digits = tostring(math.abs(n))
    local font = UIFont.Massive
    local fh = win:fontHeight(font)
    local wd = win:textWidth(digits, font)
    local ring = math.max(10, math.floor(fh * 0.2))
    local minusW = n < 0 and math.floor(fh * 0.38) or 0
    local x = cx - (minusW + wd + ring + 4) / 2
    if n < 0 then win:rect(x, y + fh * 0.52, minusW - 6, math.max(3, fh * 0.08), WX_WHITE) end
    win:text(digits, x + minusW, y, WX_WHITE, font)
    win:imgTint("wx_degree", x + minusW + wd + 3, y + fh * 0.14, ring, ring, WX_WHITE)
    return fh
end

-- Petite case "détail" (fond blanc transparent).
-- Hauteur d'une case : suit la taille des polices du jeu (réglable dans les options).
local function tileHeight(win)
    return 7 + win:fontHeight(UIFont.Small) + 3 + win:fontHeight(UIFont.Medium) + 7
end

local function tile(win, x, y, w, h, label, value)
    win:rect(x, y, w, h, U.c(1, 1, 1), 0.16)
    win:text(win:ellipsis(label, UIFont.Small, w - 16), x + 10, y + 7, WX_SOFT, UIFont.Small)
    win:text(win:ellipsis(value, UIFont.Medium, w - 16), x + 10, y + 10 + win:fontHeight(UIFont.Small), WX_WHITE, UIFont.Medium)
end

local function dayName(d)
    if d == 0 then return "Auj." end
    if d == 1 then return "Demain" end
    return LastSignal.DAYS[(LastSignal.weekday() + d) % 7 + 1]
end

-- Le téléphone garde les dernières mesures : utile quand le réseau tombe.
local function cache(win, c)
    local md = win.phone:getModData()
    if c then
        md.lsWeather = { temp = c.temp, word = c.word, icon = c.icon, h = LastSignal.hours() }
    end
    return md.lsWeather
end

APPS.weather = { label = "M\195\169t\195\169o", ownBackground = true, draw = function(win, st, pal)
    local p = win.player
    local net = LastSignal.isNetworkUp(p)
    local c = net and readNow(p) or nil
    local last = cache(win, c)
    -- Toutes les hauteurs suivent la taille réelle des polices (option "taille de police" du jeu).
    local fS, fM = win:fontHeight(UIFont.Small), win:fontHeight(UIFont.Medium)
    sky(win, st, c)
    U.statusBar(win, st, WX_WHITE)
    -- Retour (même place que dans les autres apps)
    win:text(st.name == "iphone" and "< Retour" or "<-", st.sx + 16, st.sy + 44, WX_WHITE, UIFont.Medium)
    win:zone(st.sx + 8, st.sy + 38, 100, 30, function(w2) w2:back() end)

    local cx = st.sx + st.sw / 2
    local y = st.sy + 44 + fM + 10
    win:text("Comt\195\169 de Knox", cx, y, WX_WHITE, UIFont.Medium, "center")
    y = y + fM + 2
    if not c then
        -- Pas de réseau : dernières mesures gardées dans le téléphone.
        if last then
            y = y + bigTemp(win, last.temp, cx, y) - 4
            win:text(last.word or "", cx, y, WX_WHITE, UIFont.Medium, "center")
            y = y + fM + 4
            local ago = math.floor(LastSignal.hours() - (last.h or 0))
            win:text("Derni\195\168re mise \195\160 jour il y a " .. ago .. " h", cx, y, WX_SOFT, UIFont.Small, "center")
            y = y + fS + 14
        end
        local msg = net and "Donn\195\169es m\195\169t\195\169o indisponibles." or "Pas de r\195\169seau : la m\195\169t\195\169o ne se met plus \195\160 jour."
        for _, l in ipairs(win:wrap(msg, UIFont.Small, st.sw - 60)) do
            win:text(l, cx, y, WX_WHITE, UIFont.Small, "center")
            y = y + fS + 2
        end
        return
    end

    local days = readForecast()
    local today = days and days[1] and days[1].d == 0 and days[1] or nil
    local tempY = y
    local fh = bigTemp(win, c.temp, cx, y)
    -- Icône du temps à droite, centrée sur la grosse température.
    local ic = math.max(40, math.min(64, fh))
    win:imgTint(c.icon, st.sx + st.sw - 20 - ic, tempY + (fh - ic) / 2, ic, ic, WX_WHITE)
    y = y + fh - 4
    win:text(c.word, cx, y, WX_WHITE, UIFont.Medium, "center")
    y = y + fM + 2
    if today then
        win:text("Max. " .. deg(today.hi) .. "   Min. " .. deg(today.lo), cx, y, WX_WHITE, UIFont.Small, "center")
        y = y + fS
    end
    y = y + 12

    -- Détails : 2 x 2 cases.
    local gap = 8
    local th = tileHeight(win)
    local tw = (st.sw - 28 - gap) / 2
    local x1, x2 = st.sx + 14, st.sx + 14 + tw + gap
    local wind = math.floor(c.wind + 0.5) .. " km/h"
    if not celsius() then wind = math.floor(c.wind * 0.621 + 0.5) .. " mph" end
    if c.windDir and c.windDir ~= "" then wind = wind .. " " .. c.windDir end
    tile(win, x1, y, tw, th, "Ressenti", c.feels and deg(c.feels) or deg(c.temp))
    tile(win, x2, y, tw, th, "Vent", wind)
    y = y + th + gap
    tile(win, x1, y, tw, th, "Humidit\195\169", c.humidity and (math.floor(c.humidity * 100 + 0.5) .. " %") or "-")
    tile(win, x2, y, tw, th, c.snow and "Neige" or (c.fog > c.rain and "Brouillard" or "Pr\195\169cipitations"),
        math.floor(math.max(c.rain, c.fog > c.rain and c.fog or 0) * 100 + 0.5) .. " %")
    y = y + th + 12

    -- Prévisions sur 5 jours, avec une barre min / max comme sur les vrais téléphones.
    -- La case fait juste la hauteur des lignes ; s'il manque de place, on montre moins de jours.
    local headH = 8 + fS + 6
    local avail = U.bottom(st) - 6 - y
    local bx, bw = st.sx + 14, st.sw - 28
    if not days then
        local lines = win:wrap("Il faut une parabole satellite ou une station de radio remise en marche pour les pr\195\169visions.", UIFont.Small, bw - 24)
        local boxH = math.min(avail, headH + #lines * (fS + 2) + 8)
        win:rect(bx, y, bw, boxH, U.c(1, 1, 1), 0.16)
        win:text("PR\195\137VISIONS SUR 5 JOURS", bx + 12, y + 8, WX_SOFT, UIFont.Small)
        local ry = y + headH
        for _, l in ipairs(lines) do
            if ry + fS > y + boxH then break end
            win:text(l, bx + 12, ry, WX_WHITE, UIFont.Small)
            ry = ry + fS + 2
        end
        return
    end
    local rowH = math.max(30, fS + 14)
    local shown = math.min(#days, math.floor((avail - headH - 4) / rowH))
    if shown < 1 then return end
    local boxH = headH + shown * rowH + 4
    win:rect(bx, y, bw, boxH, U.c(1, 1, 1), 0.16)
    win:text("PR\195\137VISIONS SUR " .. shown .. " JOURS", bx + 12, y + 8, WX_SOFT, UIFont.Small)
    -- Colonnes calculées d'après la largeur réelle des textes.
    local nameW = 0
    for i = 1, shown do nameW = math.max(nameW, win:textWidth(dayName(days[i].d), UIFont.Small)) end
    local degW = win:textWidth("-00\194\176", UIFont.Small)
    local iconS = math.min(26, rowH - 6)
    local iconX = bx + 12 + nameW + 8
    local loRight = iconX + iconS + 8 + degW
    local hiX = bx + bw - 12 - degW
    local barX = loRight + 8
    local barW = math.max(20, hiX - 8 - barX)
    local lo, hi = 999, -999
    for i = 1, shown do lo = math.min(lo, days[i].lo) ; hi = math.max(hi, days[i].hi) end
    local span = math.max(1, hi - lo)
    local ry = y + headH
    for i = 1, shown do
        local d = days[i]
        win:rect(bx + 12, ry, bw - 24, 1, U.c(1, 1, 1), 0.2)
        local ty = ry + (rowH - fS) / 2
        win:text(dayName(d.d), bx + 12, ty, WX_WHITE, UIFont.Small)
        win:imgTint(d.icon, iconX, ry + (rowH - iconS) / 2, iconS, iconS, WX_WHITE)
        win:text(deg(d.lo), loRight, ty, WX_SOFT, UIFont.Small, "right")
        local by = ry + rowH / 2 - 2
        win:rect(barX, by, barW, 4, U.c(0, 0, 0), 0.25)
        local a = barX + barW * (d.lo - lo) / span
        local b = barX + barW * (d.hi - lo) / span
        local warm = (d.hi - lo) / span
        win:rect(a, by, math.max(4, b - a), 4, U.c(0.4 + 0.6 * warm, 0.85 - 0.25 * warm, 1 - 0.8 * warm))
        win:text(deg(d.hi), hiX, ty, WX_WHITE, UIFont.Small)
        ry = ry + rowH
    end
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
