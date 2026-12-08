-- Last Signal : les relais de base, partout sur la carte.
-- Au premier lancement d'une partie, le serveur parcourt la liste de TOUS les bâtiments de la carte
-- (getWorld():getMetaGrid():getBuildings()) et crée un relais dans chaque local technique.
-- Les relais sont en panne au départ : il faut les réparer et les alimenter (voir GUIDE-TEST.md).
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_Server"

local W = LastSignal.World
local S = LastSignal.Server

-- Noms des pièces (dans les fichiers de la carte) qui deviennent des relais.
-- technical = local technique (armoires), controlroom = salle de contrôle,
-- jackiejayestudio = studio de la radio WKY (alertes et météo).
LastSignal.RELAY_ROOMS = {
    technical        = { kind = "minor",     label = "Local technique" },
    controlroom      = { kind = "minor",     label = "Salle de contr\195\180le" },
    jackiejayestudio = { kind = "broadcast", label = "Station de radio" },
}

-- Version de la recherche : l'augmenter refait la recherche dans les parties existantes.
local SCAN_VERSION = 1

-- Villes du comté (centres approximatifs) pour donner un nom lisible aux relais.
local TOWNS = {
    { "Muldraugh", 10650, 9800 }, { "West Point", 11800, 6900 }, { "Riverside", 6400, 5300 },
    { "Rosewood", 8100, 11650 }, { "March Ridge", 10100, 12700 }, { "Louisville", 12800, 2200 },
}

local function townName(x, y)
    local best, bestD = nil, 1500
    for _, t in ipairs(TOWNS) do
        local d = LastSignal.distance(x, y, t[2], t[3])
        if d < bestD then best, bestD = t[1], d end
    end
    return best
end

local function addRelay(x, y, z, def)
    if W.relayNear(x, y, 120) then return false end
    local town = townName(x, y)
    local id = W.relayId(x, y, z)
    W.data().relays[id] = { id = id, x = x, y = y, z = z or 0,
        name = def.label .. (town and (" (" .. town .. ")") or (" " .. math.floor(x) .. ", " .. math.floor(y))),
        kind = def.kind, radius = W.RADIUS[def.kind], repaired = false, powered = false, members = {}, log = {},
        auto = true }
    return true
end

-- Parcourt tous les bâtiments. Renvoie le nombre de relais créés.
function LastSignal.scanRelaySites(force)
    local d = W.data()
    if not force and (d.siteScan or 0) >= SCAN_VERSION then return 0 end
    local grid = getWorld() and getWorld():getMetaGrid()
    local buildings = grid and LastSignal.call(grid, "getBuildings")
    if not buildings then return 0 end
    local created, seen = 0, {}
    local ok, err = pcall(function()
        for i = 0, buildings:size() - 1 do
            local rooms = buildings:get(i):getRooms()
            local done = false
            for j = 0, rooms:size() - 1 do
                local r = rooms:get(j)
                local name = r:getName()
                if name then
                    local s = seen[name]
                    if not s then
                        s = { n = 0, x = r:getX(), y = r:getY() }
                        seen[name] = s
                    end
                    s.n = s.n + 1
                    local def = LastSignal.RELAY_ROOMS[name]
                    if def and not done then
                        local x = math.floor((r:getX() + r:getX2()) / 2)
                        local y = math.floor((r:getY() + r:getY2()) / 2)
                        if addRelay(x, y, r:getZ(), def) then created = created + 1 end
                        done = true -- un seul relais par bâtiment
                    end
                end
            end
        end
    end)
    if not ok then print("[LastSignal] recherche des relais : " .. tostring(err)) end
    d.siteScan = SCAN_VERSION
    if S and S.save then S.save() end
    print("[LastSignal] relais trouv\195\169s sur la carte : " .. created)

    -- En mode debug : la liste de toutes les sortes de pièces de la carte, dans Zomboid/Lua/
    -- (pour choisir d'autres pièces à transformer en relais).
    if getDebug and getDebug() and getFileWriter then
        local names = {}
        for name, s in pairs(seen) do table.insert(names, name) end
        table.sort(names)
        local f = getFileWriter("LastSignal_pieces.txt", true, false)
        if f then
            for _, name in ipairs(names) do
                local s = seen[name]
                f:write(name .. " ; " .. s.n .. " ; " .. s.x .. "," .. s.y .. "\n")
            end
            f:close()
        end
    end
    return created
end

-- Une fois la partie lancée (la carte est chargée), une seule fois par partie.
local function firstTick()
    Events.EveryOneMinute.Remove(firstTick)
    if isClient() then return end -- en multijoueur, c'est le serveur qui cherche
    LastSignal.scanRelaySites(false)
end
Events.EveryOneMinute.Add(firstTick)

-- Camions régie : déployer ou replier l'antenne (relais mobile, voir LastSignal_Vans.lua).
function S.H.vanRelay(player, args)
    local relays = W.data().relays
    if args.on then
        local r = relays[args.id]
        if not r then
            r = { id = args.id, kind = "mobile", name = "Camion r\195\169gie", members = {}, log = {} }
            relays[args.id] = r
        end
        r.x, r.y, r.z = args.x, args.y, args.z or 0
        r.radius = W.RADIUS.mobile
        r.repaired, r.powered = true, true
        -- Celui qui déploie l'antenne d'un camion sans responsable en devient responsable.
        if not r.owner then
            r.owner = LastSignal.playerName(player)
            r.members = r.members or {}
            r.members[r.owner] = true
        end
    elseif relays[args.id] then
        relays[args.id].powered = false
    end
    S.save()
end
