-- Last Signal : les apps de la vie de tous les jours (lot 7).
--   Jeux (Serpent), Maison (capteurs + lumières), Clés (voiture), Notes, Santé, Troc.
require "LastSignal_UI_Smartphone"
require "LastSignal_World"

local APPS = LastSignal.SmartApps
local U = LastSignal.SmartUI
local W = LastSignal.World

-- =====================================================================
-- Serpent : le mini-jeu (aussi sur le Nokia). Il fait baisser l'ennui.
-- =====================================================================
LastSignal.Snake = LastSignal.Snake or {}
local Snake = LastSignal.Snake

function Snake.new(w, h)
    local s = { w = w, h = h, cells = { { x = 3, y = math.floor(h / 2) }, { x = 2, y = math.floor(h / 2) } },
        dir = "E", nextDir = "E", score = 0, alive = true, last = 0 }
    Snake.placeFood(s)
    return s
end

function Snake.placeFood(s)
    for _ = 1, 50 do
        local fx, fy = ZombRand(s.w), ZombRand(s.h)
        local free = true
        for _, c in ipairs(s.cells) do if c.x == fx and c.y == fy then free = false end end
        if free then s.food = { x = fx, y = fy } return end
    end
end

local OPPOSITE = { N = "S", S = "N", E = "O", O = "E" }
function Snake.turn(s, dir)
    if OPPOSITE[s.dir] ~= dir then s.nextDir = dir end
end

-- Avance d'une case toutes les 160 ms (temps réel).
function Snake.update(s, player)
    if not s.alive then return end
    local now = getTimestampMs()
    if now - s.last < 160 then return end
    s.last = now
    s.dir = s.nextDir
    local head = s.cells[1]
    local nx, ny = head.x, head.y
    if s.dir == "N" then ny = ny - 1 elseif s.dir == "S" then ny = ny + 1
    elseif s.dir == "E" then nx = nx + 1 else nx = nx - 1 end
    local dead = nx < 0 or ny < 0 or nx >= s.w or ny >= s.h
    for _, c in ipairs(s.cells) do if c.x == nx and c.y == ny then dead = true end end
    if dead then
        s.alive = false
        -- La partie fait baisser l'ennui (plus on a de points, plus ça marche).
        LastSignal.reduceBoredom(player, math.min(30, 5 + s.score * 2))
        return
    end
    table.insert(s.cells, 1, { x = nx, y = ny })
    if s.food and nx == s.food.x and ny == s.food.y then
        s.score = s.score + 1
        Snake.placeFood(s)
    else
        table.remove(s.cells)
    end
end

APPS.games = { label = "Jeux", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Serpent")
    if not win.snake then win.snake = Snake.new(16, 16) end
    local s = win.snake
    Snake.update(s, win.player)
    local cell = math.floor((st.sw - 40) / s.w)
    local gx, gy = st.sx + (st.sw - cell * s.w) / 2, y
    win:rect(gx, gy, cell * s.w, cell * s.h, U.c(0.12, 0.14, 0.12))
    if s.food then win:rect(gx + s.food.x * cell + 2, gy + s.food.y * cell + 2, cell - 4, cell - 4, U.RED) end
    for _, c in ipairs(s.cells) do
        win:rect(gx + c.x * cell + 1, gy + c.y * cell + 1, cell - 2, cell - 2, U.c(0.6, 0.85, 0.35))
    end
    win:text("Score : " .. s.score, st.sx + st.sw / 2, gy + cell * s.h + 6, pal.text, UIFont.Medium, "center")
    if not s.alive then
        win:text("Perdu ! Touche ici pour rejouer", st.sx + st.sw / 2, gy + cell * s.h / 2 - 10, U.WHITE, UIFont.Small, "center")
        win:zone(gx, gy, cell * s.w, cell * s.h, function(w2) w2.snake = Snake.new(16, 16) end)
    end
    -- Croix directionnelle.
    local by = gy + cell * s.h + 34
    local b = 52
    local cx = st.sx + st.sw / 2
    local pad = { { "N", cx - b / 2, by }, { "O", cx - b * 1.5 - 4, by + b + 4 }, { "S", cx - b / 2, by + b + 4 }, { "E", cx + b / 2 + 4, by + b + 4 } }
    for _, p in ipairs(pad) do
        win:img(pal.card, p[2], p[3], b, b)
        local arrow = ({ N = "^", S = "v", E = ">", O = "<" })[p[1]]
        win:text(arrow, p[2] + b / 2, p[3] + 14, st.accent, UIFont.Large, "center")
        win:zone(p[2], p[3], b, b, function(w2, d) if w2.snake then Snake.turn(w2.snake, d) end end, p[1])
    end
end }

-- =====================================================================
-- Maison : capteurs de mouvement et lumières connectées.
-- =====================================================================
local function toggleLight(player, l)
    local sq = getCell():getGridSquare(l.x, l.y, l.z)
    if not sq then return false end
    local objs = sq:getObjects()
    for i = 0, objs:size() - 1 do
        local o = objs:get(i)
        if instanceof(o, "IsoLightSwitch") then
            if not pcall(function() o:toggle() end) then
                pcall(function() o:setActive(not o:isActivated()) end)
            end
            return true
        end
    end
    return false
end

APPS.home = { label = "Maison", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Maison")
    local me = LastSignal.playerName(win.player)
    local rows = {}
    for _, s in pairs(W.data().sensors) do
        if s.owner == me then
            local ago = s.seenH and (math.floor(LastSignal.hours() - s.seenH) .. " h") or "jamais"
            table.insert(rows, { title = "Capteur : " .. s.name,
                sub = (s.lastCount or 0) .. " zombie(s) · relevé il y a " .. ago, right = "Retirer",
                fn = function(w2, id) LastSignal.send(w2.player, "sensorRemove", { id = id }) end, arg = s.id })
        end
    end
    for _, l in pairs(W.data().lights) do
        if l.owner == me then
            table.insert(rows, { title = "Lumière : " .. l.name, right = "Allumer/Éteindre",
                fn = function(w2, light)
                    if not toggleLight(w2.player, light) then w2:toast("Trop loin : la maison n'est pas chargée") end
                end, arg = l })
        end
    end
    y = U.list(win, st, pal, y, rows, "Rien de connecté. Pose un capteur de mouvement ou branche une prise connectée sur un interrupteur.")
    U.note(win, st, pal, U.bottom(st) - 34, "Les capteurs t'envoient un SMS quand des zombies passent.", true)
end }

-- =====================================================================
-- Clés : la clé de voiture dans le téléphone, à partager entre joueurs.
-- =====================================================================
LastSignal.Keys = LastSignal.Keys or {}
local Keys = LastSignal.Keys

function Keys.list(player, phone)
    local data = phone:getModData()
    data.keys = data.keys or {}
    local md = player:getModData()
    md.LastSignalSharedKeys = md.LastSignalSharedKeys or {}
    local all = {}
    for _, k in ipairs(data.keys) do table.insert(all, k) end
    for _, k in ipairs(md.LastSignalSharedKeys) do table.insert(all, k) end
    return all
end

function Keys.receive(player, keyId, name, from)
    local md = player:getModData()
    md.LastSignalSharedKeys = md.LastSignalSharedKeys or {}
    table.insert(md.LastSignalSharedKeys, { id = keyId, name = name .. " (de " .. from .. ")" })
end

-- Les vraies clés de voiture dans l'inventaire.
local function carKeys(player)
    local found = {}
    local items = player:getInventory():getItems()
    for i = 0, items:size() - 1 do
        local it = items:get(i)
        local id = LastSignal.try(function() return it:getKeyId() end)
        if id and id ~= -1 and string.find(it:getFullType(), "Key") then
            table.insert(found, { id = id, name = it:getDisplayName() })
        end
    end
    return found
end

local function vehicleFor(player, keyId)
    local v = LastSignal.nearestVehicle(player, 6)
    if v and v:getKeyId() == keyId then return v end
    return nil
end

local function setLocks(player, v, lock)
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        local door = part and part:getDoor()
        if door then
            if isClient() then
                sendClientCommand(player, "vehicle", "setDoorLocked", { vehicle = v:getId(), part = part:getId(), locked = lock })
            else
                door:setLocked(lock)
            end
        end
    end
end

APPS.keys = { label = "Clés", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Clés", "+", function(w2)
        -- Copier les clés de voiture qu'on a sur soi.
        local data = w2.phone:getModData()
        data.keys = data.keys or {}
        local n = 0
        for _, k in ipairs(carKeys(w2.player)) do
            local known = false
            for _, e in ipairs(data.keys) do if e.id == k.id then known = true end end
            if not known then table.insert(data.keys, k) ; n = n + 1 end
        end
        w2:toast(n > 0 and (n .. " clé(s) copiée(s)") or "Aucune nouvelle clé sur toi")
    end)
    local keys = Keys.list(p, win.phone)
    if #keys == 0 then
        U.note(win, st, pal, y + 10, "Aucune clé. Garde une clé de voiture sur toi et touche + pour la copier dans le téléphone.", true)
        return
    end
    for _, k in ipairs(keys) do
        if y + 100 > U.bottom(st) then break end
        local v = vehicleFor(p, k.id)
        U.card(win, st, pal, y, 92)
        win:text(win:ellipsis(k.name, UIFont.Small, st.sw - 60), st.sx + 28, y + 8, pal.text, UIFont.Small)
        win:text(v and "Voiture à portée" or "Voiture hors de portée (6 m)", st.sx + 28, y + 26, pal.sub, UIFont.Small)
        local w = (st.sw - 56) / 3
        local labels = { { "Ouvrir", "open" }, { "Fermer", "lock" }, { "Démarrer", "start" } }
        for i, l in ipairs(labels) do
            local x = st.sx + 28 + (i - 1) * w
            win:text(l[1], x + w / 2, y + 52, v and st.accent or pal.sub, UIFont.Small, "center")
            if v then
                win:zone(x, y + 46, w, 30, function(w2, act)
                    local car = vehicleFor(w2.player, k.id)
                    if not car then return end
                    if act == "start" then
                        LastSignal.send(w2.player, "hotwire", { vehicle = car:getId() })
                        w2:toast("Démarrage sans clé activé")
                    else
                        setLocks(w2.player, car, act == "lock")
                        w2:toast(act == "lock" and "Voiture fermée" or "Voiture ouverte")
                    end
                end, l[2])
            end
        end
        win:text("Partager", st.sx + st.sw - 28, y + 8, st.accent, UIFont.Small, "right")
        win:zone(st.sx + st.sw - 100, y + 4, 80, 22, function(w2, key)
            LastSignal.askText(w2.player, "Partager la clé avec (nom du joueur) :", "", function(to)
                LastSignal.send(w2.player, "keyShare", { to = to, keyId = key.id, name = key.name })
            end)
        end, k)
        y = y + 98
    end
end }

-- =====================================================================
-- Notes (dictaphone) : petits textes gardés dans le téléphone.
-- =====================================================================
APPS.notes = { label = "Notes", draw = function(win, st, pal)
    local data = win.phone:getModData()
    data.notes = data.notes or {}
    local y = U.header(win, st, pal, "Notes", "+", function(w2)
        LastSignal.askText(w2.player, "Nouvelle note :", "", function(t)
            local d = w2.phone:getModData()
            table.insert(d.notes, { text = t, day = LastSignal.survivalDays() })
        end)
    end)
    local rows = {}
    for i = #data.notes, 1, -1 do
        local n = data.notes[i]
        table.insert(rows, { title = n.text, sub = "Jour " .. n.day .. " · toucher pour effacer",
            fn = function(w2, index) table.remove(w2.phone:getModData().notes, index) end, arg = i })
    end
    U.list(win, st, pal, y, rows, "Aucune note. Touche + pour en écrire une.")
end }

-- =====================================================================
-- Santé : un résumé de l'état du personnage.
-- =====================================================================
local function stat(player, newName, oldGetter)
    local stats = player:getStats()
    local v = CharacterStat and LastSignal.try(function() return stats:get(CharacterStat[newName]) end)
    if v == nil then v = LastSignal.try(function() return stats[oldGetter](stats) end) end
    return v
end

local function pct(v, scale)
    if v == nil then return "—" end
    return math.floor(v * (scale or 100) + 0.5) .. " %"
end

APPS.health = { label = "Santé", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Santé")
    local health = LastSignal.try(function() return p:getBodyDamage():getOverallBodyHealth() end)
    local temp = LastSignal.try(function() return p:getTemperature() end)
    y = U.row(win, st, pal, y, "Santé générale", nil, health and (math.floor(health) .. " %") or "—")
    y = U.row(win, st, pal, y, "Température du corps", nil, temp and string.format("%.1f °C", temp) or "—")
    y = U.row(win, st, pal, y, "Faim", nil, pct(stat(p, "HUNGER", "getHunger")))
    y = U.row(win, st, pal, y, "Soif", nil, pct(stat(p, "THIRST", "getThirst")))
    y = U.row(win, st, pal, y, "Fatigue", nil, pct(stat(p, "FATIGUE", "getFatigue")))
    y = U.row(win, st, pal, y, "Stress", nil, pct(stat(p, "STRESS", "getStress")))
    U.note(win, st, pal, y + 6, "Le téléphone estime ces valeurs. Mange, bois et dors régulièrement.")
end }

-- =====================================================================
-- Troc : petites annonces entre survivants (il faut du réseau).
-- =====================================================================
APPS.market = { label = "Troc", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Troc", "+", function(w2)
        if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de réseau") return end
        LastSignal.askText(w2.player, "Ton annonce (ex : échange 2 conserves contre des piles) :", "", function(t)
            LastSignal.send(w2.player, "marketAdd", { text = t })
        end)
    end)
    if not U.needNetwork(win, st, pal, y) then return end
    local me = LastSignal.playerName(win.player)
    local rows = {}
    local market = W.data().market
    for i = #market, 1, -1 do
        local m = market[i]
        local mine = m.author == me
        table.insert(rows, { title = m.text, sub = m.author .. (mine and " · toucher pour retirer" or ""),
            fn = mine and function(w2, index) LastSignal.send(w2.player, "marketRemove", { index = index }) end or nil, arg = i })
    end
    U.list(win, st, pal, y, rows, "Aucune annonce. Touche + pour proposer un échange.")
end }
