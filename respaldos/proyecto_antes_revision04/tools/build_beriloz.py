"""
Beriloz - constructor procedural del personaje (Blender 4.5 LTS)
Uso:  blender -b --python tools/build_beriloz.py
Genera: model/beriloz.blend, export/beriloz.glb, export/beriloz.fbx, renders/*.png

Todas las coordenadas se expresan en pixeles de la imagen de referencia (1024x1536)
y se convierten a metros con P()/q().  1 px = 2 mm  ->  el personaje mide ~2.2 m (cuerpo).
Frente del personaje = -Y, arriba = +Z.
"""
import bpy, bmesh, math, random, os, sys
from math import sin, cos, pi, radians
from mathutils import Vector, Matrix, noise
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_textures
import sculpt

random.seed(7)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 0.002


def P(px, py, d=0.0):
    return Vector(((px - 512) * S, d, (1500 - py) * S))


def q(sd, px, py, d=0.0):
    """Coordenada del lado izquierdo de la imagen (= derecha del personaje, 'R'); 'L' la refleja."""
    sg = 1 if sd == 'R' else -1
    return Vector(((px - 512) * S * sg, d, (1500 - py) * S))


def R(px):
    return px * S


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


# ---------------------------------------------------------------- paleta
BONE = (0.93, 0.87, 0.83)
BONE_D = (0.66, 0.52, 0.50)
DARK = (0.045, 0.042, 0.05)
DARK2 = (0.15, 0.04, 0.045)
SKIN = (0.20, 0.185, 0.21)
BLACK = (0.015, 0.015, 0.02)
RED = (0.42, 0.035, 0.04)
BLOOD = (0.33, 0.05, 0.05)
WHITE = (0.88, 0.86, 0.87)
HAIR = (0.90, 0.88, 0.91)
HAIR_D = (0.62, 0.60, 0.66)
EYE = (1.0, 0.05, 0.03)
M_BONE, M_DARK, M_FLESH, M_FEATHER, M_EYE, M_HAIR, M_MASK = 0, 1, 2, 3, 4, 5, 6
TILE = 0.22

# ---------------------------------------------------------------- esqueleto
BONES = {}    # name -> (head, tail)
PARENT = {}   # name -> (parent, connected)


def bone(name, head, tail, parent=None, connect=False):
    BONES[name] = (Vector(head), Vector(tail))
    PARENT[name] = (parent, connect)


bone('Root', (0, 0, 0), (0, 0.3, 0))
bone('Hips', P(512, 800), P(512, 715), 'Root')
bone('Spine', P(512, 715), P(512, 560), 'Hips', True)
bone('Chest', P(512, 560), P(512, 340), 'Spine', True)
bone('Neck', P(512, 340), P(512, 285), 'Chest', True)
bone('Head', P(512, 285), P(512, 150), 'Neck', True)
bone('HairBack', P(512, 300, 0.11), P(512, 620, 0.13), 'Head')
for sd in ('R', 'L'):
    n = lambda b: f'{b}.{sd}'
    bone(n('HairSide'), q(sd, 450, 300, -0.02), q(sd, 432, 600, -0.04), 'Head')
    bone(n('UpperArm'), q(sd, 378, 348), q(sd, 305, 600), 'Chest')
    bone(n('ForeArm'), q(sd, 305, 600), q(sd, 285, 790), n('UpperArm'), True)
    bone(n('Hand'), q(sd, 285, 790), q(sd, 280, 838), n('ForeArm'), True)
    bone(n('Claws'), q(sd, 280, 838), q(sd, 272, 965), n('Hand'), True)
    bone(n('Thigh'), q(sd, 450, 835), q(sd, 454, 1088), 'Hips')
    bone(n('Shin'), q(sd, 454, 1088), q(sd, 456, 1392), n('Thigh'), True)
    bone(n('Foot'), q(sd, 456, 1392), q(sd, 446, 1496, -0.15), n('Shin'), True)
    bone(n('HipTusk'), q(sd, 395, 840, 0.02), q(sd, 350, 1060, 0.03), 'Hips')
    bone(n('Wing1'), q(sd, 440, 340, 0.10), q(sd, 330, 265, 0.16), 'Chest')
    bone(n('Wing2'), q(sd, 330, 265, 0.16), q(sd, 238, 152, 0.18), n('Wing1'), True)
    bone(n('Wing3'), q(sd, 238, 152, 0.18), q(sd, 75, 380, 0.18), n('Wing2'), True)
    bone(n('Wing4'), q(sd, 75, 380, 0.18), q(sd, 22, 575, 0.18), n('Wing3'), True)
    bone(n('Spider1'), q(sd, 430, 330, 0.10), q(sd, 352, 318, 0.13), 'Chest')
    bone(n('Spider2'), q(sd, 352, 318, 0.13), q(sd, 300, 160, 0.15), n('Spider1'), True)
    bone(n('Spider3'), q(sd, 300, 160, 0.15), q(sd, 378, 25, 0.13), n('Spider2'), True)
    bone(n('Spider4'), q(sd, 378, 25, 0.13), q(sd, 480, 150, 0.04), n('Spider3'), True)


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def auto_w(pos, names):
    ds = sorted((seg_dist(pos, *BONES[n]), n) for n in names)[:2]
    ws = [(1.0 / (d + 0.004) ** 3, n) for d, n in ds]
    tot = sum(w for w, _ in ws)
    return {n: w / tot for w, n in ws}


# ---------------------------------------------------------------- constructor de malla
class Builder:
    def __init__(self):
        self.verts, self.faces, self.fmat, self.vcol, self.vw, self.fuv = [], [], [], [], [], []
        self._mat = 0

    def v(self, pos, col, bones, t=0.0):
        if callable(bones):
            w = bones(t, pos)
        elif isinstance(bones, dict):
            w = bones
        elif len(bones) == 1:
            w = {bones[0]: 1.0}
        else:
            w = auto_w(pos, bones)
        if self._mat == M_BONE and col[0] > 0.5:      # suciedad y sangre sobre el hueso
            pv = Vector(pos)
            n1 = noise.noise(pv * 11.0)
            n2 = noise.noise(pv * 3.1 + Vector((5.2, 3.3, 1.7)))
            col = lerp(col, BONE_D, max(0.0, n1) * 0.4)
            if n2 > 0.4:
                col = lerp(col, BLOOD, min(0.75, (n2 - 0.4) * 2.6))
        elif self._mat == M_DARK and col[0] < 0.2:    # musculo rojizo asomando en el caparazon
            n1 = noise.noise(Vector(pos) * 7.0 + Vector((9.1, 0.4, 2.2)))
            if n1 > -0.25:
                col = lerp(col, (0.34, 0.045, 0.05), min(0.85, (n1 + 0.25) * 1.6))
        self.verts.append(tuple(pos))
        self.vcol.append(col)
        self.vw.append(w)
        return len(self.verts) - 1

    def f(self, idx, mat, uv=None):
        self.faces.append(idx)
        self.fmat.append(mat)
        self.fuv.append(uv or [(0.5, 0.5)] * len(idx))

    # -- tubo organico (huesos, extremidades, garras, mechones)
    def tube(self, pts, col, mat, bones, col2=None, seg=10, sub=4, flat=(1, 1), up=None, colf=None):
        self._mat = mat
        path = []
        n = len(pts)
        for i in range(n - 1):
            p0 = pts[max(i - 1, 0)][0]; p1, r1 = pts[i]; p2, r2 = pts[i + 1]; p3 = pts[min(i + 2, n - 1)][0]
            for k in range(sub):
                t = k / sub
                t2, t3 = t * t, t * t * t
                pos = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
                path.append((pos, r1 + (r2 - r1) * t))
        path.append(pts[-1])
        m = len(path)
        tang = []
        for i in range(m):
            a = path[max(i - 1, 0)][0]; b = path[min(i + 1, m - 1)][0]
            tang.append((b - a).normalized())
        arc = [0.0]
        for i in range(1, m):
            arc.append(arc[-1] + (path[i][0] - path[i - 1][0]).length)
        ravg = sum(r for _, r in path) / m * (flat[0] + flat[1]) / 2
        U = max(1, round(2 * pi * ravg / TILE))
        up = Vector(up) if up else Vector((0, -1, 0))
        if abs(tang[0].dot(up)) > 0.95:
            up = Vector((1, 0, 0))
        thin = (up - tang[0] * up.dot(tang[0])).normalized()
        start = len(self.verts)
        for i, (p, r) in enumerate(path):
            if i > 0:
                rot = tang[i - 1].rotation_difference(tang[i])
                thin = (rot @ thin).normalized()
            wide = tang[i].cross(thin).normalized()
            t = i / (m - 1)
            c = colf(t) if colf else (lerp(col, col2, t) if col2 else col)
            rr = max(r, 0.002)
            for k in range(seg):
                a = 2 * pi * k / seg
                self.v(p + (wide * cos(a) * flat[0] + thin * sin(a) * flat[1]) * rr, c, bones, t)
        for i in range(m - 1):
            v0, v1 = arc[i] / TILE, arc[i + 1] / TILE
            for k in range(seg):
                a = start + i * seg + k; b = start + i * seg + (k + 1) % seg
                u0, u1 = k / seg * U, (k + 1) / seg * U
                self.f((a, b, b + seg, a + seg), mat, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
        for end, i in ((0, 0), (1, m - 1)):
            c = colf(end) if colf else (col2 if (col2 and end) else col)
            ci = self.v(path[i][0], c, bones, float(end))
            for k in range(seg):
                a0, a1 = 2 * pi * k / seg, 2 * pi * (k + 1) / seg
                self.f((ci, start + i * seg + k, start + i * seg + (k + 1) % seg), mat,
                       [(0.5, 0.5), (0.5 + 0.2 * cos(a0), 0.5 + 0.2 * sin(a0)), (0.5 + 0.2 * cos(a1), 0.5 + 0.2 * sin(a1))])

    # -- elipsoide
    def ball(self, center, radii, col, mat, bones, seg=14, rings=9, rot=None, col2=None):
        self._mat = mat
        if not isinstance(radii, (tuple, list, Vector)):
            radii = (radii, radii, radii)
        U = max(1, round(2 * pi * radii[0] / TILE)); V = max(1, round(pi * radii[2] / TILE))
        start = len(self.verts)
        for i in range(rings + 1):
            th = 0.04 + (pi - 0.08) * i / rings
            for k in range(seg):
                ph = 2 * pi * k / seg
                o = Vector((radii[0] * sin(th) * cos(ph), radii[1] * sin(th) * sin(ph), radii[2] * cos(th)))
                if rot:
                    o = rot @ o
                c = lerp(col, col2, i / rings) if col2 else col
                self.v(center + o, c, bones)
        for i in range(rings):
            v0, v1 = i / rings * V, (i + 1) / rings * V
            for k in range(seg):
                a = start + i * seg + k; b = start + i * seg + (k + 1) % seg
                u0, u1 = k / seg * U, (k + 1) / seg * U
                self.f((a, b, b + seg, a + seg), mat, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])

    # -- pluma: tira rectangular combada; la silueta la da la textura con alfa
    def feather(self, base, tip, width, col, col2, wts, nh=(0, -1, 0), camber=0.014, rachis=None):
        self._mat = M_FEATHER
        ax = tip - base
        L = ax.length
        a = ax / L
        side = a.cross(Vector(nh)).normalized()
        nrm = side.cross(a).normalized()
        k = noise.noise(tip * 3.0)
        if k > 0.15:
            col2 = lerp(col2, BLOOD, min(0.9, (k - 0.15) * 2.6))
        rows = [0.0, 0.25, 0.5, 0.75, 1.0]
        start = len(self.verts)
        for t in rows:
            c = lerp(col, col2, t ** 1.7)
            ctr = base + a * (L * t)
            for sx in (-1, 0, 1):
                cc = lerp(c, rachis, 0.75) if (rachis and sx == 0) else c
                self.v(ctr + side * (sx * width * 0.5) + nrm * (camber * (1 - abs(sx))), cc, wts)
        for i in range(4):
            for j in range(2):
                a0 = start + i * 3 + j
                self.f((a0, a0 + 1, a0 + 4, a0 + 3), M_FEATHER,
                       [(j / 2, rows[i]), ((j + 1) / 2, rows[i]), ((j + 1) / 2, rows[i + 1]), (j / 2, rows[i + 1])])


B = Builder()


def samp(poly, u):
    """Punto a fraccion u (0-1) de la longitud de una polilinea 2D en pixeles."""
    lens = [math.dist(poly[i], poly[i + 1]) for i in range(len(poly) - 1)]
    d = u * sum(lens)
    for i, l in enumerate(lens):
        if d <= l or i == len(lens) - 1:
            t = min(1.0, d / l)
            return (poly[i][0] + (poly[i + 1][0] - poly[i][0]) * t, poly[i][1] + (poly[i + 1][1] - poly[i][1]) * t)
        d -= l


def sstep(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


# ================================================================ BASE ESCULPIDA
bpy.ops.wm.read_factory_settings(use_empty=True)
BODY, BODY_BVH = sculpt.build_body()
HEAD, HEAD_BVH = sculpt.build_head()
sculpt.build_shells(BODY, HEAD, M_BONE, M_DARK, M_HAIR, M_MASK)


def SN(pts, off=0.55):
    """Apoya una tira (hueso, vena) sobre la superficie del cuerpo."""
    out = []
    for pos, r in pts:
        loc, nrm, _i, _d = BODY_BVH.find_nearest(pos)
        if (pos - loc).dot(nrm) < 0:
            nrm = nrm if (pos - loc).length < 1e-6 else nrm
        out.append((loc + nrm * (max(r, 0.004) * off), r))
    return out


def OUT(pts, off=0.6):
    """Saca a la superficie los puntos que quedaron dentro del cuerpo."""
    out = []
    for pos, r in pts:
        loc, nrm, _i, _d = BODY_BVH.find_nearest(pos)
        out.append((loc + nrm * (max(r, 0.004) * off), r) if (pos - loc).dot(nrm) < 0 else (pos, r))
    return out


BRAD = {'Hips': 0.17, 'Spine': 0.08, 'Chest': 0.2, 'Neck': 0.045, 'Head': 0.10}
for _sd in ('R', 'L'):
    BRAD.update({f'UpperArm.{_sd}': 0.05, f'ForeArm.{_sd}': 0.042, f'Hand.{_sd}': 0.03,
                 f'Thigh.{_sd}': 0.08, f'Shin.{_sd}': 0.05, f'Foot.{_sd}': 0.03})


def body_w(pos):
    ds = sorted((seg_dist(pos, *BONES[n]) / r, n) for n, r in BRAD.items())[:3]
    ws = [(1.0 / (d + 0.15) ** 5, n) for d, n in ds]
    tot = sum(w for w, _ in ws)
    return {n: w / tot for w, n in ws}


# ================================================================ TORSO / PELVIS
# anillo de la cintura
ring = []
for i in range(13):
    a = 2 * pi * i / 12
    ring.append((P(512, 716) + Vector((cos(a) * R(54), sin(a) * 0.075 - 0.005, sin(a) * 0.012)), R(8)))
B.tube(ring, BONE, M_BONE, ['Hips'], sub=3)
# columna con vertebras
sp = []
for i, py in enumerate(range(750, 330, -21)):
    sp.append((P(512, py, -0.035 if py > 560 else 0.02), R(12 if i % 2 == 0 else 7)))
B.tube(OUT(sp, 0.3), BONE, M_BONE, ['Hips', 'Spine', 'Chest'], sub=2)
for sd in ('R', 'L'):
    B.tube(OUT([(q(sd, 499, 745, -0.04), R(5)), (q(sd, 494, 650, -0.05), R(6)), (q(sd, 498, 560, -0.05), R(5))]), BLOOD, M_FLESH, ['Hips', 'Spine', 'Chest'], seg=6)
# caja toracica
B.tube(SN([(P(512, 335, -0.085), R(9)), (P(512, 410, -0.118), R(10)), (P(512, 480, -0.115), R(9)), (P(512, 565, -0.06), R(8))]), BONE, M_BONE, ['Chest'])
for sd in ('R', 'L'):
    B.ball(q(sd, 466, 405, -0.088), (R(43), 0.055, R(41)), RED, M_FLESH, ['Chest'], col2=BLOOD)
    # clavicula
    B.tube(SN([(P(512, 342, -0.088), R(8)), (q(sd, 450, 330, -0.085), R(8)), (q(sd, 388, 336, -0.03), R(7))]), BONE, M_BONE, ['Chest'])
    # costillas que rodean el pecho
    B.tube(SN([(P(512, 368, -0.108), R(6)), (q(sd, 466, 358, -0.118), R(7)), (q(sd, 418, 385, -0.08), R(7)), (q(sd, 402, 425, -0.01), R(5))]), BONE, M_BONE, ['Chest'])
    B.tube(SN([(P(512, 445, -0.118), R(6)), (q(sd, 466, 455, -0.118), R(7)), (q(sd, 418, 440, -0.08), R(7)), (q(sd, 404, 420, -0.01), R(5))]), BONE, M_BONE, ['Chest'])
    B.tube(SN([(q(sd, 440, 372, -0.105), R(4)), (q(sd, 470, 405, -0.118), R(4)), (q(sd, 495, 440, -0.11), R(3))]), BLOOD, M_FLESH, ['Chest'], seg=6)
    # costillas libres tipo colmillo
    for py, reach, tipdy, bn in ((480, 118, -30, 'Chest'), (520, 100, -20, 'Chest'), (558, 150, -28, 'Chest'),
                                 (598, 165, -30, 'Spine'), (638, 140, -24, 'Spine'), (672, 108, -16, 'Spine')):
        B.tube(OUT([(P(512, py, -0.03), R(9)), (q(sd, 512 - 0.45 * reach, py + 9, -0.105), R(9)),
                (q(sd, 512 - 0.86 * reach, py + 10, -0.09), R(7))], 0.9) + [(q(sd, 512 - reach - 20, py + tipdy, -0.075), 0)],
               BONE, M_BONE, [bn], colf=lambda t: lerp(lerp(BLOOD, BONE, sstep(t * 5)), BONE_D, sstep((t - 0.8) * 5)))
    # hombrera
    # cuernos de la cadera
    B.tube([(q(sd, 452, 765, -0.045), R(14)), (q(sd, 392, 768, -0.035), R(12)), (q(sd, 335, 792, 0.0), 0)], BONE, M_BONE, ['Hips'], flat=(1, 0.65), col2=BONE_D)
    B.ball(q(sd, 416, 806, 0.02), (R(37), 0.07, R(37)), DARK, M_DARK, ['Hips'])
    B.ball(q(sd, 412, 812, -0.03), (R(27), 0.05, R(27)), RED, M_FLESH, ['Hips'], col2=BLOOD)
    # colmillos largos que cuelgan de la cadera
    hb = [f'HipTusk.{sd}']
    B.tube([(q(sd, 398, 838, 0.02), R(13)), (q(sd, 352, 930, 0.03), R(13)), (q(sd, 344, 1050, 0.035), R(11)),
            (q(sd, 364, 1160, 0.02), R(7)), (q(sd, 386, 1236, 0.0), 0)], BONE, M_BONE, hb, col2=BONE_D, flat=(1, 0.7))
    B.tube([(q(sd, 408, 872, -0.05), R(10)), (q(sd, 380, 960, -0.06), R(10)), (q(sd, 380, 1070, -0.055), R(8)),
            (q(sd, 400, 1160, -0.045), R(5)), (q(sd, 416, 1200, -0.04), 0)], BONE, M_BONE, hb, col2=BONE_D, flat=(1, 0.7))

# ================================================================ CUELLO / CABEZA
for sd in ('R', 'L'):
    B.tube(SN([(q(sd, 497, 340, -0.03), R(5)), (q(sd, 500, 310, -0.035), R(4)), (q(sd, 495, 280, -0.03), R(5))]), BONE, M_BONE, ['Chest', 'Neck', 'Head'], seg=6)
# mascara
for sd in ('R', 'L'):
    _sg = -1 if sd == 'R' else 1
    _hit = HEAD_BVH.ray_cast(sculpt.HC + Vector((_sg * sculpt.EYE_X, -0.5, sculpt.EYE_Z)), Vector((0, 1, 0)))[0]
    B.ball(_hit + Vector((0, 0.003, 0)), (0.0145, 0.0065, 0.0062), EYE, M_EYE, ['Head'], seg=10, rings=6)
    B.tube([(sculpt.HC + Vector((_sg * 0.078, -0.045, -0.012)), R(4)), (sculpt.HC + Vector((_sg * 0.092, 0.01, -0.005)), R(4)),
            (sculpt.HC + Vector((_sg * 0.07, 0.085, 0.0)), R(4))], BLACK, M_DARK, ['Head'], seg=6)
    # corona de cuchillas oscuras
    B.tube([(q(sd, 472, 180, 0.04), R(6)), (q(sd, 400, 175, 0.05), R(12)), (q(sd, 335, 178, 0.05), 0)], DARK, M_DARK, ['Head'], flat=(1, 0.5))
    B.tube([(q(sd, 480, 165, 0.05), R(5)), (q(sd, 432, 116, 0.06), R(10)), (q(sd, 392, 80, 0.06), 0)], DARK, M_DARK, ['Head'], flat=(1, 0.5))
    B.tube([(q(sd, 466, 238, 0.03), R(7)), (q(sd, 426, 256, 0.01), R(8)), (q(sd, 410, 284, -0.02), R(5)), (q(sd, 426, 302, -0.04), 0)], DARK, M_DARK, ['Head'])

# cabello


def hair_w(a, xsign):
    side = f"HairSide.{'R' if xsign < 0 else 'L'}"

    def fn(t, pos):
        k = sstep((t - 0.3) / 0.5)
        if abs(a) > 2.0:
            tgt = 'HairBack'
        elif abs(a) > 0.5:
            tgt = side
        else:
            return {'Head': 1.0}
        return {'Head': 1 - k, tgt: k} if 0 < k < 1 else ({tgt: 1.0} if k >= 1 else {'Head': 1.0})
    return fn


NST = 52
for i in range(NST):
    a = -pi + 2 * pi * (i + 0.5) / NST          # 0 = frente
    sx, cy = sin(a), -cos(a)                    # cy<0 = frente
    front = abs(a) < 0.5
    if front:
        length = random.uniform(215, 245)
    elif abs(a) < 1.9:
        length = random.uniform(540, 650)
    else:
        length = random.uniform(520, 610)
    j = random.uniform(-6, 6)
    top = P(512 + sx * 22, 152, cy * 0.045 + 0.02)
    pts = [(top, R(10)), (P(512 + sx * 52, 188, cy * 0.108 + 0.025), R(14))]
    if front:
        sgn = 1 if a > 0 else -1
        if abs(a) < 0.17:
            pts = [(P(512 + sx * 20, 168, -0.075), R(6)), (P(512 + sgn * 5, 196, -0.097), R(6)), (P(512 + sgn * 4, random.uniform(222, 236), -0.108), 0)]
        else:
            pts = [(P(512 + sx * 60, 168, -0.07), R(8)), (P(512 + sgn * 47, 200, -0.08), R(8)),
                   (P(512 + sgn * (50 + (abs(a) - 0.17) * 22), random.uniform(240, 268), -0.092), 0)]
    else:
        sg = 1 if sx > 0 else -1
        side = abs(a) < 1.9
        x1 = sg * max(66, abs(sx) * 74) if side else sx * 70
        x2 = sg * max(90, abs(sx) * 108) if side else sx * 75
        x3 = sg * max(84, abs(sx) * 100) if side else sx * 55
        dd = (cy * 0.13 + 0.01) if cy < 0 else (cy * 0.11 + 0.02)
        if abs(a) < 1.2:
            pts += [(P(512 + x1 + j, 280, dd), R(13)), (P(512 + x1 * 1.12 + j, random.uniform(330, 410), dd - 0.01), 0)]
        else:
            if side:
                x2 = sg * max(104, abs(sx) * 112); x3 = sg * max(96, abs(sx) * 104)
            pts += [(P(512 + x1 + j, 290, dd), R(15)),
                    (P(512 + x2 + j, 430, dd - (0.02 if cy < 0 else 0)), R(13)),
                    (P(512 + x3 + 2 * j, length, dd), 0)]
    B.tube(pts, HAIR, M_HAIR, hair_w(a, sx), col2=lerp(HAIR, HAIR_D, random.uniform(0.3, 0.9)), seg=8, sub=4,
           flat=(1, 0.38), up=(sx, cy, 0))

# ================================================================ BRAZOS / PIERNAS / ALAS / APENDICES
for sd in ('R', 'L'):
    n = lambda b: f'{b}.{sd}'
    arm = [n('UpperArm'), n('ForeArm')]
    B.tube(SN([(q(sd, 386, 372, -0.03), R(5)), (q(sd, 352, 470, -0.028), R(6)), (q(sd, 318, 562, -0.022), R(4))]), BONE, M_BONE, arm, seg=6)
    B.tube(SN([(q(sd, 366, 380, 0.02), R(4)), (q(sd, 328, 480, 0.02), R(5)), (q(sd, 300, 575, 0.02), R(4))]), BLOOD, M_FLESH, arm, seg=6)
    B.tube([(q(sd, 302, 606, 0.02), R(9)), (q(sd, 282, 578, 0.04), R(6)), (q(sd, 290, 540, 0.05), 0)], BONE, M_BONE, [n('ForeArm')], col2=BONE_D)
    fa = [n('ForeArm'), n('Hand')]
    B.tube([(q(sd, 282, 690, 0.0), R(7)), (q(sd, 256, 655, 0.02), 0)], BONE, M_BONE, [n('ForeArm')])
    B.tube([(q(sd, 298, 730, 0.0), R(6)), (q(sd, 324, 752, 0.02), 0)], BONE, M_BONE, [n('ForeArm')])
    hc = [n('Hand'), n('Claws')]
    for (mx, my, md), (tx, ty, td) in (((250, 868, -0.02), (232, 932, 0.0)), ((262, 885, -0.035), (252, 964, -0.01)),
                                       ((282, 895, -0.04), (286, 978, -0.015)), ((300, 882, -0.035), (311, 952, -0.01)),
                                       ((312, 850, -0.02), (328, 895, 0.0))):
        B.tube([(q(sd, (280 + mx) / 2, 826, md / 2), R(7)), (q(sd, mx, my, md), R(6.5)), (q(sd, (mx + tx) / 2, (my + ty) / 2, td - 0.012), R(5)), (q(sd, tx, ty, td), 0)],
               BONE, M_BONE, hc, seg=8, colf=lambda t: lerp(BONE, BLACK, sstep((t - 0.45) * 2.2)))
        B.ball(q(sd, mx, my, md), R(7.5), BONE, M_BONE, hc, seg=8, rings=6)

    # --- piernas (rectas: cadera, rodilla y tobillo alineados)
    leg = [n('Thigh'), n('Shin')]
    B.tube(SN([(q(sd, 422, 850, -0.035), R(9)), (q(sd, 414, 950, -0.04), R(9)), (q(sd, 432, 1062, -0.04), R(6))]), BONE, M_BONE, ['Hips'] + leg)
    B.tube(SN([(q(sd, 474, 858, -0.06), R(8)), (q(sd, 462, 960, -0.082), R(8)), (q(sd, 462, 1068, -0.055), R(6))]), BONE, M_BONE, ['Hips'] + leg)
    B.tube(SN([(q(sd, 446, 866, -0.068), R(5)), (q(sd, 440, 965, -0.085), R(5)), (q(sd, 448, 1066, -0.055), R(4))]), BLOOD, M_FLESH, ['Hips'] + leg, seg=6)
    B.tube(SN([(q(sd, 482, 880, -0.03), R(5)), (q(sd, 484, 975, -0.04), R(5)), (q(sd, 472, 1070, -0.03), R(4))]), BLOOD, M_FLESH, ['Hips'] + leg, seg=6)
    B.tube([(q(sd, 434, 1082, -0.02), R(9)), (q(sd, 424, 1050, -0.015), R(6)), (q(sd, 420, 1015, -0.01), 0)], BONE, M_BONE, [n('Shin')], col2=BONE_D)
    low = [n('Thigh'), n('Shin'), n('Foot')]
    B.tube(SN([(q(sd, 438, 1112, -0.03), R(8)), (q(sd, 432, 1215, -0.03), R(8)), (q(sd, 448, 1370, -0.02), R(5))]), BONE, M_BONE, low)
    B.tube(SN([(q(sd, 468, 1116, -0.04), R(7)), (q(sd, 474, 1228, -0.035), R(7)), (q(sd, 462, 1366, -0.028), R(5))]), BONE, M_BONE, low)
    B.tube(SN([(q(sd, 453, 1122, -0.045), R(4)), (q(sd, 455, 1250, -0.04), R(4)), (q(sd, 455, 1370, -0.025), R(3))]), BLOOD, M_FLESH, low, seg=6)
    B.ball(q(sd, 456, 1396, 0.0), R(15), BONE, M_BONE, [n('Foot')], col2=BONE_D)
    for (mx, my, md), (tx, ty, td) in (((422, 1452, -0.07), (392, 1492, -0.13)), ((448, 1458, -0.09), (440, 1497, -0.175)),
                                       ((472, 1452, -0.075), (484, 1493, -0.135)), ((458, 1456, 0.04), (460, 1492, 0.085))):
        B.tube([(q(sd, 456, 1402, md * 0.2), R(10)), (q(sd, mx, my, md), R(9)), (q(sd, (mx + tx) / 2, (my + ty) / 2 - 6, td * 0.85), R(6)), (q(sd, tx, ty, td), 0)],
               BONE, M_BONE, [n('Foot')], seg=8, colf=lambda t: lerp(BONE, BLACK, sstep((t - 0.5) * 2.4)))
        B.ball(q(sd, mx, my, md), R(10), BONE, M_BONE, [n('Foot')], seg=8, rings=6)

    # --- apendices aracnidos de la espalda
    J = [q(sd, 430, 330, 0.10), q(sd, 352, 318, 0.13), q(sd, 300, 160, 0.15), q(sd, 378, 25, 0.13), q(sd, 430, 22, 0.10), q(sd, 480, 150, 0.04)]
    spb = [n('Spider1'), n('Spider2'), n('Spider3'), n('Spider4')]
    for i, (a, b) in enumerate(zip(J[:4], J[1:5])):
        B.tube([(a, R(7)), ((a + b) / 2, R(11)), (b, R(7))], BONE, M_BONE, [spb[min(i, 3)]], col2=BONE_D)
        B.ball(b, R(11), DARK, M_DARK, [spb[min(i, 3)]], seg=8, rings=6)
    B.tube([(J[4], R(8)), ((J[4] + J[5]) / 2 + Vector((0, 0, 0.01)), R(11)), (J[5], 0)], DARK, M_DARK, [spb[3]], flat=(1, 0.55))
    B.tube([(J[3] + Vector((0, 0.01, 0)), R(6)), (q(sd, 440, 95, 0.09), R(9)), (q(sd, 474, 160, 0.05), 0)], DARK, M_DARK, [spb[3]], flat=(1, 0.5))

    # --- alas
    W = [n('Wing1'), n('Wing2'), n('Wing3'), n('Wing4')]
    B.tube([(q(sd, 440, 340, 0.10), R(11)), (q(sd, 330, 265, 0.16), R(13)), (q(sd, 238, 152, 0.18), R(11))], WHITE, M_BONE, W[:2], col2=BONE)
    B.tube([(q(sd, 238, 152, 0.18), R(11)), (q(sd, 150, 235, 0.18), R(10)), (q(sd, 80, 380, 0.18), R(8)), (q(sd, 45, 575, 0.18), R(3))], WHITE, M_BONE, W[2:], col2=BONE)
    B.ball(q(sd, 238, 152, 0.18), R(15), WHITE, M_BONE, [W[1]], seg=8, rings=6)
    B.tube([(q(sd, 240, 150, 0.18), R(13)), (q(sd, 222, 100, 0.185), R(9)), (q(sd, 212, 48, 0.18), 0)], BONE, M_BONE, [W[1]], col2=BONE_D, flat=(1, 0.7))
    B.tube([(q(sd, 150, 235, 0.18), R(9)), (q(sd, 120, 215, 0.185), R(6)), (q(sd, 98, 180, 0.18), 0)], BONE, M_BONE, [W[2]], col2=BONE_D)
    lead_hand = [(238, 152), (150, 235), (80, 380), (50, 575)]
    lead_arm = [(238, 152), (330, 265), (425, 338)]
    tips_prim = [(252, 895), (215, 1010), (180, 1120), (140, 1212), (108, 1090), (85, 960), (66, 800), (58, 690)]
    tips_sec = [(264, 858), (300, 740), (335, 640), (360, 525), (392, 440)]
    layers = [  # fraccion de largo, ancho px, color base, color punta, profundidad, desfase
        (1.00, 66, (0.50, 0.49, 0.53), (0.84, 0.83, 0.85), 0.000, 0.0),
        (0.62, 72, (0.13, 0.13, 0.15), (0.40, 0.40, 0.44), -0.016, 0.5),
        (0.30, 80, WHITE, (0.74, 0.72, 0.75), -0.032, 0.25),
    ]
    for li, (lf, wd, c1, c2, dd, off) in enumerate(layers):
        NP = 12
        for i in range(NP):
            u = min(1.0, (i + off) / (NP - 1))
            bx, by = samp(lead_hand, u)
            tx, ty = samp(tips_prim, u)
            w4 = sstep((u - 0.45) / 0.3)
            wts = {W[2]: 1 - w4, W[3]: w4} if 0 < w4 < 1 else ({W[3]: 1.0} if w4 >= 1 else {W[2]: 1.0})
            d = 0.185 + dd + i * 0.0015
            base = q(sd, bx, by, d)
            tip = base + (q(sd, tx, ty, d - 0.01) - base) * lf
            rach = BLOOD if (li == 0 and random.random() < 0.4) or (li == 2 and random.random() < 0.15) else None
            fb = random.uniform(0.72, 1.06)
            tip = tip + Vector((random.uniform(-0.03, 0.03), 0, random.uniform(-0.03, 0.03)))
            B.feather(base, tip, R(wd) * random.uniform(0.85, 1.1), lerp((0, 0, 0), c1, fb), lerp((0, 0, 0), c2, fb), wts, rachis=rach)
        NS = 9
        for i in range(NS):
            u = min(1.0, (i + off) / (NS - 1))
            bx, by = samp(lead_arm, u)
            tx, ty = samp(tips_sec, u)
            if u < 0.35:
                wts = {W[1]: 1.0}
            elif u < 0.6:
                k = (u - 0.35) / 0.25
                wts = {W[1]: 1 - k, W[0]: k}
            elif u < 0.85:
                wts = {W[0]: 1.0}
            else:
                wts = {W[0]: 0.6, 'Chest': 0.4}
            d = 0.175 + dd - i * 0.0015
            base = q(sd, bx, by, d)
            tip = base + (q(sd, tx, ty, d - 0.01) - base) * lf
            rach = BLOOD if (li == 0 and random.random() < 0.35) else None
            fb = random.uniform(0.72, 1.06)
            tip = tip + Vector((random.uniform(-0.03, 0.03), 0, random.uniform(-0.03, 0.03)))
            B.feather(base, tip, R(wd) * random.uniform(0.85, 1.1), lerp((0, 0, 0), c1, fb), lerp((0, 0, 0), c2, fb), wts, rachis=rach)

# ================================================================ ESCENA
scene = bpy.context.scene
coll = scene.collection

me = bpy.data.meshes.new('Beriloz_Mesh')
me.from_pydata(B.verts, [], B.faces)
me.polygons.foreach_set('material_index', B.fmat)
me.polygons.foreach_set('use_smooth', [True] * len(B.faces))
uvl = me.uv_layers.new(name='UVMap')
uvl.data.foreach_set('uv', [c for fu in B.fuv for uv in fu for c in uv])
ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
ca.data.foreach_set('color', [c for col in B.vcol for c in (col[0], col[1], col[2], 1.0)])
bm = bmesh.new(); bm.from_mesh(me)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(me); bm.free()
me.update()


TEX = os.path.join(ROOT, 'textures')
make_textures.make_all(TEX)


def material(name, rough, tex, metal=0.0, emit=None, double=False, nstr=1.0, alpha=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes['Principled BSDF']
    vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Col'
    if tex:
        it = nt.nodes.new('ShaderNodeTexImage')
        it.image = bpy.data.images.load(os.path.join(TEX, tex + '_albedo.png'), check_existing=True)
        mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
        mix.inputs[0].default_value = 1.0
        nt.links.new(it.outputs['Color'], mix.inputs[6])
        nt.links.new(vc.outputs['Color'], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs['Base Color'])
        if alpha:
            nt.links.new(it.outputs['Alpha'], bsdf.inputs['Alpha'])
        nimg = nt.nodes.new('ShaderNodeTexImage')
        nimg.image = bpy.data.images.load(os.path.join(TEX, tex + '_normal.png'), check_existing=True)
        nimg.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = nstr
        nt.links.new(nimg.outputs['Color'], nm.inputs['Color'])
        nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    else:
        nt.links.new(vc.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = rough
    bsdf.inputs['Metallic'].default_value = metal
    if emit:
        bsdf.inputs['Emission Color'].default_value = (*emit, 1)
        bsdf.inputs['Emission Strength'].default_value = 6.0
    m.use_backface_culling = not double
    me.materials.append(m)


material('Beriloz_Bone', 0.6, 'bone', nstr=2.0)
material('Beriloz_Carapace', 0.38, 'fiber', metal=0.1, nstr=1.2)
material('Beriloz_Flesh', 0.28, 'fiber', nstr=1.5)
material('Beriloz_Feather', 0.8, 'feather', double=True, alpha=True)
material('Beriloz_Eye', 0.3, None, emit=EYE)
material('Beriloz_Hair', 0.45, 'fiber', double=True, nstr=1.0)
material('Beriloz_Mask', 0.32, 'bone', metal=0.85, nstr=1.5)

mesh_ob = bpy.data.objects.new('Beriloz', me)
coll.objects.link(mesh_ob)

arm = bpy.data.armatures.new('Beriloz_Armature')
rig = bpy.data.objects.new('Beriloz_Rig', arm)
coll.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
for name, (h, t) in BONES.items():
    eb = arm.edit_bones.new(name)
    eb.head, eb.tail = h, t
for name, (par, con) in PARENT.items():
    if par:
        arm.edit_bones[name].parent = arm.edit_bones[par]
        arm.edit_bones[name].use_connect = con
bpy.ops.object.mode_set(mode='OBJECT')
arm.display_type = 'STICK'

groups = {n: mesh_ob.vertex_groups.new(name=n) for n in BONES}
for i, w in enumerate(B.vw):
    for n, val in w.items():
        if val > 0.001:
            groups[n].add([i], val, 'REPLACE')
mesh_ob.parent = rig
mod = mesh_ob.modifiers.new('Armature', 'ARMATURE')
mod.object = rig
# unir las piezas esculpidas (cuerpo, cabeza, cabello, mascara, placas) en la malla final
_parts = sculpt.finish_all(list(me.materials), body_w, TILE)
for o in bpy.context.selected_objects:
    o.select_set(False)
for o in _parts:
    o.select_set(True)
mesh_ob.select_set(True)
bpy.context.view_layer.objects.active = mesh_ob
bpy.ops.object.join()
me = mesh_ob.data
print(f'[beriloz] malla final: vertices={len(me.vertices)} caras={len(me.polygons)}')
print(f'[beriloz] vertices={len(B.verts)} caras={len(B.faces)} huesos={len(BONES)}')

# ================================================================ ANIMACIONES
scene.render.fps = 24
rig.animation_data_create()
AD = rig.animation_data
REST = {pb.name: pb.bone.matrix_local.to_3x3() for pb in rig.pose.bones}
for pb in rig.pose.bones:
    pb.rotation_mode = 'QUATERNION'
ACTIONS = {}


def LR(pose, name, rx=0, ry=0, rz=0, r=None):
    """Angulos dados para el lado L (x+); R se refleja salvo que se pase r=(rx,ry,rz) ya en convencion L."""
    pose[name + '.L'] = (rx, ry, rz)
    a = r if r is not None else (rx, ry, rz)
    pose[name + '.R'] = (a[0], -a[1], -a[2])


def key_pose(frame, pose, loc=(0, 0, 0), prev={}):
    for pb in rig.pose.bones:
        rx, ry, rz = pose.get(pb.name, (0, 0, 0))
        D = Matrix.Rotation(radians(rz), 3, 'Z') @ Matrix.Rotation(radians(ry), 3, 'Y') @ Matrix.Rotation(radians(rx), 3, 'X')
        Rm = REST[pb.name]
        qt = (Rm.inverted() @ D @ Rm).to_quaternion()
        if pb.name in prev and prev[pb.name].dot(qt) < 0:
            qt.negate()
        prev[pb.name] = qt.copy()
        pb.rotation_quaternion = qt
        pb.keyframe_insert('rotation_quaternion', frame=frame)
    hp = rig.pose.bones['Hips']
    hp.location = REST['Hips'].inverted() @ Vector(loc)
    hp.keyframe_insert('location', frame=frame)


def new_action(name):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    AD.action = act
    ACTIONS[name] = act
    return act


def finish_action(name, end):
    act = ACTIONS[name]
    act.frame_range = (0, end) if hasattr(act, 'frame_range') else None
    try:
        act.use_frame_range = True
        act.frame_start, act.frame_end = 0, end
    except Exception:
        pass
    AD.action = None
    tr = AD.nla_tracks.new()
    tr.name = name
    tr.strips.new(name, 0, act)


def cyclic(name, N, step, fn):
    new_action(name)
    prev = {}
    for f in range(0, N + 1, step):
        pose, loc = fn(2 * pi * (f % N) / N)
        key_pose(f, pose, loc, prev)
    finish_action(name, N)


def secondary(p, ph, hair=5, amp=1.0, tusk=6):
    p['HairBack'] = (hair + 4 * amp * sin(2 * ph - 1), 0, 2 * sin(ph))
    LR(p, 'HairSide', hair * 0.6 + 3 * amp * sin(2 * ph - 1.3), 0, 0)
    LR(p, 'HipTusk', tusk + 5 * amp * sin(2 * ph - 0.8), -2, 0)
    LR(p, 'Spider2', 0, 3 * amp * sin(ph + 0.5), 0)
    LR(p, 'Spider4', 4 * amp * sin(ph + 1.5), 0, 0)


def idle(ph):
    s = sin(ph); p = {}
    p['Chest'] = (1.5 * s, 0, 0); p['Head'] = (-1.5 * s + 2, 0, 2 * sin(ph - 1))
    LR(p, 'UpperArm', 2 * s, -3 - 1.5 * s, 0)
    LR(p, 'ForeArm', -6 - 2 * s, 0, 0)
    LR(p, 'Claws', -6 * sin(ph - 1), 0, 0)
    LR(p, 'Wing1', 0, -3 - 3 * s, 0); LR(p, 'Wing3', 0, -3 * sin(ph - 0.8), 0)
    secondary(p, ph / 2, hair=1, amp=0.5, tusk=0)
    return p, (0, 0, -0.008 + 0.008 * s)


def walk(ph):
    s, c = sin(ph), cos(ph); p = {}
    p['Hips'] = (3, 2 * c, -6 * s)
    p['Spine'] = (2, 0, 5 * s); p['Chest'] = (3, -1.5 * c, 6 * s); p['Neck'] = (-3, 0, -3 * s); p['Head'] = (-4, 0, -2 * s)
    p['Thigh.L'] = (-4 - 28 * s, -2, 0); p['Thigh.R'] = (-4 + 28 * s, 2, 0)
    p['Shin.L'] = (8 + 42 * max(0, c) ** 1.3, 0, 0); p['Shin.R'] = (8 + 42 * max(0, -c) ** 1.3, 0, 0)
    p['Foot.L'] = (-6 + 14 * max(0, c) - 10 * max(0, s), 0, 0); p['Foot.R'] = (-6 + 14 * max(0, -c) - 10 * max(0, -s), 0, 0)
    p['UpperArm.L'] = (16 * s, -6, 0); p['UpperArm.R'] = (-16 * s, 6, 0)
    p['ForeArm.L'] = (-14 + 8 * s, 0, 0); p['ForeArm.R'] = (-14 - 8 * s, 0, 0)
    LR(p, 'Claws', -8, 0, 0)
    LR(p, 'Wing1', 0, -2 + 3 * sin(2 * ph), 4); LR(p, 'Wing3', 0, 3 * sin(2 * ph - 0.9), 0)
    secondary(p, ph)
    return p, (0, 0, -0.03 + 0.022 * cos(2 * ph))


def run(ph):
    s, c = sin(ph), cos(ph); p = {}
    p['Hips'] = (20, 3 * c, -9 * s)
    p['Spine'] = (5, 0, 8 * s); p['Chest'] = (8, -2 * c, 9 * s); p['Neck'] = (-12, 0, -5 * s); p['Head'] = (-16, 0, -4 * s)
    p['Thigh.L'] = (-32 - 46 * s, -2, 0); p['Thigh.R'] = (-32 + 46 * s, 2, 0)
    p['Shin.L'] = (16 + 80 * max(0, c) ** 1.2, 0, 0); p['Shin.R'] = (16 + 80 * max(0, -c) ** 1.2, 0, 0)
    p['Foot.L'] = (10 + 25 * max(0, c) - 20 * max(0, s), 0, 0); p['Foot.R'] = (10 + 25 * max(0, -c) - 20 * max(0, -s), 0, 0)
    p['UpperArm.L'] = (28 + 24 * s, -22, 0); p['UpperArm.R'] = (28 - 24 * s, 22, 0)
    p['ForeArm.L'] = (-45 + 12 * s, 0, 0); p['ForeArm.R'] = (-45 - 12 * s, 0, 0)
    LR(p, 'Claws', -25, 0, 0)
    LR(p, 'Wing1', 0, -14 + 6 * sin(2 * ph), 22); LR(p, 'Wing2', 0, -6, 6); LR(p, 'Wing3', 0, -10 + 6 * sin(2 * ph - 0.9), 8)
    secondary(p, ph, hair=32, amp=1.5, tusk=24)
    LR(p, 'Spider1', -20, 0, 0); LR(p, 'Spider3', 12, 0, 0)
    return p, (0, 0, -0.07 + 0.05 * cos(2 * ph))


def wings_flap(p, ph, base, amp, sweep=0):
    LR(p, 'Wing1', 0, -base - amp * sin(ph), sweep)
    LR(p, 'Wing2', 0, -8 - 0.5 * amp * sin(ph - 0.5), 0)
    LR(p, 'Wing3', 0, -30 - 0.9 * amp * sin(ph - 1.0), 0)
    LR(p, 'Wing4', 0, -14 - 0.7 * amp * sin(ph - 1.5), 0)


def levitate(ph):
    s = sin(ph); p = {}
    p['Hips'] = (-3, 0, 0); p['Spine'] = (-3, 0, 0); p['Chest'] = (-3 + 2 * s, 0, 0); p['Head'] = (6, 0, 0)
    p['Thigh.L'] = (-10 + 2 * s, -3, 0); p['Thigh.R'] = (6 + 2 * sin(ph - 0.6), 3, 0)
    p['Shin.L'] = (28 - 3 * s, 0, 0); p['Shin.R'] = (10, 0, 0)
    LR(p, 'Foot', 38 + 3 * s, 0, 0)
    LR(p, 'UpperArm', 4, -20 - 4 * sin(ph - 0.7), 0)
    LR(p, 'ForeArm', -14, -6, 0)
    LR(p, 'Claws', -12 - 6 * sin(ph - 1.2), 0, 0)
    wings_flap(p, ph, 22, 18)
    secondary(p, ph / 2 + 0.4, hair=-2, amp=1.0, tusk=4)
    LR(p, 'Spider2', 0, -6 - 5 * sin(ph - 1), 0)
    return p, (0, 0, 0.42 + 0.06 * sin(ph - 0.9))


def levitate_fwd(ph):
    s = sin(ph); p = {}
    p['Hips'] = (36, 0, 0); p['Spine'] = (4, 0, 0); p['Chest'] = (6 + 2 * s, 0, 0); p['Neck'] = (-16, 0, 0); p['Head'] = (-24, 0, 0)
    p['Thigh.L'] = (18 + 3 * s, -3, 0); p['Thigh.R'] = (6 + 3 * sin(ph - 0.8), 3, 0)
    p['Shin.L'] = (32, 0, 0); p['Shin.R'] = (16, 0, 0)
    LR(p, 'Foot', 45, 0, 0)
    LR(p, 'UpperArm', 30 + 4 * s, -26, 0)
    LR(p, 'ForeArm', -22, 0, 0)
    LR(p, 'Claws', -20, 0, 0)
    wings_flap(p, ph, 18, 30, sweep=14)
    secondary(p, ph, hair=28, amp=1.2, tusk=26)
    LR(p, 'Spider1', -25, 0, 0); LR(p, 'Spider3', 20, 0, 0)
    return p, (0, 0, 0.36 + 0.05 * sin(ph - 0.9))


def crawl(ph):
    s, c = sin(ph), cos(ph); p = {}
    p['Hips'] = (80, 0, 7 * s)
    p['Spine'] = (-5, 0, -5 * s); p['Chest'] = (-9, 0, -6 * s); p['Neck'] = (-28, 0, 0); p['Head'] = (-38, 0, 5 * s)
    # brazos: alternan alcance (adelante) y arrastre (atras)
    p['UpperArm.L'] = (-128 - 26 * s, -24, 0); p['UpperArm.R'] = (-128 + 26 * s, 24, 0)
    p['ForeArm.L'] = (-26 + 22 * s + 14 * max(0, c), 0, 0); p['ForeArm.R'] = (-26 - 22 * s + 14 * max(0, -c), 0, 0)
    p['Hand.L'] = (30, 0, 0); p['Hand.R'] = (30, 0, 0)
    p['Claws.L'] = (25 - 20 * max(0, c), 0, 0); p['Claws.R'] = (25 - 20 * max(0, -c), 0, 0)
    # piernas: se arrastran abiertas
    p['Thigh.L'] = (2 + 14 * s, -24 - 8 * s, 0); p['Thigh.R'] = (2 - 14 * s, 24 - 8 * s, 0)
    p['Shin.L'] = (10 - 8 * s, 0, 0); p['Shin.R'] = (10 + 8 * s, 0, 0)
    LR(p, 'Foot', 55, 0, 0)
    LR(p, 'Wing1', 0, 8 + 3 * sin(2 * ph), 10); LR(p, 'Wing3', 0, 6 + 4 * sin(2 * ph - 1), 0)
    LR(p, 'HipTusk', -10 + 5 * sin(2 * ph), -8, 0)
    p['HairBack'] = (-20 + 4 * sin(2 * ph), 0, 0); LR(p, 'HairSide', 6 * sin(2 * ph - 1), 0, 0)
    LR(p, 'Spider1', 0, 0, 0); LR(p, 'Spider2', 0, 5 * sin(ph), 0); LR(p, 'Spider4', 25 + 10 * s, 0, 0, r=(25 - 10 * s, 0, 0))
    return p, (0, 0.35, -1.16 + 0.02 * sin(2 * ph))


cyclic('Idle', 60, 5, idle)
cyclic('Walk', 32, 2, walk)
cyclic('Run', 20, 2, run)
cyclic('Levitate', 60, 4, levitate)
cyclic('LevitateForward', 40, 4, levitate_fwd)
cyclic('Crawl', 48, 3, crawl)

# --- ataque (no ciclico): zarpazo con la garra derecha + punzada de los apendices
new_action('Attack')
prev = {}


def atk(**kw):
    p = {}
    LR(p, 'UpperArm', 0, -4, 0); LR(p, 'ForeArm', -8, 0, 0)
    p.update(kw.get('p', {}))
    return p


k0 = atk()
k1 = {}  # anticipacion
k1['Hips'] = (-6, 0, -8); k1['Spine'] = (-4, 0, -12); k1['Chest'] = (-6, 0, -24); k1['Head'] = (4, 0, 22)
k1['UpperArm.R'] = (-150, 28, 0); k1['ForeArm.R'] = (-65, 0, 0); k1['Claws.R'] = (-25, 0, 0)
k1['UpperArm.L'] = (-22, -10, 0); k1['ForeArm.L'] = (-50, 0, 0)
k1['Thigh.L'] = (-18, -3, 0); k1['Shin.L'] = (16, 0, 0); k1['Thigh.R'] = (10, 4, 0); k1['Shin.R'] = (8, 0, 0)
LR(k1, 'Wing1', 0, -30, 12); LR(k1, 'Wing3', 0, -35, 0); LR(k1, 'Wing4', 0, -15, 0)
LR(k1, 'Spider1', -25, 0, 0); LR(k1, 'Spider2', -10, -8, 0); LR(k1, 'Spider4', -15, 0, 0)
k1['HairBack'] = (-6, 0, 0); LR(k1, 'HipTusk', -6, 0, 0)
k2 = {}  # impacto
k2['Hips'] = (10, 0, 6); k2['Spine'] = (8, 0, 10); k2['Chest'] = (16, 0, 22); k2['Head'] = (-10, 0, -14)
k2['UpperArm.R'] = (-72, -8, 0); k2['ForeArm.R'] = (-18, 0, 0); k2['Claws.R'] = (10, 0, 0)
k2['UpperArm.L'] = (20, -18, 0); k2['ForeArm.L'] = (-30, 0, 0)
k2['Thigh.L'] = (-30, -3, 0); k2['Shin.L'] = (30, 0, 0); k2['Thigh.R'] = (16, 4, 0); k2['Shin.R'] = (14, 0, 0)
LR(k2, 'Wing1', 0, -10, -14); LR(k2, 'Wing3', 0, -20, -10)
LR(k2, 'Spider1', 30, 0, 0); LR(k2, 'Spider2', 20, 6, 0); LR(k2, 'Spider3', 25, 0, 0); LR(k2, 'Spider4', 25, 0, 0)
k2['HairBack'] = (18, 0, 0); LR(k2, 'HairSide', 14, 0, 0); LR(k2, 'HipTusk', 16, 0, 0)
k3 = dict(k2)  # remate cruzando el cuerpo
k3['Chest'] = (22, 0, 32); k3['Spine'] = (10, 0, 14); k3['Head'] = (-14, 0, -22)
k3['UpperArm.R'] = (-28, -34, 0); k3['ForeArm.R'] = (-12, 0, 0); k3['Claws.R'] = (28, 0, 0)
LR(k3, 'Spider1', 42, 0, 0); LR(k3, 'Spider2', 28, 8, 0); LR(k3, 'Spider3', 30, 0, 0); LR(k3, 'Spider4', 30, 0, 0)
LR(k3, 'Wing1', 0, -4, -22); LR(k3, 'Wing3', 0, -12, -14)
k4 = {}
for kname in set(k3) | set(k0):
    a, b = k3.get(kname, (0, 0, 0)), k0.get(kname, (0, 0, 0))
    k4[kname] = tuple(a[i] * 0.55 + b[i] * 0.45 for i in range(3))
key_pose(0, k0, (0, 0, 0), prev)
key_pose(9, k1, (0, 0.04, -0.03), prev)
key_pose(13, k2, (0, -0.10, -0.08), prev)
key_pose(16, k3, (0, -0.14, -0.11), prev)
key_pose(23, k4, (0, -0.08, -0.07), prev)
key_pose(36, k0, (0, 0, 0), prev)
finish_action('Attack', 36)

# ================================================================ EXPORTAR / GUARDAR
os.makedirs(os.path.join(ROOT, 'export'), exist_ok=True)
os.makedirs(os.path.join(ROOT, 'model'), exist_ok=True)
os.makedirs(os.path.join(ROOT, 'renders'), exist_ok=True)

if '--noexport' not in sys.argv:
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'export', 'beriloz.glb'), export_format='GLB',
                              export_animations=True, export_animation_mode='NLA_TRACKS', export_skins=True,
                              export_vertex_color='MATERIAL', export_yup=True, export_tangents=False, export_image_format='AUTO')
    bpy.ops.export_scene.fbx(filepath=os.path.join(ROOT, 'export', 'beriloz.fbx'), object_types={'ARMATURE', 'MESH'},
                             add_leaf_bones=False, bake_anim=True, bake_anim_use_nla_strips=True,
                             bake_anim_use_all_actions=False, mesh_smooth_type='FACE', colors_type='LINEAR')

for tr in AD.nla_tracks:
    tr.mute = True

# camara + luces para previsualizar
cam_d = bpy.data.cameras.new('Cam'); cam_d.type = 'ORTHO'; cam_d.ortho_scale = 3.072
cam = bpy.data.objects.new('Cam', cam_d); coll.objects.link(cam); scene.camera = cam
sun_d = bpy.data.lights.new('Sun', 'SUN'); sun_d.energy = 3.0
sun = bpy.data.objects.new('Sun', sun_d); coll.objects.link(sun)
sun.rotation_euler = (radians(55), 0, radians(-25))
world = bpy.data.worlds.new('World'); scene.world = world; world.color = (1, 1, 1)
scene.render.engine = 'BLENDER_WORKBENCH'
sh = scene.display.shading
sh.light = 'STUDIO'; sh.color_type = 'VERTEX'; sh.show_cavity = True; sh.show_object_outline = True
sh.show_backface_culling = False
scene.display.render_aa = '8'
scene.render.film_transparent = False
scene.view_settings.view_transform = 'Standard'
scene.render.image_settings.file_format = 'PNG'


def shot(name, direction, target, scale=3.072, res=(512, 768)):
    d = Vector(direction).normalized()
    cam.location = Vector(target) - d * 12
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    cam_d.ortho_scale = scale
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = os.path.join(ROOT, 'renders', name + '.png')
    bpy.ops.render.render(write_still=True)


def use(action, frame):
    if action is None:
        AD.action = None
        for pb in rig.pose.bones:
            pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    else:
        AD.action = ACTIONS[action]
        try:
            if AD.action_slot is None:
                AD.action_slot = ACTIONS[action].slots[0]
        except Exception:
            pass
    scene.frame_set(frame)


if '--norender' not in sys.argv:
    use(None, 0)
    shot('rest_front', (0, 1, 0), (0, 0, 1.464), res=(1024, 1536))
    shot('rest_side', (1, 0, 0), (0, 0, 1.464))
    shot('rest_back', (0, -1, 0), (0, 0, 1.464))
    shot('rest_34', (0.7, 1, -0.25), (0, 0, 1.464), scale=3.4)
    views = {'34': (0.7, 1, -0.25), 'side': (1, 0.05, -0.05)}
    for an, frames in (('Walk', (0, 8)), ('Run', (0, 5)), ('Levitate', (16, 44)), ('LevitateForward', (12, 30)),
                       ('Attack', (9, 13, 16)), ('Crawl', (0, 12)), ('Idle', (15,))):
        for fr in frames:
            use(an, fr)
            for vn, vd in views.items():
                shot(f'{an}_{fr:02d}_{vn}', vd, (0, 0, 1.3), scale=4.2, res=(640, 640))

use('Idle', 0)
scene.frame_start, scene.frame_end = 0, 60
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'model', 'beriloz.blend'))
print('[beriloz] OK')
