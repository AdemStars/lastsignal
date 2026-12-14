-- Last Signal : partage de position sur le Nokia 2110 (menu "Position").
-- Le Nokia n'a pas de GPS : il envoie la zone de son relais (à 150 m près) et lit les positions
-- reçues en texte (rue la plus proche, distance, direction).
--   Envoyer ma position / Partager 1 h / Partager jusqu'au matin / Arrêter / Amis / Balise SOS
-- Touches : 2 / 8 = monter / descendre, touche de gauche = Choisir, touche de droite = Retour.
require "LastSignal_UI_Nokia"
require "LastSignal_PosClient"

local Nokia = LastSignal.UI.nokia
local P = LastSignal.Pos
local SMS = LastSignal.SMS
local line, list, softLabels = Nokia.line, Nokia.list, Nokia.softLabels

local function para(win, text, first, last)
    local n = first
    for _, l in ipairs(win:wrap(text, UIFont.Medium, Nokia.SW - 8)) do
        if n > last then break end
        line(win, l, n)
        n = n + 1
    end
end

-- Le menu Position.
local ACTIONS = {
    { label = "Envoyer ma pos.", act = "send" },
    { label = "Partager 1 h", act = "hour" },
    { label = "Partager -> 8 h", act = "morning" },
    { label = "Arr\195\170ter partage", act = "stop" },
    { label = "Amis", act = "friends" },
    { label = "Balise SOS", act = "sos" },
}

Nokia.apps.n_pos = {
    draw = function(win)
        local items = {}
        for i, a in ipairs(ACTIONS) do items[i] = a.label end
        list(win, "POSITION", items)
        softLabels(win, "Choisir", "Retour")
    end,
    left = function(win)
        local a = ACTIONS[win.sel]
        if not a then return end
        local p = win.player
        if a.act == "friends" then
            P.refresh(p)
            win:open("n_friends")
        elseif a.act == "sos" then
            local ok, why = P.sos(p, "Besoin d'aide")
            win:toast(ok and "Balise SOS" or why)
        elseif a.act == "stop" then
            -- Arrêter tous mes partages en direct (contacts et groupe).
            local n = 0
            for _, s in ipairs(P.myShares(p)) do
                local k, t = string.sub(s.key, 1, 1), string.sub(s.key, 3)
                if k == "g" then P.shareGroup(p, t, false) else P.share(p, t, "stop") end
                n = n + 1
            end
            win:toast(n > 0 and "Partage arr\195\170t\195\169" or "Aucun partage")
        else
            win.posAction = a.act
            win:open("n_pos_to")
        end
    end,
}

-- Choisir à qui envoyer (contacts avec un numéro).
local function numberContacts(win)
    local t = {}
    for _, ct in ipairs(SMS.contacts(win.player)) do
        if LastSignal.isNumber(ct.number) then table.insert(t, ct) end
    end
    return t
end

Nokia.apps.n_pos_to = {
    draw = function(win)
        local names = {}
        for i, ct in ipairs(numberContacts(win)) do names[i] = ct.name end
        list(win, "A QUI ?", names, "Aucun contact")
        softLabels(win, #names > 0 and "Envoyer" or nil, "Retour")
    end,
    left = function(win)
        local ct = numberContacts(win)[win.sel]
        if not ct then return end
        local ok, why
        if win.posAction == "send" then
            ok, why = P.sendMyPos(win.player, ct.number)
        else
            ok, why = P.share(win.player, ct.number, win.posAction)
        end
        win:toast(ok and "Envoy\195\169" or why)
        if ok then win:back() end
    end,
}

-- Les amis qui me partagent leur position.
local function friends(win)
    local list2 = {}
    for _, pr in ipairs(P.view(win.player).people) do table.insert(list2, pr) end
    local px, py = win.player:getX(), win.player:getY()
    table.sort(list2, function(a, b)
        if (a.sos ~= nil) ~= (b.sos ~= nil) then return a.sos ~= nil end
        return LastSignal.distance(px, py, a.x, a.y) < LastSignal.distance(px, py, b.x, b.y)
    end)
    return list2
end

Nokia.apps.n_friends = {
    draw = function(win)
        local items = {}
        for i, pr in ipairs(friends(win)) do
            local d = LastSignal.distance(win.player:getX(), win.player:getY(), pr.x, pr.y)
            items[i] = (pr.sos and "SOS " or "") .. P.label(win.player, pr) .. " " .. LastSignal.distanceText(d)
        end
        list(win, "AMIS", items, "Personne")
        softLabels(win, #items > 0 and "Voir" or nil, "Retour")
    end,
    left = function(win)
        local pr = friends(win)[win.sel]
        if not pr then return end
        win.personName = pr.name
        win:open("n_friend")
    end,
}

Nokia.apps.n_friend = {
    draw = function(win)
        local p = win.player
        local pr = P.person(p, win.personName or "")
        if not pr then
            line(win, "AMI", 0, "center")
            para(win, "Ne partage plus sa position.", 2, 4)
            softLabels(win, nil, "Retour")
            return
        end
        line(win, win:ellipsis(P.label(p, pr), UIFont.Medium, Nokia.SW - 8), 0, "center")
        line(win, P.whereText(p, pr.x, pr.y, pr.approx), 1)
        para(win, P.placeText(pr.x, pr.y), 2, 3)
        line(win, (pr.off and "\195\137teint " or "Vu ") .. P.ago(pr.h), 4)
        if pr.sos then line(win, "SOS !", 5) end
        local following = P.followed(p) == pr.name
        softLabels(win, following and "Oublier" or "Suivre", "Retour")
    end,
    left = function(win)
        local p = win.player
        if P.followed(p) == win.personName then
            P.setFollow(p, nil)
            win:toast("Suivi arr\195\170t\195\169")
        else
            P.setFollow(p, win.personName)
            win:toast("Sur la montre")
        end
    end,
}
