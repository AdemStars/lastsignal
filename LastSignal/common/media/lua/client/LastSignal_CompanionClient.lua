-- Last Signal : l'app compagnon, côté joueur.
-- Chaque minute de jeu, on envoie au serveur l'état du téléphone qu'on porte (batterie, réseau, derniers SMS).
-- Le serveur l'écrit dans un fichier pour le programme compagnon (voir server/LastSignal_Companion.lua).
-- On n'envoie que si quelque chose a changé, ou toutes les 10 minutes de jeu.
require "LastSignal_Config"
require "LastSignal_World"
require "LastSignal_SMS"

local SMS = LastSignal.SMS
local lastKey, minutes = nil, 0

local function percent(b)
    if b <= 0 then return 0 end
    return math.max(1, math.floor(b * 100 + 0.5)) -- une batterie presque vide affiche 1 %, pas 0
end

-- L'état du téléphone actif, en petite table simple (elle passe par le réseau du jeu).
local function phoneState(player)
    local phone = SMS.activePhone(player)
    if not phone then
        return { model = "", battery = 0, works = false, bars = 0, unread = 0, msgs = {} }
    end
    local info = LastSignal.getModel(phone)
    local battery = percent(LastSignal.getBattery(phone))
    local works = LastSignal.phoneWorks(phone) and true or false
    local state = {
        model = info and info.model or "", battery = battery, works = works,
        bars = 0, unread = 0, msgs = {},
        number = LastSignal.phoneNumber(phone, player),
    }
    -- Téléphone éteint (batterie vide ou cassé) : on n'en dit pas plus.
    if battery <= 0 or not works then return state end
    state.bars = LastSignal.signalBars(player) or 0
    state.net = LastSignal.networkName(player) or LastSignal.noNetworkReason(player)
    state.unread = SMS.unreadCount(player)
    -- Les 10 derniers messages, du plus récent au plus ancien.
    local msgs = SMS.phoneData(phone).msgs
    for i = #msgs, math.max(1, #msgs - 9), -1 do
        local m = msgs[i]
        table.insert(state.msgs, { c = SMS.displayName(player, m.c, phone), me = m.me, h = m.h,
            x = string.sub(tostring(m.x or ""), 1, 300) })
    end
    return state
end

-- Une "empreinte" de l'état, pour savoir s'il a changé.
local function keyOf(s)
    local parts = { s.model, s.battery, tostring(s.works), s.bars, tostring(s.net), tostring(s.number), s.unread }
    for _, m in ipairs(s.msgs) do table.insert(parts, tostring(m.h) .. tostring(m.x)) end
    return table.concat(parts, ";")
end

local function everyMinute()
    if not LastSignal.option("Companion", false) then return end
    local player = getPlayer()
    if not player or player:isDead() then return end
    minutes = minutes + 1
    local state = phoneState(player)
    local key = keyOf(state)
    if key ~= lastKey or minutes >= 10 then
        lastKey, minutes = key, 0
        LastSignal.send(player, "companionState", state)
    end
end
Events.EveryOneMinute.Add(everyMinute)
