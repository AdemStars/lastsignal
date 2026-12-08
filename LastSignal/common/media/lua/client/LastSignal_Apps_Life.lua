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

-- L'app Jeux : la liste des jeux (Serpent + ceux de LastSignal_Games.lua).
APPS.games = { label = "Jeux", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Jeux")
    local rows = { { title = "Serpent", sub = "Mange les points, \195\169vite ta queue", fn = function(w2) w2:open("snake") end } }
    local subs = { blocks = "Compl\195\168te des lignes", breakout = "Casse toutes les briques", solitaire = "Une patience rapide" }
    for _, g in ipairs(LastSignal.Games and LastSignal.Games.LIST or {}) do
        table.insert(rows, { title = g.label, sub = subs[g.id], arg = g.id, fn = function(w2, id)
            w2.gameId = nil
            w2.wantGame = id
            w2:open("minigame")
        end })
    end
    y = U.list(win, st, pal, y, rows)
    U.note(win, st, pal, y + 6, "Une partie termin\195\169e fait baisser l'ennui.", true)
end }

-- Un des jeux de LastSignal_Games.lua, en plein écran.
APPS.minigame = { label = "Jeu", hidden = true, draw = function(win, st, pal)
    local id = win.wantGame or "blocks"
    local label = "Jeu"
    for _, g in ipairs(LastSignal.Games.LIST) do if g.id == id then label = g.label end end
    local y = U.header(win, st, pal, label)
    local theme = { button = pal.line, buttonText = st.accent, text = pal.text }
    LastSignal.Games.drawGame(win, id, st.sx + 14, y, st.sw - 28, U.bottom(st) - y - 4, theme)
end }

APPS.snake = { label = "Serpent", hidden = true, draw = function(win, st, pal)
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

APPS.house = { label = "Maison", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Maison")
    local me = LastSignal.playerName(win.player)
    local rows = {}
    for _, s in pairs(W.data().sensors) do
        if s.owner == me then
            local ago = s.seenH and (math.floor(LastSignal.hours() - s.seenH) .. " h") or "jamais"
            local kindLabel = ({ door = "Porte", alarm = "Alarme" })[s.kind or ""] or "Capteur"
            local state = (s.lastCount or 0) .. " zombie(s)"
            if s.kind == "door" then state = (s.lastCount or 0) > 0 and "ouverte" or "ferm\195\169e" end
            if s.kind == "alarm" then state = (s.lastCount or 0) > 0 and "INTRUSION" or "calme" end
            table.insert(rows, { title = kindLabel .. " : " .. s.name,
                sub = state .. " \194\183 relev\195\169 il y a " .. ago, right = "Retirer",
                fn = function(w2, id) LastSignal.send(w2.player, "sensorRemove", { id = id }) end, arg = s.id })
        end
    end
    for _, l in pairs(W.data().lights) do
        if l.owner == me then
            table.insert(rows, { title = "Lumi\195\168re : " .. l.name, right = "Allumer/\195\137teindre",
                fn = function(w2, light)
                    if not toggleLight(w2.player, light) then w2:toast("Trop loin : la maison n'est pas charg\195\169e") end
                end, arg = l })
        end
    end
    -- Générateurs et portes de garage branchés sur une prise connectée.
    for id, g in pairs(W.data().generators) do
        if g.owner == me then
            table.insert(rows, { title = "G\195\169n\195\169rateur : " .. (g.name or ""), sub = g.running and "en marche" or "\195\160 l'arr\195\170t",
                right = g.running and "Arr\195\170ter" or "D\195\169marrer", arg = g, fn = function(w2, gen)
                    local obj = LastSignal.findWorldObject and LastSignal.findWorldObject(gen, LastSignal.isGeneratorObject)
                    if not obj then w2:toast("Trop loin : le g\195\169n\195\169rateur ne r\195\169pond pas") return end
                    local on = not (LastSignal.call(obj, "isActivated") == true)
                    if not pcall(function() obj:setActivated(on) end) then w2:toast("Le g\195\169n\195\169rateur ne r\195\169pond pas") return end
                    pcall(function() obj:sync() end)
                    LastSignal.send(w2.player, "installState", { tbl = "generators", id = gen.id, running = on })
                end })
        end
    end
    for id, g in pairs(W.data().garages) do
        if g.owner == me then
            table.insert(rows, { title = "Garage : " .. (g.name or ""), sub = g.open and "ouvert" or "ferm\195\169",
                right = "Ouvrir/Fermer", arg = g, fn = function(w2, gar)
                    local obj = LastSignal.findWorldObject and LastSignal.findWorldObject(gar, LastSignal.isGarageObject)
                    if not obj or not LastSignal.Gadgets.toggleDoor(w2.player, obj) then w2:toast("Trop loin : la porte ne r\195\169pond pas") return end
                    LastSignal.send(w2.player, "installState", { tbl = "garages", id = gar.id,
                        open = LastSignal.call(obj, "IsOpen") == true })
                end })
        end
    end
    y = U.list(win, st, pal, y, rows, "Rien de connect\195\169. Pose un capteur, ou branche une prise connect\195\169e sur un interrupteur, un g\195\169n\195\169rateur ou une porte de garage.")
    U.note(win, st, pal, U.bottom(st) - 34, "Les capteurs et alarmes t'envoient un SMS.", true)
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
        local id = LastSignal.call(it, "getKeyId")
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
Keys.setLocks = setLocks

-- Le propriétaire a retiré une clé qu'il nous avait partagée.
function Keys.revoke(player, keyId)
    local md = player:getModData()
    md.LastSignalSharedKeys = md.LastSignalSharedKeys or {}
    for i = #md.LastSignalSharedKeys, 1, -1 do
        if md.LastSignalSharedKeys[i].id == keyId then table.remove(md.LastSignalSharedKeys, i) end
    end
end

APPS.keys = { label = "Cl\195\169s", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Cl\195\169s", "+", function(w2)
        -- Copier les clés de voiture qu'on a sur soi.
        local data = w2.phone:getModData()
        data.keys = data.keys or {}
        local n = 0
        for _, k in ipairs(carKeys(w2.player)) do
            local known = false
            for _, e in ipairs(data.keys) do if e.id == k.id then known = true end end
            if not known then table.insert(data.keys, k) ; n = n + 1 end
        end
        w2:toast(n > 0 and (n .. " cl\195\169(s) copi\195\169e(s)") or "Aucune nouvelle cl\195\169 sur toi")
    end)
    local keys = Keys.list(p, win.phone)
    if #keys == 0 then
        U.note(win, st, pal, y + 10, "Aucune cl\195\169. Garde une cl\195\169 de voiture sur toi et touche + pour la copier dans le t\195\169l\195\169phone.", true)
        return
    end
    for _, k in ipairs(keys) do
        if y + 100 > U.bottom(st) then break end
        local v = vehicleFor(p, k.id)
        U.card(win, st, pal, y, 92)
        win:text(win:ellipsis(k.name, UIFont.Small, st.sw - 60), st.sx + 28, y + 8, pal.text, UIFont.Small)
        win:text(v and "Voiture \195\160 port\195\169e" or "Voiture hors de port\195\169e (6 m)", st.sx + 28, y + 26, pal.sub, UIFont.Small)
        local w = (st.sw - 56) / 3
        local labels = { { "Ouvrir", "open" }, { "Fermer", "lock" }, { "D\195\169marrer", "start" } }
        for i, l in ipairs(labels) do
            local x = st.sx + 28 + (i - 1) * w
            win:text(l[1], x + w / 2, y + 52, v and st.accent or pal.sub, UIFont.Small, "center")
            if v then
                win:zone(x, y + 46, w, 30, function(w2, act)
                    local car = vehicleFor(w2.player, k.id)
                    if not car then return end
                    if act == "start" then
                        LastSignal.send(w2.player, "hotwire", { vehicle = car:getId() })
                        w2:toast("D\195\169marrage sans cl\195\169 activ\195\169")
                    else
                        setLocks(w2.player, car, act == "lock")
                        w2:toast(act == "lock" and "Voiture ferm\195\169e" or "Voiture ouverte")
                    end
                end, l[2])
            end
        end
        win:text("Partager", st.sx + st.sw - 28, y + 8, st.accent, UIFont.Small, "right")
        win:zone(st.sx + st.sw - 100, y + 4, 80, 22, function(w2, key)
            LastSignal.askText(w2.player, "Partager la cl\195\169 avec (nom du joueur) :", "", function(to)
                LastSignal.send(w2.player, "keyShare", { to = to, keyId = key.id, name = key.name })
            end)
        end, k)
        win:text("Retirer", st.sx + st.sw - 28, y + 26, U.RED, UIFont.Small, "right")
        win:zone(st.sx + st.sw - 100, y + 24, 80, 20, function(w2, key)
            LastSignal.askText(w2.player, "Retirer la cl\195\169 \195\160 (nom du joueur) :", "", function(to)
                LastSignal.send(w2.player, "keyRevoke", { to = to, keyId = key.id, name = key.name })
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
        table.insert(rows, { title = n.text, sub = "Jour " .. n.day .. " \194\183 toucher pour effacer",
            fn = function(w2, index) table.remove(w2.phone:getModData().notes, index) end, arg = i })
    end
    U.list(win, st, pal, y, rows, "Aucune note. Touche + pour en \195\169crire une.")
end }

-- =====================================================================
-- Santé : un résumé de l'état du personnage.
-- =====================================================================
local function stat(player, newName, oldGetter)
    local stats = player:getStats()
    local v = CharacterStat and LastSignal.call(stats, "get", CharacterStat[newName])
    if v == nil then v = LastSignal.call(stats, oldGetter) end
    return v
end

local function pct(v, scale)
    if v == nil then return "-" end
    return math.floor(v * (scale or 100) + 0.5) .. " %"
end

APPS.health = { label = "Sant\195\169", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Sant\195\169")
    local health = LastSignal.call(LastSignal.call(p, "getBodyDamage"), "getOverallBodyHealth")
    local temp = LastSignal.call(p, "getTemperature")
    y = U.row(win, st, pal, y, "Sant\195\169 g\195\169n\195\169rale", nil, health and (math.floor(health) .. " %") or "-")
    y = U.row(win, st, pal, y, "Temp\195\169rature du corps", nil, temp and string.format("%.1f \194\176C", temp) or "-")
    y = U.row(win, st, pal, y, "Faim", nil, pct(stat(p, "HUNGER", "getHunger")))
    y = U.row(win, st, pal, y, "Soif", nil, pct(stat(p, "THIRST", "getThirst")))
    y = U.row(win, st, pal, y, "Fatigue", nil, pct(stat(p, "FATIGUE", "getFatigue")))
    y = U.row(win, st, pal, y, "Stress", nil, pct(stat(p, "STRESS", "getStress")))
    U.note(win, st, pal, y + 6, "Le t\195\169l\195\169phone estime ces valeurs. Mange, bois et dors r\195\169guli\195\168rement.")
end }

-- =====================================================================
-- Troc : petites annonces entre survivants (il faut du réseau).
-- =====================================================================
APPS.market = { label = "Troc", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Troc", "+", function(w2)
        if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de r\195\169seau") return end
        LastSignal.askText(w2.player, "Ton annonce (ex : \195\169change 2 conserves contre des piles) :", "", function(t)
            LastSignal.send(w2.player, "marketAdd", { text = t })
        end)
    end)
    if not U.needServer(win, st, pal, y) then return end
    local me = LastSignal.playerName(win.player)
    local rows = {}
    local market = W.data().market
    for i = #market, 1, -1 do
        local m = market[i]
        local mine = m.author == me
        table.insert(rows, { title = m.text, sub = m.author .. (mine and " \194\183 toucher pour retirer" or ""),
            fn = mine and function(w2, index) LastSignal.send(w2.player, "marketRemove", { index = index }) end or nil, arg = i })
    end
    U.list(win, st, pal, y, rows, "Aucune annonce. Touche + pour proposer un \195\169change.")
end }
