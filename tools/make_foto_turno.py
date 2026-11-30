"""Foto del turno C para el comedor de la estacion (Cambios y Mejoras, 16-11-2026): el minero del proyecto
(model/trabajador.blend, Human Base Meshes CC0) y un robot obrero (godot/models/props.glb) posando frente a
un muro de la mina, con luz de flash. Render -> renders/foto_turno_raw.png; despues
`python tools/make_cambios_tex.py foto` la deja en blanco y negro con borde de papel.

Uso: blender -b model/trabajador.blend -P tools/make_foto_turno.py
"""
import bpy, os, math
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SC = bpy.context.scene
before = set(bpy.data.objects)
for ob in list(bpy.data.objects):
    if ob.type in ('LIGHT', 'CAMERA') or ob.name.startswith('Piso'):
        bpy.data.objects.remove(ob)
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, 'godot', 'models', 'props.glb'))
new = [o for o in bpy.data.objects if o not in before]
robot = next(o for o in new if o.name == 'P_robot')
keep = {robot}
stack = [robot]
while stack:
    o = stack.pop()
    for c in o.children:
        keep.add(c)
        stack.append(c)
for o in new:
    if o not in keep:
        bpy.data.objects.remove(o)
# el robot al lado del minero, mirando a la camara, con un brazo en alto saludando y la cabeza hacia el
robot.parent = None
robot.location = (0.78, 0.12, 0.0)
robot.rotation_mode = 'XYZ'
robot.rotation_euler = (0, 0, math.radians(180 - 12))
for c in keep:
    c.rotation_mode = 'XYZ'
    if c.name.endswith('__brazo_d'):
        c.rotation_euler = (math.radians(-155), 0, math.radians(-14))
    elif c.name.endswith('__brazo_i'):
        c.rotation_euler = (math.radians(-12), 0, math.radians(16))
    elif c.name.endswith('__cabeza'):
        c.rotation_euler = (0, 0, math.radians(14))
print('ROBOT', [c.name for c in keep])


def plane(name, size, loc, rot, col, rough=0.9, bump=0.0):
    bpy.ops.mesh.primitive_plane_add(size=size, location=loc, rotation=rot)
    ob = bpy.context.object
    ob.name = name
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes['Principled BSDF']
    bs.inputs['Roughness'].default_value = rough
    nz = m.node_tree.nodes.new('ShaderNodeTexNoise')
    nz.inputs['Scale'].default_value = 9.0
    nz.inputs['Detail'].default_value = 8.0
    ramp = m.node_tree.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = tuple(c * 0.55 for c in col) + (1,)
    ramp.color_ramp.elements[1].color = tuple(col) + (1,)
    m.node_tree.links.new(nz.outputs['Fac'], ramp.inputs['Fac'])
    m.node_tree.links.new(ramp.outputs['Color'], bs.inputs['Base Color'])
    if bump > 0.0:
        bp = m.node_tree.nodes.new('ShaderNodeBump')
        bp.inputs['Strength'].default_value = bump
        nz2 = m.node_tree.nodes.new('ShaderNodeTexNoise')
        nz2.inputs['Scale'].default_value = 38.0
        nz2.inputs['Detail'].default_value = 6.0
        m.node_tree.links.new(nz2.outputs['Fac'], bp.inputs['Height'])
        m.node_tree.links.new(bp.outputs['Normal'], bs.inputs['Normal'])
    ob.data.materials.append(m)
    return ob


plane('Foto_piso', 12, (0, 0, 0), (0, 0, 0), (0.1, 0.09, 0.085), 0.9, 0.5)
plane('Foto_muro', 12, (0, 1.5, 3), (math.radians(90), 0, 0), (0.16, 0.15, 0.14), 0.95, 1.0)


def light(name, kind, loc, energy, size=1.0, col=(1, 1, 1)):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = col
    if kind == 'AREA':
        ld.size = size
    ob = bpy.data.objects.new(name, ld)
    SC.collection.objects.link(ob)
    ob.location = loc
    d = Vector((0.35, 0, 1.1)) - Vector(loc)
    ob.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    return ob


light('Flash', 'AREA', (0.5, -3.6, 1.7), 330, 0.4)
light('Relleno', 'AREA', (-2.6, -2.0, 2.4), 60, 2.0, (1.0, 0.9, 0.8))
light('Tortuga', 'POINT', (1.6, 1.0, 2.6), 120, col=(1.0, 0.8, 0.55))

cd = bpy.data.cameras.new('Cam_foto')
cd.lens = 54
cam = bpy.data.objects.new('Cam_foto', cd)
SC.collection.objects.link(cam)
cam.location = (0.42, -4.4, 1.3)
cam.rotation_euler = (Vector((0.4, 0, 1.02)) - Vector(cam.location)).to_track_quat('-Z', 'Y').to_euler()
SC.camera = cam
try:
    SC.render.engine = 'BLENDER_EEVEE_NEXT'
except Exception:
    SC.render.engine = 'BLENDER_EEVEE'
SC.render.resolution_x = 1280
SC.render.resolution_y = 960
SC.render.resolution_percentage = 100
SC.render.film_transparent = False
SC.world = SC.world or bpy.data.worlds.new('W')
SC.render.filepath = os.path.join(ROOT, 'renders', 'foto_turno_raw.png')
bpy.ops.render.render(write_still=True)
print('RENDER', SC.render.filepath)
