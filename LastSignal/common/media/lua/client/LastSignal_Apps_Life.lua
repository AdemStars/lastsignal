-- Last Signal : les apps de la vie de tous les jours (lot 7).
--   Jeux (Serpent), Maison (capteurs + lumières), Clés (voiture), Notes, Santé, Troc.
require "LastSignal_UI_Smartphone"
require "LastSignal_World"
require "LastSignal_CarBox"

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
    local subs = { blocks = "Compl\195\168te des lignes", breakout = "Casse toutes les briques", solitaire = "Une patience rapide", pinball = "Garde la bille en jeu" }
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

-- Ouvrir / fermer : c'est le serveur qui verrouille les portes (marche aussi en multijoueur).
local function setLocks(player, v, lock)
    LastSignal.send(player, "carLock", { vehicle = v:getId(), lock = lock })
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

-- Action d'un bouton de la carte "clé".
local function keyAction(w2, a)
    local p, k = w2.player, a.key
    local B = LastSignal.CarBox
    local car = B.vehicleFor(p, k.id)
    if a.act == "find" then
        local pos = car and { x = car:getX(), y = car:getY() } or B.lastPosition(p, k.id)
        if not pos then w2:toast("Position inconnue") return end
        if LastSignal.Route then
            LastSignal.Route.setNav(p, { name = k.name, x = pos.x, y = pos.y })
            w2:toast("Itin\195\169raire vers la voiture dans Route")
        end
        return
    end
    if not car then w2:toast("Voiture hors de port\195\169e (" .. B.REMOTE .. " m)") return end
    if not B.has(car) then w2:toast("Pas de bo\195\174tier connect\195\169 dans cette voiture") return end
    if a.act == "start" then
        if LastSignal.call(p, "getVehicle") ~= car or not car:isDriver(p) then
            w2:toast("Assieds-toi au volant pour d\195\169marrer")
            return
        end
        LastSignal.send(p, "carStart", { vehicle = car:getId(), stop = car:isEngineRunning() })
    else
        setLocks(p, car, a.act == "lock")
        w2:toast(a.act == "lock" and "Voiture ferm\195\169e" or "Voiture ouverte")
        getSoundManager():playUISound("UIToggleTickBox")
    end
end

APPS.keys = { label = "Cl\195\169s", draw = function(win, st, pal)
    local p = win.player
    local B = LastSignal.CarBox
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
        U.note(win, st, pal, y + 10, "Aucune cl\195\169. Garde une cl\195\169 de voiture sur toi et touche + pour la copier dans le t\195\169l\195\169phone. Il faut aussi un bo\195\174tier connect\195\169 install\195\169 dans la voiture.", true)
        return
    end
    if win.scroll > #keys - 1 then win.scroll = math.max(0, #keys - 1) end
    for i = win.scroll + 1, #keys do
        local k = keys[i]
        if y + 112 > U.bottom(st) then
            win:text("molette : voir la suite", st.sx + st.sw / 2, U.bottom(st) - 4, pal.sub, UIFont.Small, "center")
            break
        end
        local v, d = B.vehicleFor(p, k.id)
        local boxed = v and B.has(v)
        local status
        if v and not boxed then status = "Pas de bo\195\174tier connect\195\169"
        elseif v then
            status = (v:isEngineRunning() and "Moteur allum\195\169" or "\195\128 " .. math.floor(d) .. " m")
        else
            local pos = B.lastPosition(p, k.id)
            status = pos and ("Vue \195\160 " .. LastSignal.distanceText(LastSignal.distance(p:getX(), p:getY(), pos.x, pos.y)) .. " " .. LastSignal.direction(p:getX(), p:getY(), pos.x, pos.y))
                or "Hors de port\195\169e (" .. B.REMOTE .. " m)"
        end
        U.card(win, st, pal, y, 104)
        win:text(win:ellipsis(k.name, UIFont.Small, st.sw - 140), st.sx + 28, y + 8, pal.text, UIFont.Small)
        win:text(win:ellipsis(status, UIFont.Small, st.sw - 60), st.sx + 28, y + 26, boxed and pal.sub or (v and U.RED or pal.sub), UIFont.Small)
        local running = boxed and v:isEngineRunning()
        local labels = { { "Ouvrir", "open" }, { "Fermer", "lock" }, { running and "Couper" or "D\195\169marrer", "start" }, { "Trouver", "find" } }
        local w = (st.sw - 56) / #labels
        for j, l in ipairs(labels) do
            local x = st.sx + 28 + (j - 1) * w
            local on = boxed or l[2] == "find"
            win:rect(x + 3, y + 50, w - 6, 30, on and st.accent or pal.sub, 0.15)
            win:text(l[1], x + w / 2, y + 57, on and st.accent or pal.sub, UIFont.Small, "center")
            win:zone(x, y + 48, w, 34, keyAction, { key = k, act = l[2] })
        end
        win:text("Partager", st.sx + st.sw - 28, y + 8, st.accent, UIFont.Small, "right")
        win:zone(st.sx + st.sw - 100, y + 4, 80, 20, function(w2, key)
            w2:askText("Partager la cl\195\169 avec (nom du joueur) :", "", function(to)
                LastSignal.send(w2.player, "keyShare", { to = to, keyId = key.id, name = key.name })
            end)
        end, k)
        win:text("Retirer", st.sx + st.sw - 28, y + 86, U.RED, UIFont.Small, "right")
        win:zone(st.sx + st.sw - 100, y + 84, 80, 20, function(w2, key)
            w2:askText("Retirer la cl\195\169 \195\160 (nom du joueur) :", "", function(to)
                LastSignal.send(w2.player, "keyRevoke", { to = to, keyId = key.id, name = key.name })
            end)
        end, k)
        y = y + 110
    end
end }

-- =====================================================================
-- Notes (dictaphone) : petits textes gardés dans le téléphone.
-- =====================================================================
APPS.notes = { label = "Notes", draw = function(win, st, pal)
    local data = win.phone:getModData()
    data.notes = data.notes or {}
    local y = U.header(win, st, pal, "Notes", "+", function(w2)
        w2:askText("Nouvelle note :", "", function(t)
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
    local key = nil
    if CharacterStat then pcall(function() key = CharacterStat[newName] end) end
    local v = key ~= nil and LastSignal.call(stats, "get", key) or nil
    if v == nil then v = LastSignal.call(stats, oldGetter) end
    return v
end

local function pct(v, scale)
    if v == nil then return "-" end
    return math.floor(v * (scale or 100) + 0.5) .. " %"
end

-- Les valeurs du jeu sont entre 0 et 1, ou entre 0 et 100 selon la version : on ramène à 0..1.
local function unit(v)
    if v == nil then return nil end
    if v > 1 then v = v / 100 end
    return math.max(0, math.min(1, v))
end

-- La montre connectée est-elle portée au poignet ?
function LastSignal.wearsSmartWatch(player)
    local worn = LastSignal.call(player, "getWornItems")
    if not worn then return false end
    for i = 0, worn:size() - 1 do
        local it = LastSignal.call(worn:get(i), "getItem")
        if it and string.find(it:getFullType(), "LastSignal.SmartWatch", 1, true) then return true end
    end
    return false
end

-- Podomètre : le téléphone compte les pas (1 case = 1 m, un pas = 0,7 m). Pas en voiture.
local function steps(player)
    local md = player:getModData()
    local day = LastSignal.survivalDays()
    local s = md.LastSignalSteps
    if not s or s.day ~= day then
        s = { day = day, dist = 0, lx = s and s.lx, ly = s and s.ly, yesterday = s and s.dist or 0 }
        md.LastSignalSteps = s
    end
    return s
end

local function countSteps()
    local p = getPlayer()
    if not p or p:isDead() then return end
    local s = steps(p)
    local x, y = p:getX(), p:getY()
    if s.lx and not LastSignal.call(p, "getVehicle") then
        local d = LastSignal.distance(x, y, s.lx, s.ly)
        if d < 150 then s.dist = s.dist + d end
    end
    s.lx, s.ly = x, y
end
Events.EveryOneMinute.Add(countSteps)

-- Une ligne avec une barre colorée (vert = bien, rouge = mauvais).
local function barRow(win, st, pal, y, label, value, good)
    U.card(win, st, pal, y, 44)
    win:text(label, st.sx + 28, y + 6, pal.text, UIFont.Small)
    local txt = value and (math.floor(value * 100 + 0.5) .. " %") or "-"
    win:text(txt, st.sx + st.sw - 28, y + 6, pal.sub, UIFont.Small, "right")
    local bx, bw = st.sx + 28, st.sw - 56
    win:rect(bx, y + 28, bw, 6, pal.sub, 0.25)
    if value then
        local bad = good and (1 - value) or value
        local col = U.c(0.2 + 0.75 * bad, 0.78 - 0.55 * bad, 0.35 - 0.15 * bad)
        win:rect(bx, y + 28, math.max(3, bw * value), 6, col)
    end
    return y + 50
end

-- Blessures visibles : saignements, morsures, griffures, fractures, brûlures.
local function injuries(player)
    local bd = LastSignal.call(player, "getBodyDamage")
    local parts = LastSignal.call(bd, "getBodyParts")
    local n = { bleed = 0, wound = 0, fracture = 0 }
    if not parts then return n end
    for i = 0, parts:size() - 1 do
        local bp = parts:get(i)
        if LastSignal.call(bp, "bleeding") then n.bleed = n.bleed + 1 end
        if LastSignal.call(bp, "scratched") or LastSignal.call(bp, "deepWounded") or LastSignal.call(bp, "bitten")
            or LastSignal.call(bp, "isCut") or (LastSignal.call(bp, "getBurnTime") or 0) > 0 then n.wound = n.wound + 1 end
        if (LastSignal.call(bp, "getFractureTime") or 0) > 0 then n.fracture = n.fracture + 1 end
    end
    return n
end

APPS.health = { label = "Sant\195\169", draw = function(win, st, pal)
    local p = win.player
    local y = U.header(win, st, pal, "Sant\195\169")
    -- Podomètre : le téléphone seul sait compter les pas.
    local s = steps(p)
    local n = math.floor(s.dist / 0.7)
    U.card(win, st, pal, y, 62)
    win:text("Pas aujourd'hui", st.sx + 28, y + 8, pal.sub, UIFont.Small)
    win:text(tostring(n), st.sx + 28, y + 26, pal.text, UIFont.Large)
    win:text(LastSignal.distanceText(s.dist), st.sx + st.sw - 28, y + 8, pal.sub, UIFont.Small, "right")
    win:text("Hier : " .. math.floor((s.yesterday or 0) / 0.7), st.sx + st.sw - 28, y + 32, pal.sub, UIFont.Small, "right")
    y = y + 70

    if not LastSignal.wearsSmartWatch(p) then
        U.card(win, st, pal, y, 120)
        win:text("Montre connect\195\169e", st.sx + 28, y + 10, pal.text, UIFont.Medium)
        local ny = y + 36
        for _, l in ipairs(win:wrap("Porte une montre connect\195\169e au poignet pour voir ton coeur, ta temp\195\169rature, ta faim, ta soif, ta fatigue, ton stress et tes blessures.", UIFont.Small, st.sw - 60)) do
            win:text(l, st.sx + 28, ny, pal.sub, UIFont.Small)
            ny = ny + 17
        end
        return
    end

    -- Avec la montre : tout le reste.
    local bd = LastSignal.call(p, "getBodyDamage")
    local health = unit(LastSignal.call(bd, "getOverallBodyHealth"))
    local temp = LastSignal.call(p, "getTemperature")
    local panic = unit(stat(p, "PANIC", "getPanic")) or 0
    local endurance = unit(stat(p, "ENDURANCE", "getEndurance")) or 1
    local bpm = math.floor(62 + panic * 70 + (1 - endurance) * 55 + 0.5)
    local half = (st.sw - 36) / 2
    -- Deux cases : cœur et température.
    U.card(win, st, pal, y, 58)
    win:text("Coeur", st.sx + 28, y + 6, pal.sub, UIFont.Small)
    win:text(bpm .. " bpm", st.sx + 28, y + 24, bpm > 110 and U.RED or pal.text, UIFont.Medium)
    win:text("Temp\195\169rature", st.sx + 28 + half, y + 6, pal.sub, UIFont.Small)
    local tcol = temp and (temp > 38 or temp < 35.5) and U.RED or pal.text
    win:text(temp and string.format("%.1f \194\176C", temp) or "-", st.sx + 28 + half, y + 24, tcol, UIFont.Medium)
    y = y + 64
    y = barRow(win, st, pal, y, "Sant\195\169 g\195\169n\195\169rale", health, true)
    if y + 50 > U.bottom(st) then return end
    y = barRow(win, st, pal, y, "Faim", unit(stat(p, "HUNGER", "getHunger")), false)
    if y + 50 > U.bottom(st) then return end
    y = barRow(win, st, pal, y, "Soif", unit(stat(p, "THIRST", "getThirst")), false)
    if y + 50 > U.bottom(st) then return end
    y = barRow(win, st, pal, y, "Fatigue", unit(stat(p, "FATIGUE", "getFatigue")), false)
    if y + 50 > U.bottom(st) then return end
    y = barRow(win, st, pal, y, "Stress", unit(stat(p, "STRESS", "getStress")), false)
    if y + 40 > U.bottom(st) then return end
    local inj = injuries(p)
    local parts = {}
    if inj.bleed > 0 then table.insert(parts, inj.bleed .. " saignement(s)") end
    if inj.wound > 0 then table.insert(parts, inj.wound .. " blessure(s)") end
    if inj.fracture > 0 then table.insert(parts, inj.fracture .. " fracture(s)") end
    local txt = #parts > 0 and table.concat(parts, ", ") or "Aucune blessure"
    U.row(win, st, pal, y, "Blessures", nil, txt)
end }

-- =====================================================================
-- Troc : petites annonces entre survivants (il faut du réseau).
-- =====================================================================
APPS.market = { label = "Troc", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Troc", "+", function(w2)
        if not LastSignal.isNetworkUp(w2.player) then w2:toast("Pas de r\195\169seau") return end
        w2:askText("Ton annonce (ex : \195\169change 2 conserves contre des piles) :", "", function(t)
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
