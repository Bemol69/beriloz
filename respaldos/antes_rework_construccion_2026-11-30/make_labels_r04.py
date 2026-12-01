"""REVISION ARTISTICA 04: senaletica y etiquetas de la galeria de transporte norte del -640.
Cada pieza es una imagen propia en godot/textures/env/r04_*.png (PIL, fuentes Barlow y Caveat, SIL OFL).
Los colores de linea son la convencion interna del juego (amarillo aire, azul agua, gris drenaje), no una norma.
Uso: python tools/make_labels_r04.py
"""
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = os.path.join(ROOT, 'RECURSOS', 'fuentes')
OUT = os.path.join(ROOT, 'godot', 'textures', 'env')

BLK = (26, 27, 28, 255)
WHT = (238, 236, 228, 255)
YEL = (222, 168, 34, 255)
BLUE = (30, 78, 140, 255)
GRY = (120, 124, 126, 255)
GREEN = (24, 118, 72, 255)
RED = (176, 34, 26, 255)


def F(size, w='SemiBold', cond=True):
    fp = os.path.join(FONTS, ('BarlowCondensed-' if cond else 'Barlow-') + w + '.ttf')
    if not os.path.exists(fp):
        fp = os.path.join(FONTS, ('BarlowCondensed-' if cond else 'Barlow-') + 'SemiBold.ttf')
    return ImageFont.truetype(fp, size)


def HAND(size):
    return ImageFont.truetype(os.path.join(ROOT, 'godot', 'fonts', 'Caveat.ttf'), size)


def ctext(d, y, s, f, fill, x0, x1):
    w = d.textlength(s, font=f)
    d.text((x0 + (x1 - x0 - w) / 2, y), s, font=f, fill=fill)


def grime(im, seed, k=0.14, scratches=6):
    """Impreso usado: manchas de polvo, bordes gastados y un par de rayas."""
    a = np.asarray(im.convert('RGBA')).astype(np.float32)
    h, w = a.shape[:2]
    rng = np.random.default_rng(seed)
    n = Image.fromarray((rng.random((max(2, h // 12), max(2, w // 12))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    n = np.asarray(n.filter(ImageFilter.GaussianBlur(5))).astype(np.float32) / 255.0
    dirt = np.clip((n - 0.45) * 0.6, 0, k)
    dust = np.array([150, 128, 104], np.float32)
    a[..., :3] = a[..., :3] * (1 - dirt[..., None]) + dust * dirt[..., None]
    yy = np.linspace(0, 1, h)[:, None]
    low = np.clip((yy - 0.75) * 0.5, 0, 0.12) * (0.5 + n)
    a[..., :3] = a[..., :3] * (1 - low[..., None]) + dust * low[..., None]
    out = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(out)
    for _ in range(scratches):
        x, y = rng.integers(0, w), rng.integers(0, h)
        L = int(rng.integers(w // 30, w // 8))
        d.line((x, y, x + L, y + int(rng.integers(-4, 5))), fill=(200, 196, 186, 90), width=1)
    return out


def save(im, name, seed=1, k=0.14):
    grime(im, seed, k).save(os.path.join(OUT, name + '.png'))
    print('  ', name, im.size)


def arrow(d, x0, x1, y, hgt, fill, left=False):
    if left:
        d.polygon([(x0, y), (x0 + hgt, y - hgt * 0.6), (x0 + hgt, y - hgt * 0.22), (x1, y - hgt * 0.22),
                   (x1, y + hgt * 0.22), (x0 + hgt, y + hgt * 0.22), (x0 + hgt, y + hgt * 0.6)], fill=fill)
    else:
        d.polygon([(x1, y), (x1 - hgt, y - hgt * 0.6), (x1 - hgt, y - hgt * 0.22), (x0, y - hgt * 0.22),
                   (x0, y + hgt * 0.22), (x1 - hgt, y + hgt * 0.22), (x1 - hgt, y + hgt * 0.6)], fill=fill)


# ---------------------------------------------------------------- marcas envolventes de linea
# La marca se enrolla en el tubo: el largo del tubo es el eje vertical de la imagen final (se gira 90 grados)
# y el texto se repite tres veces alrededor para que siempre haya una copia hacia la galeria.
def pipe_marker(name, text, bg, fg, left):
    W, H = 768, 384                       # W = a lo largo del tubo, H = perimetro
    im = Image.new('RGBA', (W, H), bg)
    d = ImageDraw.Draw(im)
    band = H // 3
    f = F(64, 'Bold')
    for k in range(3):
        y0 = k * band
        tw = d.textlength(text, font=f)
        ax0, ax1 = (20, 150) if left else (W - 150, W - 20)
        tx0, tx1 = (160, W - 16) if left else (16, W - 160)
        arrow(d, ax0, ax1, y0 + band / 2, 54, fg, left)
        d.text((tx0 + (tx1 - tx0 - tw) / 2, y0 + band / 2 - 40), text, font=f, fill=fg)
    for x in (0, W - 10):
        d.rectangle((x, 0, x + 10, H), fill=fg)
    save(im.rotate(90, expand=True), name, sum(name.encode()), 0.2)


pipe_marker('r04_linea_aire', 'AIRE COMPRIMIDO 7 bar', YEL, BLK, False)
pipe_marker('r04_linea_agua', 'AGUA INDUSTRIAL', BLUE, WHT, False)
pipe_marker('r04_linea_dren', 'DRENAJE AL PIQUE', (58, 60, 62, 255), WHT, True)


# ---------------------------------------------------------------- letreros de evacuacion (cara luminosa)
def evac(name, text, sub, left):
    W, H = 928, 320
    im = Image.new('RGBA', (W, H), GREEN)
    d = ImageDraw.Draw(im)
    d.rectangle((10, 10, W - 10, H - 10), outline=WHT, width=6)
    ax0, ax1 = (40, 270) if left else (W - 270, W - 40)
    arrow(d, ax0, ax1, H / 2, 120, WHT, left)
    tx0, tx1 = (290, W - 30) if left else (30, W - 290)
    ctext(d, 56, text, F(132, 'Bold'), WHT, tx0, tx1)
    ctext(d, 196, sub, F(60, 'SemiBold'), WHT, tx0, tx1)
    save(im, name, 11, 0.08)


evac('r04_evac_jaula', 'JAULA 1', 'SALIDA DEL NIVEL', False)
evac('r04_evac_refugio', 'REFUGIO', 'CÁMARA 20 PERSONAS', True)


# ---------------------------------------------------------------- discos y triangulos de transito
def disc(name, kind, big, small):
    S = 512
    im = Image.new('RGBA', (S, S + 150), WHT)
    d = ImageDraw.Draw(im)
    if kind == 'limit':
        d.ellipse((36, 36, S - 36, S - 36), fill=RED)
        d.ellipse((92, 92, S - 92, S - 92), fill=WHT)
        ctext(d, 136, big, F(230, 'Bold'), BLK, 0, S)
    elif kind == 'must':
        d.ellipse((36, 36, S - 36, S - 36), fill=BLUE)
        # bocina: cuerpo y campana
        d.rectangle((140, 216, 210, 296), fill=WHT)
        d.polygon([(210, 216), (330, 140), (330, 372), (210, 296)], fill=WHT)
        for r in (40, 80):
            d.arc((330 - r, 256 - r * 1.5, 330 + r, 256 + r * 1.5), -55, 55, fill=WHT, width=14)
    elif kind == 'warn':
        d.polygon([(S / 2, 30), (S - 24, S - 40), (24, S - 40)], fill=BLK)
        d.polygon([(S / 2, 84), (S - 74, S - 68), (74, S - 68)], fill=YEL)
        # silueta de cargador frontal bajo (scoop): chasis, cabina, balde y ruedas
        d.rectangle((176, 330, 356, 376), fill=BLK)
        d.rectangle((250, 292, 316, 334), fill=BLK)
        d.polygon([(176, 340), (130, 340), (118, 390), (176, 390)], fill=BLK)
        for cx in (214, 318):
            d.ellipse((cx - 32, 356, cx + 32, 420), fill=BLK)
            d.ellipse((cx - 12, 376, cx + 12, 400), fill=YEL)
    d.rectangle((0, S, S, S + 150), fill=BLK)
    ctext(d, S + 14, small[0], F(62, 'Bold'), WHT, 0, S)
    if len(small) > 1:
        ctext(d, S + 78, small[1], F(50, 'SemiBold'), YEL, 0, S)
    save(im, name, sum(name.encode()))


disc('r04_vel10', 'limit', '10', ('VELOCIDAD MÁXIMA', 'km/h · EQUIPOS'))
disc('r04_bocina', 'must', '', ('TOQUE BOCINA', 'ANTES DEL PORTAL'))
disc('r04_cruce_equipos', 'warn', '', ('CRUCE DE EQUIPOS', 'TALLER · SCOOP LHD-06'))

# galibo del portal del taller
im = Image.new('RGBA', (900, 200), YEL)
d = ImageDraw.Draw(im)
d.rectangle((0, 0, 900, 200), outline=BLK, width=12)
ctext(d, 18, 'ALTURA MÁXIMA  2,6 m', F(104, 'Bold'), BLK, 0, 900)
ctext(d, 128, 'CAÑERÍAS SOBRE EL PORTAL', F(50, 'SemiBold'), BLK, 0, 900)
save(im, 'r04_galibo', 5)


# ---------------------------------------------------------------- placas tecnicas
def plate(name, size, title, rows, head=BLK, seed=3):
    W, H = size
    im = Image.new('RGBA', (W, H), WHT)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, W, 86), fill=head)
    ctext(d, 10, title, F(60, 'Bold'), WHT, 0, W)
    y = 104
    for r in rows:
        if isinstance(r, tuple):
            txt, f, col = r
        else:
            txt, f, col = r, F(40, 'SemiBold'), BLK
        d.text((28, y), txt, font=f, fill=col)
        y += f.size + 12
    d.rectangle((4, 4, W - 4, H - 4), outline=BLK, width=4)
    return im, d


for pk in (210, 220, 230):
    im = Image.new('RGBA', (360, 150), WHT)
    d = ImageDraw.Draw(im)
    d.rectangle((4, 4, 356, 146), outline=BLK, width=5)
    ctext(d, 6, 'GT-N', F(40, 'SemiBold'), GRY, 0, 360)
    ctext(d, 44, 'PK 1+%d' % pk, F(92, 'Bold'), BLK, 0, 360)
    save(im, 'r04_pk_%03d' % pk, pk)

im, d = plate('r04_toma_t01', (640, 420), 'TOMA DE SERVICIO T-01', [
    ('AIRE COMPRIMIDO 7 bar', F(52, 'Bold'), BLK),
    ('AGUA INDUSTRIAL · NO BEBER', F(52, 'Bold'), BLUE),
    ('Cierre la válvula y descargue la manguera antes', F(30, 'Medium'), BLK),
    ('de desacoplar. Enrolle la manguera en su gancho.', F(30, 'Medium'), BLK),
    ('Última revisión: 09/11/2071   A. Kobel', F(30, 'Medium'), GRY)])
save(im, 'r04_toma_t01', 21)

# estacion de aforo de ventilacion: placa con la tabla de mediciones escrita a mano
W, H = 760, 560
im, d = plate('r04_aforo_v03', (W, H), 'ESTACIÓN DE AFORO  V-03', [
    ('GALERÍA DE TRANSPORTE NORTE · ENTRADA DE AIRE FRESCO', F(31, 'SemiBold'), BLK),
    ('Sección 14,8 m²   ·   Caudal mínimo 18 m³/s', F(31, 'Medium'), BLK)], BLUE)
y0 = 210
cols = (28, 220, 400, 560, W - 28)
for k in range(6):
    d.line((28, y0 + k * 56, W - 28, y0 + k * 56), fill=BLK, width=3)
for x in cols:
    d.line((x, y0, x, y0 + 5 * 56), fill=BLK, width=3)
for x, t in zip(cols, ('FECHA', 'm/s', 'm³/s', 'FIRMA')):
    d.text((x + 10, y0 + 8), t, font=F(34, 'Bold'), fill=BLK)
hand = HAND(46)
ink = (28, 40, 96, 255)
for k, row in enumerate((('02/11', '1,4', '20,7', 'Litvak'), ('09/11', '1,4', '20,7', 'Litvak'), ('15/11', '1,3', '19,2', 'Litvak'), ('16/11', '', '', ''))):
    for x, t in zip(cols, row):
        d.text((x + 14, y0 + 56 * (k + 1) + 2), t, font=hand, fill=ink)
save(im, 'r04_aforo_v03', 33)

# rotulos chicos de cajas de derivacion y de circuito
for name, l1, l2 in (('r04_caja_al', 'CD-AL-02', 'ALUMBRADO GAL. NORTE'), ('r04_caja_est', 'CD-EST-01', 'ESTACIÓN · PIQUE'),
                     ('r04_caja_sub', 'CD-N-01', 'DESDE SUBESTACIÓN'), ('r04_caja_com', 'CD-AL-03', 'COMEDOR'), ('r04_caja_tal', 'CD-F-04', 'TALLER 400 V')):
    im = Image.new('RGBA', (400, 160), WHT)
    d = ImageDraw.Draw(im)
    d.rectangle((3, 3, 397, 157), outline=BLK, width=4)
    ctext(d, 4, l1, F(84, 'Bold'), BLK, 0, 400)
    ctext(d, 96, l2, F(44, 'SemiBold'), BLK, 0, 400)
    save(im, name, sum(name.encode()), 0.1)

# rotulo de los cables (cinta envolvente cada tantos metros se reemplaza por una placa colgante)
im = Image.new('RGBA', (560, 300), WHT)
d = ImageDraw.Draw(im)
d.rectangle((3, 3, 557, 297), outline=BLK, width=4)
for k, (c, t) in enumerate(((BLK, 'FUERZA 400 V  ·  AL PIQUE'), ((70, 72, 74, 255), 'ALUMBRADO 230 V'), ((204, 150, 30, 255), 'CABLE RADIANTE (RADIO)'))):
    d.rectangle((18, 22 + k * 92, 78, 82 + k * 92), fill=c, outline=BLK, width=3)
    d.text((96, 26 + k * 92), t, font=F(46, 'Bold'), fill=BLK)
save(im, 'r04_cables', 8)

# ---------------------------------------------------------------- pizarra de avisos del turno C (a mano)
W, H = 1200, 800
im = Image.new('RGBA', (W, H), (236, 238, 234, 255))
d = ImageDraw.Draw(im)
d.rectangle((0, 0, W, 92), fill=(40, 60, 84, 255))
ctext(d, 10, 'AVISOS DE LA GALERÍA NORTE', F(70, 'Bold'), WHT, 0, W)
ink = (22, 34, 92, 255)
red = (150, 30, 26, 255)
lines = [
    (HAND(76), ink, 'Turno C · 22:00 a 06:00 · Sup. R. Galen'),
    (HAND(58), ink, 'Frente G7: tronadura a las 03:10.'),
    (HAND(58), ink, 'Nadie pasa la puerta de ventilación sin avisar por radio.'),
    (HAND(58), ink, 'Scoop LHD-06 en el taller, sin freno de estacionamiento.'),
    (HAND(58), red, 'El sumidero sigue subiendo y el agua sale tibia.'),
    (HAND(58), ink, 'Geología retira sus cajas a las 05:00.'),
    (HAND(54), ink, 'Paz: te toca barrer el comedor.  — Talbot'),
]
y = 112
for f, col, t in lines:
    d.text((40, y), t, font=f, fill=col)
    y += f.size + 26
# borrones de plumon viejo
a = np.asarray(im).astype(np.float32)
rng = np.random.default_rng(4)
sm = Image.fromarray((rng.random((20, 30)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(14))
s = np.clip((np.asarray(sm).astype(np.float32) / 255.0 - 0.55) * 0.5, 0, 0.1)
a[..., :3] = a[..., :3] * (1 - s[..., None]) + np.array([120, 130, 160], np.float32) * s[..., None]
save(Image.fromarray(a.astype(np.uint8)), 'r04_pizarra', 9, 0.06)

# tarjeta de inspeccion (colgada de valvulas)
im = Image.new('RGBA', (200, 240), (228, 222, 204, 255))
d = ImageDraw.Draw(im)
d.rectangle((0, 0, 200, 52), fill=RED)
ctext(d, 2, 'REVISADO', F(44, 'Bold'), WHT, 0, 200)
for k, t in enumerate(('02/11  AK', '09/11  AK', '16/11')):
    d.text((18, 66 + k * 54), t, font=HAND(46), fill=(28, 40, 96, 255))
    d.line((14, 116 + k * 54, 186, 116 + k * 54), fill=GRY, width=2)
save(im, 'r04_tarjeta', 14, 0.1)
print('listo')

# ---------------------------------------------------------------- huellas de botas (calco de piso)
# Seis personas caminando en fila suelta hacia el sur: una franja de 2,4 x 6,4 m que se repite como calco.
# La punta de cada bota mira hacia arriba de la imagen. No hay ninguna huella de vuelta.
PXM = 320
W, H = int(2.4 * PXM), int(6.4 * PXM)
strip = Image.new('RGBA', (W, H), (0, 0, 0, 0))
boot = Image.open(os.path.join(OUT, 'bootprint.png')).convert('RGBA')
ba = np.asarray(boot).astype(np.float32)
lum = ba[..., :3].mean(axis=2) / 255.0
alpha = ba[..., 3] / 255.0 * (0.35 + 0.65 * (1.0 - lum))
rng = np.random.default_rng(640)
for person in range(6):
    x = 0.25 + person * 0.38 + rng.uniform(-0.05, 0.05)
    stride = rng.uniform(0.62, 0.74)
    y = rng.uniform(0.0, stride)
    size = rng.uniform(0.28, 0.31)
    foot = 0
    while y < 6.4:
        bw, bh = int(size * 0.42 * PXM), int(size * PXM)
        a = Image.fromarray((alpha * 255 * rng.uniform(0.45, 0.9)).astype(np.uint8)).resize((bw, bh), Image.BICUBIC)
        tint = Image.new('RGBA', (bw, bh), (34, 26, 20, 255))
        tint.putalpha(a)
        ang = rng.uniform(-9, 9) + (7 if foot else -7)
        tint = tint.rotate(ang, expand=True, resample=Image.BICUBIC)
        px = int((x + (0.09 if foot else -0.09) + rng.uniform(-0.02, 0.02)) * PXM) - tint.width // 2
        py = H - int(y * PXM) - tint.height // 2
        for oy in (0, H, -H):          # la franja empalma consigo misma
            strip.alpha_composite(tint, (px, py + oy)) if 0 <= px < W - tint.width and -tint.height < py + oy < H else None
        y += stride / 2 * rng.uniform(0.92, 1.08)
        x += rng.uniform(-0.012, 0.012)
        foot = 1 - foot
strip.save(os.path.join(OUT, 'r04_huellas_botas.png'))
print('   r04_huellas_botas', strip.size)

# ---------------------------------------------------------------- grieta nueva en el shotcrete (calco)
# Una fisura principal quebrada con dos ramas cortas y el borde descascarado mas claro. Fondo transparente.
W, H = 1024, 512
rng = np.random.default_rng(312)
cr = Image.new('RGBA', (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(cr)


def crack_path(x, y, ang, n, step, wob):
    pts = [(x, y)]
    for _ in range(n):
        ang += rng.normal(0, wob)
        x += math.cos(ang) * step * rng.uniform(0.6, 1.4)
        y += math.sin(ang) * step * rng.uniform(0.6, 1.4)
        pts.append((x, y))
    return pts


import math
main = crack_path(70, 300, -0.12, 44, 20, 0.34)
spall = Image.new('L', (W, H), 0)
ds = ImageDraw.Draw(spall)
for i, (x, y) in enumerate(main):
    if 12 < i < 30 and rng.random() < 0.6:
        r = rng.uniform(8, 26)
        ds.ellipse((x - r * 1.5, y - r, x + r * 1.5, y + r), fill=int(rng.uniform(90, 170)))
spall = spall.filter(ImageFilter.GaussianBlur(5))
light = Image.new('RGBA', (W, H), (196, 190, 178, 255))
light.putalpha(spall)
cr.alpha_composite(light)
for pts, w0 in ((main, 5), (crack_path(*main[14], 0.9, 9, 15, 0.4), 3), (crack_path(*main[27], -1.0, 7, 14, 0.4), 2)):
    for i in range(len(pts) - 1):
        f = i / (len(pts) - 1)
        w = max(1, int(round(w0 * (1 - abs(f - 0.45) * 1.5))))
        d.line((pts[i], pts[i + 1]), fill=(18, 15, 13, 235), width=w)
cr = cr.filter(ImageFilter.GaussianBlur(0.7))
cr.save(os.path.join(OUT, 'r04_grieta.png'))
print('   r04_grieta', cr.size)
