-- Last Signal : livres audio et musique (lot 3).
-- Un livre audio dure 3 heures de jeu. La première écoute complète donne de l'XP
-- (moins qu'un vrai livre) ; on ne peut gagner l'XP qu'une fois par livre et par personnage.
-- Sans écouteurs, le son sort du haut-parleur : il fait du bruit et attire les zombies.
require "LastSignal_UI_Smartphone"

local APPS = LastSignal.SmartApps
local U = LastSignal.SmartUI

LastSignal.Media = LastSignal.Media or {}
local M = LastSignal.Media

M.BOOK_MINUTES = 180   -- durée d'un livre audio (minutes de jeu)
M.BOOK_XP = 60         -- XP gagnée à la fin (une seule fois)

-- Livre audio -> compétence du jeu.
M.BOOKS = {
    ["LastSignal.AudioBook_Carpentry"]   = { label = "Menuiserie",     perk = "Woodwork" },
    ["LastSignal.AudioBook_Cooking"]     = { label = "Cuisine",        perk = "Cooking" },
    ["LastSignal.AudioBook_Farming"]     = { label = "Agriculture",    perk = "Farming" },
    ["LastSignal.AudioBook_FirstAid"]    = { label = "Premiers soins", perk = "Doctor" },
    ["LastSignal.AudioBook_Electricity"] = { label = "\195\137lectricit\195\169",    perk = "Electricity" },
    ["LastSignal.AudioBook_Mechanics"]   = { label = "M\195\169canique",      perk = "Mechanics" },
    ["LastSignal.AudioBook_Tailoring"]   = { label = "Couture",        perk = "Tailoring" },
    ["LastSignal.AudioBook_Fishing"]     = { label = "P\195\170che",          perk = "Fishing" },
    ["LastSignal.AudioBook_Trapping"]    = { label = "Pi\195\169geage",       perk = "Trapping" },
    ["LastSignal.AudioBook_Foraging"]    = { label = "Cueillette",     perk = "PlantScavenging" },
    ["LastSignal.AudioBook_Metalwork"]   = { label = "M\195\169tallurgie",    perk = "MetalWelding" },
}

-- Morceaux de musique (titres inventés pour le mod).
M.TRACKS = {
    "Route 31 au cr\195\169puscule", "N\195\169ons de Louisville", "Cassette n\194\1767", "Rivi\195\168re Ohio",
    "Dernier bus pour Muldraugh", "Station-service 24h", "\195\137t\195\169 93", "Radio du dimanche",
}

function M.state(player)
    local md = player:getModData()
    md.LastSignalMedia = md.LastSignalMedia or { listened = {} }
    md.LastSignalMedia.listened = md.LastSignalMedia.listened or {}
    return md.LastSignalMedia
end

function M.playing(player)
    return M.state(player).kind ~= nil
end

function M.stop(player)
    local s = M.state(player)
    s.kind, s.id, s.label, s.progress = nil, nil, nil, nil
end

function M.playBook(player, fullType)
    local s = M.state(player)
    local book = M.BOOKS[fullType]
    if not book then return end
    s.kind, s.id, s.label = "book", fullType, book.label
    s.progress = s.bookProgress and s.bookProgress[fullType] or 0
end

function M.playMusic(player, index)
    local s = M.state(player)
    s.kind, s.id, s.label, s.progress = "music", index, M.TRACKS[index], 0
end

local function hasEarphones(player)
    return player:getInventory():containsTypeRecurse("LastSignal.Earphones")
end

-- Un téléphone allumable sur le joueur (smartphone, ou Nokia avec une cartouche mémoire).
local function smartphone(player)
    for _, phone in ipairs(LastSignal.findPhones(player)) do
        if LastSignal.getBattery(phone) > 0 and not phone:getModData().broken then return phone end
    end
    return nil
end

-- Toutes les minutes de jeu : avancer la lecture.
local function tick()
    local player = getPlayer()
    if not player or not M.playing(player) then return end
    local s = M.state(player)
    local phone = smartphone(player)
    if not phone then
        M.stop(player)
        LastSignal.notify(player, "Lecture arr\195\170t\195\169e : batterie vide")
        return
    end
    LastSignal.setBattery(phone, LastSignal.getBattery(phone) - 0.0003)

    -- Sans écouteurs : du bruit qui attire les zombies proches.
    if not hasEarphones(player) and ZombRand(5) == 0 then
        pcall(addSound, player, player:getX(), player:getY(), player:getZ(), 12, 12)
    end

    if s.kind == "book" then
        if not player:getInventory():containsTypeRecurse(s.id) then M.stop(player) return end
        s.progress = (s.progress or 0) + 1 / M.BOOK_MINUTES
        s.bookProgress = s.bookProgress or {}
        s.bookProgress[s.id] = s.progress
        if s.progress >= 1 then
            local book = M.BOOKS[s.id]
            if not s.listened[s.id] then
                s.listened[s.id] = true
                local perk = LastSignal.try(function() return Perks[book.perk] end)
                if perk then LastSignal.addXP(player, perk, M.BOOK_XP) end
                LastSignal.notify(player, "Livre audio termin\195\169 : " .. book.label .. " (+XP)")
            else
                LastSignal.notify(player, "Livre audio termin\195\169 (d\195\169j\195\160 \195\169cout\195\169 : pas d'XP)")
            end
            LastSignal.reduceBoredom(player, 15)
            s.bookProgress[s.id] = 0
            M.stop(player)
        end
    elseif s.kind == "music" then
        s.progress = (s.progress or 0) + 1 / 4  -- un morceau dure 4 minutes de jeu
        if s.progress >= 1 then
            s.progress = 0
            s.id = (s.id % #M.TRACKS) + 1
            s.label = M.TRACKS[s.id]
        end
        if getGameTime():getMinutes() % 10 == 0 then LastSignal.reduceBoredom(player, 3) end
    end
end
Events.EveryOneMinute.Add(tick)

-- ---------- Écrans ----------
local function nowPlaying(win, st, pal, y)
    local s = M.state(win.player)
    if not s.kind then return y end
    U.card(win, st, pal, y, 86)
    win:text(s.kind == "book" and "Livre audio en cours" or "Musique en cours", st.sx + 28, y + 8, st.accent, UIFont.Small)
    win:text(win:ellipsis(s.label or "", UIFont.Medium, st.sw - 60), st.sx + 28, y + 26, pal.text, UIFont.Medium)
    local barW = st.sw - 56
    win:rect(st.sx + 28, y + 54, barW, 4, pal.line)
    win:rect(st.sx + 28, y + 54, barW * math.min(1, s.progress or 0), 4, st.accent)
    win:text("Stop", st.sx + st.sw - 28, y + 64, U.RED, UIFont.Small, "right")
    win:zone(st.sx + st.sw - 80, y + 60, 60, 24, function(w2) M.stop(w2.player) end)
    if not hasEarphones(win.player) then
        win:text("Pas d'\195\169couteurs : \195\167a fait du bruit !", st.sx + 28, y + 64, U.RED, UIFont.Small)
    end
    return y + 94
end

APPS.audiobooks = { label = "Livres audio", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Livres audio")
    y = nowPlaying(win, st, pal, y)
    local s = M.state(win.player)
    local rows = {}
    local inv = win.player:getInventory()
    for fullType, book in pairs(M.BOOKS) do
        if inv:containsTypeRecurse(fullType) then
            local done = s.listened[fullType] and "\195\169cout\195\169" or "nouveau"
            local p = s.bookProgress and s.bookProgress[fullType] or 0
            table.insert(rows, { title = book.label, sub = done .. (p > 0 and (" \194\183 " .. math.floor(p * 100) .. " %") or ""),
                right = "Lire", fn = function(w2, ft) M.playBook(w2.player, ft) end, arg = fullType })
        end
    end
    table.sort(rows, function(a, b) return a.title < b.title end)
    y = U.list(win, st, pal, y, rows, "Aucun livre audio sur toi. On en trouve dans les maisons et les librairies.")
    U.note(win, st, pal, U.bottom(st) - 34, "XP une seule fois par livre. Garde des \195\169couteurs sur toi.", true)
end }

APPS.music = { label = "Musique", draw = function(win, st, pal)
    local y = U.header(win, st, pal, "Musique")
    y = nowPlaying(win, st, pal, y)
    local rows = {}
    for i, t in ipairs(M.TRACKS) do
        table.insert(rows, { title = t, right = "\195\137couter", fn = function(w2, n) M.playMusic(w2.player, n) end, arg = i })
    end
    U.list(win, st, pal, y, rows)
end }
