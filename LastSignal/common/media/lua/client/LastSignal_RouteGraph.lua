-- Last Signal : le vrai trajet par les routes pour l'app Route (comme un GPS).
--
-- 1. Le plan des rues vient de la carte du jeu (fichiers streets.xml, lus par la carte du téléphone).
-- 2. On en fait un "graphe" : des points tous les 10 m le long de chaque rue, reliés entre eux,
--    et reliés aux points des autres rues qui passent tout près (carrefours).
-- 3. Le chemin le plus court se cherche avec l'algorithme A* ("A étoile").
-- Tout se fait par petits morceaux, quelques millisecondes à chaque image, pour ne pas figer le jeu.
-- Si le plan des rues n'est pas disponible, l'app garde la ligne droite.
require "LastSignal_Config"

LastSignal.RouteGraph = LastSignal.RouteGraph or {}
local G = LastSignal.RouteGraph

local STEP = 10         -- un point tous les 10 m le long des rues
local LINK = 7.5        -- deux rues à moins de 7,5 m l'une de l'autre se rejoignent (carrefour)
local CELL = 16         -- taille des cases de la grille de recherche
local BUDGET_MS = 6     -- temps de calcul maximum par image
local MAX_SNAP = 400    -- on cherche la route la plus proche jusqu'à 400 m
local REROUTE = 30      -- plus de 30 m hors du trajet : on recalcule
local TURN = 35         -- un virage de plus de 35 degrés donne une consigne

-- ---------- Le graphe ----------
-- NX, NY : position des points ; NS : numéro de la rue ; ADJ[i] = { voisin, distance, voisin, distance, ... }
local g = nil

local function key(cx, cy) return cx * 4096 + cy end

local function now() return getTimestampMs() end

function G.status()
    if not g then return "idle" end
    return g.phase
end

function G.progress()
    if not g then return 0 end
    if g.phase == "ready" then return 1 end
    if g.phase == "collect" then return 0.3 * (g.i / math.max(1, g.nData)) end
    if g.phase == "nodes" then return 0.3 + 0.4 * (g.li / math.max(1, #g.lines)) end
    if g.phase == "link" then return 0.7 + 0.3 * (g.ni / math.max(1, g.count)) end
    return 0
end

-- Lance la construction (une seule fois) à partir de l'API des rues de la carte du téléphone.
function G.ensure(streetsAPI)
    if g or not streetsAPI then return end
    local n = LastSignal.call(streetsAPI, "getStreetDataCount")
    if not n or n <= 0 then return end
    g = { phase = "collect", api = streetsAPI, nData = n, i = 0, j = 0, lines = {}, names = {},
          NX = {}, NY = {}, NS = {}, ADJ = {}, grid = {}, count = 0, li = 0, ni = 0 }
end

-- Pour les tests : on oublie tout.
function G.reset() g = nil ; G.cur = nil end

local function addNode(x, y, s)
    local n = g.count + 1
    g.count = n
    g.NX[n], g.NY[n], g.NS[n], g.ADJ[n] = x, y, s, {}
    local k = key(math.floor(x / CELL), math.floor(y / CELL))
    local cell = g.grid[k]
    if not cell then cell = {} ; g.grid[k] = cell end
    cell[#cell + 1] = n
    return n
end

local function link(a, b)
    local d = math.sqrt((g.NX[a] - g.NX[b]) ^ 2 + (g.NY[a] - g.NY[b]) ^ 2)
    local A, B = g.ADJ[a], g.ADJ[b]
    for i = 1, #A, 2 do if A[i] == b then return end end
    A[#A + 1], A[#A + 2] = b, d
    B[#B + 1], B[#B + 2] = a, d
end

-- Étape 1 : lire les rues (liste de points de chaque rue).
local function stepCollect()
    local call = LastSignal.call
    local data = call(g.api, "getStreetDataByIndex", g.i)
    local count = data and call(data, "getStreetCount") or 0
    if g.j >= count then
        g.i, g.j = g.i + 1, 0
        if g.i >= g.nData then g.phase = "nodes" end
        return
    end
    local st = call(data, "getStreetByIndex", g.j)
    g.j = g.j + 1
    local np = st and call(st, "getNumPoints") or 0
    if np < 2 then return end
    local pts = {}
    for k = 0, np - 1 do
        pts[#pts + 1] = st:getPointX(k)
        pts[#pts + 1] = st:getPointY(k)
    end
    local s = #g.lines + 1
    g.lines[s] = pts
    local name = call(st, "getTranslatedText")
    if name == nil or name == "" then name = call(st, "getText") end
    g.names[s] = name
end

-- Étape 2 : des points tous les 10 m le long de chaque rue, reliés à la suite.
local function stepNodes()
    g.li = g.li + 1
    local pts = g.lines[g.li]
    if not pts then g.phase = "link" ; return end
    local s = g.li
    local prev = addNode(pts[1], pts[2], s)
    for k = 3, #pts - 1, 2 do
        local x1, y1, x2, y2 = pts[k - 2], pts[k - 1], pts[k], pts[k + 1]
        local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
        local n = math.max(1, math.ceil(len / STEP))
        for t = 1, n do
            local id = addNode(x1 + (x2 - x1) * t / n, y1 + (y2 - y1) * t / n, s)
            link(prev, id)
            prev = id
        end
    end
end

-- Étape 3 : les carrefours (points de deux rues différentes tout proches).
local function stepLink()
    g.ni = g.ni + 1
    local i = g.ni
    if i > g.count then
        g.phase = "ready"
        g.lines = nil -- plus besoin
        print("[LastSignal] Plan des rues pr\195\170t : " .. g.count .. " points")
        return
    end
    local x, y, s = g.NX[i], g.NY[i], g.NS[i]
    local cx, cy = math.floor(x / CELL), math.floor(y / CELL)
    for dx = -1, 1 do
        for dy = -1, 1 do
            local cell = g.grid[key(cx + dx, cy + dy)]
            if cell then
                for _, j in ipairs(cell) do
                    if j > i and g.NS[j] ~= s then
                        local d2 = (g.NX[j] - x) ^ 2 + (g.NY[j] - y) ^ 2
                        if d2 <= LINK * LINK then link(i, j) end
                    end
                end
            end
        end
    end
end

-- Le point du graphe le plus proche de (x, y).
function G.nearest(x, y)
    if not g or g.phase ~= "ready" then return nil end
    local cx, cy = math.floor(x / CELL), math.floor(y / CELL)
    local best, bestD = nil, MAX_SNAP * MAX_SNAP
    local maxR = math.ceil(MAX_SNAP / CELL)
    for r = 0, maxR do
        for dx = -r, r do
            for dy = -r, r do
                if math.max(math.abs(dx), math.abs(dy)) == r then
                    local cell = g.grid[key(cx + dx, cy + dy)]
                    if cell then
                        for _, j in ipairs(cell) do
                            local d2 = (g.NX[j] - x) ^ 2 + (g.NY[j] - y) ^ 2
                            if d2 < bestD then best, bestD = j, d2 end
                        end
                    end
                end
            end
        end
        -- Un point trouvé, et les cases plus loin ne peuvent plus être plus près : on s'arrête.
        if best and (r * CELL) ^ 2 > bestD then break end
    end
    return best
end

-- Le nom de la rue la plus proche de (x, y) (plan des rues prêt seulement).
function G.streetAt(x, y)
    local n = G.nearest(x, y)
    if not n or not g then return nil end
    local s = g.NS[n]
    return s and g.names[s] or nil
end

-- ---------- A* (chemin le plus court), lui aussi par petits morceaux ----------
local function heapPush(h, f, id)
    local n = #h + 1
    h[n] = { f, id }
    while n > 1 do
        local p = math.floor(n / 2)
        if h[p][1] <= h[n][1] then break end
        h[p], h[n] = h[n], h[p]
        n = p
    end
end

local function heapPop(h)
    local top = h[1]
    local last = h[#h]
    h[#h] = nil
    if #h > 0 then
        h[1] = last
        local n = 1
        while true do
            local l, r = n * 2, n * 2 + 1
            local m = n
            if h[l] and h[l][1] < h[m][1] then m = l end
            if h[r] and h[r][1] < h[m][1] then m = r end
            if m == n then break end
            h[m], h[n] = h[n], h[m]
            n = m
        end
    end
    return top
end

-- Une recherche : { from = {x, y}, to = {x, y}, s, t (points du graphe), open, gs, came, done, path }
local function newSearch(fx, fy, tx, ty)
    local s, t = G.nearest(fx, fy), G.nearest(tx, ty)
    local q = { fx = fx, fy = fy, tx = tx, ty = ty, s = s, t = t, open = {}, gs = {}, came = {}, closed = {}, state = "search" }
    if not s or not t then q.state = "none" return q end
    q.gs[s] = 0
    heapPush(q.open, math.sqrt((g.NX[s] - g.NX[t]) ^ 2 + (g.NY[s] - g.NY[t]) ^ 2), s)
    return q
end

local function finishPath(q)
    -- On remonte le chemin depuis l'arrivée.
    local ids = {}
    local n = q.t
    while n do
        table.insert(ids, 1, n)
        n = q.came[n]
    end
    local pts = { { x = q.fx, y = q.fy } }
    for _, id in ipairs(ids) do pts[#pts + 1] = { x = g.NX[id], y = g.NY[id], s = g.NS[id] } end
    pts[#pts + 1] = { x = q.tx, y = q.ty }
    -- Petits allers-retours aux carrefours (deux rues dont les points ne tombent pas pile au même
    -- endroit) : on retire le point qui fait revenir en arrière.
    local changed = true
    while changed do
        changed = false
        for i = 3, #pts - 2 do
            local a, b, cc = pts[i - 1], pts[i], pts[i + 1]
            local l1 = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
            local l2 = math.sqrt((cc.x - b.x) ^ 2 + (cc.y - b.y) ^ 2)
            if l1 < LINK + 1 or l2 < LINK + 1 then
                local h1 = LastSignal.atan2(b.y - a.y, b.x - a.x)
                local h2 = LastSignal.atan2(cc.y - b.y, cc.x - b.x)
                local d = math.abs(LastSignal.mod(math.deg(h2 - h1) + 180, 360) - 180)
                if d > 100 then
                    table.remove(pts, i)
                    changed = true
                    break
                end
            end
        end
    end
    -- Longueur cumulée (pour la distance restante et les consignes).
    local acc = 0
    pts[1].d = 0
    for i = 2, #pts do
        acc = acc + math.sqrt((pts[i].x - pts[i - 1].x) ^ 2 + (pts[i].y - pts[i - 1].y) ^ 2)
        pts[i].d = acc
    end
    q.path, q.length = pts, acc
    q.state = "found"
    q.open, q.gs, q.came, q.closed = nil, nil, nil, nil
end

local function stepSearch(q)
    local h = q.open
    if #h == 0 then q.state = "none" return end
    local top = heapPop(h)
    local u = top[2]
    if q.closed[u] then return end
    q.closed[u] = true
    if u == q.t then finishPath(q) return end
    local A = g.ADJ[u]
    local gu = q.gs[u]
    local tx, ty = g.NX[q.t], g.NY[q.t]
    for i = 1, #A, 2 do
        local v, d = A[i], A[i + 1]
        if not q.closed[v] then
            local gv = gu + d
            if not q.gs[v] or gv < q.gs[v] then
                q.gs[v] = gv
                q.came[v] = u
                heapPush(h, gv + math.sqrt((g.NX[v] - tx) ^ 2 + (g.NY[v] - ty) ^ 2), v)
            end
        end
    end
end

-- ---------- Le trajet en cours ----------
-- G.cur = { tx, ty, q = recherche, path, length, idx (où en est le joueur), lastCheck }
function G.route(px, py, tx, ty)
    if not g or g.phase ~= "ready" then return nil end
    local cur = G.cur
    if not cur or cur.tx ~= tx or cur.ty ~= ty then
        cur = { tx = tx, ty = ty, q = newSearch(px, py, tx, ty), idx = 1, lastCheck = now() }
        G.cur = cur
    end
    return cur
end

function G.clear() G.cur = nil end

-- Le joueur s'est-il éloigné du trajet ? (vérifié toutes les 3 secondes)
function G.follow(cur, px, py)
    if not cur or not cur.q or cur.q.state ~= "found" then return end
    local pts = cur.q.path
    -- Le point du trajet le plus proche, en avançant (on ne revient pas en arrière).
    local best, bestD = cur.idx, 1e18
    local last = math.min(#pts, cur.idx + 40)
    for i = math.max(1, cur.idx - 2), last do
        local d = (pts[i].x - px) ^ 2 + (pts[i].y - py) ^ 2
        if d < bestD then best, bestD = i, d end
    end
    cur.idx = best
    if now() - (cur.lastCheck or 0) > 3000 then
        cur.lastCheck = now()
        if math.sqrt(bestD) > REROUTE then
            -- Hors du trajet : nouveau calcul depuis ici.
            cur.q = newSearch(px, py, cur.tx, cur.ty)
            cur.idx = 1
        end
    end
end

-- Distance restante par la route.
function G.remaining(cur, px, py)
    if not cur or not cur.q or cur.q.state ~= "found" then return nil end
    local pts = cur.q.path
    local i = math.min(#pts, cur.idx + 1)
    local d0 = math.sqrt((pts[i].x - px) ^ 2 + (pts[i].y - py) ^ 2)
    return d0 + (cur.q.length - pts[i].d)
end

local function heading(ax, ay, bx, by) return LastSignal.atan2(by - ay, bx - ax) end

-- Le point du trajet situé à "dist" mètres de i (en avant si dir > 0, en arrière sinon).
-- Le premier et le dernier point (le joueur et la destination, hors des routes) ne comptent pas.
local function along(pts, i, dist, dir)
    local base = pts[i].d
    local lo, hi = 2, #pts - 1
    local j = i
    while j + dir >= lo and j + dir <= hi and math.abs(pts[j + dir].d - base) < dist do j = j + dir end
    if j + dir >= lo and j + dir <= hi then j = j + dir end
    return pts[j]
end

-- Prochaine consigne : { dist = mètres jusqu'au virage, turn = angle (degrés, + = droite), street = nom }
-- ou nil s'il n'y a plus de virage avant l'arrivée.
function G.nextTurn(cur, px, py)
    if not cur or not cur.q or cur.q.state ~= "found" then return nil end
    local pts = cur.q.path
    local start = math.min(#pts, cur.idx + 1)
    local here = math.sqrt((pts[start].x - px) ^ 2 + (pts[start].y - py) ^ 2)
    for i = math.max(start, 3), #pts - 2 do
        local a = along(pts, i, 12, -1)
        local b = along(pts, i, 12, 1)
        if a ~= pts[i] and b ~= pts[i] then
            local h1 = heading(a.x, a.y, pts[i].x, pts[i].y)
            local h2 = heading(pts[i].x, pts[i].y, b.x, b.y)
            local d = math.deg(h2 - h1)
            d = LastSignal.mod(d + 180, 360) - 180
            if math.abs(d) >= TURN then
                -- Le nom de la rue où l'on tourne.
                local s = pts[i + 1] and pts[i + 1].s
                local name = s and g and g.names[s] or nil
                return { dist = here + (pts[i].d - pts[start].d), turn = d, street = name }
            end
        end
    end
    return nil
end

-- Le nom de la rue où se trouve le joueur.
function G.streetHere(cur)
    if not cur or not cur.q or cur.q.state ~= "found" then return nil end
    local p = cur.q.path[math.min(#cur.q.path, cur.idx + 1)]
    return p and p.s and g and g.names[p.s] or nil
end

-- ---------- Le travail par petits morceaux ----------
local function work()
    if not g then return end
    local t0 = now()
    local steps = 0
    while now() - t0 < BUDGET_MS do
        steps = steps + 1
        if g.phase == "collect" then stepCollect()
        elseif g.phase == "nodes" then stepNodes()
        elseif g.phase == "link" then stepLink()
        elseif g.phase == "ready" then
            local cur = G.cur
            if cur and cur.q and cur.q.state == "search" then
                -- Beaucoup d'étapes d'A* par morceau : on ne regarde l'heure que de temps en temps.
                for _ = 1, 200 do
                    stepSearch(cur.q)
                    if cur.q.state ~= "search" then break end
                end
            else
                return
            end
        else
            return
        end
        if steps > 100000 then return end
    end
end
G.work = work

-- En cas d'erreur (version du jeu différente), on abandonne proprement : ligne droite.
Events.OnTick.Add(function()
    if not g then return end
    local ok, err = pcall(work)
    if not ok then
        print("[LastSignal] Plan des rues abandonn\195\169 : " .. tostring(err))
        g.phase = "failed"
    end
end)
