"""Iconos pixel 32x32 (ampliados a 96) del fusible quemado y del alambre de cobre fino, en el mismo estilo que
pixel_icons() de make_assets.py. Uso: python tools/make_icons_fusible.py"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICO = os.path.join(ROOT, 'godot', 'textures', 'icons')
K = (20, 18, 16, 255)


def new():
    im = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(im, name):
    im.resize((96, 96), Image.NEAREST).save(os.path.join(ICO, name + '.png'))


# fusible quemado: cartucho ceramico gris con casquillos y la marca negra del arco al centro
im, d = new()
d.rectangle([5, 12, 26, 20], fill=(150, 144, 134, 255), outline=K)
d.rectangle([2, 13, 6, 19], fill=(160, 160, 165, 255), outline=K)
d.rectangle([25, 13, 29, 19], fill=(160, 160, 165, 255), outline=K)
d.ellipse([12, 12, 20, 20], fill=(35, 30, 28, 255))
d.point([15, 15], fill=(110, 60, 30, 255)); d.point([17, 16], fill=(110, 60, 30, 255))
d.line([8, 13, 24, 13], fill=(190, 184, 172, 255))
save(im, 'fusible_quemado')

# alambre de cobre fino: carrete de plastico negro con vueltas de cobre y una punta suelta
im, d = new()
d.rectangle([7, 6, 24, 9], fill=(40, 40, 44, 255), outline=K)
d.rectangle([7, 23, 24, 26], fill=(40, 40, 44, 255), outline=K)
d.rectangle([9, 9, 22, 23], fill=(196, 112, 52, 255), outline=K)
for y in range(11, 23, 2):
    d.line([10, y, 21, y], fill=(232, 150, 80, 255))
d.line([22, 16, 27, 12], fill=(210, 125, 60, 255)); d.line([27, 12, 29, 14], fill=(210, 125, 60, 255))
save(im, 'alambre_cobre')
# tarjeta de acceso de Litvak: PVC blanco, franja azul arriba y chip dorado
im, d = new()
d.rounded_rectangle([4, 8, 28, 24], radius=2, fill=(214, 216, 222, 255), outline=K)
d.rectangle([5, 9, 27, 12], fill=(31, 76, 140, 255))
d.rectangle([7, 15, 11, 19], fill=(200, 162, 74, 255), outline=(120, 95, 40, 255))
for y in (16, 18, 20):
    d.line([14, y, 25, y], fill=(120, 122, 130, 255))
save(im, 'tarjeta_litvak')
print('ok')
