# Last Signal : ordinateurs (lot 11) — portables et ordinateurs de bureau, 1993 et 2026.
# Dessins originaux, aucun logo. Les objets eux-mêmes seront créés avec le lot 11 :
# ici, seulement les modèles 3D (posés sur z = 0, écran face à -Y).
from PIL import ImageFont
from lsmodel import Model, Tex, rot, move

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"


def font(px):
    return ImageFont.truetype(FONT, px)


def panel(tx, x, y, w, h, fill, r=4):
    tx.draw.rounded_rectangle([x, y, x + w - 1, y + h - 1], r, fill=tuple(fill) + (255,))
    return tx.region(x, y, w, h)


def keyboard(tx, x, y, w, h, base, key, rows=5, cols=14):
    tx.draw.rectangle([x, y, x + w - 1, y + h - 1], fill=tuple(base) + (255,))
    kw, kh = (w - 4) / cols, (h - 4) / rows
    for r in range(rows):
        for c in range(cols):
            if r == rows - 1 and 3 < c < 10:
                continue
            x0, y0 = x + 2 + c * kw, y + 2 + r * kh
            tx.draw.rectangle([x0 + 1, y0 + 1, x0 + kw - 2, y0 + kh - 2], fill=tuple(key) + (255,))
    x0 = x + 2 + 4 * kw; y0 = y + 2 + (rows - 1) * kh                     # barre d'espace
    tx.draw.rectangle([x0 + 1, y0 + 1, x0 + 6 * kw - 2, y0 + kh - 2], fill=tuple(key) + (255,))
    return tx.region(x, y, w, h)


def screen_1993(tx, x, y, w, h, color=True):
    """Écran de démarrage fictif "Bastion OS" (texte vert ou fenêtre grise)."""
    d = tx.draw
    if color:
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=(0, 96, 120, 255))
        d.rectangle([x + w * 0.1, y + h * 0.15, x + w * 0.9, y + h * 0.85], fill=(192, 192, 192, 255))
        d.rectangle([x + w * 0.1, y + h * 0.15, x + w * 0.9, y + h * 0.27], fill=(0, 0, 128, 255))
        d.text((x + w * 0.14, y + h * 0.16), "Bastion OS", font=font(max(8, int(h * 0.09))), fill=(255, 255, 255, 255))
        for k in range(3):
            bx = x + w * (0.16 + k * 0.25); by = y + h * 0.4
            d.rectangle([bx, by, bx + w * 0.14, by + h * 0.18], fill=(250, 250, 250, 255), outline=(0, 0, 0, 255))
    else:
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=(10, 20, 10, 255))
        lines = ["BASTION OS 1.0", "(C) AMERIGLOBE 1993", "", "C:\\> RESEAU", "SIGNAL: 0%", "C:\\> _"]
        for k, s in enumerate(lines):
            d.text((x + 6, y + 6 + k * (h - 12) / 7), s, font=font(max(7, int(h * 0.08))), fill=(90, 255, 120, 255))
    return tx.region(x, y, w, h)


def screen_2026(tx, x, y, w, h, kind):
    d = tx.draw
    top, bot = ((30, 50, 110), (180, 90, 140)) if kind == "a" else ((20, 90, 110), (230, 200, 120))
    for k in range(h):
        t = k / max(1, h - 1)
        c = tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3))
        d.line([x, y + k, x + w - 1, y + k], fill=c + (255,))
    if kind == "a":                                                            # barre en haut + dock
        d.rectangle([x, y, x + w - 1, y + h * 0.04], fill=(240, 240, 240, 200))
        d.rounded_rectangle([x + w * 0.25, y + h * 0.86, x + w * 0.75, y + h * 0.96], 4, fill=(255, 255, 255, 120))
    else:                                                                      # barre des tâches en bas
        d.rectangle([x, y + h * 0.93, x + w - 1, y + h - 1], fill=(30, 30, 36, 255))
        d.rectangle([x + w * 0.46, y + h * 0.945, x + w * 0.54, y + h * 0.985], fill=(90, 150, 255, 255))
    d.rounded_rectangle([x + w * 0.2, y + h * 0.2, x + w * 0.65, y + h * 0.7], 4, fill=(245, 245, 248, 255))
    d.rectangle([x + w * 0.2, y + h * 0.2, x + w * 0.65, y + h * 0.26], fill=(220, 222, 228, 255))
    return tx.region(x, y, w, h)


def laptop(name, W, D, Tb, Tl, case, keyc, keybase, scr, angle=105, r=0.006, trackball=False):
    """Portable ouvert : base (clavier) + écran ouvert de "angle" degrés."""
    tx = Tex(512)
    kb_px = (300, int(300 * D * 0.55 / W))
    base_top = tx.region(0, 0, 0, 0)
    panel(tx, 4, 4, 320, int(320 * D / W), case, 6)
    keyboard(tx, 14, 14, 300, kb_px[1], keybase, keyc)
    if trackball:
        tx.draw.ellipse([150, 30 + kb_px[1], 178, 58 + kb_px[1]], fill=(60, 60, 64, 255))
    else:
        tx.draw.rounded_rectangle([120, 24 + kb_px[1], 208, 4 + int(320 * D / W) - 12], 6, fill=tuple(min(255, c + 12) for c in case) + (255,))
    base_top = tx.region(4, 4, 320, int(320 * D / W))
    lid_h = int(320 * D / W)
    LY = 8 + lid_h
    panel(tx, 4, LY, 320, lid_h, (20, 20, 22) if scr != "dos" else case, 6)
    sx, sy, sw, sh = 4 + 14, LY + 12, 320 - 28, lid_h - 24
    if scr == "1993":
        screen_1993(tx, sx, sy, sw, sh, True)
    elif scr == "1993mono":
        screen_1993(tx, sx, sy, sw, sh, False)
    else:
        screen_2026(tx, sx, sy, sw, sh, scr)
    lid_front = tx.region(4, LY, 320, lid_h, flip="v")
    lid_back = panel(tx, 330, 4, 176, int(176 * D / W), case, 6)
    side = tx.color(case)
    mo = Model(name)
    mo.rbox(W, D, 0, Tb, r, base_top, side, side, bevel=min(0.002, Tb / 3))
    # écran : plaque construite à plat puis tournée autour de la charnière (arrière de la base)
    m = rot("X", -angle, (0, D / 2, Tb))
    mo.rbox(W, D, Tb, Tb + Tl, r, lid_back, lid_front, side, bevel=min(0.002, Tl / 3), m=m)
    mo.views = [(25, -25), (25, 150)]
    return mo, tx


def laptop_486():
    return laptop("Laptop486", 0.30, 0.22, 0.042, 0.018, (64, 64, 68), (96, 96, 102), (34, 34, 36), "1993mono", trackball=True)


def powerbook():
    return laptop("PowerBook", 0.29, 0.24, 0.048, 0.016, (52, 54, 58), (92, 94, 100), (30, 30, 32), "1993", trackball=True)


def laptop_2026():
    return laptop("Laptop2026", 0.31, 0.21, 0.014, 0.006, (176, 178, 182), (30, 30, 34), (150, 152, 156), "b", r=0.008)


def macbook():
    return laptop("MacBook", 0.30, 0.21, 0.011, 0.005, (90, 92, 98), (22, 22, 24), (70, 72, 78), "a", r=0.009)


def desk_set(name, case, monitor, kb, kind):
    """Ordinateur de bureau : unité centrale + écran + clavier."""
    tx = Tex(512)
    d = tx.draw
    side_case = tx.color(case)
    mo = Model(name)
    kb_top = keyboard(tx, 4, 436, 300, 70, kb, tuple(max(0, c - 40) for c in kb))
    kbs = tx.color(kb)
    if kind == "486":
        # boîtier couché + écran cathodique posé dessus
        f = panel(tx, 4, 4, 240, 60, case, 2)
        d.rectangle([20, 14, 80, 22], fill=(40, 40, 40, 255)); d.rectangle([20, 30, 80, 38], fill=(40, 40, 40, 255))
        d.ellipse([200, 20, 210, 30], fill=(60, 220, 90, 255)); d.rectangle([150, 40, 180, 52], fill=(150, 146, 136, 255))
        mo.box(0.42, 0.40, 0, 0.12, side_case)
        mo.box(0.42, 0.12, 0, 0.004, side_case, top=f, m=move(0, -0.2, 0.06) @ rot("X", 90))
        scr = screen_1993(tx, 260, 4, 200, 150, True)
        crt_front = panel(tx, 256, 160, 240, 200, monitor, 10)
        d.rectangle([276, 176, 476, 326], fill=(30, 30, 30, 255))
        d.rounded_rectangle([280, 180, 472, 322], 12, fill=(0, 96, 120, 255))
        tx.draw.bitmap((0, 0), tx.img.crop((260, 4, 460, 154)).resize((192, 142)).convert("1"), fill=None) if False else None
        tx.img.paste(tx.img.crop((260, 4, 460, 154)).resize((184, 134)), (284, 184))
        sm = tx.color(monitor)
        mo.rbox(0.36, 0.34, 0.12, 0.13, 0.01, sm, sm, sm, cy=0.0)                    # pied
        mo.rbox(0.36, 0.30, 0.13, 0.46, 0.012, sm, sm, sm, cy=0.04, bevel=0.01)      # arrière du tube
        mo.box(0.38, 0.33, 0, 0.004, sm, top=crt_front, m=move(0, -0.11, 0.13 + 0.165) @ rot("X", 90))
        kb_y = -0.42
    elif kind == "compact":
        # tout-en-un beige des années 80/90 (écran intégré, lecteur de disquette)
        f = panel(tx, 4, 4, 240, 330, case, 14)
        d.rounded_rectangle([30, 30, 214, 190], 10, fill=(40, 40, 40, 255))
        screen_1993(tx, 44, 44, 156, 130, True)
        d.rectangle([130, 236, 200, 244], fill=(50, 50, 50, 255))
        for k in range(6):
            d.line([30, 270 + k * 8, 90, 270 + k * 8], fill=(180, 174, 160, 255), width=2)
        mo.rbox(0.245, 0.27, 0, 0.34, 0.01, side_case, side_case, side_case, bevel=0.008)
        mo.box(0.245, 0.34, 0, 0.004, side_case, top=f, m=move(0, -0.137, 0.17) @ rot("X", 90))
        kb_y = -0.30
    elif kind == "tower":
        f = panel(tx, 4, 4, 120, 260, case, 6)
        d.rectangle([20, 20, 104, 30], fill=(60, 140, 255, 255))
        d.ellipse([52, 220, 72, 240], outline=(60, 140, 255, 255), width=3)
        for k in range(8):
            d.line([20, 60 + k * 16, 104, 60 + k * 16], fill=(25, 25, 28, 255), width=4)
        mo.box(0.20, 0.45, 0, 0.45, side_case, cx=0.36)
        mo.box(0.20, 0.45, 0, 0.004, side_case, top=f, m=move(0.36, -0.226, 0.225) @ rot("X", 90))
        # écran plat 27"
        scr = screen_2026(tx, 130, 4, 360, 204, "b")
        fr = panel(tx, 126, 212, 370, 214 - 6, monitor, 6)
        tx.img.paste(tx.img.crop((130, 4, 490, 208)).resize((350, 188)), (136, 222))
        sm = tx.color(monitor)
        mo.box(0.22, 0.18, 0, 0.012, sm, cy=0.0)
        mo.box(0.05, 0.03, 0.012, 0.22, sm, cy=0.05)
        mo.box(0.62, 0.36, 0, 0.02, sm, top=fr, m=move(0, 0.03, 0.10 + 0.18) @ rot("X", 90))
        kb_y = -0.25
        mo.box(0.07, 0.11, 0, 0.03, kbs, cx=0.28, cy=kb_y)                           # souris
    else:  # "aio" : tout-en-un fin de 2026
        scr = screen_2026(tx, 4, 4, 360, 204, "a")
        fr = panel(tx, 0, 212, 380, 270 - 50, case, 8)
        tx.img.paste(tx.img.crop((4, 4, 364, 208)).resize((356, 200)), (12, 220))
        back = panel(tx, 384, 4, 120, 120, tuple(max(0, c - 10) for c in case), 8)
        mo.box(0.18, 0.16, 0, 0.008, side_case, cy=0.06)
        mo.box(0.16, 0.012, 0.008, 0.25, side_case, cy=0.10, m=rot("X", -12, (0, 0.10, 0.008)))
        mo.rbox(0.62, 0.40, 0, 0.012, 0.01, fr, back, side_case, m=move(0, 0.0, 0.10 + 0.20) @ rot("X", 90), bevel=0.002)
        kb_y = -0.22
    mo.box(0.44 if kind != "aio" else 0.28, 0.15 if kind != "aio" else 0.11, 0, 0.025, kbs, top=kb_top, cy=kb_y)
    mo.views = [(25, -30), (30, 150)]
    return mo, tx


def pc_486():
    return desk_set("DesktopPC486", (214, 208, 190), (206, 200, 184), (210, 204, 188), "486")


def mac_compact():
    return desk_set("DesktopCompact", (216, 210, 192), None, (212, 206, 190), "compact")


def pc_tower():
    return desk_set("DesktopTower2026", (26, 26, 30), (22, 22, 26), (30, 30, 34), "tower")


def aio_2026():
    return desk_set("DesktopAllInOne2026", (196, 198, 202), None, (220, 222, 226), "aio")


COMPUTERS = [laptop_486, powerbook, laptop_2026, macbook, pc_486, mac_compact, pc_tower, aio_2026]
