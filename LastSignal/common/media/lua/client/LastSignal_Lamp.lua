-- Last Signal : la lampe du téléphone éclaire en lumière froide (blanc bleuté, comme une LED).
-- Le faisceau du jeu (LightStrength / LightDistance dans le script des objets) n'a pas de couleur :
-- on ajoute donc une petite lumière bleutée devant le joueur, qui le suit quand il bouge.
require "LastSignal_Config"

LastSignal.Lamp = LastSignal.Lamp or {}
local L = LastSignal.Lamp

L.COLOR = { r = 0.72, g = 0.84, b = 1.0 } -- blanc froid
L.RADIUS = 7                               -- en cases
L.AHEAD = 3                                -- la lumière est posée 3 cases devant le joueur

local light, lx, ly, lz
local broken = false -- si le jeu refuse nos lumières, on arrête d'essayer

local function remove()
    if light then
        local l = light
        pcall(function() getCell():removeLamppost(l) end)
    end
    light, lx, ly, lz = nil, nil, nil, nil
end
L.remove = remove

-- Le téléphone en main, lampe allumée et batterie pas vide ?
function L.activePhone(player)
    for _, it in ipairs({ player:getPrimaryHandItem(), player:getSecondaryHandItem() }) do
        if it and LastSignal.getModel(it) and it:isActivated() and LastSignal.getBattery(it) > 0 then return it end
    end
    return nil
end

local function update()
    if broken then return end
    local p = getPlayer()
    if not p or p:isDead() or not L.activePhone(p) then
        if light then remove() end
        return
    end
    local fx, fy = 0, 0
    local dir = LastSignal.call(p, "getForwardDirection")
    if dir then fx, fy = dir:getX(), dir:getY() end
    local x = math.floor(p:getX() + fx * L.AHEAD)
    local y = math.floor(p:getY() + fy * L.AHEAD)
    local z = math.floor(p:getZ())
    if light and x == lx and y == ly and z == lz then return end
    remove()
    local ok = pcall(function()
        light = IsoLightSource.new(x, y, z, L.COLOR.r, L.COLOR.g, L.COLOR.b, L.RADIUS)
        getCell():addLamppost(light)
    end)
    if not ok then
        broken = true
        light = nil
        print("[LastSignal] Lumi\195\168re froide de la lampe indisponible (le faisceau normal reste).")
        return
    end
    lx, ly, lz = x, y, z
end

Events.OnTick.Add(update)
-- Mort du joueur : on ne laisse pas de lumière derrière lui.
if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function() remove() end) end
