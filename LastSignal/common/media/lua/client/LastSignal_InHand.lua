-- Last Signal : le téléphone dans la main du personnage.
-- Quand on sort le téléphone (écran allumé, pas rangé), le personnage le prend dans
-- une main libre : on voit alors le modèle 3D du téléphone dans sa main.
-- Quand on le range ou qu'on le ferme, il le remet dans l'inventaire
-- (seulement si c'est nous qui l'avions mis en main, et pas si la lampe est allumée).
-- Option de la partie : "Téléphone en main quand on l'utilise" (LastSignal.PhoneInHand).
require "LastSignal_Config"
require "TimedActions/ISTimedActionQueue"
require "TimedActions/ISEquipWeaponAction"
require "TimedActions/ISUnequipAction"

LastSignal.InHand = LastSignal.InHand or {}
local H = LastSignal.InHand

local EQUIP_TIME = 15      -- rapide : on sort juste le téléphone de la poche
local CHECK_EVERY = 10     -- vérification toutes les 10 images
local RETRY_MS = 4000      -- si le personnage est occupé, on réessaie pendant 4 s

local function inHand(p, item)
    return p:getPrimaryHandItem() == item or p:getSecondaryHandItem() == item
end

-- Le téléphone est-il "sorti" (à l'écran, pas rangé, pas en train de partir) ?
local function phoneOut(w)
    if not w or not w.phone or not w:getIsVisible() then return false end
    if w.tucked then return false end
    if w.sliding and w.closeAfterSlide then return false end
    return true
end

local function busy(p)
    if p:isAiming() then return true end
    local q = LastSignal.call(p, "getCharacterActions")
    if q and not q:isEmpty() then return true end
    return false
end

local function equip(p, item)
    -- Main libre : d'abord la main gauche (on garde l'arme dans la main droite),
    -- sinon la main droite. Arme à deux mains : on ne touche à rien.
    local primary
    if p:getSecondaryHandItem() == nil then
        primary = false
    elseif p:getPrimaryHandItem() == nil then
        primary = true
    else
        return false
    end
    -- Le téléphone peut être dans un sac : le jeu demande de le mettre d'abord dans l'inventaire.
    if ISInventoryPaneContextMenu and ISInventoryPaneContextMenu.transferIfNeeded then
        ISInventoryPaneContextMenu.transferIfNeeded(p, item)
    end
    ISTimedActionQueue.add(ISEquipWeaponAction:new(p, item, EQUIP_TIME, primary, false))
    return true
end

local tick = 0
local function update()
    tick = tick + 1
    if tick < CHECK_EVERY then return end
    tick = 0
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    local w = LastSignal.window
    local out = phoneOut(w)

    if out and LastSignal.option("PhoneInHand", true) then
        local phone = w.phone
        if H.window ~= w or H.phone ~= phone then
            -- Nouveau téléphone sorti : on essaie de le prendre en main.
            H.window, H.phone, H.since, H.done = w, phone, getTimestampMs(), false
        end
        if H.done then return end
        if inHand(p, phone) then H.done = true; return end
        if getTimestampMs() - H.since > RETRY_MS then H.done = true; return end
        if busy(p) then return end
        if equip(p, phone) then H.auto = phone end
        H.done = true
        return
    end

    -- Téléphone rangé ou fermé.
    H.window, H.phone = nil, nil
    local auto = H.auto
    if auto then
        if busy(p) then return end
        H.auto = nil
        -- Lampe allumée : on la laisse en main (elle n'éclaire qu'en main).
        if inHand(p, auto) and not auto:isActivated() then
            ISTimedActionQueue.add(ISUnequipAction:new(p, auto, EQUIP_TIME))
        end
    end
end

Events.OnTick.Add(update)
