-- Last Signal : partage de position, côté serveur.
-- Le serveur décide qui voit qui :
--   - partage en direct à un NUMÉRO (le porteur de cette SIM voit la position) ;
--   - partage au GROUPE (tous les membres voient) ;
--   - balise SOS (le groupe et ceux à qui on partage sa position voient, en rouge) ;
--   - écoute au Flipper Zero (Électricité 3) : toutes les positions partagées autour d'un relais.
-- Il retire ce qu'il faut : mode fantôme (se cacher de certains joueurs, ou de tout le monde),
-- fausse position (Flipper Zero, Électricité 5). Sans réseau (ou brouillé), la position
-- n'arrive pas : les amis gardent la dernière position connue.
-- Les données restent sur le serveur (ModData "LastSignalPos") : chaque joueur reçoit sa "vue".
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_Server"
require "LastSignal_Pos"

local S = LastSignal.Server
local H = S.H
local W = LastSignal.World
local P = LastSignal.Pos
local notify, trim = S.notify, S.trim

local PS = {}
LastSignal.PosServer = PS

function PS.data()
    local d = ModData.getOrCreate("LastSignalPos")
    d.people = d.people or {}   -- [nom] = { x, y, h, approx, off, trail = { {x, y, h}, ... } }
    d.shares = d.shares or {}   -- [nom] = { ["n:555-1234"] = fin, ["g:Groupe"] = fin }  (fin -1 = toujours)
    d.ghost  = d.ghost  or {}   -- [nom] = { all = true, names = { [autre] = true } }
    d.fake   = d.fake   or {}   -- [nom] = { x, y, untilH }
    d.spies  = d.spies  or {}   -- [nom] = { relay = id, untilH }
    d.sos    = d.sos    or {}   -- [nom] = { untilH, text }
    d.pins   = d.pins   or {}   -- [groupe] = { { id, kind, note, x, y, h, author }, ... }
    d.zones  = d.zones  or {}   -- [nom] = { { id, name, x, y, r }, ... }
    d.inside = d.inside or {}   -- [nom][zone][autre] = true / false
    d.nextId = d.nextId or 1
    return d
end

local function now() return LastSignal.hours() end
local function nameOf(p) return LastSignal.playerName(p) end

-- ---------- Qui est qui ----------
-- Le numéro de téléphone d'un joueur (le plus récent qu'il porte).
function PS.numberOf(name)
    local best, bestH = nil, -1
    for num, e in pairs(S.numbers()) do
        if e.owner == name and (e.h or 0) > bestH then best, bestH = num, e.h or 0 end
    end
    return best
end

local function ownerOf(number)
    local e = S.numbers()[number]
    return e and e.owner or nil
end

local function groupOf(name)
    for gname, g in pairs(W.data().groups) do
        if g.members and g.members[name] then return gname, g end
    end
    return nil
end

local function sameGroup(a, b)
    local gname, g = groupOf(a)
    return gname ~= nil and g.members[b] == true
end

-- Ses partages encore valables.
local function sharesOf(name)
    local list = PS.data().shares[name]
    if not list then return {} end
    for key, u in pairs(list) do
        if not P.active(u) then list[key] = nil end
    end
    return list
end

local function sosOf(name)
    local s = PS.data().sos[name]
    if s and P.active(s.untilH) then return s end
    return nil
end

-- Le joueur envoie-t-il sa position en ce moment ? (un partage, ou la balise SOS ; pas en mode fantôme total)
function PS.isSharing(name)
    local gh = PS.data().ghost[name]
    if gh and gh.all then return false end
    if sosOf(name) then return true end
    return next(sharesOf(name)) ~= nil
end

-- La position montrée aux autres : la fausse si elle est active, sinon la vraie.
function PS.shown(name)
    local d = PS.data()
    local rec = d.people[name]
    local f = d.fake[name]
    if f and P.active(f.untilH) then return f.x, f.y, true end
    if rec and rec.x then return rec.x, rec.y, false end
    return nil
end

-- Comment "viewer" voit "person" : "sms", "group", "sos", "spy" ou nil (ne le voit pas).
function PS.canSee(viewer, person)
    if viewer == person then return nil end
    local d = PS.data()
    if not PS.isSharing(person) then return nil end
    local gh = d.ghost[person]
    local hidden = gh and gh.names and gh.names[viewer]
    if not hidden then
        for key, _ in pairs(sharesOf(person)) do
            local kind, target = string.sub(key, 1, 1), string.sub(key, 3)
            if kind == "n" and ownerOf(target) == viewer then return "sms" end
            if kind == "g" then
                local g = W.data().groups[target]
                if g and g.members[viewer] and g.members[person] then return "group" end
            end
        end
        if sosOf(person) and sameGroup(person, viewer) then return "sos" end
    end
    -- Écoute au Flipper Zero : on capte tout ce qui passe par le relais écouté (même caché).
    local spy = d.spies[viewer]
    if spy and P.active(spy.untilH) then
        local r = W.data().relays[spy.relay]
        local x, y = PS.shown(person)
        if r and x and W.relayActive(r) and LastSignal.distance(x, y, r.x, r.y) <= W.relayRadius(r) then return "spy" end
    end
    return nil
end

-- ---------- La "vue" d'un joueur ----------
local function copyTrail(rec)
    local t = {}
    for _, pt in ipairs(rec.trail or {}) do table.insert(t, { x = pt.x, y = pt.y, h = pt.h }) end
    return t
end

function PS.view(viewerName)
    local d = PS.data()
    local people = {}
    for name, rec in pairs(d.people) do
        local via = PS.canSee(viewerName, name)
        if via then
            local x, y, fake = PS.shown(name)
            if x then
                local s = sosOf(name)
                table.insert(people, { name = name, number = PS.numberOf(name), x = x, y = y, h = rec.h,
                    approx = rec.approx, off = rec.off, via = via, sos = s and (s.text or "") or nil,
                    trail = fake and {} or copyTrail(rec) })
            end
        end
    end
    local pins = {}
    local gname = groupOf(viewerName)
    if gname then
        for _, pin in ipairs(d.pins[gname] or {}) do
            table.insert(pins, { id = pin.id, kind = pin.kind, note = pin.note, x = pin.x, y = pin.y, h = pin.h, author = pin.author })
        end
    end
    local mine = { shares = {}, sharing = PS.isSharing(viewerName), hidden = {} }
    for key, u in pairs(sharesOf(viewerName)) do table.insert(mine.shares, { key = key, untilH = u }) end
    local gh = d.ghost[viewerName]
    if gh then
        mine.ghostAll = gh.all or nil
        for n, _ in pairs(gh.names or {}) do table.insert(mine.hidden, n) end
    end
    local f = d.fake[viewerName]
    if f and P.active(f.untilH) then mine.fakeUntil = f.untilH end
    local spy = d.spies[viewerName]
    if spy and P.active(spy.untilH) then mine.spyUntil = spy.untilH end
    local s = sosOf(viewerName)
    if s then mine.sosUntil = s.untilH end
    mine.group = gname
    return { people = people, pins = pins, mine = mine, h = now() }
end

-- Envoie sa vue à un joueur. Sans réseau, il ne reçoit que ses propres réglages
-- (il garde la dernière position connue de ses amis).
function PS.push(target)
    local view = PS.view(nameOf(target))
    if W.reach(target) == 0 then view.people = nil ; view.pins = nil end
    if isServer() then
        sendServerCommand(target, "LastSignal", "posView", view)
    elseif LastSignal.Pos.receiveView then
        LastSignal.Pos.receiveView(target, view)
    end
end

-- Tous les joueurs qui voient "name" reçoivent sa nouvelle position.
function PS.pushViewers(name)
    for _, p in ipairs(S.allPlayers()) do
        local pn = nameOf(p)
        if pn ~= name and PS.canSee(pn, name) then PS.push(p) end
    end
end

function PS.pushAll()
    for _, p in ipairs(S.allPlayers()) do PS.push(p) end
end

-- Prévenir quelqu'un (SOS, zone, groupe) : sur le téléphone qu'il a en main s'il a du réseau,
-- sinon sur la messagerie de son numéro (il le recevra en retrouvant du réseau).
function PS.alert(name, payload)
    local copy = {}
    for k, v in pairs(payload) do copy[k] = v end
    local p = S.findPlayer(name)
    if p and W.reach(p) > 0 then S.sendSms(p, copy) return true end
    local num = PS.numberOf(name)
    if num then
        S.deliverNumber(num, copy)
        return true
    end
    return false
end

-- ---------- Zones d'alerte ----------
function PS.checkZones(person)
    local d = PS.data()
    local x, y = PS.shown(person)
    if not x then return end
    for viewer, zones in pairs(d.zones) do
        if viewer ~= person and #zones > 0 and PS.canSee(viewer, person) then
            d.inside[viewer] = d.inside[viewer] or {}
            for _, z in ipairs(zones) do
                local seen = d.inside[viewer][z.id] or {}
                d.inside[viewer][z.id] = seen
                local inside = LastSignal.distance(x, y, z.x, z.y) <= (z.r or P.ZONE_RADIUS)
                local before = seen[person]
                seen[person] = inside
                if before ~= nil and before ~= inside then
                    local text = person .. (inside and " est arriv\195\169 : " or " a quitt\195\169 : ") .. tostring(z.name)
                    PS.alert(viewer, { from = "Localiser", text = text, pos = { x = x, y = y, name = person } })
                end
            end
        end
    end
end

-- ---------- Recevoir une position ----------
-- Le serveur prend la position du personnage lui-même (pas celle envoyée par le client).
function PS.record(player, approx)
    local name = nameOf(player)
    local d = PS.data()
    local rec = d.people[name] or { trail = {} }
    d.people[name] = rec
    rec.trail = rec.trail or {}
    local x, y = player:getX(), player:getY()
    if approx then x, y = P.snap(x, y) end
    rec.x, rec.y, rec.h, rec.off = math.floor(x), math.floor(y), now(), nil
    rec.approx = approx and P.APPROX or nil
    local last = rec.trail[#rec.trail]
    if not last or LastSignal.distance(last.x, last.y, rec.x, rec.y) >= P.TRAIL_STEP then
        table.insert(rec.trail, { x = rec.x, y = rec.y, h = rec.h })
        trim(rec.trail, P.TRAIL_MAX)
    end
    return rec
end

function H.posUpdate(player, args)
    local name = nameOf(player)
    if not PS.isSharing(name) then return end
    local d = PS.data()
    if args.off then
        -- Téléphone éteint ou vide : les amis le voient grisé.
        local rec = d.people[name]
        if rec and not rec.off then
            rec.off = true
            PS.pushViewers(name)
        end
        return
    end
    -- Pas de réseau, ou brouilleur à côté : la position ne part pas.
    if W.reach(player) == 0 then return end
    PS.record(player, args.approx == true)
    PS.checkZones(name)
    PS.pushViewers(name)
end

-- ---------- Partager en direct ----------
-- args : to = numéro (ou group = nom du groupe), mode = "hour" / "morning" / "always" / "stop",
-- from = mon numéro, approx = Nokia.
function H.posShare(player, args)
    local name = nameOf(player)
    local d = PS.data()
    local key
    if args.group then
        local g = W.data().groups[args.group]
        if not g or not g.members[name] then notify(player, "Tu n'es pas dans ce groupe") return end
        key = "g:" .. args.group
    elseif LastSignal.isNumber(args.to) then
        if not S.numbers()[args.to] then notify(player, "Le num\195\169ro " .. args.to .. " n'est pas attribu\195\169") return end
        key = "n:" .. args.to
    else
        return
    end
    d.shares[name] = d.shares[name] or {}
    if args.mode == "stop" then
        d.shares[name][key] = nil
        notify(player, "Partage de position arr\195\170t\195\169")
        PS.pushAll()
        return
    end
    if W.reach(player) == 0 then notify(player, "Pas de r\195\169seau : partage impossible") return end
    local u = P.untilFor(args.mode)
    d.shares[name][key] = u
    local rec = PS.record(player, args.approx == true)
    local pos = { x = rec.x, y = rec.y, name = name, live = true, approx = rec.approx and true or nil }
    if args.group then
        local g = W.data().groups[args.group]
        for member, _ in pairs(g.members) do
            if member ~= name then
                PS.alert(member, { from = "[" .. args.group .. "] " .. name, text = name .. " partage sa position avec le groupe (" .. P.untilText(u) .. ").", pos = pos })
            end
        end
    else
        local from = LastSignal.isNumber(args.from) and args.from or name
        S.deliverNumber(args.to, { from = from, text = "Je partage ma position en direct (" .. P.untilText(u) .. ").", pos = pos })
    end
    notify(player, "Position partag\195\169e " .. P.untilText(u))
    PS.pushAll()
end

-- Demander sa vue (ouverture de Localiser, de Route, du groupe...).
function H.posView(player, args)
    PS.push(player)
end

-- ---------- Mode fantôme ----------
-- args.all = true/false : se cacher de tout le monde (pause de tous les partages).
-- args.name + args.hide : se cacher d'un joueur en particulier.
function H.posGhost(player, args)
    local name = nameOf(player)
    local d = PS.data()
    local gh = d.ghost[name] or { names = {} }
    gh.names = gh.names or {}
    d.ghost[name] = gh
    if args.all ~= nil then
        gh.all = args.all == true or nil
        notify(player, gh.all and "Mode fant\195\180me : plus personne ne te voit" or "Mode fant\195\180me d\195\169sactiv\195\169")
    elseif type(args.name) == "string" then
        gh.names[args.name] = args.hide == true or nil
        notify(player, args.hide and (args.name .. " ne te voit plus") or (args.name .. " te voit de nouveau"))
    end
    PS.pushAll()
end

-- ---------- Flipper Zero : fausse position et écoute ----------
local function hasFlipper(player)
    local inv = player:getInventory()
    return inv ~= nil and LastSignal.call(inv, "containsTypeRecurse", "LastSignal.FlipperZero") == true
end

function H.posFake(player, args)
    local name = nameOf(player)
    local d = PS.data()
    if args.stop then
        d.fake[name] = nil
        notify(player, "Fausse position arr\195\170t\195\169e")
        PS.pushAll()
        return
    end
    if not hasFlipper(player) then notify(player, "Il faut un Flipper Zero") return end
    if LastSignal.perkLevel(player, Perks.Electricity) < P.FAKE_LEVEL then notify(player, "\195\137lectricit\195\169 " .. P.FAKE_LEVEL .. " requise") return end
    local x, y = tonumber(args.x), tonumber(args.y)
    if not x or not y then return end
    d.fake[name] = { x = math.floor(x), y = math.floor(y), untilH = now() + P.FAKE_HOURS }
    notify(player, "Fausse position envoy\195\169e pendant " .. P.FAKE_HOURS .. " h")
    PS.checkZones(name)
    PS.pushAll()
end

function H.posSpy(player, args)
    local name = nameOf(player)
    local d = PS.data()
    if args.stop then d.spies[name] = nil ; PS.push(player) return end
    if not hasFlipper(player) then notify(player, "Il faut un Flipper Zero") return end
    if LastSignal.perkLevel(player, Perks.Electricity) < P.SPY_LEVEL then notify(player, "\195\137lectricit\195\169 " .. P.SPY_LEVEL .. " requise") return end
    -- Le relais en marche le plus proche, à portée.
    local best, bestD = nil, nil
    for _, r in pairs(W.data().relays) do
        if r.kind ~= "satellite" and r.kind ~= "broadcast" and r.kind ~= "exchange" and W.relayActive(r) then
            local dist = LastSignal.distance(player:getX(), player:getY(), r.x, r.y)
            if dist <= W.relayRadius(r) and (not bestD or dist < bestD) then best, bestD = r, dist end
        end
    end
    if not best then notify(player, "Aucun relais en marche \195\160 port\195\169e") return end
    d.spies[name] = { relay = best.id, untilH = now() + P.SPY_HOURS }
    notify(player, "\195\137coute des positions sur " .. tostring(best.name) .. " : " .. P.SPY_HOURS .. " h")
    PS.push(player)
end

-- ---------- Balise SOS ----------
-- Le groupe et tous ceux à qui on partage sa position reçoivent l'alerte avec la position,
-- puis la suivent en direct (en rouge) pendant 2 heures.
function H.posSos(player, args)
    local name = nameOf(player)
    local d = PS.data()
    if args.stop then
        d.sos[name] = nil
        notify(player, "Balise SOS arr\195\170t\195\169e")
        PS.pushAll()
        return
    end
    if W.reach(player) == 0 then notify(player, "Pas de r\195\169seau : balise impossible") return end
    local who = {}
    local gname, g = groupOf(name)
    if g then for member, _ in pairs(g.members) do if member ~= name then who[member] = true end end end
    for key, _ in pairs(sharesOf(name)) do
        if string.sub(key, 1, 1) == "n" then
            local owner = ownerOf(string.sub(key, 3))
            if owner and owner ~= name then who[owner] = true end
        end
    end
    if next(who) == nil then
        notify(player, "Personne \195\160 pr\195\169venir : rejoins un groupe ou partage ta position")
        return
    end
    local text = type(args.text) == "string" and string.sub(args.text, 1, 80) or ""
    d.sos[name] = { untilH = now() + P.SOS_HOURS, text = text }
    local rec = PS.record(player, args.approx == true)
    local pos = { x = rec.x, y = rec.y, name = "SOS " .. name, sos = true, live = true }
    local count = 0
    for member, _ in pairs(who) do
        local msg = "SOS ! " .. name .. " a besoin d'aide" .. (text ~= "" and (" : " .. text) or ".")
        if PS.alert(member, { from = "SOS " .. name, text = msg, pos = pos }) then count = count + 1 end
    end
    notify(player, "Balise SOS envoy\195\169e \195\160 " .. count .. " personne(s)")
    PS.pushAll()
end

-- ---------- Épingles du groupe ----------
function H.posPin(player, args)
    local name = nameOf(player)
    local gname, g = groupOf(name)
    if not gname then notify(player, "Rejoins un groupe pour \195\169pingler") return end
    if not P.PIN_BY[args.kind] then return end
    local x, y = tonumber(args.x), tonumber(args.y)
    if not x or not y then return end
    local d = PS.data()
    d.pins[gname] = d.pins[gname] or {}
    local id = "pin" .. d.nextId
    d.nextId = d.nextId + 1
    local note = type(args.note) == "string" and args.note ~= "" and string.sub(args.note, 1, 60) or nil
    table.insert(d.pins[gname], { id = id, kind = args.kind, note = note, x = math.floor(x), y = math.floor(y), h = now(), author = name })
    trim(d.pins[gname], 40)
    for _, p in ipairs(S.allPlayers()) do
        local pn = nameOf(p)
        if pn ~= name and g.members[pn] and W.reach(p) > 0 then
            S.deliver(p, "[" .. gname .. "] " .. name, "Nouvelle \195\169pingle : " .. args.kind .. (note and (" (" .. note .. ")") or ""))
        end
    end
    notify(player, "\195\137pingle ajout\195\169e pour le groupe")
    PS.pushAll()
end

function H.posPinRemove(player, args)
    local gname = groupOf(nameOf(player))
    local list = gname and PS.data().pins[gname]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i].id == args.id then table.remove(list, i) end
    end
    PS.pushAll()
end

-- ---------- Zones d'alerte (définies par chaque joueur) ----------
function H.posZones(player, args)
    local list = {}
    for _, z in ipairs(args.zones or {}) do
        local x, y = tonumber(z.x), tonumber(z.y)
        if x and y and type(z.id) == "string" and #list < P.ZONES_MAX then
            table.insert(list, { id = string.sub(z.id, 1, 20), name = string.sub(tostring(z.name or "Zone"), 1, 30),
                x = math.floor(x), y = math.floor(y), r = math.max(10, math.min(200, tonumber(z.r) or P.ZONE_RADIUS)) })
        end
    end
    PS.data().zones[nameOf(player)] = list
end

-- ---------- Ménage, toutes les heures ----------
local function cleanup()
    if isClient() then return end
    local d = PS.data()
    for name, _ in pairs(d.shares) do
        sharesOf(name)
        if next(d.shares[name]) == nil then d.shares[name] = nil end
    end
    for name, s in pairs(d.sos) do if not P.active(s.untilH) then d.sos[name] = nil end end
    for name, s in pairs(d.spies) do if not P.active(s.untilH) then d.spies[name] = nil end end
    for name, f in pairs(d.fake) do if not P.active(f.untilH) then d.fake[name] = nil end end
    local oldest = now() - P.PIN_DAYS * 24
    for gname, list in pairs(d.pins) do
        for i = #list, 1, -1 do
            if list[i].h < oldest then table.remove(list, i) end
        end
        if #list == 0 or not W.data().groups[gname] then d.pins[gname] = nil end
    end
end
Events.EveryHours.Add(cleanup)
