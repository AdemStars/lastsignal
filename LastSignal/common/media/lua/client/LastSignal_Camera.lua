-- Last Signal : l'appareil photo des smartphones (vraies photos pour l'app Instants).
-- Comment ça marche :
--   1. on cache toute l'interface (comme la touche "Cacher l'interface" du jeu) ;
--   2. on demande au jeu une capture d'écran (Core:TakeFullScreenshot), enregistrée dans Zomboid\Screenshots ;
--   3. on remet l'interface, puis on attend que le fichier soit écrit ;
--   4. l'image est relue comme une texture (getTexture accepte un chemin complet) et affichée dans le téléphone.
-- Les photos restent dans Zomboid\Screenshots : on peut aussi les regarder en dehors du jeu.
-- En multijoueur, l'image n'existe que sur l'ordinateur du photographe : les autres voient la fiche
-- (lieu, zombies en vue), comme avant.
require "LastSignal_Config"

local C = {}
LastSignal.Camera = C

local HIDE_MS = 120      -- attente après avoir caché l'interface (le temps d'afficher une image sans elle)
local RESTORE_MS = 450   -- l'interface revient
local SETTLE_MS = 900    -- le fichier existe : on laisse le temps de finir de l'écrire
local TIMEOUT_MS = 12000

local job = nil
local cache = {}

local function now() return getTimestampMs() end

-- Dossier des captures d'écran du jeu (Zomboid\Screenshots).
function C.dir()
    if C.DIR then return C.DIR end
    local base = Core and Core.getMyDocumentFolder and Core.getMyDocumentFolder()
    if not base then return nil end
    local sep = (getFileSeparator and getFileSeparator()) or "/"
    C.DIR = base .. sep .. "Screenshots" .. sep
    return C.DIR
end

function C.path(name)
    local d = C.dir()
    return d and (d .. name) or nil
end

local function exists(name)
    local p = C.path(name)
    if not p or not fileExists then return false end
    local ok, res = pcall(fileExists, p)
    return ok and res == true
end

function C.busy()
    return job ~= nil
end

-- Prend une photo. onDone(nomDuFichier) quand elle est prête, onDone(nil) si c'est impossible.
function C.take(onDone)
    if job then return false end
    if not C.dir() then
        onDone(nil)
        return false
    end
    job = { name = "lastsignal_" .. tostring(getTimestampMs()) .. ".png", t0 = now(), phase = 1, onDone = onDone }
    -- On ne cache l'interface que si elle est visible (le joueur a pu la cacher lui-même).
    job.hid = ISUIHandler and ISUIHandler.allUIVisible ~= false and ISUIHandler.setVisibleAllUI ~= nil
    if job.hid then pcall(ISUIHandler.setVisibleAllUI, false) end
    return true
end

local function finish(name)
    local j = job
    job = nil
    if j and j.onDone then j.onDone(name) end
end

local function restoreUI(j)
    if j.hid and not j.restored then
        j.restored = true
        pcall(ISUIHandler.setVisibleAllUI, true)
    end
end

local function update()
    local j = job
    if not j then return end
    local t = now() - j.t0
    if j.phase == 1 and t >= HIDE_MS then
        j.phase = 2
        local core = getCore()
        local ok = false
        if core and core.TakeFullScreenshot then
            ok = pcall(function() core:TakeFullScreenshot(j.name) end)
        end
        if not ok and takeScreenshot then
            ok = pcall(takeScreenshot, j.name)
        end
        if not ok then
            restoreUI(j)
            finish(nil)
            return
        end
    elseif j.phase == 2 and t >= RESTORE_MS then
        restoreUI(j)
        getSoundManager():playUISound("UIToggleTickBox")
        j.phase = 3
    elseif j.phase == 3 then
        if exists(j.name) then
            j.seen = j.seen or now()
            if now() - j.seen >= SETTLE_MS then finish(j.name) end
        elseif t > TIMEOUT_MS then
            finish(nil)
        end
    end
end
-- À chaque image (même jeu en pause) ; OnTick en secours.
if Events.OnRenderTick then Events.OnRenderTick.Add(update) end
Events.OnTick.Add(update)

-- Image d'une photo (nil si le fichier n'est pas sur cet ordinateur).
-- getTexture garde en mémoire les fichiers introuvables : on vérifie d'abord que le fichier existe.
function C.texture(name)
    if not name then return nil end
    local v = cache[name]
    if v ~= nil then return v or nil end
    if job and job.name == name then return nil end
    if not exists(name) then
        cache[name] = false
        return nil
    end
    local ok, tex = pcall(getTexture, C.path(name))
    cache[name] = (ok and tex) or false
    return cache[name] or nil
end
