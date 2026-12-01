"""Texturas de canerias y ductos a partir de ambientCG (CC0, ya en RECURSOS/texturas_ambientcg):
PaintedMetal002 (pintura con desconchados y rayones) y Metal016 (acero claro rayado).
Salida: godot/textures/env/pm_pintura(_n,_r).png y pm_acero(_n,_r).png, 1024 px.
Uso: python tools/make_pipe_textures.py
"""
import os
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'RECURSOS', 'texturas_ambientcg')
OUT = os.path.join(ROOT, 'godot', 'textures', 'env')
for name, dst in (('PaintedMetal002', 'pm_pintura'), ('Metal016', 'pm_acero')):
    for suf, tag in (('Color', ''), ('NormalGL', '_n'), ('Roughness', '_r')):
        im = Image.open(os.path.join(SRC, name, '%s_1K-JPG_%s.jpg' % (name, suf)))
        im = im.convert('L' if suf == 'Roughness' else 'RGB').resize((1024, 1024), Image.LANCZOS)
        im.save(os.path.join(OUT, dst + tag + '.png'))
print('ok')
