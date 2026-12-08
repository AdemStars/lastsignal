-- Last Signal : une touche pour sortir le téléphone de sa poche (et le ranger), comme dans les serveurs RP.
-- Par défaut : flèche du haut. On la change dans Options > Mods > Last Signal.
-- Le téléphone est en bas à gauche de l'écran : rangé, seul son haut dépasse (heure, réseau) ;
-- la touche ou un clic dessus le fait monter (voir LS_Phone:tuck / untuck dans LastSignal_PhoneUI.lua).
require "LastSignal_PhoneUI"

local DEFAULT_KEY = Keyboard.KEY_UP
local keyOption, peekOption = nil, nil

-- Build 42 : les options des mods (une touche que le joueur peut changer).
if PZAPI and PZAPI.ModOptions and PZAPI.ModOptions.create then
    local options = PZAPI.ModOptions:create("LastSignal", "Last Signal")
    keyOption = options:addKeyBind("phoneKey", "Sortir / ranger le t\195\169l\195\169phone", DEFAULT_KEY,
        "Le t\195\169l\195\169phone monte en bas \195\160 gauche de l'\195\169cran.")
    peekOption = options:addTickBox("phonePeek", "T\195\169l\195\169phone rang\195\169 visible en bas \195\160 gauche", true,
        "Le haut du t\195\169l\195\169phone d\195\169passe (heure et r\195\169seau). Un clic dessus le sort.")
end

local function peekEnabled()
    if peekOption and peekOption.getValue then return peekOption:getValue() ~= false end
    return true
end

local function phoneKey()
    if keyOption and keyOption.getValue then return keyOption:getValue() end
    return DEFAULT_KEY
end

-- Le téléphone à sortir : celui qu'on tient en main, sinon le dernier utilisé, sinon le plus chargé.
-- skipOff = laisser de côté les téléphones éteints (bouton Éteindre).
local function pickPhone(player, skipOff)
    local best, bestScore, any = nil, -1, false
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        any = true
        local battery = LastSignal.getBattery(phone)
        if battery > 0 and not (skipOff and phone:getModData().off) and LastSignal.phoneWorks(phone) then
            local score = battery + (phone:getModData().lastOpen or 0) * 10
            if player:getPrimaryHandItem() == phone or player:getSecondaryHandItem() == phone then score = score + 1000000000 end
            if score > bestScore then best, bestScore = phone, score end
        end
    end
    return best, any
end
LastSignal.pickPhone = pickPhone

function LastSignal.togglePhone(player)
    local win = LastSignal.window
    if win and win:getIsVisible() and not win.closeAfterSlide then
        if win.tucked then win:untuck() else win:tuck() end
        return
    end
    local phone, any = pickPhone(player)
    if not phone then
        player:Say(any and "Mon t\195\169l\195\169phone est d\195\169charg\195\169 ou en panne." or "Je n'ai pas de t\195\169l\195\169phone sur moi.")
        return
    end
    LastSignal.openPhone(phone, player)
end

local function onKeyPressed(key)
    if key ~= phoneKey() then return end
    local player = getSpecificPlayer(0)
    if not player or player:isDead() then return end
    -- Pas pendant qu'on écrit dans le téléphone.
    if LastSignal.window and LastSignal.window.asking then return end
    LastSignal.togglePhone(player)
end
Events.OnKeyPressed.Add(onKeyPressed)

-- Toujours un téléphone qui dépasse en bas à gauche quand on en a un (allumé et chargé).
local nextCheck = 0
local function autoPeek()
    local now = getTimestampMs()
    if now < nextCheck then return end
    nextCheck = now + 1500
    if LastSignal.window or not peekEnabled() then return end
    local player = getSpecificPlayer(0)
    if not player or player:isDead() then return end
    local phone = pickPhone(player, true)
    if phone then LastSignal.openPhone(phone, player, true) end
end
Events.OnTick.Add(autoPeek)
