"""Texturas reales escaneadas (Poly Haven, CC0) adaptadas a la paleta del juego.

Fuente: RECURSOS/texturas_polyhaven/<id>_{Diffuse,nor_gl,Rough}.jpg (1k). Se corrige el color hacia la
paleta calida de la mina (ocre/pardo, nada de verde), se dejan en gris claro las que el juego tine
(pintura, chapa, lona) y se escriben con los nombres que ya usan level.gd / props.gd / base.gd.
Orden: python tools/make_assets.py ; python tools/make_real_textures.py ; python tools/make_base_textures.py
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'RECURSOS', 'texturas_polyhaven')
TEX = os.path.join(ROOT, 'godot', 'textures', 'env')


def ld(name, kind, size=1024):
    im = Image.open(os.path.join(SRC, f'{name}_{kind}.jpg')).convert('RGB').resize((size, size), Image.LANCZOS)
    return np.asarray(im).astype(np.float64) / 255.0


def sv(a, out):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGB').save(os.path.join(TEX, out))


def grade(rgb, mul, sat=1.0, gamma=1.0, level=None):
    lum = rgb.mean(-1, keepdims=True)
    rgb = lum + (rgb - lum) * sat
    rgb = rgb * np.array(mul)
    if level is not None:                    # llevar el promedio a un valor
        rgb = rgb * (level / max(rgb.mean(), 1e-4))
    return np.clip(rgb, 0, 1) ** gamma


def gray_tile(name, level, contrast=1.0):
    """Version en gris claro (el material del juego le pone el color)."""
    d = ld(name, 'Diffuse')
    lum = d.mean(-1)
    lum = (lum - lum.mean()) * contrast + level
    return np.stack([lum, lum * 0.99, lum * 0.97], -1)


def main():
    # roca de la mina: escaneo de muro de roca llevado a ocre/pardo
    sv(grade(ld('rock_wall_10', 'Diffuse'), (1.08, 0.94, 0.78), sat=0.7, level=0.36), 'rock.png')
    sv(ld('rock_wall_10', 'nor_gl'), 'rock_n.png')
    # roca de cavidad natural (caverna, abertura): escaneo distinto, mas gris y lavado por el agua
    sv(grade(ld('rock_face_03', 'Diffuse'), (1.0, 0.96, 0.9), sat=0.45, level=0.34), 'rock2.png')
    sv(ld('rock_face_03', 'nor_gl'), 'rock2_n.png')
    # piso de la mina: sendero de roca suelta (no el mismo muro)
    sv(grade(ld('rocky_trail_02', 'Diffuse'), (1.08, 0.95, 0.8), sat=0.7, level=0.3), 'ground.png')
    sv(ld('rocky_trail_02', 'nor_gl'), 'ground_n.png')
    # hormigon proyectado (muros de la base) y concreto de piso (corredor, pique, sala del mina)
    sv(grade(ld('rough_concrete', 'Diffuse'), (1.0, 0.98, 0.94), sat=0.4, level=0.46), 'shotcrete.png')
    sv(ld('rough_concrete', 'nor_gl'), 'shotcrete_n.png')
    sv(grade(ld('concrete_floor_worn_001', 'Diffuse'), (1.0, 0.98, 0.95), sat=0.4, level=0.42), 'concrete.png')
    sv(ld('concrete_floor_worn_001', 'nor_gl'), 'concrete_n.png')
    # oxido real
    sv(grade(ld('rusty_metal_02', 'Diffuse'), (1.0, 0.95, 0.9), sat=0.9), 'rust.png')
    sv(ld('rusty_metal_02', 'nor_gl'), 'rust_n.png')
    # metal cepillado (acero, galvanizado) y pintura industrial (gris claro para tenir)
    # acero: cepillado direccional + suciedad real (sin patron de placas); pintura: lisa con grano y desgaste
    import sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from make_assets import fnoise, normal_map
    N = 1024
    grime = ld('rough_concrete', 'Diffuse').mean(-1)
    brush = fnoise(N, 1.1, 81, ax=0.03, ay=1.0)
    val = 0.74 + 0.12 * (brush - 0.5) + 0.25 * (grime - grime.mean())
    sv(np.stack([val, val, val * 1.01], -1), 'metal.png')
    sv(normal_map(brush * 0.25 + grime * 0.15, 3.0), 'metal_n.png')
    scratch = ld('rusty_metal_02', 'Rough').mean(-1)
    val = 0.88 + 0.05 * (fnoise(N, 0.9, 82) - 0.5) - 0.12 * np.clip(scratch - scratch.mean(), 0, 1) + 0.12 * (grime - grime.mean())
    sv(np.stack([val, val * 0.99, val * 0.97], -1), 'paint.png')
    sv(normal_map(fnoise(N, 0.9, 83) * 0.15 + grime * 0.2, 3.0), 'paint_n.png')
    # madera de entibacion y cajas
    sv(grade(ld('rough_wood', 'Diffuse'), (1.05, 0.95, 0.82), sat=0.8, level=0.3), 'wood.png')
    sv(ld('rough_wood', 'nor_gl'), 'wood_n.png')
    # barro mojado con su mapa de rugosidad (charcos brillan)
    sv(grade(ld('brown_mud_02', 'Diffuse'), (1.0, 0.92, 0.8), sat=0.8, level=0.2), 'mud.png')
    sv(ld('brown_mud_02', 'nor_gl'), 'mud_n.png')
    r = ld('brown_mud_02', 'Rough')
    sv(np.clip(r * 0.9, 0.04, 1), 'mud_r.png')
    # chapa ondulada de revestimiento y lona (en gris, se tinen)
    sv(gray_tile('corrugated_iron', 0.84, 0.8), 'panel.png')
    sv(ld('corrugated_iron', 'nor_gl'), 'panel_n.png')
    sv(gray_tile('denim_fabric_03', 0.85, 1.2), 'fabric.png')
    sv(ld('denim_fabric_03', 'nor_gl'), 'fabric_n.png')
    print('texturas reales listas')


ACG = os.path.join(ROOT, 'RECURSOS', 'texturas_ambientcg')


def acg(aid, kind, size=1024, gray=False):
    im = Image.open(os.path.join(ACG, aid, f'{aid}_1K-JPG_{kind}.jpg'))
    im = im.convert('L' if gray else 'RGB').resize((size, size), Image.LANCZOS)
    a = np.asarray(im).astype(np.float64) / 255.0
    return np.stack([a, a, a], -1) if gray else a


def guard_textures():
    """Robot CENTINELA S-1 con metal real (ambientCG, CC0): placas = pintura rayada llevada a gris claro
    (los desconchados dejan ver el acero de Metal016), bastidor = acero en polvo negro, franjas = pintura
    amarilla rayada. Cada una con normal, rugosidad (_r) y metalico (_m) propios."""
    # placas
    col = acg('PaintedMetal002', 'Color')
    lum = col.mean(-1, keepdims=True)
    paint = np.clip(0.66 + (lum - lum.mean()) * 0.6, 0, 1) * np.array([0.97, 0.99, 1.0])
    met = acg('PaintedMetal002', 'Metalness', gray=True)
    steel = acg('Metal016', 'Color')
    plate = paint * (1 - met) + steel * 0.85 * met
    sv(plate, 'guard_plate.png')
    sv(acg('PaintedMetal002', 'NormalGL'), 'guard_plate_n.png')
    sv(acg('PaintedMetal002', 'Roughness', gray=True), 'guard_plate_r.png')
    sv(met, 'guard_plate_m.png')
    # bastidor
    sv(acg('Metal027', 'Color', gray=True) * 1.15, 'guard_frame.png')
    sv(acg('Metal027', 'NormalGL'), 'guard_frame_n.png')
    sv(acg('Metal027', 'Roughness', gray=True), 'guard_frame_r.png')
    sv(acg('Metal027', 'Metalness', gray=True), 'guard_frame_m.png')
    # franjas ambar
    sv(grade(acg('PaintedMetal001', 'Color'), (1.05, 0.78, 0.45), sat=1.0), 'guard_acc.png')
    sv(acg('PaintedMetal001', 'NormalGL'), 'guard_acc_n.png')
    sv(acg('PaintedMetal001', 'Roughness', gray=True), 'guard_acc_r.png')
    sv(acg('PaintedMetal001', 'Metalness', gray=True), 'guard_acc_m.png')
    print('texturas del guardia listas')


def material_textures():
    """Materiales de utileria (Cambios.docx 15-11-2026), todos ambientCG CC0 en gris (el juego les da color):
    inox = acero cepillado, enamel = chapa esmaltada, plastic = carcasa plastica, rubber = goma,
    poly = poliester de la mochila, polyv = tela de chaleco/chaqueta, leather = cuero de guantes."""
    def gray(aid, level, contrast=1.0, size=1024, src=None):
        c = acg(aid, 'Color', size, gray=True)[..., 0] if src is None else src
        c = (c - c.mean()) * contrast + level
        return np.stack([c, c * 0.995, c * 0.985], -1)
    for aid, out, level, con in (('Metal009', 'inox', 0.7, 1.6), ('Metal049A', 'enamel', 0.82, 2.5),
                                 ('Plastic010', 'plastic', 0.72, 3.0), ('Rubber004', 'rubber', 0.6, 1.4),
                                 ('Fabric049', 'poly', 0.62, 1.3), ('Fabric048', 'polyv', 0.66, 1.2)):
        sv(gray(aid, level, con), out + '.png')
        sv(acg(aid, 'NormalGL'), out + '_n.png')
    lp = os.path.join(ROOT, 'RECURSOS', 'texturas', 'Leather030')
    im = Image.open(os.path.join(lp, 'Leather030_2K-JPG_Color.jpg')).convert('L').resize((1024, 1024), Image.LANCZOS)
    a = np.asarray(im).astype(np.float64) / 255.0
    sv(gray(None, 0.62, 1.4, src=a), 'leather.png')
    n = Image.open(os.path.join(lp, 'Leather030_2K-JPG_NormalGL.jpg')).convert('RGB').resize((1024, 1024), Image.LANCZOS)
    n.save(os.path.join(TEX, 'leather_n.png'))
    print('texturas de materiales listas')


if __name__ == '__main__':
    if '--guardia' in __import__('sys').argv:
        guard_textures()
    elif '--materiales' in __import__('sys').argv:
        material_textures()
    else:
        main()
        guard_textures()
