"""Piezas modeladas con herramientas reales de Blender (bmesh + modificadores):
cuerpo continuo (Skin + Subdivision + Displace), cabeza esculpida, y cascaras con
Solidify/Bevel (cabello, mascara, pelvis, hombreras, rotulas) extraidas de la propia malla."""
import bpy, bmesh, math
from math import exp, radians
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

S = 0.002
HC = Vector((0, 0.0, (1500 - 218) * S))     # centro del craneo
EYE_X, EYE_Z = 0.043, 0.020                 # posicion de los ojos respecto a HC
PARTS = []                                  # (objeto, indice de material, funcion de color, pesos)

BONE = (0.93, 0.87, 0.83)
BONE_D = (0.66, 0.52, 0.50)
BLOOD = (0.33, 0.05, 0.05)


def P(px, py, d=0.0):
    return Vector(((px - 512) * S, d, (1500 - py) * S))


def q(sd, px, py, d=0.0):
    sg = 1 if sd == 'R' else -1
    return Vector(((px - 512) * S * sg, d, (1500 - py) * S))


def lerp(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def _apply(ob):
    """Aplica la pila de modificadores y deja la malla resultante en el objeto."""
    dg = bpy.context.evaluated_depsgraph_get()
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    ob.data = me2
    return ob


def _obj(name, me):
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def bvh_of(ob):
    me = ob.data
    return BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])


# ------------------------------------------------------------------ CUERPO
def _body_once(swap):
    verts, edges, radii = [], [], []

    def add(p, r, parent=None):
        verts.append(tuple(p)); radii.append((r[1], r[0]) if swap else r)
        if parent is not None:
            edges.append((parent, len(verts) - 1))
        return len(verts) - 1

    # tronco: (ancho, fondo) en metros por nivel -> grosor propio de cada zona
    pel = add(P(512, 805, 0.0), (0.190, 0.118))
    w0 = add(P(512, 752, 0.0), (0.090, 0.072), pel)
    w1 = add(P(512, 700, 0.006), (0.046, 0.044), w0)       # cintura minima
    w2 = add(P(512, 625, 0.010), (0.060, 0.054), w1)
    c0 = add(P(512, 545, 0.010), (0.135, 0.098), w2)
    c1 = add(P(512, 440, 0.006), (0.215, 0.135), c0)       # torax
    c2 = add(P(512, 368, 0.012), (0.195, 0.118), c1)
    n0 = add(P(512, 332, 0.012), (0.050, 0.050), c2)
    add(P(512, 262, 0.004), (0.037, 0.040), n0)            # cuello fino, entra en el craneo
    for sd in ('R', 'L'):
        sh = add(q(sd, 390, 352), (0.068, 0.068), c2)
        a1 = add(q(sd, 345, 470), (0.056, 0.056), sh)      # biceps
        el = add(q(sd, 306, 600), (0.040, 0.040), a1)      # codo
        f1 = add(q(sd, 293, 685), (0.053, 0.049), el)      # antebrazo
        wr = add(q(sd, 285, 790), (0.030, 0.027), f1)      # muneca
        add(q(sd, 281, 832), (0.040, 0.019), wr)           # palma
        hip = add(q(sd, 450, 845, -0.005), (0.094, 0.097), pel)
        t1 = add(q(sd, 450, 935, -0.010), (0.090, 0.093), hip)   # muslo
        t2 = add(q(sd, 453, 1025, -0.006), (0.069, 0.071), t1)
        kn = add(q(sd, 454, 1090, 0.0), (0.054, 0.056), t2)      # rodilla
        cf = add(q(sd, 456, 1180, 0.012), (0.061, 0.065), kn)    # pantorrilla
        s2 = add(q(sd, 457, 1290, 0.004), (0.039, 0.041), cf)
        add(q(sd, 456, 1392, 0.0), (0.029, 0.030), s2)           # tobillo
    me = bpy.data.meshes.new('BodyBase')
    me.from_pydata(verts, edges, [])
    ob = _obj('Body', me)
    sk = ob.modifiers.new('Skin', 'SKIN')
    sk.use_smooth_shade = True
    sk.branch_smoothing = 0.6
    for i, r in enumerate(radii):
        me.skin_vertices[0].data[i].radius = r
        me.skin_vertices[0].data[i].use_root = (i == pel)
    ob.modifiers.new('Subsurf', 'SUBSURF').levels = 2
    tex = bpy.data.textures.new('BodyNoise', 'CLOUDS')
    tex.noise_scale = 0.06
    dm = ob.modifiers.new('Displace', 'DISPLACE')
    dm.texture = tex; dm.strength = 0.012; dm.mid_level = 0.5; dm.texture_coords = 'GLOBAL'
    return _apply(ob)


def body_col(p):
    n1 = noise.noise(p * 7.0 + Vector((9.1, 0.4, 2.2)))
    n2 = noise.noise(p * 24.0)
    c = lerp((0.045, 0.03, 0.035), (0.38, 0.05, 0.055), 0.45 + 0.65 * n1 + 0.25 * n2)
    ext = max(0.0, min(1.0, (0.55 - p.z) / 0.5))            # canillas mas oscuras
    return lerp(c, (0.05, 0.035, 0.04), ext * 0.6)


def build_body():
    ob = _body_once(False)
    zc = P(0, 440).z
    band = [v.co for v in ob.data.vertices if abs(v.co.z - zc) < 0.04 and abs(v.co.x) < 0.2]
    if band and (max(c.y for c in band) - min(c.y for c in band)) > (max(c.x for c in band) - min(c.x for c in band)):
        bpy.data.objects.remove(ob)
        ob = _body_once(True)                                # el eje de radios venia girado
    PARTS.append((ob, 1, body_col, 'body'))
    return ob, bvh_of(ob)


# ------------------------------------------------------------------ CABEZA
def head_col(p):
    l = p - HC
    c = (0.66, 0.62, 0.68)                                   # piel palida grisacea
    if l.y > 0.0:
        c = lerp(c, (0.16, 0.13, 0.16), l.y / 0.06)
    for ex in (-EYE_X, EYE_X):
        d = math.sqrt(((l.x - ex) / 0.019) ** 2 + ((l.z - EYE_Z) / 0.012) ** 2)
        if l.y < 0:
            c = lerp(c, (0.05, 0.02, 0.035), exp(-d * d))    # cuencas oscuras
    return lerp(c, (0.2, 0.17, 0.2), max(0.0, -l.z - 0.03) / 0.06)


def build_head():
    rx, ry, rz = 0.084, 0.098, 0.118
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=36, v_segments=24, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co
        t = max(0.0, -z)
        x *= 1 - 0.40 * t ** 1.4                             # mandibula estrecha
        y *= (0.94 - 0.08 * t) if y < 0 else (1 - 0.30 * t)  # cara algo plana, nuca recogida
        co = Vector((x * rx, y * ry, z * rz))
        if co.y < 0:
            for ex in (-EYE_X, EYE_X):                       # cuencas de los ojos
                co.y += 0.012 * exp(-((co.x - ex) / 0.022) ** 2 - ((co.z - EYE_Z) / 0.014) ** 2)
            co.y -= 0.006 * exp(-((co.z - 0.044) / 0.012) ** 2) * exp(-(co.x / 0.06) ** 4)     # arco superciliar
            co.y -= 0.014 * exp(-(co.x / 0.011) ** 2 - ((co.z + 0.002) / 0.022) ** 2)           # puente nasal
            for ex in (-0.055, 0.055):                       # pomulos
                co.y -= 0.005 * exp(-((co.x - ex) / 0.02) ** 2 - ((co.z + 0.012) / 0.018) ** 2)
        v.co = co + HC
    me = bpy.data.meshes.new('Head')
    bm.to_mesh(me); bm.free()
    ob = _obj('Head', me)
    ob.modifiers.new('Subsurf', 'SUBSURF').levels = 1
    _apply(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    PARTS.append((ob, 1, head_col, 'Head'))
    return ob, bvh_of(ob)


# ------------------------------------------------------------------ CASCARAS (Solidify + Bevel)
def shell(src, sel, name, thick, mat, colfn, weights, bevel=0.0, subsurf=1, xform=None, displace=0.0):
    bm = bmesh.new()
    bm.from_mesh(src.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not sel(f.calc_center_median())], context='FACES')
    if xform:
        for v in bm.verts:
            v.co = xform(v.co.copy())
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    ob = _obj(name, me)
    so = ob.modifiers.new('Solidify', 'SOLIDIFY')
    so.thickness = thick; so.offset = 1.0
    if bevel:
        bv = ob.modifiers.new('Bevel', 'BEVEL')
        bv.width = bevel; bv.segments = 2; bv.limit_method = 'ANGLE'
    if subsurf:
        ob.modifiers.new('Subsurf', 'SUBSURF').levels = subsurf
    if displace:
        tex = bpy.data.textures.new(name + 'N', 'CLOUDS'); tex.noise_scale = 0.03
        dm = ob.modifiers.new('Displace', 'DISPLACE')
        dm.texture = tex; dm.strength = displace; dm.mid_level = 0.35; dm.texture_coords = 'GLOBAL'
    _apply(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    PARTS.append((ob, mat, colfn, weights))
    return ob


def bone_col(p):
    c = lerp(BONE, BONE_D, max(0.0, noise.noise(p * 11.0)) * 0.45)
    n2 = noise.noise(p * 3.1 + Vector((5.2, 3.3, 1.7)))
    return lerp(c, BLOOD, (n2 - 0.4) * 2.6) if n2 > 0.4 else c


def build_shells(body, head, M_BONE, M_DARK, M_HAIR, M_MASK):
    # --- cabello: se extrae del craneo por encima de la linea del cabello (la cara queda libre)
    def hair_sel(c):
        l = c - HC
        if l.y >= 0:
            return l.z > -0.078
        if l.y > -0.05:
            return l.z > 0.066 - (l.y + 0.05) / 0.05 * 0.09
        return l.z > 0.066
    hair = (0.90, 0.88, 0.91)
    shell(head, hair_sel, 'HairCap', 0.014, M_HAIR,
          lambda p: lerp(hair, (0.62, 0.60, 0.66), 0.5 + 0.5 * noise.noise(Vector((p.x * 60, p.y * 60, p.z * 4)))), 'Head')

    # --- mascara: cara inferior duplicada, con grosor, bisel y mentón en punta
    def mask_sel(c):
        l = c - HC
        return l.y < -0.022 and l.z < -0.003

    def mask_x(co):
        l = co - HC
        l.x *= 1.05; l.y = l.y * 1.06 - 0.003
        if l.z < -0.06:
            k = (-l.z - 0.06) / 0.058
            l.z -= 0.022 * k; l.y -= 0.012 * k; l.x *= 1 - 0.45 * k
        return l + HC

    def mask_col(p):
        ridge = abs(noise.noise(p * 38.0))
        return lerp((0.09, 0.09, 0.11), (0.6, 0.6, 0.64), 1.0 - ridge / 0.07) if ridge < 0.07 else (0.09, 0.09, 0.11)
    shell(head, mask_sel, 'Mask', 0.007, M_MASK, mask_col, 'Head', bevel=0.002, xform=mask_x)

    # --- pelvis osea: escudo frontal con borde inferior en V
    zt, zb = P(0, 762).z, P(0, 868).z
    shell(body, lambda c: c.y < -0.012 and abs(c.x) < 0.2 and c.z < zt and c.z > zb + abs(c.x) * 0.55,
          'Pelvis', 0.022, M_BONE, bone_col, 'body', bevel=0.004)
    for sd in ('R', 'L'):
        sp = q(sd, 386, 342)
        shell(body, lambda c, sp=sp: (c - sp).length < 0.082 and c.z > sp.z - 0.035, 'Shoulder' + sd, 0.02, M_DARK,
              lambda p: lerp((0.03, 0.03, 0.035), (0.20, 0.17, 0.17), 0.5 + 0.8 * noise.noise(p * 30.0)), 'body', displace=0.02)
        kp = q(sd, 454, 1090, -0.05)
        shell(body, lambda c, kp=kp: (c - kp).length < 0.05 and c.y < -0.012, 'Knee' + sd, 0.014, M_BONE, bone_col, 'body', bevel=0.003)
        fp = q(sd, 290, 700, -0.03)
        shell(body, lambda c, fp=fp: abs(c.z - fp.z) < 0.085 and abs(c.x - fp.x) < 0.07 and c.y < -0.008 and (c - fp).length < 0.1,
              'Bracer' + sd, 0.012, M_BONE, bone_col, 'body', bevel=0.003)


# ------------------------------------------------------------------ CIERRE: color, UV, pesos
def finish_all(materials, body_w, tile):
    out = []
    for ob, mi, colfn, weights in PARTS:
        me = ob.data
        for m in materials:
            me.materials.append(m)
        me.polygons.foreach_set('material_index', [mi] * len(me.polygons))
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
        ca.data.foreach_set('color', [c for v in me.vertices for c in (*colfn(v.co), 1.0)])
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.uv.smart_project(angle_limit=radians(66), island_margin=0.003)
        bpy.ops.object.mode_set(mode='OBJECT')
        ob.select_set(False)
        me = ob.data
        me.uv_layers[0].name = 'UVMap'
        k = math.sqrt(sum(p.area for p in me.polygons)) / tile
        for d in me.uv_layers[0].data:
            d.uv = d.uv * k
        groups = {}
        for v in me.vertices:
            w = body_w(v.co) if weights == 'body' else {weights: 1.0}
            for n, val in w.items():
                if val > 0.01:
                    if n not in groups:
                        groups[n] = ob.vertex_groups.new(name=n)
                    groups[n].add([v.index], val, 'REPLACE')
        out.append(ob)
    return out
