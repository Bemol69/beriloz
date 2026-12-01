"""Piezas de Beriloz sobre el cuerpo retargeteado: huesos que siguen la superficie (ray cast), cascaras sacadas
del cuerpo (pelvis, mascara), tubos con radio variable (costillas-colmillo, garras, patas de arana), cartas de pelo
y de plumas. Cada pieza declara material, color por vertice y pesos (copiados del cuerpo o huesos propios)."""
import bpy, bmesh, math, random
from math import sin, cos, pi, radians, atan2
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
import beriloz_skel as SK
from beriloz_skel import P, q, R
import beriloz_body as BB

random.seed(11)
M_BONE, M_DARK, M_FLESH, M_FEATHER, M_EYE, M_HAIR, M_MASK = range(7)
BONE = (0.93, 0.87, 0.83)
BONE_D = (0.66, 0.52, 0.50)
DARK = (0.045, 0.042, 0.05)
RED = (0.42, 0.035, 0.04)
BLOOD = (0.33, 0.05, 0.05)
BLACK = (0.015, 0.015, 0.02)
WHITE = (0.88, 0.86, 0.87)
HAIR = (0.90, 0.88, 0.91)
HAIR_D = (0.62, 0.60, 0.66)
EYE = (1.0, 0.05, 0.03)
PARTS = []          # (objeto, material, color(p, t), pesos)  pesos: 'body' | dict | funcion(p)->dict
TILE = 0.22


def lerp(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def sstep(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def bone_col(p, t=0.0):
    c = lerp(BONE, BONE_D, max(0.0, noise.noise(p * 11.0)) * 0.45)
    n2 = noise.noise(p * 3.1 + Vector((5.2, 3.3, 1.7)))
    return lerp(c, BLOOD, (n2 - 0.35) * 2.4) if n2 > 0.35 else c


def tip_black(start=0.55):
    return lambda p, t: lerp(bone_col(p), BLACK, sstep((t - start) / (1 - start) * 1.3))


def link(name, me):
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for f in me.polygons:
        f.use_smooth = True
    return ob


def add(ob, mat, col, w):
    PARTS.append((ob, mat, col, w))
    return ob


# ------------------------------------------------------------------ tubo con radio variable y UV propias
def catmull(pts, sub):
    out = []
    n = len(pts)
    for i in range(n - 1):
        p0 = pts[max(i - 1, 0)][0]; p1, r1 = pts[i]; p2, r2 = pts[i + 1]; p3 = pts[min(i + 2, n - 1)][0]
        for k in range(sub):
            t = k / sub
            out.append((0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3),
                        r1 + (r2 - r1) * t))
    out.append(pts[-1])
    return out


def tube(name, pts, seg=8, sub=4, flat=(1.0, 1.0), up=(0, -1, 0)):
    """Barrido de un circulo (o elipse 'flat') por una spline Catmull-Rom con radio por punto.
    Devuelve (objeto, lista t por vertice 0..1 a lo largo)."""
    pts = [(Vector(p), r) for p, r in pts]
    path = catmull(pts, sub)
    m = len(path)
    tang = [(path[min(i + 1, m - 1)][0] - path[max(i - 1, 0)][0]).normalized() for i in range(m)]
    upv = Vector(up)
    if abs(tang[0].dot(upv)) > 0.95:
        upv = Vector((1, 0, 0))
    nrm = (upv - tang[0] * upv.dot(tang[0])).normalized()
    arc = [0.0]
    for i in range(1, m):
        arc.append(arc[-1] + (path[i][0] - path[i - 1][0]).length)
    L = arc[-1] or 1.0
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new('UVMap')
    rings, ts = [], []
    rav = sum(r for _, r in path) / m
    U = max(1, round(2 * pi * rav / TILE * 3))
    for i, (p, r) in enumerate(path):
        if i > 0:
            nrm = (tang[i - 1].rotation_difference(tang[i]) @ nrm).normalized()
        bi = tang[i].cross(nrm).normalized()
        ring = []
        for k in range(seg):
            a = 2 * pi * k / seg
            ring.append(bm.verts.new(p + (nrm * cos(a) * flat[1] + bi * sin(a) * flat[0]) * max(r, 0.0004)))
            ts.append(arc[i] / L)
        rings.append(ring)
    for i in range(m - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            v0, v1 = arc[i] / TILE, arc[i + 1] / TILE
            for lp, uv in zip(f.loops, ((k / seg * U, v0), ((k + 1) / seg * U, v0), ((k + 1) / seg * U, v1), (k / seg * U, v1))):
                lp[uvl].uv = uv
    for ring, rev in ((rings[0], True), (rings[-1], False)):
        c = bm.verts.new(sum((v.co for v in ring), Vector()) / seg)
        ts.append(0.0 if rev else 1.0)
        for k in range(seg):
            vs = (ring[k], ring[(k + 1) % seg], c)
            bm.faces.new(tuple(reversed(vs)) if rev else vs)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(name, me)
    ob['t'] = ts
    return ob


def ball(name, c, r, seg=14, rings=8):
    bm = bmesh.new()
    bm.loops.layers.uv.new('UVMap')
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0, calc_uvs=True)
    rr = r if isinstance(r, (tuple, list, Vector)) else (r, r, r)
    for v in bm.verts:
        v.co = Vector((v.co.x * rr[0], v.co.y * rr[1], v.co.z * rr[2])) + Vector(c)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return link(name, me)


def W(*names):
    if len(names) == 1:
        return {names[0]: 1.0}
    return lambda p: auto_w(p, names)


def auto_w(p, names):
    ds = sorted((SK.seg_dist(p, *SK.BONES[n]), n) for n in names)[:2]
    ws = [(1.0 / (d + 0.004) ** 3, n) for d, n in ds]
    tot = sum(w for w, _ in ws)
    return {n: w / tot for w, n in ws}


# ------------------------------------------------------------------ superficie del cuerpo
class Surf:
    def __init__(self, body):
        me = body.data
        self.bvh = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(f.vertices) for f in me.polygons])

    def around(self, z, theta, cy=0.0, cx=0.0, off=0.0):
        """Punto de la superficie a la altura z en el angulo theta alrededor del eje (0 = frente, + = lado L/x+)."""
        # el rayo sale DESDE el eje hacia afuera: asi el primer impacto es la pared del torso y no un brazo
        d = Vector((sin(theta), -cos(theta), 0.0))
        return self.out(Vector((cx, cy, z)), d, off)

    def out(self, o, d, off=0.0):
        d = Vector(d).normalized()
        hit, n, _, _ = self.bvh.ray_cast(Vector(o), d, 0.6)
        if hit is None:
            return None, None
        if n.dot(d) < 0:
            n = -n
        return hit + n * off, n

    def ray(self, o, d, off=0.0):
        d = Vector(d).normalized()
        hit, n, _, _ = self.bvh.ray_cast(Vector(o), d)
        if hit is None:
            return None, None
        if n.dot(d) > 0:
            n = -n
        return hit + n * off, n


# ------------------------------------------------------------------ UNION AL CUERPO
SURF = None   # Surf del cuerpo (lo fija build_all)
FLESH_ROOT = (0.20, 0.025, 0.03)


def anchor(p, depth=0.012):
    """Lleva la raiz de un apendice DENTRO de la piel (punto mas cercano de la superficie, hundido `depth`), para que
    salga del cuerpo en vez de flotar al lado."""
    p = Vector(p)
    loc, n, _, _ = SURF.bvh.find_nearest(p)
    if loc is None:
        return p
    return loc - n * depth


def socket(p, r):
    """Base de carne donde el apendice sale de la piel (elipsoide aplastado sobre la superficie, color carne oscura)."""
    loc, n, _, _ = SURF.bvh.find_nearest(Vector(p))
    if loc is None:
        return
    add(ball('Raiz', loc + n * 0.002, (r, r, r), 9, 5), M_FLESH,
        lambda pp, t: lerp(FLESH_ROOT, (0.06, 0.01, 0.015), 0.5 + 0.5 * noise.noise(pp * 60.0)), 'body')


def rooted(pts, depth=0.012, sock=None):
    """Lista de (punto, radio) de un tubo con el primer punto anclado en la piel (y un punto extra en la superficie
    para que la curva no se doble); opcionalmente pone una base de carne de radio `sock`."""
    p0, r0 = pts[0]
    a = anchor(p0, depth)
    if sock:
        socket(p0, sock)
    return [(a, r0)] + [(Vector(p), r) for p, r in pts]


# ------------------------------------------------------------------ PIEL
def body_col(p, hp):
    """Musculo negro con fibras rojas a lo largo de los miembros (ruido estirado en la direccion del hueso)."""
    f = noise.noise(Vector((p.x * 60, p.y * 60, p.z * 6)))
    g = noise.noise(p * 7.0 + Vector((9.1, 0.4, 2.2)))
    c = lerp(DARK, (0.30, 0.03, 0.04), max(0.0, f * 1.6 + g * 0.5 - 0.3) * 0.85)   # vetas, no piel roja
    return lerp(c, (0.02, 0.018, 0.024), 0.3)


# ------------------------------------------------------------------ PIEZAS
def ribcage(S):
    zc = lambda py: (1500 - py) * 0.002
    # esternon
    pts = []
    for z in [zc(330) - 0.01 * i for i in range(0, 23, 2)]:
        h, n = S.around(z, 0.0, off=0.012)
        if h:
            pts.append((h, R(9)))
    add(tube('Esternon', pts, seg=10, flat=(1.0, 0.7)), M_BONE, lambda p, t: bone_col(p), 'body')
    for sg in (-1, 1):
        # clavicula: del esternon al hombro, sobre la piel
        a = S.around(zc(340), 0.05 * sg, off=0.012)[0]
        b = S.around(zc(334), 0.9 * sg, off=0.012)[0]
        sh = S.out(SK.BONES['UpperArm.L' if sg > 0 else 'UpperArm.R'][0], (sg * 0.3, -0.25, 1.0), 0.011)[0] \
            or SK.BONES['UpperArm.L' if sg > 0 else 'UpperArm.R'][0] + Vector((0, -0.01, 0.0))   # sobre la punta del hombro
        add(tube('Clavicula', [(a, R(8)), ((a + b) / 2 + Vector((0, -0.01, 0.01)), R(9)), (b, R(8)), (sh, R(7))]), M_BONE, lambda p, t: bone_col(p), 'body')
        # costillas cerradas que abrazan el pecho y se van a la espalda
        for k, z0 in enumerate((zc(368), zc(405), zc(445), zc(485))):
            pts = []
            for i in range(14):
                th = sg * (0.06 + 1.8 * i / 13)
                z = z0 - 0.13 * sin(min(1.0, i / 13) * pi * 0.5) + 0.03 * (i / 13) ** 2
                h, n = S.around(z, th, off=0.011)
                if h is None or abs(h.x) > 0.19:      # no seguir por el hombro hacia el brazo
                    break
                pts.append((h, R(9 - k) * (1 - 0.25 * i / 13)))
            if len(pts) < 3:
                continue
            add(tube('Costilla', pts, seg=6, flat=(1.0, 0.62)), M_BONE, lambda p, t: bone_col(p), 'body')
        # costillas libres tipo colmillo: el torso medio es hueco, asi que NACEN DE LA COLUMNA (vertebra a su altura),
        # se abren hacia los lados y adelante, y salen hacia afuera con la punta arriba
        for py, reach, tipdy in ((520, 118, -30), (558, 150, -28), (598, 165, -30), (638, 140, -24), (672, 108, -16)):
            z0 = zc(py)
            pts = [(Vector((sg * 0.012, SPINE_Y, z0)), R(8)), (Vector((sg * 0.055, SPINE_Y - 0.025, z0 - 0.006)), R(9)),
                   (Vector((sg * 0.10, SPINE_Y - 0.05, z0 - 0.016)), R(9)), (Vector((sg * 0.125, SPINE_Y - 0.055, z0 - 0.03)), R(9))]
            last = pts[-1][0]
            out = Vector((sg, -0.25, 0)).normalized()
            pts += [(last + out * reach * 0.0007 + Vector((0, 0, -0.012)), R(8)),
                    (last + out * reach * 0.0013 + Vector((0, 0.01, 0.0)), R(6)),
                    (Vector((sg * (reach + 22) * 0.002, last.y + 0.02, z0 - tipdy * 0.002)), 0.0)]
            add(tube('Costilla_colmillo', pts, seg=6, flat=(1.0, 0.7)), M_BONE, tip_black(0.8),
                W('Chest') if py < 560 else W('Spine', 'Chest'))
    # corazones rojos bajo las costillas (musculo estriado)
    for sg in (-1, 1):
        h, n = S.around(zc(420), sg * 0.42, off=-0.01)
        o = ball('Corazon', h, (0.085, 0.055, 0.08), 18, 10)
        add(o, M_FLESH, lambda p, t: lerp(RED, BLOOD, 0.5 + 0.5 * noise.noise(Vector((p.x * 90, p.y * 20, p.z * 20)))), 'body')


HOLLOW = (1.60, 2.03)    # torso medio hueco (z en m): de la pelvis al pecho solo hay columna, costillas y nervios
SPINE_Y = 0.02


def spine_front(S):
    """Torso medio hueco: columna vertebral central (cuerpos vertebrales, discos de carne, apofisis espinosas hacia
    atras y transversas a los lados) que va del munon de la pelvis al del pecho, nervios y tendones que cuelgan
    alrededor de ella, y el anillo vertebral de la cintura (sobre el munon de la pelvis)."""
    z0, z1 = HOLLOW[0] - 0.03, HOLLOW[1] + 0.03          # entra en ambos munones: nada queda suelto
    wsp = W('Hips', 'Spine', 'Chest')
    nv = 15
    for i in range(nv):
        z = z0 + (z1 - z0) * (i + 0.5) / nv
        k = 1.0 - 0.25 * (z - z0) / (z1 - z0)         # mas gruesas abajo (lumbares)
        c = Vector((0, SPINE_Y, z))
        add(ball('Vertebra', c, (0.03 * k, 0.026 * k, 0.012), 10, 5), M_BONE, lambda p, t: bone_col(p), wsp)
        add(ball('Disco', c + Vector((0, 0, (z1 - z0) / nv * 0.5)), (0.025 * k, 0.021 * k, 0.006), 10, 4), M_FLESH,
            lambda p, t: lerp(BLOOD, RED, 0.4), wsp)
        add(tube('Apofisis', [(c + Vector((0, 0.015, 0)), R(5)), (c + Vector((0, 0.045 * k, -0.012)), R(3.5)),
                              (c + Vector((0, 0.065 * k, -0.026)), 0.0)], seg=6, sub=2, flat=(0.55, 1)),
            M_BONE, tip_black(0.75), wsp)
        for sg in (-1, 1):
            add(tube('Apofisis_t', [(c + Vector((sg * 0.02, 0.008, 0)), R(3.5)), (c + Vector((sg * 0.05 * k, 0.018, 0.004)), 0.0)],
                     seg=6, sub=2), M_BONE, lambda p, t: bone_col(p), wsp)
    # nervios (palidos) y tendones (rojos): del pecho a la pelvis rodeando la columna, con caida y leve torsion
    strands = [(0.55, 0.048, 'T'), (-0.55, 0.048, 'T'), (1.25, 0.062, 'T'), (-1.25, 0.062, 'T'),
               (0.9, 0.04, 'N'), (-0.9, 0.04, 'N'), (2.4, 0.045, 'T'), (-2.4, 0.045, 'T'), (0.2, 0.035, 'N'), (-0.2, 0.035, 'N')]
    for ang, rr, kind in strands:
        pts = []
        for j in range(7):
            u = j / 6
            a = ang + 0.25 * sin(u * pi) * (1 if ang > 0 else -1)
            r = rr * (1 + 0.35 * sin(u * pi))                     # se abre en el medio (cuelga)
            z = z1 + (z0 - z1) * u
            pts.append((Vector((sin(a) * r, SPINE_Y - cos(a) * r, z)), R(4.5 if kind == 'T' else 2.8) * (1 - 0.3 * sin(u * pi))))
        if kind == 'T':
            add(tube('Tendon', pts, seg=7, sub=3), M_FLESH,
                lambda p, t: lerp(BLOOD, RED, 0.35 + 0.4 * abs(noise.noise(Vector((p.x * 30, p.y * 30, p.z * 140))))), wsp)
        else:
            add(tube('Nervio', pts, seg=6, sub=3), M_FLESH, lambda p, t: lerp((0.62, 0.52, 0.42), (0.42, 0.10, 0.08), 0.35 * t), wsp)
    # anillo de la cintura
    z = (1500 - 716) * 0.002
    pts = []
    for i in range(25):
        th = -pi + 2 * pi * i / 24
        h, n = S.around(z + 0.015 * cos(th), th, off=0.02)
        if h:
            pts.append((h, R(8)))
    add(tube('Anillo', pts, seg=10, sub=3), M_BONE, lambda p, t: bone_col(p), W('Hips', 'Spine'))


def pelvis(body, S):
    """Escudo de la pelvis: cascara del cuerpo (Solidify + Bevel) con borde inferior en V, y alas en punta."""
    zt, zb = (1500 - 742) * 0.002, (1500 - 880) * 0.002
    XW = 0.15
    bm = bmesh.new()
    bm.from_mesh(body.data)
    # region aproximada y despues cortes limpios con planos (borde superior recto, V inferior, lados, solo el frente)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not (lambda c: c.y < 0.03 and abs(c.x) < XW + 0.04 and zb - 0.04 < c.z < zt + 0.04)(f.calc_center_median())], context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    for co, no in (((0, 0, zt), (0, 0, 1)), ((0, -0.005, 0), (0, 1, 0)), ((XW, 0, 0), (1, 0, 0)), ((-XW, 0, 0), (-1, 0, 0)),
                   ((0, 0, zb), (0.9, 0, -1)), ((0, 0, zb), (-0.9, 0, -1))):
        g = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=g, plane_co=co, plane_no=Vector(no).normalized(), clear_outer=True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    # el borde se suaviza para que no quede dentado
    edge = [v for v in bm.verts if v.is_boundary]
    for _ in range(4):
        bmesh.ops.smooth_vert(bm, verts=edge, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * 0.012
    me = bpy.data.meshes.new('Pelvis')
    bm.to_mesh(me)
    bm.free()
    ob = link('Pelvis', me)
    so = ob.modifiers.new('S', 'SOLIDIFY'); so.thickness = 0.022; so.offset = 1
    bv = ob.modifiers.new('B', 'BEVEL'); bv.width = 0.004; bv.segments = 1; bv.limit_method = 'ANGLE'; bv.angle_limit = radians(70)
    add(ob, M_BONE, lambda p, t: bone_col(p), W('Hips'))
    for sd, sg in (('R', -1), ('L', 1)):
        add(tube('Cadera_ala', [(q(sd, 452, 765, -0.05), R(15)), (q(sd, 392, 768, -0.04), R(12)), (q(sd, 335, 792, 0.0), 0.0)], flat=(1, 0.6)),
            M_BONE, tip_black(0.75), W('Hips'))
        add(ball('Cadera_orbe', q(sd, 414, 808, -0.02), (0.06, 0.05, 0.065), 16, 8), M_FLESH,
            lambda p, t: lerp(RED, BLOOD, 0.5 + 0.5 * noise.noise(Vector((p.x * 80, p.y * 15, p.z * 15)))), W('Hips'))
        add(ball('Cadera_oscura', q(sd, 418, 806, 0.03), 0.07, 14, 8), M_DARK, lambda p, t: DARK, W('Hips'))
        # colmillos largos que cuelgan hasta la rodilla
        hb = W(f'HipTusk.{sd}')
        # (raiz hundida en la cadera con base de carne: nacen del cuerpo, no cuelgan en el aire)
        add(tube('Colmillo_cadera', rooted([(q(sd, 398, 838, 0.02), R(13)), (q(sd, 352, 930, 0.03), R(13)), (q(sd, 344, 1050, 0.035), R(11)),
                                            (q(sd, 364, 1160, 0.02), R(7)), (q(sd, 386, 1236, 0.0), 0.0)], 0.015, R(15)), flat=(1, 0.7)),
            M_BONE, tip_black(0.7), hb)
        add(tube('Colmillo_cadera2', rooted([(q(sd, 408, 872, -0.05), R(10)), (q(sd, 380, 960, -0.06), R(10)), (q(sd, 380, 1070, -0.055), R(8)),
                                             (q(sd, 400, 1160, -0.045), R(5)), (q(sd, 416, 1200, -0.04), 0.0)], 0.015, R(12)), flat=(1, 0.7)),
            M_BONE, tip_black(0.7), hb)


def tail():
    """Cola tipo kaiju que nace de la base de la columna: nucleo de carne oscura con fibras rojas, anillos de vertebra
    medio hundidos y tres filas de placas dorsales afiladas hacia arriba (central grande, laterales chicas) que se
    achican hacia la punta. Raiz hundida en la pelvis con base de carne. Pesos: Hips + Tail1-4 por cercania."""
    TB = ['Tail1', 'Tail2', 'Tail3', 'Tail4']
    wts = W('Hips', *TB)
    path = [p for p, _ in catmull([(p, 0) for p in SK.TAIL_PATH], 5)]
    m = len(path)
    rad = lambda u: 0.085 * (1 - u) ** 1.15 + 0.008
    socket(path[0] + Vector((0, 0.03, 0)), R(30))
    core = [(anchor(path[0], 0.03), rad(0))] + [(p, rad(i / (m - 1))) for i, p in enumerate(path)]
    add(tube('Cola', core, seg=12, sub=1), M_DARK,
        lambda p, t: lerp(DARK, (0.30, 0.03, 0.04), max(0.0, noise.noise(Vector((p.x * 60, p.y * 8, p.z * 8))) * 1.5 - 0.15) * 0.8), wts)
    Z = Vector((0, 0, 1))
    for i in range(1, m - 1):
        u = i / (m - 1)
        p = path[i]
        T = (path[i + 1] - path[i - 1]).normalized()
        U = (Z - T * Z.dot(T)).normalized()                 # "arriba" perpendicular a la cola
        Sd = T.cross(U).normalized()
        r = rad(u)
        if i % 2 == 0 and u < 0.92:                         # anillo de vertebra medio hundido
            add(tube('Cola_vertebra', [(p - T * 0.012, r * 1.07), (p, r * 1.12), (p + T * 0.012, r * 1.07)], seg=12, sub=1),
                M_BONE, lambda pp, t: bone_col(pp), wts)
        if u > 0.96:
            continue
        # placas dorsales: central grande y dos laterales mas chicas, inclinadas hacia atras, punta negra
        L = 0.15 * (1 - u) ** 0.8 + 0.025
        for side, k, ln in ((0.0, 1.0, L), (-1.0, 0.55, L * 0.55), (1.0, 0.55, L * 0.55)):
            if side and i % 2:
                continue
            up = (U + Sd * side * 0.8).normalized()
            base = p + up * r * 0.55
            tip = base + (up * 0.85 - T * 0.55).normalized() * ln
            w = r * 0.55 * k + 0.006
            add(tube('Cola_placa', [(p + up * r * 0.1, w), (base, w * 1.05), (base.lerp(tip, 0.5) - T * ln * 0.08, w * 0.7), (tip, 0.0)],
                     seg=4, sub=2, flat=(1, 0.28), up=tuple(Sd)), M_BONE, tip_black(0.55), wts)


def limb_strip(S, sd, b0, b1, side_ang, r0, r1, off=0.008, n=10, mat=M_BONE):
    """Tira de hueso que corre sobre la superficie de un miembro, de la cabeza del hueso b0 a la cola de b1."""
    A, B = SK.BONES[b0][0], SK.BONES[b1][1]
    ax = (B - A).normalized()
    side = Vector((cos(side_ang) * (1 if sd == 'L' else -1), -sin(side_ang), 0))
    side = (side - ax * side.dot(ax)).normalized()
    pts = []
    for i in range(n):
        t = i / (n - 1)
        c = A.lerp(B, t)
        h, nn = S.out(c, side, off(t) if callable(off) else off)
        if h:
            pts.append((h, r0 + (r1 - r0) * t))
    return pts


RAW = (0.36, 0.035, 0.035)        # carne viva


def exposed(name, S, sd, b0, b1, ang, r0, r1, flat=(1, 0.7), n=10, t0=0.0, t1=1.0):
    """Hueso que ROMPE la carne: tira de hueso medio hundida en el musculo (asoma ~60% en el centro) que en las puntas
    se mete bajo la piel, con un reborde de carne viva alrededor de la base (musculo desgarrado)."""
    rm = (r0 + r1) / 2

    def dive(t):          # centro del tubo: -0.25 r en el medio, -1.3 r en las puntas (entra en la carne)
        u = (t - t0) / max(1e-6, t1 - t0)
        e = min(u, 1 - u)
        return -rm * (1.3 - 1.05 * sstep(e / 0.22))
    A, B = SK.BONES[b0][0], SK.BONES[b1][1]
    pts = []
    for i in range(n):
        t = t0 + (t1 - t0) * i / (n - 1)
        c = A.lerp(B, t)
        ax = (B - A).normalized()
        side = Vector((cos(ang) * (1 if sd == 'L' else -1), -sin(ang), 0))
        side = (side - ax * side.dot(ax)).normalized()
        h, nn = S.out(c, side, dive(t))
        if h:
            pts.append((h, r0 + (r1 - r0) * i / (n - 1)))
    if len(pts) < 3:
        return
    add(tube(name, pts, flat=flat, sub=3), M_BONE, lambda p, t: bone_col(p), 'body')
    rim = [(p - (p - A.lerp(B, (p - A).dot((B - A).normalized()) / (B - A).length)).normalized() * rm * 0.55, r * 1.45)
           for p, r in pts]
    add(tube(name + '_carne', rim, seg=5, sub=3, flat=(1, 0.75)), M_FLESH,
        lambda p, t: lerp(RAW, (0.12, 0.01, 0.015), 0.5 + 0.5 * noise.noise(Vector((p.x * 80, p.y * 80, p.z * 20)))), 'body')


def veins(S, sd, bones, count, nerve=False, seed=0):
    """Venas (oscuras, en relieve) o nervios (palidos) que recorren la piel del miembro ondulando, con una rama.
    Siguen la superficie con rayos desde el eje del hueso, asi quedan pegadas a la carne."""
    rnd = random.Random(seed)
    A, B = SK.BONES[bones[0]][0], SK.BONES[bones[-1]][1]
    ax = (B - A).normalized()
    e1 = ax.cross(Vector((0, 0, 1)) if abs(ax.z) < 0.9 else Vector((1, 0, 0))).normalized()
    e2 = ax.cross(e1).normalized()
    col = (lambda p, t: lerp((0.55, 0.46, 0.36), (0.30, 0.08, 0.06), 0.4 * t)) if nerve else \
          (lambda p, t: lerp((0.20, 0.015, 0.045), (0.09, 0.01, 0.03), 0.5 + 0.5 * noise.noise(p * 50.0)))
    rad = R(1.6) if nerve else R(2.3)
    for k in range(count):
        a0 = rnd.uniform(0, 2 * pi)
        fr, ph = rnd.uniform(5, 9), rnd.uniform(0, 6.28)
        ta, tb = rnd.uniform(0.02, 0.2), rnd.uniform(0.75, 0.98)
        pts = []
        for i in range(11):
            t = ta + (tb - ta) * i / 10
            a = a0 + 0.45 * sin(t * fr + ph)
            h, _ = S.out(A.lerp(B, t), e1 * cos(a) + e2 * sin(a), rad * 0.5)
            if h:
                pts.append((h, rad * (1.0 - 0.45 * i / 10)))
        if len(pts) < 4:
            continue
        add(tube('Nervio' if nerve else 'Vena', pts, seg=4, sub=2), M_FLESH, col, 'body')
        # rama
        j = len(pts) // 2
        tb2 = ta + (tb - ta) * 0.5
        br = [pts[j]]
        for i in range(1, 5):
            t = tb2 + 0.05 * i
            a = a0 + 0.45 * sin(tb2 * fr + ph) + 0.18 * i
            h, _ = S.out(A.lerp(B, min(t, 0.99)), e1 * cos(a) + e2 * sin(a), rad * 0.4)
            if h:
                br.append((h, rad * 0.7 * (1 - i / 5)))
        if len(br) > 2:
            add(tube('Vena_rama', br, seg=4, sub=2), M_FLESH, col, 'body')


def limbs(S):
    for sd in ('R', 'L'):
        n = lambda b: f'{b}.{sd}'
        sg = -1 if sd == 'R' else 1
        sseed = 0 if sd == 'R' else 50
        # brazos: hueso que rompe la carne en el brazo y placa en el antebrazo con espolon en el codo
        exposed('Brazo_hueso', S, sd, n('UpperArm'), n('UpperArm'), radians(60), R(7), R(6), flat=(1, 0.8), n=8, t0=0.12, t1=0.9)
        exposed('Antebrazo_placa', S, sd, n('ForeArm'), n('ForeArm'), radians(20), R(10), R(7), flat=(1, 0.6), n=9, t0=0.0, t1=0.92)
        fa = limb_strip(S, sd, n('ForeArm'), n('ForeArm'), radians(20), R(9), R(6), n=9)
        el = SK.BONES[n('ForeArm')][0]
        add(tube('Codo_espolon', rooted([(fa[0][0], R(10)), (el + Vector((sg * 0.03, 0.05, 0.06)), R(6)), (el + Vector((sg * 0.02, 0.07, 0.15)), 0.0)], 0.012, R(11))),
            M_BONE, tip_black(0.6), W(n('ForeArm')))
        add(tube('Antebrazo_puas', rooted([(fa[4][0], R(7)), (fa[4][0] + Vector((sg * 0.05, -0.02, 0.05)), 0.0)], 0.01, R(8))), M_BONE, tip_black(0.5), W(n('ForeArm')))
        # piernas: dos huesos que rompen la carne en muslo y canilla, tendon hundido, rotula oscura
        for ang, r in ((radians(70), R(9)), (radians(115), R(8))):
            exposed('Muslo_hueso', S, sd, n('Thigh'), n('Thigh'), ang, r, r * 0.7, t0=0.08, t1=0.92)
            exposed('Canilla_hueso', S, sd, n('Shin'), n('Shin'), ang - radians(10), r * 0.9, r * 0.6, t0=0.06, t1=0.94)
        add(tube('Muslo_tendon', limb_strip(S, sd, n('Thigh'), n('Shin'), radians(92), R(5), R(4), off=-0.002, n=14), seg=7), M_FLESH,
            lambda p, t: lerp(BLOOD, RAW, 0.5 + 0.5 * noise.noise(p * 60.0)), 'body')
        # venas y nervios por toda la extremidad
        veins(S, sd, [n('UpperArm')], 2, seed=sseed + 1)
        veins(S, sd, [n('ForeArm')], 2, seed=sseed + 2)
        veins(S, sd, [n('UpperArm'), n('ForeArm')], 1, nerve=True, seed=sseed + 3)
        veins(S, sd, [n('Thigh')], 3, seed=sseed + 4)
        veins(S, sd, [n('Shin')], 2, seed=sseed + 5)
        veins(S, sd, [n('Thigh'), n('Shin')], 1, nerve=True, seed=sseed + 6)
        kn = SK.BONES[n('Shin')][0]
        h, nn = S.ray(kn + Vector((0, -0.5, 0)), (0, 1, 0), -0.01)
        add(ball('Rotula', h, (0.05, 0.035, 0.06), 16, 8), M_DARK, lambda p, t: (0.03, 0.028, 0.034), W(n('Thigh'), n('Shin')))
        add(tube('Rodilla_pua', [(kn + Vector((sg * 0.03, -0.02, -0.03)), R(8)), (kn + Vector((sg * 0.05, -0.03, 0.06)), 0.0)]), M_BONE, tip_black(0.5), W(n('Shin')))
        # pie de rapaz: tobillo, 3 dedos adelante y 1 atras, con garras negras
        fb = [n('Foot')]
        add(ball('Tobillo', q(sd, 456, 1396, 0.0), R(16), 14, 8), M_BONE, lambda p, t: bone_col(p), W(n('Shin'), n('Foot')))
        for (mx, my, md), (tx, ty, td) in (((420, 1452, -0.07), (388, 1494, -0.14)), ((448, 1458, -0.09), (440, 1498, -0.19)),
                                           ((474, 1452, -0.075), (488, 1494, -0.145)), ((458, 1456, 0.045), (462, 1494, 0.095))):
            add(tube('Dedo_pie', [(q(sd, 456, 1402, md * 0.2), R(11)), (q(sd, mx, my, md), R(9)), (q(sd, (mx + tx) / 2, (my + ty) / 2 - 7, td * 0.85), R(6.5)),
                                  (q(sd, tx, ty, td), 0.0)]), M_BONE, tip_black(0.5), W(n('Foot')))
            add(ball('Nudillo_pie', q(sd, mx, my, md), R(10), 10, 6), M_BONE, lambda p, t: bone_col(p), W(n('Foot')))


def hand_claws(body):
    """Garras negras que nacen de la punta de cada dedo (puntas buscadas en la malla: extremos de la mano)."""
    for sd in ('R', 'L'):
        sg = -1 if sd == 'R' else 1
        A, B = SK.BONES[f'Claws.{sd}']
        ax = (B - A).normalized()
        hp = body.data.attributes['hpos'].data
        tips = []
        for v in body.data.vertices:
            if v.co.x * sg > 0.25 and (v.co - A).dot(ax) > 0.0:
                tips.append(v.co.copy())
        # agrupar por dedo: los 5 puntos mas lejanos separados entre si
        tips.sort(key=lambda c: -(c - A).dot(ax))
        chosen = []
        for c in tips:
            if all((c - o).length > 0.022 for o in chosen):
                chosen.append(c)
            if len(chosen) == 5:
                break
        for c in chosen:
            d = (c - A).normalized()
            curl = Vector((0, -0.4, 0))
            add(tube('Garra', [(c - d * 0.012, R(6)), (c + d * 0.04 + curl * 0.02, R(4)), (c + d * 0.085 + curl * 0.06, 0.0)], seg=8),
                M_DARK, lambda p, t: lerp((0.10, 0.09, 0.1), BLACK, t), W(f'Claws.{sd}'))


def mask(body, NT=48, NZ=24):
    """Respirador tipo pico. Tecnica: cuadricula regular en coordenadas cilindricas (angulo alrededor del eje de la
    cabeza x altura) proyectada sobre la cara HUMANA original (como un Shrinkwrap por rayos, atributo hpos), y empujada
    hacia afuera hasta lo que este mas adelante entre la piel (+8 mm) y un pico liso; union con maximo suave para que no
    quede pliegue. Topologia limpia (quads), contorno controlado: borde superior bajo los ojos subiendo sobre el puente
    de la nariz y borde inferior siguiendo la mandibula.
    El paso al monstruo NO usa la matriz del hueso Head (la cara baja tambien la mueven cuello y pecho): cada impacto en
    la cara humana se traduce al punto exacto de la cara del monstruo con el mismo triangulo y coordenadas baricentricas
    (correspondencia hpos -> posicion)."""
    from mathutils import geometry as G
    me = body.data
    hp = me.attributes['hpos'].data
    H = [hp[i].vector.copy() for i in range(len(me.vertices))]
    M = [v.co.copy() for v in me.vertices]
    NM = [v.normal.copy() for v in me.vertices]
    bvh = BVHTree.FromPolygons(H, [tuple(f.vertices) for f in me.polygons])
    DH = BB.XF['Head'].to_3x3()            # solo para orientar el empuje del pico
    AX = Vector((0.0, -0.03, 0.0))         # eje vertical de la cabeza humana (x=0, y=-0.03)
    TH = 1.25                              # medio angulo cubierto (rad): llega hasta la mandibula, sin tocar las orejas

    def smax(a, b, k=0.012):
        h = max(0.0, min(1.0, 0.5 + 0.5 * (a - b) / k))
        return b + (a - b) * h + k * h * (1 - h)

    def beak_r(th, z):                     # radio del pico: maximo sobre nariz/boca, cae a los lados y arriba/abajo
        return 0.162 - 40.0 * (z - 1.49) ** 2 - 0.09 * abs(th) - 0.12 * th * th

    def to_monster(hit, fi):
        """Impacto en la cara humana -> (punto, normal, escala local) en la cara del monstruo."""
        idx = list(me.polygons[fi].vertices)
        tri = (idx[0], idx[1], idx[2])
        for k in range(1, len(idx) - 1):
            t = (idx[0], idx[k], idx[k + 1])
            if G.intersect_point_tri(hit, H[t[0]], H[t[1]], H[t[2]]) is not None:
                tri = t
                break
        a, b, c = tri
        pm = G.barycentric_transform(hit, H[a], H[b], H[c], M[a], M[b], M[c])
        w = G.barycentric_transform(hit, H[a], H[b], H[c], Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)))
        nm = (NM[a] * w.x + NM[b] * w.y + NM[c] * w.z).normalized()
        s = sum((M[p] - M[q]).length for p, q in ((a, b), (b, c), (c, a))) / max(1e-6, sum((H[p] - H[q]).length for p, q in ((a, b), (b, c), (c, a))))
        return pm, nm, s

    P = [[None] * (NZ + 1) for _ in range(NT + 1)]
    FACE = [[None] * (NZ + 1) for _ in range(NT + 1)]
    for i in range(NT + 1):
        th = -TH + 2 * TH * i / NT
        a = abs(th) / TH
        z_top = 1.519 + 0.014 * max(0.0, 1 - abs(th) / 0.45) ** 2 - 0.006 * a     # sube sobre el puente de la nariz
        z_bot = 1.430 + 0.030 * a ** 1.5                                           # sigue la mandibula
        d = Vector((sin(th), -cos(th), 0.0))
        dm = (DH @ d).normalized()
        for j in range(NZ + 1):
            z = z_bot + (z_top - z_bot) * j / NZ
            o = Vector((AX.x, AX.y, z))
            # desde AFUERA hacia el eje: el primer impacto es la piel (desde adentro chocaria con la cavidad de la boca)
            hit, _, fi, _ = bvh.ray_cast(o + d * 0.16, -d, 0.16)
            if hit is None:
                continue
            pm, nm, s = to_monster(hit, fi)
            extra = smax(0.008, beak_r(th, z) - (hit - o).length, 0.012)       # cuanto sobresale (unidades humanas)
            k = max(0.0, min(1.0, (extra - 0.008) / 0.02))
            dirv = nm.lerp(dm, k).normalized()                                   # piel: normal; pico: hacia adelante
            P[i][j] = pm + dirv * extra * s
            FACE[i][j] = (pm, nm)
    # huecos (rayos que no tocaron) se rellenan con el vecino de la misma columna
    for i in range(NT + 1):
        for j in range(NZ + 1):
            if P[i][j] is None:
                for dj in range(1, NZ + 1):
                    for jj in (j - dj, j + dj):
                        if 0 <= jj <= NZ and FACE[i][jj] is not None and P[i][j] is None:
                            P[i][j] = P[i][jj].copy(); FACE[i][j] = FACE[i][jj]
    # alisado laplaciano de la cuadricula (borra labios/comisuras) sin dejar que entre en la cara; muchas pasadas:
    # la mascara de porcelana tiene que quedar lisa
    for _ in range(14):
        new = [[p.copy() for p in col] for col in P]
        for i in range(1, NT):
            for j in range(1, NZ):
                new[i][j] = (P[i][j] * 2 + P[i - 1][j] + P[i + 1][j] + P[i][j - 1] + P[i][j + 1]) / 6
                pm, nm = FACE[i][j]
                gap = (new[i][j] - pm).dot(nm)
                if gap < 0.005:
                    new[i][j] += nm * (0.005 - gap)
        # bordes: alisado a lo largo del contorno (si no, queda una punta sobre el puente de la nariz)
        for j in (0, NZ):
            for i in range(1, NT):
                new[i][j] = (P[i][j] * 2 + P[i - 1][j] + P[i + 1][j]) / 4
        for i in (0, NT):
            for j in range(1, NZ):
                new[i][j] = (P[i][j] * 2 + P[i][j - 1] + P[i][j + 1]) / 4
        P = new
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new('UVMap')
    vv = [[bm.verts.new(P[i][j]) for j in range(NZ + 1)] for i in range(NT + 1)]
    for i in range(NT):
        for j in range(NZ):
            f = bm.faces.new((vv[i][j], vv[i + 1][j], vv[i + 1][j + 1], vv[i][j + 1]))   # normal hacia afuera
            for lp, (u, w) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (u / NT, w / NZ)
    me = bpy.data.meshes.new('Mascara')
    bm.to_mesh(me)
    bm.free()
    ob = link('Mascara', me)
    so = ob.modifiers.new('S', 'SOLIDIFY'); so.thickness = 0.006; so.offset = -1; so.use_rim = True
    bv = ob.modifiers.new('B', 'BEVEL'); bv.width = 0.0015; bv.segments = 1; bv.limit_method = 'ANGLE'; bv.angle_limit = radians(60)

    # porcelana blanca: el color y la sangre los pone la textura 'mask' (UV propia de la cuadricula)
    add(ob, M_MASK, lambda p, t: (1.0, 1.0, 1.0), W('Head'))


def head(body, S):
    """Mascara negra tipo pico (cuadricula propia proyectada sobre la cara), ojos rojos, corona de cuchillas."""
    eye_h = [Vector((sg * 0.031, -0.1216, 1.5344)) for sg in (-1, 1)]
    mask(body)
    for e in eye_h:
        c = BB.map_h(e, 'Head')
        add(ball('Ojo', c + Vector((0, -0.006, 0)), (0.015, 0.008, 0.007), 12, 6), M_EYE, lambda p, t: EYE, W('Head'))
    for sd in ('R', 'L'):
        for pts in ([(q(sd, 472, 180, 0.04), R(6)), (q(sd, 400, 175, 0.05), R(12)), (q(sd, 335, 178, 0.05), 0.0)],
                    [(q(sd, 480, 165, 0.05), R(5)), (q(sd, 432, 116, 0.06), R(10)), (q(sd, 392, 80, 0.06), 0.0)]):
            add(tube('Corona', rooted(pts, 0.015), flat=(1, 0.45)), M_DARK, lambda p, t: lerp(DARK, (0.12, 0.11, 0.12), t), W('Head'))


def hair(body):
    """Cartas de pelo: tiras dobles que nacen del cuero cabelludo y caen hasta la cintura (blanco, lacio)."""
    top = SK.BONES['Head'][1]
    hc = SK.BONES['Head'][0].lerp(top, 0.5)
    S2 = Surf(body)
    NST = 135
    for i in range(NST):
        layer = i % 2                       # dos capas: la de abajo pegada al craneo, la de arriba con mas volumen
        a = -pi + 2 * pi * (i + 0.5) / NST + random.uniform(-0.02, 0.02)
        front = abs(a) < 0.6
        d = Vector((sin(a), -cos(a), 0))
        # raiz: repartida por TODO el cuero cabelludo, de la coronilla (lift alto) a la linea del pelo (lift bajo),
        # sobre el casquete (8 mm); raya al medio
        lift = random.uniform(0.9, 3.0) if front else random.choice((random.uniform(0.45, 1.0), random.uniform(1.0, 2.6)))
        root, n = S2.out(hc, d + Vector((0, 0, lift)), 0.009 + 0.004 * layer)
        if root is None:
            continue
        # el pelo pasa por fuera del craneo; el flequillo se aparta hacia el costado de la cara (raya al medio)
        ad = (1 if a > 0 else -1) * (0.85 + abs(a) * 0.6) if front else a
        side_pt, _ = S2.out(hc + Vector((0, 0, -0.02)), Vector((sin(ad), -cos(ad), 0)), 0.012 + 0.008 * layer)
        if side_pt is None:
            continue
        if front:
            # flequillo partido al medio: cae hacia el lado y tapa el borde de la cara
            length = random.uniform(0.2, 0.3)
            length = random.uniform(0.3, 0.55)
            sw = Vector((0.012 * (1 if a > 0 else -1), -0.01, 0))
            pts = [root, side_pt + sw, side_pt + sw * 1.5 + Vector((0, 0, -length * 0.5)), side_pt + sw * 2 + Vector((0, 0, -length))]
            wts = W('Head')
        else:
            length = random.uniform(0.75, 0.95) if abs(a) > 1.9 else random.uniform(0.55, 0.85)
            out = d * (0.02 + 0.012 * layer)
            pts = [root, side_pt, side_pt + out + Vector((0, 0, -0.12)), side_pt + out * 2.0 + Vector((0, 0.01, -0.35)),
                   side_pt + out * 2.6 + Vector((random.uniform(-0.02, 0.02), 0.03, -length))]
            tgt = 'HairBack' if abs(a) > 2.0 else f"HairSide.{'R' if d.x < 0 else 'L'}"

            def wts(p, tgt=tgt, root=root):
                k = sstep((root.z - p.z - 0.08) / 0.3)
                return {'Head': 1 - k, tgt: k} if k < 1 else {tgt: 1.0}
        wd = random.uniform(0.032, 0.05)
        bm = bmesh.new()
        uvl = bm.loops.layers.uv.new('UVMap')
        rows = []
        path = catmull([(p, 0) for p in pts], 5)
        # colision: si un punto queda dentro del cuerpo (hombros, pecho) se apoya sobre la superficie
        fixed = []
        for j, (p, r) in enumerate(path):
            if j > 0:
                loc, nn, _, dist = S2.bvh.find_nearest(p)
                if loc is not None and ((p - loc).dot(nn) < 0 or dist < 0.01):
                    p = loc + nn * (0.012 + 0.006 * layer)
            fixed.append((p, r))
        path = fixed
        side = Vector((cos(a), sin(a), 0))
        for j, (p, _) in enumerate(path):
            t = j / (len(path) - 1)
            w = wd * (1 - 0.6 * t)
            rows.append((bm.verts.new(p - side * w / 2), bm.verts.new(p + side * w / 2), t))
        for j in range(len(rows) - 1):
            f = bm.faces.new((rows[j][0], rows[j][1], rows[j + 1][1], rows[j + 1][0]))
            for lp, uv in zip(f.loops, ((0, rows[j][2]), (1, rows[j][2]), (1, rows[j + 1][2]), (0, rows[j + 1][2]))):
                lp[uvl].uv = (uv[0] * 0.25, uv[1] * 2)
        me = bpy.data.meshes.new('Pelo')
        bm.to_mesh(me)
        bm.free()
        ob = link('Pelo', me)
        ob['card'] = 1
        shade = random.uniform(0.3, 0.9)
        add(ob, M_HAIR, lambda p, t, s=shade: lerp(HAIR, HAIR_D, s * 0.6 + 0.4 * abs(noise.noise(p * 30))), wts)


def spider_legs():
    """Patas de arana de la espalda. Recorrido leido sobre la referencia (px): suben por fuera desde el hombro con nudos,
    pasan por la cima y bajan por dentro hasta una garra curva junto a la cara, formando un lazo. Cada tramo es un tubo
    arqueado hacia afuera del centro del lazo, con perfil de pata de insecto (grueso cerca de la base), puas en el lado
    exterior y bandas oscuras junto a los nudos. Pesos: los 4 huesos Spider por cercania (rig y animaciones intactos)."""
    LOOP = [(430, 330, 0.10), (305, 228, 0.135), (287, 185, 0.15), (300, 125, 0.16), (350, 70, 0.155), (402, 15, 0.14),
            (436, 70, 0.12), (440, 150, 0.09)]
    CLAW = [(440, 150, 0.09), (446, 205, 0.075), (436, 255, 0.065), (418, 292, 0.06)]
    CENTER = (365, 175)
    for sd in ('R', 'L'):
        n = lambda b: f'{b}.{sd}'
        wts = W(n('Spider1'), n('Spider2'), n('Spider3'), n('Spider4'))
        C = q(sd, *CENTER, 0.14)
        J = [q(sd, px, py, d) for px, py, d in LOOP]
        # la pata nace de la espalda: raiz hundida en la piel junto al omoplato, con base de carne
        socket(J[0], R(16))
        J[0] = anchor(J[0], 0.015)
        for i, (a, b) in enumerate(zip(J[:-1], J[1:])):
            L = (b - a).length
            ax = (b - a) / L
            out = (a + b) / 2 - C
            out = (out - ax * out.dot(ax)).normalized()
            bow = out * L * 0.04                      # leve: la referencia es angulosa, no un aro
            r0 = R(9) if i == 0 else R(7)
            prof = [(0.0, r0), (0.18, R(10.5)), (0.45, R(11)), (0.8, R(8.5)), (1.0, R(7))]
            pts = [(a.lerp(b, t) + bow * sin(t * pi), r) for t, r in prof]
            # hueso gris carbon con motas claras (como la referencia), mas oscuro junto a los nudos
            add(tube('Arana', pts, seg=7, sub=3), M_DARK,
                lambda p, t: lerp(lerp(DARK, (0.24, 0.23, 0.25), max(0.0, noise.noise(p * 40.0)) * 1.6 + 0.25),
                                  BLACK, 0.5 * (1 - sin(t * pi)) ** 2), wts)
            # una pua en el lado exterior de los tramos largos
            for tt, ln in (((0.5, 0.03),) if L > 0.15 else ()):
                base = a.lerp(b, tt) + bow * sin(tt * pi) + out * R(9)
                tipp = base + (out * 0.85 + ax * 0.5).normalized() * ln
                add(tube('Arana_pua', [(base, R(4)), (tipp, 0.0)], seg=6, sub=2), M_DARK,
                    lambda p, t: lerp((0.10, 0.09, 0.1), BLACK, t), wts)
        # nudos: elipsoide oscuro con un anillo de hueso (rotula de pata)
        for k in J[1:-1]:
            add(ball('Arana_nudo', k, (R(12), R(11), R(12)), 12, 7), M_DARK, lambda p, t: lerp(DARK, (0.12, 0.11, 0.12), 0.3), wts)
        # garra final curva que baja junto a la cara: plana, negra hacia la punta
        cl = [q(sd, px, py, d) for px, py, d in CLAW]
        add(tube('Arana_cuchilla', [(cl[0], R(9)), (cl[1], R(11)), (cl[2], R(8)), (cl[3], 0.0)], seg=10, sub=5, flat=(1, 0.5)),
            M_DARK, lambda p, t: lerp((0.14, 0.13, 0.14), BLACK, sstep(t * 1.3)), W(n('Spider4')))


def samp(poly, u):
    """Punto a fraccion u (0-1) de la longitud de una polilinea 2D en pixeles."""
    lens = [math.dist(poly[i], poly[i + 1]) for i in range(len(poly) - 1)]
    d = u * sum(lens)
    for i, l in enumerate(lens):
        if d <= l or i == len(lens) - 1:
            t = min(1.0, d / l)
            return (poly[i][0] + (poly[i + 1][0] - poly[i][0]) * t, poly[i][1] + (poly[i + 1][1] - poly[i][1]) * t)
        d -= l


class Cards:
    """Acumula cartas (plumas) en una sola malla con color y pesos por vertice."""
    def __init__(self):
        self.v, self.f, self.uv, self.col, self.w = [], [], [], [], []

    def feather(self, base, tip, width, c1, c2, wts, nh=(0, -1, 0), camber=0.014, bend=0.0, rachis=None):
        ax = tip - base
        L = ax.length
        a = ax / L
        side = a.cross(Vector(nh)).normalized()
        nrm = side.cross(a).normalized()
        k = noise.noise(tip * 3.0)
        if k > 0.15:
            c2 = lerp(c2, BLOOD, min(0.9, (k - 0.15) * 2.6))
        rows = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
        s0 = len(self.v)
        for t in rows:
            c = lerp(c1, c2, t ** 1.7)
            ctr = base + a * (L * t) + nrm * (bend * L * t * t)     # la pluma se curva hacia atras en la punta
            for sx in (-1, 0, 1):
                cc = lerp(c, rachis, 0.75) if (rachis and sx == 0) else c
                self.v.append(ctr + side * (sx * width * 0.5) + nrm * (camber * (1 - abs(sx))))
                self.col.append(cc)
                self.w.append(wts)
        for i in range(len(rows) - 1):
            for j in range(2):
                a0 = s0 + i * 3 + j
                self.f.append((a0, a0 + 1, a0 + 4, a0 + 3))
                self.uv.append([(j / 2, rows[i]), ((j + 1) / 2, rows[i]), ((j + 1) / 2, rows[i + 1]), (j / 2, rows[i + 1])])

    def object(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(p) for p in self.v], [], self.f)
        uvl = me.uv_layers.new(name='UVMap')
        uvl.data.foreach_set('uv', [c for fu in self.uv for uv in fu for c in uv])
        ob = link(name, me)
        ob['card'] = 1
        return ob


def wings():
    """Alas: borde de ataque oseo (tubos) y tres capas de plumas (primarias, secundarias, coberteras)."""
    for sd in ('R', 'L'):
        n = lambda b: f'{b}.{sd}'
        Wn = [n('Wing1'), n('Wing2'), n('Wing3'), n('Wing4')]
        wcol = lambda p, t: lerp(WHITE, bone_col(p), t)
        # el ala nace de la espalda (raiz hundida junto al omoplato, base de carne), no flota detras del hombro
        add(tube('Ala_hueso', rooted([(q(sd, 440, 340, 0.10), R(13)), (q(sd, 385, 300, 0.135), R(13)), (q(sd, 330, 265, 0.16), R(12)),
                                      (q(sd, 280, 205, 0.17), R(12)), (q(sd, 238, 152, 0.18), R(11))], 0.02, R(22)), seg=12),
            M_BONE, wcol, W(*Wn[:2]))
        add(tube('Ala_hueso2', [(q(sd, 238, 152, 0.18), R(11)), (q(sd, 150, 235, 0.18), R(10)), (q(sd, 80, 380, 0.18), R(8)),
                                (q(sd, 45, 575, 0.18), R(3))], seg=12), M_BONE, wcol, W(*Wn[2:]))
        add(ball('Ala_nudo', q(sd, 238, 152, 0.18), R(15), 12, 7), M_BONE, lambda p, t: bone_col(p), W(Wn[1]))
        add(tube('Ala_espolon', [(q(sd, 240, 150, 0.18), R(13)), (q(sd, 222, 100, 0.185), R(9)), (q(sd, 212, 48, 0.18), 0.0)], flat=(1, 0.7)),
            M_BONE, tip_black(0.6), W(Wn[1]))
        add(tube('Ala_espolon2', [(q(sd, 150, 235, 0.18), R(9)), (q(sd, 120, 215, 0.185), R(6)), (q(sd, 98, 180, 0.18), 0.0)]),
            M_BONE, tip_black(0.6), W(Wn[2]))
        lead_hand = [(238, 152), (150, 235), (80, 380), (50, 575)]
        lead_arm = [(238, 152), (330, 265), (425, 338)]
        tips_prim = [(252, 895), (215, 1010), (180, 1120), (140, 1212), (108, 1090), (85, 960), (66, 800), (58, 690)]
        tips_sec = [(264, 858), (300, 740), (335, 640), (360, 525), (392, 440)]
        layers = [  # fraccion de largo, ancho px, color base, color punta, profundidad, desfase
            (1.00, 58, (0.50, 0.49, 0.53), (0.84, 0.83, 0.85), 0.000, 0.0),
            (0.64, 62, (0.13, 0.13, 0.15), (0.40, 0.40, 0.44), -0.014, 0.5),
            (0.34, 66, WHITE, (0.74, 0.72, 0.75), -0.028, 0.25),
            (0.18, 60, WHITE, (0.80, 0.78, 0.80), -0.040, 0.7),
        ]
        C = Cards()
        for li, (lf, wd, c1, c2, dd, off) in enumerate(layers):
            NP = 18
            for i in range(NP):
                u = min(1.0, (i + off) / (NP - 1))
                bx, by = samp(lead_hand, u)
                tx, ty = samp(tips_prim, u)
                w4 = sstep((u - 0.45) / 0.3)
                wts = {Wn[2]: 1 - w4, Wn[3]: w4} if 0 < w4 < 1 else ({Wn[3]: 1.0} if w4 >= 1 else {Wn[2]: 1.0})
                d = 0.185 + dd + i * 0.0012
                base = q(sd, bx, by, d)
                tip = base + (q(sd, tx, ty, d - 0.01) - base) * lf * random.uniform(0.92, 1.04)
                rach = BLOOD if (li == 0 and random.random() < 0.4) or (li == 2 and random.random() < 0.15) else None
                fb = random.uniform(0.72, 1.06)
                tip = tip + Vector((random.uniform(-0.025, 0.025), 0, random.uniform(-0.025, 0.025)))
                C.feather(base, tip, R(wd) * random.uniform(0.85, 1.1), lerp((0, 0, 0), c1, fb), lerp((0, 0, 0), c2, fb), wts,
                          bend=random.uniform(0.03, 0.08), rachis=rach)
            NS = 13
            for i in range(NS):
                u = min(1.0, (i + off) / (NS - 1))
                bx, by = samp(lead_arm, u)
                tx, ty = samp(tips_sec, u)
                if u < 0.35:
                    wts = {Wn[1]: 1.0}
                elif u < 0.6:
                    k = (u - 0.35) / 0.25
                    wts = {Wn[1]: 1 - k, Wn[0]: k}
                elif u < 0.85:
                    wts = {Wn[0]: 1.0}
                else:
                    wts = {Wn[0]: 0.6, 'Chest': 0.4}
                d = 0.175 + dd - i * 0.0012
                base = q(sd, bx, by, d)
                tip = base + (q(sd, tx, ty, d - 0.01) - base) * lf * random.uniform(0.92, 1.04)
                rach = BLOOD if (li == 0 and random.random() < 0.35) else None
                fb = random.uniform(0.72, 1.06)
                tip = tip + Vector((random.uniform(-0.025, 0.025), 0, random.uniform(-0.025, 0.025)))
                C.feather(base, tip, R(wd) * random.uniform(0.85, 1.1), lerp((0, 0, 0), c1, fb), lerp((0, 0, 0), c2, fb), wts,
                          bend=random.uniform(0.03, 0.08), rachis=rach)
        add(C.object('Plumas'), M_FEATHER, C.col, C.w)


def hair_cap(body):
    """Casquete de pelo: cascara del cuero cabelludo (caras sobre la linea del pelo, elegidas en coordenadas humanas con
    hpos), separada 4 mm y con Solidify. Asi la cabeza nunca se ve calva entre mechones; las cartas van encima."""
    from math import atan2
    bm = bmesh.new()
    bm.from_mesh(body.data)
    lay = bm.verts.layers.float_vector.get('hpos')

    def hairline(h):
        th = abs(atan2(h.x, -(h.y + 0.03)))          # 0 = frente, pi = nuca
        return 1.598 - 0.05 * sstep(th / 1.4) - 0.09 * sstep((th - 1.6) / 1.2)
    keep = []
    for f in bm.faces:
        h = sum((v[lay] for v in f.verts), Vector()) / len(f.verts)
        if h.z > hairline(h) and h.z > 1.42:
            keep.append(f)
    ks = set(keep)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in ks], context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    edge = [v for v in bm.verts if v.is_boundary]
    for _ in range(3):
        bmesh.ops.smooth_vert(bm, verts=edge, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * 0.004
    me = bpy.data.meshes.new('Pelo_casquete')
    bm.to_mesh(me)
    bm.free()
    ob = link('Pelo_casquete', me)
    so = ob.modifiers.new('S', 'SOLIDIFY'); so.thickness = 0.004; so.offset = 1
    # vetas a lo largo de la caida (ruido estirado en z) y raya al medio mas oscura
    add(ob, M_HAIR, lambda p, t: lerp(lerp(HAIR, HAIR_D, 0.35 + 0.4 * abs(noise.noise(Vector((p.x * 90, p.y * 90, p.z * 8))))),
                                      HAIR_D, 0.5 * max(0.0, 1 - abs(p.x) / 0.008)), 'body')


def build_all(body, only=None):
    global SURF
    S = Surf(body)
    SURF = S
    steps = [('huesos', lambda: (ribcage(S), spine_front(S), pelvis(body, S), limbs(S), hand_claws(body), tail())),
             ('cabeza', lambda: (head(body, S), hair_cap(body), hair(body))),
             ('alas', lambda: (spider_legs(), wings()))]
    for name, fn in steps:
        if only is None or name in only:
            fn()
    return PARTS
