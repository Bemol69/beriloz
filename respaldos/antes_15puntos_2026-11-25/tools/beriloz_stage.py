"""Vista rapida por etapas del rework de Beriloz: blender -b -P tools/beriloz_stage.py -- <etapa>
Guarda renders/beriloz_v2/<etapa>_frente.png y _lado.png (Workbench, con la silueta de la referencia detras)."""
import bpy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector
import beriloz_body

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
STAGE = ARGS[0] if ARGS else 'cuerpo'
OUT = os.path.join(ROOT, 'renders', 'beriloz_v2')
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
body = beriloz_body.build(1)
vs = [v.co for v in body.data.vertices]
print('ALTO %.3f ANCHO %.3f' % (max(v.z for v in vs), max(v.x for v in vs) - min(v.x for v in vs)))

# referencia como plano detras (1 px = 2 mm, centrada como el esqueleto)
img = bpy.data.images.load(os.path.join(ROOT, 'refs', 'beriloz_ref.webp'))
mat = bpy.data.materials.new('ref')
mat.use_nodes = True
tx = mat.node_tree.nodes.new('ShaderNodeTexImage')
tx.image = img
mat.node_tree.links.new(tx.outputs['Color'], mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
bpy.ops.mesh.primitive_plane_add(size=1)
pl = bpy.context.active_object
pl.scale = (1024 * 0.002, 1536 * 0.002, 1)
pl.rotation_euler = (1.5708, 0, 0)
pl.location = (0, 0.6, (1500 - 768) * 0.002)
pl.data.materials.append(mat)

sc.render.engine = 'BLENDER_WORKBENCH'
sh = sc.display.shading
sh.light = 'STUDIO'
sh.color_type = 'TEXTURE'
sh.show_cavity = True
sc.render.resolution_x, sc.render.resolution_y = 800, 1200
cd = bpy.data.cameras.new('c')
cd.type = 'ORTHO'
cd.ortho_scale = 3.2
cam = bpy.data.objects.new('c', cd)
sc.collection.objects.link(cam)
sc.camera = cam


def shot(name, loc, rot):
    cam.location = loc
    cam.rotation_euler = rot
    sc.render.filepath = os.path.join(OUT, f'{STAGE}_{name}.png')
    bpy.ops.render.render(write_still=True)


body_mat = bpy.data.materials.new('cuerpo')
body_mat.diffuse_color = (0.55, 0.5, 0.52, 1)
body.data.materials.append(body_mat)
shot('frente', (0, -6, 1.45), (1.5708, 0, 0))
pl.hide_render = True
shot('lado', (6, 0, 1.45), (1.5708, 0, 1.5708))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'model', f'beriloz_v2_{STAGE}.blend'))
