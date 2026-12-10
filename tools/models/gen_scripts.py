# Écrit media/scripts/LastSignal_models.txt (les "model" du jeu) et branche les objets
# de LastSignal_items.txt sur leurs modèles 3D. Python simple (pas besoin de Blender).
#   python3 tools/models/gen_scripts.py
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "..", "LastSignal", "common", "media")

# Taille : les fichiers .glb sont en mètres, taille réelle -> scale = 1.0.
SCALE = 1.0

# Objets tenus en main : position dans la main droite (Bip01_Prop1). La main gauche
# (Bip01_Prop2) prend les mêmes valeurs avec le premier décalage inversé.
# Valeurs de départ, à affiner en jeu avec l'outil de réglage (LastSignal_ModelTuner.lua).
HAND = {
    "Nokia2110":      ((0.0, 0.0, 0.0), (150.0, 180.0, 0.0)),
    "IPhone":         ((0.0, 0.0, 0.0), (150.0, 180.0, 0.0)),
    "PixelPhone":     ((0.0, 0.0, 0.0), (150.0, 180.0, 0.0)),
    "Pager":          ((0.0, 0.0, 0.0), (150.0, 180.0, 0.0)),
    "SignalDetector": ((0.0, 0.0, 0.0), (150.0, 180.0, 0.0)),
    "FlipperZero":    ((0.0, 0.0, 0.0), (150.0, 180.0, 0.0)),
    "Jammer":         ((0.0, 0.0, 0.0), (150.0, 180.0, 0.0)),
    "Pager_FR":       ((0.0, 0.0, 0.0), (150.0, 180.0, 0.0)),
}

# Objets posés au sol (tous les modèles). Les PC n'ont pas encore d'objet (lot 11).
GROUND = ["Nokia2110", "IPhone", "PixelPhone", "PhoneCharger", "CrankCharger", "PowerBank", "SolarCharger",
          "BikeDynamo", "PhoneCase", "PhoneScreen", "PhoneBattery", "CircuitBoard", "Earphones", "AudioBook",
          "Pager", "SignalDetector", "FlipperZero", "Jammer", "JammerStation", "GPSTracker", "MotionSensor",
          "SmartPlug", "DoorSensor", "SecurityCamera", "AnsweringMachine", "BusinessCard", "PostIt", "CarBox",
          "PrivateRelay", "RadioBridge", "SmallAntenna", "AntennaKit", "SatelliteDish", "DataServer",
          "Laptop486", "PowerBook", "Laptop2026", "MacBook",
          "DesktopPC486", "DesktopCompact", "DesktopTower2026", "DesktopAllInOne2026",
          # versions françaises (même objet, autre modèle : LastSignal_France.lua) + Minitel, télécarte (lot 11)
          "PhoneCharger_FR", "SmartPlug_FR", "AnsweringMachine_FR", "BusinessCard_FR", "Pager_FR",
          "Minitel", "Telecarte", "ServerRack", "SimCard"]


def v3(t):
    return "%.4f %.4f %.4f" % t


def model(name, suffix, attachments):
    out = ["    model %s_%s" % (name, suffix), "    {",
           "        mesh = LastSignal/%s," % name,
           "        texture = LastSignal/%s," % name,
           "        scale = %.4f," % SCALE]
    for aid, off, rot in attachments:
        out += ["", "        attachment %s" % aid, "        {",
                "            offset = %s," % v3(off), "            rotate = %s," % v3(rot),
                "            scale = 1.0000,", "        }"]
    out.append("    }")
    return "\n".join(out)


def write_models():
    parts = ["/* Last Signal : modèles 3D des objets (fabriqués par tools/models/build_models.py).",
             "   _Hand = dans la main (StaticModel), _Ground = posé au sol (WorldStaticModel). */",
             "module LastSignal", "{", "    imports", "    {", "        Base", "    }", ""]
    for name in GROUND:
        if name in HAND:
            off, rot = HAND[name]
            parts.append(model(name, "Hand", [("Bip01_Prop1", off, rot),
                                              ("Bip01_Prop2", (-off[0], off[1], off[2]), rot)]))
            parts.append("")
        parts.append(model(name, "Ground", [("world", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))]))
        parts.append("")
    parts.append("}")
    path = os.path.join(MEDIA, "scripts", "LastSignal_models.txt")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(parts) + "\n")
    print("écrit", path)


def item_model(item):
    if item.startswith("AudioBook_"):
        return "AudioBook"
    return item if item in GROUND else None


def patch_items():
    path = os.path.join(MEDIA, "scripts", "LastSignal_items.txt")
    src = open(path, encoding="utf-8").read()
    out, n = [], 0
    blocks = re.split(r"(\n    item \w+\n    \{\n.*?\n    \})", src, flags=re.S)
    for b in blocks:
        m = re.match(r"\n    item (\w+)\n", b)
        if m and item_model(m.group(1)):
            name = item_model(m.group(1))
            # retire d'anciennes lignes de modèle, puis ajoute les nouvelles avant "}"
            b = re.sub(r"\n        (StaticModel|WorldStaticModel|primaryAnimMask|secondaryAnimMask) = [^\n]*", "", b)
            add = ["        WorldStaticModel = LastSignal.%s_Ground," % name]
            if name in HAND:
                add = ["        StaticModel = LastSignal.%s_Hand," % name,
                       "        primaryAnimMask = HoldingTorchRight,",
                       "        secondaryAnimMask = HoldingTorchLeft,"] + add
            b = b[: b.rindex("\n    }")] + "\n" + "\n".join(add) + "\n    }"
            n += 1
        out.append(b)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("".join(out))
    print("objets branchés :", n)


write_models()
patch_items()
