# Last Signal : petite "boîte à outils" pour fabriquer les modèles 3D des objets.
# Les modèles sont faits de formes simples (plaques aux coins arrondis, cylindres, dômes...)
# en mètres, taille réelle. Chaque objet a une seule texture PNG : des dessins (face avant,
# dos...) et une rangée de couleurs unies pour les côtés.
# Lancé avec le Python qui contient Blender (module bpy) : voir build_models.py.
import math
import bmesh
import bpy
from mathutils import Matrix, Vector

SW = 8  # taille d'une case de couleur unie (pixels)


class Tex:
    """Une texture carrée : zones de dessin + cases de couleurs unies en bas."""

    def __init__(self, size):
        from PIL import Image, ImageDraw
        self.size = size
        self.img = Image.new("RGBA", (size, size), (128, 128, 128, 255))
        self.draw = ImageDraw.Draw(self.img)
        self.colors = {}

    def color(self, rgb):
        """Case de couleur unie (créée au besoin) ; renvoie ("col", u, v)."""
        rgb = tuple(rgb[:3])
        if rgb not in self.colors:
            i = len(self.colors)
            per = self.size // SW
            cx, cy = (i % per) * SW, self.size - SW * (1 + i // per)
            self.draw.rectangle([cx, cy, cx + SW - 1, cy + SW - 1], fill=rgb + (255,))
            self.colors[rgb] = (cx + SW / 2, cy + SW / 2)
        px, py = self.colors[rgb]
        return ("col", px / self.size, 1 - py / self.size)

    def region(self, x, y, w, h, flip=False):
        """Zone de dessin (pixels, origine en haut à gauche) ; flip = miroir horizontal (dos)."""
        return ("img", x, y, w, h, flip, self.size)


def _uv_img(mat, px, py, bx0, by0, bx1, by1):
    _, x, y, w, h, flip, S = mat
    fx = (px - bx0) / max(1e-9, bx1 - bx0)
    fy = (py - by0) / max(1e-9, by1 - by0)
    if flip is True or flip in ("h", "hv"):
        fx = 1 - fx
    if flip in ("v", "hv"):
        fy = 1 - fy
    u = (x + fx * w) / S
    v = 1 - (y + (1 - fy) * h) / S
    return (u, v)


def _uv(mat, *a):
    if mat[0] == "col":
        return (mat[1], mat[2])
    return _uv_img(mat, *a)


class Model:
    def __init__(self, name):
        self.name = name
        self.faces = []   # (verts, uvs, smooth)

    def add(self, verts, uvs, smooth=False, m=None):
        if m is not None:
            verts = [tuple(m @ Vector(v)) for v in verts]
        self.faces.append((verts, uvs, smooth))

    # ---- formes ----
    def prism(self, outline_fn, z0, z1, top, bottom, side, bevel=0.0, m=None, side_top=None):
        """Plaque : contour 2D (fonction d'un retrait) extrudé de z0 à z1, bords chanfreinés."""
        b = min(bevel, (z1 - z0) / 2.01)
        rings = [(outline_fn(b), z0), (outline_fn(0), z0 + b), (outline_fn(0), z1 - b), (outline_fn(b), z1)] if b > 0 \
            else [(outline_fn(0), z0), (outline_fn(0), z1)]
        full = outline_fn(0)
        xs = [p[0] for p in full]; ys = [p[1] for p in full]
        bx0, bx1, by0, by1 = min(xs), max(xs), min(ys), max(ys)
        n = len(full)
        for k in range(len(rings) - 1):
            (pa, za), (pb, zb) = rings[k], rings[k + 1]
            mat = side_top if (side_top and k == len(rings) - 2) else side
            for i in range(n):
                j = (i + 1) % n
                vs = [(pa[i][0], pa[i][1], za), (pa[j][0], pa[j][1], za), (pb[j][0], pb[j][1], zb), (pb[i][0], pb[i][1], zb)]
                self.add(vs, [_uv(mat, v[0], v[1], bx0, by0, bx1, by1) for v in vs], True, m)
        pt, zt = rings[-1]
        vs = [(p[0], p[1], zt) for p in pt]
        self.add(vs, [_uv(top, v[0], v[1], bx0, by0, bx1, by1) for v in vs], False, m)
        pb_, zb_ = rings[0]
        vs = [(p[0], p[1], zb_) for p in reversed(pb_)]
        self.add(vs, [_uv(bottom, v[0], v[1], bx0, by0, bx1, by1) for v in vs], False, m)

    def rbox(self, w, h, z0, z1, r, top, bottom=None, side=None, bevel=0.0, cx=0.0, cy=0.0, m=None, seg=6, side_top=None):
        side = side or top
        bottom = bottom or side
        self.prism(lambda d: rrect(w - 2 * d, h - 2 * d, max(0.0, r - d), seg, cx, cy), z0, z1, top, bottom, side, bevel, m, side_top)

    def box(self, w, h, z0, z1, mat, cx=0.0, cy=0.0, m=None, top=None, bevel=0.0):
        self.rbox(w, h, z0, z1, 0.0, top or mat, mat, mat, bevel, cx, cy, m, seg=1)

    def cyl(self, r, z0, z1, mat, cx=0.0, cy=0.0, m=None, seg=16, top=None, bevel=0.0):
        self.prism(lambda d: circle(r - d, seg, cx, cy), z0, z1, top or mat, mat, mat, bevel, m)

    def dome(self, r, z0, mat, cx=0.0, cy=0.0, m=None, seg=16, rings=6, hz=None):
        """Demi-sphère posée en z0 (hz = hauteur, par défaut r)."""
        hz = hz if hz is not None else r
        pts = []
        for k in range(rings + 1):
            a = (math.pi / 2) * k / rings
            pts.append((r * math.cos(a), z0 + hz * math.sin(a)))
        for k in range(rings):
            (r0, za), (r1, zb) = pts[k], pts[k + 1]
            for i in range(seg):
                t0, t1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
                vs = [(cx + r0 * math.cos(t0), cy + r0 * math.sin(t0), za), (cx + r0 * math.cos(t1), cy + r0 * math.sin(t1), za),
                      (cx + r1 * math.cos(t1), cy + r1 * math.sin(t1), zb), (cx + r1 * math.cos(t0), cy + r1 * math.sin(t0), zb)]
                self.add(vs, [_uv(mat)] * 4 if mat[0] == "col" else [(0, 0)] * 4, True, m)

    def dish(self, r, depth, thick, inner, outer, m=None, seg=24, rings=6):
        """Antenne parabolique : coque creuse, ouverture vers +Z, fond en z=0."""
        def ring(k, off):
            rr = r * k / rings
            z = depth * (k / rings) ** 2 + off
            return [(rr * math.cos(2 * math.pi * i / seg), rr * math.sin(2 * math.pi * i / seg), z) for i in range(seg)]
        for k in range(rings):
            for (off, mat, flip) in ((thick, inner, False), (0.0, outer, True)):
                a, b = ring(k, off), ring(k + 1, off)
                for i in range(seg):
                    j = (i + 1) % seg
                    vs = [a[i], b[i], b[j], a[j]] if not flip else [a[i], a[j], b[j], b[i]]
                    self.add(vs, [_uv(mat)] * 4, True, m)
        a, b = ring(rings, thick), ring(rings, 0.0)
        for i in range(seg):
            j = (i + 1) % seg
            self.add([b[i], b[j], a[j], a[i]], [_uv(outer)] * 4, True, m)

    # ---- sortie ----
    def build(self):
        # L'objet est posé sur le sol : le point le plus bas passe à z = 0.
        zmin = min(v[2] for verts, _, _ in self.faces for v in verts)
        self.faces = [([(v[0], v[1], v[2] - zmin) for v in verts], uvs, sm) for verts, uvs, sm in self.faces]
        mesh = bpy.data.meshes.new(self.name)
        bm = bmesh.new()
        uvl = bm.loops.layers.uv.new("UVMap")
        for verts, uvs, smooth in self.faces:
            bv = [bm.verts.new(v) for v in verts]
            try:
                f = bm.faces.new(bv)
            except ValueError:
                continue
            f.smooth = smooth
            for loop, uv in zip(f.loops, uvs):
                loop[uvl].uv = uv
        # Soude les sommets identiques des faces lisses (côtés arrondis bien lisses).
        bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts], dist=1e-6)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def rrect(w, h, r, seg=6, cx=0.0, cy=0.0):
    w2, h2 = w / 2, h / 2
    r = min(r, w2, h2)
    pts = []
    if r <= 1e-6:
        return [(cx + w2, cy - h2), (cx + w2, cy + h2), (cx - w2, cy + h2), (cx - w2, cy - h2)]
    for (ox, oy, a0) in ((w2 - r, -h2 + r, -90), (w2 - r, h2 - r, 0), (-w2 + r, h2 - r, 90), (-w2 + r, -h2 + r, 180)):
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((cx + ox + r * math.cos(a), cy + oy + r * math.sin(a)))
    return pts


def circle(r, seg=16, cx=0.0, cy=0.0):
    return [(cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]


def rot(axis, deg, about=(0, 0, 0)):
    a = Vector(about)
    return Matrix.Translation(a) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-a)


def move(x, y, z):
    return Matrix.Translation((x, y, z))


def tube(model, pts, r, mat, seg=8):
    """Câble / tige : suite de cylindres entre les points (x, y, z)."""
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        d = b - a
        L = d.length
        if L < 1e-6:
            continue
        q = d.normalized().to_track_quat("Z", "Y")
        m = Matrix.Translation(a) @ q.to_matrix().to_4x4()
        model.cyl(r, 0.0, L, mat, m=m, seg=seg)
