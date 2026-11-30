"""Biblioteca de utileria para la sala inicial y la mina (plan de rediseno 11-11-2026).

Cada objeto se arma con herramientas reales de Blender: Bevel para cantos de chapa y madera,
Solidify para cascarones (tazas, contenedores, carcasas), curvas con grosor para cables, asas
y tubos, Array para rejillas y Boolean donde hace falta un hueco. Las piezas moviles (puertas,
cajones, tapas) quedan como objetos hijos con el pivote en su bisagra.

Uso: blender -b -P tools/build_props.py            -> godot/models/props.glb
     blender -b -P tools/build_props.py -- --render -> ademas renders/props_hoja.png
Materiales: se nombran M_<familia>; en Godot se reemplazan por los materiales de la biblioteca.
"""
import bpy, bmesh, math, os, sys
from math import radians, pi
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
for m in list(bpy.data.meshes):
    bpy.data.meshes.remove(m)
for c in list(bpy.data.curves):
    bpy.data.curves.remove(c)
SC = bpy.context.scene
COLL = SC.collection


# ------------------------------------------------------------------ materiales (colores guia del plan)
def hexc(h):
    h = h.lstrip('#')
    return tuple(((int(h[i:i + 2], 16) / 255.0) ** 2.2) for i in (0, 2, 4)) + (1.0,)


MATS = {}


def mat(name, col, rough=0.6, metal=0.0, emit=0.0, alpha=1.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new('M_' + name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    c = hexc(col) if isinstance(col, str) else col
    b.inputs['Base Color'].default_value = c
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if emit > 0:
        b.inputs['Emission Color'].default_value = c
        b.inputs['Emission Strength'].default_value = emit
    if alpha < 1.0:
        b.inputs['Alpha'].default_value = alpha
        m.blend_method = 'BLEND'
    m.diffuse_color = c
    MATS[name] = m
    return m


CARBON = mat('carbon', '#252C2C', 0.55, 0.3)
FRIO = mat('frio', '#67848C', 0.5, 0.25)
SODIO = mat('sodio', '#C99B50', 0.5, 0.2)
ALERTA = mat('alerta', '#A43E36', 0.5, 0.1)
OXIDO = mat('oxido', '#85542D', 0.8, 0.4)
STEEL = mat('steel', '#8A8D8F', 0.35, 0.9)
STEELD = mat('steel_dark', '#3B3E40', 0.45, 0.8)
GALV = mat('galv', '#A9ADAE', 0.45, 0.85)
WOOD = mat('wood', '#7A5634', 0.85)
WOODO = mat('wood_old', '#4E3824', 0.9)
RUBBER = mat('rubber', '#141414', 0.9)
PLW = mat('plastic_white', '#D9D6CC', 0.45)
PLB = mat('plastic_blue', '#3E5A6E', 0.45)
PLR = mat('plastic_red', '#9C3A30', 0.45)
FABRIC = mat('fabric', '#1C1E1F', 0.95)
REFL = mat('reflect', '#C7C9BE', 0.25, 0.0, 0.3)
HIVIS = mat('hivis', '#D0661E', 0.8)
SCREEN = mat('screen', '#0E1A1E', 0.15, 0.0, 0.5)
GLASS = mat('glass', '#22292B', 0.05, 0.0, 0.0, 0.45)
WATER = mat('bottle', '#6E95AE', 0.1, 0.0, 0.0, 0.55)
LIGHTW = mat('light_cool', '#E8EEF2', 0.3, 0.0, 6.0)
LIGHTC = mat('light_warm', '#F2C98A', 0.3, 0.0, 6.0)
LAMPR = mat('lamp_red', '#C2281E', 0.3, 0.0, 3.0)
LEDG = mat('led', '#E8B14A', 0.3, 0.0, 4.0)
PAPER = mat('paper', '#D8CFB8', 0.9)
CORK = mat('cork', '#8E6B45', 0.95)
KRAFT = mat('cardboard', '#9C7A50', 0.95)
COPPER = mat('copper', '#9A5B34', 0.4, 0.9)
FOOD = mat('food', '#A3713F', 0.8)
ROCKM = mat('rock', '#6F5E4C', 0.9)
HAZ = mat('hazard', '#C99B50', 0.6)


# ------------------------------------------------------------------ primitivas con modificadores
def _link(me, name):
    ob = bpy.data.objects.new(name, me)
    COLL.objects.link(ob)
    return ob


def _bevel(ob, w, segs=2, angle=40):
    if w <= 0:
        return ob
    md = ob.modifiers.new('Bevel', 'BEVEL')
    md.width = w
    md.segments = segs
    md.limit_method = 'ANGLE'
    md.angle_limit = radians(angle)
    md.harden_normals = False
    return ob


def apply_mods(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me2
    if old.users == 0:
        bpy.data.meshes.remove(old)
    return ob


def _setm(ob, m):
    ob.data.materials.clear()
    ob.data.materials.append(m)
    return ob


def box(size, loc=(0, 0, 0), m=STEEL, bev=0.006, rot=(0, 0, 0), segs=2):
    """Caja con cantos biselados. size = (ancho x, fondo y, alto z) en metros."""
    me = bpy.data.meshes.new('b')
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'b')
    _bevel(ob, min(bev, min(size) * 0.45), segs)
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    return _setm(ob, m)


def cyl(r, h, loc=(0, 0, 0), m=STEEL, rot=(0, 0, 0), n=16, bev=0.0, r2=None, cap=True):
    me = bpy.data.meshes.new('c')
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=h)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'c')
    _bevel(ob, bev, 2, 30)
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    return _setm(ob, m)


def sphere(r, loc=(0, 0, 0), m=STEEL, scale=(1, 1, 1), seg=16, rings=8):
    me = bpy.data.meshes.new('s')
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 's')
    ob.location = loc
    ob.scale = scale
    return _setm(ob, m)


def shell(size, loc=(0, 0, 0), m=STEEL, thick=0.004, bev=0.01, open_top=True, rot=(0, 0, 0)):
    """Cascaron abierto arriba: caja sin tapa + Solidify (contenedores, bateas, lavaplatos)."""
    me = bpy.data.meshes.new('sh')
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if open_top:
        top = [f for f in bm.faces if f.normal.z > 0.9]
        bmesh.ops.delete(bm, geom=top, context='FACES')
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'sh')
    md = ob.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = thick
    md.offset = -1
    _bevel(ob, bev, 2)
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    return _setm(ob, m)


def open_box(size, loc=(0, 0, 0), m=STEEL, thick=0.01, bev=0.004):
    """Gabinete abierto por el frente (+Y): caja sin la cara frontal + Solidify hacia adentro."""
    me = bpy.data.meshes.new('ob')
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    front = [f for f in bm.faces if f.normal.y > 0.9]
    bmesh.ops.delete(bm, geom=front, context='FACES')
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'ob')
    md = ob.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = thick
    md.offset = -1
    _bevel(ob, bev, 2)
    ob.location = loc
    return _setm(ob, m)


def tube(points, r, m=STEEL, res=8, closed=False, smooth=True):
    """Tubo a lo largo de una curva (cables, asas, canerias curvas)."""
    cu = bpy.data.curves.new('t', 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = r
    cu.bevel_resolution = max(1, res // 4)
    cu.use_fill_caps = True
    if smooth:
        sp = cu.splines.new('BEZIER')
        sp.bezier_points.add(len(points) - 1)
        for i, p in enumerate(points):
            bp = sp.bezier_points[i]
            bp.co = p
            bp.handle_left_type = bp.handle_right_type = 'AUTO'
    else:
        sp = cu.splines.new('POLY')
        sp.points.add(len(points) - 1)
        for i, p in enumerate(points):
            sp.points[i].co = (p[0], p[1], p[2], 1)
    sp.use_cyclic_u = closed
    cu.resolution_u = 6
    ob = bpy.data.objects.new('t', cu)
    COLL.objects.link(ob)
    ob.data.materials.append(m)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    o2 = _link(me, 't')
    return _setm(o2, m)


def torus(R, r, loc=(0, 0, 0), m=STEEL, rot=(0, 0, 0), arc=360, n=24):
    pts = []
    k = max(3, int(n * arc / 360))
    for i in range(k + 1):
        a = radians(arc) * i / k
        pts.append((math.cos(a) * R, math.sin(a) * R, 0))
    # poligonal con k lados (los puntos ya estan sobre el circulo): la curva Bezier suave multiplicaba
    # x6 los segmentos y un anillo de alambre llegaba a ~3500 triangulos
    ob = tube(pts, r, m, res=4 if r < 0.015 else 8, closed=(arc >= 360), smooth=False)
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    return ob


def array(ob, count, offset):
    md = ob.modifiers.new('Array', 'ARRAY')
    md.count = count
    md.use_relative_offset = False
    md.use_constant_offset = True
    md.constant_offset_displace = offset
    return ob


def boolean_cut(ob, cutter):
    md = ob.modifiers.new('Hole', 'BOOLEAN')
    md.operation = 'DIFFERENCE'
    md.object = cutter
    md.solver = 'EXACT'
    apply_mods(ob)
    bpy.data.objects.remove(cutter)
    return ob


def join(parts, name, origin=(0, 0, 0)):
    """Aplica modificadores, une las piezas y deja el pivote en 'origin'."""
    parts = [p for p in parts if p is not None]
    for p in parts:
        bpy.context.view_layer.objects.active = p
        p.select_set(True)
        apply_mods(p)
        # hornea la transformacion en la malla
        p.data.transform(p.matrix_world)
        p.matrix_world = Matrix.Identity(4)
    base = parts[0]
    if len(parts) > 1:
        bpy.ops.object.select_all(action='DESELECT')
        for p in parts:
            p.select_set(True)
        bpy.context.view_layer.objects.active = base
        bpy.ops.object.join()
    base.name = name
    base.data.name = name
    o = Vector(origin)
    base.data.transform(Matrix.Translation(-o))
    base.location = o
    # sombreado por angulo (pedido 18-11, calidad): antes todo era plano y los tubos de 8-14 lados se veian
    # facetados. Ahora las caras se suavizan entre si y solo quedan duras las aristas de mas de 50 grados
    # (cantos de cajas, tuercas hexagonales); los biseles de 2 segmentos quedan como un canto redondeado.
    for poly in base.data.polygons:
        poly.use_smooth = True
    base.data.set_sharp_from_angle(angle=radians(50))
    # (30-11) normales ponderadas por area (tecnica de hard-surface): las caras grandes quedan planas y la luz
    # solo se curva en los chaflanes. Sin esto, con biseles de 2 segmentos el suavizado se "derramaba" sobre
    # las caras planas y todo se veia inflado, como plastilina (el aspecto tipico de modelo generado).
    if WEIGHTED_NORMALS and len(base.data.polygons) > 0:
        md = base.modifiers.new('WN', 'WEIGHTED_NORMAL')
        md.mode = 'FACE_AREA'
        md.weight = 50
        md.keep_sharp = True
        apply_mods(base)
    return base


PROPS = []
WEIGHTED_NORMALS = True


def prop(name, parts, children=()):
    """Objeto raiz en el origen + hijos moviles (nombre, piezas, pivote)."""
    root = join(parts, 'P_' + name)
    root.location = (0, 0, 0)
    for cname, cparts, piv in children:
        ch = join(cparts, 'P_%s__%s' % (name, cname), piv)
        ch.parent = root
    PROPS.append(root)
    return root


# ------------------------------------------------------------------ SALA A: casilleros y EPP
def locker():
    W, D, H, t = 0.45, 0.5, 1.85, 0.012
    p = [box((t, D, H), (-W / 2 + t / 2, 0, H / 2), FRIO, 0.003),
         box((t, D, H), (W / 2 - t / 2, 0, H / 2), FRIO, 0.003),
         box((W, t, H), (0, -D / 2 + t / 2, H / 2), FRIO, 0.003),
         box((W, D, t * 2), (0, 0, H - t), FRIO, 0.004),
         box((W, D, 0.08), (0, 0, 0.04), CARBON, 0.004),               # zocalo
         box((W - 2 * t, D - 0.02, 0.01), (0, 0.0, 1.5), FRIO, 0.002),  # repisa
         cyl(0.008, W - 0.04, (0, 0.02, 1.38), STEEL, (0, 90, 0), 8)]   # barra de colgar
    # puerta con persianas troqueladas (Array) y manilla
    dz = []
    dz.append(box((W - 0.01, 0.018, H - 0.1), (0, D / 2 + 0.006, H / 2 + 0.03), FRIO, 0.004))
    for zz in (H - 0.32, 0.32):
        for k in range(6):
            dz.append(box((0.26, 0.012, 0.012), (0, D / 2 + 0.017, zz + k * 0.035), CARBON, 0.004, rot=(-25, 0, 0)))
    dz.append(box((0.03, 0.03, 0.14), (W / 2 - 0.06, D / 2 + 0.03, 1.0), STEELD, 0.008))
    dz.append(box((0.12, 0.006, 0.06), (0, D / 2 + 0.017, H - 0.12), PAPER, 0.002))  # porta-etiqueta
    for zz in (0.25, H - 0.25):
        dz.append(cyl(0.008, 0.07, (-W / 2 + 0.004, D / 2 + 0.01, zz), STEEL, (0, 0, 0), 8))
    prop('casillero', p, [('puerta', dz, (-W / 2 + 0.004, D / 2 + 0.006, 0))])


def bench():
    """Banca de vestidor: tres listones de madera sobre dos marcos en U de tubo con pletina, regatones de
    goma y un travesano bajo en cada marco; el larguero central une los dos travesanos (antes flotaba)."""
    p = []
    for i in range(3):
        p.append(box((1.6, 0.095, 0.035), (0, -0.1 + i * 0.105, 0.45), WOOD, 0.008))
    for x in (-0.65, 0.65):
        p.append(tube([(x, -0.13, 0.014), (x, -0.13, 0.42), (x, 0.13, 0.42), (x, 0.13, 0.014)], 0.016, STEELD, smooth=False))
        p.append(box((0.045, 0.3, 0.012), (x, 0, 0.4275), STEELD, 0.003))
        p.append(cyl(0.013, 0.26, (x, 0, 0.12), STEELD, (90, 0, 0), 8))
        for y in (-0.13, 0.13):
            p.append(cyl(0.02, 0.016, (x, y, 0.008), RUBBER, n=10, bev=0.003))
            for sxx in (-1, 1):
                p.append(cyl(0.006, 0.006, (x + sxx * 0.012, y, 0.4345), STEEL, n=6))
    p.append(cyl(0.013, 1.3, (0, 0, 0.12), STEELD, (0, 90, 0), 8))
    prop('banca', p)


def loft_round(secs, m, side=(1, 0, 0), n=12, power=2.6, caps=(True, True), subd=2, solid=0.0):
    """Superficie continua por secciones redondeadas (superelipse) a lo largo de un camino 3D.
    secs = [(centro, ancho_lateral, alto_normal)]; el eje lateral es 'side' y la normal = side x tangente.
    Lleva Subdivision Surface para que las curvas (empeine, talon, hombros) queden suaves."""
    me = bpy.data.meshes.new('lr')
    bm = bmesh.new()
    S = Vector(side)
    rings = []
    for i, (c, w, h) in enumerate(secs):
        c = Vector(c)
        a = Vector(secs[max(0, i - 1)][0])
        b = Vector(secs[min(len(secs) - 1, i + 1)][0])
        t = (b - a).normalized()
        nn = S.cross(t).normalized()
        ss = t.cross(nn).normalized()
        ring = []
        for k in range(n):
            ang = 2 * pi * k / n
            ca, sa = math.cos(ang), math.sin(ang)
            px = math.copysign(abs(ca) ** (2 / power), ca) * w / 2
            py = math.copysign(abs(sa) ** (2 / power), sa) * h / 2
            ring.append(bm.verts.new(c + ss * px + nn * py))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    if caps[0]:
        bm.faces.new(list(reversed(rings[0])))
    if caps[1]:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'lr')
    if solid > 0:
        md = ob.modifiers.new('Solid', 'SOLIDIFY')
        md.thickness = solid
        md.offset = -1
    if subd > 0:
        md = ob.modifiers.new('Subd', 'SUBSURF')
        md.levels = subd
        md.render_levels = subd
    _setm(ob, m)
    for poly in ob.data.polygons:
        poly.use_smooth = True
    return ob


def boot(x=0.0, rz=0.0):
    """Bota minera de goma con punta de acero: cana, tobillo, talon y empeine en UNA malla continua
    (loft de secciones + Subdivision), suela con taco y planta separada, puntera reforzada y tirador."""
    # camino: baja por la cana, dobla en el tobillo y avanza por el empeine hasta la punta (frente = +Y)
    secs = [((0, -0.05, 0.33), 0.106, 0.128), ((0, -0.05, 0.27), 0.102, 0.122), ((0, -0.049, 0.2), 0.096, 0.116),
            ((0, -0.047, 0.15), 0.094, 0.118), ((0, -0.032, 0.095), 0.1, 0.16), ((0, 0.015, 0.064), 0.104, 0.122),
            ((0, 0.075, 0.056), 0.108, 0.102), ((0, 0.135, 0.05), 0.106, 0.086), ((0, 0.18, 0.045), 0.096, 0.07),
            ((0, 0.208, 0.041), 0.074, 0.054), ((0, 0.222, 0.039), 0.04, 0.032)]
    shell_ = loft_round(secs, RUBBER, caps=(False, True), solid=0.005)
    # puntera de acero pintada: misma forma del empeine, 3 mm mas grande, solo adelante
    toe = loft_round([((0, 0.12, 0.052), 0.114, 0.094), ((0, 0.17, 0.047), 0.104, 0.078), ((0, 0.205, 0.043), 0.082, 0.06),
                      ((0, 0.226, 0.04), 0.046, 0.036)], SODIO, caps=(False, True), subd=2)
    p = [shell_, toe,
         # interior oscuro de la cana (se ve desde arriba)
         cyl(0.044, 0.004, (0, -0.05, 0.3), CARBON, n=14),
         # planta, suela con canto amarillo y taco del talon
         loft_round([((0, -0.1, 0.012), 0.104, 0.024), ((0, -0.03, 0.012), 0.11, 0.024), ((0, 0.08, 0.012), 0.118, 0.024),
                     ((0, 0.19, 0.012), 0.104, 0.024), ((0, 0.236, 0.013), 0.05, 0.022)], SODIO, n=12, power=3.0, subd=1),
         box((0.098, 0.085, 0.022), (0, -0.07, 0.007), RUBBER, 0.006)]
    # tacos de la suela
    for k in range(5):
        p.append(box((0.1, 0.012, 0.006), (0, 0.02 + k * 0.04, 0.0), RUBBER, 0.002))
    # tirador trasero y refuerzo del tobillo
    p.append(tube([(0, -0.112, 0.31), (0, -0.124, 0.335), (0, -0.112, 0.355)], 0.006, RUBBER))
    p.append(torus(0.053, 0.007, (0, -0.05, 0.332), RUBBER, (0, 0, 0), 360, 16))
    p[-1].scale = (1.0, 1.21, 1.0)
    for q in p:
        q.location = Matrix.Rotation(rz, 4, 'Z') @ q.location + Vector((x, 0, 0))
        q.rotation_euler.z += rz
    return p


def boots():
    a = boot(-0.068, radians(-3))
    b = boot(0.075, radians(8))
    prop('botas', a + b)


def gloves():
    """Guantes de faena de cuero descarne naranjo (referencia: guante minero de cuero con palma reforzada):
    mano acolchada, cuatro dedos tubulares de largo real con la punta redonda y leve curva, pulgar abierto,
    refuerzo de cuero cafe en nudillos y pulgar, costuras y puno de tela elastica con borde. Apoyados planos
    uno junto al otro (pivote en la base)."""
    GLV = mat('glove', '#D0661E', 0.75)
    PATCH = mat('leather', '#7A5232', 0.7)
    KNIT = mat('knit', '#1E1F20', 0.95)
    out = []
    for ox, rz, side in ((-0.075, 10, -1), (0.08, -16, 1)):
        g = []
        T = 0.026
        z = T / 2 + 0.001
        g.append(loft_round([((0, -0.075, z), 0.088, T * 0.85), ((0, -0.035, z), 0.094, T), ((0, 0.015, z), 0.1, T * 1.02),
                             ((0, 0.05, z - 0.001), 0.096, T * 0.92)], GLV, side=(1, 0, 0), n=16, power=2.4, subd=2))
        for fx, L, ang in ((-0.034, 0.066, -7), (-0.0115, 0.079, -2), (0.0115, 0.075, 2), (0.034, 0.058, 7)):
            a = radians(ang)
            base = Vector((fx * side, 0.042, z))
            dv = Vector((math.sin(a) * side, math.cos(a), 0))
            pts = [base, base + dv * L * 0.55 + Vector((0, 0, 0.0015)), base + dv * L + Vector((0, 0, -0.003))]
            g.append(tube([tuple(q) for q in pts], 0.0108, GLV, res=10))
            g.append(sphere(0.0108, tuple(pts[-1]), GLV, (1, 1, 1), 12, 6))
            # costura del dedo y refuerzo del nudillo
            mid = base + dv * L * 0.5
            g.append(box((0.0016, L * 0.8, 0.0012), (mid.x, mid.y, z + 0.0104), PATCH, 0.0, rot=(0, 0, -ang * side)))
            g.append(box((0.022, 0.016, 0.004), (base.x, base.y + 0.008, z + 0.0115), PATCH, 0.003))
        # pulgar abierto hacia el costado, con su refuerzo
        tb = Vector((0.046 * side, -0.012, z - 0.002))
        td = Vector((0.75 * side, 0.66, 0)).normalized()
        tp = [tb, tb + td * 0.035, tb + td * 0.062 + Vector((0, 0, -0.002))]
        g.append(tube([tuple(q) for q in tp], 0.0122, GLV, res=10))
        g.append(sphere(0.0122, tuple(tp[-1]), GLV, (1, 1, 1), 12, 6))
        g.append(box((0.03, 0.02, 0.004), (tb.x + td.x * 0.02, tb.y + td.y * 0.02, z + 0.0125), PATCH, 0.003, rot=(0, 0, 40 * side)))
        # refuerzo de cuero sobre el dorso y costura perimetral
        g.append(box((0.084, 0.026, 0.004), (0, 0.03, z + T * 0.5), PATCH, 0.004))
        g.append(box((0.0015, 0.1, 0.0012), (0.044 * side, -0.02, z + T * 0.48), PATCH, 0.0))
        # puno elastico con borde de cuero
        g.append(loft_round([((0, -0.07, z), 0.09, T * 0.95), ((0, -0.1, z), 0.094, T * 1.05), ((0, -0.125, z), 0.096, T * 1.08)],
                            KNIT, side=(1, 0, 0), n=16, power=2.2, caps=(False, True), subd=1))
        g.append(loft_round([((0, -0.066, z), 0.092, T * 0.98), ((0, -0.075, z), 0.093, T * 1.0)], PATCH, side=(1, 0, 0), n=16, power=2.2, caps=(False, False), subd=1))
        R = Matrix.Rotation(radians(rz), 4, 'Z')
        for q in g:
            q.location = R @ q.location + Vector((ox, 0, 0))
            q.rotation_euler.z += radians(rz)
        out += g
    prop('guantes', out)


def helmet():
    dome = sphere(0.135, (0, 0, 0.03), PLW, (1.0, 1.18, 0.85), 20, 10)
    cut = box((0.5, 0.5, 0.3), (0, 0, -0.12), PLW, 0)
    boolean_cut(dome, cut)
    ridge = box((0.03, 0.3, 0.02), (0, 0, 0.142), PLW, 0.01)
    brim = cyl(0.165, 0.012, (0, 0.02, 0.035), PLW, n=24, bev=0.005)
    brim.scale = (1.0, 1.25, 1.0)
    lampb = box((0.05, 0.02, 0.04), (0, 0.16, 0.08), CARBON, 0.006)
    lamp = cyl(0.025, 0.035, (0, 0.18, 0.085), CARBON, (90, 0, 0), 12, 0.004)
    lens = cyl(0.019, 0.004, (0, 0.198, 0.085), LEDG, (90, 0, 0), 12)
    prop('casco', [dome, ridge, brim, lampb, lamp, lens])


def jacket():
    """Chaqueta reflectante colgada de la presilla del cuello (pivote = gancho, frente = -Y).
    Cuerpo continuo (loft) con cuello alto, hombros caidos, pecho y faldon. Las mangas nacen DENTRO del
    hombro (la costura queda cubierta: antes se veia el hueco arriba) y terminan en un puno elastico que
    entra en la manga (antes quedaba suelto bajo ella). Cintas reflectantes en torso, tirantes y mangas."""
    body = [((0, 0.0, -0.035), 0.15, 0.085), ((0, 0.0, -0.07), 0.3, 0.11), ((0, 0.0, -0.105), 0.42, 0.13), ((0, 0.0, -0.13), 0.445, 0.14),
            ((0, 0.0, -0.2), 0.45, 0.15), ((0, 0.0, -0.36), 0.44, 0.15), ((0, 0.0, -0.55), 0.42, 0.14),
            ((0, 0.0, -0.66), 0.42, 0.13)]
    p = [loft_round(body, HIVIS, side=(1, 0, 0), n=16, power=2.4, caps=(True, False), subd=2, solid=0.008)]
    p.append(loft_round([((0, 0.0, -0.005), 0.16, 0.09), ((0, 0.0, -0.06), 0.17, 0.1)], HIVIS, n=14, caps=(False, False), subd=1, solid=0.01))
    p.append(tube([(0, 0.035, -0.01), (0, 0.04, 0.012), (0, 0.03, 0.02)], 0.004, CARBON, smooth=False))
    for sx in (-1, 1):
        # la manga nace DENTRO del cuerpo, bajo la linea del hombro: la tapa queda oculta y no sobresale
        sl = [((sx * 0.13, 0.0, -0.115), 0.1, 0.11), ((sx * 0.19, 0.0, -0.135), 0.122, 0.13), ((sx * 0.232, -0.005, -0.21), 0.115, 0.122),
              ((sx * 0.245, -0.02, -0.38), 0.1, 0.105), ((sx * 0.235, -0.04, -0.55), 0.09, 0.095),
              ((sx * 0.218, -0.05, -0.625), 0.086, 0.09)]
        p.append(loft_round(sl, HIVIS, side=(0, 1, 0), n=12, power=2.2, caps=(True, False), subd=2))
        # puno: nace dentro de la manga y asoma 3 cm
        p.append(loft_round([((sx * 0.22, -0.049, -0.6), 0.08, 0.084), ((sx * 0.214, -0.052, -0.635), 0.082, 0.086),
                             ((sx * 0.21, -0.054, -0.655), 0.078, 0.082)], CARBON, side=(0, 1, 0), n=12, caps=(False, True), subd=1))
        p.append(loft_round([((sx * 0.24, -0.028, -0.45), 0.106, 0.108), ((sx * 0.238, -0.033, -0.49), 0.103, 0.105)], REFL, side=(0, 1, 0), n=12, caps=(False, False), subd=1))
        p.append(tube([(sx * 0.1, -0.066, -0.5), (sx * 0.1, -0.068, -0.25), (sx * 0.1, -0.062, -0.12), (sx * 0.105, -0.03, -0.085), (sx * 0.105, 0.03, -0.085)],
                      0.006, REFL, smooth=True))
        p[-1].scale = (3.0, 1.0, 1.0)
        p[-1].location.x = sx * 0.1 * (1 - 3.0)
        p.append(box((0.11, 0.012, 0.09), (sx * 0.12, -0.064, -0.5), HIVIS, 0.006))
        p.append(box((0.115, 0.016, 0.03), (sx * 0.12, -0.067, -0.45), HIVIS, 0.006))
    for z in (-0.4, -0.52):
        p.append(loft_round([((0, 0.0, z + 0.02), 0.452, 0.16), ((0, 0.0, z - 0.02), 0.448, 0.158)], REFL, n=16, power=2.4, caps=(False, False), subd=1))
    p.append(box((0.012, 0.01, 0.6), (0, -0.07, -0.37), CARBON, 0.003))
    prop('chaqueta', p)


def epp_sign():
    p = [box((0.42, 0.012, 0.56), (0, 0, 0.28), PLW, 0.004)]
    prop('letrero', p)


# ------------------------------------------------------------------ SALA B: comedor
def table_metal():
    L, Wd, H = 1.8, 0.8, 0.75
    p = [box((L, Wd, 0.035), (0, 0, H - 0.018), STEEL, 0.01),
         box((L - 0.08, 0.02, 0.07), (0, Wd / 2 - 0.05, H - 0.07), STEELD, 0.003),
         box((L - 0.08, 0.02, 0.07), (0, -Wd / 2 + 0.05, H - 0.07), STEELD, 0.003)]
    for x in (-L / 2 + 0.06, L / 2 - 0.06):
        for y in (-Wd / 2 + 0.06, Wd / 2 - 0.06):
            p.append(box((0.04, 0.04, H - 0.04), (x, y, (H - 0.04) / 2), STEELD, 0.006))
            p.append(cyl(0.025, 0.012, (x, y, 0.006), RUBBER, n=10))
        p.append(box((0.03, Wd - 0.12, 0.03), (x, 0, 0.15), STEELD, 0.005))
    prop('mesa_comedor', p)


def chair_a(col=PLB):
    """Silla de comedor de tubo: el asiento se apoya SOBRE el bastidor (tubos bajo sus cantos, no por fuera)
    y las patas traseras siguen hacia arriba como parantes del respaldo. El respaldo va ENTRE los parantes,
    con la misma inclinacion hacia atras y apernado a ellos con platinas."""
    X = 0.185                       # eje de los tubos (bajo el canto del asiento de 0,42)
    lean = radians(7)               # respaldo y parantes inclinados hacia atras (-Y = espalda)
    yb, zb = -0.17, 0.44            # pie del parante sobre el bastidor
    top = 0.9
    yt = yb - math.tan(lean) * (top - zb)
    p = [box((0.42, 0.4, 0.028), (0, 0.02, 0.458), col, 0.012, segs=3)]
    for x in (-X, X):
        # pata delantera + larguero bajo el asiento + pata trasera, en un solo tubo
        p.append(tube([(x, 0.2, 0.0), (x, 0.18, 0.43), (x, yb, 0.43), (x, yb - 0.03, 0.0)], 0.011, STEEL, smooth=False))
        p.append(tube([(x, yb, 0.43), (x, yt, top)], 0.011, STEEL, smooth=False))
        p.append(cyl(0.013, 0.015, (x, yt, top + 0.006), RUBBER, n=10))           # tapon del parante
        for zz in (0.0, ):
            p.append(cyl(0.014, 0.012, (x, 0.2, 0.006), RUBBER, n=10))
            p.append(cyl(0.014, 0.012, (x, yb - 0.03, 0.006), RUBBER, n=10))
    # travesano delantero bajo el asiento
    p.append(tube([(-X, 0.18, 0.43), (X, 0.18, 0.43)], 0.009, STEEL, smooth=False))
    # respaldo entre los parantes (mismo angulo), con platinas apernadas
    zc = 0.75
    yc = yb - math.tan(lean) * (zc - zb)
    p.append(box((2 * X - 0.026, 0.024, 0.24), (0, yc, zc), col, 0.01, rot=(math.degrees(lean), 0, 0), segs=3))
    for x in (-X, X):
        for dz in (-0.07, 0.07):
            zz = zc + dz
            yy = yb - math.tan(lean) * (zz - zb)
            p.append(box((0.03, 0.02, 0.03), (x - math.copysign(0.012, x), yy - 0.004, zz), STEEL, 0.004, rot=(math.degrees(lean), 0, 0)))
    prop('silla_a', p)


def chair_b():
    p = [box((0.42, 0.38, 0.02), (0, 0.0, 0.46), CARBON, 0.008),
         box((0.4, 0.02, 0.16), (0, -0.2, 0.78), CARBON, 0.006)]
    for x in (-0.2, 0.2):
        p.append(tube([(x, -0.21, 0.88), (x, -0.21, 0.46), (x, 0.2, 0.0)], 0.01, STEELD, smooth=False))
        p.append(tube([(x, -0.21, 0.0), (x, 0.17, 0.45)], 0.01, STEELD, smooth=False))
    prop('silla_plegable', p)


def chair_c():
    p = [cyl(0.19, 0.06, (0, 0, 0.47), CARBON, n=20, bev=0.02),
         box((0.34, 0.04, 0.2), (0, -0.2, 0.78), CARBON, 0.02, segs=3),
         tube([(0, -0.2, 0.68), (0, -0.2, 0.5), (0, -0.08, 0.46)], 0.014, STEEL),
         cyl(0.025, 0.32, (0, 0, 0.28), STEEL, n=10)]
    for i in range(5):
        a = radians(i * 72)
        p.append(box((0.03, 0.27, 0.025), (math.sin(a) * 0.13, math.cos(a) * 0.13, 0.08), STEELD, 0.008, rot=(0, 0, -math.degrees(a))))
        p.append(cyl(0.022, 0.04, (math.sin(a) * 0.26, math.cos(a) * 0.26, 0.025), RUBBER, (90, 0, -math.degrees(a)), 10))
    prop('silla_taller', p)


def thermos():
    p = [cyl(0.045, 0.27, (0, 0, 0.135), STEEL, n=16, bev=0.008),
         cyl(0.047, 0.08, (0, 0, 0.29), ALERTA, n=16, bev=0.01),
         box((0.015, 0.03, 0.15), (0.052, 0, 0.15), CARBON, 0.006)]
    prop('termo', p)


def mug():
    c = cyl(0.04, 0.095, (0, 0, 0.0475), PLW, n=18, cap=False)
    bm = bmesh.new()
    bm.from_mesh(c.data)
    bot = [v for v in bm.verts if v.co.z < 0]
    bmesh.ops.contextual_create(bm, geom=[e for e in bm.edges if all(v.co.z < 0 for v in e.verts)])
    bm.to_mesh(c.data)
    bm.free()
    md = c.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.005
    p = [c, torus(0.025, 0.006, (0.045, 0, 0.05), PLW, (90, 0, 0), 200, 16),
         cyl(0.036, 0.004, (0, 0, 0.07), FOOD, n=16)]
    prop('taza', p)


def lunchbox():
    p = [box((0.22, 0.15, 0.07), (0, 0, 0.035), PLB, 0.015, segs=3),
         box((0.225, 0.155, 0.025), (0, 0, 0.08), PLW, 0.01, segs=2),
         box((0.08, 0.02, 0.02), (0, 0.08, 0.075), CARBON, 0.006)]
    prop('lonchera', p)


def wrapper():
    s = sphere(0.05, (0, 0, 0.02), ALERTA, (1.2, 0.7, 0.25), 8, 5)      # apoyado sobre la mesa, no hundido
    md = s.modifiers.new('Displace', 'DISPLACE')
    tx = bpy.data.textures.new('arr', 'CLOUDS')
    tx.noise_scale = 0.02
    md.texture = tx
    md.strength = 0.015
    prop('envoltorio', [s])


def notebook():
    # tapa de abajo, bloque de hojas (se ve por los cantos) y tapa de arriba: sin caras coplanares
    # (antes hojas y tapa terminaban a la misma altura y la textura "temblaba" al moverse)
    p = [box((0.21, 0.29, 0.0025), (0, 0, 0.00125), PLR, 0.0008),
         box((0.198, 0.278, 0.0075), (0.004, 0, 0.006), PAPER, 0.0008),
         box((0.21, 0.29, 0.0025), (0, 0, 0.011), PLR, 0.0008)]
    ring = torus(0.006, 0.0012, (-0.105, -0.13, 0.008), STEEL, (90, 0, 0), 360, 10)
    p.append(array(ring, 12, (0, 0, -0.024)))
    prop('libreta', p)


def counter():
    L, D, H = 2.4, 0.6, 0.9
    p = [box((L, D - 0.05, H - 0.1), (0, -0.025, (H - 0.1) / 2 + 0.1), PLW, 0.006),
         box((L, D - 0.12, 0.1), (0, -0.06, 0.05), CARBON, 0.003),
         box((L + 0.02, D + 0.02, 0.035), (0, 0, H - 0.017), STEEL, 0.006)]
    for i in range(4):
        x = -L / 2 + 0.3 + i * 0.6
        p.append(box((0.58, 0.02, 0.72), (x, D / 2 - 0.04, 0.48), PLW, 0.006))
        p.append(box((0.14, 0.03, 0.016), (x, D / 2 - 0.02, 0.78), STEELD, 0.006))
    # lavaplatos: batea de acero (Solidify) bajo una cubierta perforada con Boolean
    # (el hueco se corta tambien en el mueble: antes su tapa tapaba la batea y se veia un rectangulo plano)
    sink_x, sink_y = 0.6, 0.04
    BW, BD, BH = 0.48, 0.36, 0.2
    for part in (p[0], p[2]):
        boolean_cut(part, box((BW + 0.02, BD + 0.02, 0.5), (sink_x, sink_y, H), STEEL, 0))
    p.append(shell((BW, BD, BH), (sink_x, sink_y, H - BH / 2 + 0.004), STEEL, 0.004, 0.025))
    p.append(cyl(0.035, 0.004, (sink_x, sink_y, H - BH + 0.006), STEELD, n=16))            # desague
    p.append(cyl(0.02, 0.005, (sink_x, sink_y, H - BH + 0.007), CARBON, n=12))
    # grifo: base sobre la cubierta, despegado del muro, y cuello de cisne que cae sobre la batea
    fy = sink_y - BD / 2 - 0.05
    p.append(tube([(sink_x, fy, H), (sink_x, fy, H + 0.3), (sink_x, fy + 0.1, H + 0.33), (sink_x, fy + 0.17, H + 0.24)], 0.012, STEEL))
    p.append(cyl(0.025, 0.04, (sink_x, fy, H + 0.02), STEEL, n=12))
    p.append(cyl(0.012, 0.05, (sink_x + 0.08, fy, H + 0.03), STEEL, (0, 0, 0), 8))
    prop('meson', p)


def microwave():
    p = [box((0.5, 0.36, 0.3), (0, 0, 0.15), PLW, 0.01),
         box((0.34, 0.012, 0.22), (-0.06, 0.18, 0.15), GLASS, 0.01),
         box((0.36, 0.008, 0.24), (-0.06, 0.177, 0.15), CARBON, 0.004),
         box((0.1, 0.012, 0.25), (0.18, 0.182, 0.15), CARBON, 0.004),
         box((0.07, 0.006, 0.025), (0.18, 0.19, 0.24), SCREEN, 0.002),
         box((0.02, 0.03, 0.18), (0.11, 0.2, 0.15), STEELD, 0.006)]
    for i in range(6):
        p.append(cyl(0.008, 0.006, (0.165 + (i % 2) * 0.03, 0.19, 0.19 - (i // 2) * 0.03), STEEL, (90, 0, 0), 8))
    for x in (-0.2, 0.2):
        for y in (-0.14, 0.14):
            p.append(cyl(0.015, 0.01, (x, y, -0.003), RUBBER, n=8))
    prop('microondas', p)


def fridge():
    """Refrigerador de dos puertas: compartimientos huecos con forro, repisas de vidrio, cajon de verduras,
    luz interior, burletes y bandejas en las puertas; adentro las viandas del turno C."""
    W, D, H = 0.7, 0.68, 1.8
    LINER = mat('fridge_liner', '#E9EEF0', 0.35)
    SHELF = mat('fridge_glass', '#CFE3E8', 0.05, 0.0, 0.0, 0.35)
    fy = D / 2 - 0.04                       # plano del frente del cuerpo
    dep = D - 0.04
    p = [open_box((W, dep, 1.1), (0, fy - dep / 2, 0.12 + 0.55), PLW, 0.045, 0.012),        # compartimiento bajo
         open_box((W, dep, 0.56), (0, fy - dep / 2, 1.22 + 0.28), PLW, 0.045, 0.012),       # congelador
         open_box((W - 0.09, dep - 0.05, 1.01), (0, fy - dep / 2 + 0.003, 0.67), LINER, 0.004, 0.01),
         open_box((W - 0.09, dep - 0.05, 0.47), (0, fy - dep / 2 + 0.003, 1.5), LINER, 0.004, 0.01),
         box((W, dep, 0.12), (0, fy - dep / 2, 0.06), PLW, 0.012),                          # base
         box((W - 0.06, 0.03, 0.08), (0, D / 2 - 0.03, 0.05), CARBON, 0.004)]
    vent = box((0.5, 0.01, 0.006), (0, D / 2 - 0.012, 0.03), STEELD, 0.002)
    p.append(array(vent, 5, (0, 0, 0.013)))
    # repisas de vidrio con canto, cajon de verduras y luz
    for z in (0.52, 0.8, 1.02):
        p.append(box((W - 0.1, dep - 0.1, 0.008), (0, fy - dep / 2 - 0.02, z), SHELF, 0.002))
        p.append(box((W - 0.1, 0.012, 0.018), (0, fy - 0.07, z), STEELD, 0.002))
    p.append(shell((W - 0.12, dep - 0.12, 0.2), (0, fy - dep / 2 - 0.02, 0.27), SHELF, 0.004, 0.01))
    p.append(box((0.12, 0.03, 0.02), (0, fy - dep / 2 + 0.02, 1.15), LIGHTW, 0.004))
    p.append(box((W - 0.1, dep - 0.1, 0.006), (0, fy - dep / 2 - 0.02, 1.48), STEEL, 0.002))   # rejilla del congelador
    # viandas rotuladas, una botella y un tarro
    for i, (x, z, c) in enumerate(((-0.17, 0.528, PLR), (0.0, 0.528, PLB), (0.16, 0.528, PLW), (-0.12, 0.808, PLB), (0.12, 0.808, PLR))):
        p.append(box((0.14, 0.11, 0.07), (x, fy - 0.3, z + 0.035), c, 0.012))
        p.append(box((0.08, 0.002, 0.025), (x, fy - 0.244, z + 0.04), PAPER, 0.0))
    p.append(cyl(0.035, 0.24, (0.2, fy - 0.35, 1.028 + 0.12), WATER, n=14, bev=0.01))
    p.append(cyl(0.045, 0.1, (-0.15, fy - 0.3, 1.028 + 0.05), GLASS, n=14, bev=0.008))
    p.append(box((0.22, 0.14, 0.1), (-0.08, fy - 0.3, 1.49 + 0.05), FOOD, 0.03))              # pan congelado
    p.append(box((0.18, 0.1, 0.05), (0.15, fy - 0.3, 1.49 + 0.025), PLW, 0.01))               # cubetera
    # puertas: panel exterior, burlete y bandejas por dentro
    def door(z0, h, handle_z, handle_h):
        d = [box((W - 0.01, 0.05, h), (0, D / 2 - 0.02, z0 + h / 2), PLW, 0.02),
             box((0.03, 0.04, handle_h), (-W / 2 + 0.06, D / 2 + 0.03, handle_z), STEELD, 0.01),
             open_box((W - 0.07, 0.012, h - 0.06), (0, D / 2 - 0.05, z0 + h / 2), RUBBER, 0.012, 0.004)]
        return d
    up = door(1.22, 0.56, 1.5, 0.4)
    lo = door(0.1, 1.12, 0.95, 0.5)
    lo.append(box((0.06, 0.006, 0.03), (W / 2 - 0.08, D / 2 + 0.006, 1.15), LEDG, 0.002))
    for z in (0.32, 0.62, 0.92):
        lo.append(shell((W - 0.16, 0.07, 0.07), (0, D / 2 - 0.1, z), LINER, 0.004, 0.008))
    lo.append(cyl(0.03, 0.2, (0.18, D / 2 - 0.1, 0.62 + 0.1), WATER, n=12, bev=0.008))
    up.append(shell((W - 0.16, 0.06, 0.05), (0, D / 2 - 0.09, 1.38), LINER, 0.004, 0.008))
    hinge_x = W / 2 - 0.005
    prop('refrigerador', p, [('puerta_alta', up, (hinge_x, D / 2 - 0.02, 0)),
                             ('puerta_baja', lo, (hinge_x, D / 2 - 0.02, 0))])


def kettle():
    p = [cyl(0.085, 0.2, (0, 0, 0.11), STEEL, n=18, bev=0.02, r2=0.07),
         cyl(0.09, 0.02, (0, 0, 0.01), CARBON, n=18),
         tube([(-0.06, 0, 0.17), (-0.13, 0, 0.2), (-0.12, 0, 0.06), (-0.075, 0, 0.05)], 0.012, CARBON),
         cyl(0.014, 0.1, (0.09, 0, 0.13), STEEL, (0, 55, 0), 10, r2=0.008),
         cyl(0.03, 0.02, (0, 0, 0.22), CARBON, n=12)]
    prop('hervidor', p)


def dispenser():
    """Dispensador de agua de pie (como los de oficina de faena): mueble blanco esmaltado con cantos
    redondos, nicho oscuro con llaves azul (fria) y roja (caliente) con palanca, bandeja de goteo con rejilla,
    rejillas de ventilacion, placa impresa y bidon de 20 L con anillos, etiqueta y cuello en el asiento.
    Frente = +Y."""
    LB = mat('labels', '#FFFFFF', 0.55)
    p = [box((0.32, 0.32, 0.93), (0, 0, 0.475), PLW, 0.03, segs=3),
         box((0.3, 0.3, 0.02), (0, 0, 0.012), CARBON, 0.004),
         box((0.24, 0.05, 0.3), (0, 0.143, 0.55), CARBON, 0.02),                      # nicho
         box((0.2, 0.06, 0.012), (0, 0.17, 0.43), STEELD, 0.004),                      # bandeja
         print_quad(0.22, 0.11, (0, 0.1615, 0.8), '+y', LB, LBL('dispenser'))]
    for k in range(6):
        p.append(box((0.18, 0.004, 0.003), (0, 0.18, 0.426), STEEL, 0.0))
        p[-1].location.y = 0.15 + k * 0.008
    for sx, col in ((-1, PLB), (1, ALERTA)):
        x = sx * 0.055
        p += [cyl(0.016, 0.03, (x, 0.165, 0.62), col, (90, 0, 0), 14, 0.004),
              cyl(0.008, 0.035, (x, 0.18, 0.6), STEEL, n=10),
              box((0.012, 0.03, 0.045), (x, 0.19, 0.655), col, 0.004, rot=(-20, 0, 0))]
    for k in range(8):
        p.append(box((0.004, 0.2, 0.012), (0.1605, 0.0, 0.2 + k * 0.03), STEELD, 0.0))
        p.append(box((0.004, 0.2, 0.012), (-0.1605, 0.0, 0.2 + k * 0.03), STEELD, 0.0))
    # asiento y bidon
    p += [cyl(0.11, 0.03, (0, 0, 0.955), PLW, n=24, bev=0.008),
          cyl(0.03, 0.05, (0, 0, 0.985), PLB, n=14),
          cyl(0.04, 0.05, (0, 0, 1.01), WATER, n=14)]
    jug = [((0, 0, 1.04), 0.09), ((0, 0, 1.08), 0.13), ((0, 0, 1.13), 0.135), ((0, 0, 1.35), 0.135), ((0, 0, 1.4), 0.12), ((0, 0, 1.43), 0.08)]
    p.append(loft_round([(c, r * 2, r * 2) for c, r in jug], WATER, side=(1, 0, 0), n=24, power=2.0, subd=1))
    for z in (1.17, 1.21, 1.33):
        p.append(torus(0.136, 0.004, (0, 0, z), WATER, (0, 0, 0), 360, 28))
    p.append(print_arc(0.1375, 30, 150, 1.23, 1.31, LB, LBL('jug'), 16))
    prop('dispensador', p)


def bin_pedal():
    p = [cyl(0.15, 0.45, (0, 0, 0.225), STEELD, n=20, bev=0.01),
         cyl(0.155, 0.04, (0, 0, 0.47), STEELD, n=20, bev=0.015),
         box((0.08, 0.06, 0.015), (0, 0.17, 0.02), CARBON, 0.004)]
    prop('basurero', p)


# ------------------------------------------------------------------ SALA C: control y comunicaciones
def console_desk():
    """Escritorio de la consola: cubierta con canto, pedestal con tres cajones que se abren (piezas
    'cajon_0..2', deslizan hacia +Y), panel de privacidad, pata de chapa, teclado de verdad (teclas en filas,
    barra espaciadora, cable), mouse con su alfombrilla y pasacables. Frente = +Y; pivote en el piso."""
    L, D, H = 2.4, 0.8, 0.76
    PX = L / 2 - 0.27                 # centro del pedestal
    PW = 0.48
    p = [box((L, D, 0.04), (0, 0, H - 0.02), CARBON, 0.012),
         box((L + 0.01, 0.012, 0.042), (0, D / 2 + 0.002, H - 0.021), STEELD, 0.004),
         box((0.04, D - 0.1, H - 0.04), (-L / 2 + 0.05, 0, (H - 0.04) / 2), STEELD, 0.005),
         box((0.12, D - 0.04, 0.03), (-L / 2 + 0.05, 0, 0.015), STEELD, 0.006),
         box((L - 0.6, 0.02, 0.4), (-0.25, -D / 2 + 0.03, H - 0.25), STEELD, 0.003),
         cyl(0.03, 0.02, (-0.75, -D / 2 + 0.08, H - 0.005), RUBBER, n=14)]
    # pedestal hueco (laterales, fondo, base, separadores) para que los cajones salgan de verdad
    ph = H - 0.04
    for sx in (-1, 1):
        p.append(box((0.018, D - 0.06, ph), (PX + sx * (PW / 2 - 0.009), -0.01, ph / 2), FRIO, 0.004))
    p += [box((PW, 0.018, ph), (PX, -D / 2 + 0.03, ph / 2), FRIO, 0.004),
          box((PW, D - 0.06, 0.06), (PX, -0.01, 0.03), FRIO, 0.004)]
    for k in range(4):
        p.append(box((PW - 0.03, 0.02, 0.012), (PX, D / 2 - 0.05, 0.065 + k * 0.215), FRIO, 0.002))
    drawers = []
    for i in range(3):
        z0 = 0.075 + i * 0.215
        dr = [box((PW - 0.01, 0.02, 0.2), (PX, D / 2 - 0.03, z0 + 0.1), FRIO, 0.005),
              box((0.14, 0.03, 0.018), (PX, D / 2 - 0.005, z0 + 0.14), STEEL, 0.006),
              box((0.06, 0.004, 0.025), (PX, D / 2 - 0.019, z0 + 0.06), PAPER, 0.001),
              # (23-11) el cuerpo del cajon llega hasta el frente (antes quedaba 7 cm detras y el frente flotaba)
              shell((PW - 0.05, 0.68, 0.16), (PX, D / 2 - 0.04 - 0.34, z0 + 0.09), STEELD, 0.006, 0.006, True)]
        drawers.append(dr)
    # teclado: base, teclas en filas (Array), barra espaciadora y cable al pasacables
    kb = box((0.44, 0.15, 0.022), (-0.3, 0.2, H + 0.011), CARBON, 0.006)
    p.append(kb)
    KEY = mat('key', '#2F3133', 0.55)
    for r, n in enumerate((14, 14, 13, 12)):
        k0 = box((0.024, 0.024, 0.01), (-0.3 - (n - 1) * 0.0145, 0.25 - r * 0.028, H + 0.026), KEY, 0.003)
        p.append(array(k0, n, (0.029, 0, 0)))
    p += [box((0.16, 0.024, 0.01), (-0.3, 0.138, H + 0.026), KEY, 0.003),
          box((0.08, 0.002, 0.004), (-0.43, 0.27, H + 0.023), mat('kb_led', '#7CC4FF', 0.3, 0.0, 2.0), 0.0),
          tube([(-0.3, 0.125, H + 0.011), (-0.3, 0.04, H + 0.005), (-0.6, -0.2, H + 0.003), (-0.75, -D / 2 + 0.08, H + 0.003)], 0.003, RUBBER)]
    # mouse y alfombrilla
    p += [box((0.22, 0.18, 0.003), (0.06, 0.2, H + 0.0015), RUBBER, 0.004),
          sphere(0.032, (0.06, 0.2, H + 0.012), CARBON, (0.95, 1.6, 0.55), 14, 8),
          box((0.002, 0.03, 0.002), (0.06, 0.225, H + 0.03), STEELD, 0.0)]
    prop('consola', p, [('cajon_%d' % i, drawers[i], (PX, D / 2 - 0.03, 0)) for i in range(3)])


def monitor_rugged():
    """Monitor industrial: carcasa con bisel redondeado y marco interior, pantalla, logo, botonera con LED
    de encendido, rejilla trasera, brazo VESA, base pesada y asas de proteccion. Frente = +Y."""
    p = [box((0.56, 0.055, 0.38), (0, 0, 0.27), CARBON, 0.02, segs=3),
         box((0.5, 0.008, 0.32), (0, 0.026, 0.275), STEELD, 0.006),
         box((0.48, 0.008, 0.3), (0, 0.027, 0.275), CARBON, 0.002),
         print_quad(0.48, 0.3, (0, 0.0315, 0.275), '+y', SCREEN, (0, 0, 1, 1)),        # pantalla con UV: muestra su imagen
         box((0.04, 0.003, 0.008), (0, 0.0285, 0.098), STEEL, 0.0),
         cyl(0.004, 0.004, (0.24, 0.0285, 0.098), LEDG, (90, 0, 0), 8)]
    for k in range(4):
        p.append(box((0.012, 0.004, 0.007), (0.15 + k * 0.02, 0.0285, 0.098), STEELD, 0.001))
    for k in range(6):
        p.append(box((0.3, 0.004, 0.006), (0, -0.029, 0.33 + k * 0.016), STEELD, 0.0))
    p += [box((0.1, 0.05, 0.1), (0, -0.045, 0.27), STEELD, 0.01),
          box((0.06, 0.05, 0.2), (0, -0.07, 0.13), STEELD, 0.01),
          box((0.28, 0.2, 0.02), (0, -0.04, 0.01), STEELD, 0.008),
          cyl(0.02, 0.02, (0, -0.07, 0.03), STEEL, n=12)]
    for x in (-0.3, 0.3):
        p.append(tube([(x * 0.93, 0.0, 0.43), (x * 1.05, 0.0, 0.43), (x * 1.05, 0.0, 0.11), (x * 0.93, 0, 0.11)], 0.01, STEELD, smooth=False))
    prop('monitor', p)


def radio():
    p = [box((0.32, 0.24, 0.12), (0, 0, 0.06), CARBON, 0.012),
         box((0.1, 0.006, 0.04), (-0.06, 0.122, 0.08), SCREEN, 0.002),
         box((0.08, 0.006, 0.05), (0.08, 0.121, 0.06), STEELD, 0.002),
         cyl(0.006, 0.25, (0.13, -0.08, 0.24), STEELD, n=8)]
    for i in range(3):
        p.append(cyl(0.012, 0.018, (0.03 + i * 0.03, 0.13, 0.04), STEEL, (90, 0, 0), 12))
    # microfono de mano con cable en espiral
    p.append(box((0.05, 0.035, 0.09), (0.25, 0.05, 0.02), CARBON, 0.012, rot=(90, 0, 20)))
    coil = []
    for i in range(60):
        a = i * 0.7
        f = i / 59
        coil.append((-0.1 + f * 0.33 + math.cos(a) * 0.008, 0.12 + math.sin(a) * 0.008, 0.07 - f * 0.06 + math.sin(f * pi) * 0.05))
    p.append(tube(coil, 0.0025, CARBON))
    prop('radio', p)


def power_panel():
    """Tablero electrico de faena: gabinete metalico abierto por delante, placa de montaje galvanizada,
    tres rieles DIN con automaticos (palanca negra), automatico general con manilla roja, canaletas de
    cables y rotulos. Uno de los automaticos tiene cinta amarilla. Puerta con burlete y bolsillo de planos."""
    W, H, D = 0.6, 0.9, 0.22
    DUCT = mat('duct_gray', '#8E918F', 0.6)
    p = [open_box((W, D, H), (0, 0, H / 2), FRIO, 0.012, 0.006),
         box((W - 0.06, 0.006, H - 0.06), (0, -D / 2 + 0.02, H / 2), GALV, 0.002)]             # placa de montaje
    by = -D / 2 + 0.023
    rows = (0.64, 0.42, 0.2)
    for r, z in enumerate(rows):
        p.append(box((W - 0.12, 0.008, 0.035), (0, by + 0.004, z), STEEL, 0.001))           # riel DIN
        p.append(box((W - 0.1, 0.05, 0.05), (0, by + 0.025, z + 0.1), DUCT, 0.004))         # canaleta
        n = 12 if r else 9
        for i in range(n):
            x = -0.235 + i * 0.0185 * (12 / n if r else 1.0) * (1.0 if r else 1.0)
            x = -0.235 + i * 0.0395 if n == 12 else -0.235 + i * 0.0395
            if r == 0 and i >= 9:
                continue
            p.append(box((0.017, 0.065, 0.085), (x, by + 0.04, z), PLW, 0.002))              # cuerpo del automatico
            p.append(box((0.006, 0.014, 0.02), (x, by + 0.08, z + 0.012), CARBON, 0.001))     # palanca arriba
            p.append(box((0.014, 0.002, 0.01), (x, by + 0.074, z - 0.03), PAPER, 0.0))        # rotulo
    # automatico general (manilla roja) y la cinta de G7
    p.append(box((0.07, 0.08, 0.13), (0.2, by + 0.045, 0.64), CARBON, 0.004))
    p.append(box((0.018, 0.04, 0.06), (0.2, by + 0.1, 0.65), ALERTA, 0.004))
    p.append(box((0.022, 0.07, 0.03), (-0.235 + 4 * 0.0395, by + 0.045, 0.42), SODIO, 0.002))
    p.append(box((0.3, 0.003, 0.03), (-0.08, by + 0.004, 0.83), PAPER, 0.001))                 # rotulo superior
    for x in (-0.18, -0.06, 0.06, 0.18):                                                       # cables que bajan
        p.append(cyl(0.006, 0.12, (x, by + 0.03, 0.05), CARBON, n=8))
    dr = [box((W - 0.004, 0.02, H - 0.004), (0, D / 2 + 0.01, H / 2), FRIO, 0.006),
          open_box((W - 0.05, 0.008, H - 0.05), (0, D / 2 - 0.004, H / 2), RUBBER, 0.01, 0.003),
          box((0.03, 0.02, 0.1), (W / 2 - 0.06, D / 2 + 0.03, H / 2), STEEL, 0.006),
          box((0.18, 0.004, 0.16), (0, D / 2 + 0.022, H - 0.18), SODIO, 0.002),
          shell((0.26, 0.03, 0.2), (0, D / 2 - 0.012, 0.32), PLW, 0.003, 0.004),                # bolsillo de planos
          box((0.22, 0.004, 0.18), (0, D / 2 - 0.012, 0.37), PAPER, 0.001)]
    prop('tablero_energia', p, [('puerta', dr, (-W / 2 + 0.002, D / 2 + 0.01, 0))])


def vent_board():
    W, H = 0.9, 0.6
    p = [box((W, 0.14, H), (0, 0, H / 2), FRIO, 0.01),
         box((W - 0.06, 0.006, H - 0.06), (0, 0.072, H / 2), CARBON, 0.004)]
    for i in range(3):
        x = -0.28 + i * 0.28
        p.append(cyl(0.075, 0.03, (x, 0.08, 0.38), STEEL, (90, 0, 0), 20, 0.008))
        p.append(cyl(0.064, 0.005, (x, 0.097, 0.38), PAPER, (90, 0, 0), 20))
        p.append(box((0.004, 0.003, 0.05), (x + 0.01, 0.1, 0.39), ALERTA, 0, rot=(0, 30 - i * 25, 0)))
        p.append(box((0.03, 0.04, 0.05), (x, 0.09, 0.14), STEELD, 0.006))
        p.append(cyl(0.012, 0.012, (x + 0.06, 0.08, 0.14), LEDG if i != 1 else LAMPR, (90, 0, 0), 10))
    prop('tablero_ventilacion', p)


def map_board():
    p = [box((1.6, 0.03, 1.0), (0, 0, 0.5), WOOD, 0.008),
         box((1.52, 0.012, 0.92), (0, 0.016, 0.5), PAPER, 0.002)]
    for x in (-0.785, 0.785):        # perfiles fuera del papel (antes compartian el canto y parpadeaban)
        p.append(box((0.03, 0.04, 1.04), (x, 0.01, 0.5), STEELD, 0.006))
    prop('mapa_papel', p)


def wall_screen():
    p = [box((1.25, 0.07, 0.75), (0, 0, 0.375), CARBON, 0.02),
         box((1.17, 0.01, 0.67), (0, 0.036, 0.375), SCREEN, 0.003),
         box((0.3, 0.04, 0.15), (0, -0.05, 0.4), STEELD, 0.01)]
    prop('pantalla_mapa', p)


# ------------------------------------------------------------------ SALA D: mantenimiento
def workbench():
    L, D, H = 2.0, 0.75, 0.9
    # (23-11) el faldon frontal ya no cruza el cajon de arriba: va solo donde no hay cajonera
    CW = 0.55
    CX = L / 2 - 0.33
    ax0, ax1 = -L / 2, CX - CW / 2
    p = [box((L, D, 0.05), (0, 0, H - 0.025), WOOD, 0.01),
         box((L - 0.1, D - 0.1, 0.03), (0, 0, 0.18), STEELD, 0.005),
         box((ax1 - ax0, 0.02, 0.1), ((ax0 + ax1) / 2, D / 2 - 0.01, H - 0.08), STEELD, 0.003)]
    for x in (-L / 2 + 0.04, L / 2 - 0.04):
        for y in (-D / 2 + 0.04, D / 2 - 0.04):
            p.append(box((0.05, 0.05, H - 0.05), (x, y, (H - 0.05) / 2), STEELD, 0.008))
    # cajonera hueca (laterales, fondo, piso y techo) para que los cajones salgan de verdad
    cz0, cz1 = 0.22, H - 0.05
    ch = cz1 - cz0
    for sx in (-1, 1):
        p.append(box((0.015, D - 0.06, ch), (CX + sx * (CW / 2 - 0.0075), 0, cz0 + ch / 2), FRIO, 0.003))
    p += [box((CW, 0.015, ch), (CX, -(D - 0.06) / 2 + 0.0075, cz0 + ch / 2), FRIO, 0.003),
          box((CW, D - 0.06, 0.015), (CX, 0, cz0 + 0.0075), FRIO, 0.003)]
    # tornillo de banco
    p += [box((0.18, 0.12, 0.08), (-L / 2 + 0.2, D / 2 - 0.05, H + 0.04), FRIO, 0.01),
          box((0.18, 0.04, 0.1), (-L / 2 + 0.2, D / 2 + 0.03, H + 0.05), FRIO, 0.01),
          cyl(0.01, 0.2, (-L / 2 + 0.2, D / 2 + 0.12, H + 0.04), STEEL, (90, 0, 0), 8),
          cyl(0.006, 0.18, (-L / 2 + 0.2, D / 2 + 0.2, H + 0.04), STEEL, (0, 90, 0), 8)]
    kids = []
    for i in range(3):
        z = H - 0.155 - i * 0.19
        fy = (D - 0.06) / 2 + 0.011            # el frente queda por delante de la cajonera (antes se cruzaban)
        kids.append(('cajon%d' % i, [box((0.53, 0.02, 0.175), (CX, fy, z), FRIO, 0.004),
                                      box((0.2, 0.025, 0.02), (CX, fy + 0.022, z + 0.04), STEEL, 0.006),
                                      shell((0.5, D - 0.1, 0.13), (CX, fy - 0.01 - (D - 0.1) / 2, z - 0.01), STEELD, 0.003, 0.002)],
                     (CX, fy, z)))
    prop('banco_trabajo', p, kids)


def pegboard():
    p = [box((1.5, 0.02, 0.8), (0, 0, 0.4), KRAFT, 0.004)]
    hole = cyl(0.005, 0.03, (-0.7, 0.0, 0.04), CARBON, (90, 0, 0), 6)
    array(hole, 28, (0.052, 0, 0))
    apply_mods(hole)
    array(hole, 15, (0, 0.052, 0))
    p.append(hole)
    # herramientas de distintos tamanos colgadas
    for i, s in enumerate((0.16, 0.21, 0.27)):
        x = -0.6 + i * 0.12
        p.append(box((0.022, 0.008, s), (x, 0.02, 0.45), STEEL, 0.004))
        p.append(torus(0.022, 0.006, (x, 0.02, 0.45 + s / 2 + 0.015), STEEL, (90, 0, 0), 300, 12))
    p += [box((0.03, 0.03, 0.3), (-0.15, 0.025, 0.42), WOOD, 0.008),
          box((0.11, 0.035, 0.035), (-0.15, 0.025, 0.58), STEELD, 0.008),
          cyl(0.012, 0.12, (0.05, 0.025, 0.5), ALERTA, n=8),
          cyl(0.003, 0.1, (0.05, 0.025, 0.39), STEEL, n=6),
          cyl(0.012, 0.12, (0.12, 0.025, 0.5), SODIO, n=8),
          cyl(0.003, 0.08, (0.12, 0.025, 0.4), STEEL, n=6),
          box((0.06, 0.02, 0.18), (0.3, 0.03, 0.45), ALERTA, 0.01, rot=(0, 10, 0)),
          box((0.06, 0.02, 0.18), (0.36, 0.03, 0.45), ALERTA, 0.01, rot=(0, -10, 0)),
          box((0.3, 0.012, 0.13), (0.55, 0.03, 0.42), STEEL, 0.003)]
    prop('panel_herramientas', p)


def bin_container(col=PLB):
    p = [shell((0.4, 0.3, 0.2), (0, 0, 0.1), col, 0.006, 0.01),
         box((0.42, 0.32, 0.015), (0, 0, 0.2), col, 0.004),
         box((0.12, 0.004, 0.06), (0, 0.152, 0.12), PAPER, 0.001)]
    cut = box((0.42, 0.34, 0.016), (0, 0, 0.2), col, 0)
    p[1].modifiers.clear()
    boolean_cut(p[1], box((0.37, 0.27, 0.05), (0, 0, 0.2), col, 0))
    bpy.data.objects.remove(cut)
    prop('contenedor', p)


def charger():
    p = [box((0.6, 0.25, 0.18), (0, 0, 0.09), CARBON, 0.012)]
    for i in range(4):
        x = -0.21 + i * 0.14
        p.append(box((0.1, 0.14, 0.12), (x, 0.0, 0.2), SODIO, 0.012))
        p.append(box((0.06, 0.006, 0.012), (x, 0.126, 0.13), LEDG if i < 3 else LAMPR, 0.002))
    p.append(tube([(0.3, -0.1, 0.05), (0.42, -0.15, 0.02), (0.55, -0.1, 0.0)], 0.007, CARBON))
    prop('cargador', p)


def battery():
    p = [box((0.1, 0.14, 0.12), (0, 0, 0.06), SODIO, 0.012),
         box((0.1, 0.02, 0.03), (0, 0.07, 0.06), CARBON, 0.004),
         cyl(0.008, 0.015, (-0.025, 0, 0.125), COPPER, n=8),
         cyl(0.008, 0.015, (0.025, 0, 0.125), COPPER, n=8)]
    prop('bateria', p)


def rock_tray():
    p = [shell((0.45, 0.3, 0.05), (0, 0, 0.025), WOOD, 0.008, 0.004)]
    import random
    rnd = random.Random(7)
    for i in range(6):
        x = -0.15 + (i % 3) * 0.15
        y = -0.07 + (i // 3) * 0.14
        s = sphere(0.04, (x, y, 0.04), ROCKM if i % 2 else OXIDO, (1.0 + rnd.random() * 0.4, 0.8, 0.6), 7, 5)
        md = s.modifiers.new('Displace', 'DISPLACE')
        md.strength = 0.012
        tx = bpy.data.textures.new('r%d' % i, 'VORONOI')
        tx.noise_scale = 0.03
        md.texture = tx
        p.append(s)
        p.append(box((0.04, 0.02, 0.002), (x, y - 0.06, 0.052), PAPER, 0))
    prop('muestras', p)


def gear():
    g = cyl(0.08, 0.03, (0, 0, 0.015), STEEL, n=24)
    tooth = box((0.025, 0.02, 0.03), (0.088, 0, 0.015), STEEL, 0.002)
    for i in range(16):
        t2 = tooth.copy()
        t2.data = tooth.data.copy()
        COLL.objects.link(t2)
        a = 2 * pi * i / 16
        t2.location = (math.cos(a) * 0.088, math.sin(a) * 0.088, 0.015)
        t2.rotation_euler.z = a
        t2.data.materials.clear()
        t2.data.materials.append(STEEL)
        g = g
        PART_TMP.append(t2)
    bpy.data.objects.remove(tooth)
    hole = cyl(0.02, 0.1, (0, 0, 0.015), STEEL, n=12)
    boolean_cut(g, hole)
    prop('engranaje', [g] + PART_TMP)
    PART_TMP.clear()


PART_TMP = []


# ------------------------------------------------------------------ cajas (familia modular)
def case_metal():
    p = [box((0.6, 0.4, 0.32), (0, 0, 0.16), STEELD, 0.02),
         box((0.62, 0.42, 0.03), (0, 0, 0.24), STEEL, 0.01)]
    for x in (-0.18, 0.18):
        p.append(box((0.05, 0.02, 0.07), (x, 0.21, 0.24), STEEL, 0.006))
    p.append(tube([(-0.08, 0, 0.32), (-0.07, 0, 0.36), (0.07, 0, 0.36), (0.08, 0, 0.32)], 0.008, CARBON))
    prop('caja_metal', p)


def case_plastic():
    p = [box((0.55, 0.38, 0.22), (0, 0, 0.11), SODIO, 0.03, segs=3),
         box((0.56, 0.39, 0.02), (0, 0, 0.15), CARBON, 0.008)]
    for x in (-0.15, 0.15):
        p.append(box((0.07, 0.03, 0.06), (x, 0.2, 0.15), CARBON, 0.01))
    prop('maleta', p)


def print_quad(w, h, loc, normal, m, uv=(0, 0, 1, 1)):
    """Impreso plano con UV (marcas de carton, etiquetas). 'normal' = eje hacia afuera: '+x','-x','+y','-y','+z'."""
    me = bpy.data.meshes.new('pq')
    bm = bmesh.new()
    u0, v0, u1, v1 = uv
    ax = {'+x': (Vector((0, 1, 0)), Vector((0, 0, 1))), '-x': (Vector((0, -1, 0)), Vector((0, 0, 1))),
          '+y': (Vector((-1, 0, 0)), Vector((0, 0, 1))), '-y': (Vector((1, 0, 0)), Vector((0, 0, 1))),
          '+z': (Vector((1, 0, 0)), Vector((0, 1, 0)))}[normal]
    c = Vector(loc)
    vs = [bm.verts.new(c + ax[0] * (sx * w / 2) + ax[1] * (sy * h / 2)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    f = bm.faces.new(vs)
    uvl = bm.loops.layers.uv.new('UVMap')
    for lp, (uu, vv) in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        lp[uvl].uv = (uu, vv)
    bm.to_mesh(me)
    bm.free()
    return _setm(_link(me, 'pq'), m)


def print_arc(r, a0, a1, z0, z1, m, uv=(0, 0, 1, 1), n=10):
    """Impreso curvo sobre un cilindro (etiqueta estarcida de un tambor), con UV."""
    me = bpy.data.meshes.new('pa')
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new('UVMap')
    u0, v0, u1, v1 = uv
    cols = []
    for i in range(n + 1):
        a = radians(a0 + (a1 - a0) * i / n)
        cols.append((bm.verts.new((math.cos(a) * r, math.sin(a) * r, z0)), bm.verts.new((math.cos(a) * r, math.sin(a) * r, z1))))
    for i in range(n):
        f = bm.faces.new((cols[i][0], cols[i + 1][0], cols[i + 1][1], cols[i][1]))
        uu0 = u0 + (u1 - u0) * i / n
        uu1 = u0 + (u1 - u0) * (i + 1) / n
        for lp, (uu, vv) in zip(f.loops, ((uu0, v0), (uu1, v0), (uu1, v1), (uu0, v1))):
            lp[uvl].uv = (uu, vv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'pa')
    # las normales deben apuntar hacia afuera del cilindro
    if ob.data.polygons[0].normal.dot(Vector(ob.data.polygons[0].center).normalized()) < 0:
        ob.data.flip_normals()
    return _setm(ob, m)


def cardboard():
    """Caja de carton corrugado: cuerpo con canto vivo, aletas superiores con su junta, cinta de embalaje que
    baja por los costados, marcas impresas (flechas, FRAGIL, reciclaje) y etiqueta de despacho."""
    W, D, Hh = 0.45, 0.32, 0.28
    PRINT = mat('carton_print', '#FFFFFF', 0.9)
    p = [box((W, D, Hh), (0, 0, Hh / 2), KRAFT, 0.004)]
    # junta de las aletas (se ve a ambos lados de la cinta) y pliegues de las aletas menores
    p.append(box((W - 0.01, 0.004, 0.002), (0, 0, Hh + 0.0011), CARBON, 0))
    for sx in (-1, 1):
        p.append(box((0.003, D - 0.01, 0.002), (sx * (W / 2 - 0.035), 0, Hh + 0.0011), mat('kraft_dark', '#6E5232', 0.95), 0))
    # cinta: cruza la tapa y baja 7 cm por cada costado
    TAPE = mat('tape', '#C9B98F', 0.35)
    p.append(box((W + 0.006, 0.055, 0.003), (0, 0, Hh + 0.002), TAPE, 0))
    for sx in (-1, 1):
        p.append(box((0.003, 0.055, 0.07), (sx * (W / 2 + 0.0015), 0, Hh - 0.034), TAPE, 0))
    # marcas impresas en los dos lados largos y etiqueta en uno corto
    for ny, nm in ((-1, '-y'), (1, '+y')):
        p.append(print_quad(0.34, 0.17, (0.0, ny * (D / 2 + 0.0018), 0.13), nm, PRINT, (0.0, 0.0, 0.5, 1.0)))
    p.append(print_quad(0.16, 0.12, (W / 2 + 0.0018, 0.0, 0.12), '+x', PRINT, (0.5, 0.0, 1.0, 1.0)))
    prop('caja_carton', p)


def barrel():
    """Tambor de acero de 200 L: cuerpo con rebordes de rodadura, borde engargolado arriba y abajo,
    dos tapones roscados en la tapa y rotulo estarcido curvo."""
    DRUM = mat('drum', '#3E5A6E', 0.5, 0.6)
    PRINT = mat('tambor_print', '#FFFFFF', 0.6)
    p = [cyl(0.29, 0.86, (0, 0, 0.44), DRUM, n=32, bev=0.01)]
    for z in (0.3, 0.6):
        p.append(torus(0.293, 0.011, (0, 0, z), DRUM, (0, 0, 0), 360, 32))
    for z in (0.012, 0.868):
        p.append(torus(0.288, 0.013, (0, 0, z), DRUM, (0, 0, 0), 360, 32))      # engargolado (chime)
    p.append(cyl(0.276, 0.006, (0, 0, 0.868), DRUM, n=32))                       # tapa levemente hundida
    p += [cyl(0.034, 0.014, (0.17, 0.0, 0.875), STEELD, n=12, bev=0.003),
          cyl(0.02, 0.016, (0.17, 0.0, 0.877), CARBON, n=6),
          cyl(0.022, 0.012, (-0.18, 0.05, 0.874), STEELD, n=12, bev=0.003),
          cyl(0.012, 0.014, (-0.18, 0.05, 0.876), CARBON, n=6)]
    # rotulo entre los rebordes (frente -Y) y rombo de peligro
    p.append(print_arc(0.2915, -125, -55, 0.36, 0.54, PRINT, (0.0, 0.0, 1.0, 1.0)))
    prop('tambor', p)


def extinguisher():
    """Extintor de polvo quimico seco de 6 kg (como los de faena): cilindro rojo esmaltado con domo y
    base de goma, collarin y valvula de bronce, manometro de esfera blanca, asa y palanca de acero con
    pasador y argolla, precinto, manguera negra que baja por el costado con su boquilla sujeta en una
    abrazadera y etiqueta impresa envolvente (clase ABC e instrucciones). Pivote en el piso; frente = -Y."""
    RED = mat('ext_red', '#B0241A', 0.3, 0.1)
    BR = mat('brass', '#B08A3E', 0.35, 0.9)
    LB = mat('labels', '#FFFFFF', 0.55)
    R = 0.075
    p = [cyl(R, 0.4, (0, 0, 0.23), RED, n=32, bev=0.004),
         sphere(R, (0, 0, 0.43), RED, (1, 1, 0.55), 32, 12),
         cyl(R + 0.005, 0.035, (0, 0, 0.0175), RUBBER, n=32, bev=0.006),
         cyl(0.026, 0.03, (0, 0, 0.48), BR, n=18, bev=0.003),
         box((0.055, 0.042, 0.05), (0, 0, 0.515), BR, 0.008),
         cyl(0.015, 0.035, (0.035, 0.0, 0.512), BR, (0, 90, 0), 12),
         cyl(0.019, 0.012, (0.0, -0.027, 0.53), STEEL, (90, 0, 0), 18),
         cyl(0.016, 0.002, (0.0, -0.0335, 0.53), PLW, (90, 0, 0), 18),
         box((0.002, 0.001, 0.012), (0.003, -0.0346, 0.533), ALERTA, 0.0, rot=(0, 35, 0)),
         box((0.15, 0.032, 0.009), (-0.035, 0, 0.545), STEEL, 0.003, rot=(0, -6, 0)),
         box((0.14, 0.028, 0.009), (-0.03, 0, 0.572), STEEL, 0.003, rot=(0, 12, 0)),
         cyl(0.0035, 0.06, (-0.005, 0, 0.556), STEEL, (90, 0, 0), 6),
         torus(0.012, 0.0025, (-0.005, -0.042, 0.556), STEEL, (90, 0, 0), 360, 16),
         tube([(-0.005, 0.03, 0.556), (-0.01, 0.034, 0.545), (-0.018, 0.03, 0.535)], 0.0016, PLB)]
    # manguera por el costado (+X) y boquilla en su abrazadera
    p.append(tube([(0.052, 0.0, 0.512), (0.09, 0.0, 0.49), (0.092, 0.0, 0.4), (0.09, 0.0, 0.26), (0.088, 0.0, 0.2)], 0.0095, RUBBER, res=10))
    p += [cyl(0.013, 0.07, (0.088, 0.0, 0.17), CARBON, n=12, r2=0.009),
          box((0.03, 0.03, 0.014), (0.078, 0.0, 0.2), STEELD, 0.003),
          cyl(R + 0.002, 0.014, (0, 0, 0.2), STEELD, n=32)]
    # etiqueta envolvente y franja de fecha de revision
    p.append(print_arc(R + 0.0012, -150, -30, 0.25, 0.33, LB, LBL('extinguisher'), 16))
    p.append(cyl(R + 0.0008, 0.012, (0, 0, 0.36), PLW, n=32))
    prop('extintor', p)


# ------------------------------------------------------------------ iluminacion (familia)
def light_linear():
    p = [box((1.2, 0.14, 0.07), (0, 0, 0.035), GALV, 0.01),
         box((1.16, 0.1, 0.012), (0, 0, -0.002), LIGHTW, 0.004)]
    for x in (-0.5, 0.5):
        p.append(cyl(0.004, 0.4, (x, 0, 0.27), STEEL, n=6))
    p.append(box((0.08, 0.06, 0.05), (0.62, 0, 0.05), CARBON, 0.006))
    prop('luz_lineal', p)


def light_bulkhead():
    p = [box((0.26, 0.12, 0.05), (0, 0, 0.025), CARBON, 0.02, segs=3),
         sphere(0.1, (0, 0, -0.005), LIGHTC, (1.15, 0.5, 0.45), 16, 8)]
    for i in range(3):
        p.append(torus(0.08, 0.005, (-0.06 + i * 0.06, 0, 0.0), STEELD, (0, 90, 0), 180, 12))
    p.append(tube([(-0.13, 0, 0.0), (0.13, 0, 0.0)], 0.005, STEELD, smooth=False))
    prop('luz_tortuga', p)


def beacon():
    p = [cyl(0.06, 0.04, (0, 0, 0.02), CARBON, n=16),
         cyl(0.05, 0.1, (0, 0, 0.09), LAMPR, n=16, bev=0.03)]
    prop('baliza', p)


def light_mine_old():
    """Luminaria minera antigua: pantalla esmaltada (oscura por fuera, blanca por dentro), portalampara,
    ampolleta de filamento que asoma bajo la pantalla y rejilla protectora."""
    shell_o = cyl(0.1, 0.08, (0, 0, -0.04), CARBON, n=20, r2=0.028, cap=False)
    md = shell_o.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.004
    shell_i = cyl(0.096, 0.076, (0, 0, -0.04), PLW, n=20, r2=0.026, cap=False)
    p = [shell_o, shell_i,
         torus(0.1, 0.005, (0, 0, -0.08), CARBON, (0, 0, 0), 360, 20),
         cyl(0.022, 0.05, (0, 0, -0.005), STEELD, n=10),
         cyl(0.014, 0.03, (0, 0, -0.045), COPPER, n=10),
         sphere(0.034, (0, 0, -0.1), LIGHTC, (1, 1, 1.25), 14, 8)]
    for i in range(4):
        a = i * pi / 2 + pi / 4
        p.append(tube([(math.cos(a) * 0.09, math.sin(a) * 0.09, -0.08), (math.cos(a) * 0.05, math.sin(a) * 0.05, -0.15), (0, 0, -0.16)], 0.0025, STEELD, smooth=False))
    prop('luz_antigua', p)


# ------------------------------------------------------------------ infraestructura (bandejas, ductos, canerias)
def cable_tray():
    p = []
    for y in (-0.15, 0.15):
        p.append(box((1.0, 0.012, 0.06), (0, y, 0.03), GALV, 0.002))
    rung = box((0.025, 0.3, 0.01), (-0.45, 0, 0.005), GALV, 0.002)
    p.append(array(rung, 4, (0.3, 0, 0)))
    for i, col in enumerate((CARBON, SODIO, CARBON, ALERTA)):
        p.append(cyl(0.012 + (i % 2) * 0.004, 1.0, (0, -0.08 + i * 0.05, 0.025), col, (0, 90, 0), 8))
    prop('bandeja', p)


def tray_hanger():
    p = [cyl(0.006, 0.5, (-0.17, 0, 0.25), STEEL, n=6),
         cyl(0.006, 0.5, (0.17, 0, 0.25), STEEL, n=6),
         box((0.4, 0.04, 0.02), (0, 0, 0.0), STEELD, 0.003)]
    prop('colgador', p)


def duct():
    p = [cyl(0.2, 1.0, (0, 0, 0), GALV, (0, 90, 0), 24, cap=False)]
    md = p[0].modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.004
    for x in (-0.49, 0.49):
        p.append(torus(0.205, 0.012, (x, 0, 0), GALV, (0, 90, 0), 360, 24))
    p.append(box((0.04, 0.03, 0.22), (0, 0, 0.29), STEEL, 0.004))
    p.append(torus(0.215, 0.006, (0, 0, 0), STEEL, (0, 90, 0), 360, 24))
    prop('ducto', p)


def duct_grille():
    p = [box((0.45, 0.06, 0.3), (0, 0, 0), GALV, 0.008)]
    for k in range(8):
        p.append(box((0.4, 0.02, 0.012), (0, 0.035, -0.12 + k * 0.034), STEELD, 0.003, rot=(30, 0, 0)))
    prop('rejilla', p)


def pipe(r=0.05):
    p = [cyl(r, 1.0, (0, 0, 0), STEEL, (0, 90, 0), 14)]
    for x in (-0.5, 0.5):
        p.append(cyl(r * 1.9, 0.02, (x, 0, 0), STEEL, (0, 90, 0), 14, 0.003))
        bolt = cyl(0.006, 0.04, (x, r * 1.55, 0), STEELD, (0, 90, 0), 6)
        for i in range(6):
            b2 = bolt.copy()
            b2.data = bolt.data.copy()
            COLL.objects.link(b2)
            a = i * pi / 3
            b2.location = (x, math.cos(a) * r * 1.55, math.sin(a) * r * 1.55)
            p.append(b2)
        bpy.data.objects.remove(bolt)
    prop('tubo', p)


def pipe_elbow(r=0.05):
    R = 0.18
    p = [torus(R, r, (0, 0, 0), STEEL, (90, 0, 0), 90, 16)]
    p.append(cyl(r * 1.9, 0.02, (R, 0, 0), STEEL, (0, 0, 0), 14, 0.003))
    p.append(cyl(r * 1.9, 0.02, (0, 0, R), STEEL, (0, 90, 0), 14, 0.003))
    prop('codo', p)


def valve(r=0.05):
    p = [cyl(r * 1.5, 0.22, (0, 0, 0), STEELD, (0, 90, 0), 16, 0.01),
         box((0.12, 0.1, 0.18), (0, 0, 0.1), STEELD, 0.02),
         cyl(0.012, 0.15, (0, 0, 0.25), STEEL, n=8),
         torus(0.09, 0.009, (0, 0, 0.33), ALERTA, (0, 0, 0), 360, 20)]
    for i in range(3):
        a = i * 2 * pi / 3
        p.append(tube([(0, 0, 0.33), (math.cos(a) * 0.09, math.sin(a) * 0.09, 0.33)], 0.006, ALERTA, smooth=False))
    prop('valvula', p)


def gauge():
    p = [cyl(0.008, 0.08, (0, 0, 0.04), COPPER, n=8),
         cyl(0.05, 0.03, (0, 0, 0.12), STEEL, (90, 0, 0), 18, 0.004),
         cyl(0.043, 0.004, (0, 0.016, 0.12), PAPER, (90, 0, 0), 18),
         box((0.003, 0.002, 0.035), (0.005, 0.02, 0.125), ALERTA, 0, rot=(0, -40, 0))]
    prop('manometro', p)


def pipe_clamp():
    p = [box((0.04, 0.1, 0.03), (0, -0.08, 0), STEELD, 0.004),
         torus(0.058, 0.006, (0, 0, 0), STEEL, (0, 90, 0), 200, 16),
         box((0.06, 0.012, 0.12), (0, -0.13, 0), STEELD, 0.003)]
    prop('abrazadera', p)


def junction_box():
    p = [box((0.22, 0.1, 0.26), (0, 0, 0), CARBON, 0.012),
         box((0.2, 0.012, 0.24), (0, 0.055, 0), FRIO, 0.008),
         cyl(0.015, 0.05, (0, 0, -0.15), CARBON, n=8)]
    for x in (-0.08, 0.08):
        for z in (-0.1, 0.1):
            p.append(cyl(0.006, 0.006, (x, 0.064, z), STEEL, (90, 0, 0), 6))
    prop('caja_conexion', p)


# ------------------------------------------------------------------ puertas
def gate():
    """Compuerta industrial: marco de perfiles y hoja de chapa nervada que sube."""
    W, H = 2.6, 2.9
    p = [box((0.25, 0.3, H + 0.3), (-W / 2 - 0.125, 0, (H + 0.3) / 2), CARBON, 0.01),
         box((0.25, 0.3, H + 0.3), (W / 2 + 0.125, 0, (H + 0.3) / 2), CARBON, 0.01),
         box((W + 0.5, 0.3, 0.3), (0, 0, H + 0.15), CARBON, 0.01),
         box((0.08, 0.32, H), (-W / 2 - 0.04, 0, H / 2), HAZ, 0.005),
         box((0.08, 0.32, H), (W / 2 + 0.04, 0, H / 2), HAZ, 0.005),
         box((0.3, 0.2, 0.4), (W / 2 + 0.45, 0.12, 1.3), CARBON, 0.01),
         box((0.07, 0.04, 0.07), (W / 2 + 0.45, 0.24, 1.38), LAMPR, 0.01),
         box((0.07, 0.04, 0.07), (W / 2 + 0.45, 0.24, 1.25), LEDG, 0.01),
         cyl(0.03, 0.6, (W / 2 + 0.2, 0.0, H + 0.42), STEELD, (0, 90, 0), 12),
         box((0.5, 0.35, 0.25), (W / 2 - 0.1, 0, H + 0.45), STEELD, 0.012)]
    lf = [box((W, 0.08, H), (0, 0, H / 2), STEEL, 0.01)]
    rib = box((W - 0.04, 0.03, 0.06), (0, 0.055, 0.25), STEELD, 0.008)
    lf.append(array(rib, 7, (0, 0, 0.4)))
    lf.append(box((W - 0.2, 0.012, 0.18), (0, 0.075, 1.5), HAZ, 0.004))
    prop('compuerta', p, [('hoja', lf, (0, 0, 0))])


def cage_door():
    """Puerta de jaula del acceso (por donde llego el jugador)."""
    W, H = 1.6, 2.4
    p = [box((0.12, 0.12, H), (-W / 2, 0, H / 2), STEELD, 0.01),
         box((0.12, 0.12, H), (W / 2, 0, H / 2), STEELD, 0.01),
         box((W + 0.12, 0.12, 0.12), (0, 0, H), STEELD, 0.01)]
    bar = cyl(0.012, H - 0.2, (-W / 2 + 0.1, 0, H / 2), GALV, n=8)
    p.append(array(bar, 15, (0.1, 0, 0)))
    for z in (0.4, 1.2, 2.0):
        p.append(box((W, 0.04, 0.05), (0, 0, z), GALV, 0.006))
    prop('reja', p)


# ------------------------------------------------------------------ mina: vagoneta y via
def mine_cart():
    """Vagoneta minera: tolva de chapa con cantos reforzados y remaches, chasis, ejes y ruedas con pestana."""
    L, W, Hh = 1.3, 0.78, 0.55
    z0 = 0.36
    # tolva: cascaron de chapa con costados inclinados (fondo mas angosto), Solidify + Bevel
    me = bpy.data.meshes.new('tolva')
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((L, W, Hh)), verts=bm.verts)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z > 0.9], context='FACES')
    for v in bm.verts:
        if v.co.z < 0:
            v.co.x *= 0.8
            v.co.y *= 0.82
    bm.to_mesh(me)
    bm.free()
    hop = _link(me, 'tolva')
    md = hop.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.014
    md.offset = -1
    _bevel(hop, 0.06, 3, 50)
    hop.location = (0, 0, z0 + Hh / 2)
    _setm(hop, OXIDO)
    p = [hop]
    tilt_y = math.degrees(math.atan((W / 2) * 0.18 / Hh))
    tilt_x = math.degrees(math.atan((L / 2) * 0.2 / Hh))
    for x in (-L / 2 - 0.006, L / 2 + 0.006):
        p.append(box((0.035, W + 0.04, 0.05), (x, 0, z0 + Hh - 0.02), OXIDO, 0.008))
        p.append(box((0.03, 0.05, Hh - 0.05), (x * 0.9, 0, z0 + Hh / 2), OXIDO, 0.006, rot=(0, tilt_x if x > 0 else -tilt_x, 0)))
    for y in (-W / 2 - 0.006, W / 2 + 0.006):
        p.append(box((L + 0.04, 0.035, 0.05), (0, y, z0 + Hh - 0.02), OXIDO, 0.008))
        for x in (-0.38, 0.0, 0.38):
            p.append(box((0.05, 0.022, Hh - 0.05), (x * 0.92, y * 0.92, z0 + Hh / 2), OXIDO, 0.006, rot=(-tilt_y if y > 0 else tilt_y, 0, 0)))
        rv = sphere(0.01, (-L / 2 + 0.05, y * 1.04, z0 + Hh - 0.02), STEELD, (1, 1, 1), 6, 4)
        p.append(array(rv, 15, (0.086, 0, 0)))
    # soportes en A del eje de volteo (como la referencia)
    for x in (-L / 2 + 0.02, L / 2 - 0.02):
        p.append(tube([(x, -0.18, z0 - 0.02), (x * 1.04, 0, z0 + 0.32), (x, 0.18, z0 - 0.02)], 0.022, STEELD, smooth=False))
    # chasis y topes
    p += [box((L - 0.1, 0.1, 0.08), (0, -W / 2 + 0.12, z0 - 0.02), STEELD, 0.006),
          box((L - 0.1, 0.1, 0.08), (0, W / 2 - 0.12, z0 - 0.02), STEELD, 0.006),
          box((0.12, W - 0.1, 0.1), (-L / 2 + 0.05, 0, z0 - 0.02), STEELD, 0.006),
          box((0.12, W - 0.1, 0.1), (L / 2 - 0.05, 0, z0 - 0.02), STEELD, 0.006)]
    for x in (-L / 2 - 0.07, L / 2 + 0.07):
        p.append(box((0.12, 0.22, 0.1), (x, 0, z0 - 0.02), STEELD, 0.01))
        p.append(torus(0.04, 0.012, (x + (0.06 if x > 0 else -0.06), 0, z0 - 0.02), STEEL, (90, 0, 0), 360, 14))
    # ejes y ruedas ferroviarias (llanta con pestana interior y rayos)
    gauge_half = 0.3
    for x in (-0.36, 0.36):
        p.append(cyl(0.025, 2 * gauge_half + 0.12, (x, 0, 0.16), STEEL, (90, 0, 0), 10))
        for y in (-gauge_half, gauge_half):
            sgn = 1 if y > 0 else -1
            p.append(cyl(0.16, 0.05, (x, y, 0.16), STEELD, (90, 0, 0), 22, 0.006))
            p.append(cyl(0.175, 0.015, (x, y - sgn * 0.03, 0.16), STEELD, (90, 0, 0), 22, 0.004))
            p.append(cyl(0.05, 0.08, (x, y, 0.16), STEEL, (90, 0, 0), 12, 0.006))
            for k in range(5):
                a = k * 2 * pi / 5
                p.append(box((0.03, 0.02, 0.12), (x + math.cos(a) * 0.08, y + sgn * 0.02, 0.16 + math.sin(a) * 0.08), STEELD, 0.004, rot=(0, -math.degrees(a) + 90, 0)))
        p.append(box((0.1, 0.12, 0.12), (x, -W / 2 + 0.12, 0.24), STEELD, 0.01))
        p.append(box((0.1, 0.12, 0.12), (x, W / 2 - 0.12, 0.24), STEELD, 0.01))
    prop('vagoneta', p)


def ore_load():
    s = sphere(0.5, (0, 0, 0), ROCKM, (1.15, 0.65, 0.28), 14, 8)
    md = s.modifiers.new('Displace', 'DISPLACE')
    tx = bpy.data.textures.new('ore', 'VORONOI')
    tx.noise_scale = 0.12
    md.texture = tx
    md.strength = 0.08
    prop('carga_mineral', [s])


def rail_segment():
    """Tramo de via de 3 m: dos rieles de perfil en I, durmientes de madera y placas con clavos."""
    Lr, g = 3.0, 0.3
    p = []
    for y in (-g - 0.02, g + 0.02):
        p += [box((Lr, 0.06, 0.012), (0, y, 0.106), STEEL, 0.002),
              box((Lr, 0.016, 0.06), (0, y, 0.07), STEELD, 0.001),
              box((Lr, 0.08, 0.01), (0, y, 0.035), STEELD, 0.001)]
    for i in range(5):
        x = -Lr / 2 + 0.3 + i * 0.6
        p.append(box((0.16, 0.95, 0.09), (x, 0, -0.015), WOODO, 0.012))
        for y in (-g - 0.02, g + 0.02):
            p.append(box((0.12, 0.14, 0.01), (x, y, 0.035), STEELD, 0.002))
    prop('via', p)


# ------------------------------------------------------------------ madera (sostenimiento)
def plank(variant):
    import random
    rnd = random.Random(variant)
    L = (2.4, 2.1, 2.6)[variant]
    m = (WOOD, WOODO, WOODO)[variant]
    b = box((L, 0.2, 0.05), (0, 0, 0.025), m, 0.012)
    if variant == 2:   # danada: quebrada en un extremo
        cutter = box((0.4, 0.4, 0.2), (L / 2, 0.12, 0.02), m, 0, rot=(0, 0, 35))
        boolean_cut(b, cutter)
    md = b.modifiers.new('Twist', 'SIMPLE_DEFORM')
    md.deform_method = 'BEND'
    md.angle = radians(rnd.uniform(2, 6))
    md.deform_axis = 'Y'
    prop('tablon_%s' % 'abc'[variant], [b])


def post_frame(variant):
    """Marco de madera (cuadro): dos postes, capitel con cunas y un tirante."""
    import random
    rnd = random.Random(variant + 10)
    H = 2.45 + rnd.uniform(-0.1, 0.1)
    Wd = 2.5
    m = (WOOD, WOODO, WOODO)[variant]
    p = []
    for s in (-1, 1):
        tilt = rnd.uniform(3, 7) * s
        p.append(cyl(0.11, H, (s * Wd / 2, 0, H / 2), m, (0, -tilt, 0), 8, 0.0))
    p.append(box((Wd + 0.5, 0.24, 0.22), (0, 0, H + 0.08), m, 0.03))
    for s in (-1, 1):
        p.append(box((0.3, 0.12, 0.06), (s * Wd / 2, 0.0, H + 0.22), WOODO, 0.01, rot=(0, rnd.uniform(-8, 8), 0)))
    if variant != 0:
        p.append(box((0.12, 0.12, 1.2), (-Wd / 2 + 0.35, 0.0, H - 0.4), WOODO, 0.01, rot=(0, 50, 0)))
    for i in range(3 + variant):
        p.append(box((0.22, 1.4, 0.04), (-0.9 + i * 0.55 + rnd.uniform(-0.05, 0.05), 0, H + 0.21), m, 0.01, rot=(0, 0, rnd.uniform(-6, 6))))
    prop('marco_%s' % 'abc'[variant], p)


def steel_arch():
    pts = []
    for i in range(13):
        a = pi * i / 12
        pts.append((math.cos(a) * 1.55, 0, 1.6 + math.sin(a) * 1.4))
    pts = [(1.55, 0, 0)] + pts + [(-1.55, 0, 0)]
    p = [tube(pts, 0.06, SODIO, smooth=False)]
    for s in (-1, 1):
        p.append(box((0.3, 0.3, 0.02), (s * 1.55, 0, 0.01), STEELD, 0.004))
    prop('arco_metalico', p)


# ------------------------------------------------------------------ mochila de brigada (se manipula en 3D con TAB)
def soft_box(size, loc, m, bev=0.04, subd=1):
    """Pieza de lona: caja con Bevel ancho + Subdivision Surface para que se vea acolchada."""
    ob = box(size, loc, m, bev, segs=2)
    md = ob.modifiers.new('Subd', 'SUBSURF')
    md.levels = subd
    md.render_levels = subd
    return ob


def pocket_tub(size, loc, outer, inner, thick=0.005, bev=0.012):
    """Bolsillo hueco abierto hacia adelante (-Y): paredes de lona por fuera y forro oscuro por dentro
    (Solidify con material desplazado para la cara interior), asi al abrir la tapa se ve el fondo."""
    me = bpy.data.meshes.new('pt')
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.y < -0.9], context='FACES')
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'pt')
    ob.data.materials.append(outer)
    ob.data.materials.append(inner)
    md = ob.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = thick
    md.offset = -1
    md.material_offset = 1
    md.material_offset_rim = 0
    _bevel(ob, bev, 2)
    ob.location = loc
    return ob


def backpack():
    """Frente = -Y (en Godot queda mirando a +Z, hacia la camara). Pivote al centro del fondo.
    Los tres compartimentos son HUECOS (bolsillo con forro y fondo) y al abrirse los une a su tapa un fuelle
    de lona a cada lado; los fuelles se dibujan en Godot (world.gd, PACK_GUSSET) porque se estiran con la tapa."""
    W, D, H = 0.34, 0.2, 0.46
    INNER = mat('fabric_inner', '#0A0A0A', 1.0)
    body = soft_box((W, D, H), (0, 0, H / 2), FABRIC, 0.06, 2)
    apply_mods(body)
    # compartimento principal: pozo de 26 cm bajo la tapa, con forro
    WW, WD, WH = W - 0.07, D - 0.06, 0.26
    boolean_cut(body, box((WW, WD, WH + 0.1), (0, 0, H - WH + (WH + 0.1) / 2), FABRIC, 0))
    p = [body,
         shell((WW, WD, WH), (0, 0, H - WH / 2), INNER, 0.004, 0.006),
         # base reforzada
         soft_box((W + 0.01, D + 0.01, 0.05), (0, 0, 0.025), CARBON, 0.02, 1)]
    # costura del cierre principal (alrededor de la boca)
    p.append(torus(1.0, 0.004, (0, 0, H - 0.035), CARBON, (0, 0, 0), 360, 32))
    p[-1].scale = (W / 2 - 0.01, D / 2 - 0.005, 1)
    # tirantes acolchados en la espalda (+Y), asa superior y correas de compresion
    # tirantes acolchados planos (antes tubos que atravesaban la base): nacen bajo el asa, se separan del
    # cuerpo y terminan en una cinta con hebilla cosida a la esquina inferior
    for x in (-0.075, 0.075):
        sx = 1 if x > 0 else -1
        p.append(loft_round([((x, D / 2 + 0.008, H - 0.04), 0.05, 0.014), ((x * 1.05, D / 2 + 0.045, H - 0.11), 0.062, 0.022),
                             ((x * 1.2, D / 2 + 0.06, H - 0.24), 0.064, 0.024), ((x * 1.35, D / 2 + 0.05, 0.2), 0.058, 0.02),
                             ((x * 1.45, D / 2 + 0.03, 0.13), 0.04, 0.012)], CARBON, side=(1, 0, 0), n=12, power=3.0, subd=2))
        p.append(box((0.03, 0.006, 0.09), (x * 1.55, D / 2 + 0.018, 0.08), CARBON, 0.002, rot=(-25, 0, sx * 8)))
        p.append(box((0.038, 0.012, 0.022), (x * 1.5, D / 2 + 0.025, 0.115), STEELD, 0.004))
        p.append(box((0.03, 0.01, 0.04), (x * 1.62, D / 2 - 0.002, 0.045), CARBON, 0.004))
    p.append(tube([(-0.05, D / 2 - 0.015, H - 0.01), (-0.04, D / 2 - 0.015, H + 0.05), (0.04, D / 2 - 0.015, H + 0.05), (0.05, D / 2 - 0.015, H - 0.01)], 0.008, CARBON))
    for sx in (-1, 1):
        p.append(box((0.006, 0.12, 0.022), (sx * (W / 2 + 0.003), 0.0, 0.3), CARBON, 0.002))
        p.append(box((0.008, 0.03, 0.03), (sx * (W / 2 + 0.006), -0.05, 0.3), STEELD, 0.003))
    # bolsillos laterales de malla con una botella en el izquierdo
    for sx in (-1, 1):
        # bolsillo lateral de malla elastica: abombado, con ribete superior (antes una caja de canto vivo)
        sp = soft_box((0.05, 0.13, 0.17), (sx * (W / 2 + 0.018), 0.0, 0.11), CARBON, 0.022, 2)
        p.append(sp)
        p.append(box((0.044, 0.112, 0.008), (sx * (W / 2 + 0.018), 0.0, 0.192), STEELD, 0.003))
    p.append(cyl(0.032, 0.2, (-(W / 2 + 0.02), 0.0, 0.15), WATER, n=14, bev=0.01))
    p.append(cyl(0.017, 0.03, (-(W / 2 + 0.02), 0.0, 0.265), PLB, n=10))

    # 2 HERRAMIENTAS: tapa del compartimento principal (bisagra atras arriba, abre hacia la espalda)
    lid = [soft_box((W + 0.006, D + 0.006, 0.07), (0, 0, H + 0.005), FABRIC, 0.032, 2),
           torus(1.0, 0.004, (0, 0, H - 0.027), STEELD, (0, 0, 0), 360, 32),
           box((0.012, 0.006, 0.03), (0.1, -D / 2 - 0.006, H - 0.02), ALERTA, 0.003),
           box((0.16, 0.004, 0.035), (0, -D / 2 - 0.006, H + 0.005), ALERTA, 0.002)]      # parche de la brigada
    lid[1].scale = (W / 2 + 0.003, D / 2 + 0.003, 1)
    # 1 PROVISIONES: bolsillo frontal grande (hueco, 6 cm de fondo); la tapa abre hacia adelante (bisagra abajo)
    PW, PD, PH, PZ = W - 0.05, 0.06, 0.225, 0.172
    PY = -D / 2 - PD / 2 + 0.004                       # el fondo del bolsillo apoya en el cuerpo
    p.append(pocket_tub((PW, PD, PH), (0, PY, PZ), FABRIC, INNER))
    FY = PY - PD / 2                                   # plano de la boca del bolsillo
    fr = [soft_box((PW + 0.006, 0.022, PH + 0.004), (0, FY - 0.011, PZ), FABRIC, 0.02, 2)]
    for z in (0.11, 0.2):
        fr.append(box((PW - 0.02, 0.006, 0.026), (0, FY - 0.02, z), REFL, 0.002))
        fr.append(box((PW - 0.02, 0.007, 0.006), (0, FY - 0.02, z + 0.016), SODIO, 0.001))
        fr.append(box((PW - 0.02, 0.007, 0.006), (0, FY - 0.02, z - 0.016), SODIO, 0.001))
    fr.append(box((0.012, 0.006, 0.03), (0.11, FY - 0.021, PZ + PH / 2 - 0.02), ALERTA, 0.003))
    # 3 OBJETOS CLAVE: organizador chico sobre el frontal (hueco, bisagra abajo)
    OW, OD, OH, OZ = 0.2, 0.04, 0.085, 0.35
    OYc = -D / 2 - OD / 2 + 0.004
    p.append(pocket_tub((OW, OD, OH), (0, OYc, OZ), FABRIC, INNER, 0.004, 0.008))
    OY = OYc - OD / 2
    org = [soft_box((OW + 0.006, 0.018, OH + 0.004), (0, OY - 0.009, OZ), FABRIC, 0.012, 2),
           box((0.012, 0.006, 0.026), (-0.07, OY - 0.016, OZ + 0.02), ALERTA, 0.003),
           box((0.08, 0.004, 0.03), (0.04, OY - 0.016, OZ), REFL, 0.002)]
    print('MOCHILA fuelles: frontal y=%.4f z=%.4f..%.4f x=%.4f | organizador y=%.4f z=%.4f..%.4f x=%.4f | tapa x=%.4f y=%.4f..%.4f z=%.4f'
          % (FY, PZ - PH / 2, PZ + PH / 2, PW / 2, OY, OZ - OH / 2, OZ + OH / 2, OW / 2, WW / 2, -WD / 2, WD / 2, H))
    prop('mochila', p, [('tapa', lid, (0, D / 2, H - 0.03)),
                        ('frontal', fr, (0, FY, PZ - PH / 2 + 0.004)),
                        ('organizador', org, (0, OY, OZ - OH / 2 + 0.003))])


# ------------------------------------------------------------------ robot obrero (CAPATAZ U-1, TOPO-3, MULA-7)
def _lathe_g(profile, m, n=40):
    me = bpy.data.meshes.new('lg')
    bm = bmesh.new()
    vs = [bm.verts.new((r, 0.0, z)) for r, z in profile]
    es = [bm.edges.new((vs[k], vs[k + 1])) for k in range(len(vs) - 1)]
    bmesh.ops.spin(bm, geom=vs + es, cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=n, use_merge=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'lg')
    md = ob.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.008
    md.offset = -1
    return _setm(ob, m)


def robot():
    """Robot minero bipedo (segun la referencia del usuario): casco-domo con franjas de peligro y foco,
    cara con ojos y rejilla luminosa, collar de hombros con nucleo brillante, chimeneas en la espalda,
    brazos segmentados, cinturon con bolsillos, piernas gruesas con rodilleras y botas grandes.
    Frente = -Y. Acento de color = M_sodio (cambia por robot); luces = M_led; cabeza = hijo con pivote en el cuello."""
    ARM = mat('robot_armor', '#7E7D76', 0.55, 0.35)
    DARK = STEELD
    ACC = SODIO
    p = []
    legs = {}
    arms = {}
    for sx in (-1, 1):
        x = sx * 0.2
        # bota y pierna (pieza movil: pivote en la cadera)
        legs[sx] = [armor((0.26, 0.38, 0.14), (x, -0.03, 0.07), DARK, 0.04, groove=None),
              armor((0.27, 0.12, 0.09), (x, -0.19, 0.06), ACC, 0.03, groove=None),
              armor((0.22, 0.3, 0.05), (x, 0.0, 0.16), ARM, 0.02),
              cyl(0.085, 0.3, (x, 0.0, 0.34), STEEL, n=14),
              cyl(0.06, 0.32, (x - sx * 0.05, 0.06, 0.34), DARK, n=10),
              armor((0.2, 0.06, 0.24), (x, -0.1, 0.36), HAZ, 0.025, groove=None),
              cyl(0.09, 0.2, (x, 0.0, 0.53), DARK, (0, 90, 0), 16, 0.01),
              cyl(0.05, 0.22, (x, 0.0, 0.53), ACC, (0, 90, 0), 12),
              armor((0.22, 0.24, 0.24), (x, 0.0, 0.7), ARM, 0.05),
              armor((0.18, 0.04, 0.16), (x, -0.125, 0.7), HAZ, 0.02, groove=None)]
    # cadera y cinturon con bolsillos de lona
    p += [armor((0.56, 0.34, 0.16), (0, 0, 0.86), DARK, 0.04, groove=None),
          box((0.6, 0.38, 0.06), (0, 0, 0.94), CARBON, 0.015)]
    POUCH = mat('pouch', '#6B4A2E', 0.85)
    for px, py in ((-0.17, -0.2), (0.0, -0.2), (0.17, -0.2), (-0.31, 0.0), (0.31, 0.0), (-0.15, 0.2), (0.15, 0.2)):
        rot = 90 if abs(px) > 0.3 else 0
        p.append(box((0.12, 0.07, 0.12), (px, py, 0.9), POUCH, 0.02, rot=(0, 0, rot), segs=2))
        p.append(box((0.125, 0.075, 0.04), (px, py, 0.95), POUCH, 0.012, rot=(0, 0, rot)))
    p.append(box((0.08, 0.02, 0.07), (0, -0.24, 0.93), STEEL, 0.01))
    # torso tipo barril con placas
    p += [cyl(0.28, 0.42, (0, 0, 1.17), DARK, n=20, bev=0.03),
          armor((0.42, 0.1, 0.34), (0, -0.23, 1.16), ARM, 0.04)]
    for k in range(4):
        p.append(box((0.5, 0.42, 0.03), (0, 0.02, 1.0 + k * 0.08), STEEL, 0.01))
    # collar de hombros (yugo) con pernos y nucleo luminoso en el pecho
    yoke = armor((0.98, 0.56, 0.17), (0, 0, 1.43), ARM, 0.09)
    md = yoke.modifiers.new('Taper', 'SIMPLE_DEFORM')
    md.deform_method = 'TAPER'
    md.factor = -0.35
    md.deform_axis = 'Z'
    p.append(yoke)
    p.append(armor((0.3, 0.32, 0.2), (0, 0.02, 1.47), DARK, 0.04, groove=None))
    for k in range(8):
        a = pi * (0.15 + 0.7 * k / 7)
        p.append(cyl(0.018, 0.02, (math.cos(a) * 0.4, -0.27, 1.43 + math.sin(a) * 0.03), STEEL, (90, 0, 0), 8))
    for sx in (-1, 1):
        p.append(box((0.1, 0.02, 0.07), (sx * 0.3, -0.29, 1.41), LEDG, 0.02, rot=(0, sx * 15, 0)))
    p += [cyl(0.12, 0.08, (0, -0.29, 1.27), STEEL, (90, 0, 0), 24, 0.015),
          cyl(0.085, 0.09, (0, -0.3, 1.27), LEDG, (90, 0, 0), 24),
          torus(0.12, 0.012, (0, -0.335, 1.27), DARK, (90, 0, 0), 360, 24)]
    # chimeneas de escape en la espalda con ventanillas luminosas
    for sx in (-1, 1):
        x = sx * 0.34
        p += [cyl(0.055, 0.42, (x, 0.24, 1.6), DARK, n=14, bev=0.01),
              cyl(0.062, 0.05, (x, 0.24, 1.82), STEEL, n=14),
              box((0.04, 0.02, 0.16), (x, 0.18, 1.6), LEDG, 0.005),
              tube([(x, 0.24, 1.42), (x * 0.7, 0.32, 1.35), (x * 0.4, 0.3, 1.25)], 0.018, COPPER)]
    p.append(armor((0.26, 0.06, 0.2), (0, 0.3, 1.2), ARM, 0.03))
    p.append(box((0.14, 0.01, 0.06), (0, 0.335, 1.2), LEDG, 0.004))
    # brazos segmentados: hombrera con franjas, brazo, codo, antebrazo blindado, mano de tres dedos
    for sx in (-1, 1):
        x = sx * 0.5
        # la hombrera queda en el cuerpo; desde el brazo hacia abajo es pieza movil (pivote en el hombro)
        p += [armor((0.24, 0.3, 0.2), (x, 0, 1.36), ARM, 0.06, rot=(0, -sx * 12, 0)),
              armor((0.04, 0.2, 0.12), (x + sx * 0.12, 0, 1.33), HAZ, 0.015, rot=(0, -sx * 12, 0), groove=None)]
        a = arms[sx] = []
        a += [cyl(0.07, 0.24, (x, 0.0, 1.16), STEEL, n=14),
              sphere(0.08, (x, 0.0, 1.02), DARK, (1, 1, 1), 14, 8),
              armor((0.18, 0.2, 0.3), (x, -0.02, 0.84), ARM, 0.045),
              armor((0.04, 0.16, 0.16), (x + sx * 0.09, -0.02, 0.86), HAZ, 0.015, groove=None),
              armor((0.14, 0.12, 0.09), (x, -0.04, 0.66), DARK, 0.025, groove=None)]
        for k, fx in enumerate((-0.045, 0.0, 0.045)):
            a.append(box((0.035, 0.04, 0.1), (x + fx, -0.07, 0.58), DARK, 0.012, rot=(15, 0, 0)))
        a.append(box((0.035, 0.04, 0.08), (x - sx * 0.07, -0.02, 0.62), DARK, 0.012, rot=(0, sx * 30, 0)))
        a.append(tube([(x * 1.0, 0.1, 1.3), (x * 1.08, 0.12, 1.15), (x * 1.05, 0.1, 0.95)], 0.014, COPPER))
    # cabeza: cara con ojos y rejilla, casco-domo con franjas y foco, orejeras y mangueras
    HZ = mat('hazard_dome', '#C99B50', 0.55, 0.2)
    FACE = mat('robot_face', '#E8B14A', 0.3, 0.0, 4.0)     # ojos y boca: material propio (parpadean al hablar)
    hd = [cyl(0.08, 0.12, (0, 0, 1.56), DARK, n=12),
          armor((0.3, 0.28, 0.28), (0, -0.01, 1.72), DARK, 0.05, groove=None),
          armor((0.24, 0.04, 0.2), (0, -0.15, 1.7), ARM, 0.03)]
    for sx in (-1, 1):
        hd.append(box((0.07, 0.02, 0.025), (sx * 0.06, -0.175, 1.77), FACE, 0.006, rot=(0, -sx * 12, 0)))
    for k in range(3):
        hd.append(box((0.11 - k * 0.015, 0.02, 0.016), (0, -0.172, 1.68 - k * 0.028), FACE, 0.005))
    # casco de minero de verdad (torno): copa con ala corrida y nervio central; ya no una esfera aplastada
    prof = [(0.0, 1.95), (0.07, 1.945), (0.13, 1.925), (0.175, 1.89), (0.2, 1.85), (0.212, 1.81), (0.215, 1.79),
            (0.245, 1.775), (0.25, 1.765), (0.24, 1.76), (0.2, 1.765)]
    dome = _lathe_g(prof, HZ, 40)
    dome.scale = (1.0, 1.1, 1.0)
    hd += [dome,
           armor((0.035, 0.36, 0.06), (0, -0.01, 1.925), HZ, 0.012, rot=(0, 0, 0), groove=None)]
    for sx in (-1, 1):
        hd.append(armor((0.02, 0.26, 0.04), (sx * 0.09, 0.0, 1.905), HZ, 0.008, rot=(0, sx * 28, 0), groove=None))
    hd += [cyl(0.05, 0.06, (0, -0.22, 1.88), DARK, (90, 0, 0), 16, 0.01),
           cyl(0.038, 0.01, (0, -0.255, 1.88), LIGHTC, (90, 0, 0), 16)]
    for sx in (-1, 1):
        hd += [cyl(0.06, 0.05, (sx * 0.165, 0, 1.73), DARK, (0, 90, 0), 14, 0.01),
               cyl(0.03, 0.02, (sx * 0.195, 0, 1.73), LEDG, (0, 90, 0), 10)]
    prop('robot', p, [('cabeza', hd, (0, 0, 1.55)),
                      ('pierna_i', legs[-1], (-0.2, 0, 0.8)), ('pierna_d', legs[1], (0.2, 0, 0.8)),
                      ('brazo_i', arms[-1], (-0.5, 0, 1.3)), ('brazo_d', arms[1], (0.5, 0, 1.3))])


# ------------------------------------------------------------------ REVISION 03: capa antigua y capa reciente
def crate_wood():
    """Cajon minero de madera: cuerpo de tablas con herrajes y TAPA aparte (bisagra atras) para abrirse."""
    s = 0.7
    hgt = s * 0.75
    p = [shell((s, s, hgt - 0.03), (0, 0, (hgt - 0.03) / 2), WOOD, 0.02, 0.006)]
    for z in (0.06, hgt - 0.1):
        for y in (-s / 2, s / 2):
            p.append(box((s + 0.01, 0.025, 0.08), (0, y, z), WOODO, 0.006))
        for x in (-s / 2, s / 2):
            p.append(box((0.025, s + 0.01, 0.08), (x, 0, z), WOODO, 0.006))
    for x in (-s / 2 - 0.004, s / 2 + 0.004):
        for z in (0.04, hgt - 0.06):
            for y in (-s / 2 + 0.03, s / 2 - 0.03):
                p.append(box((0.006, 0.06, 0.06), (x, y, z), OXIDO, 0.004))
    lid = [box((s + 0.02, s + 0.02, 0.03), (0, 0, hgt - 0.015), WOOD, 0.006)]
    for y in (-0.22, 0.0, 0.22):
        lid.append(box((s + 0.025, 0.07, 0.012), (0, y, hgt + 0.006), WOODO, 0.003))
    lid.append(box((0.08, 0.02, 0.05), (0, -s / 2 - 0.012, hgt - 0.02), OXIDO, 0.004))
    prop('caja_madera', p, [('tapa', lid, (0, s / 2, hgt))])


def pickaxe():
    """Picota antigua: mango de madera gastado y cabeza de hierro oxidada con dos puntas."""
    p = [cyl(0.018, 0.85, (0, 0, 0.425), WOODO, n=8, r2=0.022)]
    head = [box((0.05, 0.05, 0.06), (0, 0, 0.84), OXIDO, 0.01)]
    for sx in (-1, 1):
        head.append(cyl(0.03, 0.26, (sx * 0.14, 0, 0.83), OXIDO, (0, sx * 78, 0), 8, r2=0.006))
    prop('picota', p + head)


def _loft(secs, m, bev=0.003):
    """Pieza forjada: secciones rectangulares (x, z, ancho_y, alto, ) a lo largo de una curva en el plano XZ."""
    me = bpy.data.meshes.new('lf')
    bm = bmesh.new()
    rings = []
    for i, (x, z, w, h) in enumerate(secs):
        a = secs[max(0, i - 1)]
        b = secs[min(len(secs) - 1, i + 1)]
        t = Vector((b[0] - a[0], 0, b[1] - a[1])).normalized()
        n = Vector((-t.z, 0, t.x))
        c = Vector((x, 0, z))
        ring = [bm.verts.new(c + n * (h / 2) * sz + Vector((0, w / 2 * sy, 0))) for sz, sy in ((1, 1), (1, -1), (-1, -1), (-1, 1))]
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'lf')
    _bevel(ob, bev, 2, 30)
    return _setm(ob, m)


def pickaxe_modern():
    """Picota moderna nueva: mango de fibra de vidrio amarillo con empunadura de goma acanalada y guarda,
    cabeza de acero forjado negro con punta y pala pulidas en los filos. Mango a lo largo de Z, cabeza en X."""
    FIB = mat('fiberglass', '#D6A11C', 0.38, 0.0)
    HEAD = mat('forged', '#2B2F33', 0.38, 0.75)
    EDGE = mat('steel_polish', '#B9BDC0', 0.2, 1.0)
    p = []
    hd = cyl(0.017, 0.84, (0, 0, 0.44), FIB, n=16, r2=0.015)          # mango (ovalado)
    hd.scale = (1.0, 0.72, 1.0)
    p.append(hd)
    grip = cyl(0.0205, 0.3, (0, 0, 0.17), RUBBER, n=16, r2=0.019)     # empunadura de goma
    grip.scale = (1.0, 0.76, 1.0)
    p.append(grip)
    for k in range(9):                                                 # nervios de agarre
        rg = torus(0.0205, 0.0028, (0, 0, 0.06 + k * 0.028), RUBBER, (0, 0, 0), 360, 16)
        rg.scale = (1.0, 0.76, 1.0)
        p.append(rg)
    knob = cyl(0.027, 0.03, (0, 0, 0.012), RUBBER, n=16, bev=0.008, r2=0.022)   # tope del extremo
    knob.scale = (1.0, 0.8, 1.0)
    p.append(knob)
    p.append(cyl(0.0175, 0.025, (0, 0, 0.47), REFL, n=16))            # banda reflectante
    guard = cyl(0.024, 0.09, (0, 0, 0.8), RUBBER, n=16, bev=0.006, r2=0.02)     # guarda bajo la cabeza
    guard.scale = (1.0, 0.8, 1.0)
    p.append(guard)
    # ojo de la cabeza
    p.append(box((0.07, 0.044, 0.085), (0, 0, 0.885), HEAD, 0.008))
    p.append(box((0.03, 0.03, 0.004), (0, 0, 0.928), FIB, 0.001))        # tope del mango visible en el ojo
    # punta: seccion cuadrada que se afila curvandose levemente hacia abajo
    pk = []
    for i in range(9):
        t = i / 8
        x = 0.033 + t * 0.235
        z = 0.885 - 0.045 * t * t
        w = 0.04 * (1 - t) ** 0.9 + 0.004
        h = 0.05 * (1 - t) ** 0.9 + 0.004
        pk.append((x, z, w, h))
    p.append(_loft(pk[:7], HEAD))
    p.append(_loft(pk[6:], EDGE, 0.001))
    # pala (azadon): se aplana y ensancha hasta un filo recto
    ad = []
    for i in range(9):
        t = i / 8
        x = -0.033 - t * 0.205
        z = 0.885 - 0.05 * t * t
        w = 0.042 + 0.022 * t
        h = 0.05 * (1 - t) + 0.006
        ad.append((x, z, w, h))
    p.append(_loft(ad[:7], HEAD))
    p.append(_loft(ad[6:], EDGE, 0.001))
    prop('picota_moderna', p)


def shovel():
    p = [cyl(0.017, 0.95, (0, 0, 0.55), WOODO, n=8),
         box((0.12, 0.03, 0.035), (0, 0, 1.03), WOODO, 0.01),
         cyl(0.024, 0.12, (0, 0, 0.07), OXIDO, n=10)]
    blade = shell((0.24, 0.05, 0.28), (0, 0.0, -0.08), OXIDO, 0.004, 0.03, open_top=True)
    blade.scale = (1.0, 0.6, 1.0)
    p.append(blade)
    prop('pala', p)


def lantern_old():
    """Farol minero antiguo de carburo: deposito, vidrio con jaula y asa."""
    p = [cyl(0.06, 0.1, (0, 0, 0.05), OXIDO, n=14, bev=0.01),
         cyl(0.045, 0.12, (0, 0, 0.16), GLASS, n=14),
         cyl(0.055, 0.03, (0, 0, 0.235), OXIDO, n=14, bev=0.008, r2=0.03),
         torus(0.05, 0.005, (0, 0, 0.29), OXIDO, (90, 0, 0), 180, 12)]
    for i in range(4):
        a = i * pi / 2
        p.append(cyl(0.004, 0.13, (math.cos(a) * 0.048, math.sin(a) * 0.048, 0.16), OXIDO, n=5))
    prop('farol', p)


def bucket():
    b = cyl(0.14, 0.26, (0, 0, 0.13), OXIDO, n=18, r2=0.115, cap=False)
    bm = bmesh.new()
    bm.from_mesh(b.data)
    bmesh.ops.contextual_create(bm, geom=[e for e in bm.edges if all(v.co.z < 0 for v in e.verts)])
    for v in bm.verts:                              # abolladura
        if v.co.x > 0.08 and v.co.z > 0:
            v.co.x -= 0.02
    bm.to_mesh(b.data)
    bm.free()
    md = b.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.004
    p = [b, torus(0.14, 0.006, (0, 0, 0.26), OXIDO, (0, 0, 0), 360, 20),
         tube([(-0.14, 0, 0.25), (-0.1, 0, 0.42), (0.1, 0, 0.42), (0.14, 0, 0.25)], 0.004, OXIDO)]
    prop('balde', p)


def pulley():
    p = [cyl(0.11, 0.04, (0, 0, 0), OXIDO, (90, 0, 0), 18, 0.004),
         torus(0.1, 0.012, (0, 0, 0), STEELD, (90, 0, 0), 360, 18),
         cyl(0.018, 0.08, (0, 0, 0), STEELD, (90, 0, 0), 8)]
    for sy in (-1, 1):
        p.append(box((0.03, 0.01, 0.28), (0, sy * 0.035, 0.08), OXIDO, 0.004))
    p.append(torus(0.03, 0.008, (0, 0, 0.24), OXIDO, (0, 0, 0), 360, 12))
    prop('polea', p)


def old_rope():
    pts = []
    for i in range(90):
        a = i * 0.32
        r = 0.16 + 0.03 * math.sin(i * 0.7)
        pts.append((math.cos(a) * r, math.sin(a) * r, 0.012 + (i // 20) * 0.02))
    prop('cuerda_vieja', [tube(pts, 0.012, mat('rope', '#6E5A3E', 0.95))])


def ore_bits():
    """Restos de rieles cortados, clavos ferroviarios y cadena."""
    p = [box((0.7, 0.06, 0.08), (0, 0, 0.04), OXIDO, 0.004, rot=(0, 0, 15)),
         box((0.45, 0.06, 0.08), (0.1, 0.25, 0.04), OXIDO, 0.004, rot=(0, 0, -30))]
    for i in range(5):
        p.append(box((0.012, 0.012, 0.13), (-0.3 + i * 0.06, -0.2, 0.015), OXIDO, 0.002, rot=(85, 0, i * 37)))
    for i in range(7):
        p.append(torus(0.025, 0.006, (0.15 + i * 0.04, -0.18, 0.01), OXIDO, (90 if i % 2 else 0, 0, 0), 360, 10))
    prop('chatarra_mina', p)


# --- capa reciente de exploracion
def led_tripod():
    """Foco LED de faena sobre tripode con cable."""
    p = []
    for i in range(3):
        a = i * 2 * pi / 3
        p.append(tube([(0, 0, 1.25), (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.0)], 0.012, CARBON, smooth=False))
    p += [cyl(0.02, 0.5, (0, 0, 1.45), STEEL, n=8),
          box((0.26, 0.08, 0.2), (0, -0.04, 1.75), CARBON, 0.02, rot=(-25, 0, 0)),
          box((0.22, 0.01, 0.16), (0, -0.085, 1.73), LIGHTW, 0.005, rot=(-25, 0, 0)),
          tube([(0, 0.02, 1.7), (0.05, 0.05, 1.2), (0.1, 0.05, 0.4), (0.3, 0.1, 0.0)], 0.008, CARBON)]
    for k in range(6):
        p.append(box((0.24, 0.012, 0.015), (0, 0.0, 1.66 + k * 0.03), CARBON, 0.003, rot=(-25, 0, 0)))
    prop('foco_tripode', p)


def survey_stake():
    """Estaca de topografia con cinta marcadora."""
    p = [box((0.035, 0.035, 0.6), (0, 0, 0.25), WOOD, 0.004),
         box((0.04, 0.04, 0.06), (0, 0, 0.5), mat('pink', '#C2465C', 0.6), 0.004),
         box((0.004, 0.02, 0.22), (0.02, 0, 0.42), mat('pink', '#C2465C', 0.6), 0.001, rot=(0, 18, 0))]
    prop('estaca', p)


def core_box():
    """Caja de muestras moderna (plastico) con testigos de sondaje."""
    p = [shell((0.8, 0.32, 0.1), (0, 0, 0.05), PLB, 0.006, 0.01)]
    for y in (-0.11, 0.0, 0.11):
        p.append(cyl(0.022, 0.7, (0, y, 0.05), ROCKM, (0, 90, 0), 10))
        p.append(box((0.76, 0.006, 0.09), (0, y + 0.055, 0.05), PLB, 0.002))
    p.append(box((0.12, 0.004, 0.05), (0.3, -0.162, 0.06), PAPER, 0.001))
    prop('caja_muestras', p)


def guide_rope_post():
    """Poste de cuerda guia con reflectante (la cuerda la tiende el juego entre postes)."""
    p = [cyl(0.02, 1.0, (0, 0, 0.5), SODIO, n=8),
         box((0.045, 0.006, 0.12), (0, -0.022, 0.85), REFL, 0.002),
         cyl(0.07, 0.04, (0, 0, 0.02), CARBON, n=12)]
    prop('poste_guia', p)


def tape_measure():
    p = [cyl(0.04, 0.035, (0, 0, 0.0175), SODIO, n=14, bev=0.006),
         box((0.4, 0.016, 0.002), (0.22, 0, 0.001), SODIO, 0.0)]
    prop('cinta_metrica', p)


def duct_flex():
    """Ducto de ventilacion auxiliar flexible, negro mate, con anillos de alambre (1 m)."""
    D = mat('duct_black', '#1C1E1F', 0.85)
    body = cyl(0.25, 1.0, (0, 0, 0), D, (0, 90, 0), 24, cap=False)
    md = body.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.006
    p = [body]
    for k in range(9):
        p.append(torus(0.252, 0.008, (-0.45 + k * 0.1125, 0, 0), D, (0, 90, 0), 360, 24))
    prop('ducto_flex', p)


def strap_hanger():
    """Fleje de suspension: perno de roca en el techo, cadena corta y fleje que abraza el ducto."""
    p = [cyl(0.03, 0.02, (0, 0, 0.62), STEELD, n=8),
         torus(0.27, 0.01, (0, 0, 0), GALV, (0, 90, 0), 200, 20)]
    for k in range(5):
        p.append(torus(0.02, 0.005, (0, 0, 0.3 + k * 0.06), STEEL, (0, 90 * (k % 2), 0), 360, 8))
    prop('fleje', p)


def pipe_bracket():
    """Mensula de muro: placa con dos pernos de roca, brazo y abrazadera para cañeria."""
    p = [box((0.12, 0.012, 0.16), (0, 0, 0), GALV, 0.003),
         box((0.04, 0.12, 0.04), (0, 0.06, 0), GALV, 0.004),
         torus(0.058, 0.007, (0, 0.12, 0), GALV, (0, 90, 0), 360, 16)]
    for z in (-0.05, 0.05):
        p.append(cyl(0.008, 0.014, (0, -0.008, z), STEEL, (90, 0, 0), 6))
    prop('mensula', p)


def pipe_cap():
    p = [cyl(0.095, 0.03, (0, 0, 0), STEEL, (0, 90, 0), 14, 0.004),
         cyl(0.06, 0.05, (0.03, 0, 0), STEELD, (0, 90, 0), 14, 0.008)]
    prop('tapon', p)


def safety_post():
    """Poste de seguridad movil (base de goma, poste de plastico con franjas reflectantes)."""
    p = [cyl(0.16, 0.05, (0, 0, 0.025), RUBBER, n=12, bev=0.01),
         cyl(0.03, 1.0, (0, 0, 0.53), HIVIS, n=10),
         cyl(0.032, 0.06, (0, 0, 0.8), REFL, n=10),
         cyl(0.032, 0.06, (0, 0, 0.6), REFL, n=10)]
    prop('poste_seguridad', p)


# --- objetos del inventario (vista 3D al seleccionar)
def item_models():
    """Objetos del inventario rehechos con detalle y etiquetas impresas (Cambios.docx): barra de cereal en su
    envoltorio con bordes sellados, botella PET con anillos y etiqueta, pila D con su etiqueta y polos, celda
    Li-ion con conector, carcasa y analizador multigas con sobremoldeo de goma, sensores, pantalla, botones
    y clip; GPS con antena, cinta, fusible NH, bengala, cable, chatarra y empalme."""
    LB = mat('labels', '#FFFFFF', 0.55)
    W_ = WATER
    # barra de cereal: envoltorio acolchado + sellos dentados en las puntas
    b = [soft_box((0.11, 0.05, 0.02), (0, 0, 0), mat('wrap_red', '#A8281E', 0.35), 0.008, 1),
         print_quad(0.1, 0.045, (0, 0, 0.0102), '+z', LB, LBL('cereal')),
         print_quad(0.1, 0.045, (0, 0, 0.0102), '+z', LB, LBL('cereal'))]
    b[-1].rotation_euler = (radians(180), 0, 0)
    for sx in (-1, 1):
        b.append(box((0.014, 0.052, 0.004), (sx * 0.061, 0, 0), mat('wrap_red', '#A8281E', 0.35), 0.001))
        for k in range(3):
            b.append(box((0.0016, 0.05, 0.0046), (sx * (0.056 + k * 0.004), 0, 0), mat('wrap_dark', '#7A1C14', 0.4), 0.0))
    prop('it_barra', b)
    # botella de agua 500 ml
    bt = [loft_round([((0, 0, -0.09), 0.058, 0.058), ((0, 0, -0.085), 0.064, 0.064), ((0, 0, 0.04), 0.064, 0.064), ((0, 0, 0.07), 0.05, 0.05),
                      ((0, 0, 0.09), 0.03, 0.03), ((0, 0, 0.1), 0.026, 0.026)], W_, side=(1, 0, 0), n=24, power=2.0, subd=1),
          cyl(0.0145, 0.022, (0, 0, 0.112), PLB, n=20, bev=0.002),
          cyl(0.017, 0.003, (0, 0, 0.1), PLB, n=20),
          print_arc(0.0325, 0, 360, -0.035, 0.025, LB, LBL('bottle'), 28)]
    for z in (-0.06, -0.048, 0.035):
        bt.append(torus(0.032, 0.0018, (0, 0, z), W_, (0, 0, 0), 360, 24))
    prop('it_agua', bt)
    # pila tipo D
    pl = [cyl(0.0165, 0.058, (0, 0, 0), RUBBER, n=24, bev=0.002),
          print_arc(0.0168, 0, 360, -0.026, 0.026, LB, LBL('battery'), 24),
          cyl(0.0075, 0.004, (0, 0, 0.031), STEEL, n=14, bev=0.001),
          cyl(0.014, 0.002, (0, 0, 0.0295), STEEL, n=20),
          cyl(0.014, 0.002, (0, 0, -0.0295), STEEL, n=20)]
    prop('it_pila', pl)
    # fusible NH: cuerpo ceramico, cuchillas, indicador y etiqueta
    fs = [box((0.03, 0.022, 0.05), (0, 0, 0), PLW, 0.004),
          box((0.02, 0.004, 0.022), (0, 0, 0.034), STEEL, 0.002), box((0.02, 0.004, 0.022), (0, 0, -0.034), STEEL, 0.002),
          box((0.032, 0.024, 0.006), (0, 0, 0.022), STEELD, 0.002), box((0.032, 0.024, 0.006), (0, 0, -0.022), STEELD, 0.002),
          print_quad(0.026, 0.013, (0, -0.0112, 0.0), '-y', LB, LBL('fuse')),
          cyl(0.003, 0.002, (0.009, -0.0115, 0.012), ALERTA, (90, 0, 0), 8)]
    prop('it_fusible', fs)
    # (19-11) cartucho NH reventado del casillero de Litvak: mismo cuerpo, hollin en la cara, una grieta y el
    # indicador saltado; antes no tenia modelo y en la mochila no se veia nada
    SOOT = mat('hollin', '#141110', 0.95)
    fq = [box((0.03, 0.022, 0.05), (0, 0, 0), mat('ceram_sucio', '#B9B2A4', 0.8), 0.004),
          box((0.02, 0.004, 0.022), (0, 0, 0.034), STEELD, 0.002), box((0.02, 0.004, 0.022), (0, 0, -0.034), STEELD, 0.002),
          box((0.032, 0.024, 0.006), (0, 0, 0.022), STEELD, 0.002), box((0.032, 0.024, 0.006), (0, 0, -0.022), STEELD, 0.002),
          print_quad(0.026, 0.013, (0, -0.0112, 0.0), '-y', LB, LBL('fuse')),
          box((0.018, 0.0012, 0.03), (0.004, -0.0116, 0.004), SOOT, 0.0, rot=(0, 12, 0)),
          box((0.012, 0.0012, 0.016), (-0.007, 0.0112, -0.006), SOOT, 0.0, rot=(0, -20, 0)),
          box((0.0012, 0.0013, 0.026), (0.006, -0.0117, -0.002), SOOT, 0.0, rot=(0, 25, 0)),
          cyl(0.0032, 0.0025, (0.009, -0.0125, 0.012), SOOT, (90, 0, 0), 8)]
    prop('it_fusible_quemado', fq)
    # carrete de alambre de cobre esmaltado de 0,3 mm: carrete plastico negro, bobinado de cobre y la punta suelta
    SPOOL = mat('carrete', '#1C1C1E', 0.55)
    ENAM = mat('cobre_esmalte', '#B0592A', 0.3, 0.9)
    loose = [(0.021, 0.0, 0.004), (0.03, -0.006, 0.004), (0.04, -0.004, -0.002), (0.05, -0.014, -0.004), (0.058, -0.012, 0.002)]
    prop('it_alambre_cobre', [cyl(0.026, 0.004, (0, 0, 0.013), SPOOL, n=24, bev=0.001), cyl(0.026, 0.004, (0, 0, -0.013), SPOOL, n=24, bev=0.001),
                              cyl(0.02, 0.022, (0, 0, 0), ENAM, n=28), cyl(0.008, 0.032, (0, 0, 0), SPOOL, n=14, cap=False),
                              tube(loose, 0.0009, ENAM)])
    # tarjeta de acceso de Litvak (para la mochila): PVC blanco con franja azul y chip
    CARDW = mat('tarjeta_pvc', '#DADCE2', 0.35)
    prop('it_tarjeta_litvak', [box((0.054, 0.086, 0.0016), (0, 0, 0), CARDW, 0.0006),
                               box((0.054, 0.02, 0.0017), (0, 0.033, 0), mat('tarjeta_azul', '#1F4C8C', 0.4), 0.0005),
                               box((0.011, 0.009, 0.0018), (-0.014, 0.0, 0), mat('chip', '#C8A24A', 0.3, 0.9), 0.0008)])
    coil = [(math.cos(i * 0.5) * 0.05, math.sin(i * 0.5) * 0.05, i * 0.002) for i in range(40)]
    prop('it_cable', [tube(coil, 0.005, COPPER), tube([(0.05, 0, 0), (0.07, -0.01, -0.005), (0.085, -0.03, -0.004)], 0.005, COPPER),
                      cyl(0.0052, 0.012, (0.085, -0.036, -0.004), mat('wire_red', '#8E1E14', 0.5), (90, 0, 0), 8)])
    prop('it_cinta', [torus(0.035, 0.012, (0, 0, 0), RUBBER, (0, 0, 0), 360, 24), cyl(0.024, 0.024, (0, 0, 0), KRAFT, n=20, cap=False),
                      print_quad(0.04, 0.02, (0, 0, 0.0122), '+z', LB, LBL('tape')),
                      box((0.02, 0.006, 0.0012), (0.045, -0.006, 0.0), RUBBER, 0.0)])
    # carcasa del analizador (sin celda: bahia abierta y pantalla apagada)
    def analyzer_body(lst, lit):
        BODY = mat('an_yellow', '#D8A21C', 0.45)
        lst += [box((0.075, 0.034, 0.13), (0, 0, 0), BODY, 0.012, segs=3),
                box((0.081, 0.04, 0.05), (0, 0, -0.045), RUBBER, 0.012, segs=3),          # sobremoldeo inferior
                box((0.081, 0.04, 0.03), (0, 0, 0.055), RUBBER, 0.01, segs=3),            # sobremoldeo superior
                box((0.058, 0.004, 0.042), (0, -0.0185, 0.018), CARBON, 0.004),
                box((0.05, 0.003, 0.034), (0, -0.0205, 0.018), LEDG if lit else SCREEN, 0.002),
                print_quad(0.07, 0.035, (0, -0.0202, -0.038), '-y', LB, LBL('analyzer')),
                box((0.05, 0.012, 0.006), (0, 0, 0.0725), mat('an_alarm', '#C22A1E', 0.3, 0.0, 1.5 if lit else 0.0), 0.002),
                box((0.03, 0.008, 0.06), (0, 0.021, 0.0), STEELD, 0.003)]                 # clip de cinturon
        for k in range(4):
            lst.append(box((0.04, 0.002, 0.003), (0, -0.0205, 0.06 - k * 0.0045), STEELD, 0.0))
        for k in range(3):
            lst.append(cyl(0.0055, 0.006, (-0.022 + k * 0.022, 0.0, 0.07), STEELD, n=10))
    ca = []
    analyzer_body(ca, False)
    ca.append(box((0.05, 0.02, 0.04), (0, 0.006, -0.03), CARBON, 0.003))
    prop('it_carcasa', ca)
    an = []
    analyzer_body(an, True)
    prop('it_analizador', an)
    # celda Li-ion
    ce = [box((0.07, 0.04, 0.09), (0, 0, 0), mat('cell_dark', '#262628', 0.5), 0.008),
          print_quad(0.064, 0.032, (0, -0.0205, 0.0), '-y', LB, LBL('cell')),
          box((0.05, 0.02, 0.012), (0, 0, 0.051), PLW, 0.003),
          box((0.008, 0.008, 0.008), (-0.012, 0, 0.06), COPPER, 0.001), box((0.008, 0.008, 0.008), (0.012, 0, 0.06), COPPER, 0.001)]
    prop('it_celda', ce)
    # GPS minero
    gp = [box((0.07, 0.026, 0.12), (0, 0, 0), CARBON, 0.012, segs=3),
          box((0.074, 0.03, 0.035), (0, 0, -0.045), RUBBER, 0.012),
          box((0.056, 0.004, 0.06), (0, -0.0135, 0.018), mat('gps_screen', '#1E6E86', 0.2, 0.0, 1.2), 0.002),
          print_quad(0.06, 0.03, (0, -0.0152, -0.04), '-y', LB, LBL('gps')),
          cyl(0.006, 0.06, (0.025, 0, 0.085), RUBBER, n=10, bev=0.003)]
    for k in range(3):
        gp.append(cyl(0.005, 0.004, (-0.018 + k * 0.018, -0.0135, -0.018), STEELD, (90, 0, 0), 10))
    prop('it_gps', gp)
    prop('it_chatarra', [box((0.1, 0.02, 0.06), (0, 0, 0), OXIDO, 0.004, rot=(0, 20, 10)), box((0.06, 0.015, 0.08), (0.03, 0.02, 0.01), OXIDO, 0.004, rot=(10, -30, 0)),
                         cyl(0.006, 0.06, (-0.03, 0.01, 0.02), OXIDO, (0, 70, 20), 6)])
    prop('it_bengala', [cyl(0.017, 0.2, (0, 0, 0), ALERTA, n=16), cyl(0.018, 0.03, (0, 0, 0.105), PLW, n=16),
                        print_arc(0.0172, 0, 360, -0.06, 0.03, LB, LBL('flare'), 20),
                        cyl(0.012, 0.012, (0, 0, -0.105), CARBON, n=12)])
    prop('it_empalme', [tube([(-0.08, 0, 0), (-0.02, 0, 0.01), (0.02, 0, 0.01), (0.08, 0, 0)], 0.005, COPPER), cyl(0.012, 0.06, (0, 0, 0.008), RUBBER, (0, 90, 0), 10),
                        cyl(0.0055, 0.012, (-0.085, 0, 0), STEEL, (0, 90, 0), 8), cyl(0.0055, 0.012, (0.085, 0, 0), STEEL, (0, 90, 0), 8)])


# ------------------------------------------------------------------ PERFO-2 destrozado (frente de tronadura)
def perfo_restos():
    """Lo que asoma del robot PERFO-2 aplastado: haz de cables cortados con puntas de cobre deshilachadas,
    dos placas de circuito partidas (fibra oscura con pistas y chips), manguera hidraulica rota y un trozo de
    blindaje doblado. Pivote = punto de rotura (va en el hombro arrancado / pecho abierto)."""
    PCB = mat('pcb', '#1E2A3A', 0.5, 0.1)        # placa azul oscura (nada de verde, direccion de arte)
    TRACE = mat('pcb_trace', '#B8863B', 0.35, 0.9)
    CHIP = mat('chip', '#111111', 0.4)
    WIRE = {'r': mat('wire_red', '#8E1E14', 0.5), 'y': mat('wire_yel', '#B08A1C', 0.5),
            'b': mat('wire_blu', '#1F3E66', 0.5), 'k': RUBBER, 'o': mat('wire_org', '#B5531E', 0.5)}
    import random
    rnd = random.Random(11)
    p = []
    # haz de cables: salen del punto de rotura, se abren y cuelgan; la punta de cada uno es cobre pelado
    for i, c in enumerate('rykbokry'):
        a = 2 * pi * i / 8
        d = Vector((math.cos(a) * 0.05, -0.08 - rnd.random() * 0.06, math.sin(a) * 0.05))
        L = 0.18 + rnd.random() * 0.22
        p0 = Vector((math.cos(a) * 0.012, 0, math.sin(a) * 0.012))
        p1 = p0 + d * 0.6 + Vector((0, -L * 0.4, 0))
        p2 = p1 + Vector((d.x * 1.5, -L * 0.5, d.z * 1.5 - L * 0.35))
        p.append(tube([p0, p1, p2], 0.0055, WIRE[c], res=6))
        tip = p2 + (p2 - p1).normalized() * 0.018
        p.append(tube([p2, tip], 0.0028, COPPER, res=4, smooth=False))
        for k in range(3):        # hebras de cobre abiertas
            q = tip + Vector((rnd.uniform(-0.01, 0.01), rnd.uniform(-0.012, 0.0), rnd.uniform(-0.01, 0.01)))
            p.append(tube([tip, q], 0.0009, COPPER, res=4, smooth=False))
    # manguera hidraulica gruesa cortada (de aqui sale el fluido)
    hose = [Vector((0.03, 0, -0.02)), Vector((0.07, -0.12, -0.06)), Vector((0.06, -0.26, -0.2))]
    p.append(tube(hose, 0.016, RUBBER, res=10))
    p.append(cyl(0.017, 0.012, (0.06, -0.265, -0.205), STEELD, rot=(70, 0, 0), n=12))
    p.append(cyl(0.008, 0.014, (0.06, -0.272, -0.209), mat('fluid', '#3A0805', 0.05, 0.2), rot=(70, 0, 0), n=10))
    # placas de circuito partidas con pistas y chips
    for j, (loc, rot) in enumerate((((-0.06, -0.1, 0.03), (20, 35, 10)), ((0.05, -0.17, 0.06), (-30, -20, 50)))):
        b = box((0.09, 0.006, 0.07), loc, PCB, 0.001, rot=rot)
        p.append(b)
        for k in range(4):
            t = box((0.07, 0.0015, 0.003), (0, 0.0035, -0.025 + k * 0.016), TRACE, 0)
            t.parent = b
            p.append(t)
        ch = box((0.022, 0.004, 0.018), (0.02, 0.005, 0.012), CHIP, 0.001)
        ch.parent = b
        p.append(ch)
    # chapa de blindaje doblada
    pl = box((0.16, 0.012, 0.1), (-0.02, -0.04, -0.07), mat('perfo_paint', '#8A2A17', 0.55, 0.3), 0.004, rot=(-35, 15, 25))
    md = pl.modifiers.new('Bend', 'SIMPLE_DEFORM')
    md.deform_method = 'BEND'
    md.angle = radians(55)
    md.deform_axis = 'Z'
    p.append(pl)
    for ob in p:                  # hijos: hornear la transformacion del padre
        if ob.parent is not None:
            mw = ob.matrix_world.copy()
            ob.parent = None
            ob.matrix_world = mw
    prop('perfo_restos', p)


def drill_arm():
    """Brazo perforador de PERFO-2 arrancado: carcasa del motor, mandril y broca helicoidal (Screw), doblada."""
    PAINT = mat('perfo_paint', '#8A2A17', 0.55, 0.3)
    p = [cyl(0.07, 0.34, (0, 0, 0.17), PAINT, n=16, bev=0.01),
         cyl(0.075, 0.04, (0, 0, 0.05), STEELD, n=16, bev=0.005),
         cyl(0.05, 0.08, (0, 0, 0.38), STEELD, n=16, bev=0.006),
         cyl(0.035, 0.04, (0, 0, 0.44), STEEL, n=14)]
    for k in range(3):
        p.append(box((0.016, 0.06, 0.12), (math.cos(k * 2.1) * 0.07, math.sin(k * 2.1) * 0.07, 0.2), HAZ, 0.004, rot=(0, 0, math.degrees(k * 2.1))))
    # broca: perfil plano girado con Screw para la helice
    me = bpy.data.meshes.new('flute')
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in ((-0.022, 0, 0), (0.022, 0, 0), (0.022, 0, 0.006), (-0.022, 0, 0.006))]
    bm.faces.new(vs)
    bm.to_mesh(me)
    bm.free()
    fl = _link(me, 'fl')
    md = fl.modifiers.new('Screw', 'SCREW')
    md.angle = radians(360 * 4)
    md.screw_offset = 0.36
    md.steps = 96
    md.render_steps = 96
    md.axis = 'Z'
    md2 = fl.modifiers.new('Bend', 'SIMPLE_DEFORM')
    md2.deform_method = 'BEND'
    md2.angle = radians(18)
    md2.deform_axis = 'Y'
    fl.location = (0, 0, 0.46)
    _setm(fl, STEEL)
    p.append(fl)
    p.append(cyl(0.01, 0.38, (0, 0, 0.65), STEELD, n=8))
    p.append(cyl(0.02, 0.04, (0, 0, 0.84), STEEL, n=8, r2=0.002))
    prop('brazo_perforador', p)


# ------------------------------------------------------------------ ACCESO SELLADO (2026-11-15, 2a vuelta)
def tri_plate(size, loc, m, thick=0.004):
    """Triangulo equilatero con la punta hacia arriba, en el plano XZ (frente -Y), de lado 'size'."""
    me = bpy.data.meshes.new('t')
    bm = bmesh.new()
    h = size * 0.866
    pts = [(-size / 2, -h / 3), (size / 2, -h / 3), (0, 2 * h / 3)]
    f = [bm.verts.new((x, -thick / 2, z)) for x, z in pts]
    b = [bm.verts.new((x, thick / 2, z)) for x, z in pts]
    bm.faces.new(list(reversed(f)))
    bm.faces.new(b)
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new([f[i], f[j], b[j], b[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 't')
    ob.location = loc
    return _setm(ob, m)


def sliding_door():
    """Puerta corredera hermetica de acceso (referencia del usuario: puerta plomada de hospital). Marco de
    acero inoxidable en U, cabezal con la caja del riel y el carro, hoja de 1,36 x 2,2 m pintada celeste
    gris con cantos de inox, franja de vidrio, placa de patada, manilla vertical embutida y letrero de aviso.
    Frente = -Y (cara del muro). La hoja ('hoja') corre hacia -X por delante del muro."""
    INOX = mat('door_inox', '#A9AEB1', 0.28, 0.95)
    PNL = mat('door_panel', '#8FAAB3', 0.5, 0.05)
    SEAL = RUBBER
    YEL = mat('door_sign', '#E2B21C', 0.5)
    p = []
    for sx in (-1, 1):
        x = sx * 0.66
        p += [box((0.1, 0.03, 2.3), (x, -0.015, 1.15), INOX, 0.004),          # alma del perfil
              box((0.03, 0.125, 2.3), (x + sx * 0.045, -0.0625, 1.15), INOX, 0.003),  # ala exterior (llega a la hoja)
              box((0.02, 0.06, 2.3), (x - sx * 0.04, -0.03, 1.15), INOX, 0.003)]  # ala interior
    # cabezal: caja del riel (cubre todo el recorrido de la hoja) con tapa y pernos
    p += [box((2.95, 0.2, 0.26), (-0.7, -0.1, 2.43), INOX, 0.01),
          box((2.9, 0.1, 0.03), (-0.7, -0.165, 2.295), RUBBER, 0.004),                # burlete de cepillo del cabezal
          box((2.9, 0.012, 0.2), (-0.7, -0.205, 2.43), INOX, 0.003),
          box((2.95, 0.04, 0.02), (-0.7, -0.19, 2.29), STEELD, 0.003)]
    for bx in (-2.0, -1.2, -0.4, 0.4):
        p.append(cyl(0.007, 0.006, (bx, -0.213, 2.5), STEEL, (90, 0, 0), 6))
    # guia de piso y tope
    p += [box((2.9, 0.05, 0.02), (-0.7, -0.2, 0.01), STEELD, 0.003),
          box((0.06, 0.06, 0.12), (0.72, -0.2, 0.06), RUBBER, 0.01)]
    # hoja
    h = []
    T = 0.065
    yy = -0.165
    # hoja alta hasta el burlete del cabezal (antes quedaba una rendija arriba y se veia la sala de atras)
    h += [box((1.3, T, 2.22), (0, yy, 1.15), PNL, 0.006)]
    for sx in (-1, 1):
        h.append(box((0.035, T + 0.008, 2.26), (sx * 0.665, yy, 1.15), INOX, 0.004))
    # canales del panel (doble chapa plegada), burlete del canto de cierre y adhesivo impreso
    for zz in (0.55, 1.98):
        h.append(box((1.24, 0.004, 0.012), (0, yy - T / 2 - 0.001, zz), STEELD, 0.001))
    h.append(box((0.018, 0.03, 2.2), (0.69, yy, 1.15), SEAL, 0.006))
    # (23-11) burletes de cepillo en la cara trasera de la hoja, a todo el contorno: montan sobre las alas del
    # marco y el cabezal, asi pegado a la puerta ya no se ve la rendija hacia el otro lado
    for sx in (-1, 1):
        h.append(box((0.06, 0.014, 2.24), (sx * 0.69, yy + T / 2 + 0.006, 1.15), SEAL, 0.003))
    h.append(box((1.44, 0.014, 0.05), (0, yy + T / 2 + 0.006, 2.265), SEAL, 0.003))
    h.append(box((1.44, 0.014, 0.04), (0, yy + T / 2 + 0.006, 0.03), SEAL, 0.003))
    h.append(print_quad(0.4, 0.2, (0, yy - T / 2 - 0.0035, 1.52), '-y', mat('labels', '#FFFFFF', 0.55), LBL('door_sticker')))
    for bx in (-0.58, -0.2, 0.2, 0.58):
        h.append(cyl(0.006, 0.004, (bx, yy - T / 2 - 0.0035, 0.27), STEEL, (90, 0, 0), 6))
    for zz in (0.035, 2.275):
        h.append(box((1.36, T + 0.008, 0.035), (0, yy, zz), INOX, 0.004))
    # franja de vidrio con marco de inox (como la referencia)
    h += [box((1.22, T + 0.004, 0.16), (0, yy, 1.28), GLASS, 0.002),
          box((1.26, T + 0.01, 0.018), (0, yy, 1.37), INOX, 0.003),
          box((1.26, T + 0.01, 0.018), (0, yy, 1.19), INOX, 0.003)]
    # placa de patada y burlete
    h += [box((1.28, 0.006, 0.24), (0, yy - T / 2 - 0.003, 0.17), INOX, 0.002),
          box((1.3, 0.02, 0.012), (0, yy, 0.006), SEAL, 0.002)]
    # manilla vertical en el canto delantero (+X): barra con dos soportes
    h += [cyl(0.014, 0.42, (0.56, yy - 0.075, 1.05), INOX, n=10),
          cyl(0.009, 0.05, (0.56, yy - 0.05, 1.22), INOX, (90, 0, 0), 8),
          cyl(0.009, 0.05, (0.56, yy - 0.05, 0.88), INOX, (90, 0, 0), 8)]
    # letrero de aviso: triangulo amarillo con borde negro y signo
    h += [tri_plate(0.3, (0, yy - T / 2 - 0.003, 1.76), RUBBER),
          tri_plate(0.25, (0, yy - T / 2 - 0.006, 1.757), YEL),
          box((0.018, 0.004, 0.08), (0, yy - T / 2 - 0.01, 1.79), RUBBER, 0.002),
          box((0.018, 0.004, 0.018), (0, yy - T / 2 - 0.01, 1.73), RUBBER, 0.002)]
    prop('puerta_corredera', p, [('hoja', h, (0, 0, 0))])


def access_panel():
    """Teclado de clave de acceso montado en muro (como los de control de acceso reales): caja azul de
    policarbonato sobre placa de inox, pantalla de estado, 12 teclas de acero, LED de estado y conduit.
    Frente = -Y."""
    INOX = mat('door_inox', '#A9AEB1', 0.28, 0.95)
    BLUE = mat('acc_housing', '#1E4C98', 0.45, 0.05)
    SCR = mat('acc_screen', '#0B1A1F', 0.15, 0.0, 0.8)
    LED = mat('acc_led', '#E0301E', 0.3, 0.0, 4.0)
    p = [box((0.17, 0.012, 0.29), (0, -0.006, 0), INOX, 0.003),
         box((0.14, 0.04, 0.26), (0, -0.031, 0), BLUE, 0.012, segs=3),
         box((0.11, 0.006, 0.045), (0, -0.052, 0.07), SCR, 0.002),
         box((0.13, 0.004, 0.135), (0, -0.051, -0.035), STEELD, 0.003),
         cyl(0.006, 0.006, (0.05, -0.052, 0.112), LED, (90, 0, 0), 10),
         cyl(0.012, 0.3, (0, -0.02, 0.29), STEELD, n=8),            # conduit hacia arriba
         cyl(0.018, 0.03, (0, -0.02, 0.145), STEELD, n=8)]
    for r in range(4):
        for c in range(3):
            p.append(box((0.032, 0.012, 0.024), ((c - 1) * 0.04, -0.056, 0.012 - r * 0.031), INOX, 0.004))
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.append(cyl(0.005, 0.005, (sx * 0.072, -0.014, sz * 0.13), STEEL, (90, 0, 0), 6))
    prop('panel_acceso', p)


# ------------------------------------------------------------------ construir todo
# ------------------------------------------------------------------ PASILLO DE ACCESO (2026-11-15)
def _taper(ob, factor, axis='Z'):
    md = ob.modifiers.new('Taper', 'SIMPLE_DEFORM')
    md.deform_method = 'TAPER'
    md.factor = factor
    md.deform_axis = axis
    return ob


def armor(size, loc=(0, 0, 0), m=STEEL, bev=0.03, rot=(0, 0, 0), segs=1, groove='-y', gw=0.012):
    """(23-11) Placa de blindaje de verdad, no una caja suavizada (la critica: 'cajas con biseles grandes y
    sombreado suave = plastilina'). Chaflan plano en todas las aristas, aristas DURAS (los vertices se separan
    en angulos > 25 grados, asi el chaflan recibe la luz como un canto de chapa) y una ranura de panel
    estampada en V en la cara indicada por 'groove' (como las lineas de union de una carroceria)."""
    me = bpy.data.meshes.new('ar')
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    cham = min(bev, min(size) * 0.32)
    if cham > 0.001:
        bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=cham, segments=1, profile=0.5, affect='EDGES')
    if groove:
        ax = {'-y': Vector((0, -1, 0)), 'y': Vector((0, 1, 0)), 'x': Vector((1, 0, 0)), '-x': Vector((-1, 0, 0)),
              'z': Vector((0, 0, 1))}[groove]
        cand = [f for f in bm.faces if f.normal.dot(ax) > 0.99]
        if cand:
            f = max(cand, key=lambda q: q.calc_area())
            dims = sorted([abs(v) for v in size])
            if dims[1] > 0.08:
                r = bmesh.ops.inset_individual(bm, faces=[f], thickness=gw, depth=0.0)
                r = bmesh.ops.inset_individual(bm, faces=[f], thickness=0.004, depth=-0.0035)
                r = bmesh.ops.inset_individual(bm, faces=[f], thickness=0.004, depth=0.0035)
    bm.normal_update()
    sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > radians(25)]
    bmesh.ops.split_edges(bm, edges=sharp)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'ar')
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    return _setm(ob, m)


def bar_g(a, b, r, m, n=12):
    a = Vector(a)
    b = Vector(b)
    dv = b - a
    ob = cyl(r, dv.length, (0, 0, 0), m, (0, 0, 0), n)
    ob.rotation_euler = dv.to_track_quat('Z', 'Y').to_euler()
    ob.location = (a + b) / 2
    return ob


def robot_guard():
    """CENTINELA S-1 (segun las referencias del usuario 15-11: mechas de esqueleto a la vista con blindaje
    angular encima). Alto (2,3 m) y espigado: cintura delgada con columna, pistones y cables a la vista;
    torso en cuna con placas pectorales y ranuras luminosas; hombreras grandes facetadas en capas; brazos
    largos con antebrazo blindado; piernas digitigradas (rodilla adelante, canilla que vuelve hacia atras,
    tobillo alto y pie de garra con espolon). Cabeza chica tipo yelmo con visor luminoso. Placas gris claro
    con franjas ambar, triangulos de aviso y luces rojas chicas; bastón de choque cruzado en la espalda.
    Frente = -Y. Mismas piezas moviles que el obrero (cabeza, brazo_i/d, pierna_i/d)."""
    ARM = mat('guard_armor', '#9AA1A6', 0.45, 0.35)
    FR = mat('guard_frame', '#2A2D30', 0.5, 0.7)
    ACC = mat('guard_acc', '#D88A1E', 0.45, 0.2)
    VIS = mat('guard_visor', '#7CC4FF', 0.2, 0.0, 6.0)
    RED = mat('guard_led', '#E0301E', 0.3, 0.0, 4.0)
    RUST = mat('guard_rust', '#3A2C24', 0.7, 0.6)         # acero pavonado con oxido (pies, rodillas, rotulas)
    PRIM = mat('guard_primer', '#7E8478', 0.6, 0.2)       # placa de repuesto en imprimante, sin pintar
    GROOVE = mat('guard_groove', '#141618', 0.6, 0.5)
    p = []
    legs, arms = {}, {}

    def tri(loc, rot, size=0.035):
        # triangulo de aviso ambar (prisma de 3 lados)
        t = cyl(size, 0.006, loc, ACC, rot, 3)
        return t

    for sx in (-1, 1):
        x = sx * 0.17
        L = legs[sx] = []
        # cadera: rotula esferica y bastidor
        L += [sphere(0.075, (x, 0.0, 1.0), RUST, (1, 1, 1), 14, 8),
              cyl(0.045, 0.42, (x, 0.0, 0.8), FR, n=12)]
        # muslo: placa grande facetada por fuera y delante, con franja ambar y luces
        th = armor((0.21, 0.27, 0.4), (x + sx * 0.02, -0.02, 0.8), ARM, 0.06, segs=1)
        _taper(th, -0.25)
        L += [th,
              box((0.215, 0.275, 0.035), (x + sx * 0.02, -0.02, 0.72), ACC, 0.012),
              armor((0.04, 0.2, 0.3), (x + sx * 0.13, -0.02, 0.83), FR, 0.012),
              cyl(0.012, 0.006, (x - 0.05, -0.16, 0.66), RED, (90, 0, 0), 8),
              cyl(0.012, 0.006, (x + 0.05, -0.16, 0.66), RED, (90, 0, 0), 8),
              tri((x + 0.04, -0.158, 0.9), (90, 0, 0))]
        # rodilla adelantada con rodillera
        L += [cyl(0.07, 0.16, (x, -0.04, 0.56), RUST, (0, 90, 0), 14, 0.01),
              armor((0.15, 0.09, 0.15), (x, -0.12, 0.57), ARM, 0.04, rot=(-20, 0, 0), segs=1)]
        # canilla digitigrada: baja hacia atras hasta el tobillo alto; piston hidraulico detras
        sh = armor((0.13, 0.15, 0.4), (x, 0.06, 0.37), ARM, 0.04, rot=(-24, 0, 0), segs=1)
        L += [sh,
              box((0.135, 0.155, 0.03), (x, 0.045, 0.42), ACC, 0.01, rot=(-24, 0, 0)),
              cyl(0.022, 0.34, (x, 0.14, 0.38), STEEL, (-30, 0, 0), 10),
              cyl(0.032, 0.18, (x, 0.12, 0.45), FR, (-30, 0, 0), 18),
              cyl(0.05, 0.14, (x, 0.13, 0.17), RUST, (0, 90, 0), 16, 0.01)]
        # pie de garra: empeine largo, dos dedos, espolon trasero
        L += [armor((0.1, 0.18, 0.08), (x, 0.03, 0.09), RUST, 0.025),
              armor((0.08, 0.2, 0.05), (x - 0.045, -0.13, 0.03), ARM, 0.02, rot=(0, 0, 6)),
              armor((0.08, 0.2, 0.05), (x + 0.045, -0.13, 0.03), ARM, 0.02, rot=(0, 0, -6)),
              armor((0.07, 0.12, 0.045), (x, 0.17, 0.03), ARM, 0.02, rot=(-10, 0, 0))]
    # pelvis angular y faldon
    p += [armor((0.36, 0.26, 0.17), (0, 0, 1.07), FR, 0.04),
          cyl(0.04, 0.44, (0, 0.0, 1.0), FR, (0, 90, 0), 18),
          armor((0.2, 0.08, 0.2), (0, -0.14, 1.0), ARM, 0.04, rot=(10, 0, 0), segs=1),
          box((0.2, 0.08, 0.035), (0, -0.15, 1.06), ACC, 0.01, rot=(10, 0, 0))]
    for sx in (-1, 1):
        p.append(armor((0.08, 0.24, 0.2), (sx * 0.22, 0, 1.06), ARM, 0.03, rot=(0, -sx * 10, 0)))
    # cintura de esqueleto: columna, dos pistones, cables
    p += [cyl(0.055, 0.34, (0, 0.03, 1.3), FR, n=14),
          cyl(0.07, 0.04, (0, 0.03, 1.2), STEEL, n=14),
          cyl(0.07, 0.04, (0, 0.03, 1.32), STEEL, n=14)]
    for sx in (-1, 1):
        p += [cyl(0.02, 0.3, (sx * 0.12, -0.02, 1.28), STEEL, (0, sx * 12, 0), 10),
              cyl(0.03, 0.14, (sx * 0.13, -0.02, 1.2), FR, (0, sx * 12, 0), 18),
              tube([(sx * 0.09, 0.08, 1.12), (sx * 0.14, 0.1, 1.28), (sx * 0.1, 0.08, 1.45)], 0.014, RUBBER)]
    # torso en cuna (ancho arriba), placas pectorales con ranuras luminosas, joroba trasera
    ch = armor((0.58, 0.36, 0.34), (0, 0.02, 1.62), FR, 0.06, groove=None)
    _taper(ch, 0.45)
    p.append(ch)
    for sx in (-1, 1):
        p += [armor((0.27, 0.09, 0.24), (sx * 0.14, -0.165, 1.63), ARM, 0.04, rot=(-12, 0, sx * 10), segs=1),
              box((0.08, 0.02, 0.025), (sx * 0.12, -0.222, 1.6), VIS, 0.006, rot=(-12, 0, sx * 10))]
    p += [armor((0.08, 0.1, 0.3), (0, -0.15, 1.6), FR, 0.02, rot=(-12, 0, 0)),          # esternon
          armor((0.34, 0.14, 0.1), (0, -0.04, 1.44), FR, 0.03),                           # diafragma: torso -> columna
          armor((0.4, 0.3, 0.22), (0, 0.2, 1.7), ARM, 0.06, rot=(15, 0, 0), segs=1),
          box((0.41, 0.31, 0.03), (0, 0.21, 1.66), ACC, 0.01, rot=(15, 0, 0)),
          box((0.12, 0.02, 0.05), (0.12, -0.215, 1.72), PAPER, 0.004, rot=(-12, 0, 10)),
          tri((-0.12, -0.215, 1.73), (78, 0, -10))]
    # gorguera: collar blindado sobre el torso donde encaja el cuello (la cabeza ya no flota)
    p += [cyl(0.11, 0.08, (0, 0.0, 1.8), FR, n=16, bev=0.012),
          cyl(0.085, 0.05, (0, 0.0, 1.86), STEEL, n=16, bev=0.006),
          armor((0.3, 0.2, 0.06), (0, 0.04, 1.78), ARM, 0.025, segs=1)]
    for sx in (-1, 1):
        p.append(tube([(sx * 0.07, 0.07, 1.78), (sx * 0.08, 0.06, 1.86), (sx * 0.05, 0.04, 1.93)], 0.012, RUBBER))
    # baston de choque cruzado en la espalda (como el arma de la referencia)
    p += [cyl(0.022, 1.3, (0.0, 0.33, 1.55), FR, (0, 38, 0), 18),
          cyl(0.035, 0.2, (0.36, 0.33, 2.0), ARM, (0, 38, 0), 10),
          cyl(0.03, 0.06, (0.43, 0.33, 2.09), RED, (0, 38, 0), 10),
          armor((0.06, 0.06, 0.1), (0.0, 0.3, 1.55), FR, 0.01, rot=(0, 38, 0))]
    # hombreras grandes en capas (quedan en el torso)
    for sx in (-1, 1):
        x = sx * 0.42
        p += [sphere(0.08, (sx * 0.34, 0.0, 1.7), FR, (1, 1, 1), 14, 8),
              cyl(0.05, 0.26, (sx * 0.38, 0.0, 1.6), FR, (0, 90, 0), 18),        # eje del hombro hasta el brazo
              armor((0.16, 0.2, 0.16), (sx * 0.3, 0.0, 1.6), FR, 0.03),            # caja del actuador
              cyl(0.016, 0.22, (sx * 0.36, 0.09, 1.52), STEEL, (0, 70 * sx, 0), 8),
              armor((0.28, 0.36, 0.2), (x, 0.0, 1.82), PRIM if sx < 0 else ARM, 0.06, rot=(0, -sx * 20, 0), segs=1),
              armor((0.24, 0.38, 0.22), (x + sx * 0.06, 0.0, 1.66), ARM, 0.06, rot=(0, -sx * 8, 0), segs=1),
              box((0.25, 0.385, 0.035), (x + sx * 0.06, 0.0, 1.6), ACC, 0.01, rot=(0, -sx * 8, 0)),
              cyl(0.012, 0.006, (x + sx * 0.08, -0.195, 1.7), RED, (90, 0, 0), 8),
              tri((x + sx * 0.02, -0.188, 1.84), (90, 0, 0))]
    p += [cyl(0.008, 0.3, (0.3, 0.12, 2.05), STEEL, n=6), cyl(0.008, 0.2, (0.34, 0.12, 2.0), STEEL, n=6)]
    # brazos largos: bastidor + placa exterior, codo, antebrazo blindado con franja, mano
    for sx in (-1, 1):
        x = sx * 0.5
        a = arms[sx] = []
        a += [cyl(0.045, 0.42, (x, 0.0, 1.45), FR, n=12),
              cyl(0.075, 0.12, (x, 0.0, 1.6), FR, (0, 90, 0), 14, 0.01),     # rotula del hombro (en el pivote)
              armor((0.14, 0.16, 0.24), (x + sx * 0.012, 0.0, 1.4), ARM, 0.035, segs=1),
              sphere(0.06, (x, 0.0, 1.24), FR, (1, 1, 1), 12, 6),
              cyl(0.016, 0.3, (x - sx * 0.04, 0.05, 1.08), STEEL, n=8)]
        fa = armor((0.15, 0.17, 0.38), (x, -0.01, 1.04), ARM, 0.045, segs=1)
        _taper(fa, -0.2)
        a += [fa,
              box((0.155, 0.175, 0.035), (x, -0.01, 1.14), ACC, 0.01),
              box((0.03, 0.12, 0.24), (x + sx * 0.075, -0.01, 1.02), FR, 0.01),
              armor((0.11, 0.1, 0.1), (x, -0.02, 0.8), FR, 0.025)]
        for fx in (-0.035, 0.0, 0.035):
            a.append(box((0.026, 0.03, 0.1), (x + fx, -0.05, 0.71), FR, 0.01, rot=(15, 0, 0)))
            a.append(armor((0.028, 0.032, 0.04), (x + fx, -0.055, 0.76), ARM, 0.008, rot=(15, 0, 0)))
        a.append(box((0.03, 0.035, 0.08), (x - sx * 0.06, -0.04, 0.76), FR, 0.01, rot=(0, sx * 25, 0)))
    # cabeza chica tipo yelmo: craneo facetado, cara oscura con visor en T luminoso, cresta ambar
    hd = [cyl(0.055, 0.16, (0, 0.0, 1.9), FR, n=14),
          cyl(0.062, 0.025, (0, 0.0, 1.95), STEEL, n=14),
          cyl(0.062, 0.025, (0, 0.0, 1.87), STEEL, n=14),
          cyl(0.02, 0.12, (0.05, 0.03, 1.9), STEEL, n=8),
          armor((0.18, 0.26, 0.22), (0, 0.01, 2.03), ARM, 0.05, segs=1),
          # (23-11) cara mecanica: hueco oscuro con rejilla de barras de acero (boca), postes laterales,
          # mentonera, visor de una ranura bajo una ceja blindada y pistones de mejilla
          box((0.13, 0.035, 0.15), (0, -0.112, 1.975), GROOVE, 0.004),
          box((0.118, 0.01, 0.02), (0, -0.131, 2.026), VIS, 0.003),
          armor((0.17, 0.06, 0.032), (0, -0.122, 2.056), ARM, 0.012, rot=(16, 0, 0), groove=None),
          armor((0.135, 0.05, 0.028), (0, -0.118, 1.905), ARM, 0.01, rot=(-22, 0, 0), groove=None),
          armor((0.15, 0.03, 0.012), (0, -0.124, 2.006), FR, 0.004, groove=None),
          box((0.05, 0.22, 0.04), (0, 0.0, 2.13), ACC, 0.012)]
    for k in range(5):
        hd.append(cyl(0.0058, 0.104, (0, -0.134, 1.932 + k * 0.0145), STEEL, (0, 90, 0), 12))
    for sx in (-1, 1):
        hd += [armor((0.02, 0.04, 0.095), (sx * 0.06, -0.122, 1.962), FR, 0.005, groove=None),
               cyl(0.009, 0.035, (sx * 0.082, -0.1, 1.935), FR, (60, 0, 0), 18),
               bar_g((sx * 0.082, -0.1, 1.935), (sx * 0.1, -0.03, 1.99), 0.0045, STEEL),
               cyl(0.007, 0.012, (sx * 0.06, -0.143, 1.92), RUST, (90, 0, 0), 6)]
    for sx in (-1, 1):
        hd += [armor((0.04, 0.14, 0.12), (sx * 0.115, 0.0, 2.0), FR, 0.015),
               cyl(0.02, 0.01, (sx * 0.138, -0.02, 2.02), RED, (0, 90, 0), 10)]
    # ---- mini detalles (pedido 15-11): pernos, lineas de panel, rejillas, mangueras hidraulicas, rotulos

    def bolt(lst, loc, axis='y', r=0.008):
        rot = {'y': (90, 0, 0), 'x': (0, 90, 0), 'z': (0, 0, 0)}[axis]
        lst.append(cyl(r, 0.008, loc, STEEL, rot, 6))

    def vent(lst, loc, w, n, step, axis='y', rot=(0, 0, 0)):
        for k in range(n):
            z = loc[2] + (k - (n - 1) / 2) * step
            sz = (w, 0.006, 0.008) if axis == 'y' else (0.006, w, 0.008)
            lst.append(box(sz, (loc[0], loc[1], z), GROOVE, 0.002, rot=rot))

    # pecho: pernos en las esquinas de cada placa y una linea de panel vertical
    for sx in (-1, 1):
        for bx, bz in ((0.07, 0.09), (0.21, 0.09), (0.07, -0.09), (0.21, -0.09)):
            bolt(p, (sx * bx, -0.222 - 0.02 * (bz < 0), 1.63 + bz))
        p.append(box((0.006, 0.006, 0.2), (sx * 0.2, -0.223, 1.63), GROOVE, 0.002, rot=(-12, 0, 0)))
    # rejilla de disipacion y dos mangueras en la joroba de la espalda
    vent(p, (0, 0.34, 1.72), 0.26, 6, 0.025, rot=(15, 0, 0))
    for sx in (-1, 1):
        p.append(tube([(sx * 0.12, 0.3, 1.82), (sx * 0.26, 0.24, 1.9), (sx * 0.36, 0.1, 1.86)], 0.014, RUBBER))
        p.append(cyl(0.02, 0.03, (sx * 0.12, 0.3, 1.82), STEEL, n=8))
    # pelvis y faldon: pernos
    for bx in (-0.07, 0.07):
        bolt(p, (bx, -0.18, 1.04), 'y', 0.007)
    # hombreras: pernos y linea de panel
    for sx in (-1, 1):
        x = sx * 0.42
        for by in (-0.13, 0.0, 0.13):
            bolt(p, (x + sx * 0.02, by, 1.925), 'z', 0.009)
        p.append(box((0.006, 0.36, 0.006), (x + sx * 0.08, 0.0, 1.91), GROOVE, 0.002))
    for sx in (-1, 1):
        L = legs[sx]
        x = sx * 0.17
        # muslo: linea de panel, pernos, placa de identificacion
        L.append(box((0.006, 0.006, 0.3), (x - sx * 0.02, -0.157, 0.82), GROOVE, 0.002))
        for bz in (0.95, 0.68):
            bolt(L, (x + 0.06, -0.15, bz))
            bolt(L, (x - 0.06, -0.15, bz))
        L.append(box((0.07, 0.004, 0.035), (x + 0.045, -0.158, 0.78), PAPER, 0.001))
        # canilla: manguera hidraulica del piston y pernos de la rodillera
        L.append(tube([(x + sx * 0.05, 0.1, 0.62), (x + sx * 0.08, 0.16, 0.48), (x + sx * 0.06, 0.18, 0.25)], 0.01, RUBBER))
        bolt(L, (x - 0.04, -0.17, 0.6))
        bolt(L, (x + 0.04, -0.17, 0.6))
        vent(L, (x, 0.0, 0.35), 0.09, 4, 0.03, rot=(-24, 0, 0))
    for sx in (-1, 1):
        A = arms[sx]
        x = sx * 0.5
        # antebrazo: ranuras de ventilacion por fuera, pernos y manguera hacia la mano
        for k in range(4):
            A.append(box((0.006, 0.09, 0.012), (x + sx * 0.091, -0.01, 0.96 + k * 0.035), GROOVE, 0.002))
        for bz in (1.2, 0.88):
            bolt(A, (x, -0.098, bz))
        A.append(tube([(x - sx * 0.05, 0.06, 1.18), (x - sx * 0.07, 0.07, 1.0), (x - sx * 0.04, 0.03, 0.84)], 0.009, RUBBER))
        bolt(A, (x + sx * 0.09, 0.0, 1.5), 'x')
        bolt(A, (x + sx * 0.09, 0.0, 1.36), 'x')
    # cabeza: rejillas laterales, pernos de la visera, antena corta
    for sx in (-1, 1):
        for k in range(3):
            hd.append(box((0.004, 0.08, 0.008), (sx * 0.137, 0.04, 1.98 + k * 0.02), GROOVE, 0.002))
        bolt(hd, (sx * 0.07, -0.152, 2.06), 'y', 0.006)
    hd += [cyl(0.006, 0.14, (-0.06, 0.1, 2.18), STEEL, n=6), sphere(0.01, (-0.06, 0.1, 2.25), RED, (1, 1, 1), 6, 4)]
    prop('robot_guardia', p, [('cabeza', hd, (0, 0, 1.88)),
                              ('pierna_i', legs[-1], (-0.17, 0, 1.0)), ('pierna_d', legs[1], (0.17, 0, 1.0)),
                              ('brazo_i', arms[-1], (-0.5, 0, 1.6)), ('brazo_d', arms[1], (0.5, 0, 1.6))])


def safety_stand():
    """(23-11) Punto de seguridad de faena (reemplaza el tablero de fichas, pedido del usuario): dos pies de
    perfil cuadrado de 40 mm con placa base y pernos, panel de aluminio compuesto de 0,9 x 1,2 m con el impreso
    laminado (prevencion de riesgos real), marco con cantonera, techito de chapa plegada contra el polvo,
    portafolletos con tripticos y abajo el control de fichas de la mina (ganchos y fichas de bronce). Frente = -Y."""
    GAL = mat('galv', '#A9ADAE', 0.45, 0.85)
    PRINT = mat('stand_print', '#FFFFFF', 0.45)
    FR = mat('stand_frame', '#2A2D2E', 0.5, 0.6)
    BRASS = mat('brass', '#B08A3E', 0.35, 0.9)
    p = []
    for sx in (-1, 1):
        x = sx * 0.5
        p += [box((0.04, 0.04, 2.05), (x, 0, 1.025), FR, 0.004),
              box((0.3, 0.36, 0.01), (x, 0, 0.005), FR, 0.003),
              box((0.04, 0.3, 0.04), (x, 0, 0.03), FR, 0.004)]
        for by in (-0.13, 0.13):
            p.append(cyl(0.012, 0.012, (x + 0.1, by, 0.016), STEEL, n=6))
            p.append(cyl(0.012, 0.012, (x - 0.1, by, 0.016), STEEL, n=6))
    # panel y su marco de aluminio
    p += [box((0.96, 0.012, 1.26), (0, -0.01, 1.15), GAL, 0.004),
          print_quad(0.9, 1.2, (0, -0.0175, 1.15), '-y', PRINT, (0, 0, 1, 1))]
    for zz in (0.52, 1.78):
        p.append(box((0.98, 0.03, 0.025), (0, -0.012, zz), GAL, 0.004))
    for xx in (-0.485, 0.485):
        p.append(box((0.025, 0.03, 1.28), (xx, -0.012, 1.15), GAL, 0.004))
    # techito de chapa plegada (dos aguas leves) con goterones
    for sy, rx in ((-1, 14), (1, -14)):
        p.append(box((1.12, 0.17, 0.006), (0, sy * 0.08, 2.08 - 0.015), GAL, 0.002, rot=(rx, 0, 0)))
    p.append(box((1.12, 0.02, 0.02), (0, 0, 2.09), GAL, 0.003))
    # portafolletos de acrilico en el pie derecho con tripticos
    p += [box((0.16, 0.06, 0.24), (0.6, -0.03, 1.2), GLASS, 0.003),
          box((0.14, 0.012, 0.21), (0.6, -0.03, 1.21), mat('flyer', '#2E7A4C', 0.6), 0.001),
          box((0.14, 0.006, 0.2), (0.6, -0.045, 1.205), PAPER, 0.001)]
    # control de fichas: tablero de 0,9 x 0,26 con dos columnas de ganchos
    p.append(box((0.9, 0.02, 0.28), (0, -0.01, 0.34), FR, 0.004))
    for k in range(14):
        col = k // 7
        x = -0.4 + col * 0.46 + (k % 7) * 0.055
        p.append(cyl(0.003, 0.03, (x, -0.035, 0.4), STEEL, (90, 0, 0), 6))
        if col == 1 and k % 7 != 6:              # 6 fichas colgadas en INTERIOR MINA
            p.append(cyl(0.017, 0.003, (x, -0.047, 0.375), BRASS, (90, 0, 0), 18))
        elif col == 0:
            p.append(cyl(0.017, 0.003, (x, -0.047, 0.375), BRASS, (90, 0, 0), 18))
    p.append(cyl(0.017, 0.003, (0.35, -0.047, 0.29), BRASS, (90, 0, 0), 18))     # la ficha 13, suelta abajo
    prop('stand_seguridad', p)


def ppe_rack():
    """Perchero de EPP del jefe de mina: plancha perforada apernada al muro, riel superior con cuatro
    ganchos de acero doblados (tubo curvo), repisa para el casco, porta-rotulo y dos tacos de anclaje.
    Frente = -Y (cara que se ve). Pivote en el centro de la plancha, a ras del muro."""
    W, H = 1.2, 0.8
    p = [box((W, 0.02, H), (0, -0.01, 0), FRIO, 0.006),
         box((W + 0.04, 0.035, 0.05), (0, -0.03, H / 2 - 0.04), STEELD, 0.008),
         box((W + 0.04, 0.035, 0.05), (0, -0.03, -H / 2 + 0.04), STEELD, 0.008)]
    for x in (-W / 2 + 0.06, W / 2 - 0.06):
        for z in (H / 2 - 0.04, -H / 2 + 0.04):
            p.append(cyl(0.012, 0.012, (x, -0.05, z), STEEL, (90, 0, 0), 8))
    for k, x in enumerate((-0.45, -0.15, 0.15, 0.45)):
        p.append(tube([(x, -0.045, 0.3), (x, -0.12, 0.28), (x, -0.15, 0.34), (x, -0.135, 0.37)], 0.009, STEEL))
        p.append(box((0.05, 0.02, 0.05), (x, -0.045, 0.3), STEELD, 0.006))
    # repisa con baranda chica
    p += [box((0.4, 0.22, 0.015), (0.3, -0.12, -0.12), GALV, 0.004),
          box((0.4, 0.012, 0.04), (0.3, -0.23, -0.1), GALV, 0.003),
          box((0.012, 0.2, 0.12), (0.12, -0.12, -0.18), STEELD, 0.003),
          box((0.012, 0.2, 0.12), (0.48, -0.12, -0.18), STEELD, 0.003),
          box((0.3, 0.008, 0.07), (-0.3, -0.025, -0.25), PAPER, 0.002),
          box((0.32, 0.01, 0.09), (-0.3, -0.021, -0.25), STEELD, 0.002)]
    prop('perchero_epp', p)


def self_rescuer():
    """Autorrescatador de oxigeno quimico (referencia: equipos de 60 min que lleva cada minero): estuche de
    acero inoxidable con tapa naranja de cierre, banda de sello de goma, pestana roja de apertura, asa,
    etiqueta impresa y presilla de cinturon. Pivote en la base."""
    p = []
    _rescuer_unit(0, 0, 0, p)
    prop('autorrescatador', p)


def rescuer_shelf():
    """Estante de autorrescatadores junto al control: bastidor de perfiles con bandejas y nueve estuches
    (falta uno arriba: lo tomo alguien del turno C). Frente = -Y; pivote en el piso, contra el muro."""
    W, D = 1.1, 0.3
    p = []
    for x in (-W / 2, W / 2):
        for y in (-D / 2 + 0.02, D / 2 - 0.02):
            p.append(box((0.035, 0.035, 1.5), (x, y, 0.75), STEELD, 0.004))
    for z in (0.35, 0.8, 1.25):
        p.append(box((W, D, 0.02), (0, 0, z), GALV, 0.004))
        p.append(box((W, 0.012, 0.05), (0, -D / 2, z + 0.02), HAZ, 0.003))
    for row, z in enumerate((0.81, 0.36)):
        for k in range(5):
            if row == 0 and k == 1:
                continue
            _rescuer_unit(-0.42 + k * 0.21, -0.02, z, p)
    prop('estante_autorrescatador', p)


def emergency_phone():
    """Telefono de emergencia minero (referencia: telefonos industriales estancos de faena): caja amarilla
    con capucha acustica, auricular de verdad (auricular y microfono en copas, mango con agarre) colgado en
    su horquilla de acero, cordon blindado en espiral que entra a la caja por un prensaestopa (ya no la
    atraviesa), teclado de acero 3x4, boton rojo de llamada, baliza ambar arriba y placa impresa. Frente = -Y."""
    YEL = mat('phone_yellow', '#E0A21A', 0.5)
    LB = mat('labels', '#FFFFFF', 0.55)
    p = [box((0.32, 0.16, 0.46), (0, -0.08, 0), YEL, 0.025, segs=3),
         shell((0.4, 0.56, 0.26), (0, -0.13, 0.03), YEL, 0.012, 0.03, True, (90, 0, 0)),
         box((0.3, 0.012, 0.44), (0, -0.162, 0), STEELD, 0.006),                         # placa frontal
         print_quad(0.22, 0.11, (0.0, -0.1695, 0.16), '-y', LB, LBL('phone'))]
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.append(cyl(0.006, 0.006, (sx * 0.135, -0.169, sz * 0.205), STEEL, (90, 0, 0), 6))
    # horquilla: dos ganchos de acero donde descansa el auricular
    HX = -0.07
    for z in (0.085, -0.075):
        p += [box((0.07, 0.035, 0.012), (HX, -0.185, z), STEEL, 0.004),
              box((0.012, 0.02, 0.03), (HX - 0.03, -0.2, z + 0.012), STEEL, 0.003),
              box((0.012, 0.02, 0.03), (HX + 0.03, -0.2, z + 0.012), STEEL, 0.003)]
    # auricular: copa del oido arriba, mango, copa del microfono abajo
    hs = [loft_round([((HX, -0.214, 0.15), 0.05, 0.03), ((HX, -0.214, 0.115), 0.064, 0.045), ((HX, -0.212, 0.085), 0.062, 0.042),
                      ((HX, -0.208, 0.06), 0.036, 0.032), ((HX, -0.206, 0.0), 0.034, 0.03), ((HX, -0.208, -0.055), 0.036, 0.032),
                      ((HX, -0.212, -0.08), 0.062, 0.042), ((HX, -0.214, -0.11), 0.064, 0.045), ((HX, -0.214, -0.14), 0.05, 0.03)],
                     RUBBER, side=(1, 0, 0), n=14, power=2.6, subd=2)]
    for z in (0.112, -0.108):
        hs.append(cyl(0.022, 0.006, (HX, -0.192, z), CARBON, (90, 0, 0), 16))
        for k in range(4):
            hs.append(box((0.026, 0.002, 0.002), (HX, -0.1885, z - 0.009 + k * 0.006), STEELD, 0.0))
    for k in range(5):
        hs.append(box((0.036, 0.004, 0.003), (HX, -0.2235, -0.03 + k * 0.014), CARBON, 0.001))
    p += hs
    # cordon blindado en espiral: baja del microfono y entra al prensaestopa de la placa
    hel = []
    for i in range(36):
        a = i * 0.7
        hel.append((HX + math.cos(a) * 0.012, -0.205 + math.sin(a) * 0.012, -0.15 - i * 0.0018))
    hel += [(HX + 0.02, -0.2, -0.215), (HX + 0.05, -0.185, -0.205)]
    p.append(tube(hel, 0.0035, STEELD, smooth=False))
    p += [cyl(0.012, 0.022, (HX + 0.055, -0.175, -0.205), STEELD, (90, 0, 0), 10),
          cyl(0.016, 0.006, (HX + 0.055, -0.166, -0.205), STEEL, (90, 0, 0), 6)]
    # teclado 3x4 y boton de llamada
    for r in range(4):
        for c in range(3):
            p.append(box((0.026, 0.01, 0.02), (0.05 + c * 0.032, -0.171, 0.02 - r * 0.028), STEEL, 0.004))
    p += [cyl(0.026, 0.016, (0.082, -0.172, -0.13), ALERTA, (90, 0, 0), 18, 0.004),
          cyl(0.032, 0.006, (0.082, -0.166, -0.13), STEEL, (90, 0, 0), 18)]
    # baliza ambar sobre la capucha y su base
    p += [cyl(0.03, 0.02, (0.0, -0.13, 0.32), STEELD, n=14),
          cyl(0.026, 0.05, (0.0, -0.13, 0.355), mat('beacon_amber', '#E89A1A', 0.25, 0.0, 2.0), n=14, bev=0.012)]
    prop('telefono_emergencia', p)


def first_aid():
    """Gabinete de primeros auxilios: caja de chapa blanca con puerta, cruz roja en relieve, manilla y
    bisagra continua. Frente = -Y."""
    p = [box((0.5, 0.18, 0.6), (0, 0, 0), PLW, 0.02, segs=3),
         box((0.48, 0.012, 0.58), (0, -0.095, 0), PLW, 0.006),
         box((0.2, 0.008, 0.06), (0, -0.104, 0.05), ALERTA, 0.003),
         box((0.06, 0.008, 0.2), (0, -0.104, 0.05), ALERTA, 0.003),
         box((0.02, 0.025, 0.1), (0.2, -0.11, 0.0), STEEL, 0.006),
         box((0.012, 0.012, 0.56), (-0.245, -0.098, 0), STEELD, 0.003),
         box((0.3, 0.006, 0.05), (0, -0.104, -0.2), PAPER, 0.002)]
    prop('botiquin', p)


def basket_stretcher():
    """Camilla de rescate tipo canastillo (Stokes) colgada en su soporte: casco naranjo con forma de cuerpo
    (cabecera ancha y redonda, se angosta hacia los pies) con divisor de piernas, baranda de tubo de acero
    alrededor con asideros, cuatro correas negras con hebillas, almohadilla de cabeza, placa de pies y
    etiqueta de la brigada. Frente = -Y; el largo va en vertical (Z)."""
    ORANGE = mat('orange_plastic', '#C4561E', 0.5)
    LB = mat('labels', '#FFFFFF', 0.55)
    L = 2.0
    # casco: loft por secciones a lo largo del cuerpo (z), con espesor y abierto hacia el frente (-Y)
    secs = [(0.95, 0.4), (0.82, 0.6), (0.55, 0.6), (0.1, 0.56), (-0.4, 0.5), (-0.8, 0.44), (-0.97, 0.38)]
    me = bpy.data.meshes.new('cst')
    bm = bmesh.new()
    rows = []
    NU = 13
    for z, w in secs:
        row = []
        for k in range(NU):
            t = k / (NU - 1)
            ang = pi * t
            x = -math.cos(ang) * w / 2
            y = -0.02 + math.sin(ang) * 0.17        # fondo hacia el muro (+Y)
            row.append(bm.verts.new((x, y - 0.17, z)))
        rows.append(row)
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(NU - 1):
            bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    hull = _link(me, 'cst')
    md = hull.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.008
    md = hull.modifiers.new('Subd', 'SUBSURF')
    md.levels = 1
    md.render_levels = 1
    _setm(hull, ORANGE)
    for poly in hull.data.polygons:
        poly.use_smooth = True
    p = [hull]
    # baranda: borde del casco con tubo de acero (sigue el contorno) y asideros
    rim_l = [(-w / 2, -0.19, z) for z, w in secs]
    rim_r = [(w / 2, -0.19, z) for z, w in reversed(secs)]
    p.append(tube(rim_l + rim_r, 0.012, STEEL, closed=True))
    for z, w in secs[1:-1]:
        for sx in (-1, 1):
            p.append(cyl(0.007, 0.06, (sx * w / 2, -0.165, z), STEEL, (90, 0, 0), 6))
    # divisor de piernas, almohadilla y placa de pies
    p += [box((0.05, 0.1, 0.8), (0, -0.07, -0.55), ORANGE, 0.02),
          box((0.3, 0.05, 0.18), (0, -0.04, 0.78), mat('pad_blue', '#2E4A66', 0.8), 0.03),
          box((0.36, 0.14, 0.012), (0, -0.09, -0.955), STEELD, 0.004)]
    # correas con hebilla
    for z in (0.5, 0.05, -0.35, -0.75):
        w = 0.6
        p.append(box((w + 0.02, 0.008, 0.05), (0, -0.2, z), RUBBER, 0.003))
        p.append(box((0.05, 0.016, 0.06), (0.12, -0.205, z), STEEL, 0.004))
        p.append(box((0.03, 0.017, 0.035), (0.12, -0.206, z), STEELD, 0.002))
    p.append(print_quad(0.26, 0.13, (0.0, -0.059, 0.42), '-y', LB, LBL('stretcher')))
    # soporte de muro: dos ganchos donde cuelga
    for z in (0.72, -0.72):
        p.append(box((0.5, 0.05, 0.05), (0, 0.02, z), STEELD, 0.008))
        for sx in (-1, 1):
            p.append(tube([(sx * 0.22, 0.03, z), (sx * 0.22, -0.06, z), (sx * 0.22, -0.08, z + 0.05)], 0.008, STEELD, smooth=False))
    prop('camilla', p)


def LBLsub(name, t0, t1):
    """Franja horizontal de una celda de etiquetas: t0..t1 son fracciones desde ARRIBA de la celda."""
    u0, vb, u1, vt = LBL(name)
    h = vt - vb
    return (u0, vt - t1 * h, u1, vt - t0 * h)


def fire_cabinet():
    """Gabinete de red humeda (referencia: gabinetes de 25 mm x 30 m de faena chilena, 23-11): caja de
    chapa de 1,2 mm pintada roja (la pintura gastada la pone el juego), puerta con marco de 5 cm y vidrio
    grande, dos bisagras de piano, manilla con chapa triangular; adentro el carrete abatible con la manguera
    semirrigida roja en espiral, piton de chorro/neblina colgando en su soporte y la valvula de bola de bronce
    alimentada por arriba (la caneria de agua del pasillo baja hasta la copla). Franja 'RED HUMEDA' impresa
    arriba y adhesivo de instrucciones en el vidrio. Frente = -Y."""
    RED = mat('cab_red', '#A3221B', 0.5, 0.2)
    BR = mat('brass', '#B08A3E', 0.35, 0.9)
    HOSE = mat('hose_red', '#8E1D16', 0.65)
    LB = mat('labels', '#FFFFFF', 0.55)
    W, D, H = 0.72, 0.24, 0.82
    # open_box abre hacia +Y; se gira para que la boca quede al frente (-Y). Antes la tapa cerrada quedaba
    # adelante y tapaba el vidrio y el carrete: solo se veia una caja roja lisa
    caja = open_box((W, D, H), (0, 0, 0), RED, 0.012, 0.005)
    caja.rotation_euler = (0, 0, math.pi)
    p = [caja]
    # puerta: marco de 5 cm en todo el borde y un pliegue de refuerzo, vidrio grande algo hundido
    door = []
    fy = -D / 2 - 0.012
    FW = 0.05
    door += [box((W + 0.01, 0.018, FW), (0, fy, H / 2 - FW / 2), RED, 0.004),
             box((W + 0.01, 0.018, FW + 0.03), (0, fy, -H / 2 + (FW + 0.03) / 2), RED, 0.004),
             box((FW, 0.018, H - 0.02), (-W / 2 + FW / 2, fy, 0), RED, 0.004),
             box((FW, 0.018, H - 0.02), (W / 2 - FW / 2, fy, 0), RED, 0.004),
             box((W - 2 * FW + 0.01, 0.006, 0.012), (0, fy - 0.009, H / 2 - FW - 0.004), RED, 0.002),
             box((W - 2 * FW + 0.01, 0.004, H - 2 * FW - 0.03), (0, fy + 0.004, 0.015), GLASS, 0.001)]
    # franja RED HUMEDA impresa sobre el marco de arriba y adhesivo de instrucciones en el vidrio
    door.append(print_quad(0.46, 0.046, (0, fy - 0.0095, H / 2 - FW / 2), '-y', LB, LBLsub('red_humeda', 0.0, 0.36)))
    door.append(print_quad(0.3, 0.088, (0, fy + 0.0015, -0.22), '-y', LB, LBLsub('red_humeda', 0.4, 1.0)))
    # manilla con chapa triangular (llave de bombero) a la derecha, bisagras de piano a la izquierda
    door += [box((0.035, 0.012, 0.11), (W / 2 - 0.025, fy - 0.012, 0.0), STEELD, 0.004),
             cyl(0.012, 0.02, (W / 2 - 0.025, fy - 0.02, 0.02), STEEL, (90, 0, 0), 3),
             box((0.016, 0.03, 0.07), (W / 2 - 0.025, fy - 0.03, -0.03), STEEL, 0.006)]
    for zz in (H / 2 - 0.14, -H / 2 + 0.14):
        door.append(cyl(0.009, 0.14, (-W / 2 - 0.004, fy + 0.006, zz), STEEL, n=12))
    p += door
    # carrete abatible: brazo al costado, eje, platos y la manguera en espiral (vueltas que bajan de radio)
    hub_y = 0.0
    p += [cyl(0.012, 0.22, (-0.27, 0.06, 0.12), STEELD, (0, 90, 0), 10),
          cyl(0.05, 0.16, (0, hub_y, 0.06), STEELD, (90, 0, 0), 18, 0.004),
          cyl(0.24, 0.006, (0, hub_y + 0.085, 0.06), RED, (90, 0, 0), 32, 0.002),
          cyl(0.07, 0.006, (0, hub_y - 0.085, 0.06), RED, (90, 0, 0), 20, 0.002)]
    coil = []
    turns = 5.5
    for k in range(int(turns * 36) + 1):
        a = k / 36 * math.tau
        layer = k / 36
        r = 0.215 - (layer % 2.75) * 0.0  # radio exterior parejo
        y = -0.065 + (layer / turns) * 0.13
        rr = 0.21 - 0.028 * (k // 72)
        coil.append((math.cos(a) * rr, y, 0.06 + math.sin(a) * rr))
    p.append(tube(coil, 0.0135, HOSE, 8, smooth=False))
    # punta de la manguera: baja al piton que cuelga de su soporte
    p += [tube([coil[-1], (0.24, -0.08, -0.12), (0.22, -0.085, -0.25)], 0.0135, HOSE, 8),
          cyl(0.02, 0.05, (0.22, -0.085, -0.28), BR, n=12),
          cyl(0.024, 0.11, (0.22, -0.085, -0.355), mat('nozzle_black', '#1A1A1A', 0.6), n=14, r2=0.016),
          box((0.06, 0.05, 0.012), (0.22, -0.06, -0.29), STEELD, 0.003)]
    # alimentacion: valvula de bola de bronce arriba a la izquierda, entra por el techo del gabinete
    p += [cyl(0.02, 0.12, (-0.25, 0.02, H / 2 - 0.02), BR, n=12),
          sphere(0.03, (-0.25, 0.02, H / 2 - 0.1), BR, (1, 1, 1), 14, 8),
          box((0.09, 0.012, 0.012), (-0.2, 0.02, H / 2 - 0.1), mat('valve_red', '#B0261E', 0.5), 0.004),
          tube([(-0.25, 0.02, H / 2 - 0.13), (-0.25, 0.02, H / 2 - 0.2), (-0.14, 0.0, 0.2), (-0.05, 0.0, 0.12)], 0.0135, HOSE, 8)]
    prop('gabinete_incendio', p)


def gas_sensor():
    """Sensor fijo de gases (CO / O2 / CH4) con pantalla, cabezal difusor bajo la caja, prensaestopa y
    luz de estado. Frente = -Y."""
    p = [box((0.2, 0.09, 0.28), (0, 0, 0), PLW, 0.02, segs=3),
         box((0.15, 0.006, 0.08), (0, -0.047, 0.06), SCREEN, 0.004),
         cyl(0.035, 0.07, (0, 0, -0.17), CARBON, n=14, bev=0.01),
         cyl(0.04, 0.02, (0, 0, -0.21), STEELD, n=14),
         cyl(0.012, 0.03, (0.06, 0, -0.15), CARBON, n=8),
         cyl(0.012, 0.006, (0.06, -0.047, -0.06), LAMPR, (90, 0, 0), 10),
         box((0.12, 0.004, 0.025), (0, -0.047, -0.03), PAPER, 0.002)]
    prop('sensor_gas', p)


def transformer():
    """Subestacion movil de interior: transformador seco en gabinete con radiadores de aletas a los
    costados, aisladores en el techo, celdas de conexion y patines. Frente = -Y; pivote en el piso."""
    p = [box((1.3, 0.9, 1.4), (0, 0, 0.82), FRIO, 0.02),
         box((1.4, 1.0, 0.12), (0, 0, 0.06), STEELD, 0.01),
         box((1.32, 0.92, 0.05), (0, 0, 1.54), STEELD, 0.01)]
    for sx in (-1, 1):
        fin = box((0.16, 0.012, 1.1), (sx * 0.74, -0.38, 0.8), FRIO, 0.002)
        array(fin, 16, (0, 0.05, 0))
        p.append(fin)
    for x in (-0.35, 0.0, 0.35):
        p.append(cyl(0.05, 0.24, (x, 0.15, 1.68), PLW, n=12, bev=0.01))
        for z in (1.6, 1.66, 1.72):
            p.append(cyl(0.065, 0.015, (x, 0.15, z), PLW, n=12))
    p += [box((1.0, 0.02, 0.6), (0, -0.46, 0.95), STEELD, 0.006),
          box((0.36, 0.006, 0.24), (0, -0.475, 1.1), HAZ, 0.002),
          box((0.14, 0.02, 0.05), (0.38, -0.475, 0.85), STEEL, 0.004)]
    for k in range(5):
        p.append(box((0.9, 0.008, 0.012), (0, -0.475, 0.55 - k * 0.04), CARBON, 0.002))
    prop('transformador', p)


def whiteboard():
    """Pizarra de turno: superficie blanca en marco de aluminio, bandeja de plumones con tres plumones
    y un borrador. Frente = -Y."""
    WB = mat('whiteboard', '#E4E2DA', 0.25)
    p = [box((1.4, 0.02, 0.9), (0, -0.01, 0), WB, 0.002),
         box((1.44, 0.03, 0.03), (0, -0.015, 0.465), GALV, 0.004),
         box((1.44, 0.03, 0.03), (0, -0.015, -0.465), GALV, 0.004),
         box((0.03, 0.03, 0.96), (-0.715, -0.015, 0), GALV, 0.004),
         box((0.03, 0.03, 0.96), (0.715, -0.015, 0), GALV, 0.004),
         box((0.8, 0.07, 0.02), (0.2, -0.05, -0.48), GALV, 0.004),
         box((0.8, 0.012, 0.03), (0.2, -0.08, -0.465), GALV, 0.003),
         box((0.12, 0.05, 0.035), (0.45, -0.05, -0.455), CARBON, 0.008)]
    for k, m in enumerate((CARBON, ALERTA, PLB)):
        p.append(cyl(0.008, 0.12, (0.0 + k * 0.05, -0.05, -0.462), m, (0, 90, 0), 8))
    prop('pizarra', p)


def tag_board():
    """Tablero de fichas del control de acceso: tablero de madera con dos campos (SUPERFICIE / INTERIOR
    MINA), ganchos en grilla y fichas de laton con numero. Las fichas del turno C cuelgan en INTERIOR.
    Frente = -Y."""
    BR = mat('brass', '#B08A3E', 0.35, 0.9)
    p = [box((1.0, 0.025, 0.7), (0, -0.0125, 0), WOOD, 0.006),
         box((1.04, 0.03, 0.04), (0, -0.015, 0.37), STEELD, 0.005),
         box((0.46, 0.006, 0.05), (-0.25, -0.028, 0.31), PLW, 0.002),
         box((0.46, 0.006, 0.05), (0.25, -0.028, 0.31), ALERTA, 0.002),
         box((0.01, 0.006, 0.6), (0, -0.028, 0.0), CARBON, 0.002)]
    rng_on = [(0, 1), (1, 3), (2, 0), (2, 2), (3, 1), (3, 4)]          # fichas en INTERIOR (turno C)
    for side in (0, 1):
        for r in range(4):
            for c in range(5):
                x = (-0.45 if side == 0 else 0.05) + c * 0.085
                z = 0.2 - r * 0.13
                p.append(cyl(0.004, 0.025, (x, -0.035, z), STEEL, (90, 0, 0), 6))
                hang = (side == 1 and (r, c) in rng_on) or (side == 0 and (r + c) % 3 == 0)
                if hang:
                    p.append(cyl(0.022, 0.003, (x, -0.04, z - 0.03), BR, (90, 0, 0), 14))
    prop('tablero_fichas', p)


def LBL(name):
    """UV (Blender) de una etiqueta de la hoja impresa godot/textures/env/labels.png (tools/make_labels.py)."""
    import json
    uv = json.load(open(os.path.join(ROOT, 'godot', 'textures', 'env', 'labels.json')))[name]
    return (uv[0], 1 - uv[3], uv[2], 1 - uv[1])


def _rescuer_unit(x, y, z, lst):
    INX = mat('door_inox', '#A9AEB1', 0.28, 0.95)
    ORG = mat('orange_plastic', '#C4561E', 0.5)
    LB = mat('labels', '#FFFFFF', 0.55)
    lst += [box((0.18, 0.11, 0.19), (x, y, z + 0.095), INX, 0.028, segs=3),
            box((0.186, 0.116, 0.06), (x, y, z + 0.215), ORG, 0.022, segs=3),
            box((0.19, 0.12, 0.014), (x, y, z + 0.188), RUBBER, 0.004),
            box((0.028, 0.022, 0.03), (x + 0.06, y - 0.065, z + 0.19), ALERTA, 0.005),
            box((0.06, 0.03, 0.012), (x, y, z + 0.249), RUBBER, 0.004),
            print_quad(0.15, 0.075, (x, y - 0.0563, z + 0.095), '-y', LB, LBL('rescuer')),
            box((0.11, 0.014, 0.035), (x, y + 0.06, z + 0.14), RUBBER, 0.003)]


BUILDERS = [safety_stand, robot, robot_guard, sliding_door, access_panel, ppe_rack, self_rescuer, rescuer_shelf, emergency_phone, first_aid, basket_stretcher,
            fire_cabinet, gas_sensor, transformer, whiteboard, tag_board, perfo_restos, drill_arm, backpack, crate_wood, pickaxe, pickaxe_modern, shovel, lantern_old, bucket, pulley, old_rope, ore_bits,
            led_tripod, survey_stake, core_box, guide_rope_post, tape_measure, duct_flex, strap_hanger, pipe_bracket, pipe_cap, safety_post, item_models, locker, bench, boots, gloves, helmet, jacket, epp_sign,
            table_metal, lambda: chair_a(), chair_b, chair_c, thermos, mug, lunchbox, wrapper, notebook,
            counter, microwave, fridge, kettle, dispenser, bin_pedal,
            console_desk, monitor_rugged, radio, power_panel, vent_board, map_board, wall_screen,
            workbench, pegboard, lambda: bin_container(), charger, battery, rock_tray, gear,
            case_metal, case_plastic, cardboard, barrel, extinguisher,
            light_linear, light_bulkhead, beacon, light_mine_old,
            cable_tray, tray_hanger, duct, duct_grille, lambda: pipe(), lambda: pipe_elbow(), lambda: valve(), gauge, pipe_clamp, junction_box,
            gate, cage_door, mine_cart, ore_load, rail_segment,
            lambda: plank(0), lambda: plank(1), lambda: plank(2),
            lambda: post_frame(0), lambda: post_frame(1), lambda: post_frame(2), steel_arch]

for fn in BUILDERS:
    fn()
# utileria del nivel -640 (rework 2026-11-16)
exec(open(os.path.join(ROOT, 'tools', 'props640.py'), encoding='utf-8').read())
print('PROPS', len(PROPS), [p.name for p in PROPS])

# hoja de contacto: los objetos en grilla (Godot ignora esta posicion)
cols = 9
for i, ob in enumerate(PROPS):
    ob.location = ((i % cols) * 3.2, -(i // cols) * 3.2, 0)

out = os.path.join(ROOT, 'godot', 'models', 'props.glb')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False, export_apply=True,
                          export_materials='EXPORT', export_yup=True)
print('EXPORTADO', out)

FRONT_NEG_Y = {'mochila', 'robot_guardia', 'perchero_epp', 'autorrescatador', 'estante_autorrescatador', 'telefono_emergencia',
               'botiquin', 'camilla', 'gabinete_incendio', 'stand_seguridad', 'sensor_gas', 'transformador', 'pizarra', 'tablero_fichas', 'puerta_corredera', 'panel_acceso'}

if '--tiles' in ARGS:
    # una imagen por objeto (camara en perspectiva a 3/4) para revisar de cerca
    scene = SC
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'MATERIAL'
    scene.display.shading.show_cavity = True
    scene.display.shading.show_shadows = True
    scene.render.resolution_x = 900 if '--big' in ARGS else 360
    scene.render.resolution_y = 900 if '--big' in ARGS else 360
    cd = bpy.data.cameras.new('Cam')
    cd.lens = 50
    cam = bpy.data.objects.new('Cam', cd)
    COLL.objects.link(cam)
    scene.camera = cam
    want = ARGS[ARGS.index('--tiles') + 1].split(',') if len(ARGS) > ARGS.index('--tiles') + 1 else None
    tdir = os.path.join(ROOT, 'renders', 'props')
    os.makedirs(tdir, exist_ok=True)
    for ob in PROPS:
        nm = ob.name[2:]
        if want and nm not in want:
            continue
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        for ch in ob.children:
            pts += [ch.matrix_world @ Vector(c) for c in ch.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        ctr = (lo + hi) / 2
        rad = (hi - lo).length / 2
        d = Vector((0.75, -1.0 if nm in FRONT_NEG_Y else 1.0, 0.6)).normalized() * rad * 2.6
        cam.location = ctr + d
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        cd.clip_start = rad * 0.05
        cd.clip_end = rad * 20
        scene.render.filepath = os.path.join(tdir, nm + '.png')
        bpy.ops.render.render(write_still=True)
    print('TILES', tdir)

if '--render' in ARGS:
    scene = SC
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'MATERIAL'
    scene.display.shading.show_cavity = True
    scene.display.shading.show_shadows = True
    scene.render.resolution_x = 2400
    scene.render.resolution_y = 2000
    cd = bpy.data.cameras.new('Cam')
    cd.type = 'ORTHO'
    rows = (len(PROPS) + cols - 1) // cols
    cd.ortho_scale = max(cols, rows * 1.2) * 3.2 * 1.02
    cam = bpy.data.objects.new('Cam', cd)
    COLL.objects.link(cam)
    scene.camera = cam
    cx, cy = (cols - 1) * 1.6, -(rows - 1) * 1.6
    d = Vector((1, -1.0, 0.9)).normalized() * 60
    cam.location = Vector((cx, cy, 0.6)) + d
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    for i, ob in enumerate(PROPS):
        t = bpy.data.curves.new('lbl%d' % i, 'FONT')
        t.body = ob.name[2:]
        t.size = 0.3
        to = bpy.data.objects.new('lbl', t)
        COLL.objects.link(to)
        to.location = ob.location + Vector((-1.2, -1.4, 0))
    scene.render.filepath = os.path.join(ROOT, 'renders', 'props_hoja.png')
    bpy.ops.render.render(write_still=True)
    print('RENDER', scene.render.filepath)

if '--views' in ARGS:
    # varias vistas de un objeto (frente, perfil, espalda, 3/4 bajo) para revisar piezas sueltas
    scene = SC
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'MATERIAL'
    scene.display.shading.show_cavity = True
    scene.render.resolution_x = 700
    scene.render.resolution_y = 900
    nm_w = ARGS[ARGS.index('--views') + 1]
    ob = [o for o in PROPS if o.name[2:] == nm_w][0]
    for o in bpy.data.objects:
        o.hide_render = True
    for o in [ob] + list(ob.children_recursive):
        o.hide_render = False
    cd = bpy.data.cameras.new('CamV')
    cd.type = 'ORTHO'
    cam = bpy.data.objects.new('CamV', cd)
    COLL.objects.link(cam)
    scene.camera = cam
    pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    for ch in ob.children:
        pts += [ch.matrix_world @ Vector(c) for c in ch.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (lo + hi) / 2
    cd.ortho_scale = (hi - lo).length * 0.95
    cd.clip_end = 100
    tdir = os.path.join(ROOT, 'renders', 'props')
    for tag, dv in (('frente', (0, -1, 0.08)), ('perfil', (1, 0, 0.08)), ('espalda', (0.15, 1, 0.1)), ('bajo', (0.8, -0.8, -0.35))):
        d = Vector(dv).normalized() * 20
        cam.location = ctr + d
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        scene.render.filepath = os.path.join(tdir, '%s_%s.png' % (nm_w, tag))
        bpy.ops.render.render(write_still=True)
    print('VIEWS', tdir)
