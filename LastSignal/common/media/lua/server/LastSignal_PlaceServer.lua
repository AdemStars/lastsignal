-- Last Signal : les appareils posés dans le monde (côté serveur).
-- placeDevice : le joueur a fini d'installer un appareil -> l'objet apparaît sur la case et l'installation
--               est enregistrée (relais pour l'antenne, la parabole et le relais privé ; sinon serveurs,
--               ponts radio, brouilleurs, caméras).
-- pickDevice  : le joueur ramasse l'appareil -> l'objet disparaît, l'installation aussi, l'objet revient
--               dans l'inventaire.
-- Voir client/LastSignal_Placeables.lua pour le fantôme qui suit la souris.
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_Server"
require "LastSignal_Server2"
require "LastSignal_RelayAdmin"

local S = LastSignal.Server
local H = S.H
local W = LastSignal.World
local save, notify = S.save, S.notify

-- Ce que chaque sorte d'appareil enregistre.
local REG = {
    server = { tbl = "servers", item = "LastSignal.DataServer" },
    bridge = { tbl = "bridges", item = "LastSignal.RadioBridge" },
    jammer = { tbl = "jammers", item = "LastSignal.JammerStation" },
    camera = { tbl = "cameras", item = "LastSignal.SecurityCamera" },
    antenna = { relay = "antenna", item = "LastSignal.AntennaKit" },
    satellite = { relay = "satellite", item = "LastSignal.SatelliteDish" },
    private = { relay = "private", item = "LastSignal.PrivateRelay" },
}
S.PLACE_REG = REG

-- ---------- Inventaire (le serveur décide, puis prévient le client en multijoueur) ----------
local function takeItem(player, fullType, itemId)
    local list = player:getInventory():getAllTypeRecurse(fullType)
    local chosen = nil
    for i = 0, list:size() - 1 do
        local it = list:get(i)
        if it:getID() == itemId then chosen = it break end
    end
    if not chosen and list:size() > 0 then chosen = list:get(0) end
    if not chosen then return false end
    local container = chosen:getContainer() or player:getInventory()
    container:Remove(chosen)
    if isServer() and sendRemoveItemFromContainer then sendRemoveItemFromContainer(container, chosen) end
    return true
end

local function giveItem(player, fullType)
    local inv = player:getInventory()
    local item = inv:AddItem(fullType)
    if item and isServer() and sendAddItemToContainer then sendAddItemToContainer(inv, item) end
end
S.giveItem = giveItem

-- L'objet du monde qui porte l'appareil "id" sur la case (x, y, z).
local function findObject(x, y, z, id)
    local sq = getCell():getGridSquare(x, y, z or 0)
    if not sq then return nil, nil end
    local objects = sq:getObjects()
    for i = 0, objects:size() - 1 do
        local obj = objects:get(i)
        local md = obj:getModData()
        if md and md.lsId == id then return obj, sq end
    end
    return nil, sq
end

-- Retire l'objet posé d'une installation (si elle en a un). Renvoie true s'il y en avait un.
function S.removePlaced(entry, id)
    if not entry or not entry.placed then return false end
    local obj, sq = findObject(entry.x, entry.y, entry.z, id)
    if obj and sq then sq:transmitRemoveItemFromSquare(obj) end
    return true
end

-- ---------- Poser ----------
function H.placeDevice(player, args)
    local def = REG[args.kind or ""]
    if not def then return end
    if not args.sprite or not getSprite(args.sprite) then
        notify(player, "Pose impossible : dessin introuvable (" .. tostring(args.sprite) .. ")")
        return
    end
    local x, y, z = math.floor(args.x or 0), math.floor(args.y or 0), math.floor(args.z or 0)
    local sq = getCell():getGridSquare(x, y, z)
    if not sq then notify(player, "Pose impossible : case trop loin") return end
    local name = LastSignal.playerName(player)
    local label = tostring(args.name or "Appareil")
    if string.len(label) > 32 then label = string.sub(label, 1, 32) end

    local id
    if def.relay then
        id = W.relayId(x, y, z)
        if W.data().relays[id] then
            notify(player, "Il y a d\195\169j\195\160 un relais ici")
            return
        end
    end
    -- L'objet du monde : un meuble du jeu de base, marqué comme appareil Last Signal.
    local obj
    local ok, err = pcall(function()
        obj = IsoObject.new(sq, args.sprite, "LastSignal")
    end)
    if not ok or not obj then
        ok, err = pcall(function() obj = IsoObject.new(getCell(), sq, args.sprite) end)
    end
    if not ok or not obj then
        print("[LastSignal] Pose impossible : " .. tostring(err))
        notify(player, "Pose impossible (voir console.txt)")
        return
    end
    if not takeItem(player, def.item, args.itemId) then
        notify(player, "Pose impossible : l'objet n'est plus dans l'inventaire")
        return
    end

    if def.relay then
        local r = { id = id, x = x, y = y, z = z, name = label, kind = def.relay, radius = W.RADIUS[def.relay],
            repaired = true, powered = args.powered == true, owner = name, members = { [name] = true },
            log = {}, placed = true }
        W.data().relays[id] = r
        S.relayEvent(r, "Install\195\169 par " .. name)
    else
        id = W.newId(def.tbl)
        W.data()[def.tbl][id] = { id = id, x = x, y = y, z = z, name = label, owner = name,
            powered = args.powered == true, fixed = def.tbl == "jammers" or nil,
            radius = def.tbl == "jammers" and 150 or nil, h = LastSignal.hours(), placed = true }
    end

    local md = obj:getModData()
    md.lsKind = args.kind
    md.lsId = id
    md.lsTbl = def.relay and "relays" or def.tbl
    sq:AddTileObject(obj)
    LastSignal.call(obj, "transmitCompleteItemToClients")
    save()
    if def.relay == "private" then
        notify(player, label .. " install\195\169. Mot de passe : panneau du relais > Acc\195\168s")
    else
        notify(player, label .. " install\195\169")
    end
end

-- ---------- Ramasser ----------
function H.pickDevice(player, args)
    local obj, sq = findObject(args.x, args.y, args.z, args.id)
    if not obj then return end
    local md = obj:getModData()
    local def = REG[md.lsKind or ""]
    if not def then return end
    local name = LastSignal.playerName(player)
    if md.lsTbl == "relays" then
        local r = W.data().relays[md.lsId]
        if r and r.owner and not W.canManage(r, name) then
            notify(player, (r.name or "Relais") .. " : verrouill\195\169 par " .. tostring(r.owner))
            return
        end
        W.data().relays[md.lsId] = nil
    elseif md.lsTbl and W.data()[md.lsTbl] then
        W.data()[md.lsTbl][md.lsId] = nil
    end
    sq:transmitRemoveItemFromSquare(obj)
    giveItem(player, def.item)
    save()
end

-- Démonter depuis le menu des installations (WorldMenu2) : l'objet posé disparaît aussi,
-- et le serveur rend l'objet (le client ne le rajoute pas).
local baseInstallRemove = H.installRemove
function H.installRemove(player, args)
    local t = W.data()[args.tbl or ""]
    local entry = t and t[args.id or ""]
    if entry and entry.placed then
        S.removePlaced(entry, args.id)
        t[args.id] = nil
        for _, def in pairs(REG) do
            if def.tbl == args.tbl then giveItem(player, def.item) break end
        end
        save()
        return
    end
    baseInstallRemove(player, args)
end
