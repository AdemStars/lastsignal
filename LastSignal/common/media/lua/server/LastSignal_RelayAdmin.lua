-- Last Signal : la gestion des relais (panneau du relais, côté serveur).
-- Le panneau (client/LastSignal_RelayPanel.lua) envoie l'ordre "relayAdmin" avec une opération :
--   toggle (allumer / éteindre), power (puissance d'émission 1 à 3), rename, lock / unlock (mot de passe),
--   kick (retirer un membre), admin (donner ou retirer les droits), claim (devenir responsable),
--   firewall (renforcer le pare-feu), remove (supprimer un réseau ou démonter une antenne),
--   roaming (ouvrir ou fermer l'itinérance aux SIM des autres opérateurs).
-- Chaque relais garde un journal (r.events) et compte les messages du jour (r.traffic).
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_Server"
require "LastSignal_Server2"

local S = LastSignal.Server
local H = S.H
local W = LastSignal.World
local save, notify, trim = S.save, S.notify, S.trim

local ON_SITE = 8 -- distance (en cases) pour les opérations à faire sur place

-- ---------- Journal du relais ----------
local function stamp()
    local gt = getGameTime()
    return "J" .. (LastSignal.survivalDays() + 1) .. " " .. LastSignal.twoDigits(gt:getHour()) .. ":" .. LastSignal.twoDigits(gt:getMinutes())
end

function S.relayEvent(r, text)
    r.events = r.events or {}
    table.insert(r.events, { t = stamp(), text = text })
    trim(r.events, 20)
end

local function onSite(player, r)
    return LastSignal.distance(player:getX(), player:getY(), r.x, r.y) <= ON_SITE
end

local function cleanName(text, max)
    text = tostring(text or "")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    if string.len(text) > max then text = string.sub(text, 1, max) end
    return text
end

-- ---------- Les opérations du panneau ----------
local OPS = {}

function OPS.toggle(player, r, args, name)
    r.off = not r.off or nil
    S.relayEvent(r, (r.off and "\195\137teint par " or "Rallum\195\169 par ") .. name)
    notify(player, r.name .. (r.off and " : \195\169teint" or " : rallum\195\169"))
end

function OPS.power(player, r, args, name)
    local level = math.floor(tonumber(args.value) or 2)
    if level < 1 or level > 3 or level == (r.power or 2) then return end
    r.power = level
    local label = ({ "faible", "normale", "forte" })[level]
    S.relayEvent(r, "Puissance " .. label .. " (" .. name .. ")")
end

-- Itinérance : le relais accepte aussi les SIM des autres opérateurs.
function OPS.roaming(player, r, args, name)
    if W.relayLocked(r) or LastSignal.Sim.relayOperator(r) == nil then return end
    r.roaming = not r.roaming or nil
    S.relayEvent(r, (r.roaming and "Itin\195\169rance ouverte par " or "Itin\195\169rance ferm\195\169e par ") .. name)
    notify(player, r.name .. (r.roaming and " : toutes les SIM sont accept\195\169es" or " : seulement les SIM " .. LastSignal.Sim.opName(LastSignal.Sim.relayOperator(r))))
end

function OPS.rename(player, r, args, name)
    local newName = cleanName(args.name, 32)
    if newName == "" then return end
    S.relayEvent(r, "Renomm\195\169 \194\171 " .. newName .. " \194\187 (ancien nom : " .. r.name .. ")")
    r.name = newName
end

-- Verrouiller : le relais ne sert plus qu'à ses membres (mot de passe). Pour un réseau privé : changer le mot de passe.
function OPS.lock(player, r, args, name)
    local pw = cleanName(args.password, 24)
    if pw == "" then return end
    r.password = pw
    r.members = r.members or {}
    r.members[name] = true
    if r.kind ~= "private" then r.locked = true end
    S.relayEvent(r, "Mot de passe chang\195\169 par " .. name)
    notify(player, r.name .. " : acc\195\168s r\195\169serv\195\169 aux membres")
end

function OPS.unlock(player, r, args, name)
    if r.kind == "private" then return end
    r.locked = nil
    S.relayEvent(r, "Ouvert \195\160 tous par " .. name)
    notify(player, r.name .. " : ouvert \195\160 tous")
end

function OPS.kick(player, r, args, name)
    local who = args.who
    if not who or who == r.owner or not r.members or not r.members[who] then return end
    r.members[who] = nil
    if r.admins then r.admins[who] = nil end
    S.relayEvent(r, who .. " retir\195\169 par " .. name)
    local target = S.findPlayer(who)
    if target then S.deliver(target, r.name, "Tu as \195\169t\195\169 retir\195\169 de ce r\195\169seau.") end
end

-- Seul le responsable donne ou retire les droits d'administration.
function OPS.admin(player, r, args, name)
    local who = args.who
    if r.owner ~= name or not who or who == name then return end
    r.admins = r.admins or {}
    if r.admins[who] then
        r.admins[who] = nil
        S.relayEvent(r, who .. " n'est plus administrateur")
    else
        r.admins[who] = true
        r.members = r.members or {}
        r.members[who] = true
        S.relayEvent(r, who .. " devient administrateur")
    end
end

function OPS.firewall(player, r, args, name)
    if LastSignal.perkLevel(player, Perks.Electricity) < 3 then
        notify(player, "\195\137lectricit\195\169 3 requise")
        return
    end
    if (r.firewall or 0) >= 3 then return end
    r.firewall = (r.firewall or 0) + 1
    S.relayEvent(r, "Pare-feu niveau " .. r.firewall .. " (" .. name .. ")")
    notify(player, "Pare-feu niveau " .. r.firewall .. " sur " .. r.name)
end

-- Supprimer un réseau privé, ou démonter une antenne / une parabole construite (le kit revient côté client).
function OPS.remove(player, r, args, name)
    if r.owner ~= name then return end
    if r.kind ~= "private" and r.kind ~= "antenna" and r.kind ~= "satellite" then return end
    W.data().relays[r.id] = nil
    -- Appareil posé dans le monde : l'objet disparaît et revient dans l'inventaire.
    if r.placed and S.removePlaced then
        S.removePlaced(r, r.id)
        local def = S.PLACE_REG and S.PLACE_REG[r.kind]
        if def and S.giveItem then S.giveItem(player, def.item) end
    end
    notify(player, r.name .. (r.kind == "private" and not r.placed and " : r\195\169seau supprim\195\169" or " : d\195\169mont\195\169"))
end

-- Ce qui se fait seulement sur place (devant l'armoire ou l'antenne).
local NEEDS_SITE = { claim = true, remove = true }

function H.relayAdmin(player, args)
    local r = W.data().relays[args.id or ""]
    if not r then return end
    local name = LastSignal.playerName(player)
    local op = args.op

    -- Devenir responsable d'un relais qui n'en a pas.
    if op == "claim" then
        if r.owner or not onSite(player, r) then return end
        r.owner = name
        r.members = r.members or {}
        r.members[name] = true
        S.relayEvent(r, name .. " devient responsable")
        notify(player, "Tu es responsable de " .. r.name)
        save()
        return
    end

    -- Un relais sans responsable se règle sur place par n'importe qui ; sinon il faut en être responsable ou admin.
    local allowed = W.canManage(r, name) or (r.owner == nil and onSite(player, r))
    if not allowed then
        notify(player, r.name .. " : verrouill\195\169 par " .. tostring(r.owner))
        return
    end
    if NEEDS_SITE[op] and not onSite(player, r) then
        notify(player, "Il faut \195\170tre sur place")
        return
    end
    local fn = OPS[op]
    if not fn then return end
    fn(player, r, args, name)
    save()
end

-- ---------- Le journal suit aussi ce qui se passe ailleurs dans le mod ----------
-- Réparation : le premier qui répare un relais sans responsable en devient responsable.
local baseRepair = H.relayRepair
function H.relayRepair(player, args)
    local r = W.data().relays[args.id or ""]
    local was = r and r.repaired
    baseRepair(player, args)
    if r and not was then
        local name = LastSignal.playerName(player)
        S.relayEvent(r, "R\195\169par\195\169 par " .. name)
        if not r.owner then
            r.owner = name
            r.members = r.members or {}
            r.members[name] = true
            notify(player, "Tu es responsable de " .. r.name .. " (panneau du relais)")
        end
        save()
    end
end

local basePower = H.relayPower
function H.relayPower(player, args)
    local r = W.data().relays[args.id or ""]
    local was = r and r.powered
    basePower(player, args)
    if r and was ~= r.powered then
        S.relayEvent(r, r.powered and "Courant revenu" or "Coupure de courant")
        save()
    end
end

local baseJoin = H.relayJoin
function H.relayJoin(player, args)
    local r = W.data().relays[args.id or ""]
    local name = LastSignal.playerName(player)
    local was = r and r.members and r.members[name]
    baseJoin(player, args)
    if r and r.members and r.members[name] and not was then
        S.relayEvent(r, name .. " s'est connect\195\169 (mot de passe)")
        save()
    elseif r and not was then
        S.relayEvent(r, "Mauvais mot de passe essay\195\169")
        save()
    end
end

local baseHack = H.relayHack
function H.relayHack(player, args)
    local r = W.data().relays[args.id or ""]
    local before = r and r.intrusions and #r.intrusions or 0
    baseHack(player, args)
    if r and r.intrusions and #r.intrusions ~= before then
        local what = ({ listen = "\195\169coute", join = "connexion pirate", cut = "coupure \195\160 distance" })[args.action] or "intrusion"
        S.relayEvent(r, "ALERTE : " .. what .. " d\195\169tect\195\169e")
        save()
    end
end

-- Messages passés par chaque relais aujourd'hui (affiché dans le panneau).
local baseSms = H.sms
function H.sms(player, args)
    local _, _, relay = W.playerCoverage(player)
    baseSms(player, args)
    if relay then
        local day = LastSignal.survivalDays()
        if not relay.traffic or relay.traffic.day ~= day then relay.traffic = { day = day, n = 0 } end
        relay.traffic.n = relay.traffic.n + 1
    end
end

-- ---------- Puissance forte : le relais chauffe et peut tomber en panne ----------
-- Environ 1 chance sur 10 par jour de marche en puissance forte.
local function overheat()
    if isClient() then return end
    local changed = false
    for _, r in pairs(W.data().relays) do
        if (r.power or 2) == 3 and W.relayActive(r) and ZombRand(240) == 0 then
            if r.kind == "private" then r.off = true else r.repaired = false end
            S.relayEvent(r, "SURCHAUFFE : le relais s'est arr\195\170t\195\169")
            local owner = r.owner and S.findPlayer(r.owner)
            local text = "Surchauffe : le relais s'est arr\195\170t\195\169. Il faut le r\195\169parer."
            if owner then S.deliver(owner, r.name, text)
            elseif LastSignal.Companion then LastSignal.Companion.offlineAlert(r.owner, r.name, text) end
            changed = true
        end
    end
    if changed then save() end
end
Events.EveryHours.Add(overheat)
