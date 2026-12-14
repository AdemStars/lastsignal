-- Last Signal : les appareils deviennent de vrais objets posés dans le monde.
-- Serveur de données, antenne en kit, parabole, pont radio, brouilleur fixe, relais privé, caméra.
--   1. Clic droit sur l'objet dans l'inventaire > « Poser : ... » : un fantôme de l'objet suit la souris
--      (R pour le tourner, clic gauche pour le poser, clic droit ou Échap pour annuler).
--   2. Le personnage va sur place et l'installe : un objet du jeu apparaît sur la case.
--   3. Clic droit sur l'objet posé > « Ramasser » : il revient dans l'inventaire.
-- Les dessins sont ceux des meubles du jeu de base : le mod cherche au lancement, dans toutes les tuiles
-- du jeu, celles dont le nom ressemble à l'appareil (serveur, antenne, parabole, radio...).
-- La liste trouvée est écrite dans Zomboid\Lua\LastSignal_tuiles.txt.
-- (ISBuildingObject est rangé dans le dossier "server" en Build 42 : il n'existe pas encore quand
--  ce fichier client se charge. Le fantôme est donc créé au début de la partie, voir P.cursorClass.)
require "TimedActions/LS_Action"
require "LastSignal_Config"
require "LastSignal_World"

LastSignal.Place = LastSignal.Place or {}
local P = LastSignal.Place
local W = LastSignal.World

-- ---------- Les appareils posables ----------
-- keywords : ce que l'on cherche dans le nom des tuiles du jeu, du meilleur au moins bon.
P.KINDS = {
    server = { item = "LastSignal.DataServer", name = "Serveur de donn\195\169es", time = 500, xp = 10,
        keywords = { "server", "mainframe", "computer" } },
    antenna = { item = "LastSignal.AntennaKit", name = "Antenne", time = 1500, xp = 40, outside = true,
        keywords = { "antenna", "radio tower", "aerial", "satellite", "ham radio" } },
    satellite = { item = "LastSignal.SatelliteDish", name = "Parabole", time = 1500, xp = 40, outside = true,
        keywords = { "satellite", "dish", "antenna" } },
    bridge = { item = "LastSignal.RadioBridge", name = "Pont radio", time = 500, xp = 10,
        keywords = { "ham radio", "military radio", "radio" } },
    jammer = { item = "LastSignal.JammerStation", name = "Brouilleur fixe", time = 500, xp = 10,
        keywords = { "military radio", "ham radio", "radio" } },
    private = { item = "LastSignal.PrivateRelay", name = "Relais priv\195\169", time = 300, xp = 5,
        keywords = { "modem", "router", "ham radio", "radio" } },
    camera = { item = "LastSignal.SecurityCamera", name = "Cam\195\169ra", time = 500, xp = 10,
        keywords = { "security camera", "camera", "cctv" } },
}
P.BY_ITEM = {}
for kind, def in pairs(P.KINDS) do P.BY_ITEM[def.item] = kind end

-- Mots qui écartent une tuile (objet cassé, affiche, carton...).
local BAD = { "broken", "destroyed", "poster", "sign", "box", "toy", "painting", "book" }

-- ---------- Chercher les dessins dans les tuiles du jeu ----------
local function lower(s) return s and string.lower(tostring(s)) or "" end

local function matchesAny(text)
    for _, def in pairs(P.KINDS) do
        for _, k in ipairs(def.keywords) do
            if string.find(text, k, 1, true) then return true end
        end
    end
    return false
end

-- Parcourt une seule fois toutes les tuiles du jeu et garde celles qui ressemblent à un appareil.
function P.scan()
    if P.index then return P.index end
    P.index = {}
    local ok, err = pcall(function()
        local world = getWorld()
        local sets = world:getAllTilesName()
        for i = 0, sets:size() - 1 do
            local tiles = world:getAllTiles(sets:get(i))
            for j = 0, tiles:size() - 1 do
                local name = tiles:get(j)
                local sprite = getSprite(name)
                local props = sprite and sprite:getProperties()
                local custom = props and props:get("CustomName")
                if custom then
                    local group = props:get("GroupName")
                    local text = lower(group) .. " " .. lower(custom)
                    if matchesAny(text) then
                        table.insert(P.index, { name = name, custom = custom, group = group or "", text = text,
                            facing = props:get("Facing"), grid = props:get("SpriteGridPos") })
                    end
                end
            end
        end
    end)
    if not ok then print("[LastSignal] Recherche des tuiles impossible : " .. tostring(err)) end
    -- Rapport pour améliorer le choix des dessins.
    pcall(function()
        local f = getFileWriter("LastSignal_tuiles.txt", true, false)
        f:write("tuile ; groupe ; nom ; orientation ; morceau\r\n")
        for _, e in ipairs(P.index) do
            f:write(e.name .. " ; " .. e.group .. " ; " .. e.custom .. " ; " .. tostring(e.facing) .. " ; " .. tostring(e.grid) .. "\r\n")
        end
        f:close()
    end)
    return P.index
end

local function isBad(text)
    for _, b in ipairs(BAD) do
        if string.find(text, b, 1, true) then return true end
    end
    return false
end

-- Dessins choisis à la main dans la liste LastSignal_tuiles.txt (tuiles du jeu de base, une seule case).
-- S'il en manque un (autre version du jeu), on revient à la recherche par mots-clés.
P.PRESET = {
    server    = { W = "DylansElectronics01_62", N = "DylansElectronics01_63", E = "DylansElectronics01_62", S = "DylansElectronics01_63", label = "Servers" },
    satellite = { W = "appliances_com_01_21", N = "appliances_com_01_20", E = "appliances_com_01_21", S = "appliances_com_01_20", label = "Satellite Dish" },
    antenna   = { W = "DylansRandomFurniture03_15", N = "DylansRandomFurniture03_14", E = "DylansRandomFurniture03_12", S = "DylansRandomFurniture03_13", label = "Army Radio" },
    bridge    = { W = "appliances_com_01_11", N = "appliances_com_01_10", E = "appliances_com_01_9", S = "appliances_com_01_8", label = "US ARMY COMM. Ham Radio" },
    jammer    = { W = "DylansRandomFurniture03_19", N = "DylansRandomFurniture03_18", E = "DylansRandomFurniture03_16", S = "DylansRandomFurniture03_17", label = "Radio Device" },
    private   = { W = "appliances_com_01_59", N = "appliances_com_01_58", E = "appliances_com_01_57", S = "appliances_com_01_56", label = "Makeshift Ham Radio" },
    camera    = { W = "DylansElectronics01_52", N = "DylansElectronics01_53", E = "DylansElectronics01_52", S = "DylansElectronics01_53", label = "CCTV" },
}

local function presetOk(t)
    if not t or not getSprite then return false end
    for _, f in ipairs({ "W", "N", "E", "S" }) do
        if not getSprite(t[f]) then return false end
    end
    return true
end

-- Choisit les dessins d'un appareil : { W = ..., N = ..., E = ..., S = ... } (selon les orientations trouvées).
function P.sprites(kind)
    P.chosen = P.chosen or {}
    if P.chosen[kind] ~= nil then return P.chosen[kind] or nil end
    if presetOk(P.PRESET[kind]) then
        P.chosen[kind] = P.PRESET[kind]
        return P.chosen[kind]
    end
    local def = P.KINDS[kind]
    local found = false
    for _, key in ipairs(def and def.keywords or {}) do
        -- Les tuiles d'un même objet (même groupe + même nom), chacune avec son orientation.
        local groups, order = {}, {}
        for _, e in ipairs(P.scan()) do
            if string.find(e.text, key, 1, true) and not isBad(e.text) and e.grid == nil then
                local g = e.group .. "|" .. e.custom
                if not groups[g] then
                    groups[g] = { tiles = {}, count = 0 }
                    table.insert(order, g)
                end
                local f = e.facing or "W"
                if not groups[g].tiles[f] then
                    groups[g].tiles[f] = e.name
                    groups[g].count = groups[g].count + 1
                end
            end
        end
        -- Le groupe qui a le plus d'orientations (un objet que l'on peut tourner).
        local best = nil
        for _, g in ipairs(order) do
            if not best or groups[g].count > groups[best].count then best = g end
        end
        if best then
            local t = groups[best].tiles
            local any = t.W or t.N or t.S or t.E
            found = { W = t.W or t.S or any, N = t.N or t.E or any, E = t.E or t.W or any, S = t.S or t.N or any, label = best }
            break
        end
    end
    P.chosen[kind] = found
    return found or nil
end

-- ---------- Le fantôme qui suit la souris ----------
local function hasDevice(square)
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local md = objects:get(i):getModData()
        if md and md.lsKind then return true end
    end
    return false
end

local function isOutside(square)
    if IsoFlagType and IsoFlagType.exterior then
        local r = LastSignal.call(square, "has", IsoFlagType.exterior)
        if r == nil then r = LastSignal.call(square, "Is", IsoFlagType.exterior) end
        if r ~= nil then return r == true end
    end
    return LastSignal.call(square, "isOutside") == true
end

-- Crée la classe du fantôme (une seule fois), quand ISBuildingObject du jeu est chargé.
function P.cursorClass()
    if LS_PlaceCursor then return LS_PlaceCursor end
    if not ISBuildingObject then pcall(require, "BuildingObjects/ISBuildingObject") end
    if not ISBuildingObject or not ISBuildingObject.derive then return nil end
    local C = ISBuildingObject:derive("LS_PlaceCursor")

    function C:new(player, item, kind, sprites)
        local o = {}
        setmetatable(o, self)
        self.__index = self
        o:init()
        o:setSprite(sprites.W)
        o:setNorthSprite(sprites.N)
        o:setEastSprite(sprites.E)
        o:setSouthSprite(sprites.S)
        o.player = player:getPlayerNum()
        o.character = player
        o.item = item
        o.kind = kind
        o.skipBuildAction = true
        o.dragNilAfterPlace = true
        o.noNeedHammer = true
        return o
    end

    function C:isValid(square)
        if not square then return false end
        if LastSignal.call(square, "getFloor") == nil and (square:getZ() or 0) > 0 then return false end
        if LastSignal.call(square, "isVehicleIntersecting") == true then return false end
        if LastSignal.call(square, "isFreeOrMidair", true) == false then return false end
        if hasDevice(square) then return false end
        local def = P.KINDS[self.kind]
        if def and def.outside and not isOutside(square) then return false end
        -- Une antenne ou une parabole : pas deux relais sur la même case.
        if (self.kind == "antenna" or self.kind == "satellite" or self.kind == "private")
            and W.data().relays[W.relayId(square:getX(), square:getY(), square:getZ())] then
            return false
        end
        return true
    end

    -- Appelé quand on clique : le personnage marche jusqu'à la case (déjà demandé), puis installe.
    function C:create(x, y, z, north, sprite)
        local kind, item, player = self.kind, self.item, self.character
        local def = P.KINDS[kind]
        LastSignal.doAction(player, def.time, "Craft", function(p)
            if not p:getInventory():containsRecursive(item) then
                p:Say("Je n'ai plus l'objet sur moi.")
                return
            end
            local sq = getCell():getGridSquare(x, y, z)
            LastSignal.send(p, "placeDevice", { kind = kind, x = x, y = y, z = z, sprite = sprite, itemId = item:getID(),
                item = def.item, name = def.name .. " de " .. LastSignal.playerName(p),
                powered = sq and LastSignal.hasPower and LastSignal.hasPower(sq) or false })
            LastSignal.addXP(p, Perks.Electricity, def.xp)
        end)
    end

    LS_PlaceCursor = C
    return C
end

-- Lance le fantôme. Renvoie false si c'est impossible (on garde alors l'ancienne installation, sur place).
function P.start(player, item, kind)
    local sprites = P.sprites(kind)
    local C = P.cursorClass()
    if not sprites or not C then
        print("[LastSignal] Fant\195\180me impossible pour " .. tostring(kind) .. " : dessins=" .. tostring(sprites ~= nil) .. " classe=" .. tostring(C ~= nil))
        return false
    end
    local ok, err = pcall(function()
        local cursor = C:new(player, item, kind, sprites)
        getCell():setDrag(cursor, player:getPlayerNum())
    end)
    if not ok then
        print("[LastSignal] Fant\195\180me impossible : " .. tostring(err))
        return false
    end
    return true
end

-- ---------- Les objets posés : ramasser ----------
-- Seul le responsable (ou un admin) ramasse une antenne ou un réseau privé.
local function canPick(player, md)
    if md.lsTbl ~= "relays" then return true end
    local r = W.data().relays[md.lsId or ""]
    if not r or not r.owner then return true end
    return W.canManage(r, LastSignal.playerName(player))
end

local function deviceName(md)
    local t = md.lsTbl and W.data()[md.lsTbl]
    local e = t and t[md.lsId or ""]
    return (e and e.name) or (P.KINDS[md.lsKind] and P.KINDS[md.lsKind].name) or "Appareil"
end

local function onFillWorldMenu(playerNum, context, worldobjects, test)
    if test then return end
    local player = getSpecificPlayer(playerNum)
    local seen = {}
    for _, o in ipairs(worldobjects) do
        local sq = o.getSquare and o:getSquare()
        if sq and not seen[sq] then
            seen[sq] = true
            local objects = sq:getObjects()
            for i = 0, objects:size() - 1 do
                local obj = objects:get(i)
                local md = obj:getModData()
                if md and md.lsKind then
                    local opt = context:addOption("Ramasser : " .. deviceName(md), obj, function(object)
                        local s = object:getSquare()
                        if not s then return end
                        if luautils and luautils.walkAdj then luautils.walkAdj(player, s) end
                        local id, x, y, z = md.lsId, s:getX(), s:getY(), s:getZ()
                        LastSignal.doAction(player, 300, "Craft", function(p)
                            LastSignal.send(p, "pickDevice", { id = id, x = x, y = y, z = z })
                        end)
                    end)
                    if not canPick(player, md) then
                        opt.notAvailable = true
                        local tip = ISToolTip:new()
                        tip:initialise()
                        tip.description = "Seul le responsable de ce relais peut le ramasser."
                        opt.toolTip = tip
                    end
                end
            end
        end
    end
end
Events.OnFillWorldObjectContextMenu.Add(onFillWorldMenu)

-- Le jeu de base ne doit pas « ramasser » ni « démonter » nos appareils comme de simples meubles
-- (on récupérerait un objet du jeu de base et l'installation resterait enregistrée).
local function isDevice(object)
    if not object or not object.getModData then return false end
    local md = object:getModData()
    return md ~= nil and md.lsKind ~= nil
end

local function protectMoveables()
    if not ISMoveableSpriteProps then return end
    local basePick = ISMoveableSpriteProps.canPickUpMoveableInternal
    if basePick then
        ISMoveableSpriteProps.canPickUpMoveableInternal = function(self, character, square, object, isMulti)
            if isDevice(object) then return false end
            return basePick(self, character, square, object, isMulti)
        end
    end
    local baseScrap = ISMoveableSpriteProps.canScrapObjectInternal
    if baseScrap then
        ISMoveableSpriteProps.canScrapObjectInternal = function(self, result, object)
            if isDevice(object) then return false end
            return baseScrap(self, result, object)
        end
    end
end
Events.OnGameStart.Add(protectMoveables)

-- On cherche les dessins et on crée le fantôme au début de la partie (pas au premier clic).
Events.OnGameStart.Add(function()
    P.scan()
    P.cursorClass()
end)
