"""Iconos pixel 32x32 (ampliados a 96) de la comida nueva del 25-11: duraznos, jugo, bebida, galletas,
chocolate, mani y pan con queso. Mismo estilo que make_icons_fusible.py. Uso: python tools/make_icons_comida.py"""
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


# duraznos: lata con etiqueta crema, banda vino y mitades de durazno
im, d = new()
d.rectangle([8, 6, 23, 27], fill=(180, 184, 188, 255), outline=K)
d.rectangle([8, 9, 23, 24], fill=(232, 224, 200, 255), outline=K)
d.rectangle([8, 9, 23, 11], fill=(110, 26, 30, 255))
d.ellipse([10, 14, 16, 20], fill=(236, 168, 70, 255), outline=(170, 90, 40, 255))
d.ellipse([15, 15, 21, 21], fill=(236, 168, 70, 255), outline=(170, 90, 40, 255))
d.line([9, 6, 22, 6], fill=(220, 222, 224, 255))
save(im, 'duraznos')
# jugo en caja con bombilla
im, d = new()
d.rectangle([10, 7, 22, 28], fill=(240, 234, 220, 255), outline=K)
d.rectangle([10, 7, 22, 11], fill=(90, 24, 40, 255))
d.ellipse([12, 15, 18, 21], fill=(240, 150, 60, 255), outline=(170, 90, 40, 255))
d.line([19, 7, 24, 1], fill=(210, 204, 190, 255), width=2)
save(im, 'jugo')
# lata de bebida
im, d = new()
d.rectangle([10, 5, 21, 28], fill=(46, 46, 50, 255), outline=K)
d.polygon([(10, 17), (21, 13), (21, 17), (10, 21)], fill=(160, 24, 28, 255))
d.rectangle([11, 3, 20, 5], fill=(200, 202, 206, 255), outline=K)
d.line([12, 9, 19, 9], fill=(220, 220, 224, 255))
save(im, 'bebida')
# galletas de agua
im, d = new()
d.rounded_rectangle([3, 10, 28, 23], 3, fill=(30, 52, 98, 255), outline=K)
d.rectangle([6, 13, 25, 20], fill=(238, 230, 206, 255))
for x in (8, 13, 18, 23):
    d.rectangle([x - 1, 14, x + 2, 19], fill=(220, 186, 120, 255))
save(im, 'galletas')
# chocolate
im, d = new()
d.rectangle([4, 9, 27, 22], fill=(76, 28, 26, 255), outline=K)
d.rectangle([4, 18, 27, 20], fill=(200, 170, 110, 255))
d.rectangle([24, 9, 27, 22], fill=(185, 188, 192, 255), outline=K)
save(im, 'chocolate')
# mani
im, d = new()
d.polygon([(8, 4), (24, 4), (25, 28), (7, 28)], fill=(170, 26, 28, 255), outline=K)
d.ellipse([11, 14, 21, 24], fill=(210, 160, 90, 255), outline=(150, 96, 44, 255))
d.line([8, 6, 24, 6], fill=(130, 20, 22, 255))
save(im, 'mani')
# pan con queso (marraqueta en film)
im, d = new()
d.ellipse([3, 10, 17, 24], fill=(190, 136, 76, 255), outline=K)
d.ellipse([15, 10, 29, 24], fill=(190, 136, 76, 255), outline=K)
d.rectangle([5, 16, 27, 17], fill=(232, 196, 106, 255))
d.line([16, 11, 16, 23], fill=(140, 92, 48, 255))
d.rectangle([12, 6, 20, 9], fill=(240, 238, 232, 255), outline=K)
save(im, 'pan')
# (25-11 b) comida escaneada
im, d = new()
d.rectangle([8, 5, 23, 28], fill=(150, 36, 26), outline=K)
d.rectangle([8, 13, 23, 19], fill=(230, 190, 40))
d.line([9, 5, 22, 5], fill=(210, 212, 214))
save(im, 'porotos')
im, d = new()
d.rounded_rectangle([3, 10, 28, 22], 4, fill=(190, 192, 196), outline=K)
d.ellipse([7, 12, 24, 20], fill=(196, 30, 34))
save(im, 'sardinas')
im, d = new()
d.polygon([(9, 9), (16, 3), (23, 9)], fill=(240, 240, 236), outline=K)
d.rectangle([9, 9, 23, 29], fill=(244, 244, 240), outline=K)
d.rectangle([9, 22, 23, 29], fill=(30, 70, 140))
d.text((11, 12), 'L', fill=(30, 70, 140))
save(im, 'leche')
im, d = new()
d.ellipse([6, 8, 26, 28], fill=(190, 30, 26), outline=K)
d.line([16, 9, 17, 3], fill=(90, 60, 30), width=2)
d.ellipse([10, 12, 14, 16], fill=(240, 120, 100))
save(im, 'manzana')
im, d = new()
d.arc([2, 2, 30, 26], 20, 150, fill=(230, 200, 60), width=6)
d.arc([2, 2, 30, 26], 20, 150, fill=K, width=1)
save(im, 'platano')
im, d = new()
d.polygon([(3, 22), (9, 12), (16, 9), (23, 12), (29, 22), (22, 18), (16, 20), (10, 18)], fill=(200, 130, 60), outline=K)
d.line([12, 13, 14, 19], fill=(150, 90, 40)); d.line([20, 13, 18, 19], fill=(150, 90, 40))
save(im, 'medialuna')
im, d = new()
d.ellipse([4, 9, 28, 25], fill=(214, 170, 110), outline=K)
d.arc([8, 11, 24, 21], 200, 340, fill=(240, 220, 180), width=2)
save(im, 'pan')
print('iconos comida')
