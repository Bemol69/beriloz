"""Texturas de la revision del 25-11-2026 (15 puntos + muebles que se abren):
- godot/textures/env/labels_r05.png/.json: etiquetas impresas de la comida nueva (barra de cereal, duraznos en
  conserva, jugo en caja, lata de bebida, galletas, chocolate, mani, pan con queso), etiquetas de muestras de
  roca y bolsas de muestra. Celdas de 512 x 256 (build_props_r05.py las usa con LBL5()).
- godot/textures/env/pizarra_turno.png: la pizarra del pasillo ahora tiene avisos reales de faena (tronadura,
  ventilacion, acunadura, fortificacion, bombas, charla de 5 minutos).
- godot/textures/env/grafiti_pk_<n>.png: progresivas del pasillo pintadas con spray en el shotcrete.
Fuentes: Barlow / Barlow Condensed, Caveat y Reenie Beanie (SIL OFL), en godot/fonts.
Uso: python tools/make_r05_tex.py
"""
import json
import math
import os
import random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV = os.path.join(ROOT, 'godot', 'textures', 'env')
FD = os.path.join(ROOT, 'godot', 'fonts')
rnd = random.Random(25)


def F(size, w='SemiBold', cond=True):
    return ImageFont.truetype(os.path.join(FD, ('BarlowCondensed-' if cond else 'Barlow-') + w + '.ttf'), size)


def H(name, size):
    return ImageFont.truetype(os.path.join(FD, name), size)


# ------------------------------------------------------------------ hoja de etiquetas
CW, CH = 512, 256
COLS, ROWS = 4, 8
SHEET = Image.new('RGBA', (CW * COLS, CH * ROWS), (0, 0, 0, 0))
UV = {}
slot = [0]


def cell(name, bg):
    i = slot[0]
    slot[0] += 1
    x, y = (i % COLS) * CW, (i // COLS) * CH
    UV[name] = [x / SHEET.width, y / SHEET.height, (x + CW) / SHEET.width, (y + CH) / SHEET.height]
    im = Image.new('RGBA', (CW, CH), bg)
    return im, ImageDraw.Draw(im), (x, y)


def put(im, xy, wear=0.1):
    a = np.asarray(im).astype(np.float32)
    rng = np.random.default_rng(len(UV) * 11)
    nz = Image.fromarray((rng.random((CH // 8, CW // 8)) * 255).astype(np.uint8)).resize((CW, CH), Image.BICUBIC)
    n = np.asarray(nz.filter(ImageFilter.GaussianBlur(5))).astype(np.float32) / 255.0
    dirt = np.clip((n - 0.55) * wear * 3.0, 0, wear)
    a[..., :3] *= (1 - dirt[..., None])
    SHEET.paste(Image.fromarray(a.astype(np.uint8)), xy)


def ct(d, y, s, f, fill, x0=0, x1=CW):
    w = d.textlength(s, font=f)
    d.text((x0 + (x1 - x0 - w) / 2, y), s, font=f, fill=fill)


WHT = (242, 240, 234, 255)
BLK = (22, 22, 24, 255)


def oats(d, cx, cy, r, n, seed):
    rr = random.Random(seed)
    for k in range(n):
        a = rr.uniform(0, math.tau)
        t = rr.uniform(0, r)
        x, y = cx + math.cos(a) * t, cy + math.sin(a) * t * 0.6
        w, h = rr.uniform(7, 12), rr.uniform(4, 6)
        col = rr.choice([(222, 190, 128, 255), (205, 166, 98, 255), (238, 214, 160, 255), (150, 96, 52, 255)])
        d.ellipse((x - w, y - h, x + w, y + h), fill=col)


# 1 barra de cereal: frente (pelicula metalizada azul noche, foto de la barra y avena)
im, d, xy = cell('barra_frente', (24, 38, 64, 255))
for k in range(0, CW, 6):
    d.line((k, 0, k + 40, CH), fill=(30, 46, 76, 255), width=2)
d.rounded_rectangle((280, 70, 496, 190), 22, fill=(150, 98, 50, 255))
oats(d, 388, 130, 96, 150, 1)
d.rounded_rectangle((280, 70, 496, 190), 22, outline=(110, 70, 36, 255), width=4)
d.text((22, 26), 'TREVALCO', font=F(70, 'Bold'), fill=(236, 205, 120, 255))
d.text((24, 104), 'BARRA DE CEREAL', font=F(34, 'Bold'), fill=WHT)
d.text((24, 150), 'Avena, miel y maní', font=F(30), fill=(200, 215, 235, 255))
d.text((24, 200), '30 g  ·  RACIÓN DE FAENA', font=F(26), fill=(160, 180, 205, 255))
put(im, xy, 0.05)
# 2 barra: dorso (tabla nutricional, codigo de barras, vencimiento)
im, d, xy = cell('barra_dorso', (232, 228, 218, 255))
d.rectangle((0, 0, CW, 24), fill=(24, 38, 64, 255))
d.rectangle((0, CH - 24, CW, CH), fill=(24, 38, 64, 255))
d.text((20, 32), 'INFORMACIÓN NUTRICIONAL', font=F(24, 'Bold'), fill=BLK)
for i, (a, b) in enumerate([('Energía (kcal)', '128'), ('Proteínas (g)', '3,1'), ('Grasa total (g)', '4,2'), ('H. de C. disp. (g)', '19,6'), ('Azúcares totales (g)', '8,4')]):
    y = 64 + i * 28
    d.line((20, y - 2, 300, y - 2), fill=(80, 80, 80, 255), width=1)
    d.text((22, y), a, font=F(22), fill=BLK)
    d.text((250, y), b, font=F(22, 'Bold'), fill=BLK)
d.polygon([(330, 40), (420, 40), (420, 130), (330, 130)], fill=BLK)
d.text((340, 60), 'ALTO EN\nAZÚCARES', font=F(22, 'Bold'), fill=WHT, spacing=2)
for k in range(46):
    w = rnd.choice([1, 2, 3])
    d.rectangle((330 + k * 3.6, 150, 330 + k * 3.6 + w, 205), fill=BLK)
d.text((330, 206), '7 802410 004417', font=F(20), fill=BLK)
d.text((20, 210), 'VENCE: 14 ABR 2027  L:2611C', font=F(20), fill=(60, 60, 60, 255))
put(im, xy, 0.05)

# 3 duraznos en conserva: etiqueta envolvente (se pega alrededor de la lata)
im, d, xy = cell('duraznos', (238, 232, 214, 255))
d.rectangle((0, 0, CW, 36), fill=(110, 26, 30, 255))
d.rectangle((0, CH - 36, CW, CH), fill=(110, 26, 30, 255))
for cx, cy, r in ((120, 132, 58), (196, 150, 50), (300, 128, 54)):
    d.ellipse((cx - r, cy - r * 0.8, cx + r, cy + r * 0.8), fill=(232, 164, 62, 255))
    d.ellipse((cx - r * 0.75, cy - r * 0.55, cx + r * 0.75, cy + r * 0.55), fill=(246, 192, 84, 255))
    d.ellipse((cx - r * 0.28, cy - r * 0.2, cx + r * 0.28, cy + r * 0.2), fill=(196, 92, 40, 255))
d.text((22, 2), 'ANCOVEL', font=F(28, 'Bold'), fill=WHT)
d.text((362, 50), 'DURAZNOS', font=F(38, 'Bold'), fill=(110, 26, 30, 255))
d.text((370, 96), 'EN MITADES', font=F(30, 'Bold'), fill=BLK)
d.text((370, 132), 'en almíbar liviano', font=F(24), fill=BLK)
d.text((370, 168), 'Peso neto 590 g', font=F(22), fill=BLK)
d.text((370, 192), 'Drenado 350 g', font=F(22), fill=BLK)
d.text((22, CH - 32), 'Abre fácil  ·  Consumir de preferencia antes de: 09/2028', font=F(22), fill=WHT)
put(im, xy, 0.08)

# 4 lata de bebida (impresa en el aluminio): cola, fondo grafito y franja roja
im, d, xy = cell('bebida', (40, 40, 44, 255))
d.polygon([(0, 150), (CW, 90), (CW, 140), (0, 200)], fill=(150, 22, 26, 255))
d.polygon([(0, 206), (CW, 146), (CW, 152), (0, 212)], fill=(210, 210, 214, 255))
d.text((30, 30), 'RUVACO', font=F(84, 'Bold'), fill=(230, 230, 232, 255))
d.text((300, 40), 'cola', font=H('Caveat.ttf', 64), fill=(220, 60, 50, 255))
d.text((34, 120), 'BEBIDA GASIFICADA  ·  350 ml', font=F(24), fill=(200, 200, 204, 255))
d.text((330, 200), 'ALTO EN AZÚCARES', font=F(18, 'Bold'), fill=WHT)
put(im, xy, 0.03)

# 5-6 jugo en caja: frente y costado
im, d, xy = cell('jugo_frente', (246, 240, 226, 255))
d.rectangle((0, 0, CW, 60), fill=(92, 26, 40, 255))
d.text((20, 6), 'QUIMPEL', font=F(48, 'Bold'), fill=WHT)
for cx, cy, r in ((150, 150, 60), (250, 160, 52)):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(240, 150, 60, 255))
    d.ellipse((cx - r * 0.5, cy - r * 0.7, cx - r * 0.1, cy - r * 0.3), fill=(250, 200, 120, 255))
d.polygon([(250, 108), (268, 92), (280, 100), (262, 116)], fill=(60, 110, 50, 255))
d.text((320, 80), 'NÉCTAR', font=F(40, 'Bold'), fill=(150, 50, 24, 255))
d.text((320, 124), 'DURAZNO', font=F(40, 'Bold'), fill=(150, 50, 24, 255))
d.text((320, 176), '200 ml', font=F(30, 'Bold'), fill=BLK)
d.text((20, 222), 'Con bombilla  ·  Agitar antes de abrir', font=F(22), fill=BLK)
put(im, xy, 0.05)
im, d, xy = cell('jugo_lado', (246, 240, 226, 255))
d.rectangle((0, 0, CW, 60), fill=(92, 26, 40, 255))
d.text((20, 72), 'Ingredientes: agua, pulpa de durazno (30 %), azúcar,', font=F(22), fill=BLK)
d.text((20, 98), 'ácido cítrico, vitamina C, aroma natural.', font=F(22), fill=BLK)
d.text((20, 140), 'VENCE 02/2027  L:3108A', font=F(24, 'Bold'), fill=BLK)
d.polygon([(360, 130), (450, 130), (450, 220), (360, 220)], fill=BLK)
d.text((368, 150), 'ALTO EN\nAZÚCARES', font=F(20, 'Bold'), fill=WHT, spacing=2)
put(im, xy, 0.05)

# 7 galletas de agua: paquete envolvente
im, d, xy = cell('galletas', (232, 222, 196, 255))
d.rectangle((0, 0, CW, CH), fill=(30, 52, 98, 255))
d.rectangle((0, 70, CW, 186), fill=(238, 230, 206, 255))
for k in range(5):
    x = 30 + k * 64
    d.rounded_rectangle((x, 86, x + 56, 170), 6, fill=(220, 186, 120, 255))
    for i in range(3):
        for j in range(4):
            d.ellipse((x + 10 + i * 16, 96 + j * 18, x + 14 + i * 16, 100 + j * 18), fill=(176, 130, 70, 255))
d.text((350, 78), 'GALLETAS', font=F(40, 'Bold'), fill=(30, 52, 98, 255))
d.text((350, 120), 'DE AGUA', font=F(40, 'Bold'), fill=(30, 52, 98, 255))
d.text((20, 10), 'LIRQUEMAR', font=F(50, 'Bold'), fill=WHT)
d.text((20, 196), '160 g  ·  4 tacos', font=F(30), fill=WHT)
put(im, xy, 0.06)

# 8 chocolate de leche: envoltorio de papel
im, d, xy = cell('chocolate', (92, 34, 30, 255))
d.rectangle((0, 0, CW, CH), fill=(76, 28, 26, 255))
d.rectangle((0, 168, CW, 200), fill=(200, 170, 110, 255))
d.text((26, 30), 'OLVENA', font=F(80, 'Bold'), fill=(226, 200, 150, 255))
d.text((26, 118), 'CHOCOLATE DE LECHE', font=F(40, 'Bold'), fill=WHT)
d.text((26, 170), '100 g', font=F(28, 'Bold'), fill=(76, 28, 26, 255))
for k in range(4):
    d.rectangle((330 + k * 40, 30, 362 + k * 40, 100), fill=(96, 52, 34, 255), outline=(60, 30, 20, 255))
put(im, xy, 0.06)

# 9 mani salado: bolsita
im, d, xy = cell('mani', (170, 26, 28, 255))
d.ellipse((290, 40, 490, 230), fill=(210, 160, 90, 255))
for k in range(14):
    a = k * 0.45
    cx, cy = 390 + math.cos(a) * 60, 136 + math.sin(a) * 55
    d.ellipse((cx - 18, cy - 12, cx + 18, cy + 12), fill=(196, 140, 70, 255), outline=(150, 96, 44, 255), width=2)
d.text((26, 30), 'MANÍ', font=F(96, 'Bold'), fill=WHT)
d.text((28, 140), 'TOSTADO Y SALADO', font=F(30, 'Bold'), fill=(250, 220, 160, 255))
d.text((28, 190), '45 g', font=F(30), fill=WHT)
put(im, xy, 0.06)

# 10 pan con queso: etiqueta del casino pegada al film
im, d, xy = cell('pan', (240, 238, 232, 255))
d.rectangle((0, 0, CW, 48), fill=(30, 30, 34, 255))
d.text((18, 4), 'CASINO FAENA', font=F(38, 'Bold'), fill=WHT)
d.text((18, 62), 'PAN CON QUESO', font=F(46, 'Bold'), fill=BLK)
d.text((18, 120), 'Marraqueta, queso mantecoso', font=F(26), fill=BLK)
d.text((18, 156), 'Elab.: 25-11  ·  Consumir hoy', font=F(26), fill=BLK)
d.text((18, 200), 'TURNO C', font=H('Caveat.ttf', 48), fill=(30, 50, 120, 255))
put(im, xy, 0.04)

# 11-16 etiquetas de muestras de roca (papel con lo escrito a mano por la geologa)
MUESTRAS = [
    ('G7-08', 'Calcopirita masiva', 'veta norte, 1+212'),
    ('G7-09', 'Bornita / calcopirita', 'caja techo, 1+215'),
    ('G7-11', 'Cuarzo con pirita', 'frente G7, 1+238'),
    ('G7-12', 'Pirita cúbica', 'frente G7, 1+238'),
    ('G7-13', '¿hueco? muy lisa', 'sondaje 13, 6,4 m'),
    ('G5-02', 'Andesita alterada', 'G5, 1+180'),
]
for code, a, b in MUESTRAS:
    im, d, xy = cell('m_' + code, (236, 232, 218, 255))
    d.rectangle((0, 0, CW, 54), fill=(232, 228, 214, 255))
    d.line((0, 54, CW, 54), fill=(120, 120, 120, 255), width=2)
    d.text((16, 6), 'BERILIOS-Z  ·  GEOLOGÍA  ·  MUESTRA', font=F(30, 'Bold'), fill=(60, 60, 64, 255))
    d.text((18, 64), code, font=H('Caveat.ttf', 92), fill=(20, 30, 90, 255))
    d.text((232, 78), a, font=H('Caveat.ttf', 38), fill=(20, 30, 90, 255))
    d.text((232, 132), b, font=H('Caveat.ttf', 34), fill=(20, 30, 90, 255))
    d.text((18, 200), 'Recolecta: S. Opalinski   Fecha: 24-11', font=F(26), fill=(60, 60, 64, 255))
    put(im, xy, 0.12)

# 17 bolsa de muestra (tocuyo con timbre)
im, d, xy = cell('bolsa', (210, 198, 170, 255))
d.ellipse((150, 30, 362, 226), outline=(40, 60, 120, 230), width=6)
ct(d, 80, 'BERILIOS-Z', F(40, 'Bold'), (40, 60, 120, 230))
ct(d, 126, 'MUESTRA N°', F(30, 'Bold'), (40, 60, 120, 230))
d.text((210, 158), 'G7-10', font=H('Caveat.ttf', 56), fill=(24, 24, 24, 255))
put(im, xy, 0.18)

# 18 bandeja de testigos: rotulo en la cabecera
im, d, xy = cell('bandeja', (226, 226, 222, 255))
d.text((20, 20), 'SONDAJE  DDH-G7-13', font=F(56, 'Bold'), fill=BLK)
d.text((20, 96), 'CAJA 4 de 6  ·  De 6,10 m  a  9,40 m', font=F(36), fill=BLK)
d.text((20, 150), 'NQ  ·  47,6 mm', font=F(36), fill=BLK)
d.text((270, 146), '¡revisar 6,4!', font=H('Caveat.ttf', 54), fill=(160, 24, 28, 255))
put(im, xy, 0.1)

SHEET.save(os.path.join(ENV, 'labels_r05.png'))
json.dump(UV, open(os.path.join(ENV, 'labels_r05.json'), 'w'), indent=0)
print('labels_r05.png', len(UV), 'etiquetas')


# ------------------------------------------------------------------ pizarra de turno: avisos de faena
def pizarra():
    S = 2
    W, Hh = 1360 * S, 860 * S
    img = Image.new('RGBA', (W, Hh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    BLUE = (22, 38, 112, 255)
    RED = (168, 24, 28, 255)
    BLACK = (20, 20, 24, 255)
    sm = Image.new('RGBA', (W, Hh), (0, 0, 0, 0))
    ds = ImageDraw.Draw(sm)
    for k in range(10):                                  # plumon mal borrado
        x, y = rnd.randint(60, 1250) * S, rnd.randint(60, 760) * S
        ds.ellipse((x - 160 * S, y - 36 * S, x + 160 * S, y + 36 * S), fill=(70, 80, 110, 14))
    img.alpha_composite(sm.filter(ImageFilter.GaussianBlur(26 * S)))

    def tx(x, y, s, f, col):
        d.text((x * S + rnd.uniform(-1, 1) * S, y * S), s, font=f, fill=col, stroke_width=S, stroke_fill=col)

    def ln(pts, col, w=5):
        d.line([(x * S, y * S) for x, y in pts], fill=col, width=w * S, joint='curve')

    ft = H('Caveat.ttf', 62 * S)
    fn = H('Caveat.ttf', 44 * S)
    fs = H('Caveat.ttf', 38 * S)
    tx(40, 18, 'ESTACIÓN -640  ·  TURNO C  ·  24/25-11', ft, BLACK)
    ln([(42, 92), (760, 88)], BLACK, 5)
    # columna izquierda: tronadura y reingreso
    tx(46, 108, 'TRONADURA 03:10  ·  frente G7', fn, RED)
    for i, s in enumerate(['- Despeje del área desde 02:40.', '- Loros en cruce 4 y acceso G7.',
                           '- Ventilar 30 min. Medir CO y NO2', '   antes de reingresar a la frente.',
                           '- Acuñar techo y cajas ANTES de', '   cualquier trabajo. Sin excepción.']):
        tx(56, 162 + i * 46, s, fs, BLUE)
    # columna derecha: pendientes de mantencion y fortificacion
    tx(800, 108, 'PENDIENTES', fn, RED)
    ln([(802, 160), (1010, 156)], RED, 4)
    for i, s in enumerate(['- G5 PK 1+180: pernos y malla OK,', '   falta shotcrete.',
                           '- Bomba sumidero N°2 con falla.', '   Avisar a mantención.',
                           '- Teléfono refugio sin tono (21:40).', '- Lámparas: cambio de baterías turno B.']):
        tx(806, 170 + i * 46, s, fs, BLUE)
    # abajo: charla, simulacro y control
    ln([(40, 470), (1320, 464)], BLACK, 3)
    tx(46, 486, 'Charla 5 min (22:00): uso del autorrescatador.', fn, BLACK)
    tx(46, 546, 'Simulacro de evacuación: jueves 10:00, todos los turnos.', fs, BLACK)
    tx(46, 596, 'Control topográfico G7: viernes. No mover las estacas.', fs, BLACK)
    tx(46, 646, 'Canal 4 para la tronadura. Canal 2 queda para mantención.', fs, BLACK)
    # tabla chica de tronaduras de la semana
    x0, y0 = 1010, 520
    for i, (dd, hh) in enumerate([('LU', '03:10'), ('MA', '—'), ('MI', '03:10'), ('JU', '15:10'), ('VI', '03:10')]):
        tx(x0, y0 + i * 44, dd, fs, BLUE)
        tx(x0 + 80, y0 + i * 44, hh, fs, BLUE)
    ln([(x0 - 10, y0 - 6), (x0 + 210, y0 - 8)], BLUE, 3)
    ln([(x0 + 64, y0 - 4), (x0 + 62, y0 + 216)], BLUE, 3)
    tx(1010, 744, 'R. Galen', H('ReenieBeanie.ttf', 54 * S), BLACK)
    img = img.resize((1360, 860), Image.LANCZOS)
    img.save(os.path.join(ENV, 'pizarra_turno.png'))
    print('pizarra_turno.png')


# ------------------------------------------------------------------ PK pintados con spray en el shotcrete
def spray(txt, name):
    """Progresiva pintada a mano con spray: letras algo torcidas y de grosor parejo pero no perfecto, nucleo
    con poros, halo de sobrepulverizado y dos o tres chorreos finos que se adelgazan."""
    S = 2
    r = np.random.default_rng(sum(map(ord, txt)))
    tmp = Image.new('L', (900 * S, 260 * S), 0)
    td = ImageDraw.Draw(tmp)
    x = 120 * S
    for ch in txt:
        f = F(int(r.uniform(140, 156)) * S, 'SemiBold')
        g = Image.new('L', (200 * S, 260 * S), 0)
        ImageDraw.Draw(g).text((20 * S, 10 * S), ch, font=f, fill=255)
        g = g.rotate(float(r.uniform(-5, 5)), resample=Image.BICUBIC, center=(60 * S, 130 * S))
        tmp.paste(g, (int(x), int(r.uniform(-6, 6) * S)), g)
        x += td.textlength(ch, font=f) + r.uniform(0, 6) * S
    tmp = tmp.rotate(-2.0, resample=Image.BICUBIC)
    # temblor de la mano: desplaza filas y columnas con ruido suave
    a = np.asarray(tmp).astype(np.float32) / 255.0
    hh, ww = a.shape
    yy, xx = np.mgrid[0:hh, 0:ww]
    ox = (np.sin(yy / (37.0 * S)) * 2.4 + np.sin(yy / (11.0 * S) + 1.3) * 0.9) * S
    oy = (np.sin(xx / (53.0 * S) + 0.4) * 2.8 + np.sin(xx / (17.0 * S)) * 0.8) * S
    a = a[np.clip((yy + oy).astype(int), 0, hh - 1), np.clip((xx + ox).astype(int), 0, ww - 1)]
    base = Image.fromarray((a * 255).astype(np.uint8))
    core = np.asarray(base.filter(ImageFilter.GaussianBlur(2.6 * S))).astype(np.float32) / 255.0
    halo = np.asarray(base.filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.GaussianBlur(16 * S))).astype(np.float32) / 255.0
    speck = r.random(core.shape)
    fade = 0.82 + 0.18 * np.sin(xx / (90.0 * S))           # la lata se va quedando sin presion
    out_a = np.clip(core * (0.72 + 0.28 * speck) * fade, 0, 1)
    out_a = np.maximum(out_a, halo * 0.2 * (speck > 0.6))
    cols = np.where(a.max(axis=0) > 0.5)[0]
    for k in range(3):
        cx = int(r.choice(cols))
        ys = np.where(a[:, cx] > 0.5)[0]
        y0 = int(ys.max())
        L = int(r.uniform(18, 46) * S)
        for t in range(L):
            y = y0 + t
            if y >= hh - 2:
                break
            k2 = 1.0 - t / L
            w = max(1, int((1.6 * k2 + 0.6) * S))
            cx2 = cx + int(np.sin(t * 0.05) * S)
            out_a[y, cx2 - w:cx2 + w] = np.maximum(out_a[y, cx2 - w:cx2 + w], 0.8 * k2 ** 0.3)
        yb = min(hh - 4 * S, y0 + L)
        out_a[yb - 2 * S:yb + 2 * S, cx - 2 * S:cx + 2 * S] = np.maximum(out_a[yb - 2 * S:yb + 2 * S, cx - 2 * S:cx + 2 * S], 0.6)
    out = np.zeros(out_a.shape + (4,), np.uint8)
    out[..., 0] = 232
    out[..., 1] = 232
    out[..., 2] = 226
    out[..., 3] = (np.clip(out_a, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(out, 'RGBA').resize((900, 260), Image.LANCZOS).save(os.path.join(ENV, name))


pizarra()
for z in (6, 15, 22, 30):
    spray('PK 0+%03d' % z, 'grafiti_pk_%03d.png' % z)
print('grafitis PK')


# ------------------------------------------------------------------ (25-11 b) arrugas de envoltorio
def arrugas():
    """Mapa normal de plastico/papel arrugado (repetible): pliegues rectos al azar con borde vivo, como
    quedan los envoltorios flow-pack y el papel del chocolate al guardarlos en el bolsillo."""
    N = 512
    r = np.random.default_rng(5)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    h = np.zeros((N, N), np.float32)
    for k in range(70):
        a = r.uniform(0, np.pi)
        c = r.uniform(0, N)
        d = (xx * np.cos(a) + yy * np.sin(a) - c)
        d = (d + N * 0.5) % N - N * 0.5                # repetible
        w = r.uniform(3, 14)
        amp = r.uniform(0.3, 1.0) * (1 if r.random() < 0.5 else -1)
        # pliegue: cresta en V que se desvanece a lo largo
        fade = 0.5 + 0.5 * np.sin((xx * -np.sin(a) + yy * np.cos(a)) / N * 2 * np.pi * r.integers(1, 3) + r.uniform(0, 6))
        h += amp * np.clip(1.0 - np.abs(d) / w, 0, 1) * fade
    small = r.random((N // 8, N // 8)).astype(np.float32)
    h += 0.25 * np.asarray(Image.fromarray((small * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)).astype(np.float32) / 255.0
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    s = 2.2
    nz = np.ones_like(h)
    n = np.stack([-gx * s, -gy * s, nz], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    img = ((n * 0.5 + 0.5) * 255).astype(np.uint8)
    Image.fromarray(img, 'RGB').save(os.path.join(ENV, 'arrugas_n.png'))
    print('arrugas_n.png')


arrugas()
