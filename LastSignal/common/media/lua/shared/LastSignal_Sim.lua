-- Last Signal : les cartes SIM et les opérateurs.
-- La carte SIM porte le numéro de téléphone, l'opérateur et le code PIN.
-- Les contacts, les SMS, les photos et les notes restent dans le téléphone (décision d'Adi).
-- Une SIM est soit dans un téléphone (phone:getModData().sim), soit un objet "Carte SIM"
-- dans l'inventaire (item:getModData().sim). Les deux tables ont la même forme :
--   { number = "555-2345", op = "ameriglobe", pin = "1234" ou nil, unlocked = true/nil,
--     tries = 3, blocked = true/nil, sent = nom du joueur qui l'a signalée au serveur }
-- Chaque opérateur a ses propres relais. Un relais d'un autre opérateur ne sert que si son
-- responsable a ouvert l'itinérance (panneau du relais > Réglages).
require "LastSignal_Config"

LastSignal.Sim = LastSignal.Sim or {}
local Sim = LastSignal.Sim

Sim.ITEM = "LastSignal.SimCard"
Sim.TRIES = 3

-- ---------- Les opérateurs ----------
-- Project France : vrais noms (décision d'Adi, 2026-12-10) ; en 1993, France Télécom (Itineris) et SFR.
-- Kentucky : AmeriGlobe (entreprise du jeu) et deux opérateurs inventés.
-- weight = part des relais de la carte qui appartiennent à cet opérateur (et des SIM trouvées).
Sim.OPERATORS = {
    kentucky = {
        { id = "ameriglobe", name = "AmeriGlobe", brand = "AMERIGLOBE", weight = 60 },
        { id = "knoxcell", name = "Knox Cellular", brand = "KNOX CELLULAR", weight = 25 },
        { id = "riverside", name = "Riverside Mobile", brand = "RIVERSIDE MOBILE", weight = 15 },
    },
    france = {
        { id = "ftelecom", name = "France T\195\169l\195\169com", brand = "FRANCE TELECOM", weight = 65 },
        { id = "sfr", name = "SFR", brand = "SFR", weight = 35 },
    },
}

-- La région du jeu : "france" sur la carte Project France, sinon "kentucky".
-- On demande à LastSignal.isFrance() (LastSignal_France.lua : option de partie FranceMode, carte, mods),
-- pour que la même option règle les objets français et les opérateurs. Sans ce fichier : nom des mods.
local regionCache = nil
function Sim.region()
    if regionCache then return regionCache end
    local france = false
    if LastSignal.isFrance then
        local ok, res = pcall(LastSignal.isFrance)
        france = ok and res == true
    else
        pcall(function()
            local mods = getActivatedMods()
            for i = 0, mods:size() - 1 do
                if string.find(string.lower(tostring(mods:get(i))), "projectfrance", 1, true) then france = true end
            end
        end)
    end
    local region = france and "france" or "kentucky"
    -- On ne retient la réponse qu'une fois la partie chargée (options de partie connues).
    if SandboxVars and getGameTime and getGameTime() then regionCache = region end
    return region
end

-- Oublie la région retenue (banc d'essai, changement d'option en cours de partie).
function Sim.resetRegion()
    regionCache = nil
end

function Sim.operators()
    return Sim.OPERATORS[Sim.region()] or Sim.OPERATORS.kentucky
end

-- Cherche un opérateur dans toutes les régions (une SIM garde son opérateur même ailleurs).
function Sim.operator(id)
    for _, list in pairs(Sim.OPERATORS) do
        for _, op in ipairs(list) do
            if op.id == id then return op end
        end
    end
    return nil
end

function Sim.opName(id)
    local op = Sim.operator(id)
    return op and op.name or tostring(id or "?")
end

-- Le nom en capitales, gravé sur les appareils (sans accents : plus sûr pour les polices du jeu).
function Sim.brand(id)
    local op = Sim.operator(id)
    return op and op.brand or "AMERIGLOBE"
end

-- Le premier opérateur de la région (celui du réseau d'origine).
function Sim.mainOperator()
    return Sim.operators()[1].id
end

-- Choix pondéré : n = nombre de 0 à 99 (hasard ou calcul fixe).
local function pick(n)
    local total = 0
    for _, op in ipairs(Sim.operators()) do total = total + op.weight end
    local target = n * total / 100
    local acc = 0
    for _, op in ipairs(Sim.operators()) do
        acc = acc + op.weight
        if target < acc then return op.id end
    end
    return Sim.mainOperator()
end

function Sim.randomOperator()
    return pick(ZombRand(100))
end

-- L'opérateur d'un relais. Les relais de la carte sans opérateur noté en reçoivent un, toujours
-- le même (calculé avec la position) : tous les joueurs voient le même résultat sans rien enregistrer.
-- nil = relais ouvert à toutes les SIM (camions, antennes et paraboles des joueurs).
function Sim.relayOperator(r)
    if r.op then return r.op end
    if r.kind == "hq" then return Sim.mainOperator() end
    if r.kind ~= "major" and r.kind ~= "minor" then return nil end
    local x, y = math.floor(r.x or 0), math.floor(r.y or 0)
    local n = LastSignal.mod(x * 7919 + y * 104729, 100)
    return pick(n)
end

-- ---------- Lire une SIM ----------
-- La SIM d'un téléphone, sans en créer (utilisable aussi côté serveur).
-- Renvoie : la SIM (ou nil), et true si on sait que le téléphone n'en a pas.
function Sim.peek(phone)
    if not phone then return nil, false end
    local d = phone:getModData()
    if d.sim then return d.sim, false end
    if d.simInit then return nil, true end
    -- Téléphone d'avant les SIM : son numéro devient celui de sa SIM (fait côté client).
    return nil, false
end

-- La SIM bloque-t-elle le réseau ? Renvoie la raison, ou nil si tout va bien.
function Sim.problem(sim)
    if not sim then return "Pas de carte SIM" end
    if sim.blocked then return "SIM bloqu\195\169e" end
    if sim.pin and not sim.unlocked then return "Code PIN requis" end
    return nil
end

-- Un nouveau numéro libre (555-2000 à 555-9999 ; 555-01XX = messages enregistrés de l'histoire).
function Sim.newNumber()
    local used = (LastSignal.World and LastSignal.World.data and LastSignal.World.data().numbers) or {}
    local n
    for _ = 1, 50 do
        n = "555-" .. tostring(2000 + ZombRand(8000))
        if not used[n] then break end
    end
    return n
end

-- Une SIM neuve. withPin : true = code PIN au hasard (souvent 0000 ou 1234, jamais changé).
function Sim.new(op, withPin)
    local sim = { number = Sim.newNumber(), op = op or Sim.randomOperator(), tries = Sim.TRIES }
    if withPin then
        local roll = ZombRand(100)
        if roll < 35 then sim.pin = "0000"
        elseif roll < 60 then sim.pin = "1234"
        else
            local code = tostring(ZombRand(10000))
            while string.len(code) < 4 do code = "0" .. code end
            sim.pin = code
        end
    end
    return sim
end
