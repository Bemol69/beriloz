"""Frases rayadas en la roca de la zona 2 (pedido 18-11) como texturas para Decal: se proyectan sobre el relieve
real de la roca (un Label3D plano quedaba medio enterrado). Letra manuscrita Reenie Beanie (OFL, en godot/fonts),
cada trazo dibujado varias veces con pequenos desplazamientos para que parezca rayado con una piedra.
Uso: python tools/make_z2_rayados.py  ->  godot/textures/env/z2_raya_*.png"""
import os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(ROOT, 'godot', 'fonts', 'ReenieBeanie.ttf')
OUT = os.path.join(ROOT, 'godot', 'textures', 'env')

TEXTOS = {
    'dias': 'IIII  IIII  IIII  IIII\nIIII  IIII  IIII  IIII\nIIII  III',
    'luz': 'NO APAGUES LA LUZ',
    'golpes': 'cuenta los golpes\nsi paran, escondete',
    'nombre': 'nos llama por el nombre\nno contestes',
    'duerme': 'no esta muerto, duerme',
    'maria': 'Maria perdoname',
    'respirar': 'SI LO OYES RESPIRAR\nNO TE MUEVAS',
    'porаqui': 'por aqui NO',
}


def render(key, text):
    rnd = random.Random(key)
    font = ImageFont.truetype(FONT, 120)
    lines = text.split('\n')
    W = 1024
    H = 256 if len(lines) == 1 else 128 + 128 * len(lines)
    H = min(512, H)
    im = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(im)
    y = 20
    for ln in lines:
        bb = d.textbbox((0, 0), ln, font=font)
        tw = bb[2] - bb[0]
        x = max(10, (W - tw) // 2)
        for k in range(5):
            d.text((x + rnd.randint(-3, 3), y + rnd.randint(-2, 2)), ln, fill=150 + rnd.randint(0, 80), font=font)
        y += 125
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    # roca clara raspada: blanco grisaceo con alfa = trazo
    rgba = Image.merge('RGBA', (Image.new('L', im.size, 205), Image.new('L', im.size, 198), Image.new('L', im.size, 186), im))
    rgba.save(os.path.join(OUT, 'z2_raya_%s.png' % key))


for k, t in TEXTOS.items():
    render(k.replace('а', 'a'), t)
print('ok', len(TEXTOS))
