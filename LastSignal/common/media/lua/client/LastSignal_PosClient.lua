-- Last Signal : partage de position, côté joueur.
--   - la "vue" envoyée par le serveur (amis, épingles du groupe, mes partages) est gardée dans
--     le personnage : sans réseau, on garde la dernière position connue ;
--   - pendant un partage, le téléphone envoie sa position quand on bouge (Nokia : à 150 m près) ;
--   - zones d'alerte, caches des anciens messages (solo), montre connectée (flèche vers l'ami suivi).
require "ISUI/ISUIElement"
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_Pos"
require "LastSignal_SMS"

local P = LastSignal.Pos
local W = LastSignal.World
local SMS = LastSignal.SMS

-- =====================================================================
-- La vue (ce que le serveur me laisse voir)
-- =====================================================================
function P.view(player)
    player = player or getPlayer()
    local md = player:getModData()
    local v = md.LastSignalPosView
    if not v then
        v = { people = {}, pins = {}, mine = { shares = {}, hidden = {} } }
        md.LastSignalPosView = v
    end
    v.people = v.people or {}
    v.pins = v.pins or {}
    v.mine = v.mine or { shares = {}, hidden = {} }
    return v
end

function P.receiveView(player, view)
    local v = P.view(player)
    if view.people then v.people = view.people ; v.h = view.h end
    if view.pins then v.pins = view.pins end
    if view.mine then v.mine = view.mine end
    P.lastAsk = getTimestampMs()
end

-- Redemander la vue au serveur (au plus toutes les 5 secondes).
function P.refresh(player, force)
    local now = getTimestampMs()
    if not force and P.lastAsk and now - P.lastAsk < 5000 then return end
    P.lastAsk = now
    LastSignal.send(player, "posView", {})
end

function P.person(player, name)
    for _, pr in ipairs(P.view(player).people) do
        if pr.name == name then return pr end
    end
    return nil
end

-- L'ami qui partage avec ce numéro (pour les bulles "en direct" d'une conversation).
function P.personByNumber(player, number)
    if not number then return nil end
    for _, pr in ipairs(P.view(player).people) do
        if pr.number == number then return pr end
    end
    return nil
end

-- Le nom à afficher : celui du contact si on a son numéro, sinon le nom du joueur.
function P.label(player, pr)
    if pr.number then
        local shown = SMS.displayName(player, pr.number)
        if shown and shown ~= pr.number then return shown end
    end
    return pr.name
end

-- Éteint, ou plus de nouvelles depuis 30 minutes : l'ami est grisé.
function P.isStale(pr)
    return pr.off == true or (LastSignal.hours() - (pr.h or 0)) > P.STALE_HOURS
end

-- "350 m NE", "≈ 350 m NE" (Nokia).
function P.whereText(player, x, y, approx)
    local d = LastSignal.distance(player:getX(), player:getY(), x, y)
    local s = (approx and "env. " or "") .. LastSignal.distanceText(d)
    if d >= 2 then s = s .. " " .. LastSignal.direction(player:getX(), player:getY(), x, y) end
    return s
end

-- Le nom de la rue la plus proche (si le plan des rues est prêt), sinon les coordonnées.
function P.placeText(x, y)
    local G = LastSignal.RouteGraph
    if G and G.streetAt then
        local street = G.streetAt(x, y)
        if street and street ~= "" then return street end
    end
    return math.floor(x) .. ", " .. math.floor(y)
end

-- Mes partages encore valables (vue du serveur).
function P.myShares(player)
    local list = {}
    for _, s in ipairs(P.view(player).mine.shares or {}) do
        if P.active(s.untilH) then table.insert(list, s) end
    end
    return list
end

function P.shareWith(player, key)
    for _, s in ipairs(P.myShares(player)) do
        if s.key == key then return s end
    end
    return nil
end

function P.isSharing(player)
    local m = P.view(player).mine
    if m.ghostAll then return false end
    if m.sosUntil and P.active(m.sosUntil) then return true end
    return #P.myShares(player) > 0
end

-- =====================================================================
-- Actions (envoyées au serveur)
-- =====================================================================
-- Le téléphone qui partage : celui dont l'écran est ouvert, sinon le premier allumé.
function P.phone(player)
    local w = LastSignal.window
    if w and w.player == player and w.phone and LastSignal.getBattery(w.phone) > 0 and not w.phone:getModData().off then return w.phone end
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        if LastSignal.getBattery(phone) > 0 and not phone:getModData().off and LastSignal.phoneWorks(phone) then return phone end
    end
    return nil
end

-- Un Nokia n'a pas de GPS : sa position est approximative.
function P.isApprox(phone)
    local info = phone and LastSignal.getModel(phone)
    return info ~= nil and info.model == "nokia"
end

-- Envoyer une position par SMS. pos = { x, y, name }. Renvoie ok, raison.
function P.sendPos(player, to, pos, text)
    if not LastSignal.isNumber(to) then return false, "Num\195\169ro invalide" end
    local phone = SMS.activePhone(player)
    local p = { x = math.floor(pos.x), y = math.floor(pos.y), name = pos.name }
    if pos.mine and P.isApprox(phone) then
        p.x, p.y = P.snap(p.x, p.y)
        p.approx = P.APPROX
    end
    return SMS.send(player, to, text or ("Position : " .. tostring(pos.name or P.placeText(p.x, p.y))), p)
end

function P.sendMyPos(player, to)
    return P.sendPos(player, to, { x = player:getX(), y = player:getY(), name = "Ma position", mine = true }, "Ma position")
end

-- Partager en direct avec un numéro (mode = "hour", "morning", "always", "stop").
function P.share(player, to, mode)
    if not LastSignal.isNumber(to) then return false, "Num\195\169ro invalide" end
    if mode ~= "stop" and not LastSignal.isNetworkUp(player) then return false, "Pas de r\195\169seau" end
    local phone = SMS.activePhone(player)
    local from = phone and LastSignal.phoneNumber(phone, player)
    if mode ~= "stop" and not from then return false, "Pas de carte SIM" end
    LastSignal.send(player, "posShare", { to = to, mode = mode, from = from, approx = P.isApprox(phone) })
    if mode ~= "stop" and phone then
        SMS.add(player, to, "Je partage ma position en direct (" .. P.untilText(P.untilFor(mode)) .. ").", true, phone,
            { x = math.floor(player:getX()), y = math.floor(player:getY()), name = "Ma position", live = true })
    end
    return true
end

function P.shareGroup(player, group, on)
    if on and not LastSignal.isNetworkUp(player) then return false, "Pas de r\195\169seau" end
    LastSignal.send(player, "posShare", { group = group, mode = on and "always" or "stop", approx = P.isApprox(P.phone(player)) })
    return true
end

function P.sos(player, text)
    if not LastSignal.isNetworkUp(player) then return false, "Pas de r\195\169seau" end
    LastSignal.send(player, "posSos", { text = text, approx = P.isApprox(P.phone(player)) })
    return true
end

-- =====================================================================
-- Le téléphone envoie sa position pendant un partage
-- =====================================================================
local sent = {}

function P.tick()
    local p = getPlayer()
    if not p or p:isDead() then return end
    if not P.isSharing(p) then sent.off = nil return end
    local phone = P.phone(p)
    local sim = phone and LastSignal.Sim.get(phone)
    if not phone or not sim or LastSignal.Sim.problem(sim) then
        -- Téléphone éteint, vide, sans SIM : une seule fois, pour que les amis le voient grisé.
        if not sent.off then
            LastSignal.send(p, "posUpdate", { off = true })
            sent.off = true
        end
        return
    end
    sent.off = nil
    if not LastSignal.isNetworkUp(p) then return end
    local moved = not sent.x or LastSignal.distance(sent.x, sent.y, p:getX(), p:getY()) >= 8
    local due = LastSignal.hours() - (sent.h or 0) >= 10 / 60
    if moved or due then
        sent.x, sent.y, sent.h = p:getX(), p:getY(), LastSignal.hours()
        LastSignal.send(p, "posUpdate", { approx = P.isApprox(phone) })
    end
end
Events.EveryOneMinute.Add(P.tick)

-- Toutes les 10 minutes : on redemande la vue (pour rattraper ce qu'on a manqué sans réseau).
Events.EveryTenMinutes.Add(function()
    local p = getPlayer()
    if p and LastSignal.hasChargedPhone(p) and LastSignal.isNetworkUp(p) then P.refresh(p, true) end
end)

local function onServerCommand(module, command, args)
    if module ~= "LastSignal" or command ~= "posView" then return end
    local p = getPlayer()
    if p then P.receiveView(p, args) end
end
Events.OnServerCommand.Add(onServerCommand)

-- =====================================================================
-- Zones d'alerte : prévenu quand un ami entre ou sort (base, point de rendez-vous...)
-- =====================================================================
function P.zones(player)
    local md = player:getModData()
    md.LastSignalZones = md.LastSignalZones or {}
    return md.LastSignalZones
end

function P.syncZones(player)
    local list = {}
    for _, z in ipairs(P.zones(player)) do
        table.insert(list, { id = z.id, name = z.name, x = z.x, y = z.y, r = z.r })
    end
    LastSignal.send(player, "posZones", { zones = list })
end

function P.addZone(player, name, x, y, r)
    local zones = P.zones(player)
    if #zones >= P.ZONES_MAX then return false, "10 zones au maximum" end
    local md = player:getModData()
    md.LastSignalZoneId = (md.LastSignalZoneId or 0) + 1
    table.insert(zones, { id = "z" .. md.LastSignalZoneId, name = name, x = math.floor(x), y = math.floor(y), r = r or P.ZONE_RADIUS })
    P.syncZones(player)
    return true
end

function P.removeZone(player, id)
    local zones = P.zones(player)
    for i = #zones, 1, -1 do
        if zones[i].id == id then table.remove(zones, i) end
    end
    P.syncZones(player)
end

-- =====================================================================
-- Ami suivi sur la montre connectée
-- =====================================================================
function P.followed(player)
    return player:getModData().LastSignalFollow
end

function P.setFollow(player, name)
    player:getModData().LastSignalFollow = name
    if P.updateWatch then P.updateWatch() end
end

-- =====================================================================
-- Solo : les anciens messages des téléphones trouvés indiquent parfois une cache
-- =====================================================================
P.CACHE_MESSAGES = {
    { from = "Papa", text = "J'ai cach\195\169 un sac de provisions ici, au rez-de-chauss\195\169e. Prends-le si je ne reviens pas." },
    { from = "Kev", text = "Notre planque, c'est ici. Il reste de l'eau et des conserves. Ne dis rien \195\160 personne." },
    { from = "Grand-m\195\168re", text = "Mon ch\195\169ri, j'ai laiss\195\169 un sac pour toi dans la maison. Viens le chercher d\195\168s que tu peux." },
}

P.CACHE_LOOT = { "Base.WaterBottleFull", "Base.TinnedBeans", "Base.CannedCorn", "Base.TunaTin", "Base.Bandage",
                 "Base.Bandage", "Base.Pills", "Base.Matches", "Base.Battery", "Base.CannedChili" }

function P.caches(player)
    local md = player:getModData()
    md.LastSignalCaches = md.LastSignalCaches or {}
    return md.LastSignalCaches
end

-- Un endroit pour la cache : une pièce au rez-de-chaussée d'un bâtiment, entre 120 et 700 m.
function P.cacheSpot(player)
    local px, py = player:getX(), player:getY()
    local grid = getWorld() and getWorld():getMetaGrid()
    local buildings = grid and LastSignal.call(grid, "getBuildings")
    local spots = {}
    local n = buildings and (LastSignal.call(buildings, "size") or 0) or 0
    for i = 0, n - 1 do
        local def = buildings:get(i)
        local rooms = def and LastSignal.call(def, "getRooms")
        local count = rooms and (LastSignal.call(rooms, "size") or 0) or 0
        for j = 0, count - 1 do
            local r = rooms:get(j)
            if (LastSignal.call(r, "getZ") or 0) == 0 then
                local x = math.floor((r:getX() + r:getX2()) / 2)
                local y = math.floor((r:getY() + r:getY2()) / 2)
                local d = LastSignal.distance(px, py, x, y)
                if d >= 120 and d <= 700 then table.insert(spots, { x = x, y = y }) end
                break
            end
        end
        if #spots >= 200 then break end
    end
    if #spots > 0 then return spots[ZombRand(#spots) + 1] end
    -- Pas de plan des bâtiments : un endroit au hasard, 300 m plus loin.
    local a = ZombRand(8) * math.pi / 4
    return { x = math.floor(px + math.cos(a) * 300), y = math.floor(py + math.sin(a) * 300) }
end

-- Appelé au premier allumage d'un téléphone trouvé (LastSignal_Items2.lua), en solo.
function P.addStoryCache(player, phone)
    local m = P.CACHE_MESSAGES[ZombRand(#P.CACHE_MESSAGES) + 1]
    local spot = P.cacheSpot(player)
    local caches = P.caches(player)
    table.insert(caches, { x = spot.x, y = spot.y, from = m.from })
    SMS.add(player, m.from, m.text, false, phone, { x = spot.x, y = spot.y, name = "Cache de " .. m.from })
end

local function newItem(fullType)
    if instanceItem then
        local ok, it = pcall(instanceItem, fullType)
        if ok and it then return it end
    end
    if InventoryItemFactory and InventoryItemFactory.CreateItem then
        local ok, it = pcall(InventoryItemFactory.CreateItem, fullType)
        if ok and it then return it end
    end
    return nil
end

-- Arrivé à moins de 5 m de la cache : le sac apparaît par terre.
function P.checkCaches()
    local p = getPlayer()
    if not p then return end
    local caches = p:getModData().LastSignalCaches
    if not caches then return end
    for _, c in ipairs(caches) do
        if not c.found and p:getZ() < 1 and LastSignal.distance(p:getX(), p:getY(), c.x, c.y) <= 5 then
            local sq = getCell():getGridSquare(c.x, c.y, 0) or p:getCurrentSquare()
            local bag = newItem("Base.Bag_DuffelBag")
            local inv = bag and LastSignal.call(bag, "getItemContainer")
            if bag and sq then
                c.found = true
                for i = 1, 5 + ZombRand(3) do
                    local ft = P.CACHE_LOOT[ZombRand(#P.CACHE_LOOT) + 1]
                    if inv then pcall(function() inv:AddItem(ft) end) end
                end
                pcall(function() sq:AddWorldInventoryItem(bag, 0.5, 0.5, 0) end)
                LastSignal.notify(p, "Tu as trouv\195\169 la cache de " .. tostring(c.from) .. " !")
            end
        end
    end
end
Events.EveryOneMinute.Add(P.checkCaches)

-- =====================================================================
-- Montre connectée : flèche et distance vers l'ami suivi (en bas à droite de l'écran)
-- =====================================================================
LS_WatchHud = ISUIElement:derive("LS_WatchHud")

local ARROWS = { E = "nav_E", SE = "nav_SE", S = "nav_S", SO = "nav_SO", O = "nav_O", NO = "nav_NO", N = "nav_N", NE = "nav_NE" }
-- Sur l'écran du jeu (vue isométrique), le nord de la carte est en haut à droite :
-- on tourne la flèche d'un huitième de tour pour qu'elle montre la bonne direction à l'écran.
local SCREEN_TURN = { E = "SE", SE = "S", S = "SO", SO = "O", O = "NO", NO = "N", N = "NE", NE = "E" }

function LS_WatchHud:new(x, y)
    local o = ISUIElement.new(self, x, y, 120, 128)
    o.anchorLeft, o.anchorTop = false, false
    return o
end

function LS_WatchHud:onMouseDown() return false end
function LS_WatchHud:onMouseUp() return false end

function LS_WatchHud:prerender()
    local p = getPlayer()
    local name = p and P.followed(p)
    local pr = name and P.person(p, name)
    if not pr or not LastSignal.wearsSmartWatch or not LastSignal.wearsSmartWatch(p) then return end
    local dark = { r = 0.06, g = 0.07, b = 0.08 }
    local tex = LastSignal.tex("map_btn")
    if tex then self:drawTextureScaled(tex, 0, 0, 120, 120, 0.92, dark.r, dark.g, dark.b)
    else self:drawRect(0, 0, 120, 120, 0.85, dark.r, dark.g, dark.b) end
    local stale = P.isStale(pr)
    local col = pr.sos and { r = 1, g = 0.3, b = 0.25 } or (stale and { r = 0.6, g = 0.6, b = 0.6 } or { r = 0.35, g = 0.95, b = 0.5 })
    local d = LastSignal.distance(p:getX(), p:getY(), pr.x, pr.y)
    if d >= 3 then
        local dir = LastSignal.direction(p:getX(), p:getY(), pr.x, pr.y)
        local arrow = LastSignal.tex(ARROWS[SCREEN_TURN[dir] or dir] or "nav_N")
        if arrow then self:drawTextureScaled(arrow, 38, 16, 44, 44, 1, col.r, col.g, col.b) end
    else
        self:drawTextCentre("Ici", 60, 28, col.r, col.g, col.b, 1, UIFont.Medium)
    end
    self:drawTextCentre(LastSignal.distanceText(d), 60, 64, 1, 1, 1, 1, UIFont.Small)
    local label = P.label(p, pr)
    if #label > 14 then label = string.sub(label, 1, 13) .. "." end
    self:drawTextCentre(label, 60, 82, col.r, col.g, col.b, 1, UIFont.Small)
end

function LS_WatchHud:render() end

-- Montre portée + ami suivi : la petite fenêtre est visible.
function P.updateWatch()
    local p = getPlayer()
    if not p then return end
    local want = P.followed(p) ~= nil and LastSignal.wearsSmartWatch ~= nil and LastSignal.wearsSmartWatch(p)
    if want and not P.watch then
        local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
        P.watch = LS_WatchHud:new(sw - 150, sh - 250)
        P.watch:initialise()
        P.watch:addToUIManager()
    elseif not want and P.watch then
        P.watch:setVisible(false)
        P.watch:removeFromUIManager()
        P.watch = nil
    end
end
Events.EveryOneMinute.Add(P.updateWatch)
