"""Cuerpo de Beriloz a partir de la malla femenina realista de Human Base Meshes (Blender Studio, CC0).

Tecnica (retarget por esqueleto): se le pone a la malla humana un esqueleto con los mismos nombres de hueso
que el rig de Beriloz, Blender calcula los pesos (Bone Heat), y cada hueso se lleva a la posicion y largo del
hueso del monstruo (con grosor reducido: miembros y cintura de cadaver). Se aplica la deformacion y la malla
queda con proporciones de Beriloz y con los grupos de vertices listos para el rig del juego.
"""
import bpy, bmesh, os
from math import radians
from mathutils import Vector, Matrix, noise
import beriloz_skel as SK

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, 'RECURSOS', 'human_base_meshes', 'human_base_meshes_bundle.blend')

# grosor (ancho y fondo) de cada hueso respecto del humano
THICK = {'Hips': 1.0, 'Spine': 0.58, 'Chest': 1.22, 'Neck': 0.85, 'Head': 1.1}
for _sd in ('R', 'L'):
    THICK.update({f'UpperArm.{_sd}': 1.0, f'ForeArm.{_sd}': 1.05, f'Hand.{_sd}': 0.95, f'Claws.{_sd}': 0.85,
                  f'Thigh.{_sd}': 0.8, f'Shin.{_sd}': 0.78, f'Foot.{_sd}': 0.85})


def load_base(level=1):
    with bpy.data.libraries.load(BASE, link=False) as (src, dst):
        dst.objects = ['GEO-body_female_realistic']
    ob = dst.objects[0]
    bpy.context.scene.collection.objects.link(ob)
    ob.modifiers[0].levels = level
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    # pecho aplanado (va bajo la caja toracica) y hombros mas caidos antes del retarget
    for v in me.vertices:
        c = v.co
        if c.y < -0.05 and 1.12 < c.z < 1.32:
            k = max(0.0, 1 - ((c.z - 1.22) / 0.1) ** 2) * max(0.0, 1 - ((abs(c.x) - 0.09) / 0.08) ** 2)
            c.y += (-0.05 - c.y) * 0.55 * k
    at = me.attributes.new('hpos', 'FLOAT_VECTOR', 'POINT')
    at.data.foreach_set('vector', [c for v in me.vertices for c in v.co])
    body = bpy.data.objects.new('Beriloz_Cuerpo', me)
    bpy.context.scene.collection.objects.link(body)
    return body


def human_rig():
    arm = bpy.data.armatures.new('Humano')
    rig = bpy.data.objects.new('Humano_Rig', arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for n, (h, t) in SK.HUMAN.items():
        eb = arm.edit_bones.new(n)
        eb.head, eb.tail = Vector(h), Vector(t)
        eb.roll = 0.0
        eb.inherit_scale = 'NONE'
    for n, par in SK.HPARENT.items():
        if par:
            arm.edit_bones[n].parent = arm.edit_bones[par]
            arm.edit_bones[n].use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig


HRAD = {'Hips': 0.15, 'Spine': 0.13, 'Chest': 0.15, 'Neck': 0.055, 'Head': 0.1}
for _sd in ('R', 'L'):
    HRAD.update({f'UpperArm.{_sd}': 0.05, f'ForeArm.{_sd}': 0.04, f'Hand.{_sd}': 0.035, f'Claws.{_sd}': 0.03,
                 f'Thigh.{_sd}': 0.08, f'Shin.{_sd}': 0.055, f'Foot.{_sd}': 0.045})


def bind(body, rig, smooth_it=25):
    """Pesos propios (el Bone Heat de Blender no converge en esta malla): distancia al segmento de cada hueso
    medida en 'radios' de ese hueso, solo huesos del mismo lado, y luego suavizado laplaciano sobre la malla."""
    import numpy as np
    names = list(SK.HUMAN.keys())
    segs = [(Vector(SK.HUMAN[n][0]), Vector(SK.HUMAN[n][1]), HRAD[n]) for n in names]
    me = body.data
    nv = len(me.vertices)
    W = np.zeros((nv, len(names)))
    for i, v in enumerate(me.vertices):
        p = v.co
        ds = []
        for j, (a, b, r) in enumerate(segs):
            nm = names[j]
            if (nm.endswith('.L') and p.x < -0.02) or (nm.endswith('.R') and p.x > 0.02):
                continue
            ds.append((SK.seg_dist(p, a, b) / r, j))
        ds.sort()
        for d, j in ds[:3]:
            W[i, j] = 1.0 / (d + 0.2) ** 6
    W /= W.sum(1, keepdims=True)
    ed = np.array([e.vertices[:] for e in me.edges])
    deg = np.bincount(ed.ravel(), minlength=nv)[:, None].astype(float)
    for _ in range(smooth_it):
        acc = np.zeros_like(W)
        np.add.at(acc, ed[:, 0], W[ed[:, 1]])
        np.add.at(acc, ed[:, 1], W[ed[:, 0]])
        W = 0.5 * W + 0.5 * acc / np.maximum(deg, 1)
    W[W < 0.01] = 0
    W /= W.sum(1, keepdims=True)
    for j, n in enumerate(names):
        g = body.vertex_groups.new(name=n)
        idx = np.nonzero(W[:, j])[0]
        for i in idx:
            g.add([int(i)], float(W[i, j]), 'REPLACE')
    body.parent = rig
    md = body.modifiers.new('Armature', 'ARMATURE')
    md.object = rig
    cnt = {g.index: 0 for g in body.vertex_groups}
    for v in body.data.vertices:
        for x in v.groups:
            if x.weight > 0.05:
                cnt[x.group] += 1
    print('[cuerpo] vertices por hueso:', {body.vertex_groups[i].name: c for i, c in cnt.items()})


XF = {}   # hueso -> matriz que lleva un punto humano a su lugar en Beriloz


def map_h(p, bone):
    return XF[bone] @ Vector(p)


def retarget(rig, thick=THICK):
    """Lleva cada hueso humano al hueso del monstruo: posicion, direccion, largo (escala Y) y grosor (X, Z)."""
    order = []

    def walk(n):
        order.append(n)
        for c, p in SK.HPARENT.items():
            if p == n:
                walk(c)
    walk('Hips')
    for n in order:
        pb = rig.pose.bones[n]
        h, t = (Vector(v) for v in SK.HUMAN[n])
        H, T = SK.BONES[n]
        rest = pb.bone.matrix_local.to_3x3()
        rd = (t - h).normalized().rotation_difference((T - H).normalized())
        rot = rd.to_matrix() @ rest
        k = thick.get(n, 1.0)
        M = Matrix.Translation(H) @ rot.to_4x4() @ Matrix.Diagonal((k, (T - H).length / (t - h).length, k, 1.0))
        pb.matrix = M
        bpy.context.view_layer.update()
        XF[n] = pb.matrix @ pb.bone.matrix_local.inverted()


def apply_rig(body, rig):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(body.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    old = body.data
    body.modifiers.clear()
    body.parent = None
    body.matrix_world = Matrix.Identity(4)
    body.data = me
    bpy.data.meshes.remove(old)
    bpy.data.objects.remove(rig)


def _ss(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def slope_shoulders(body, drop=0.03, corner=0.03):
    """El retarget deja el borde superior del hombro plano (repisa a ~2,33 m de x=0,09 a 0,27, subiendo hacia afuera)
    con esquina recta en x~0,30. Caida proporcional en dos partes: pendiente suave del cuello a la punta del hombro
    (`drop`) y redondeo de la esquina exterior (`corner`, baja y mete hacia adentro). La punta queda justo sobre la
    articulacion del brazo (2,30 m) para no alterar las rotaciones de las animaciones."""
    for v in body.data.vertices:
        c = v.co
        ax = abs(c.x)
        if c.z < 1.95 or ax < 0.06:
            continue
        sl = _ss((ax - 0.08) / 0.2) * _ss((c.z - 2.1) / 0.2)
        co = _ss((ax - 0.25) / 0.08) * _ss((c.z - 2.15) / 0.15)
        c.z -= drop * sl + corner * co
        c.x -= 0.6 * corner * co * (1 if c.x > 0 else -1)


def build(level=1):
    body = load_base(level)
    rig = human_rig()
    bind(body, rig)
    retarget(rig)
    apply_rig(body, rig)
    slope_shoulders(body)
    for p in body.data.polygons:
        p.use_smooth = True
    return body
