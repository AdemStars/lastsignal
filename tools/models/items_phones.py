# Last Signal : les trois téléphones (dessins originaux, aucun logo).
# Unités : mètres. Téléphone couché : largeur = X, longueur = Y (haut du téléphone vers +Y),
# épaisseur = Z (écran vers +Z), posé sur z = 0.
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from lsmodel import Model, Tex, rot, move

HERE = os.path.dirname(os.path.abspath(__file__))
UI = os.path.join(HERE, "..", "..", "LastSignal", "common", "media", "ui", "LastSignal")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(px):
    return ImageFont.truetype(FONT, px)


def rr(d, box, r, fill, outline=None, width=1):
    d.rounded_rectangle(box, r, fill=fill, outline=outline, width=width)


def wallpaper(name, w, h, dim=0.85):
    im = Image.open(os.path.join(UI, name)).convert("RGBA").resize((w, h), Image.LANCZOS)
    dark = Image.new("RGBA", (w, h), (0, 0, 0, int(255 * (1 - dim))))
    return Image.alpha_composite(im, dark)


def glass_shine(img, box):
    """Léger reflet en diagonale sur une vitre."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh)
    sd.polygon([(0, int(h * 0.05)), (int(w * 0.55), 0), (int(w * 0.15), int(h * 0.45)), (0, int(h * 0.55))], fill=(255, 255, 255, 22))
    sh = sh.filter(ImageFilter.GaussianBlur(6))
    img.alpha_composite(sh, (x0, y0))


# ------------------------------------------------------------------ smartphones
def smartphone(name, W, H, T, R, kind):
    """kind = "iphone" ou "pixel"."""
    tx = Tex(512)
    img, d = tx.img, tx.draw
    fw, fh = 230, int(230 * H / W)          # zone face avant / dos (pixels)
    FX, FY, BX = 8, 8, 266
    S = fw / W                                # pixels par mètre
    if kind == "iphone":
        frame, back, bez = (128, 126, 122), (64, 72, 86), (8, 8, 10)
        wall = "ios_wall1.png"
    else:
        frame, back, bez = (40, 44, 48), (196, 205, 190), (6, 6, 8)
        wall = "px_wall2.png"
    # --- face avant : vitre noire, écran allumé faiblement (fond d'écran du mod)
    rr(d, [FX, FY, FX + fw - 1, FY + fh - 1], int(R * S), bez + (255,))
    m = int(0.0022 * S)                       # bord noir autour de l'écran
    sx0, sy0, sx1, sy1 = FX + m, FY + m, FX + fw - m, FY + fh - m
    wp = wallpaper(wall, sx1 - sx0, sy1 - sy0, 0.75)
    mask = Image.new("L", wp.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, wp.size[0] - 1, wp.size[1] - 1], int((R - 0.002) * S), fill=255)
    img.paste(wp, (sx0, sy0), mask)
    # icônes d'applis (carrés arrondis colorés, sans dessin de marque)
    cols = [(90, 200, 120), (70, 140, 240), (250, 190, 60), (240, 90, 80), (160, 110, 230), (90, 200, 220), (250, 140, 60), (120, 120, 130)]
    gw = (sx1 - sx0)
    ic = int(gw * 0.15); gap = (gw - 4 * ic) // 5
    for row in range(4):
        for col in range(4):
            c = cols[(row * 4 + col * 3) % len(cols)]
            x = sx0 + gap + col * (ic + gap); y = sy0 + int(fh * 0.10) + row * (ic + int(gap * 1.6))
            if kind == "iphone":
                rr(d, [x, y, x + ic, y + ic], ic // 4, c + (235,))
            else:
                d.ellipse([x, y, x + ic, y + ic], fill=c + (235,))
    # dock
    dy = sy1 - int(fh * 0.11)
    if kind == "iphone":
        rr(d, [sx0 + 6, dy - 4, sx1 - 6, sy1 - 10], 18, (255, 255, 255, 60))
    else:
        rr(d, [sx0 + 10, sy1 - 34, sx1 - 10, sy1 - 14], 10, (255, 255, 255, 70))
    for col in range(4):
        c = cols[(col * 5 + 1) % len(cols)]
        x = sx0 + gap + col * (ic + gap); y = dy + (2 if kind == "iphone" else -ic - 12)
        (rr(d, [x, y, x + ic, y + ic], ic // 4, c + (240,)) if kind == "iphone" else d.ellipse([x, y, x + ic, y + ic], fill=c + (240,)))
    # caméra avant
    cx = FX + fw // 2
    if kind == "iphone":
        rr(d, [cx - 26, FY + 12, cx + 26, FY + 26], 7, (0, 0, 0, 255))
    else:
        d.ellipse([cx - 7, FY + 12, cx + 7, FY + 26], fill=(0, 0, 0, 255))
        d.ellipse([cx - 3, FY + 16, cx + 1, FY + 20], fill=(40, 50, 80, 255))
    glass_shine(img, (FX, FY, FX + fw, FY + fh))
    # --- dos
    rr(d, [BX, FY, BX + fw - 1, FY + fh - 1], int(R * S), back + (255,))
    if kind == "pixel":
        # deux tons : haut un peu plus foncé au-dessus de la barre photo
        top = tuple(int(c * 0.9) for c in back)
        d.rectangle([BX, FY + int(fh * 0.06), BX + fw - 1, FY + int(fh * 0.18)], fill=top + (255,))
    glass_shine(img, (BX, FY, BX + fw, FY + fh))
    # dos en miroir : le haut du téléphone reste en haut de la zone
    front = tx.region(FX, FY, fw, fh)
    backr = tx.region(BX, FY, fw, fh, flip=True)
    side = tx.color(frame)
    dark = tx.color((20, 20, 22))
    lensc = tx.color((10, 12, 20))
    glassc = tx.color((40, 60, 90))
    ring = tx.color(tuple(min(255, c + 30) for c in frame))
    # lentille : petite image ronde dans la texture
    LX, LY = 266, 8 + fh + 8
    d.ellipse([LX, LY, LX + 31, LY + 31], fill=(18, 18, 22, 255))
    d.ellipse([LX + 6, LY + 6, LX + 25, LY + 25], fill=(25, 40, 70, 255))
    d.ellipse([LX + 10, LY + 10, LX + 21, LY + 21], fill=(8, 10, 18, 255))
    d.ellipse([LX + 11, LY + 9, LX + 15, LY + 13], fill=(200, 220, 255, 255))
    lens = tx.region(LX, LY, 32, 32)
    # bosse photo (même couleur que le dos)
    bumpc = tx.color(tuple(max(0, c - 12) for c in back))

    mo = Model(name)
    mo.rbox(W, H, 0, T, R, front, backr, side, bevel=0.0012)
    # boutons latéraux
    if kind == "iphone":
        mo.box(0.0012, 0.012, T * 0.3, T * 0.7, side, cx=-W / 2 - 0.0005, cy=H / 2 - 0.022)
        mo.box(0.0012, 0.016, T * 0.3, T * 0.7, side, cx=-W / 2 - 0.0005, cy=H / 2 - 0.042)
        mo.box(0.0012, 0.016, T * 0.3, T * 0.7, side, cx=-W / 2 - 0.0005, cy=H / 2 - 0.062)
        mo.box(0.0012, 0.026, T * 0.3, T * 0.7, side, cx=W / 2 + 0.0005, cy=H / 2 - 0.05)
        # bosse carrée en haut à gauche (vue de dos = en haut à gauche ; ici X positif)
        bw = 0.036
        bcx, bcy = -(W / 2 - 0.004 - bw / 2), H / 2 - 0.004 - bw / 2
        flip = rot("Y", 180, (0, 0, T / 2))   # le dos est vers -Z
        mo.rbox(bw, bw, T, T + 0.0018, 0.008, bumpc, bumpc, bumpc, bevel=0.0006, cx=bcx, cy=bcy, m=flip)
        for (ox, oy) in ((-0.0085, 0.0085), (-0.0085, -0.0085), (0.0085, 0.0)):
            mo.cyl(0.0068, T + 0.0018, T + 0.0032, ring, cx=bcx + ox, cy=bcy + oy, m=flip, top=lens, seg=20)
    else:
        mo.box(0.0012, 0.030, T * 0.3, T * 0.7, side, cx=W / 2 + 0.0005, cy=H / 2 - 0.05)
        mo.box(0.0012, 0.012, T * 0.3, T * 0.7, side, cx=W / 2 + 0.0005, cy=H / 2 - 0.03)
        # barre photo horizontale qui traverse le dos
        flip = rot("Y", 180, (0, 0, T / 2))
        by = H / 2 - 0.030
        mo.rbox(W + 0.0006, 0.018, T, T + 0.0028, 0.008, dark, dark, side, bevel=0.0009, cy=by, m=flip, seg=6)
        for ox in (0.018, 0.005):
            mo.cyl(0.0052, T + 0.0028, T + 0.0034, lensc, cx=ox, cy=by, m=flip, top=lens, seg=20)
        mo.cyl(0.002, T + 0.0028, T + 0.0031, glassc, cx=-0.006, cy=by, m=flip, seg=10)
    return mo, tx


def iphone():
    return smartphone("IPhone", 0.0715, 0.147, 0.0080, 0.0105, "iphone")


def pixel():
    return smartphone("PixelPhone", 0.0720, 0.152, 0.0088, 0.0090, "pixel")


# ------------------------------------------------------------------ Nokia 2110 (forme années 90)
def nokia():
    W, H, T = 0.047, 0.134, 0.022
    tx = Tex(512)
    img, d = tx.img, tx.draw
    fw = 200; fh = int(fw * H / W)          # 570 > place : on réduit
    fh = 470; fw = int(fh * W / H)          # 164 x 470
    FX, FY, BX = 8, 8, 200
    body = (46, 48, 52)
    rr(d, [FX, FY, FX + fw - 1, FY + fh - 1], 18, body + (255,))
    # haut-parleur
    for i in range(5):
        x = FX + fw // 2 - 24 + i * 12
        rr(d, [x, FY + 18, x + 6, FY + 34], 3, (18, 18, 20, 255))
    # fenêtre de l'écran
    wx0, wy0, wx1, wy1 = FX + 16, FY + 48, FX + fw - 16, FY + 168
    rr(d, [wx0, wy0, wx1, wy1], 10, (20, 22, 24, 255))
    lx0, ly0, lx1, ly1 = wx0 + 12, wy0 + 14, wx1 - 12, wy1 - 18
    d.rectangle([lx0, ly0, lx1, ly1], fill=(150, 176, 120, 255))
    ink = (40, 56, 36, 255)
    for k in range(4):                         # barres de réseau
        d.rectangle([lx0 + 4, ly1 - 10 - k * 14, lx0 + 4 + 4 + k * 2, ly1 - 4 - k * 14], fill=ink)
    for k in range(3):                         # batterie
        d.rectangle([lx1 - 14, ly1 - 10 - k * 14, lx1 - 4, ly1 - 4 - k * 14], fill=ink)
    d.text(((lx0 + lx1) // 2, ly0 + 22), "AMERIGLOBE", font=font(10), fill=ink, anchor="mm")
    d.text(((lx0 + lx1) // 2, ly0 + 48), "12:00", font=font(18), fill=ink, anchor="mm")
    d.text(((lx0 + lx1) // 2, ly1 - 8), "Menu", font=font(9), fill=ink, anchor="mm")
    # touche de navigation (grande touche ovale) + touches C et flèches
    ky = wy1 + 14
    rr(d, [FX + 44, ky, FX + fw - 44, ky + 40], 20, (190, 192, 196, 255), outline=(20, 20, 20, 255), width=2)
    rr(d, [FX + 12, ky + 4, FX + 38, ky + 36], 10, (120, 124, 130, 255))
    rr(d, [FX + fw - 38, ky + 4, FX + fw - 12, ky + 36], 10, (120, 124, 130, 255))
    d.text((FX + 25, ky + 20), "C", font=font(13), fill=(20, 20, 20, 255), anchor="mm")
    d.text((FX + fw - 25, ky + 20), "^", font=font(13), fill=(20, 20, 20, 255), anchor="mm")
    # clavier 4 x 3
    keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
    kw, kh = (fw - 36) // 3, 46
    for i, k in enumerate(keys):
        cx = FX + 18 + (i % 3) * kw; cy = ky + 54 + (i // 3) * (kh + 6)
        rr(d, [cx + 2, cy, cx + kw - 4, cy + kh - 6], 12, (78, 82, 90, 255), outline=(20, 20, 22, 255), width=2)
        d.text((cx + kw // 2 - 1, cy + (kh - 6) // 2), k, font=font(18), fill=(230, 230, 220, 255), anchor="mm")
    # micro
    d.ellipse([FX + fw // 2 - 3, FY + fh - 20, FX + fw // 2 + 3, FY + fh - 14], fill=(15, 15, 15, 255))
    # --- dos : batterie avec étiquette (texte générique, pas de marque)
    rr(d, [BX, FY, BX + fw - 1, FY + fh - 1], 18, body + (255,))
    rr(d, [BX + 10, FY + 150, BX + fw - 11, FY + fh - 30], 12, (34, 36, 40, 255))
    rr(d, [BX + 26, FY + 230, BX + fw - 27, FY + 330], 6, (190, 190, 180, 255))
    d.text((BX + fw // 2, FY + 255), "NiMH", font=font(14), fill=(30, 30, 30, 255), anchor="mm")
    d.text((BX + fw // 2, FY + 280), "6.0V", font=font(12), fill=(30, 30, 30, 255), anchor="mm")
    d.text((BX + fw // 2, FY + 305), "1993", font=font(10), fill=(60, 60, 60, 255), anchor="mm")
    for i in range(6):
        d.line([BX + 30, FY + 60 + i * 8, BX + fw - 31, FY + 60 + i * 8], fill=(30, 32, 36, 255), width=2)
    front = tx.region(FX, FY, fw, fh)
    backr = tx.region(BX, FY, fw, fh, flip=True)
    side = tx.color((40, 42, 46))
    ant = tx.color((22, 22, 24))
    mo = Model("Nokia2110")
    mo.rbox(W, H, 0, T, 0.008, front, backr, side, bevel=0.004, seg=8)
    # antenne courte (en haut à droite, vue de face)
    mo.cyl(0.0042, H / 2 - 0.004, H / 2 + 0.016, ant, cx=W / 2 - 0.009, cy=-T * 0.6,
           m=rot("X", -90), seg=12, bevel=0.0012)
    return mo, tx


PHONES = [iphone, pixel, nokia]
