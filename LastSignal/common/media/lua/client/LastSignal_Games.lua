-- Last Signal : les mini-jeux (lot 8), dessinés par nous.
--   Blocs         : des blocs qui tombent, on complète des lignes.
--   Casse-briques : une balle, une raquette, des briques.
--   Réussite      : une patience simple (on enlève les cartes qui se suivent).
-- Chaque partie terminée fait baisser l'ennui du personnage.
-- Les jeux marchent sur les smartphones (app Jeux) et sur l'ordinateur (Bastion OS).
-- "win" = la fenêtre qui dessine (téléphone ou ordinateur) : elle a rect, text, zone, getMouseX.
require "LastSignal_Config"

LastSignal.Games = LastSignal.Games or {}
local Games = LastSignal.Games

local function c(r, g, b) return { r = r, g = g, b = b, a = 1 } end
local COLORS = { c(0.9, 0.3, 0.3), c(0.3, 0.7, 0.9), c(0.95, 0.8, 0.3), c(0.5, 0.85, 0.4),
                 c(0.7, 0.45, 0.9), c(0.95, 0.55, 0.2), c(0.4, 0.5, 0.95) }
local WHITE, DARK = c(1, 1, 1), c(0.1, 0.11, 0.12)

local function finish(player, points)
    LastSignal.reduceBoredom(player, math.min(30, 8 + points))
end

-- Bouton générique (fond + texte + zone).
local function button(win, x, y, w, h, label, fn, arg, theme)
    win:rect(x, y, w, h, theme.button)
    win:text(label, x + w / 2, y + h / 2 - 8, theme.buttonText, UIFont.Medium, "center")
    win:zone(x, y, w, h, fn, arg)
end

-- =====================================================================
-- Blocs
-- =====================================================================
local SHAPES = {
    { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 } },   -- I
    { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },   -- O
    { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 1, 1 } },   -- T
    { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } },   -- S
    { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } },   -- Z
    { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },   -- J
    { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },   -- L
}

local Blocks = {}
Games.blocks = Blocks

function Blocks.new()
    local g = { w = 10, h = 16, board = {}, score = 0, alive = true, last = getTimestampMs() }
    for y = 0, g.h - 1 do g.board[y] = {} end
    Blocks.spawn(g)
    return g
end

local function cells(p)
    local out = {}
    for _, b in ipairs(SHAPES[p.shape]) do
        local x, y = b[1], b[2]
        for _ = 1, p.rot % 4 do x, y = -y, x end  -- rotation d'un quart de tour
        table.insert(out, { p.x + x, p.y + y })
    end
    return out
end

local function fits(g, p)
    for _, cl in ipairs(cells(p)) do
        local x, y = cl[1], cl[2]
        if x < 0 or x >= g.w or y >= g.h then return false end
        if y >= 0 and g.board[y][x] then return false end
    end
    return true
end

function Blocks.spawn(g)
    g.piece = { shape = ZombRand(#SHAPES) + 1, rot = 0, x = 4, y = 0 }
    if not fits(g, g.piece) then g.alive = false end
end

local function lock(g, player)
    for _, cl in ipairs(cells(g.piece)) do
        if cl[2] >= 0 then g.board[cl[2]][cl[1]] = g.piece.shape end
    end
    -- Lignes pleines.
    local y = g.h - 1
    while y >= 0 do
        local full = true
        for x = 0, g.w - 1 do if not g.board[y][x] then full = false end end
        if full then
            for yy = y, 1, -1 do g.board[yy] = g.board[yy - 1] end
            g.board[0] = {}
            g.score = g.score + 1
        else
            y = y - 1
        end
    end
    Blocks.spawn(g)
    if not g.alive then finish(player, g.score * 2) end
end

function Blocks.move(g, dx, dy, rot, player)
    if not g.alive then return end
    local p = { shape = g.piece.shape, rot = g.piece.rot + (rot or 0), x = g.piece.x + dx, y = g.piece.y + dy }
    if fits(g, p) then g.piece = p return true end
    if dy > 0 then lock(g, player) end
    return false
end

function Blocks.update(g, player)
    local now = getTimestampMs()
    if g.alive and now - g.last >= math.max(150, 550 - g.score * 20) then
        g.last = now
        Blocks.move(g, 0, 1, 0, player)
    end
end

function Blocks.draw(win, g, x, y, w, h, theme, player)
    Blocks.update(g, player)
    local cell = math.floor(math.min(w / g.w, (h - 70) / g.h))
    local gx = x + (w - cell * g.w) / 2
    win:rect(gx, y, cell * g.w, cell * g.h, DARK)
    for yy = 0, g.h - 1 do
        for xx = 0, g.w - 1 do
            local v = g.board[yy][xx]
            if v then win:rect(gx + xx * cell + 1, y + yy * cell + 1, cell - 2, cell - 2, COLORS[v]) end
        end
    end
    if g.alive then
        for _, cl in ipairs(cells(g.piece)) do
            if cl[2] >= 0 then win:rect(gx + cl[1] * cell + 1, y + cl[2] * cell + 1, cell - 2, cell - 2, COLORS[g.piece.shape]) end
        end
    else
        win:text("Perdu ! Score " .. g.score, gx + cell * g.w / 2, y + cell * g.h / 2 - 10, WHITE, UIFont.Medium, "center")
    end
    win:text("Lignes : " .. g.score, x + w / 2, y + cell * g.h + 4, theme.text, UIFont.Small, "center")
    local by = y + cell * g.h + 24
    local bw = (w - 30) / 4
    local acts = { { "<", -1, 0, 0 }, { "o", 0, 0, 1 }, { "v", 0, 1, 0 }, { ">", 1, 0, 0 } }
    for i, a in ipairs(acts) do
        button(win, x + (i - 1) * (bw + 10), by, bw, 40, a[1], function(w2, act)
            local gg = w2.game
            if not gg then return end
            if not gg.alive then w2.game = Blocks.new() return end
            if act[3] == 1 then
                while Blocks.move(gg, 0, 1, 0, w2.player) do end
            else
                Blocks.move(gg, act[2], 0, act[4], w2.player)
            end
        end, a, theme)
    end
end

-- =====================================================================
-- Casse-briques
-- =====================================================================
local Breakout = {}
Games.breakout = Breakout

function Breakout.new()
    local g = { W = 200, H = 240, px = 80, pw = 40, bx = 100, by = 200, vx = 0, vy = 0, launched = false,
        lives = 3, score = 0, bricks = {}, last = getTimestampMs(), alive = true }
    for row = 0, 4 do
        for col = 0, 7 do
            table.insert(g.bricks, { x = 4 + col * 24, y = 20 + row * 12, w = 22, h = 10, color = row + 1 })
        end
    end
    return g
end

function Breakout.update(g, player)
    local now = getTimestampMs()
    local dt = math.min(50, now - g.last) / 1000
    g.last = now
    if not g.alive then return end
    if not g.launched then
        g.bx, g.by = g.px + g.pw / 2, g.H - 22
        return
    end
    g.bx, g.by = g.bx + g.vx * dt, g.by + g.vy * dt
    if g.bx < 3 then g.bx, g.vx = 3, math.abs(g.vx) end
    if g.bx > g.W - 3 then g.bx, g.vx = g.W - 3, -math.abs(g.vx) end
    if g.by < 3 then g.by, g.vy = 3, math.abs(g.vy) end
    -- Raquette.
    if g.vy > 0 and g.by >= g.H - 16 and g.by <= g.H - 8 and g.bx >= g.px - 3 and g.bx <= g.px + g.pw + 3 then
        g.vy = -math.abs(g.vy)
        g.vx = (g.bx - (g.px + g.pw / 2)) * 4
    end
    -- Briques.
    for i = #g.bricks, 1, -1 do
        local b = g.bricks[i]
        if g.bx >= b.x and g.bx <= b.x + b.w and g.by >= b.y and g.by <= b.y + b.h then
            table.remove(g.bricks, i)
            g.vy = -g.vy
            g.score = g.score + 1
            break
        end
    end
    if #g.bricks == 0 then g.alive = false ; g.won = true ; finish(player, g.score) end
    -- Balle perdue.
    if g.by > g.H then
        g.lives = g.lives - 1
        g.launched = false
        if g.lives <= 0 then g.alive = false ; finish(player, g.score) end
    end
end

function Breakout.draw(win, g, x, y, w, h, theme, player)
    local scale = math.min(w / g.W, (h - 60) / g.H)
    local ox = x + (w - g.W * scale) / 2
    -- La raquette suit la souris quand elle est au-dessus du jeu.
    local mx = LastSignal.call(win, "getMouseX")
    if mx and mx >= ox and mx <= ox + g.W * scale then
        g.px = math.max(0, math.min(g.W - g.pw, (mx - ox) / scale - g.pw / 2))
    end
    Breakout.update(g, player)
    win:rect(ox, y, g.W * scale, g.H * scale, DARK)
    for _, b in ipairs(g.bricks) do
        win:rect(ox + b.x * scale, y + b.y * scale, b.w * scale, b.h * scale, COLORS[b.color])
    end
    win:rect(ox + g.px * scale, y + (g.H - 12) * scale, g.pw * scale, 4 * scale, WHITE)
    win:rect(ox + (g.bx - 3) * scale, y + (g.by - 3) * scale, 6 * scale, 6 * scale, COLORS[3])
    win:text("Briques : " .. g.score .. "   Vies : " .. g.lives, x + w / 2, y + g.H * scale + 4, theme.text, UIFont.Small, "center")
    if not g.alive then
        win:text(g.won and "Gagn\195\169 !" or "Perdu !", x + w / 2, y + g.H * scale / 2, WHITE, UIFont.Large, "center")
    end
    local by = y + g.H * scale + 22
    local bw = (w - 20) / 3
    button(win, x, by, bw, 36, "<", function(w2) local gg = w2.game ; gg.px = math.max(0, gg.px - 20) end, nil, theme)
    button(win, x + bw + 10, by, bw, 36, g.alive and (g.launched and "..." or "Lancer") or "Rejouer", function(w2)
        local gg = w2.game
        if not gg.alive then w2.game = Breakout.new() return end
        if not gg.launched then gg.launched = true ; gg.vx, gg.vy = 60, -150 end
    end, nil, theme)
    button(win, x + 2 * (bw + 10), by, bw, 36, ">", function(w2) local gg = w2.game ; gg.px = math.min(gg.W - gg.pw, gg.px + 20) end, nil, theme)
end

-- =====================================================================
-- Réussite (patience « golf ») : on pose sur la défausse une carte de valeur voisine (+1 ou -1).
-- =====================================================================
local Solitaire = {}
Games.solitaire = Solitaire

local RANKS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "V", "D", "R" }
local SUITS = { { "co", true }, { "ca", true }, { "tr", false }, { "pi", false } }

function Solitaire.new()
    local deck = {}
    for s = 1, 4 do for r = 1, 13 do table.insert(deck, { r = r, s = s }) end end
    for i = #deck, 2, -1 do
        local j = ZombRand(i) + 1
        deck[i], deck[j] = deck[j], deck[i]
    end
    local g = { cols = {}, stock = {}, waste = {}, alive = true, score = 0 }
    for col = 1, 7 do
        g.cols[col] = {}
        for _ = 1, 5 do table.insert(g.cols[col], table.remove(deck)) end
    end
    g.stock = deck
    table.insert(g.waste, table.remove(g.stock))
    return g
end

local function label(card) return RANKS[card.r] .. SUITS[card.s][1] end

local function canPlay(g, card)
    local top = g.waste[#g.waste]
    return top and math.abs(top.r - card.r) == 1
end

local function checkEnd(g, player)
    local left, moves = 0, false
    for _, col in ipairs(g.cols) do
        left = left + #col
        if #col > 0 and canPlay(g, col[#col]) then moves = true end
    end
    if left == 0 then g.alive = false ; g.won = true ; finish(player, 25)
    elseif #g.stock == 0 and not moves then g.alive = false ; finish(player, 35 - left) end
end

function Solitaire.draw(win, g, x, y, w, h, theme, player)
    local cw = math.floor((w - 12) / 7) - 2
    local ch = 30
    for i, col in ipairs(g.cols) do
        local cx = x + (i - 1) * (cw + 2)
        for j, card in ipairs(col) do
            local cy = y + (j - 1) * 22
            local red = SUITS[card.s][2]
            win:rect(cx, cy, cw, ch, j == #col and WHITE or c(0.85, 0.85, 0.85))
            win:text(label(card), cx + 3, cy + 3, red and c(0.8, 0.1, 0.1) or DARK, UIFont.Small)
            if j == #col and g.alive then
                win:zone(cx, cy, cw, ch, function(w2, colIndex)
                    local gg = w2.game
                    local cl = gg.cols[colIndex]
                    local cd = cl[#cl]
                    if cd and canPlay(gg, cd) then
                        table.insert(gg.waste, table.remove(cl))
                        gg.score = gg.score + 1
                        checkEnd(gg, w2.player)
                    end
                end, i)
            end
        end
    end
    local by = y + 4 * 22 + ch + 20
    -- Pioche et défausse.
    win:rect(x + 10, by, 60, 80, #g.stock > 0 and c(0.25, 0.35, 0.6) or c(0.3, 0.3, 0.3))
    win:text(tostring(#g.stock), x + 40, by + 30, WHITE, UIFont.Medium, "center")
    if g.alive and #g.stock > 0 then
        win:zone(x + 10, by, 60, 80, function(w2)
            local gg = w2.game
            table.insert(gg.waste, table.remove(gg.stock))
            checkEnd(gg, w2.player)
        end)
    end
    local top = g.waste[#g.waste]
    win:rect(x + 90, by, 60, 80, WHITE)
    if top then win:text(label(top), x + 120, by + 30, SUITS[top.s][2] and c(0.8, 0.1, 0.1) or DARK, UIFont.Medium, "center") end
    win:text("Pos\195\169es : " .. g.score, x + 160, by + 4, theme.text, UIFont.Small)
    win:text("Pioche : " .. #g.stock, x + 160, by + 24, theme.text, UIFont.Small)
    if not g.alive then
        button(win, x, by + 92, w, 40, g.won and "Gagn\195\169 ! Rejouer" or "Fini. Rejouer", function(w2) w2.game = Solitaire.new() end, nil, theme)
    else
        local ty = by + 92
        for _, l in ipairs(win:wrap("Touche la carte du bas d'une colonne si elle vaut 1 de plus ou 1 de moins que la d\195\169fausse. Sinon, pioche (\195\160 gauche).", UIFont.Small, w)) do
            win:text(l, x, ty, theme.text, UIFont.Small)
            ty = ty + 17
        end
    end
end

-- =====================================================================
-- Serpent (pour l'ordinateur) : le même jeu que sur le Nokia, avec des boutons.
-- Le moteur LastSignal.Snake est dans LastSignal_Apps_Life.lua.
-- =====================================================================
local SnakeGame = {}
Games.snake = SnakeGame

function SnakeGame.new()
    return LastSignal.Snake and LastSignal.Snake.new(22, 14) or { alive = false, cells = {}, score = 0, w = 22, h = 14 }
end

function SnakeGame.draw(win, g, x, y, w, h, theme, player)
    local S = LastSignal.Snake
    if not S then return end
    S.update(g, player)
    local cell = math.floor(math.min(w / g.w, (h - 70) / g.h))
    local gx = x + math.floor((w - cell * g.w) / 2)
    win:rect(gx, y, cell * g.w, cell * g.h, DARK)
    if g.food then win:rect(gx + g.food.x * cell + 2, y + g.food.y * cell + 2, cell - 4, cell - 4, COLORS[1]) end
    for _, s in ipairs(g.cells) do
        win:rect(gx + s.x * cell + 1, y + s.y * cell + 1, cell - 2, cell - 2, COLORS[4])
    end
    local by = y + cell * g.h + 4
    win:text("Score : " .. g.score, x + w / 2, by, theme.text, UIFont.Small, "center")
    if not g.alive then
        win:text("Perdu !", x + w / 2, y + cell * g.h / 2 - 10, WHITE, UIFont.Large, "center")
    end
    by = by + 20
    local bw = (w - 40) / 5
    local keys = { { "<", "O" }, { "^", "N" }, { "v", "S" }, { ">", "E" } }
    for i, k in ipairs(keys) do
        button(win, x + (i - 1) * (bw + 10), by, bw, 34, k[1], function(w2, d)
            if w2.game and w2.game.alive then S.turn(w2.game, d) end
        end, k[2], theme)
    end
    button(win, x + 4 * (bw + 10), by, bw, 34, "Rejouer", function(w2) w2.game = SnakeGame.new() end, nil, theme)
end

-- =====================================================================
-- Flipper : une bille, trois champignons, deux batteurs.
-- Un clic sur un batteur le lève pendant un quart de seconde.
-- =====================================================================
local Pinball = {}
Games.pinball = Pinball

local BUMPERS = { { x = 60, y = 70, r = 12 }, { x = 140, y = 70, r = 12 }, { x = 100, y = 120, r = 14 } }
local FLIP_MS = 260
-- Rampes de chaque côté : elles mènent la bille vers les batteurs.
local GUIDES = { { 0, 196, 50, 226 }, { 200, 196, 150, 226 } }

function Pinball.new()
    return { W = 200, H = 260, bx = 190, by = 180, vx = 0, vy = 0, launched = false, lives = 3, score = 0,
        left = 0, right = 0, last = getTimestampMs(), alive = true }
end

-- Pivot et bout de chaque batteur (levé ou baissé).
local function flipper(g, side, now)
    local up = now - (side == "L" and g.left or g.right) < FLIP_MS
    if side == "L" then return 50, 226, 86, up and 212 or 242, up end
    return 150, 226, 114, up and 212 or 242, up
end

-- Distance entre la bille et un segment (et la position sur le segment, de 0 à 1).
local function segDist(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local t = ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)
    t = math.max(0, math.min(1, t))
    local qx, qy = ax + t * dx, ay + t * dy
    return math.sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy)), t
end

function Pinball.update(g, player)
    local now = getTimestampMs()
    local total = math.min(60, now - g.last) / 1000
    g.last = now
    if not g.alive then return end
    if not g.launched then g.bx, g.by, g.vx, g.vy = 190, 180, 0, 0 return end
    -- Petits pas pour que la bille ne traverse pas les obstacles.
    local steps = 4
    local dt = total / steps
    for _ = 1, steps do
        g.vy = g.vy + 260 * dt
        g.bx, g.by = g.bx + g.vx * dt, g.by + g.vy * dt
        if g.bx < 4 then g.bx, g.vx = 4, math.abs(g.vx) * 0.9 end
        if g.bx > g.W - 4 then g.bx, g.vx = g.W - 4, -math.abs(g.vx) * 0.9 end
        if g.by < 4 then g.by, g.vy = 4, math.abs(g.vy) * 0.9 end
        -- Champignons : la bille rebondit plus fort et marque des points.
        for _, b in ipairs(BUMPERS) do
            local dx, dy = g.bx - b.x, g.by - b.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d < b.r + 4 and d > 0 then
                local nx, ny = dx / d, dy / d
                local speed = math.min(420, math.sqrt(g.vx * g.vx + g.vy * g.vy) + 60)
                g.vx, g.vy = nx * speed, ny * speed
                g.bx, g.by = b.x + nx * (b.r + 5), b.y + ny * (b.r + 5)
                g.score = g.score + 10
            end
        end
        -- Rampes : la bille rebondit dessus (un peu amortie).
        for _, s in ipairs(GUIDES) do
            local d, t = segDist(g.bx, g.by, s[1], s[2], s[3], s[4])
            if d < 4 and d > 0 then
                local qx, qy = s[1] + t * (s[3] - s[1]), s[2] + t * (s[4] - s[2])
                local nx, ny = (g.bx - qx) / d, (g.by - qy) / d
                local vn = g.vx * nx + g.vy * ny
                if vn < 0 then g.vx, g.vy = g.vx - 1.7 * vn * nx, g.vy - 1.7 * vn * ny end
                g.bx, g.by = qx + nx * 4, qy + ny * 4
            end
        end
        -- Batteurs.
        for _, side in ipairs({ "L", "R" }) do
            local ax, ay, tx, ty, up = flipper(g, side, now)
            local d, t = segDist(g.bx, g.by, ax, ay, tx, ty)
            -- Batteur baissé : la bille glisse vers le bout et tombe dans le trou du milieu.
            if d < 6 and g.vy > -50 and (up or t < 0.8) then
                if up then
                    g.vy = -300 - 120 * t
                    g.vx = (side == "L" and 1 or -1) * (40 + 140 * (1 - t))
                else
                    g.vy = -math.abs(g.vy) * 0.35
                    g.vx = (side == "L" and 1 or -1) * 50
                end
                g.by = g.by - 3
            end
        end
    end
    -- Bille perdue entre les batteurs.
    if g.by > g.H + 6 then
        g.lives = g.lives - 1
        g.launched = false
        if g.lives <= 0 then g.alive = false ; finish(player, math.floor(g.score / 30)) end
    end
end

function Pinball.draw(win, g, x, y, w, h, theme, player)
    Pinball.update(g, player)
    local scale = math.min(w / g.W, (h - 64) / g.H)
    local ox = x + (w - g.W * scale) / 2
    local function box(px, py, pw, ph, col) win:rect(ox + px * scale, y + py * scale, pw * scale, ph * scale, col) end
    box(0, 0, g.W, g.H, DARK)
    for i, b in ipairs(BUMPERS) do
        box(b.x - b.r, b.y - b.r, b.r * 2, b.r * 2, COLORS[i + 1])
        box(b.x - b.r / 2, b.y - b.r / 2, b.r, b.r, WHITE)
    end
    for _, s in ipairs(GUIDES) do
        for i = 0, 10 do
            box(s[1] + (s[3] - s[1]) * i / 10 - 2, s[2] + (s[4] - s[2]) * i / 10 - 2, 4, 4, COLORS[7])
        end
    end
    -- Les batteurs : une rangée de petits carrés le long du segment.
    local now = getTimestampMs()
    for _, side in ipairs({ "L", "R" }) do
        local ax, ay, tx, ty = flipper(g, side, now)
        for i = 0, 8 do
            local px, py = ax + (tx - ax) * i / 8, ay + (ty - ay) * i / 8
            box(px - 3, py - 3, 6, 6, COLORS[3])
        end
    end
    box(g.bx - 3, g.by - 3, 6, 6, WHITE)
    win:text("Points : " .. g.score .. "   Billes : " .. g.lives, x + w / 2, y + g.H * scale + 4, theme.text, UIFont.Small, "center")
    if not g.alive then
        win:text("Partie finie", x + w / 2, y + g.H * scale / 2, WHITE, UIFont.Large, "center")
    end
    local by = y + g.H * scale + 24
    local bw = (w - 20) / 3
    button(win, x, by, bw, 36, "Batteur G", function(w2) w2.game.left = getTimestampMs() end, nil, theme)
    button(win, x + bw + 10, by, bw, 36, g.alive and (g.launched and "..." or "Lancer") or "Rejouer", function(w2)
        local gg = w2.game
        if not gg.alive then w2.game = Pinball.new() return end
        if not gg.launched then
            gg.launched = true
            gg.vx, gg.vy = -60 - ZombRand(40), -420
        end
    end, nil, theme)
    button(win, x + 2 * (bw + 10), by, bw, 36, "Batteur D", function(w2) w2.game.right = getTimestampMs() end, nil, theme)
end

-- Liste des jeux (le Serpent des téléphones est dans LastSignal_Apps_Life.lua, le Démineur dans l'ordinateur).
Games.LIST = {
    { id = "blocks", label = "Blocs" },
    { id = "breakout", label = "Casse-briques" },
    { id = "solitaire", label = "R\195\169ussite" },
    { id = "pinball", label = "Flipper" },
}

-- Sur l'ordinateur, le Serpent est en tête de liste.
Games.PC_LIST = { { id = "snake", label = "Serpent" } }
for _, g in ipairs(Games.LIST) do table.insert(Games.PC_LIST, g) end

function Games.newGame(id)
    return Games[id] and Games[id].new() or nil
end

function Games.drawGame(win, id, x, y, w, h, theme)
    local engine = Games[id]
    if not engine then return end
    if not win.game or win.gameId ~= id then
        win.game = engine.new()
        win.gameId = id
    end
    engine.draw(win, win.game, x, y, w, h, theme, win.player)
end
