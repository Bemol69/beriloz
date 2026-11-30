"""Trabajador del turno C (J. Talbot, operador) - mina subterranea chilena, nivel -640.

DESCRIPCION (antes de modelar)
- Hombre adulto, 1,74 m sin casco, contextura de trabajador: hombros anchos, algo de guata, cuello grueso.
  Cabeza 23 cm de alto (7,5 cabezas), ojos a media altura de la cabeza, bigote y barba de dos dias.
- Casco minero blanco Clase A Tipo II (NCh 461) con visera frontal corta, nervio central, portalampara
  y lampara minera LED; adhesivos reflectantes. Orejeras tipo copa montadas en el casco (cubren las orejas).
- Lentes de seguridad envolventes claros. Respirador de media cara (filtros P100 rosados) colgando al cuello.
- Overol naranjo de alta visibilidad (tela tipo drill), cuello alto, cierre central con tapeta, dos bolsillos
  de pecho con tapa, cintas reflectantes segmentadas: anillo en el torso, tirantes por hombros, dos en cada
  antebrazo y dos bajo cada rodilla. Pantalon metido dentro de la bota (se arruga sobre la cana).
  Polvo en todo el overol y barro en rodillas y canillas.
- Cinturon minero de cuero con: bateria de la lampara (atras, lado derecho) y su cable que sube por la
  espalda hasta la trasera del casco; autorrescatador de acero (obligatorio en Chile) en la cadera izquierda.
- Guantes de cabritilla gris-beige con puno de lona amarillo. Botas de goma de cana alta con puntera de acero,
  suela amarilla y barro.
TECNICAS: lofts por secciones (superelipse) con pliegues desplazados + Subdivision; Skin + Subdivision para los
dedos; Screw (torno) + Solidify para el casco; cintas y parches proyectados sobre la tela con ray cast y Solidify;
texto con Shrinkwrap; cables como curvas con bevel. Materiales PBR con texturas Poly Haven (drill/denim, barro)
y mascaras procedurales de suciedad.

Uso: blender -b -P tools/build_worker.py              -> model/trabajador.blend
     blender -b -P tools/build_worker.py -- --render  -> ademas renders/trabajador/*.png
"""
import bpy, bmesh, math, os, sys
from math import radians, pi, sin, cos, exp, sqrt, copysign, atan2
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
TEX = os.path.join(ROOT, 'RECURSOS', 'texturas_polyhaven')
RDIR = os.path.join(ROOT, 'renders', 'trabajador')

bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene
COLL = bpy.data.collections.new('Trabajador')
SC.collection.children.link(COLL)

HC = Vector((0.0, -0.04, 1.5737))       # centro de la cabeza a la altura de los ojos (malla base)
HELM = Vector((0.0, -0.035, 1.6))        # se recalcula midiendo la cabeza
HSX, HSY = 0.9, 1.2
EAR = Vector((0.0775, -0.036, 1.557))
EYE_Y = -0.1218
EYE_X, EYE_Z = 0.0329, 0.0              # ojos respecto a HC


# ================================================================== utilidades
def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def G(d, s):
    return exp(-(d / s) ** 2)


def G2(dx, dz, sx, sz):
    return exp(-(dx / sx) ** 2 - (dz / sz) ** 2)


def sstep(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def link(name, me, mat=None, smooth=True):
    ob = bpy.data.objects.new(name, me)
    COLL.objects.link(ob)
    if mat is not None:
        me.materials.clear()
        me.materials.append(mat)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    return ob


def apply(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me2
    if old.users == 0:
        bpy.data.meshes.remove(old)
    return ob


def subsurf(ob, lv=1):
    m = ob.modifiers.new('Subdivision', 'SUBSURF')
    m.levels = lv
    m.render_levels = lv
    return m


def solidify(ob, t, off=-1.0):
    m = ob.modifiers.new('Solidify', 'SOLIDIFY')
    m.thickness = t
    m.offset = off
    m.use_even_offset = True
    return m


def bevel(ob, w, segs=2, angle=35):
    m = ob.modifiers.new('Bevel', 'BEVEL')
    m.width = w
    m.segments = segs
    m.limit_method = 'ANGLE'
    m.angle_limit = radians(angle)
    return m


def bvh_world(ob):
    mw = ob.matrix_world
    me = ob.data
    return BVHTree.FromPolygons([mw @ v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])


def cast(bvh, o, d):
    hit, n, _, _ = bvh.ray_cast(Vector(o), Vector(d).normalized())
    return hit, n


def cr(p0, p1, p2, p3, t):
    return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)


def densify(secs, per):
    pts = [(Vector(c), w, h) for c, w, h in secs]
    out, n = [], len(pts)
    for i in range(n - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, n - 1)]
        for k in range(per):
            t = k / per
            out.append((cr(a[0], b[0], c[0], d[0], t), cr(a[1], b[1], c[1], d[1], t), cr(a[2], b[2], c[2], d[2], t)))
    out.append(pts[-1])
    return out


def loft(name, secs, mat, side=(1, 0, 0), n=24, power=2.4, caps=(True, True), per=6, fold=None, subd=1, solid=0.0):
    """Superficie continua por secciones (superelipse) interpoladas con Catmull-Rom.
    fold(L, ang, p) desplaza cada vertice en direccion radial (pliegues de tela). UV: u en metros alrededor, v = largo."""
    dense = densify(secs, per)
    S = Vector(side)
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new('UVMap')
    rings, info, L, prev = [], [], 0.0, None
    for i, (c, w, h) in enumerate(dense):
        a = dense[max(0, i - 1)][0]
        b = dense[min(len(dense) - 1, i + 1)][0]
        t = (b - a).normalized()
        nn = S.cross(t).normalized()
        ss = t.cross(nn).normalized()
        if prev is not None:
            L += (c - prev).length
        prev = c
        info.append((c.copy(), w, h, L))
        ring = []
        for k in range(n):
            ang = 2 * pi * k / n
            ca, sa = cos(ang), sin(ang)
            off = ss * (copysign(abs(ca) ** (2 / power), ca) * w / 2) + nn * (copysign(abs(sa) ** (2 / power), sa) * h / 2)
            p = c + off
            if fold:
                p = p + off.normalized() * fold(L, ang, p)
            ring.append(bm.verts.new(p))
        rings.append(ring)
    wm = sum(d[1] for d in dense) / len(dense)
    hm = sum(d[2] for d in dense) / len(dense)
    U = pi * (wm + hm) / 2
    for r in range(len(rings) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            f = bm.faces.new((rings[r][k], rings[r][k2], rings[r + 1][k2], rings[r + 1][k]))
            uvs = ((k / n, info[r][3]), ((k + 1) / n, info[r][3]), ((k + 1) / n, info[r + 1][3]), (k / n, info[r + 1][3]))
            for lp, uv in zip(f.loops, uvs):
                lp[uvl].uv = (uv[0] * U, uv[1])
    if caps[0]:
        bm.faces.new(list(reversed(rings[0])))
    if caps[1]:
        bm.faces.new(rings[-1])
    # normales hacia afuera: comparar la primera cara lateral con la direccion radial
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    f0 = bm.faces[0]
    if f0.normal.dot(f0.calc_center_median() - dense[0][0]) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(name, me, mat)
    if solid:
        solidify(ob, solid)
    if subd:
        subsurf(ob, subd)
    apply(ob)
    return ob, info


def sec_at_z(info, z):
    for (c0, w0, h0, _), (c1, w1, h1, _) in zip(info, info[1:]):
        if (c0.z - z) * (c1.z - z) <= 0 and c0.z != c1.z:
            t = (z - c0.z) / (c1.z - c0.z)
            return c0.lerp(c1, t), w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
    c, w, h, _ = min(info, key=lambda s: abs(s[0].z - z))
    return c, w, h


def band(name, info, z0, z1, extra, mat, fold=None, side=(1, 0, 0), n=24, power=2.4):
    secs = []
    for k in range(4):
        c, w, h = sec_at_z(info, z0 + (z1 - z0) * k / 3)
        secs.append((c, w + 2 * extra, h + 2 * extra))
    ob, _ = loft(name, secs, mat, side, n, power, (False, False), per=2, fold=fold, subd=1, solid=0.0025)
    return ob


def ribbon(name, pts, nrm, width, mat, off=0.003, thick=0.0015):
    """Cinta sobre una superficie: puntos y normales de ray cast; lateral = normal x tangente."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new('UVMap')
    rows, L = [], [0.0]
    for i in range(1, len(pts)):
        L.append(L[-1] + (pts[i] - pts[i - 1]).length)
    for i, (p, n) in enumerate(zip(pts, nrm)):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        b = n.cross(t).normalized()
        c = p + n * off
        rows.append((bm.verts.new(c - b * width / 2), bm.verts.new(c + b * width / 2)))
    for i in range(len(rows) - 1):
        f = bm.faces.new((rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]))
        for lp, uv in zip(f.loops, ((L[i], 0), (L[i], 1), (L[i + 1], 1), (L[i + 1], 0))):
            lp[uvl].uv = uv
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[0].normal.dot(nrm[0]) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(name, me, mat)
    solidify(ob, thick)
    apply(ob)
    return ob


def smooth_path(pts, it=2):
    for _ in range(it):
        pts = [pts[0]] + [(pts[i - 1] + pts[i] * 2 + pts[i + 1]) / 4 for i in range(1, len(pts) - 1)] + [pts[-1]]
    return pts


def patch(name, bvh, C, U, V, D, w, h, mat, off=0.004, thick=0.003, nu=8, nv=8, bev=0.0):
    """Parche (bolsillo, adhesivo): grilla en el plano (C, U, V) proyectada con ray cast en direccion D."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new('UVMap')
    grid = []
    for j in range(nv + 1):
        row = []
        for i in range(nu + 1):
            o = C + U * (w * (i / nu - 0.5)) + V * (h * (j / nv - 0.5))
            hit, n = cast(bvh, o, D)
            if hit is None:
                hit, n = o + D * 0.3, -D
            row.append(bm.verts.new(hit + n * off))
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            f = bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
            for lp, uv in zip(f.loops, ((i / nu * w, j / nv * h), ((i + 1) / nu * w, j / nv * h),
                                        ((i + 1) / nu * w, (j + 1) / nv * h), (i / nu * w, (j + 1) / nv * h))):
                lp[uvl].uv = uv
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[0].normal.dot(D) > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(name, me, mat)
    solidify(ob, thick)
    if bev:
        bevel(ob, bev, 2, 50)
    apply(ob)
    return ob


def tube(name, pts, r, mat, smooth=True, res=10):
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = r
    cu.bevel_resolution = 3
    cu.use_fill_caps = True
    sp = cu.splines.new('NURBS' if smooth else 'POLY')
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (*p, 1.0)
    if smooth:
        sp.use_endpoint_u = True
        sp.order_u = min(4, len(pts))
        sp.resolution_u = res
    tmp = bpy.data.objects.new('tmp', cu)
    COLL.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp)
    bpy.data.curves.remove(cu)
    return link(name, me, mat)


def rbox(name, size, loc, mat, bev=0.006, rot=(0, 0, 0), segs=3):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(name, me, mat, smooth=False)
    if bev:
        m = ob.modifiers.new('Bevel', 'BEVEL')
        m.width = bev
        m.segments = segs
        m.harden_normals = False
        apply(ob)
        for p in ob.data.polygons:
            p.use_smooth = True
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    return ob


def cyl(name, r, h, loc, mat, rot=(0, 0, 0), n=32, bev=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r, depth=h)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(name, me, mat, smooth=False)
    if bev:
        bevel(ob, bev, 2, 50)
        apply(ob)
    for p in ob.data.polygons:
        p.use_smooth = abs(p.normal.z) < 0.5
    ob.data.shade_smooth() if False else None
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    return ob


# ================================================================== materiales (PBR + mascaras de suciedad)
def lin(hx):
    hx = hx.lstrip('#')
    return tuple(((int(hx[i:i + 2], 16) / 255.0) ** 2.2) for i in (0, 2, 4)) + (1.0,)


class NT:
    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.b = self.t.nodes['Principled BSDF']

    def n(self, kind, **kw):
        nd = self.t.nodes.new(kind)
        for k, v in kw.items():
            setattr(nd, k, v)
        return nd

    def l(self, a, b):
        self.t.links.new(a, b)

    def coord(self, kind='Object', scale=1.0):
        tc = self.n('ShaderNodeTexCoord')
        if scale == 1.0:
            return tc.outputs[kind]
        mp = self.n('ShaderNodeMapping')
        mp.inputs['Scale'].default_value = (scale, scale, scale)
        self.l(tc.outputs[kind], mp.inputs['Vector'])
        return mp.outputs['Vector']

    def img(self, fname, scale, noncolor=False):
        im = bpy.data.images.load(os.path.join(TEX, fname), check_existing=True)
        if noncolor:
            im.colorspace_settings.name = 'Non-Color'
        tx = self.n('ShaderNodeTexImage', image=im, projection='BOX', projection_blend=0.3)
        self.l(self.coord('Object', scale), tx.inputs['Vector'])
        return tx

    def noise(self, scale, detail=6.0, rough=0.55, coord=None, kind='Object'):
        nz = self.n('ShaderNodeTexNoise')
        nz.inputs['Scale'].default_value = scale
        nz.inputs['Detail'].default_value = detail
        nz.inputs['Roughness'].default_value = rough
        self.l(coord if coord is not None else self.coord(kind), nz.inputs['Vector'])
        return nz.outputs['Fac']

    def ramp(self, fac, a, b):
        r = self.n('ShaderNodeMapRange', clamp=True)
        r.inputs['From Min'].default_value = a
        r.inputs['From Max'].default_value = b
        self.l(fac, r.inputs['Value'])
        return r.outputs['Result']

    def math(self, op, a, b):
        m = self.n('ShaderNodeMath', operation=op, use_clamp=False)
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                m.inputs[i].default_value = v
            else:
                self.l(v, m.inputs[i])
        return m.outputs[0]

    def mixc(self, fac, a, b, blend='MIX'):
        m = self.n('ShaderNodeMix', data_type='RGBA', blend_type=blend)
        fi = m.inputs[0]
        A = [s for s in m.inputs if s.name == 'A' and s.type == 'RGBA'][0]
        B = [s for s in m.inputs if s.name == 'B' and s.type == 'RGBA'][0]
        for sock, v in ((fi, fac), (A, a), (B, b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            elif isinstance(v, tuple):
                sock.default_value = v
            else:
                self.l(v, sock)
        return [s for s in m.outputs if s.type == 'RGBA'][0]

    def mixf(self, fac, a, b):
        m = self.n('ShaderNodeMix', data_type='FLOAT')
        A = [s for s in m.inputs if s.name == 'A' and s.type == 'VALUE'][0]
        B = [s for s in m.inputs if s.name == 'B' and s.type == 'VALUE'][0]
        for sock, v in ((m.inputs[0], fac), (A, a), (B, b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            else:
                self.l(v, sock)
        return [s for s in m.outputs if s.type == 'VALUE'][0]

    def zpos(self, world=True):
        g = self.n('ShaderNodeNewGeometry')
        sp = self.n('ShaderNodeSeparateXYZ')
        self.l(g.outputs['Position'], sp.inputs[0])
        return sp

    def bump(self, h, strength, dist=0.002, normal=None):
        bp = self.n('ShaderNodeBump')
        bp.inputs['Strength'].default_value = strength
        bp.inputs['Distance'].default_value = dist
        self.l(h, bp.inputs['Height'])
        if normal is not None:
            self.l(normal, bp.inputs['Normal'])
        self.l(bp.outputs['Normal'], self.b.inputs['Normal'])
        return bp

    def cavity(self, dist=0.03):
        ao = self.n('ShaderNodeAmbientOcclusion', samples=16)
        ao.inputs['Distance'].default_value = dist
        return self.ramp(ao.outputs['AO'], 0.85, 0.35)          # 1 en los pliegues

    def updust(self, amount=0.5):
        g = self.n('ShaderNodeNewGeometry')
        sp = self.n('ShaderNodeSeparateXYZ')
        self.l(g.outputs['Normal'], sp.inputs[0])
        up = self.ramp(sp.outputs['Z'], 0.25, 0.9)
        nz = self.ramp(self.noise(18, 8, 0.65), 0.38, 0.62)
        return self.math('MULTIPLY', self.math('MULTIPLY', up, nz), amount)

    def set(self, **kw):
        names = {'col': 'Base Color', 'rough': 'Roughness', 'metal': 'Metallic', 'sss': 'Subsurface Weight',
                 'coat': 'Coat Weight', 'trans': 'Transmission Weight', 'alpha': 'Alpha', 'ior': 'IOR',
                 'emit_col': 'Emission Color', 'emit': 'Emission Strength', 'sheen': 'Sheen Weight', 'spec': 'Specular IOR Level'}
        for k, v in kw.items():
            sock = self.b.inputs[names[k]]
            if isinstance(v, (int, float, tuple)):
                sock.default_value = v
            else:
                self.l(v, sock)

    def dirt(self, z0, z1, scale=3.0, base=0.12, amount=1.0):
        """Mascara de suciedad: mas abajo = mas sucio, quebrada con ruido; base = polvo parejo."""
        sp = self.zpos()
        low = self.ramp(sp.outputs['Z'], z1, z0)                 # 1 abajo, 0 arriba
        nz = self.ramp(self.noise(scale, 8, 0.6, kind='Object'), 0.36, 0.56)
        m = self.math('MULTIPLY', low, nz)
        dust = self.math('MULTIPLY', self.ramp(self.noise(scale * 2.3, 6, 0.6), 0.35, 0.75), base)
        return self.math('MULTIPLY', self.math('ADD', m, dust), amount)


MUD = lin('#4A3524')


def mat_overol():
    t = NT('M_overol')
    base = lin('#CF5418')
    den = t.img('denim_fabric_03_Diffuse.jpg', 9.0)
    bw = t.n('ShaderNodeRGBToBW')
    t.l(den.outputs['Color'], bw.inputs[0])
    weave = t.mixc(0.9, base, bw.outputs[0], 'SOFT_LIGHT')
    wear = t.mixc(t.math('MULTIPLY', t.ramp(t.noise(1.6, 4, 0.5), 0.55, 0.75), 0.35), weave, lin('#9C5A33'))
    mud = t.img('brown_mud_02_Diffuse.jpg', 2.5)
    mudc = t.mixc(0.55, mud.outputs['Color'], MUD, 'MULTIPLY')
    d = t.dirt(0.12, 0.85, 2.8, 0.42)
    cav = t.cavity(0.04)
    col = t.mixc(t.math('MULTIPLY', cav, 0.55), wear, lin('#5A2410'))
    col = t.mixc(d, col, mudc)
    col = t.mixc(t.math('ADD', t.math('MULTIPLY', cav, 0.35), 0.0), col, MUD)
    col = t.mixc(t.updust(0.5), col, lin('#B59E82'))
    col = t.mixc(t.math('MULTIPLY', t.ramp(t.noise(7, 8, 0.7), 0.3, 0.8), 0.22), col, lin('#9A8A76'))
    t.set(col=col, rough=t.mixf(d, 0.86, 0.95), sheen=0.12)
    nm = t.n('ShaderNodeNormalMap')
    nm.inputs['Strength'].default_value = 1.4
    t.l(t.img('denim_fabric_03_nor_gl.jpg', 9.0, True).outputs['Color'], nm.inputs['Color'])
    wv = t.n('ShaderNodeTexWave', wave_type='BANDS', bands_direction='DIAGONAL')
    wv.inputs['Scale'].default_value = 900
    wv.inputs['Distortion'].default_value = 2.0
    t.l(t.coord('Object'), wv.inputs['Vector'])
    t.bump(t.math('ADD', wv.outputs['Fac'], t.math('MULTIPLY', t.noise(40, 6), 2.0)), 0.12, 0.0008, nm.outputs['Normal'])
    return t.m


def mat_cinta():
    t = NT('M_cinta')
    uv = t.n('ShaderNodeUVMap')
    sp = t.n('ShaderNodeSeparateXYZ')
    t.l(uv.outputs['UV'], sp.inputs[0])
    seg = t.math('FRACT', t.math('DIVIDE', sp.outputs['X'], 0.055), 0.0)
    gap = t.math('GREATER_THAN', seg, 0.86)
    silver = t.mixc(t.noise(40, 4), lin('#8E918C'), lin('#A9ACA6'))
    col = t.mixc(gap, silver, lin('#B85020'))
    d = t.dirt(0.15, 0.8, 2.8, 0.18, 0.8)
    t.set(col=t.mixc(d, col, MUD), metal=t.mixf(gap, 0.35, 0.0), rough=t.mixf(t.math('MAXIMUM', d, gap), 0.42, 0.9))
    return t.m


def mat_casco():
    t = NT('M_casco')
    scr = t.ramp(t.noise(60, 10, 0.75), 0.55, 0.8)
    d = t.dirt(1.64, 1.72, 7.0, 0.15, 0.55)
    col = t.mixc(d, lin('#E6E3DA'), lin('#6E5A44'))
    col = t.mixc(t.updust(0.5), col, lin('#A8957C'))
    t.set(col=col, rough=t.mixf(scr, 0.28, 0.6), coat=0.25)
    t.bump(t.noise(120, 6), 0.08)
    return t.m


def mat_piel():
    t = NT('M_piel')
    oc = t.coord('Object')
    base = t.mixc(t.ramp(t.noise(9, 5, coord=oc), 0.3, 0.7), lin('#A26A4A'), lin('#8A553A'))
    red = t.mixc(t.math('MULTIPLY', t.ramp(t.noise(26, 4, coord=oc), 0.45, 0.7), 0.4), base, lin('#A04A38'))
    # barba de dos dias: parte baja de la cara (coordenadas del objeto cabeza, origen en el centro del craneo)
    sp = t.n('ShaderNodeSeparateXYZ')
    t.l(oc, sp.inputs[0])
    low = t.ramp(sp.outputs['Z'], -0.045, -0.068)
    neck = t.ramp(sp.outputs['Z'], -0.165, -0.14)
    front = t.ramp(sp.outputs['Y'], -0.01, -0.05)
    bm = t.math('MULTIPLY', t.math('MULTIPLY', low, neck), front)
    dots = t.ramp(t.noise(900, 2, coord=oc), 0.45, 0.6)
    stub = t.math('MULTIPLY', bm, t.math('ADD', t.math('MULTIPLY', dots, 0.45), 0.3))
    col = t.mixc(stub, red, lin('#2E2219'))
    grime = t.math('MULTIPLY', t.ramp(t.noise(6, 8, coord=oc), 0.55, 0.75), 0.4)
    col = t.mixc(grime, col, lin('#5A4433'))
    # bigote y cejas pintados con pelo direccional (mascaras en coordenadas del craneo)
    ax = t.math('ABSOLUTE', sp.outputs['X'], 0)

    def win(v, lo, hi, soft):
        return t.math('MULTIPLY', t.ramp(v, lo - soft, lo), t.ramp(v, hi + soft, hi))
    fr = t.ramp(sp.outputs['Y'], -0.07, -0.09)
    m1 = t.math('MULTIPLY', win(ax, -0.01, 0.021, 0.006), win(sp.outputs['Z'], -0.0635, -0.051, 0.0035))
    m2 = t.math('MULTIPLY', win(ax, 0.019, 0.027, 0.004), win(sp.outputs['Z'], -0.075, -0.056, 0.004))
    must = t.math('MULTIPLY', t.math('MAXIMUM', m1, m2), fr)
    bz = t.math('SUBTRACT', sp.outputs['Z'], t.math('MULTIPLY', t.math('ABSOLUTE', t.math('SUBTRACT', ax, 0.032), 0), -0.18))
    brow = t.math('MULTIPLY', t.math('MULTIPLY', win(ax, 0.013, 0.05, 0.004), win(bz, 0.0215, 0.028, 0.0025)), fr)
    mp = t.n('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (1400, 300, 2600)
    t.l(oc, mp.inputs['Vector'])
    strands = t.noise(1.0, 3, coord=mp.outputs['Vector'])
    hairm = t.math('MULTIPLY', t.math('MAXIMUM', must, brow), t.math('ADD', t.math('MULTIPLY', t.ramp(strands, 0.35, 0.65), 0.75), 0.2))
    col = t.mixc(t.math('MINIMUM', hairm, 1.0), col, lin('#1C140F'))
    t.set(col=col, rough=t.mixf(t.math('MAXIMUM', grime, hairm), 0.45, 0.7), sss=0.18)
    t.b.inputs['Subsurface Radius'].default_value = (1.0, 0.4, 0.25)
    t.b.inputs['Subsurface Scale'].default_value = 0.006
    h = t.math('ADD', t.noise(320, 4, coord=oc), t.math('MULTIPLY', hairm, t.math('MULTIPLY', strands, 1.5)))
    t.bump(h, 0.15, 0.0006)
    return t.m


def mat_pelo():
    t = NT('M_pelo')
    oc = t.coord('Object')
    mp = t.n('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (900, 900, 120)
    t.l(oc, mp.inputs['Vector'])
    st = t.noise(1.0, 3, coord=mp.outputs['Vector'])
    t.set(col=t.mixc(st, lin('#1A130E'), lin('#3A2A1E')), rough=0.55)
    t.bump(st, 0.5, 0.0008)
    return t.m


def mat_ojo():
    t = NT('M_ojo')
    oc = t.coord('Object')
    sp = t.n('ShaderNodeSeparateXYZ')
    t.l(oc, sp.inputs[0])
    d = t.math('SQRT', t.math('ADD', t.math('MULTIPLY', sp.outputs['X'], sp.outputs['X']),
                                t.math('MULTIPLY', sp.outputs['Z'], sp.outputs['Z'])), 0)
    fr = t.math('LESS_THAN', sp.outputs['Y'], 0.0)
    iris = t.math('MULTIPLY', t.ramp(d, 0.0056, 0.0050), fr)
    pupil = t.math('MULTIPLY', t.ramp(d, 0.0024, 0.0020), fr)
    irc = t.mixc(t.noise(2500, 3, coord=oc), lin('#3B2414'), lin('#6B4425'))
    col = t.mixc(iris, lin('#A39484'), irc)
    col = t.mixc(pupil, col, (0.005, 0.004, 0.004, 1))
    t.set(col=col, rough=0.08, coat=1.0)
    return t.m


def mat_goma():
    t = NT('M_goma')
    mud = t.img('brown_mud_02_Diffuse.jpg', 3.0)
    d = t.dirt(0.02, 0.32, 4.0, 0.25, 1.4)
    t.set(col=t.mixc(d, lin('#141414'), t.mixc(0.5, mud.outputs['Color'], MUD, 'MULTIPLY')),
          rough=t.mixf(d, 0.45, 0.35))
    t.bump(t.noise(80, 6), 0.1)
    return t.m


def mat_simple(name, hx, rough=0.5, metal=0.0, dirty=0.0, z=(0.0, 1.0), bump=0.0):
    t = NT(name)
    col = lin(hx)
    if dirty:
        d = t.dirt(z[0], z[1], 5.0, 0.3, dirty)
        t.set(col=t.mixc(d, col, MUD), rough=t.mixf(d, rough, 0.9))
    else:
        t.set(col=col, rough=rough)
    t.set(metal=metal)
    if bump:
        t.bump(t.noise(140, 8), bump)
    return t.m


def mat_inox():
    t = NT('M_inox')
    scr = t.ramp(t.noise(90, 12, 0.8), 0.5, 0.75)
    t.set(col=lin('#B7BABB'), metal=1.0, rough=t.mixf(scr, 0.22, 0.5))
    return t.m


def mat_cuero():
    t = NT('M_cuero')
    nz = t.noise(220, 6)
    d = t.dirt(0.9, 1.1, 6.0, 0.25, 0.6)
    t.set(col=t.mixc(d, t.mixc(nz, lin('#2A1E16'), lin('#3B2A1E')), MUD), rough=t.mixf(nz, 0.45, 0.65))
    t.bump(nz, 0.25, 0.001)
    return t.m


def mat_guante():
    t = NT('M_guante')
    nz = t.noise(260, 6)
    wr = t.ramp(t.noise(14, 4), 0.5, 0.7)
    base = t.mixc(wr, lin('#3E4247'), lin('#26292D'))
    d = t.dirt(0.72, 0.9, 6.0, 0.3, 0.7)
    col = t.mixc(t.math('MULTIPLY', t.cavity(0.012), 0.7), base, lin('#1E2024'))
    kn = t.n('ShaderNodeTexWave', wave_type='RINGS', rings_direction='Z')
    kn.inputs['Scale'].default_value = 1400
    kn.inputs['Distortion'].default_value = 3.0
    t.l(t.coord('Object'), kn.inputs['Vector'])
    t.set(col=t.mixc(d, col, MUD), rough=0.72, sheen=0.06)
    t.bump(t.math('ADD', kn.outputs['Fac'], nz), 0.35, 0.0008)
    return t.m


def mat_lente():
    t = NT('M_lente')
    t.set(col=lin('#DDE4E2'), rough=0.02, alpha=0.1, coat=1.0)
    t.m.surface_render_method = 'BLENDED'
    t.m.use_backface_culling = False
    return t.m


def mat_luz():
    t = NT('M_luz')
    t.set(col=lin('#FFF4DE'), emit_col=lin('#FFF1D6'), emit=6.0)
    return t.m


M = {}


def build_materials():
    M['overol'] = mat_overol()
    M['cinta'] = mat_cinta()
    M['casco'] = mat_casco()
    M['piel'] = mat_piel()
    M['pelo'] = mat_pelo()
    M['ojo'] = mat_ojo()
    M['goma'] = mat_goma()
    M['amarillo'] = mat_simple('M_amarillo', '#D39A1E', 0.5, dirty=0.9, z=(0.0, 0.25))
    M['muff'] = mat_simple('M_orejera', '#E0A010', 0.42, bump=0.03)
    M['lona'] = mat_simple('M_lona_amarilla', '#A9802E', 0.88, dirty=1.0, z=(0.7, 1.0), bump=0.25)
    M['cuero'] = mat_cuero()
    M['inox'] = mat_inox()
    M['negro'] = mat_simple('M_plastico_negro', '#181818', 0.42, bump=0.02)
    M['goma_gris'] = mat_simple('M_goma_gris', '#55575A', 0.62, bump=0.05)
    M['filtro'] = mat_simple('M_filtro_p100', '#B23E73', 0.5)
    M['acero'] = mat_simple('M_acero_oscuro', '#3D4043', 0.4, metal=0.85)
    M['laton'] = mat_simple('M_laton', '#B08A4A', 0.35, metal=1.0)
    M['tela_osc'] = mat_simple('M_tela_oscura', '#1E2227', 0.9, bump=0.1)
    M['letra'] = mat_simple('M_letras', '#E7E4DA', 0.55)
    M['guante'] = mat_guante()
    M['lente'] = mat_lente()
    M['luz'] = mat_luz()


# ================================================================== CUERPO BASE (Human Base Meshes, Blender Studio, CC0)
BASE = os.path.join(ROOT, 'RECURSOS', 'human_base_meshes', 'human_base_meshes_bundle.blend')
ELB = Vector((0.28, 0.002, 1.11))      # codo, muneca y hombro del lado +X (pose A de la malla base)
WRI = Vector((0.345, -0.03, 0.955))
SHO = Vector((0.18, 0.0, 1.36))


def side_pts(p):
    s = 1 if p.x >= 0 else -1
    m = Vector((s, 1, 1))
    return s, ELB * m, WRI * m, SHO * m


def wrist_d(p):
    """Distancia con signo al plano de la muneca (positivo = mano)."""
    if abs(p.x) < 0.22 or p.z < 0.6:
        return -1.0
    s, E, W, S = side_pts(p)
    return (p - W).dot((W - E).normalized())


def forearm_t(p):
    s, E, W, S = side_pts(p)
    return (p - E).dot((W - E).normalized())


def morph(co):
    """Ajustes de contextura del trabajador sobre la malla base: algo de guata y cuello mas grueso."""
    c = co.copy()
    if c.y < 0.02:
        c.y -= 0.02 * G(c.z - 1.03, 0.09) * G(c.x, 0.13) * sstep(0.02, -0.06, c.y)
    if 1.38 < c.z < 1.48 and abs(c.x) < 0.09:
        k = 0.06 * sstep(1.38, 1.41, c.z) * sstep(1.48, 1.45, c.z)
        c.x *= 1 + k
        c.y = (c.y + 0.03) * (1 + k) - 0.03
    return c


def load_base():
    with bpy.data.libraries.load(BASE, link=False) as (src, dst):
        dst.objects = ['GEO-body_male_realistic']
    ob = dst.objects[0]
    COLL.objects.link(ob)
    meshes = {}
    for lv in (1, 2):
        ob.modifiers[0].levels = lv
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        for v in me.vertices:
            v.co = morph(v.co)
        meshes[lv] = me
    bpy.data.objects.remove(ob)
    return meshes


def cut(bm, co, no, region=None):
    """Corta con un plano (Bisect) y borra el lado hacia donde apunta 'no' (solo dentro de 'region')."""
    co, no = Vector(co), Vector(no)
    if region is None:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    else:
        geom = [v for v in bm.verts if region(v.co)] + [e for e in bm.edges if region((e.verts[0].co + e.verts[1].co) / 2)] + \
               [f for f in bm.faces if region(f.calc_center_median())]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, clear_outer=True)


def shell(name, me, keep, mat, off=None, thick=0.0, smooth=0, cuts=(), uv=None, subd=0, disp=0.0):
    """Cascara extraida de otra malla: seleccion gruesa (keep), cortes limpios con planos, suavizado
    (borra la anatomia bajo la tela), desplazamiento por la normal y grosor con Solidify."""
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    for c in cuts:
        cut(bm, *c)
    for _ in range(smooth):
        bmesh.ops.smooth_vert(bm, verts=bm.verts[:], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
    if off is not None:
        moves = [(v, v.normal.copy() * off(v.co, v.normal)) for v in bm.verts]
        for v, d in moves:
            v.co += d
    if uv is not None:
        lay = bm.loops.layers.uv.verify()
        for f in bm.faces:
            for lp in f.loops:
                lp[lay].uv = uv(lp.vert.co)
    out = bpy.data.meshes.new(name)
    bm.to_mesh(out)
    bm.free()
    ob = link(name, out, mat)
    if subd:
        subsurf(ob, subd)
    if disp:
        tx = bpy.data.textures.new(name + '_n', 'CLOUDS')
        tx.noise_scale = 0.004
        dm = ob.modifiers.new('Displace', 'DISPLACE')
        dm.texture = tx
        dm.strength = disp
    if thick:
        solidify(ob, thick)
    apply(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def cloth_off(p, n):
    """Holgura del overol + pliegues: recogido bajo el cinturon, codos, punos, pantalon sobre la bota."""
    s, E, W, S = side_pts(p)
    ax = abs(p.x)
    o = 0.004 * noise.noise(Vector((p.x * 14, p.y * 14, p.z * 9))) + 0.0018 * noise.noise(p * 42)
    ang = atan2(p.x, -(p.y + 0.02))
    t = 0.017 + 0.005 * G(p.z - 1.0, 0.09)
    t += 0.0065 * G(p.z - 1.065, 0.04) * sin(ang * 26 + 2.5 * noise.noise(p * 10))
    t += 0.0045 * G(p.z - 0.955, 0.03) * sin(ang * 22 + 1.0)
    t += 0.004 * G(p.z - 1.33, 0.05) * sin(ang * 9 + p.z * 40)
    A = (W - S).normalized()
    ta = (p - S).dot(A)
    La = (W - S).length
    a = 0.016 + 0.008 * G(ta - 0.27, 0.05) * sin(ta * 150 + 3 * noise.noise(p * 12))
    a += 0.0065 * G(ta - (La - 0.09), 0.03) * sin(ta * 190 + 2 * noise.noise(p * 15))
    a -= 0.006 * sstep(La - 0.09, La - 0.04, ta)
    a += 0.0045 * noise.noise(Vector((p.x * 9, p.y * 25, p.z * 9)))
    l = 0.021 + 0.0065 * noise.noise(Vector((p.x * 22, p.y * 22, p.z * 3.5)))
    l += 0.009 * G(p.z - 0.405, 0.045) * sin(p.z * 120 + 4 * noise.noise(p * 9)) * (0.6 + 0.6 * noise.noise(p * 20 + Vector((3, 1, 2))))
    l += 0.004 * G(p.z - 0.5, 0.03) * sin(ang * 3 + p.z * 140)
    l *= sstep(0.335, 0.375, p.z)
    wa = sstep(0.19, 0.235, ax) if p.z > 0.85 else 0.0
    wl = sstep(0.87, 0.79, p.z)
    return (t * (1 - wa) + a * wa) * (1 - wl) + l * wl + o


def torso_only(p):
    return abs(p.x) < 0.2 and p.z > 0.84


def build_overall(me1):
    def keep(p):
        if p.z < 0.28 or p.z > 1.5:
            return False
        return wrist_d(p) < 0.02
    cuts = [((0, 0, 0.30), (0, 0, -1)), ((0, -0.03, 1.425), (0, -0.3, 1), lambda p: abs(p.x) < 0.13)]
    for s in (-1, 1):
        m = Vector((s, 1, 1))
        A = ((WRI - ELB) * m).normalized()
        cuts.append((WRI * m + A * -0.012, A, lambda p, s=s: p.x * s > 0.2))
    surf = shell('Overol', me1, keep, M['overol'], cloth_off, 0.0, smooth=14, cuts=cuts, subd=1)
    surf_me = surf.data.copy()
    tbvh = bvh_world(surf)
    solidify(surf, 0.004)
    apply(surf)
    # cuello alto inclinado (mas bajo adelante para no chocar con la mandibula)
    collar = shell('Overol_cuello', me1, lambda p: abs(p.x) < 0.12 and 1.36 < p.z < 1.52 and p.y > -0.15, M['overol'],
                   lambda p, n: 0.013 + 0.0015 * noise.noise(p * 40), 0.005, smooth=6,
                   cuts=[((0, -0.03, 1.41), (0, 0.3, -1)), ((0, -0.03, 1.468), (0, -0.3, 1))], subd=1)
    return surf, surf_me, tbvh, [collar]


def ang_uv(cx, cy, r):
    return lambda p: (atan2(p.x - cx, p.y - cy) * r, p.z)


def build_tapes(surf_me):
    out = []
    T = dict(off=lambda p, n: 0.0028, thick=0.0018)
    out.append(shell('Cinta_torso', surf_me, lambda p: torso_only(p) and 1.11 < p.z < 1.2, M['cinta'],
                     cuts=[((0, 0, 1.183), (0, 0, 1)), ((0, 0, 1.135), (0, 0, -1))], uv=ang_uv(0, -0.02, 0.16), **T))
    for z0, z1 in ((0.462, 0.507), (0.547, 0.592)):
        out.append(shell('Cinta_pierna', surf_me, lambda p, z0=z0, z1=z1: p.z < 0.8 and z0 - 0.02 < p.z < z1 + 0.02, M['cinta'],
                         cuts=[((0, 0, z1), (0, 0, 1)), ((0, 0, z0), (0, 0, -1))],
                         uv=lambda p: (atan2(p.x - copysign(0.1, p.x), p.y) * 0.075, p.z), **T))
    for s in (-1, 1):
        m = Vector((s, 1, 1))
        E, W = ELB * m, WRI * m
        A = (W - E).normalized()
        for t0, t1 in ((0.012, 0.052), (0.064, 0.102)):
            out.append(shell('Cinta_manga', surf_me,
                             lambda p, s=s, t0=t0, t1=t1: p.x * s > 0.21 and p.z > 0.85 and t0 - 0.02 < forearm_t(p) < t1 + 0.02, M['cinta'],
                             cuts=[(E + A * t1, A), (E + A * t0, -A)], uv=lambda p, E=E: (atan2(p.x - E.x, p.y - E.y) * 0.05, p.z), **T))
        out.append(shell('Cinta_tirante', surf_me,
                         lambda p, s=s: torso_only(p) and p.z > 1.17 and 0.09 < p.x * s < 0.16 and not (p.z > 1.41 and abs(p.x) < 0.085), M['cinta'],
                         cuts=[((s * 0.146, 0, 0), (s, 0, 0)), ((s * 0.1, 0, 0), (-s, 0, 0)), ((0, 0, 1.183), (0, 0, -1))],
                         uv=lambda p: (p.z if p.y < 0 else 2.86 - p.z, p.x), **T))
    return out


def build_gloves(me1, me2):
    out = []
    cuts = []
    for s in (-1, 1):
        m = Vector((s, 1, 1))
        A = ((WRI - ELB) * m).normalized()
        cuts.append((WRI * m + A * -0.035, -A, lambda p, s=s: p.x * s > 0.2))
    out.append(shell('Guantes', me1, lambda p: wrist_d(p) > -0.06, M['guante'],
                     lambda p, n: 0.0042 + 0.0012 * noise.noise(p * 70) + 0.0015 * sstep(-0.01, -0.035, wrist_d(p)), 0.0, smooth=4, cuts=cuts, subd=2))
    # puno de lona sobre la manga
    cuts2 = []
    for s in (-1, 1):
        m = Vector((s, 1, 1))
        A = ((WRI - ELB) * m).normalized()
        cuts2 += [(WRI * m + A * -0.068, -A, lambda p, s=s: p.x * s > 0.2), (WRI * m + A * 0.012, A, lambda p, s=s: p.x * s > 0.2)]
    out.append(shell('Guante_puno', me1, lambda p: -0.09 < wrist_d(p) < 0.04, M['lona'],
                     lambda p, n: 0.02 + 0.014 * sstep(0.0, -0.068, wrist_d(p)) + 0.002 * noise.noise(p * 30), 0.003, smooth=6, cuts=cuts2, subd=1))
    return out


def build_skin(me2):
    """Cabeza y cuello de la malla base (ojos aparte; barba y bigote en el shader de la piel)."""
    sk = shell('Cabeza', me2, lambda p: p.z > 1.37 and abs(p.x) < 0.16, M['piel'])
    sk.data.transform(Matrix.Translation(-HC))
    sk.location = HC
    bpy.context.view_layer.update()
    out = [sk]
    for s in (-1, 1):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=0.0134)
        me = bpy.data.meshes.new('Ojo')
        bm.to_mesh(me)
        bm.free()
        e = link('Ojo', me, M['ojo'])
        e.location = Vector((s * EYE_X, EYE_Y, HC.z + EYE_Z))
        e.rotation_euler = (0, 0, radians(-s * 4))
        out.append(e)

    # pelo corto: nuca, sobre las orejas y patillas (lo de arriba queda bajo el casco)
    def hair(c):
        p = c + HC
        if abs(p.x) > 0.07 and 1.505 < p.z < 1.615 and -0.078 < p.y < 0.005:
            return False
        if p.y > -0.055 and p.z > 1.505:
            return True
        return p.z > 1.63 and p.y > -0.12
    h = shell('Pelo', sk.data, hair, M['pelo'], lambda p, n: 0.0014, 0.0032, disp=0.0012)
    h.location = HC
    out.append(h)
    return out


def measure_head(skin):
    """Ajusta el casco a la cabeza medida: ancho y fondo a 4 cm sobre los ojos, y la coronilla."""
    global HELM, HSX, HSY
    vs = [skin.matrix_world @ v.co for v in skin.data.vertices]
    top = max(v.z for v in vs)
    band = [v for v in vs if abs(v.z - (HC.z + 0.045)) < 0.006]
    hw = max(abs(v.x) for v in band)
    y0, y1 = min(v.y for v in band), max(v.y for v in band)
    HSX = (hw + 0.016) / 0.101
    HSY = ((y1 - y0) / 2 + 0.016) / 0.101
    HELM = Vector((0.0, (y0 + y1) / 2, top + 0.03 - 0.119))
    print('CABEZA top %.3f ancho %.3f fondo %.3f -> casco %s' % (top, hw * 2, y1 - y0, tuple(round(c, 3) for c in HELM)))


def build_overall_details(torso, bvh):
    out = []
    # tapeta del cierre central y cierre
    pts, nrm = [], []
    for k in range(30):
        z = 0.88 + (1.43 - 0.88) * k / 29
        h, n = cast(bvh, (0, -1, z), (0, 1, 0))
        if h:
            pts.append(h); nrm.append(n)
    out.append(ribbon('Tapeta', pts, nrm, 0.042, M['overol'], 0.003, 0.004))
    # costuras: canesu delante y atras, costados del torso (cordon fino en relieve)
    for dy, z in ((-1, 1.37), (1, 1.36)):
        sp_, sn_ = [], []
        for k in range(25):
            x = -0.15 + 0.3 * k / 24
            h, n = cast(bvh, (x, dy, z - 0.02 * abs(x) / 0.165), (0, -dy, 0))
            if h:
                sp_.append(h); sn_.append(n)
        out.append(ribbon('Costura_canesu', sp_, sn_, 0.006, M['overol'], 0.0012, 0.0015))
    zp = [p + n * 0.0075 + Vector((0.006, 0, 0)) for p, n in zip(pts, nrm)]
    out.append(rbox('Tirador_cierre', (0.008, 0.003, 0.022), pts[-3] + nrm[-3] * 0.01 + Vector((0.006, 0, -0.012)), M['acero'], 0.001))
    # bolsillos de pecho con tapa y boton
    for s in (-1, 1):
        C = Vector((s * 0.06, -1, 1.25))
        out.append(patch('Bolsillo', bvh, C, Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0)), 0.074, 0.115, M['overol'], 0.003, 0.004, bev=0.0015))
        out.append(patch('Tapa_bolsillo', bvh, C + Vector((0, 0, 0.064)), Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0)), 0.078, 0.036,
                         M['overol'], 0.008, 0.004, nu=8, nv=3, bev=0.0015))
        h, n = cast(bvh, (s * 0.06, -1, 1.302), (0, 1, 0))
        b = cyl('Boton', 0.006, 0.004, h + n * 0.013, M['negro'], n=16)
        b.rotation_euler = n.to_track_quat('Z', 'Y').to_euler()
        out.append(b)
    # lapiz en el bolsillo izquierdo
    h, n = cast(bvh, (0.045, -1, 1.29), (0, 1, 0))
    out.append(cyl('Lapiz', 0.0042, 0.13, h + n * 0.012 + Vector((0, 0, 0.0)), M['laton'], (4, 0, 0), 12))
    # nombre bordado sobre el bolsillo derecho y TURNO C en la espalda (Shrinkwrap sobre la tela)
    h, n = cast(bvh, (-0.06, -1, 1.345), (0, 1, 0))
    out.append(patch('Parche_nombre', bvh, Vector((-0.06, -1, 1.342)), Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0)),
                     0.078, 0.022, M['tela_osc'], 0.004, 0.002, nu=8, nv=2))
    out.append(text('Nombre', 'J. TALBOT', 0.0115, (-0.06, h.y - 0.02, 1.337), (90, 0, 0), torso, 0.0062, bvh=bvh))
    out.append(text('Espalda', 'TURNO C', 0.04, (0, 0.25, 1.3), (90, 0, 180), torso, 0.004, 0.0015, bvh=bvh))
    out.append(text('Espalda2', 'NIVEL -640', 0.022, (0, 0.25, 1.255), (90, 0, 180), torso, 0.004, 0.0012, bvh=bvh))
    return out


def text(name, body, size, loc, rot, target, off, thick=0.0008, bvh=None):
    cu = bpy.data.curves.new(name, 'FONT')
    cu.body = body
    cu.size = size
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    tmp = bpy.data.objects.new('tmp', cu)
    COLL.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp)
    # subdividir para que el Shrinkwrap curve las letras con la tela
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    ob = link(name, me, M['letra'], smooth=False)
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    bpy.context.view_layer.update()
    sw = ob.modifiers.new('Shrinkwrap', 'SHRINKWRAP')
    sw.target = target
    sw.wrap_method = 'PROJECT'
    sw.use_negative_direction = True
    sw.use_positive_direction = True
    sw.use_project_z = True
    sw.offset = off
    apply(ob)
    if bvh is not None:
        mw = ob.matrix_world
        iw = mw.inverted()
        for v in ob.data.vertices:
            w = mw @ v.co
            loc_, n_, _, d_ = bvh.find_nearest(w)
            if loc_ is not None and d_ > off * 2.5:
                v.co = iw @ (loc_ + n_ * off)
    solidify(ob, thick, 1.0)
    apply(ob)
    return ob


# ================================================================== CINTURON MINERO
def build_belt(surf_me, bvh):
    out = [shell('Cinturon', surf_me, lambda p: torso_only(p) and 0.96 < p.z < 1.06, M['cuero'], lambda p, n: 0.009, 0.005,
                 cuts=[((0, 0, 1.035), (0, 0, 1)), ((0, 0, 0.985), (0, 0, -1))])]
    hf, nf = cast(bvh, (0, -1, 1.01), (0, 1, 0))
    fy = hf.y - 0.012
    out.append(rbox('Hebilla', (0.075, 0.008, 0.06), (0, fy - 0.002, 1.01), M['inox'], 0.004))
    out.append(rbox('Hebilla_centro', (0.05, 0.006, 0.034), (0, fy - 0.006, 1.01), M['cuero'], 0.003))
    # bateria de la lampara: atras, lado derecho del trabajador (x negativo)
    h_, n_ = cast(bvh, (-0.1, 1, 1.01), (0, -1, 0))
    rz = math.degrees(atan2(-n_.x, n_.y))
    bpos = h_ + n_ * 0.045
    bat = rbox('Bateria_lampara', (0.09, 0.042, 0.125), bpos + Vector((0, 0, 0.005)), M['negro'], 0.008, (0, 0, rz))
    out.append(bat)
    out.append(rbox('Bateria_tapa', (0.094, 0.046, 0.022), bpos + Vector((0, 0, 0.07)), M['acero'], 0.005, (0, 0, rz)))
    out.append(rbox('Bateria_etiqueta', (0.06, 0.002, 0.04), bpos + n_ * 0.022 + Vector((0, 0, 0.0)), M['amarillo'], 0.001, (0, 0, rz)))
    # autorrescatador: caja de acero inoxidable con banda naranja, en la cadera izquierda
    h2, n2 = cast(bvh, (0.0, 0.01, 0.99), (1, 0, 0))
    rz2 = math.degrees(atan2(-n2.x, n2.y))
    spos = h2 + n2 * 0.055
    out.append(rbox('Autorrescatador', (0.065, 0.12, 0.165), spos + Vector((0, 0, -0.02)), M['inox'], 0.018, (0, 0, rz2 + 90), 4))
    out.append(rbox('Autorrescatador_banda', (0.069, 0.124, 0.03), spos + Vector((0, 0, 0.035)), M['filtro'] if False else M['amarillo'], 0.01, (0, 0, rz2 + 90), 3))
    out.append(rbox('Autorrescatador_sello', (0.071, 0.02, 0.07), spos + Vector((0, 0, -0.02)), M['negro'], 0.004, (0, 0, rz2 + 90)))
    # porta guantes / mosqueton al frente izquierdo
    h3, n3 = cast(bvh, (0.11, -1, 1.0), (0, 1, 0))
    out.append(cyl('Mosqueton', 0.016, 0.004, h3 + n3 * 0.022 + Vector((0, 0, -0.03)), M['acero'], (90, 0, 20), 20))
    return out, bpos


# ================================================================== BOTAS de goma
BOOT_SLICES = [  # z, medio ancho delante, punta (y), medio ancho atras, talon (y)
    (0.375, 0.058, -0.064, 0.058, 0.068), (0.30, 0.055, -0.061, 0.055, 0.064), (0.22, 0.051, -0.058, 0.05, 0.061),
    (0.165, 0.05, -0.062, 0.048, 0.064), (0.13, 0.052, -0.095, 0.047, 0.068), (0.105, 0.054, -0.15, 0.047, 0.07),
    (0.085, 0.056, -0.198, 0.046, 0.07), (0.065, 0.057, -0.232, 0.046, 0.07), (0.045, 0.057, -0.25, 0.045, 0.068),
    (0.025, 0.056, -0.254, 0.044, 0.064), (0.014, 0.053, -0.248, 0.04, 0.058)]


def _outline(bm, z, wf, fr, wb, bk, n, scale=1.0):
    ring = []
    for k in range(n):
        ang = 2 * pi * k / n
        ca, sa = cos(ang), sin(ang)
        w = wb + (wf - wb) * sstep(0.35, -0.35, sa)
        pw = 2.3 if sa >= 0 else 2.3 + 0.8 * sstep(0.2, 0.05, z)
        x = copysign(abs(ca) ** (2 / pw), ca) * w * scale
        y = (abs(sa) ** (2 / pw)) * (fr if sa < 0 else bk) * scale
        ring.append(bm.verts.new((x, y, z)))
    return ring


def _stack(name, slices, mat, n, caps, scale=1.0, sub=3, solid=0.0):
    rows = []
    for i in range(len(slices) - 1):
        a, b = slices[i], slices[i + 1]
        for k in range(sub):
            t = k / sub
            rows.append(tuple(a[j] + (b[j] - a[j]) * t for j in range(5)))
    rows.append(slices[-1])
    bm = bmesh.new()
    rings = [_outline(bm, *r, n, scale) for r in rows]
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    if caps[0]:
        bm.faces.new(list(reversed(rings[0])))
    if caps[1]:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]) if all(caps) else None
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    f0 = bm.faces[0]
    c0 = Vector((0, 0, f0.calc_center_median().z))
    if f0.normal.dot(f0.calc_center_median() - c0) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = link(name, me, mat)
    if solid:
        solidify(ob, solid)
    subsurf(ob, 2)
    apply(ob)
    return ob


def boot(x, y=0.0, sc=1.0, rz=0.0):
    """Bota de goma minera de cana alta (frente = -Y) hecha por cortes horizontales: cana que se angosta en el
    tobillo, talon redondo y empeine que baja suave hasta la punta; suela amarilla con la misma huella,
    taco y cocada, borde de la cana y tirador."""
    out = [_stack('Bota', BOOT_SLICES, M['goma'], 28, (False, True), solid=0.005)]
    nonlocal_sc = sc
    sole = [(0.032, 0.057, -0.255, 0.045, 0.066), (0.02, 0.057, -0.256, 0.045, 0.066), (0.008, 0.055, -0.25, 0.043, 0.062)]
    out.append(_stack('Bota_suela', sole, M['amarillo'], 28, (True, True), scale=1.07, sub=2))
    out.append(rbox('Bota_taco', (0.084, 0.07, 0.009), (0, 0.028, 0.006), M['goma'], 0.003))
    for k in range(7):
        out.append(rbox('Bota_cocada', (0.1 - 0.004 * abs(k - 3), 0.013, 0.008), (0, -0.035 - k * 0.029, 0.005), M['goma'], 0.003))
    out.append(tube('Bota_tirador', [(0, 0.066, 0.335), (0, 0.082, 0.365), (0, 0.068, 0.392)], 0.0065, M['goma']))
    out.append(_stack('Bota_borde', [(0.385, 0.062, -0.068, 0.062, 0.072), (0.362, 0.062, -0.068, 0.062, 0.072)], M['goma'], 28,
                      (False, False), sub=1, solid=0.006))
    for ob in out:
        ob.data.transform(Matrix.Translation((x, y, 0.0)) @ Matrix.Rotation(rz, 4, 'Z') @ Matrix.Diagonal((sc, sc, 1.0, 1.0)) @ ob.matrix_basis)
        ob.matrix_basis = Matrix.Identity(4)
        ob.data.update()
    return out


# ================================================================== CASCO, LAMPARA, OREJERAS, LENTES
def build_helmet():
    prof = [(0.0, 0.108), (0.035, 0.104), (0.065, 0.091), (0.085, 0.07), (0.097, 0.045), (0.101, 0.022), (0.102, 0.004),
            (0.106, -0.002), (0.114, -0.005), (0.122, -0.006)]
    me = bpy.data.meshes.new('Casco_perfil')
    me.from_pydata([(r, 0, z) for r, z in prof], [(i, i + 1) for i in range(len(prof) - 1)], [])
    ob = link('Casco', me, M['casco'])
    sc = ob.modifiers.new('Screw', 'SCREW')
    sc.steps = 96
    sc.render_steps = 96
    sc.use_merge_vertices = True
    sc.use_normal_calculate = True
    apply(ob)
    sx, sy = HSX, HSY
    for v in ob.data.vertices:
        x, y, z = v.co
        r = sqrt(x * x + y * y)
        if r > 0:
            ux, uy = x / r, y / r
            if r > 0.1025:                                       # ala: visera frontal y caida leve
                front = max(0.0, -uy) ** 2
                ext = (r - 0.1025) / 0.0195
                r += 0.05 * front * ext
                z -= 0.012 * front * ext - 0.003 * max(0.0, uy) * ext
            x, y = ux * r, uy * r
            if z < 0.03:
                z += 0.014 * abs(ux) ** 3 * sstep(0.03, 0.0, z)
        v.co = Vector((x * sx, y * sy, z * 1.1))
    ob.data.update()
    solidify(ob, 0.0035, -1.0)
    subsurf(ob, 1)
    apply(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.location = HELM
    bpy.context.view_layer.update()
    out = [ob]
    bvh = bvh_world(ob)
    # nervio central de adelante hacia atras + dos nervios laterales
    for xo in (0.0, -0.034, 0.034):
        pts, nrm = [], []
        for k in range(25):
            y = -0.1 + 0.2 * k / 24
            h, n = cast(bvh, (HELM.x + xo, HELM.y + y, HELM.z + 0.4), (0, 0, -1))
            if h and h.z > HELM.z + 0.05:
                pts.append(h); nrm.append(n)
        w = 0.022 if xo == 0 else 0.01
        out.append(ribbon('Casco_nervio', pts, nrm, w, M['casco'], 0.0, 0.007 if xo == 0 else 0.004))
        bevel(out[-1], 0.002, 2, 30); apply(out[-1])
    # portalampara y lampara minera LED
    h, n = cast(bvh, (0, -1, HELM.z + 0.055), (0, 1, 0))
    out.append(rbox('Portalampara', (0.05, 0.014, 0.05), h + Vector((0, -0.006, 0)), M['casco'], 0.004))
    lc = h + Vector((0, -0.036, 0.002))
    out.append(cyl('Lampara_cuerpo', 0.027, 0.046, lc, M['negro'], (90, 0, 0), 32, 0.003))
    out.append(loft('Lampara_bisel', [(lc + Vector((0, -0.022, 0)), 0.064, 0.064), (lc + Vector((0, -0.032, 0)), 0.064, 0.064)],
                    M['acero'], (1, 0, 0), 32, 2.0, (False, False), 1, subd=1, solid=0.005)[0])
    out.append(cyl('Lampara_reflector', 0.026, 0.004, lc + Vector((0, -0.027, 0)), M['inox'], (90, 0, 0), 32))
    out.append(cyl('Lampara_led', 0.0085, 0.004, lc + Vector((0, -0.029, 0)), M['luz'], (90, 0, 0), 24))
    out.append(cyl('Lampara_mica', 0.026, 0.002, lc + Vector((0, -0.031, 0)), M['lente'], (90, 0, 0), 32))
    out.append(cyl('Lampara_perilla', 0.007, 0.012, lc + Vector((0.0, 0.0, 0.03)), M['negro'], (0, 0, 0), 16))
    # clip de cable atras y adhesivos reflectantes
    hb, nb = cast(bvh, (0, 1, HELM.z + 0.04), (0, -1, 0))
    out.append(rbox('Clip_cable', (0.03, 0.012, 0.02), hb + nb * 0.004, M['negro'], 0.003))
    for C, U, D in (((-1, HELM.y, HELM.z + 0.065), (0, 1, 0), (1, 0, 0)), ((1, HELM.y, HELM.z + 0.065), (0, -1, 0), (-1, 0, 0)),
                    ((0, 1, HELM.z + 0.075), (-1, 0, 0), (0, -1, 0))):
        out.append(patch('Casco_adhesivo', bvh, Vector(C), Vector(U), Vector((0, 0, 1)), Vector(D), 0.06, 0.016, M['cinta'], 0.0008, 0.0008, 6, 2))
    # ranuras laterales para las orejeras
    slots = {}
    for s in (-1, 1):
        hs, ns = cast(bvh, (s * 1, HELM.y, HELM.z + 0.03), (-s, 0, 0))
        out.append(rbox('Casco_ranura', (0.012, 0.03, 0.022), hs + ns * 0.004, M['negro'], 0.003))
        slots[s] = hs + ns * 0.008
    return out, bvh, lc, hb + nb * 0.01, slots


def build_earmuffs(slots):
    out = []
    for s in (-1, 1):
        cz = EAR.z
        cy = EAR.y
        cup, _ = loft('Orejera_copa', [((s * 0.096, cy, cz), 0.074, 0.086), ((s * 0.109, cy, cz), 0.078, 0.09),
                                       ((s * 0.121, cy, cz), 0.066, 0.078), ((s * 0.127, cy, cz), 0.042, 0.052)],
                      M['muff'], (0, 0, 1), 28, 2.3, (False, True), per=4, subd=2)
        out.append(cup)
        out.append(loft('Orejera_almohadilla', [((s * 0.084, cy, cz), 0.064, 0.076), ((s * 0.09, cy, cz), 0.072, 0.084),
                                                 ((s * 0.098, cy, cz), 0.072, 0.084)], M['negro'], (0, 0, 1), 28, 2.3, (True, False), per=3, subd=2)[0])
        sl = slots[s]
        for dy in (-0.012, 0.012):
            out.append(tube('Orejera_brazo', [(s * 0.117, cy + dy, cz + 0.03), (s * 0.122, cy + dy, cz + 0.05), (sl.x + s * 0.004, sl.y + dy, sl.z - 0.01),
                                               (sl.x, sl.y + dy, sl.z)], 0.0028, M['acero']))
        out.append(rbox('Orejera_pivote', (0.014, 0.034, 0.016), (s * 0.119, cy, cz + 0.034), M['negro'], 0.004))
    return out


def build_glasses(bvh_head):
    th = [radians(-78 + 156 * i / 40) for i in range(41)]
    rs = []
    for a in th:
        d = Vector((sin(a), -cos(a), 0))
        best = 0.0
        for dz in (-0.006, 0.004, 0.014, 0.022):
            o = HC + Vector((0, 0, EYE_Z + dz)) + d * 0.3
            h, _ = cast(bvh_head, o, -d)
            if h:
                best = max(best, ((h - HC) * Vector((1, 1, 0))).length)
        rs.append(best + 0.006)
    for _ in range(4):
        rs = [rs[0]] + [(rs[i - 1] + rs[i] * 2 + rs[i + 1]) / 4 for i in range(1, len(rs) - 1)] + [rs[-1]]
    bm = bmesh.new()
    rows = 7
    grid = []
    for j in range(rows):
        row = []
        for a, r in zip(th, rs):
            zb = EYE_Z - 0.017 + 0.013 * G(a, 0.15)
            zt = EYE_Z + 0.017
            z = zb + (zt - zb) * j / (rows - 1)
            zz = (z - EYE_Z) / 0.02
            rr = r - 0.003 * zz * zz
            row.append(bm.verts.new(HC + Vector((sin(a) * rr, -cos(a) * rr, z))))
        grid.append(row)
    for j in range(rows - 1):
        for i in range(len(th) - 1):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    me = bpy.data.meshes.new('Lentes')
    bm.to_mesh(me)
    bm.free()
    lens = link('Lentes_mica', me, M['lente'])
    solidify(lens, 0.0018, 0.0)
    subsurf(lens, 1)
    apply(lens)
    out = [lens]
    top = [v.co.copy() + Vector((0, 0, 0.001)) for v in []]
    top = [HC + Vector((sin(a) * r, -cos(a) * r, EYE_Z + 0.0175)) for a, r in zip(th, rs)]
    out.append(tube('Lentes_marco', top, 0.0022, M['negro']))
    for s, a, r in ((-1, th[0], rs[0]), (1, th[-1], rs[-1])):
        p0 = HC + Vector((sin(a) * r, -cos(a) * r, EYE_Z + 0.017))
        out.append(tube('Lentes_patilla', [p0, p0 + Vector((s * 0.004, 0.03, 0.0)), Vector((s * 0.079, EAR.y + 0.005, HC.z + EYE_Z + 0.002))], 0.0022, M['negro']))
    return out


# ================================================================== RESPIRADOR colgando y CABLE de la lampara
def build_respirator(bvh):
    out = []
    hc_, nc_ = cast(bvh, (0, -1, 1.34), (0, 1, 0))
    C = hc_ + Vector((0, -0.04, 0))
    R = Matrix.Rotation(radians(-55), 3, 'X')
    secs = [(Vector((0, 0.0, 0)), 0.118, 0.13), (Vector((0, -0.022, 0)), 0.11, 0.122), (Vector((0, -0.045, 0)), 0.082, 0.09),
            (Vector((0, -0.06, 0)), 0.04, 0.045)]
    secs = [(C + R @ c, w, h) for c, w, h in secs]
    body, _ = loft('Respirador', secs, M['goma_gris'], (1, 0, 0), 28, 2.3, (False, True), per=4, subd=2, solid=0.004)
    out.append(body)
    out.append(cyl('Respirador_valvula', 0.018, 0.012, C + R @ Vector((0, -0.064, -0.012)), M['negro'], (90 - 55, 0, 0), 24, 0.002))
    for s in (-1, 1):
        fp = C + R @ Vector((s * 0.06, -0.03, -0.012))
        f = cyl('Filtro_P100', 0.031, 0.018, fp, M['filtro'], (0, 0, 0), 32, 0.003)
        f.rotation_euler = Vector((s * 0.8, -0.55, -0.1)).to_track_quat('Z', 'Y').to_euler()
        out.append(f)
        g = cyl('Filtro_rejilla', 0.025, 0.02, fp, M['acero'], (0, 0, 0), 32)
        g.rotation_euler = f.rotation_euler
        out.append(g)
        p0 = C + R @ Vector((s * 0.058, 0.0, 0.03))
        out.append(tube('Respirador_elastico', [p0, (s * 0.085, -0.1, 1.42), (s * 0.09, -0.03, 1.462), (s * 0.06, 0.05, 1.47), (0, 0.066, 1.47)], 0.0028, M['tela_osc']))
    return out


def build_cable(helm_back, torso_bvh, bpos):
    pts = [helm_back + Vector((0, 0.004, -0.01)), helm_back + Vector((-0.008, 0.02, -0.05)), Vector((-0.02, 0.07, 1.52))]
    for k in range(9):
        z = 1.44 - 0.37 * k / 8
        x = -0.03 - 0.06 * k / 8
        h, n = cast(torso_bvh, (x, 1, z), (0, -1, 0))
        if h:
            pts.append(h + n * 0.014)
    pts.append(bpos + Vector((0, 0.0, 0.075)))
    out = [tube('Cable_lampara', [tuple(p) for p in pts], 0.0042, M['negro'], True, 16)]
    # cable que sale de la lampara y corre por el costado del casco hacia el clip
    return out


def build_lamp_cable(hbvh, lc, helm_back):
    pts = [lc + Vector((-0.012, 0.022, 0.0))]
    for k in range(1, 8):
        a = radians(-160 + 140 * k / 8) if False else None
    for k in range(8):
        ang = radians(20 + 150 * k / 7)
        d = Vector((-sin(ang), -cos(ang), 0))
        h, n = cast(hbvh, HELM + Vector((0, 0, 0.036)) + d * 0.4, -d)
        if h:
            pts.append(h + n * 0.006)
    pts.append(helm_back)
    return [tube('Cable_casco', [tuple(p) for p in pts], 0.004, M['negro'], True, 16)]


# ================================================================== ESCENA y RENDER
def look_at(ob, target):
    d = Vector(target) - ob.location
    ob.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()


def setup_render():
    try:
        SC.render.engine = 'BLENDER_EEVEE_NEXT'
    except TypeError:
        SC.render.engine = 'BLENDER_EEVEE'
    ee = SC.eevee
    for k, v in (('taa_render_samples', 96), ('use_raytracing', True), ('use_shadows', True), ('use_gtao', True)):
        if hasattr(ee, k):
            setattr(ee, k, v)
    if hasattr(ee, 'ray_tracing_options'):
        ee.ray_tracing_options.resolution_scale = '1'
    try:
        SC.view_settings.view_transform = 'Khronos PBR Neutral'
    except TypeError:
        SC.view_settings.view_transform = 'AgX'
    SC.view_settings.exposure = -0.6
    SC.render.film_transparent = False


def world(col, strength):
    w = bpy.data.worlds.new('Mundo')
    w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = col
    bg.inputs['Strength'].default_value = strength
    SC.world = w


def area(name, loc, target, power, size, col=(1, 1, 1)):
    ld = bpy.data.lights.new(name, 'AREA')
    ld.energy = power
    ld.size = size
    ld.color = col
    ob = bpy.data.objects.new(name, ld)
    SC.collection.objects.link(ob)
    ob.location = loc
    look_at(ob, target)
    return ob


def studio():
    world((0.012, 0.011, 0.01, 1), 1.0)
    floor = NT('M_piso')
    tx = floor.img('concrete_floor_worn_001_Diffuse.jpg', 0.6)
    floor.set(col=floor.mixc(0.6, tx.outputs['Color'], lin('#3A342E'), 'MULTIPLY'), rough=0.85)
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=6)
    me = bpy.data.meshes.new('Piso')
    bm.to_mesh(me)
    bm.free()
    fl = bpy.data.objects.new('Piso', me)
    SC.collection.objects.link(fl)
    me.materials.append(floor.m)
    area('Clave', (-1.8, -2.4, 3.0), (0, 0, 1.2), 650, 1.6, (1.0, 0.9, 0.78))
    area('Relleno', (2.6, -1.6, 1.4), (0, 0, 1.0), 220, 2.5, (0.8, 0.88, 1.0))
    area('Contra', (0.6, 2.6, 2.8), (0, 0, 1.4), 700, 1.2, (1.0, 0.85, 0.65))
    return [fl]


def camera(name, loc, target, lens=50):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    ob = bpy.data.objects.new(name, cd)
    SC.collection.objects.link(ob)
    ob.location = loc
    look_at(ob, target)
    return ob


def render_all():
    os.makedirs(RDIR, exist_ok=True)
    setup_render()
    studio()
    shots = [('frente', (0, -4.6, 1.0), (0, 0, 0.88), 50, 1000, 1500),
             ('tres_cuartos', (2.7, -3.6, 1.25), (0, 0, 0.9), 50, 1000, 1500),
             ('espalda', (-1.2, 4.4, 1.2), (0, 0, 0.9), 50, 1000, 1500),
             ('rostro', (0.3, -0.78, 1.6), (0, -0.04, 1.56), 85, 1000, 1000),
             ('torso', (-0.9, -1.7, 1.3), (0, 0, 1.12), 55, 1000, 1000),
             ('piernas', (0.7, -1.5, 0.45), (0, 0, 0.4), 50, 1000, 1000),
             ('manos', (0.75, -0.75, 0.95), (0.36, -0.05, 0.86), 70, 1000, 1000),
             ('bota_lado', (1.4, -0.1, 0.25), (0.11, -0.08, 0.12), 85, 1000, 700)]
    only = [a for a in ARGS if a.startswith('shot=')]
    for nm, loc, tgt, lens, rx, ry in shots:
        if only and ('shot=' + nm) not in only:
            continue
        SC.camera = camera('Cam_' + nm, loc, tgt, lens)
        SC.render.resolution_x = rx
        SC.render.resolution_y = ry
        SC.render.filepath = os.path.join(RDIR, nm + '.png')
        bpy.ops.render.render(write_still=True)
        print('RENDER', SC.render.filepath)


# ================================================================== ARMADO
def main():
    build_materials()
    meshes = load_base()
    surf, surf_me, tbvh, collar = build_overall(meshes[1])
    tapes = build_tapes(surf_me)
    det = build_overall_details(surf, tbvh)
    belt, bpos = build_belt(surf_me, tbvh)
    gl = build_gloves(meshes[1], meshes[2])
    for sd in (-1, 1):
        ft = [v.co for v in meshes[1].vertices if v.co.x * sd > 0.02 and 0.2 < v.co.z < 0.27]
        c = sum(ft, Vector()) / len(ft)
        hw = max(abs(v.x - c.x) for v in ft)
        hd = max(abs(v.y - c.y) for v in ft)
        toe = min((v.co for v in meshes[1].vertices if v.co.x * sd > 0.02 and v.co.z < 0.04), key=lambda q: q.y)
        sc_ = max(1.0, (hw + 0.005) / 0.05, (hd + 0.005) / 0.058)
        rz = atan2(toe.x - c.x, -(toe.y - c.y)) * 0.6
        boot(c.x, c.y, sc_, -rz)
        print('BOTA', sd, tuple(round(q, 3) for q in c), 'escala %.2f giro %.1f' % (sc_, math.degrees(rz)))
    skin = build_skin(meshes[2])
    hbvh = bvh_world(skin[0])
    measure_head(skin[0])
    helmet, helm_bvh, lc, hback, slots = build_helmet()
    muffs = build_earmuffs(slots)
    glasses = build_glasses(hbvh)
    resp = build_respirator(tbvh)
    cable = build_cable(hback, tbvh, bpos) + build_lamp_cable(helm_bvh, lc, hback)
    # luz real de la lampara (apagada en el estudio, se usa en el juego / render de mina)
    ld = bpy.data.lights.new('Luz_lampara', 'SPOT')
    ld.energy = 0.0
    ld.spot_size = radians(40)
    ld.color = (1.0, 0.95, 0.85)
    lo = bpy.data.objects.new('Luz_lampara', ld)
    COLL.objects.link(lo)
    lo.location = lc + Vector((0, -0.035, 0))
    lo.rotation_euler = (radians(90), 0, 0)
    n = sum(len(o.data.polygons) for o in COLL.objects if o.type == 'MESH')
    print('TRABAJADOR objetos', len(COLL.objects), 'caras', n)
    os.makedirs(os.path.join(ROOT, 'model'), exist_ok=True)
    if '--render' in ARGS:
        render_all()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'model', 'trabajador.blend'))
    print('GUARDADO model/trabajador.blend')


main()
