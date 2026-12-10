# Fabrique tous les modèles 3D de Last Signal.
#   /chemin/python-avec-bpy build_models.py [--preview DOSSIER] [noms...]
# Écrit : LastSignal/common/media/models_X/LastSignal/<Nom>.glb
#         LastSignal/common/media/textures/LastSignal/<Nom>.png
import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.join(HERE, "..", "..", "LastSignal", "common", "media")
OUT_MESH = os.path.join(ROOT, "models_X", "LastSignal")
OUT_TEX = os.path.join(ROOT, "textures", "LastSignal")

import items_phones  # noqa: E402
ALL = list(items_phones.PHONES)
try:
    import items_gadgets  # noqa: E402
    ALL += items_gadgets.GADGETS
except ImportError:
    pass
try:
    import items_france  # noqa: E402
    ALL += items_france.FRANCE
except ImportError:
    pass
try:
    import items_computers  # noqa: E402
    ALL += items_computers.COMPUTERS
except ImportError:
    pass


VIEWS = {}


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def export(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    path = os.path.join(OUT_MESH, obj.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB",
                              export_materials="NONE", export_yup=True, export_normals=True,
                              export_texcoords=True, export_apply=True, export_extras=False)
    return path


def preview(obj, png, outdir):
    """Petite image de contrôle (Cycles, sur le processeur)."""
    scn = bpy.context.scene
    mat = bpy.data.materials.new(obj.name + "_m")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(png)
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.55
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    # cadrage
    xs = [v.co for v in obj.data.vertices]
    lo = [min(v[i] for v in xs) for i in range(3)]
    hi = [max(v[i] for v in xs) for i in range(3)]
    c = [(lo[i] + hi[i]) / 2 for i in range(3)]
    size = max(hi[i] - lo[i] for i in range(3))
    views = VIEWS.get(obj.name) or [(40, -30), (-40, 150)]
    for k, (elev, az) in enumerate(views):
        cam_data = bpy.data.cameras.new("cam")
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = size * 1.5
        cam_data.clip_start = size * 0.01
        cam_data.clip_end = size * 20
        cam = bpy.data.objects.new("cam", cam_data)
        scn.collection.objects.link(cam)
        e, a = math.radians(elev), math.radians(az)
        dist = size * 4
        cam.location = (c[0] + dist * math.cos(e) * math.sin(a), c[1] - dist * math.cos(e) * math.cos(a), c[2] + dist * math.sin(e))
        direction = cam.location.copy()
        direction.x -= c[0]; direction.y -= c[1]; direction.z -= c[2]
        cam.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
        scn.camera = cam
        sun = bpy.data.lights.new("sun", "SUN"); sun.energy = 3.5
        so = bpy.data.objects.new("sun", sun); scn.collection.objects.link(so)
        so.rotation_euler = (math.radians(40), math.radians(10), math.radians(30))
        scn.render.engine = "CYCLES"
        scn.cycles.samples = 24
        scn.cycles.device = "CPU"
        scn.render.resolution_x = scn.render.resolution_y = 360
        scn.render.film_transparent = True
        world = scn.world or bpy.data.worlds.new("w")
        scn.world = world
        world.use_nodes = True
        world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
        world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.8, 0.82, 0.85, 1)
        scn.render.filepath = os.path.join(outdir, "%s_%d.png" % (obj.name, k))
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam, do_unlink=True)
        bpy.data.objects.remove(so, do_unlink=True)


# Icônes d'inventaire (32 x 32) rendues depuis le modèle : seulement pour ces objets
# (les autres ont déjà leur icône dessinée à la main).
ICONS = ["PhoneCharger_FR", "SmartPlug_FR", "AnsweringMachine_FR", "BusinessCard_FR", "Pager_FR", "ServerRack"]


def icon(obj, png):
    import tempfile
    from PIL import Image
    tmp = tempfile.mkdtemp()
    VIEWS[obj.name] = [(35, -30)]
    preview(obj, png, tmp)
    im = Image.open(os.path.join(tmp, obj.name + "_0.png")).convert("RGBA")
    box = im.getbbox()
    if box:
        im = im.crop(box)
    side = max(im.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(im, ((side - im.size[0]) // 2, (side - im.size[1]) // 2))
    sq = sq.resize((32, 32), Image.LANCZOS)
    sq.save(os.path.join(ROOT, "textures", "Item_" + obj.name + ".png"))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    prev = None
    if "--preview" in args:
        i = args.index("--preview"); prev = args[i + 1]; del args[i:i + 2]
        os.makedirs(prev, exist_ok=True)
    os.makedirs(OUT_MESH, exist_ok=True)
    os.makedirs(OUT_TEX, exist_ok=True)
    for fn in ALL:
        clear()
        mo, tx = fn()
        if args and mo.name not in args:
            continue
        obj = mo.build()
        png = os.path.join(OUT_TEX, mo.name + ".png")
        tx.img.convert("RGB").save(png, optimize=True)
        export(obj)
        dims = [round(x, 4) for x in obj.dimensions]
        print("OK", mo.name, "faces", len(obj.data.polygons), "taille (m)", dims)
        if obj.name in ICONS:
            icon(obj, png)
        if prev:
            VIEWS[obj.name] = getattr(mo, "views", None)
            preview(obj, png, prev)


main()
