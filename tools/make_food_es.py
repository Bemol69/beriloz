"""Conservas escaneadas de Poly Haven (long_life_food, CC0) con las etiquetas en espanol (25-11-2026).
Copia el modelo a godot/models/polyhaven/long_life_food_es/ y repinta en su textura difusa las etiquetas:
porotos (lata alta), duraznos en mitades (lata ancha), leche entera (caja de 1 L) y sardinas (lata plana).
Las marcas son inventadas. El desgaste del escaneo (rayas, dobleces, manchas) se conserva: la etiqueta nueva
se multiplica por el detalle del original, filtrado para que no se transparenten las letras viejas.
Uso: python tools/make_food_es.py
"""
import os
import shutil
import math
import random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'godot', 'models', 'polyhaven', 'long_life_food')
DST = os.path.join(ROOT, 'godot', 'models', 'polyhaven', 'long_life_food_es')
FD = os.path.join(ROOT, 'godot', 'fonts')
R = random.Random(11)


def F(size, w='Bold', cond=True):
    return ImageFont.truetype(os.path.join(FD, ('BarlowCondensed-' if cond else 'Barlow-') + w + '.ttf'), size)


def H(name, size):
    return ImageFont.truetype(os.path.join(FD, name), size)


def ct(d, cx, y, s, f, fill):
    w = d.textlength(s, font=f)
    d.text((cx - w / 2, y), s, font=f, fill=fill)


def alto_en(d, x, y, s, lines):
    """Sello negro octogonal de la ley de etiquetado chilena."""
    r = s / 2
    pts = [(x + r + r * math.cos(math.radians(22.5 + 45 * k)), y + r + r * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
    d.polygon(pts, fill=(18, 18, 18))
    d.polygon([(px + (x + r - px) * 0.1, py + (y + r - py) * 0.1) for px, py in pts], outline=(240, 240, 240), width=2)
    f = F(int(s * 0.17))
    ct(d, x + r, y + s * 0.2, 'ALTO EN', f, (240, 240, 240))
    for i, ln in enumerate(lines):
        ct(d, x + r, y + s * 0.42 + i * s * 0.19, ln, f, (240, 240, 240))
    ct(d, x + r, y + s * 0.8, 'Ministerio de Salud', F(int(s * 0.07), 'SemiBold'), (240, 240, 240))


def nutri(d, x, y, w, rows, f=None, tf=None):
    f = f or F(15, 'SemiBold')
    tf = tf or F(17)
    d.rectangle((x, y, x + w, y + 26 + len(rows) * 19), outline=(20, 20, 20), width=2)
    d.text((x + 6, y + 3), 'INFORMACIÓN NUTRICIONAL', font=tf, fill=(20, 20, 20))
    for i, (a, b) in enumerate(rows):
        yy = y + 26 + i * 19
        d.line((x + 4, yy, x + w - 4, yy), fill=(60, 60, 60), width=1)
        d.text((x + 6, yy + 1), a, font=f, fill=(20, 20, 20))
        d.text((x + w - 40, yy + 1), b, font=f, fill=(20, 20, 20))


def barcode(d, x, y, w, h):
    k = x
    while k < x + w:
        bw = R.choice([1, 1, 2, 3])
        d.rectangle((k, y, k + bw - 1, y + h), fill=(20, 20, 20))
        k += bw + R.choice([1, 2, 2])
    d.text((x, y + h + 2), '7 80%04d %05d 3' % (R.randint(0, 9999), R.randint(0, 99999)), font=F(13, 'SemiBold'), fill=(20, 20, 20))


# ------------------------------------------------------------------ disenos
def porotos(w, h):
    im = Image.new('RGB', (w, h), (122, 40, 26))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w, h), outline=(214, 170, 40), width=10)
    for k in range(14):
        x, y = R.randint(20, w - 60), R.randint(20, h - 60)
        d.ellipse((x, y, x + 46, y + 30), fill=(196, 128, 92), outline=(150, 80, 56), width=2)
        d.arc((x + 8, y + 6, x + 30, y + 22), 200, 330, fill=(226, 170, 140), width=3)
    d.polygon([(0, h * 0.62), (w, h * 0.32), (w, h * 0.5), (0, h * 0.8)], fill=(176, 26, 24))
    d.text((24, h * 0.5), 'POROTOS', font=F(96), fill=(240, 200, 40), stroke_width=3, stroke_fill=(60, 20, 10))
    d.text((30, h * 0.5 + 100), 'GRANADOS CON SALSA DE TOMATE', font=F(26), fill=(250, 236, 210))
    d.text((24, 14), 'Quelvarín', font=H('Caveat.ttf', 46), fill=(250, 236, 210))
    d.text((28, 66), '425 g  ·  Peso drenado 255 g', font=F(16, 'SemiBold'), fill=(250, 236, 210))
    alto_en(d, w - 120, h - 128, 100, ['SODIO'])
    nutri(d, w - 200, 16, 186, [('Energía (kcal)', '118'), ('Proteínas (g)', '6,1'), ('Sodio (mg)', '412'), ('H. de C. (g)', '19,8')])
    return im


def duraznos(w, h):
    im = Image.new('RGB', (w, h), (238, 230, 208))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w, 14), fill=(214, 170, 40))
    d.rectangle((0, h - 14, w, h), fill=(214, 170, 40))
    d.rectangle((0, h * 0.64, w, h - 14), fill=(110, 26, 30))
    cx = w * 0.45
    for dx, dy, r in ((-60, 0, 52), (30, 14, 46), (-10, -36, 40)):
        d.ellipse((cx + dx - r, h * 0.42 + dy - r * 0.8, cx + dx + r, h * 0.42 + dy + r * 0.8), fill=(236, 160, 60), outline=(180, 96, 40), width=2)
        d.ellipse((cx + dx - r * 0.3, h * 0.42 + dy - r * 0.24, cx + dx + r * 0.3, h * 0.42 + dy + r * 0.24), fill=(196, 92, 40))
    d.ellipse((cx + 60, h * 0.2, cx + 120, h * 0.32), fill=(70, 110, 46))
    ct(d, cx, 20, 'DURAZNOS EN MITADES', F(34), (110, 26, 30))
    ct(d, cx, h * 0.66, 'ANCOVEL', F(40), (246, 236, 214))
    ct(d, cx, h * 0.66 + 44, 'en almíbar liviano  ·  590 g', F(22, 'SemiBold'), (246, 236, 214))
    nutri(d, 12, 24, 170, [('Energía (kcal)', '74'), ('Proteínas (g)', '0,5'), ('Azúcares (g)', '16,4'), ('Sodio (mg)', '6')])
    alto_en(d, w - 230, 20, 96, ['AZÚCARES'])
    barcode(d, w - 120, 34, 100, 46)
    d.text((w - 120, 104), 'Abre fácil', font=F(18), fill=(110, 26, 30))
    return im.rotate(180)


def leche_frente(w, h):
    im = Image.new('RGB', (w, h), (246, 244, 238))
    d = ImageDraw.Draw(im)
    for k in range(7):
        x = R.randint(0, w)
        d.ellipse((x - 40, h * 0.55 - 30, x + 40, h * 0.55 + 30), fill=(160, 196, 222))
    d.rectangle((0, h * 0.6, w, h * 0.78), fill=(170, 206, 232))
    d.rectangle((0, h * 0.78, w, h), fill=(30, 70, 140))
    ct(d, w / 2, 18, 'Pradelún', H('Caveat.ttf', 46), (30, 70, 140))
    ct(d, w / 2, h * 0.2, 'LECHE', F(64), (30, 70, 140))
    ct(d, w / 2, h * 0.2 + 64, 'ENTERA', F(40), (30, 70, 140))
    ct(d, w / 2, h * 0.8, 'Larga vida  ·  1 litro', F(22, 'SemiBold'), (240, 240, 240))
    ct(d, w / 2, h * 0.8 + 26, 'con vitaminas A y D', F(18, 'SemiBold'), (220, 228, 240))
    return im


def leche_lado(w, h, nutr):
    im = Image.new('RGB', (w, h), (246, 244, 238))
    d = ImageDraw.Draw(im)
    d.rectangle((0, h * 0.78, w, h), fill=(30, 70, 140))
    if nutr:
        nutri(d, 8, 20, w - 16, [('Energía (kcal)', '61'), ('Proteínas (g)', '3,1'), ('Grasa total (g)', '3,0'), ('Lactosa (g)', '4,7'), ('Calcio (mg)', '110'), ('Sodio (mg)', '44')], F(13, 'SemiBold'), F(11))
        barcode(d, 12, h * 0.6, w - 30, 40)
    else:
        for i, s in enumerate(['Leche de vaca', 'ultrapasteurizada.', 'Una vez abierta,', 'mantener refrigerada', 'y consumir dentro', 'de 3 días.']):
            ct(d, w / 2, 30 + i * 26, s, F(16, 'SemiBold'), (30, 70, 140))
        ct(d, w / 2, h * 0.6, 'VENCE 09/2027', F(22), (20, 20, 20))
    return im


def sardinas(w, h):
    im = Image.new('RGB', (h, w), (196, 30, 34))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((6, 6, h - 6, w - 6), 40, outline=(246, 236, 214), width=4)
    ct(d, h / 2, 4, 'Sardinas', H('Caveat.ttf', 44), (246, 236, 214))
    ct(d, h / 2, 50, 'EN SALSA DE TOMATE', F(14), (246, 236, 214))
    return im.rotate(90, expand=True)


# ------------------------------------------------------------------ pegar con el desgaste del original
def paste(base, orig, im, box):
    x0, y0, x1, y1 = box
    im = im.resize((x1 - x0, y1 - y0), Image.LANCZOS)
    o = orig.crop(box).convert('L').filter(ImageFilter.MedianFilter(9)).filter(ImageFilter.MedianFilter(15))
    ob = o.filter(ImageFilter.GaussianBlur(18))
    a = np.asarray(o).astype(np.float32) + 1.0
    b = np.asarray(ob).astype(np.float32) + 1.0
    det = np.clip(1.0 + 0.4 * (a / b - 1.0), 0.8, 1.08)
    n = np.asarray(im).astype(np.float32) * det[..., None]
    base.paste(Image.fromarray(np.clip(n, 0, 255).astype(np.uint8)), (x0, y0))


os.makedirs(os.path.join(DST, 'textures'), exist_ok=True)
for f in os.listdir(os.path.join(SRC, 'textures')):
    if f.endswith('.jpg') and 'diff' not in f:
        shutil.copy(os.path.join(SRC, 'textures', f), os.path.join(DST, 'textures', f))
for f in os.listdir(SRC):
    if f.endswith('.bin'):
        shutil.copy(os.path.join(SRC, f), os.path.join(DST, f))
g = open(os.path.join(SRC, 'long_life_food_1k.gltf'), encoding='utf-8').read()
open(os.path.join(DST, 'long_life_food_es_1k.gltf'), 'w', encoding='utf-8').write(g)

orig = Image.open(os.path.join(SRC, 'textures', 'long_life_food_diff_1k.jpg')).convert('RGB')
out = orig.copy()
paste(out, orig, porotos(537, 290), (335, 128, 872, 418))
paste(out, orig, duraznos(688, 232), (0, 786, 688, 1018))
paste(out, orig, leche_frente(197, 367), (0, 418, 197, 785))
paste(out, orig, leche_lado(138, 367, False), (197, 418, 335, 785))
paste(out, orig, leche_frente(193, 367), (335, 418, 528, 785))
paste(out, orig, leche_lado(137, 367, True), (528, 418, 665, 785))
paste(out, orig, sardinas(70, 165), (880, 95, 950, 260))
out.save(os.path.join(DST, 'textures', 'long_life_food_diff_1k.jpg'), quality=92)
lic = os.path.join(ROOT, 'RECURSOS', 'polyhaven_modelos', 'LICENCIA.txt')
t = open(lic, encoding='utf-8').read()
if 'long_life_food_es' not in t:
    open(lic, 'a', encoding='utf-8').write('long_life_food_es        copia de long_life_food con las etiquetas repintadas en espanol (tools/make_food_es.py)\n')
print('long_life_food_es listo')
