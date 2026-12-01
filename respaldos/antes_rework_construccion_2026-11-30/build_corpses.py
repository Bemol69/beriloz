"""Cuerpos de la cuadrilla para la zona 2. Parten del trabajador J. Carcamo (model/trabajador.blend, hecho sobre
Human Base Meshes CC0) y se dejan en posturas de caida con un esqueleto simple hecho a mano.

(19-11) Rehecho. La version anterior unia todas las piezas y las reducia juntas: la capa interior del overol
(solidify de 4 mm) atravesaba la exterior y el cuerpo se veia astillado; ademas solo giraba el cuerpo entero (de pie
y acostado, tieso). Ahora:
  1) cada prenda pierde su capa interior (se detecta con un rayo corto hacia afuera que choca con la capa de
     afuera de la misma pieza) y se reduce por separado;
  2) pesos de piel por posicion (pelvis, columna, pecho, cuello, cabeza, brazo, antebrazo, mano, muslo, pierna,
     pie). Como el peso depende solo de la posicion de reposo, la ropa, los guantes y las botas se doblan igual y
     no se atraviesan. Las piezas chicas y rigidas (hebillas, bateria, lampara) se mueven enteras;
  3) tres posturas de caida (boca abajo, de espaldas, de costado). Cada hueso de las extremidades y la cabeza
     "cae": se gira hacia el piso hasta que su malla lo toca, como un cuerpo sin tono muscular.

Uso: blender -b model/trabajador.blend -P tools/build_corpses.py   ->  godot/models/cuerpos.glb
"""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COL = {'M_overol': (0.62, 0.27, 0.07), 'M_piel': (0.55, 0.42, 0.36), 'M_casco': (0.82, 0.8, 0.74),
       'M_goma': (0.04, 0.04, 0.04), 'M_cinta': (0.7, 0.7, 0.68), 'M_cuero': (0.16, 0.09, 0.05),
       'M_amarillo': (0.75, 0.55, 0.08), 'M_plastico_negro': (0.05, 0.05, 0.05), 'M_inox': (0.55, 0.56, 0.58),
       'M_acero_oscuro': (0.18, 0.18, 0.19), 'M_letras': (0.08, 0.08, 0.08), 'M_pelo': (0.06, 0.045, 0.035),
       'M_guante': (0.62, 0.6, 0.55), 'M_lona_amarilla': (0.66, 0.5, 0.18), 'M_goma_gris': (0.33, 0.34, 0.35),
       'M_tela_oscura': (0.12, 0.13, 0.15), 'M_orejera': (0.75, 0.6, 0.08), 'M_ojo': (0.8, 0.78, 0.74),
       'M_lente': (0.3, 0.32, 0.33), 'M_luz': (0.9, 0.88, 0.8), 'M_laton': (0.69, 0.54, 0.29),
       'M_filtro_p100': (0.7, 0.24, 0.45)}
TRI_BUDGET = 90000          # triangulos por cuerpo (tres en pantalla a la vez)

# ------------------------------------------------------------------ 1) piezas evaluadas, en coordenadas de mundo
deps = bpy.context.evaluated_depsgraph_get()
parts = []
for ob in list(bpy.data.objects):
    if ob.type != 'MESH' or ob.hide_render or ob.hide_get() or ob.name.startswith('Piso') or max(ob.dimensions) > 2.5:
        continue
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(deps), depsgraph=deps)
    me.transform(ob.matrix_world)
    nob = bpy.data.objects.new('p_' + ob.name, me)
    bpy.context.scene.collection.objects.link(nob)
    parts.append(nob)
for ob in list(bpy.data.objects):
    if ob not in parts:
        bpy.data.objects.remove(ob)

# materiales planos con nombre (los procedurales no se exportan); dos caras: la ropa queda de una sola capa
mats = {}
for p in parts:
    for slot in p.material_slots:
        old = slot.material
        nm = old.name.split('.')[0] if old else 'M_overol'
        if nm not in mats:
            m = bpy.data.materials.new('C_' + nm)
            m.use_nodes = True
            bsdf = m.node_tree.nodes.get('Principled BSDF')
            c = COL.get(nm, (0.4, 0.4, 0.4))
            bsdf.inputs['Base Color'].default_value = (c[0], c[1], c[2], 1.0)
            bsdf.inputs['Roughness'].default_value = 0.8
            m.use_backface_culling = False
            mats[nm] = m
        slot.material = mats[nm]
for nm, m in mats.items():
    m.name = nm


# ------------------------------------------------------------------ 2) sin capa interior y reducidas por separado
SEGS = [((0, 0, 0.88), (0, 0, 1.45)), ((0, -0.02, 1.5), (0, -0.02, 1.62)),
        ((0.18, 0, 1.36), (0.29, 0, 1.11)), ((0.29, 0, 1.11), (0.345, -0.03, 0.955)), ((0.345, -0.03, 0.955), (0.41, -0.09, 0.76)),
        ((0.09, 0, 0.9), (0.12, 0, 0.5)), ((0.12, 0, 0.5), (0.15, 0.04, 0.09)), ((0.15, 0.04, 0.09), (0.15, -0.15, 0.05))]
SEGS = [(Vector(a), Vector(b)) for a, b in SEGS] + [(Vector((-a[0], a[1], a[2])), Vector((-b[0], b[1], b[2]))) for a, b in SEGS[2:]]


def axis_pt(c):
    best, bd = None, 9.0
    for a, b in SEGS:
        ab = b - a
        t = max(0.0, min(1.0, (c - a).dot(ab) / ab.length_squared))
        q = a + ab * t
        d = (c - q).length
        if d < bd:
            best, bd = q, d
    return best


def strip_inner(ob, reach=0.009):
    """Capa interior de una prenda con solidify: hay otra cara de la misma pieza a menos de 9 mm por detras y la
    normal apunta hacia el eje del cuerpo (hueso mas cercano)."""
    me = ob.data
    if len(me.polygons) < 300:
        return 0
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    bvh = BVHTree.FromBMesh(bm)
    kill = []
    for f in bm.faces:
        n = f.normal
        if n.length < 0.5:
            continue
        c = f.calc_center_median()
        if n.dot(axis_pt(c) - c) <= 0.0:
            continue
        hit = bvh.ray_cast(c - n * 0.0006, -n, reach)
        if hit[0] is not None:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context='FACES')
    bm.to_mesh(me)
    bm.free()
    return len(kill)


removed = 0
for p in parts:
    removed += strip_inner(p)
tri_of = lambda ob: sum(len(pl.vertices) - 2 for pl in ob.data.polygons)
total = sum(tri_of(p) for p in parts)
print('caras interiores quitadas', removed, ' triangulos', total)
heavy = [p for p in parts if tri_of(p) > 1500]
light = total - sum(tri_of(p) for p in heavy)
ratio = max(0.05, min(1.0, (TRI_BUDGET - light) / max(1, total - light)))
for p in heavy:
    md = p.modifiers.new('Dec', 'DECIMATE')
    md.ratio = ratio
    bpy.context.view_layer.objects.active = p
    bpy.ops.object.modifier_apply(modifier='Dec')
print('reduccion', round(ratio, 3), ' triangulos', sum(tri_of(p) for p in parts))

# ------------------------------------------------------------------ 3) esqueleto (pose de reposo: de pie, Z arriba, frente -Y, izquierda +X)
BONES = {}      # nombre -> (padre, pivote, punta)
def bone(name, parent, piv, tip=None):
    BONES[name] = (parent, Vector(piv), Vector(tip) if tip else None)


bone('pelvis', None, (0, 0, 0.95))
bone('spine', 'pelvis', (0, 0, 1.02))
bone('chest', 'spine', (0, 0, 1.2))
bone('neck', 'chest', (0, 0, 1.40))
bone('head', 'neck', (0, -0.01, 1.47))
for s, sd in ((1, 'L'), (-1, 'R')):
    bone('uarm' + sd, 'chest', (0.18 * s, 0, 1.36), (0.29 * s, 0, 1.11))
    bone('farm' + sd, 'uarm' + sd, (0.29 * s, 0, 1.11), (0.345 * s, -0.03, 0.955))
    bone('hand' + sd, 'farm' + sd, (0.345 * s, -0.03, 0.955), (0.43 * s, -0.10, 0.72))
    bone('thigh' + sd, 'pelvis', (0.09 * s, 0.0, 0.90), (0.12 * s, 0.0, 0.50))
    bone('shin' + sd, 'thigh' + sd, (0.12 * s, 0.0, 0.50), (0.15 * s, 0.04, 0.09))
    bone('foot' + sd, 'shin' + sd, (0.15 * s, 0.04, 0.09), (0.15 * s, -0.22, 0.03))
NAMES = list(BONES.keys())
IDX = {n: i for i, n in enumerate(NAMES)}
CHILDREN = {n: [m for m in NAMES if BONES[m][0] == n] for n in NAMES}


def subtree(n):
    out = [n]
    for c in CHILDREN[n]:
        out += subtree(c)
    return out


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def weights(P):
    """Pesos por posicion de reposo (N x huesos)."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    W = np.zeros((len(P), len(NAMES)))
    # brazos: la linea hombro-codo-muneca-punta de la mano baja hacia afuera (pose A)
    xa = np.interp(z, [0.72, 0.955, 1.11, 1.36], [0.43, 0.345, 0.29, 0.18])
    arm = ss(xa - 0.13, xa - 0.035, ax) * ss(1.47, 1.30, z) * ss(0.62, 0.70, z)     # axila blanda: sin membrana
    fore = ss(1.15, 1.07, z)
    hand = ss(0.99, 0.92, z)
    leg = ss(0.99, 0.86, z)
    shin = ss(0.56, 0.44, z)
    foot = ss(0.16, 0.08, z)
    sL = ss(-0.025, 0.025, x)
    sp, ch, ne, he = ss(0.98, 1.06, z), ss(1.16, 1.24, z), ss(1.40, 1.46, z), ss(1.47, 1.53, z)
    torso = {'pelvis': 1 - sp, 'spine': sp - ch, 'chest': ch - ne, 'neck': ne - he, 'head': he}
    rest = (1 - arm) * (1 - leg)
    for k, v in torso.items():
        W[:, IDX[k]] += rest * v
    for sd, sw in (('L', (x > 0).astype(float)), ('R', (x <= 0).astype(float))):
        W[:, IDX['uarm' + sd]] += arm * sw * (1 - fore)
        W[:, IDX['farm' + sd]] += arm * sw * fore * (1 - hand)
        W[:, IDX['hand' + sd]] += arm * sw * hand
    for sd, sw in (('L', sL), ('R', 1 - sL)):
        lw = (1 - arm) * leg * sw
        W[:, IDX['thigh' + sd]] += lw * (1 - shin)
        W[:, IDX['shin' + sd]] += lw * shin * (1 - foot)
        W[:, IDX['foot' + sd]] += lw * foot
    W /= np.maximum(W.sum(axis=1, keepdims=True), 1e-6)
    return W


# datos de cada pieza: coordenadas de reposo y pesos
PD = []
for p in parts:
    n = len(p.data.vertices)
    if n == 0:
        continue
    P = np.zeros(n * 3)
    p.data.vertices.foreach_get('co', P)
    P = P.reshape(n, 3)
    if max(p.dimensions) < 0.2:      # el autorrescatador del cinturon (0,16 m) se estiraba con el brazo
        W = np.repeat(weights(P.mean(axis=0, keepdims=True)), n, axis=0)     # pieza rigida chica: se mueve entera
    else:
        W = weights(P)
    PD.append((p, P, W))
ALLP = np.concatenate([d[1] for d in PD])
ALLW = np.concatenate([d[2] for d in PD])
DOM = np.argmax(ALLW, axis=1)
print('vertices', len(ALLP))


# ------------------------------------------------------------------ 4) cinematica directa
def T(v):
    return Matrix.Translation(Vector(v))


def fk(pose, settle, shift):
    """pose: {hueso: ('loc', Matrix3) | ('dir', Vector, giro)}; settle: {hueso: angulo de caida}."""
    G = pose['_G']
    M = {}
    for n in NAMES:
        par, piv, tip = BONES[n]
        Mp = (T(shift) @ G.to_4x4()) if par is None else M[par]
        spec = pose.get(n)
        if par is None:
            Mb = Mp.copy()
        elif spec is not None and spec[0] == 'dir':
            j = Mp @ piv
            R0 = Mp.to_3x3()
            d0 = (R0 @ (tip - piv)).normalized()
            t = Vector(spec[1]).normalized()
            q = d0.rotation_difference(t)
            q = Quaternion(t, math.radians(spec[2])) @ q
            Mb = T(j) @ (q.to_matrix() @ R0).to_4x4() @ T(-piv)
        else:
            Rl = spec[1] if spec is not None else Matrix.Identity(3)
            Mb = Mp @ T(piv) @ Rl.to_4x4() @ T(-piv)
        a = settle.get(n, 0.0)
        if a != 0.0 and tip is not None:
            j = Mb @ piv
            d = (Mb.to_3x3() @ (tip - piv)).normalized()
            axis = d.cross(Vector((0, 0, -1)))
            if axis.length > 1e-4:
                Mb = T(j) @ Matrix.Rotation(a, 4, axis.normalized()) @ T(-j) @ Mb
        M[n] = Mb
    return M


def deform(M, P, W):
    mats_np = np.array([np.array(M[n]) for n in NAMES])           # B x 4 x 4
    Ph = np.concatenate([P, np.ones((len(P), 1))], axis=1)       # N x 4
    out = np.zeros((len(P), 3))
    for b in range(len(NAMES)):
        w = W[:, b]
        sel = w > 1e-4
        if not sel.any():
            continue
        out[sel] += w[sel, None] * (Ph[sel] @ mats_np[b].T)[:, :3]
    return out


def E(x=0.0, y=0.0, z=0.0):
    """Giro local en ejes de reposo (grados): X adelante/atras, Y de lado, Z torsion."""
    return (Matrix.Rotation(math.radians(z), 3, 'Z') @ Matrix.Rotation(math.radians(y), 3, 'Y') @
            Matrix.Rotation(math.radians(x), 3, 'X'))


SETTLE = ['head', 'uarmL', 'farmL', 'handL', 'uarmR', 'farmR', 'handR',
          'thighL', 'shinL', 'footL', 'thighR', 'shinR', 'footR']


def pose_body(pose, name):
    settle = {}
    # el tronco se apoya en el piso por su punto mas bajo
    M = fk(pose, settle, (0, 0, 0))
    tor = np.isin(DOM, [IDX[n] for n in ('pelvis', 'spine', 'chest')])
    V = deform(M, ALLP[tor], ALLW[tor])
    shift = (0, 0, -V[:, 2].min())
    # cada hueso cae hacia el piso hasta que su malla (y la de lo que cuelga de el) lo toca
    for n in SETTLE:
        if n in pose.get('_nosettle', []):
            continue
        sel = np.isin(DOM, [IDX[m] for m in subtree(n)])
        Ps, Ws = ALLP[sel], ALLW[sel]
        best, best_z = 0.0, -9.0
        for k in range(-5, 46):       # hacia arriba casi nada: el brazo de abajo se apoya, no se levanta
            a = math.radians(k * 2.0)
            settle[n] = a
            z = deform(fk(pose, settle, shift), Ps, Ws)[:, 2].min()
            if z >= 0.002:
                best, best_z = a, z       # el mayor giro hacia abajo que no entra al piso
            elif best_z < 0.0 and z > best_z:
                best, best_z = a, z
        settle[n] = best
    M = fk(pose, settle, shift)
    objs = []
    for p, P, W in PD:
        V = deform(M, P, W)
        V[:, 2] = np.maximum(V[:, 2], 0.0)
        me = p.data.copy()
        me.vertices.foreach_set('co', V.ravel())
        me.update()
        ob = bpy.data.objects.new(name + '_' + p.name, me)
        bpy.context.scene.collection.objects.link(ob)
        objs.append(ob)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    res = bpy.context.view_layer.objects.active
    res.name = name
    res.data.name = name
    for pl in res.data.polygons:
        pl.use_smooth = True
    # origen al centro de la huella, en el piso
    vs = np.zeros(len(res.data.vertices) * 3)
    res.data.vertices.foreach_get('co', vs)
    vs = vs.reshape(-1, 3)
    c = (vs.min(axis=0) + vs.max(axis=0)) * 0.5
    vs[:, 0] -= c[0]
    vs[:, 1] -= c[1]
    res.data.vertices.foreach_set('co', vs.ravel())
    res.data.update()
    print('CUERPO', name, 'huella', np.round(vs.max(axis=0) - vs.min(axis=0), 2), 'caidas',
          {k: round(math.degrees(v)) for k, v in settle.items()})
    return res


# boca abajo: Rx(+90) -> cabeza hacia -Y, cara al piso, la izquierda en +X. Piso = plano XY.
G_DOWN = Matrix.Rotation(math.radians(90), 3, 'X')
# de espaldas: cabeza hacia +Y, cara arriba
G_UP = Matrix.Rotation(math.radians(-90), 3, 'X')
# de costado sobre el lado derecho, mirando a -X
G_SIDE = Matrix.Rotation(math.radians(-90), 3, 'Y') @ G_UP

POSES = {
    # cayo de bruces: un brazo quedo arriba junto a la cabeza, el otro pegado al cuerpo, una pierna recogida
    'P_cuerpo_boca_abajo': {
        '_G': G_DOWN,
        'spine': ('loc', E(y=7)), 'chest': ('loc', E(y=6, z=-8)),
        'neck': ('loc', E(z=40, y=-10)), 'head': ('loc', E(z=38, y=-12)),
        'uarmL': ('dir', (0.95, -0.05, 0), 0), 'farmL': ('dir', (0.25, -0.97, 0), 0),
        'uarmR': ('dir', (-0.38, 0.92, 0), 0), 'farmR': ('dir', (-0.12, 1, 0), 0),
        'thighL': ('dir', (0.55, 0.83, 0), 0), 'shinL': ('dir', (-0.25, 0.97, 0), 0),
        'footL': ('dir', (0.35, 1, -0.35), 0),
        'thighR': ('dir', (-0.1, 1, 0), 0), 'shinR': ('dir', (-0.07, 1, 0), 0),
        'footR': ('dir', (-0.3, 1, -0.35), 0),
    },
    # de espaldas: brazos abiertos, uno doblado; piernas separadas con los pies caidos hacia afuera
    'P_cuerpo_espalda': {
        '_G': G_UP,
        'spine': ('loc', E(y=-5)), 'chest': ('loc', E(y=-4, z=6)),
        'neck': ('loc', E(z=-35, x=8)), 'head': ('loc', E(z=-30, x=10, y=10)),
        'uarmL': ('dir', (0.85, -0.5, 0), 0), 'farmL': ('dir', (0.7, 0.7, 0), 0),
        'uarmR': ('dir', (-0.42, -0.9, 0), 0), 'farmR': ('dir', (-0.3, -0.95, 0), 0),
        'thighL': ('dir', (0.28, -0.96, 0), 0), 'shinL': ('dir', (0.32, -0.95, 0), 0),
        'footL': ('dir', (0.75, -0.3, 0.6), 0),
        'thighR': ('dir', (-0.12, -0.99, 0), 0), 'shinR': ('dir', (-0.05, -1, 0), 0),
        'footR': ('dir', (-0.7, -0.3, 0.65), 0),
    },
    # de costado, medio recogido: rodillas dobladas hacia adelante, brazos hacia adelante
    'P_cuerpo_costado': {
        '_G': G_SIDE,
        'spine': ('loc', E(x=12)), 'chest': ('loc', E(x=10)),
        'neck': ('loc', E(x=15, y=-12)), 'head': ('loc', E(x=12, y=-10, z=10)),
        'uarmR': ('dir', (-0.88, -0.48, 0), 0), 'farmR': ('dir', (-0.75, 0.66, 0), 0),
        'uarmL': ('dir', (-0.3, -0.95, 0.05), 0), 'farmL': ('dir', (-0.55, -0.65, -0.5), 0),
        '_nosettle': ['uarmL'],          # el brazo de arriba queda apoyado en el costado, no cae al piso
        'thighL': ('dir', (-0.88, -0.48, 0), 0), 'shinL': ('dir', (-0.15, -0.99, 0), 0),
        'footL': ('dir', (-0.85, -0.2, -0.45), 0),
        'thighR': ('dir', (-0.45, -0.89, 0), 0), 'shinR': ('dir', (0.5, -0.87, 0), 0),
        'footR': ('dir', (-0.3, -0.5, -0.8), 0),
    },
}

made = [pose_body(POSES[n], n) for n in POSES]
for p in parts:
    bpy.data.objects.remove(p)
for ob in list(bpy.data.objects):
    if ob not in made:
        bpy.data.objects.remove(ob)
# separados en X para mirarlos juntos en el visor; en Godot cada uno se instancia por nombre
for i, ob in enumerate(made):
    ob.location.x = i * 2.5
out = os.path.join(ROOT, 'godot', 'models', 'cuerpos.glb')
if '--' in __import__('sys').argv and 'render' in __import__('sys').argv:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'renders', 'cuerpos_poses.blend'))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False, export_apply=True,
                          export_materials='EXPORT', export_yup=True)
print('EXPORTADO', out)
