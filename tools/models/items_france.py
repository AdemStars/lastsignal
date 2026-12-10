# Last Signal : versions françaises (carte Project France) et baie de serveurs.
# Les objets restent les mêmes ; sur une carte française, le jeu prend ces modèles
# à la place (voir LastSignal_France.lua). Dessins originaux, aucun logo ni marque.
import math
from lsmodel import Model, Tex, rot, move, tube
from items_gadgets import panel, txt, leds, grille, answering_machine

WHITE = (238, 236, 230)


def _round_pins(mo, mat, z, cx=0.0, cy=0.0, length=0.019, m=None):
    """Deux broches rondes (prise française, entraxe 19 mm, diamètre 4,8 mm) vers -Z."""
    for x in (-0.0095, 0.0095):
        mo.cyl(0.0024, z - length, z, mat, cx=cx + x, cy=cy, m=m, seg=10, bevel=0.0008)


def phone_charger_fr():
    """Chargeur à prise ronde (type E/F) : corps blanc, embase ronde et deux broches."""
    tx = Tex(128)
    top = panel(tx, 4, 4, 64, 80, WHITE, 10)
    txt(tx, (36, 24), "220V", 10, (150, 150, 150))
    txt(tx, (36, 40), "6V 300mA", 8, (150, 150, 150))
    txt(tx, (36, 60), "NF", 12, (120, 120, 120))
    s = tx.color(WHITE); metal = tx.color((196, 196, 200)); cable = tx.color((235, 235, 235)); grey = tx.color((210, 208, 200))
    mo = Model("PhoneCharger_FR")
    mo.rbox(0.048, 0.062, 0, 0.034, 0.008, top, s, s, bevel=0.003)
    # embase ronde côté prise (vers -Y) + broches, couchées vers -Y
    lay = rot("X", 90)
    face = move(0, -0.031, 0.017) @ lay
    mo.cyl(0.0185, 0.0, 0.010, grey, m=face, seg=24, bevel=0.002)
    for x in (-0.0095, 0.0095):
        mo.cyl(0.0024, 0.010, 0.029, metal, cx=x, m=face, seg=10, bevel=0.0008)
    tube(mo, [(0, 0.031, 0.012), (0, 0.045, 0.008), (0.025, 0.055, 0.004), (0.04, 0.03, 0.003), (0.03, 0.0, 0.003),
              (0.045, -0.03, 0.003), (0.065, -0.03, 0.003)], 0.0018, cable)
    mo.box(0.007, 0.014, 0.0, 0.006, tx.color((40, 40, 40)), cx=0.072, cy=-0.03)
    return mo, tx


def smart_plug_fr():
    """Prise connectée française : prise femelle avec broche de terre, prise mâle ronde derrière."""
    tx = Tex(64)
    top = panel(tx, 2, 2, 48, 48, WHITE, 10)
    d = tx.draw
    d.ellipse([7, 7, 45, 45], fill=(222, 220, 214, 255))                   # puits de la prise
    d.ellipse([13, 23, 19, 29], fill=(40, 40, 40, 255))                    # trous des broches
    d.ellipse([33, 23, 39, 29], fill=(40, 40, 40, 255))
    d.arc([4, 4, 48, 48], 200, 340, fill=(80, 180, 255, 255), width=2)     # anneau lumineux
    s = tx.color(WHITE); metal = tx.color((196, 196, 200)); grey = tx.color((214, 212, 206))
    mo = Model("SmartPlug_FR")
    mo.rbox(0.058, 0.058, 0.0, 0.045, 0.012, top, s, s, bevel=0.004)
    mo.cyl(0.0024, 0.045, 0.054, metal, cx=0, cy=0.0, seg=10, bevel=0.0008)  # broche de terre (mâle)
    mo.cyl(0.0185, -0.008, 0.0, grey, seg=24)                                # embase ronde dessous
    _round_pins(mo, metal, -0.008)
    return mo, tx


def answering_machine_fr():
    mo, tx = answering_machine("AnsweringMachine_FR", ("LECTURE", "STOP", "RETOUR", "AVANCE", "MEMO", "EFFACER"))
    # cordon téléphonique avec la prise en T (conjoncteur) au bout
    wht = tx.color(WHITE); grey = tx.color((180, 180, 176))
    tube(mo, [(0.09, 0.07, 0.015), (0.12, 0.09, 0.006), (0.16, 0.06, 0.003), (0.17, 0.0, 0.003)], 0.0018, grey)
    mo.box(0.034, 0.012, 0.0, 0.014, wht, cx=0.17, cy=-0.006)                # barre du T
    mo.box(0.012, 0.030, 0.0, 0.012, wht, cx=0.17, cy=-0.027)                # pied du T
    return mo, tx


def business_card_fr():
    tx = Tex(128)
    top = panel(tx, 4, 4, 112, 72, (246, 244, 236), 2)
    d = tx.draw
    d.rectangle([4, 4, 13, 75], fill=(30, 60, 140, 255))
    d.rectangle([14, 4, 22, 75], fill=(250, 250, 250, 255))
    d.rectangle([23, 4, 31, 75], fill=(200, 40, 40, 255))
    txt(tx, (74, 22), "SERVICE", 11, (30, 60, 140))
    txt(tx, (74, 36), "RESEAU", 11, (30, 60, 140))
    txt(tx, (74, 52), "Antennes & relais", 7, (60, 60, 60))
    txt(tx, (74, 66), "Tel. 01 30 45 12 00", 7, (60, 60, 60))
    s = tx.color((240, 238, 230))
    mo = Model("BusinessCard_FR")
    mo.box(0.085, 0.055, 0, 0.0006, s, top=top)
    return mo, tx


def pager_fr():
    """Bipeur coloré à la française (coque bleue translucide, écran "RAPPELER")."""
    tx = Tex(128)
    body = (40, 110, 200)
    top = panel(tx, 4, 4, 90, 66, body, 14)
    d = tx.draw
    d.rounded_rectangle([12, 10, 86, 36], 4, fill=(150, 180, 120, 255))
    txt(tx, (49, 18), "RAPPELER", 9, (30, 50, 30))
    txt(tx, (49, 29), "01 30 45 12 00", 8, (30, 50, 30))
    d.ellipse([20, 44, 36, 60], fill=(250, 210, 40, 255))
    d.ellipse([62, 44, 78, 60], fill=(250, 80, 120, 255))
    s = tx.color(body); clip = tx.color((25, 60, 120))
    mo = Model("Pager_FR")
    mo.rbox(0.062, 0.046, 0, 0.017, 0.012, top, s, s, bevel=0.004, seg=8)
    mo.box(0.02, 0.035, -0.004, 0.0, clip)
    return mo, tx


def minitel():
    """Terminal de 1993 à clavier rabattable (dessin original, sans marque). Modèle seul (lot 11)."""
    tx = Tex(256)
    case = (120, 96, 72)
    front = panel(tx, 4, 4, 160, 140, case, 10)
    d = tx.draw
    d.rounded_rectangle([18, 14, 150, 122], 8, fill=(30, 30, 30, 255))
    d.rectangle([28, 22, 140, 112], fill=(16, 20, 18, 255))
    for k, line in enumerate(["3615 SURVIE", "", "1 ANNUAIRE", "2 MESSAGES", "3 METEO", "", "Envoi"]):
        d.text((34, 26 + k * 12), line, fill=(220, 220, 220, 255))
    kb = panel(tx, 4, 150, 200, 80, (200, 190, 170), 4)
    for r in range(5):
        for c in range(13):
            x, y = 10 + c * 15, 156 + r * 14
            d.rectangle([x, y, x + 12, y + 11], fill=(70, 66, 60, 255))
    d.rectangle([168, 156, 200, 166], fill=(40, 120, 200, 255))           # touche "Envoi"
    s = tx.color(case); kbs = tx.color((190, 180, 160))
    mo = Model("Minitel")
    mo.rbox(0.25, 0.22, 0.0, 0.22, 0.02, s, s, s, bevel=0.01, cy=0.04)     # boîtier
    mo.box(0.24, 0.21, 0, 0.004, s, top=front, m=move(0, -0.072, 0.115) @ rot("X", 80))
    mo.box(0.25, 0.10, 0.0, 0.02, kbs, top=kb, cy=-0.13)                   # clavier rabattu devant
    mo.views = [(25, -30), (30, 150)]
    return mo, tx


def telecarte():
    tx = Tex(128)
    top = panel(tx, 4, 4, 108, 68, (40, 120, 190), 4)
    d = tx.draw
    d.rounded_rectangle([14, 24, 34, 44], 3, fill=(220, 180, 70, 255))     # puce
    d.line([14, 34, 34, 34], fill=(150, 110, 30, 255)); d.line([24, 24, 24, 44], fill=(150, 110, 30, 255))
    txt(tx, (74, 22), "TELECARTE", 10, (250, 250, 250))
    txt(tx, (74, 40), "50 unites", 9, (220, 230, 250))
    s = tx.color((40, 120, 190))
    mo = Model("Telecarte")
    mo.box(0.085, 0.054, 0, 0.0008, s, top=top)
    return mo, tx


def server_rack():
    """Baie de serveurs (armoire 19 pouces, 24 U) ouverte devant, avec 3 serveurs rangés."""
    tx = Tex(256)
    blk = (36, 38, 42)
    d = tx.draw
    unit = panel(tx, 4, 4, 220, 40, (58, 60, 64), 2)                         # façade d'un serveur
    for k in range(4):
        d.rectangle([10 + k * 30, 10, 36 + k * 30, 38], fill=(30, 30, 34, 255))
        d.ellipse([31 + k * 30, 13, 35 + k * 30, 17], fill=(60, 220, 90, 255))
    d.rectangle([150, 14, 214, 34], fill=(20, 30, 50, 255))
    txt(tx, (182, 24), "SRV", 9, (120, 200, 255))
    blank = panel(tx, 4, 50, 220, 20, (28, 28, 30), 2)                        # cache d'un emplacement vide
    for k in range(10):
        d.ellipse([12 + k * 21, 57, 18 + k * 21, 63], fill=(18, 18, 20, 255))
    top = panel(tx, 4, 76, 120, 160, blk, 4)
    grille(tx, 14, 90, 100, 130, (26, 26, 30), 8)
    s = tx.color(blk); rail = tx.color((150, 152, 156)); inner = tx.color((22, 22, 24))
    W, D, H = 0.60, 0.80, 1.20
    t = 0.02
    mo = Model("ServerRack")
    mo.box(W, D, 0.0, 0.06, s)                                                # socle
    mo.box(W, D, H - t, H, s, top=top)                                        # toit
    mo.box(t, D, 0.06, H - t, s, cx=-W / 2 + t / 2)                           # côtés
    mo.box(t, D, 0.06, H - t, s, cx=W / 2 - t / 2)
    mo.box(W - 2 * t, t, 0.06, H - t, inner, cy=D / 2 - t / 2)                # fond
    for x in (-W / 2 + 0.045, W / 2 - 0.045):                                 # montants avant
        mo.box(0.02, 0.02, 0.06, H - t, rail, cx=x, cy=-D / 2 + 0.05)
    face = lambda z, h: move(0, -D / 2 + 0.06, z + h / 2) @ rot("X", 90)
    z = 0.10
    for k in range(13):                                                       # 3 serveurs + caches
        h = 0.088 if k in (2, 3, 7) else 0.044
        if h > 0.05:
            mo.box(W - 0.12, D - 0.12, z, z + h - 0.004, inner, cy=0.0)
            mo.box(W - 0.10, h - 0.004, 0, 0.004, s, top=unit, m=face(z, h - 0.004))
        else:
            mo.box(W - 0.10, h - 0.004, 0, 0.004, s, top=blank, m=face(z, h - 0.004))
        z += h
    mo.views = [(20, -30), (25, 150)]
    return mo, tx


FRANCE = [phone_charger_fr, smart_plug_fr, answering_machine_fr, business_card_fr, pager_fr, minitel, telecarte, server_rack]
