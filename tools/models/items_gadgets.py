# Last Signal : gadgets, chargeurs, antennes... (dessins originaux, aucun logo).
# Unités : mètres, objet posé sur z = 0, dessus vers +Z, "haut" de l'objet vers +Y.
import math
from PIL import ImageFont
from lsmodel import Model, Tex, rot, move, tube

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(px):
    return ImageFont.truetype(FONT, px)


def panel(tx, x, y, w, h, fill, r=6):
    tx.draw.rounded_rectangle([x, y, x + w - 1, y + h - 1], r, fill=tuple(fill) + (255,))
    return tx.region(x, y, w, h)


def txt(tx, xy, s, px, fill=(20, 20, 20)):
    tx.draw.text(xy, s, font=font(px), fill=tuple(fill) + (255,), anchor="mm")


def leds(tx, x, y, n, gap, color, r=3):
    for i in range(n):
        tx.draw.ellipse([x + i * gap - r, y - r, x + i * gap + r, y + r], fill=tuple(color) + (255,))


def grille(tx, x, y, w, h, color, step=6):
    for k in range(0, h, step):
        tx.draw.line([x, y + k, x + w, y + k], fill=tuple(color) + (255,), width=2)


# ---------------------------------------------------------------- recharge
def phone_charger():
    tx = Tex(128)
    white = (236, 236, 232)
    top = panel(tx, 4, 4, 60, 76, white, 8)
    tx.draw.rectangle([22, 58, 46, 66], fill=(60, 60, 60, 255))           # prise USB
    txt(tx, (34, 24), "5V 1A", 9, (150, 150, 150))
    s = tx.color(white); metal = tx.color((190, 190, 196)); cable = tx.color((30, 30, 30))
    mo = Model("PhoneCharger")
    mo.rbox(0.045, 0.055, 0, 0.028, 0.006, top, s, s, bevel=0.002)
    for x in (-0.006, 0.006):
        mo.box(0.0025, 0.016, 0.010, 0.016, metal, cx=x, cy=-0.0355)
    tube(mo, [(0, 0.026, 0.012), (0, 0.04, 0.008), (0.02, 0.05, 0.004), (0.035, 0.035, 0.003), (0.03, 0.0, 0.003),
              (0.04, -0.03, 0.003), (0.06, -0.035, 0.003)], 0.0018, cable)
    mo.box(0.008, 0.016, 0.0, 0.006, cable, cx=0.068, cy=-0.035)
    return mo, tx


def crank_charger():
    tx = Tex(128)
    orange = (232, 120, 30)
    top = panel(tx, 4, 4, 100, 56, orange, 8)
    tx.draw.rounded_rectangle([12, 12, 60, 50], 4, fill=(40, 40, 40, 255))
    grille(tx, 16, 18, 40, 28, (70, 70, 70))
    leds(tx, 76, 20, 3, 9, (80, 220, 90))
    txt(tx, (84, 44), "6V", 10, (40, 40, 40))
    s = tx.color(orange); grey = tx.color((60, 60, 64)); black = tx.color((25, 25, 25))
    mo = Model("CrankCharger")
    mo.rbox(0.11, 0.06, 0, 0.035, 0.012, top, s, s, bevel=0.004)
    mo.cyl(0.008, 0.035, 0.040, grey, cx=0.035, cy=0.0)
    mo.box(0.006, 0.045, 0.040, 0.046, grey, cx=0.035, cy=-0.018)
    mo.cyl(0.0045, 0.046, 0.066, black, cx=0.035, cy=-0.038, bevel=0.0015)
    return mo, tx


def power_bank():
    tx = Tex(128)
    blue = (34, 52, 92)
    top = panel(tx, 4, 4, 52, 104, blue, 8)
    leds(tx, 18, 92, 4, 8, (90, 180, 255), 2)
    s = tx.color(blue); port = tx.color((15, 15, 18))
    mo = Model("PowerBank")
    mo.rbox(0.07, 0.14, 0, 0.016, 0.01, top, s, s, bevel=0.003)
    mo.box(0.012, 0.002, 0.005, 0.010, port, cx=-0.012, cy=0.0705)
    mo.box(0.009, 0.002, 0.005, 0.010, port, cx=0.012, cy=0.0705)
    return mo, tx


def solar_charger():
    tx = Tex(256)
    frame = (30, 30, 34)
    top = panel(tx, 4, 4, 140, 240, frame, 4)
    for r in range(6):
        for c in range(3):
            x, y = 14 + c * 42, 14 + r * 38
            tx.draw.rectangle([x, y, x + 38, y + 34], fill=(30, 60, 130, 255))
            tx.draw.line([x, y + 17, x + 38, y + 17], fill=(170, 180, 200, 255), width=1)
            tx.draw.line([x + 19, y, x + 19, y + 34], fill=(170, 180, 200, 255), width=1)
    s = tx.color(frame)
    mo = Model("SolarCharger")
    mo.rbox(0.16, 0.28, 0, 0.008, 0.004, top, s, s, bevel=0.0015)
    mo.box(0.03, 0.02, 0.008, 0.02, s, cy=-0.12)
    return mo, tx


def bike_dynamo():
    tx = Tex(64)
    metal = tx.color((180, 182, 186)); black = tx.color((30, 30, 30)); rubber = tx.color((60, 60, 60))
    mo = Model("BikeDynamo")
    lay = rot("X", -90)   # cylindre couché le long de +Y
    mo.cyl(0.015, -0.035, 0.03, metal, m=move(0, 0, 0.016) @ lay, seg=18, bevel=0.002)
    mo.cyl(0.010, 0.03, 0.045, rubber, m=move(0, 0, 0.016) @ lay, seg=14)
    mo.box(0.012, 0.04, 0.0, 0.004, black, cy=-0.02)
    tube(mo, [(0, -0.035, 0.016), (0, -0.05, 0.01), (0.01, -0.07, 0.003)], 0.0015, black)
    return mo, tx


# ---------------------------------------------------------------- pièces de téléphone
def phone_case():
    tx = Tex(128)
    c = (150, 40, 50)
    top = panel(tx, 4, 4, 60, 120, c, 10)
    tx.draw.rounded_rectangle([10, 10, 34, 34], 6, fill=(30, 30, 30, 255))   # trou photo
    s = tx.color(c)
    mo = Model("PhoneCase")
    mo.rbox(0.076, 0.152, 0, 0.0095, 0.011, top, s, s, bevel=0.003)
    return mo, tx


def phone_screen():
    tx = Tex(128)
    glass = panel(tx, 4, 4, 58, 120, (14, 16, 22), 10)
    tx.draw.line([10, 30, 50, 90], fill=(120, 130, 150, 255), width=2)       # fissure
    tx.draw.line([30, 60, 18, 100], fill=(120, 130, 150, 255), width=1)
    s = tx.color((10, 10, 12))
    mo = Model("PhoneScreen")
    mo.rbox(0.07, 0.145, 0, 0.0018, 0.01, glass, s, s)
    return mo, tx


def phone_battery():
    tx = Tex(128)
    top = panel(tx, 4, 4, 60, 88, (176, 178, 184), 4)
    tx.draw.rectangle([10, 30, 58, 80], fill=(230, 230, 230, 255))
    txt(tx, (34, 44), "Li-ion", 10); txt(tx, (34, 60), "3.7V", 10)
    gold = tx.color((210, 170, 60)); s = tx.color((150, 152, 158))
    mo = Model("PhoneBattery")
    mo.rbox(0.045, 0.065, 0, 0.005, 0.002, top, s, s)
    for x in (-0.006, 0, 0.006):
        mo.box(0.003, 0.002, 0.005, 0.0055, gold, cx=x, cy=0.03)
    return mo, tx


def circuit_board():
    tx = Tex(128)
    top = panel(tx, 4, 4, 112, 80, (30, 110, 60), 2)
    for k in range(10):
        tx.draw.line([10 + k * 10, 10, 10 + k * 10 + 20, 78], fill=(200, 170, 70, 255), width=1)
    s = tx.color((30, 100, 55)); chip = tx.color((25, 25, 28)); cap = tx.color((40, 60, 140)); gold = tx.color((200, 170, 70))
    mo = Model("CircuitBoard")
    mo.box(0.10, 0.07, 0, 0.0016, s, top=top)
    mo.box(0.022, 0.022, 0.0016, 0.004, chip, cx=-0.02, cy=0.01)
    mo.box(0.014, 0.008, 0.0016, 0.003, chip, cx=0.02, cy=0.02)
    mo.box(0.014, 0.008, 0.0016, 0.003, chip, cx=0.02, cy=0.005)
    mo.cyl(0.003, 0.0016, 0.009, cap, cx=0.03, cy=-0.02)
    mo.cyl(0.003, 0.0016, 0.009, cap, cx=0.02, cy=-0.022)
    mo.box(0.03, 0.004, 0.0016, 0.006, gold, cx=-0.01, cy=-0.028)
    return mo, tx


# ---------------------------------------------------------------- écouteurs, cassettes
def earphones():
    tx = Tex(64)
    w = tx.color((240, 240, 240)); g = tx.color((60, 60, 64))
    mo = Model("Earphones")
    for x in (-0.02, 0.02):
        mo.cyl(0.008, 0, 0.012, w, cx=x, cy=0.03, seg=14, bevel=0.002)
        mo.dome(0.006, 0.012, g, cx=x, cy=0.03, seg=12, rings=3, hz=0.004)
    pts = [(-0.02, 0.022, 0.003), (-0.015, 0.0, 0.002), (0, -0.015, 0.002), (0.015, 0.0, 0.002), (0.02, 0.022, 0.003)]
    tube(mo, pts, 0.0012, w)
    tube(mo, [(0, -0.015, 0.002), (0.005, -0.04, 0.002), (-0.01, -0.06, 0.002), (0.0, -0.08, 0.002)], 0.0013, w)
    mo.box(0.006, 0.012, 0, 0.005, w, cy=-0.086)
    return mo, tx


def audiobook():
    tx = Tex(256)
    shell = (40, 40, 44)
    top = panel(tx, 4, 4, 200, 128, shell, 6)
    d = tx.draw
    d.rounded_rectangle([16, 12, 192, 92], 4, fill=(236, 226, 196, 255))
    d.rectangle([16, 12, 192, 30], fill=(190, 60, 50, 255))
    txt(tx, (104, 21), "LIVRE AUDIO", 12, (250, 250, 240))
    for k in range(3):
        d.line([28, 44 + k * 12, 180, 44 + k * 12], fill=(160, 150, 130, 255), width=1)
    d.rounded_rectangle([56, 58, 152, 86], 12, fill=(30, 30, 30, 255))
    for x in (76, 132):
        d.ellipse([x - 10, 62, x + 10, 82], fill=(200, 200, 200, 255))
        d.ellipse([x - 5, 67, x + 5, 77], fill=(30, 30, 30, 255))
    s = tx.color(shell)
    mo = Model("AudioBook")
    mo.rbox(0.10, 0.064, 0, 0.012, 0.003, top, top, s, bevel=0.001)
    return mo, tx


# ---------------------------------------------------------------- appareils tenus en main
def pager():
    tx = Tex(128)
    blk = (28, 28, 30)
    top = panel(tx, 4, 4, 90, 66, blk, 8)
    tx.draw.rectangle([12, 10, 86, 36], fill=(140, 170, 110, 255))
    txt(tx, (49, 23), "555-0142", 10, (30, 50, 30))
    for k in range(3):
        tx.draw.rounded_rectangle([18 + k * 24, 46, 34 + k * 24, 58], 4, fill=(90, 90, 96, 255))
    s = tx.color(blk); clip = tx.color((20, 20, 20))
    mo = Model("Pager")
    mo.rbox(0.06, 0.044, 0, 0.018, 0.006, top, s, s, bevel=0.003)
    mo.box(0.02, 0.035, -0.004, 0.0, clip, cy=0.0)
    return mo, tx


def signal_detector():
    tx = Tex(256)
    yel = (236, 190, 40)
    top = panel(tx, 4, 4, 96, 176, yel, 12)
    d = tx.draw
    d.rounded_rectangle([14, 14, 90, 74], 6, fill=(30, 30, 30, 255))
    d.rectangle([20, 20, 84, 68], fill=(30, 70, 40, 255))
    for k in range(6):
        h = 6 + k * 7
        d.rectangle([24 + k * 10, 64 - h, 30 + k * 10, 64], fill=(110, 240, 120, 255))
    for k in range(4):
        d.ellipse([20 + (k % 2) * 44, 90 + (k // 2) * 34, 44 + (k % 2) * 44, 114 + (k // 2) * 34], fill=(50, 50, 54, 255))
    txt(tx, (52, 166), "SIGNAL", 12, (40, 30, 0))
    s = tx.color(yel); blk = tx.color((25, 25, 28)); grip = tx.color((40, 40, 44))
    mo = Model("SignalDetector")
    mo.rbox(0.07, 0.13, 0, 0.03, 0.01, top, s, s, bevel=0.004)
    mo.box(0.07, 0.04, 0.0, 0.002, grip, cy=-0.04)
    lay = rot("X", -90)
    mo.cyl(0.004, 0.065, 0.075, blk, cx=0.022, cy=-0.015, m=lay)
    mo.cyl(0.0018, 0.075, 0.20, blk, cx=0.022, cy=-0.015, m=lay, seg=8)
    return mo, tx


def flipper():
    tx = Tex(128)
    white = (238, 238, 232)
    top = panel(tx, 4, 4, 110, 46, white, 16)
    d = tx.draw
    d.rounded_rectangle([14, 10, 58, 40], 4, fill=(250, 140, 40, 255))
    d.rectangle([18, 14, 54, 36], fill=(255, 170, 70, 255))
    txt(tx, (36, 25), "RF", 10, (60, 30, 0))
    d.ellipse([70, 12, 96, 38], fill=(200, 200, 196, 255))
    d.ellipse([78, 20, 88, 30], fill=(250, 140, 40, 255))
    s = tx.color(white); o = tx.color((250, 140, 40))
    mo = Model("FlipperZero")
    mo.rbox(0.10, 0.04, 0, 0.024, 0.014, top, s, s, bevel=0.005, seg=8)
    mo.box(0.012, 0.004, 0.008, 0.016, o, cx=-0.035, cy=0.021)
    return mo, tx


def jammer(name="Jammer", W=0.12, H=0.07, T=0.03, n=4, big=False):
    tx = Tex(128)
    blk = (32, 34, 36)
    top = panel(tx, 4, 4, 110, 66, blk, 6)
    d = tx.draw
    leds(tx, 18, 18, n if n <= 8 else 8, 11, (240, 60, 50), 3)
    d.rounded_rectangle([14, 34, 60, 60], 4, fill=(60, 60, 64, 255))
    txt(tx, (37, 47), "ON/OFF", 8, (200, 200, 200))
    grille(tx, 70, 32, 32, 30, (20, 20, 22), 5)
    s = tx.color(blk); a = tx.color((15, 15, 15)); tip = tx.color((70, 70, 70))
    mo = Model(name)
    mo.rbox(W, H, 0, T, 0.006, top, s, s, bevel=0.003)
    lay = rot("X", -90)
    L = 0.12 if not big else 0.2
    for i in range(n):
        x = -W / 2 + W * (i + 0.5) / n
        mo.cyl(0.004, H / 2, H / 2 + 0.01, tip, cx=x, cy=-T * 0.5, m=lay, seg=10)
        mo.cyl(0.0028, H / 2 + 0.01, H / 2 + L, a, cx=x, cy=-T * 0.5, m=lay, seg=8, bevel=0.001)
    return mo, tx


def jammer_station():
    return jammer("JammerStation", 0.30, 0.20, 0.08, 8, True)


def gps_tracker():
    tx = Tex(64)
    top = panel(tx, 2, 2, 40, 40, (24, 24, 26), 20)
    tx.draw.ellipse([18, 6, 24, 12], fill=(60, 200, 255, 255))
    s = tx.color((24, 24, 26))
    mo = Model("GPSTracker")
    mo.rbox(0.04, 0.04, 0, 0.012, 0.02, top, s, s, bevel=0.003, seg=8)
    return mo, tx


# ---------------------------------------------------------------- maison connectée
def motion_sensor():
    tx = Tex(64)
    w = (240, 240, 236)
    top = panel(tx, 2, 2, 40, 58, w, 6)
    tx.draw.ellipse([30, 6, 34, 10], fill=(220, 50, 50, 255))
    s = tx.color(w); lens = tx.color((250, 250, 250))
    mo = Model("MotionSensor")
    mo.rbox(0.06, 0.09, 0, 0.03, 0.008, top, s, s, bevel=0.003)
    mo.dome(0.016, 0.03, lens, cy=0.012, seg=16, rings=5, hz=0.012)
    return mo, tx


def smart_plug():
    tx = Tex(64)
    w = (244, 244, 240)
    top = panel(tx, 2, 2, 40, 40, w, 8)
    d = tx.draw
    d.ellipse([8, 8, 36, 36], outline=(80, 180, 255, 255), width=2)
    d.ellipse([15, 19, 19, 23], fill=(30, 30, 30, 255)); d.ellipse([25, 19, 29, 23], fill=(30, 30, 30, 255))
    s = tx.color(w); metal = tx.color((190, 190, 196))
    mo = Model("SmartPlug")
    mo.rbox(0.05, 0.05, 0.0, 0.04, 0.01, top, s, s, bevel=0.003)
    for x in (-0.0095, 0.0095):
        mo.cyl(0.002, -0.018, 0.0, metal, cx=x, seg=8)
    return mo, tx


def door_sensor():
    tx = Tex(64)
    w = (242, 242, 238)
    top = panel(tx, 2, 2, 26, 58, w, 4)
    tx.draw.ellipse([12, 8, 16, 12], fill=(60, 200, 90, 255))
    s = tx.color(w)
    mo = Model("DoorSensor")
    mo.rbox(0.022, 0.06, 0, 0.014, 0.003, top, s, s, bevel=0.002, cx=-0.012)
    mo.rbox(0.012, 0.04, 0, 0.012, 0.003, s, s, s, bevel=0.002, cx=0.012)
    return mo, tx


def security_camera():
    tx = Tex(64)
    w = tx.color((236, 236, 232)); blk = tx.color((20, 20, 24))
    lens = panel(tx, 2, 2, 30, 30, (20, 20, 24), 15)
    tx.draw.ellipse([9, 9, 25, 25], fill=(40, 60, 110, 255))
    tx.draw.ellipse([12, 11, 16, 15], fill=(200, 220, 255, 255))
    mo = Model("SecurityCamera")
    mo.box(0.05, 0.05, 0, 0.006, w)                                   # socle
    tube(mo, [(0, 0, 0.006), (0, 0.0, 0.03), (0, 0.02, 0.05)], 0.005, w)
    lay = rot("X", -90)
    body = move(0, 0.0, 0.06) @ lay
    mo.cyl(0.022, -0.04, 0.07, w, m=body, seg=20, bevel=0.003)
    mo.cyl(0.016, 0.07, 0.075, blk, m=body, seg=20, top=lens)
    mo.box(0.05, 0.03, 0.0, 0.003, w, m=move(0, 0.045, 0.08))         # visière
    return mo, tx


def answering_machine(name="AnsweringMachine", names=("PLAY", "STOP", "REW", "FF", "MEMO", "DEL")):
    tx = Tex(256)
    blk = (34, 34, 38)
    top = panel(tx, 4, 4, 200, 150, blk, 8)
    d = tx.draw
    d.rounded_rectangle([16, 16, 110, 74], 6, fill=(20, 20, 22, 255))
    d.rectangle([24, 24, 102, 66], fill=(60, 50, 40, 255))
    for x in (46, 80):
        d.ellipse([x - 9, 36, x + 9, 54], fill=(230, 230, 230, 255))
    d.rectangle([124, 20, 188, 44], fill=(170, 40, 30, 255))
    txt(tx, (156, 32), "0 3", 16, (255, 110, 90))
    for i, n in enumerate(names):
        x, y = 18 + (i % 3) * 62, 90 + (i // 3) * 30
        d.rounded_rectangle([x, y, x + 54, y + 22], 6, fill=(80, 80, 86, 255))
        txt(tx, (x + 27, y + 11), n, 9, (230, 230, 230))
    d.ellipse([170, 56, 182, 68], fill=(80, 255, 80, 255))
    s = tx.color(blk)
    mo = Model(name)
    # boîtier en pente : dessus incliné vers l'avant
    m = rot("X", -8, (0, -0.075, 0.02))
    mo.rbox(0.20, 0.15, 0.0, 0.04, 0.01, top, s, s, bevel=0.004, m=m)
    mo.box(0.19, 0.14, 0.0, 0.03, s)
    return mo, tx


def business_card():
    tx = Tex(128)
    top = panel(tx, 4, 4, 112, 72, (246, 244, 236), 2)
    d = tx.draw
    d.rectangle([4, 4, 115, 16], fill=(20, 70, 140, 255))
    txt(tx, (60, 30), "AmeriGlobe", 13, (20, 70, 140))
    txt(tx, (60, 46), "Communications", 9, (60, 60, 60))
    txt(tx, (60, 64), "Tel. 555-0100", 8, (60, 60, 60))
    back = panel(tx, 4, 82, 112, 72, (246, 244, 236), 2)
    s = tx.color((240, 238, 230))
    mo = Model("BusinessCard")
    mo.box(0.085, 0.055, 0, 0.0006, s, top=top)
    return mo, tx


def post_it():
    tx = Tex(64)
    top = panel(tx, 2, 2, 60, 60, (250, 236, 110), 1)
    for k in range(4):
        tx.draw.line([10, 16 + k * 10, 50 - (k % 2) * 12, 16 + k * 10], fill=(40, 50, 120, 255), width=1)
    s = tx.color((240, 222, 100))
    mo = Model("PostIt")
    mo.box(0.076, 0.076, 0, 0.008, s, top=top)
    return mo, tx


def car_box():
    tx = Tex(128)
    top = panel(tx, 4, 4, 100, 70, (26, 26, 28), 6)
    leds(tx, 20, 18, 3, 12, (60, 220, 90))
    txt(tx, (54, 50), "CAN-LINK", 10, (160, 160, 160))
    s = tx.color((26, 26, 28)); red = tx.color((200, 40, 30)); yel = tx.color((230, 190, 40)); blk = tx.color((15, 15, 15))
    mo = Model("CarBox")
    mo.rbox(0.10, 0.07, 0, 0.03, 0.006, top, s, s, bevel=0.002)
    for i, c in enumerate((red, yel, blk)):
        x = -0.02 + i * 0.012
        tube(mo, [(x, -0.035, 0.012), (x, -0.06, 0.008), (x + 0.01, -0.08, 0.003), (x + 0.005, -0.1, 0.002)], 0.0016, c)
    return mo, tx


# ---------------------------------------------------------------- réseau : relais, antennes
def private_relay():
    tx = Tex(128)
    wh = (230, 232, 236)
    top = panel(tx, 4, 4, 110, 74, wh, 8)
    leds(tx, 20, 64, 5, 12, (60, 200, 255), 2)
    grille(tx, 20, 14, 76, 36, (205, 207, 212), 6)
    s = tx.color(wh); blk = tx.color((30, 30, 32))
    mo = Model("PrivateRelay")
    mo.rbox(0.18, 0.12, 0, 0.035, 0.01, top, s, s, bevel=0.004)
    for x, lean in ((-0.07, -12), (0.07, 12)):
        a = rot("Y", lean, (x, 0.055, 0.02))
        mo.cyl(0.005, 0.02, 0.16, blk, cx=x, cy=0.055, m=a, seg=10, bevel=0.002)
    return mo, tx


def radio_bridge():
    tx = Tex(128)
    olive = (70, 80, 60)
    top = panel(tx, 4, 4, 110, 76, olive, 6)
    d = tx.draw
    d.rectangle([12, 12, 64, 34], fill=(20, 30, 20, 255))
    txt(tx, (38, 23), "146.52", 11, (120, 255, 120))
    for k in range(2):
        d.ellipse([74 + k * 18, 14, 88 + k * 18, 28], fill=(30, 30, 30, 255))
    grille(tx, 14, 44, 90, 30, (50, 58, 44), 5)
    s = tx.color(olive); blk = tx.color((20, 20, 20))
    mo = Model("RadioBridge")
    mo.rbox(0.15, 0.10, 0, 0.05, 0.006, top, s, s, bevel=0.003)
    mo.cyl(0.004, 0.05, 0.26, blk, cx=0.06, cy=0.04, seg=8, bevel=0.0015)
    return mo, tx


def small_antenna():
    tx = Tex(64)
    blk = tx.color((25, 25, 27)); metal = tx.color((170, 172, 176))
    mo = Model("SmallAntenna")
    mo.cyl(0.03, 0, 0.012, blk, seg=20, bevel=0.003)
    mo.cyl(0.006, 0.012, 0.04, blk, seg=12)
    mo.cyl(0.0025, 0.04, 0.32, metal, seg=8)
    mo.cyl(0.004, 0.32, 0.326, blk, seg=8)
    tube(mo, [(0.03, 0, 0.004), (0.06, 0.01, 0.002), (0.1, -0.02, 0.002)], 0.002, blk)
    mo.views = [(25, -30), (60, 150)]
    return mo, tx


def antenna_kit():
    tx = Tex(128)
    green = (60, 70, 50)
    top = panel(tx, 4, 4, 116, 74, green, 6)
    d = tx.draw
    d.rectangle([40, 24, 84, 54], fill=(220, 220, 200, 255))
    txt(tx, (62, 34), "KIT", 11); txt(tx, (62, 46), "ANTENNE", 8)
    s = tx.color(green); metal = tx.color((180, 182, 186)); strap = tx.color((30, 30, 30))
    mo = Model("AntennaKit")
    mo.rbox(0.40, 0.25, 0, 0.10, 0.02, top, s, s, bevel=0.006)
    mo.box(0.10, 0.02, 0.10, 0.13, strap)                          # poignée
    lay = rot("Y", 90)
    for k in range(3):
        mo.cyl(0.006, -0.24, 0.24, metal, cx=-0.1 - k * 0.014, cy=-0.09 + k * 0.012, m=move(0, 0, 0.0) @ lay, seg=8)
    return mo, tx


def satellite_dish():
    tx = Tex(64)
    white = tx.color((236, 236, 232)); inner = tx.color((222, 222, 218)); grey = tx.color((110, 112, 116)); blk = tx.color((25, 25, 25))
    mo = Model("SatelliteDish")
    tilt = rot("X", 30, (0, 0, 0.32))
    mo.dish(0.30, 0.08, 0.006, inner, white, m=move(0, 0, 0.32) @ tilt)
    mo.box(0.16, 0.12, 0, 0.012, grey)                               # pied
    tube(mo, [(0, 0, 0.012), (0, 0.0, 0.30)], 0.02, grey)
    tube(mo, [(0, -0.2, 0.2), (0, -0.05, 0.47)], 0.008, grey)        # bras de la tête
    mo.box(0.04, 0.06, 0.0, 0.04, blk, m=move(0, -0.06, 0.45) @ rot("X", 30))
    mo.views = [(30, -150), (30, 30)]
    return mo, tx


def data_server():
    tx = Tex(256)
    grey = (60, 62, 66)
    top = panel(tx, 4, 4, 220, 200, (150, 152, 156), 2)
    for k in range(10):
        tx.draw.line([14, 20 + k * 18, 214, 20 + k * 18], fill=(130, 132, 136, 255), width=2)
    front = panel(tx, 4, 210, 220, 42, grey, 2)
    d = tx.draw
    for k in range(4):
        d.rectangle([12 + k * 34, 216, 42 + k * 34, 246], fill=(36, 36, 40, 255))
        d.ellipse([36 + k * 34, 220, 40 + k * 34, 224], fill=(60, 220, 90, 255))
    d.rectangle([160, 220, 216, 242], fill=(20, 30, 50, 255))
    txt(tx, (188, 231), "SRV-1", 9, (120, 200, 255))
    s = tx.color((140, 142, 146))
    mo = Model("DataServer")
    mo.box(0.44, 0.40, 0, 0.088, s, top=top)
    # face avant (vers -Y) : plaque fine avec la texture
    mo.box(0.44, 0.088, 0, 0.004, s, top=front, m=move(0, -0.2, 0.044) @ rot("X", 90))
    return mo, tx


GADGETS = [phone_charger, crank_charger, power_bank, solar_charger, bike_dynamo, phone_case, phone_screen,
           phone_battery, circuit_board, earphones, audiobook, pager, signal_detector, flipper, jammer,
           jammer_station, gps_tracker, motion_sensor, smart_plug, door_sensor, security_camera,
           answering_machine, business_card, post_it, car_box, private_relay, radio_bridge, small_antenna,
           antenna_kit, satellite_dish, data_server]


def sim_card():
    """Carte SIM : blanche, coin coupé, puce dorée, bande bleue en bas (comme l'icône)."""
    tx = Tex(64)
    d = tx.draw
    W, H = 0.025, 0.015
    d.polygon([(2, 2), (52, 2), (60, 10), (60, 36), (2, 36)], fill=(246, 246, 242, 255))   # coin coupé en haut à droite
    d.rectangle([2, 28, 60, 36], fill=(40, 90, 190, 255))
    d.rounded_rectangle([8, 9, 24, 23], 2, fill=(214, 176, 70, 255))
    d.line([8, 16, 24, 16], fill=(160, 120, 30, 255)); d.line([16, 9, 16, 23], fill=(160, 120, 30, 255))
    top = tx.region(2, 2, 59, 35)
    s = tx.color((240, 240, 236))
    c = 0.004
    outline = lambda dd: [(W / 2 - dd, -H / 2 + dd), (W / 2 - dd, H / 2 - c - dd * 0.4), (W / 2 - c - dd * 0.4, H / 2 - dd),
                          (-W / 2 + dd, H / 2 - dd), (-W / 2 + dd, -H / 2 + dd)]
    mo = Model("SimCard")
    mo.prism(outline, 0.0, 0.0008, top, s, s)
    mo.views = [(70, -20)]
    return mo, tx


GADGETS.append(sim_card)
