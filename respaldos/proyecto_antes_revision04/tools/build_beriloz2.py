"""Beriloz v2: cuerpo humano CC0 retargeteado + piezas que siguen la superficie + alas + rig, animaciones y export.

  blender -b -P tools/build_beriloz2.py -- <etapa> [--noexport] [--norender]
  etapas (acumulativas): cuerpo | huesos | cabeza | alas | final
  - cada etapa deja renders/beriloz_v2/<etapa>_comparar.png (referencia | modelo | superpuesto), _lado y _34
  - 'final' ademas arma el rig de 41 huesos, las 7 animaciones y exporta export/beriloz_v2.glb (no toca el juego)
"""
import bpy, bmesh, os, sys
from math import radians
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector
from mathutils.kdtree import KDTree
import beriloz_skel as SK
import beriloz_body as BB
import beriloz_parts as BP
import beriloz_anim as BA
import make_textures

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
FLAGS = {a for a in ARGS if a.startswith('--')}
POS = [a for a in ARGS if not a.startswith('--')]
ORDER = ['cuerpo', 'huesos', 'cabeza', 'alas', 'final']
STAGE = POS[0] if POS else 'final'
UPTO = ORDER[:ORDER.index(STAGE) + 1]
OUT = os.path.join(ROOT, 'renders', 'beriloz_v2')
TEX = os.path.join(ROOT, 'textures')
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
coll = scene.collection

# ------------------------------------------------------------------ materiales (mismos nombres e indices que la v1)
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
    return m


MATS = [material('Beriloz_Bone', 0.6, 'bone', nstr=2.0),
        material('Beriloz_Carapace', 0.42, 'skin', metal=0.1, nstr=1.0),
        material('Beriloz_Flesh', 0.28, 'fiber', nstr=1.5),
        material('Beriloz_Feather', 0.8, 'feather', double=True, alpha=True),
        material('Beriloz_Eye', 0.3, None, emit=BP.EYE),
        material('Beriloz_Hair', 0.45, 'fiber', double=True, nstr=1.0),
        material('Beriloz_Mask', 0.28, 'mask', metal=0.0, nstr=0.6)]   # porcelana blanca lisa con sangre (textura propia)

# ------------------------------------------------------------------ cuerpo
body = BB.build(1)
bm = bmesh.new()
bm.from_mesh(body.data)
hl = bm.verts.layers.float_vector.get('hpos')
feet = [f for f in bm.faces if sum(v[hl].z for v in f.verts) / len(f.verts) < 0.075]   # pies humanos -> pie de rapaz
bmesh.ops.delete(bm, geom=feet, context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
bm.to_mesh(body.data)
bm.free()
# bajar poligonos del cuerpo para el juego (Decimate conserva grupos de vertices y el atributo hpos)
dec = body.modifiers.new('Dec', 'DECIMATE')
dec.ratio = 0.31
dec.use_symmetry = True
dec.symmetry_axis = 'X'
dg = bpy.context.evaluated_depsgraph_get()
_me = bpy.data.meshes.new_from_object(body.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
body.modifiers.clear()
_old = body.data
body.data = _me
bpy.data.meshes.remove(_old)
vs = [v.co for v in body.data.vertices]
print('[v2] cuerpo ALTO %.3f ANCHO %.3f vertices %d' % (max(v.z for v in vs), max(v.x for v in vs) - min(v.x for v in vs), len(vs)))

# ------------------------------------------------------------------ piezas
only = [s for s in UPTO if s in ('huesos', 'cabeza', 'alas')]
parts = BP.build_all(body, only=only) if only else []
print(f'[v2] piezas: {len(parts)}')


def hollow_torso(body, z0, z1, xmax=0.22):
    """Torso medio hueco: borra la masa del cuerpo entre la pelvis (z0) y el pecho (z1) y cierra los dos bordes como
    munones de carne hundidos (holes_fill + poke, centro empujado hacia adentro). Los vertices nuevos copian los pesos
    del borde mas cercano. Marca las caras/vertices del munon (atributos 'cap'/'capv') para pintarlas despues."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    dl = bm.verts.layers.deform.verify()
    capf = bm.faces.layers.int.new('cap')         # (las capas se crean ANTES: crearlas invalida referencias)
    capv = bm.verts.layers.float.new('capv')
    # cortes limpios con planos (si no, quedan "dientes" de triangulos asomando en el borde)
    for zc in (z0, z1):
        g = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=g, plane_co=(0, 0, zc), plane_no=(0, 0, 1))
    dead = [f for f in bm.faces if z0 < f.calc_center_median().z < z1 and all(abs(v.co.x) < xmax for v in f.verts)]
    bmesh.ops.delete(bm, geom=dead, context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    rim = [e for e in bm.edges if e.is_boundary and abs(e.verts[0].co.x) < xmax + 0.02
           and min(abs(e.verts[0].co.z - z0), abs(e.verts[0].co.z - z1)) < 0.01]
    rimv = {v for e in rim for v in e.verts}
    filled = bmesh.ops.holes_fill(bm, edges=rim, sides=0)['faces']
    poked = bmesh.ops.poke(bm, faces=filled)
    centers = [v for v in poked['verts'] if v.is_valid]
    caps = {f for c in centers for f in c.link_faces}
    for c in centers:
        lower = c.co.z < (z0 + z1) / 2
        c.co.z += -0.035 if lower else 0.035                       # munon concavo: el centro se hunde en el cuerpo
        nb = min(rimv, key=lambda v: (v.co - c.co).length)
        c[dl].clear()
        for gi, w in nb[dl].items():
            c[dl][gi] = w
    bm.normal_update()
    for f in caps:
        f[capf] = 1
        for v in f.verts:
            v[capv] = 1.0
    bm.to_mesh(body.data)
    bm.free()
    print(f'[v2] torso hueco: {len(dead)} caras quitadas, munones {len(caps)} caras')


if 'huesos' in only:
    hollow_torso(body, *BP.HOLLOW)

# revision de union: distancia minima de cada pieza a la piel (una pieza que no toca el cuerpo se ve "pegada en el aire").
# Las plumas cuelgan del hueso del ala y los ojos van en la cuenca, por eso no se miden.
# Una pieza esta unida si toca la piel O toca otra pieza (garra->dedo->tobillo, plumas->hueso del ala).
from mathutils.bvhtree import BVHTree
_bvh = BVHTree.FromPolygons([v.co.copy() for v in body.data.vertices], [tuple(f.vertices) for f in body.data.polygons])
_own, _pts = [], []
for _i, (_ob, *_r) in enumerate(parts):
    for v in _ob.data.vertices:
        _own.append(_i); _pts.append(v.co.copy())
_kd = KDTree(len(_pts))
for _j, _p in enumerate(_pts):
    _kd.insert(_p, _j)
_kd.balance()
_float = []
for _i, (_ob, *_r) in enumerate(parts):
    _k = _ob.name.split('.')[0]
    if _k == 'Ojo':
        continue
    _db = min(_bvh.find_nearest(v.co)[3] for v in _ob.data.vertices)
    if _db <= 0.015:
        continue
    _dp = min(_kd.find(v.co, filter=lambda j, i=_i: _own[j] != i)[2] for v in list(_ob.data.vertices)[::3])
    if min(_db, _dp) > 0.02:
        # medicion exacta contra la SUPERFICIE de las demas piezas (dentro de otra pieza = unida, p.ej. raiz hundida)
        _vs, _fs = [], []
        for _j, (_o2, *_r2) in enumerate(parts):
            if _j == _i:
                continue
            _b = len(_vs)
            _vs += [v.co.copy() for v in _o2.data.vertices]
            _fs += [tuple(_b + k for k in f.vertices) for f in _o2.data.polygons]
        _bv2 = BVHTree.FromPolygons(_vs, _fs)
        _best = 9.0
        for v in _ob.data.vertices:
            _loc, _n, _, _d = _bv2.find_nearest(v.co)
            if _loc is not None:
                _best = min(_best, 0.0 if (v.co - _loc).dot(_n) < 0 else _d)
        if _best > 0.01:
            _float.append((_ob.name, round(_db, 3), round(_best, 3)))
print('[v2] UNION piezas sueltas (nombre, a la piel, a otra pieza):', _float if _float else 'ninguna')

# ------------------------------------------------------------------ ensamblaje
kd = KDTree(len(body.data.vertices))
for v in body.data.vertices:
    kd.insert(v.co, v.index)
kd.balance()
BODYW = [{body.vertex_groups[g.group].name: g.weight for g in v.groups if g.weight > 0.001} for v in body.data.vertices]


def finish_mesh(ob, mat, col, wspec):
    """Aplica modificadores, pone color por vertice, material y pesos (vertex groups con nombre de hueso)."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    if old.users == 0:
        bpy.data.meshes.remove(old)
    ts = list(ob['t']) if 't' in ob else None
    if ts is not None and len(ts) != len(me.vertices):
        ts = None
    cols, wts = [], []
    for i, v in enumerate(me.vertices):
        p = v.co.copy()
        t = ts[i] if ts else 0.0
        c = col[i] if isinstance(col, list) else col(p, t)
        cols.append(c)
        if wspec == 'body':
            _, j, _ = kd.find(p)
            wts.append(BODYW[j])
        elif isinstance(wspec, list):
            wts.append(wspec[i])
        elif isinstance(wspec, dict):
            wts.append(wspec)
        else:
            wts.append(wspec(p))
    ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    ca.data.foreach_set('color', [x for c in cols for x in (c[0], c[1], c[2], 1.0)])
    me.materials.clear()
    for m in MATS:
        me.materials.append(m)
    me.polygons.foreach_set('material_index', [mat] * len(me.polygons))
    for f in me.polygons:
        f.use_smooth = True
    groups = {}
    for i, w in enumerate(wts):
        for n, val in w.items():
            if val > 0.001:
                if n not in groups:
                    groups[n] = ob.vertex_groups.new(name=n)
                groups[n].add([i], float(val), 'REPLACE')
    return ob


# cuerpo: musculo negro con fibras rojas (material Carapace)
bme = body.data
ca = bme.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
hp = bme.attributes['hpos'].data
ca.data.foreach_set('color', [x for v in bme.vertices for c in [BP.body_col(v.co, hp[v.index].vector)] for x in (*c, 1.0)])
bme.materials.clear()
for m in MATS:
    bme.materials.append(m)
bme.polygons.foreach_set('material_index', [BP.M_DARK] * len(bme.polygons))
if 'cap' in bme.attributes:      # munones del torso hueco: carne roja cruda
    cf = bme.attributes['cap'].data
    for p in bme.polygons:
        if cf[p.index].value:
            p.material_index = BP.M_FLESH
    cv = bme.attributes['capv'].data
    for v in bme.vertices:
        if cv[v.index].value > 0:
            c = BP.lerp(BP.RED, BP.BLOOD, 0.5 + 0.5 * BP.noise.noise(v.co * 70.0))
            ca.data[v.index].color = (*c, 1.0)
    bme.attributes.remove(bme.attributes['cap'])
    bme.attributes.remove(bme.attributes['capv'])

no_uv = []
TRIS = {'Cuerpo': sum(len(p.vertices) - 2 for p in bme.polygons)}
for ob, mat, col, w in parts:
    finish_mesh(ob, mat, col, w)
    if not ob.data.uv_layers:
        no_uv.append(ob)
    k = ob.name.split('.')[0]
    TRIS[k] = TRIS.get(k, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
print('[v2] triangulos por pieza:', sorted(TRIS.items(), key=lambda x: -x[1])[:12])
for ob in [body] + [p[0] for p in parts]:
    uvs = ob.data.uv_layers
    while len(uvs) > 1:
        uvs.remove(uvs[-1])
    if uvs:
        uvs[0].name = 'UVMap'
if no_uv:
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in no_uv:
        o.select_set(True)
    bpy.context.view_layer.objects.active = no_uv[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=radians(66), island_margin=0.01)
    bpy.ops.object.mode_set(mode='OBJECT')

# unir todo en Beriloz
for o in bpy.context.selected_objects:
    o.select_set(False)
for o in [p[0] for p in parts] + [body]:
    o.select_set(True)
bpy.context.view_layer.objects.active = body
if parts:
    bpy.ops.object.join()
mesh_ob = body
mesh_ob.name = 'Beriloz'
me = mesh_ob.data
me.name = 'Beriloz_Mesh'
if 'hpos' in me.attributes:
    me.attributes.remove(me.attributes['hpos'])
for n in SK.BONES:
    if n not in mesh_ob.vertex_groups:
        mesh_ob.vertex_groups.new(name=n)
for g in list(mesh_ob.vertex_groups):
    if g.name not in SK.BONES:
        print('[v2] AVISO grupo sin hueso:', g.name)
me.color_attributes.active_color = me.color_attributes['Col']
tris = sum(len(p.vertices) - 2 for p in me.polygons)
print(f'[v2] malla final: vertices={len(me.vertices)} caras={len(me.polygons)} triangulos={tris}')

# ------------------------------------------------------------------ rig + animaciones + export (solo etapa final)
rig = None
if STAGE == 'final':
    arm = bpy.data.armatures.new('Beriloz_Armature')
    rig = bpy.data.objects.new('Beriloz_Rig', arm)
    coll.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for name, (h, t) in SK.BONES.items():
        eb = arm.edit_bones.new(name)
        eb.head, eb.tail = h, t
    for name, (par, con) in SK.PARENT.items():
        if par:
            arm.edit_bones[name].parent = arm.edit_bones[par]
            arm.edit_bones[name].use_connect = con
    bpy.ops.object.mode_set(mode='OBJECT')
    arm.display_type = 'STICK'
    mesh_ob.parent = rig
    md = mesh_ob.modifiers.new('Armature', 'ARMATURE')
    md.object = rig
    BA.build(rig, scene)
    if '--noexport' not in FLAGS:
        os.makedirs(os.path.join(ROOT, 'export'), exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'export', 'beriloz_v2.glb'), export_format='GLB',
                                  export_animations=True, export_animation_mode='NLA_TRACKS', export_skins=True,
                                  export_vertex_color='MATERIAL', export_yup=True, export_tangents=False, export_image_format='AUTO')
    for tr in rig.animation_data.nla_tracks:
        tr.mute = True

# ------------------------------------------------------------------ renders de verificacion
cam_d = bpy.data.cameras.new('Cam'); cam_d.type = 'ORTHO'
cam = bpy.data.objects.new('Cam', cam_d); coll.objects.link(cam); scene.camera = cam
world = bpy.data.worlds.new('World'); scene.world = world
world.use_nodes = True
world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.35, 0.35, 0.37, 1)
world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.9
for nm, en, rot in (('Key', 4.0, (radians(50), radians(10), radians(-30))), ('Rim', 2.5, (radians(60), 0, radians(160))),
                    ('Fill', 1.2, (radians(70), 0, radians(60)))):
    ld = bpy.data.lights.new(nm, 'SUN'); ld.energy = en
    lo = bpy.data.objects.new(nm, ld); coll.objects.link(lo); lo.rotation_euler = rot
scene.render.engine = 'BLENDER_EEVEE_NEXT'
scene.eevee.taa_render_samples = 32
for m in MATS:
    m.surface_render_method = 'DITHERED'
scene.view_settings.view_transform = 'Khronos PBR Neutral'
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'


def shot(path, direction, target, scale, res, transparent=False):
    d = Vector(direction).normalized()
    cam.location = Vector(target) - d * 12
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    cam_d.ortho_scale = scale
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.film_transparent = transparent
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def compare(path):
    """Lamina: referencia | modelo (misma escala) | modelo superpuesto al 55% sobre la referencia."""
    import numpy as np
    tmp = os.path.join(OUT, '_tmp_frente.png')
    shot(tmp, (0, 1, 0), (0, 0, (1500 - 768) * 0.002), 3.072, (1024, 1536), transparent=True)
    ref = bpy.data.images.load(os.path.join(ROOT, 'refs', 'beriloz_ref.webp'))
    mod = bpy.data.images.load(tmp)
    W, H = ref.size
    a = np.array(ref.pixels[:]).reshape(H, W, 4)
    b = np.array(mod.pixels[:]).reshape(H, W, 4)
    al = b[..., 3:4]
    grey = np.ones_like(b); grey[..., :3] = 0.72
    model = b * al + grey * (1 - al)
    over = a * (1 - al * 0.55) + b * al * 0.55
    out = np.concatenate([a, model, over], 1)
    out[..., 3] = 1
    img = bpy.data.images.new('cmp', W * 3, H)
    img.pixels.foreach_set(out.astype(np.float32).ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    os.remove(tmp)


if '--norender' not in FLAGS:
    mid = (0, 0, 1.4)
    compare(os.path.join(OUT, f'{STAGE}_comparar.png'))
    shot(os.path.join(OUT, f'{STAGE}_lado.png'), (-1, 0, 0), mid, 3.2, (800, 1000))
    shot(os.path.join(OUT, f'{STAGE}_34.png'), (-0.7, 1, -0.2), mid, 3.4, (900, 1000))
    shot(os.path.join(OUT, f'{STAGE}_espalda.png'), (0, -1, 0), mid, 3.4, (900, 1000))
    shot(os.path.join(OUT, f'{STAGE}_cara.png'), (0, 1, 0), (0, 0, 2.3), 0.9, (700, 700))
    shot(os.path.join(OUT, f'{STAGE}_cara_lado.png'), (-1, 0, 0), (0, -0.05, 2.5), 0.45, (700, 700))
    shot(os.path.join(OUT, f'{STAGE}_cara_34.png'), (-0.8, 1, 0), (0, -0.05, 2.5), 0.45, (700, 700))
    shot(os.path.join(OUT, f'{STAGE}_torso.png'), (-0.35, 1, 0), (0, 0, 1.7), 1.5, (800, 900))
    shot(os.path.join(OUT, f'{STAGE}_piernas.png'), (-0.5, 1, 0.1), (0, 0, 0.85), 1.3, (800, 900))
    shot(os.path.join(OUT, f'{STAGE}_brazo.png'), (-1, 0.6, 0), (0.33, 0, 1.75), 0.9, (700, 900))
    if rig:
        views = {'34': (0.7, 1, -0.25), 'side': (1, 0.05, -0.05)}
        for an, frames in (('Walk', (0, 8)), ('Run', (0, 5)), ('Levitate', (16, 44)), ('LevitateForward', (12, 30)),
                           ('Attack', (9, 13, 16)), ('Crawl', (0, 12)), ('Idle', (15,))):
            for fr in frames:
                BA.use(an, fr, scene)
                for vn, vd in views.items():
                    shot(os.path.join(OUT, f'anim_{an}_{fr:02d}_{vn}.png'), vd, (0, 0, 1.3), 4.2, (640, 640))
        BA.use('Idle', 0, scene)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'model', f'beriloz_v2_{STAGE}.blend'))
print('[v2] OK', STAGE)
