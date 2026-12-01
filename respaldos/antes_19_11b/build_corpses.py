"""Cuerpos de la cuadrilla para la zona 2 (pedido 18-11): parten del trabajador J. Carcamo (model/trabajador.blend,
hecho sobre Human Base Meshes CC0) y se dejan en posturas de muerte doblando la malla por las articulaciones
(cadera, rodilla, cuello) con un peso suave por altura, sin rig. Se une todo, se reduce con Decimate para que
aguante en el juego y los materiales procedurales (que no se exportan) pasan a colores planos con nombre: en
Godot se les pone encima el shader de sangre y suciedad.

Uso: blender -b model/trabajador.blend -P tools/build_corpses.py   ->  godot/models/cuerpos.glb
"""
import bpy, math, os
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COL = {'M_overol': (0.62, 0.27, 0.07), 'M_piel': (0.55, 0.42, 0.36), 'M_casco': (0.82, 0.8, 0.74),
       'M_goma': (0.04, 0.04, 0.04), 'M_cinta': (0.7, 0.7, 0.68), 'M_cuero': (0.16, 0.09, 0.05),
       'M_amarillo': (0.75, 0.55, 0.08), 'M_plastico_negro': (0.05, 0.05, 0.05), 'M_inox': (0.55, 0.56, 0.58),
       'M_acero_oscuro': (0.18, 0.18, 0.19), 'M_letras': (0.08, 0.08, 0.08), 'M_pelo': (0.06, 0.045, 0.035)}

# 1) mallas evaluadas (con modificadores) unidas en una sola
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
bpy.ops.object.select_all(action='DESELECT')
for p in parts:
    p.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
base = bpy.context.view_layer.objects.active
base.name = 'base'
print('vertices antes', len(base.data.vertices))

# 2) materiales planos con nombre
for i, slot in enumerate(base.material_slots):
    old = slot.material
    nm = old.name.split('.')[0] if old else 'M_overol'
    m = bpy.data.materials.get('C_' + nm) or bpy.data.materials.new('C_' + nm)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    c = COL.get(nm, (0.4, 0.4, 0.4))
    bsdf.inputs['Base Color'].default_value = (c[0], c[1], c[2], 1.0)
    bsdf.inputs['Roughness'].default_value = 0.8
    m.name = nm
    slot.material = m

# 3) reduccion: ~45 mil triangulos por cuerpo
tri = sum(len(p.vertices) - 2 for p in base.data.polygons)
md = base.modifiers.new('Dec', 'DECIMATE')
md.ratio = min(1.0, 45000.0 / max(tri, 1))
bpy.context.view_layer.objects.active = base
bpy.ops.object.modifier_apply(modifier='Dec')
print('vertices despues', len(base.data.vertices))
zs = [v.co.z for v in base.data.vertices]
Z0, Z1 = min(zs), max(zs)
H = Z1 - Z0
print('altura', H)


def ss(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def bend(ob, pivot, axis, ang, w_of):
    """Rota cada vertice alrededor de 'pivot' con un angulo ang * w(v): w suave = articulacion sin cortes."""
    pv = Vector(pivot)
    for v in ob.data.vertices:
        w = w_of(v.co)
        if w <= 0.0:
            continue
        R = Matrix.Rotation(ang * w, 3, axis)
        v.co = pv + R @ (v.co - pv)


def dup(name):
    ob = base.copy()
    ob.data = base.data.copy()
    ob.name = name
    bpy.context.scene.collection.objects.link(ob)
    return ob


def to_floor(ob):
    m = min(v.co.z for v in ob.data.vertices)
    for v in ob.data.vertices:
        v.co.z -= m


hip = Z0 + H * 0.52


def legs(c):
    """Solo las piernas: en pose A las manos cuelgan bajo la cadera y no deben doblarse con ellas."""
    return ss(0.24, 0.17, abs(c.x))


def left(c):
    return ss(0.03, -0.05, c.x) * legs(c)


def right(c):
    return ss(-0.03, 0.05, c.x) * legs(c)
knee = Z0 + H * 0.28
neck = Z0 + H * 0.84
chest = Z0 + H * 0.7

# Solo giros del cuerpo entero y del cuello: doblar caderas y rodillas estiraba triangulos (la reduccion une piezas
# de ropa distintas). Tres posturas de caida: boca abajo, de espaldas y de costado, con la cabeza vencida.
a = dup('P_cuerpo_boca_abajo')
bend(a, (0, 0, neck), 'Z', math.radians(65), lambda c: ss(neck - 0.03, neck + 0.05, c.z))
bend(a, (0, 0, (Z0 + Z1) * 0.5), 'X', math.radians(90), lambda c: 1.0)
to_floor(a)

# segunda variante boca abajo con la cabeza al otro lado (las posturas de frente mostraban correas estiradas)
b = dup('P_cuerpo_boca_abajo_b')
bend(b, (0, 0, neck), 'Z', math.radians(-70), lambda c: ss(neck - 0.03, neck + 0.05, c.z))
bend(b, (0, 0, (Z0 + Z1) * 0.5), 'X', math.radians(90), lambda c: 1.0)
to_floor(b)
c = b

bpy.data.objects.remove(base)
for ob in (a, b):
    for poly in ob.data.polygons:
        poly.use_smooth = True
out = os.path.join(ROOT, 'godot', 'models', 'cuerpos.glb')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False, export_apply=True,
                          export_materials='EXPORT', export_yup=True)
print('EXPORTADO', out)
