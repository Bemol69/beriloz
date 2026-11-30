"""Texturas del nivel -640 (rework 2026-11-16): papeles de las notas, carteles de faena con pictogramas
ISO 7010 (dominio publico), plano de evacuacion del nivel, calcomanias (huellas de neumatico, spray de
topografia, grietas, mano sucia) y etiquetas (BRL-Z, caja negra). Fuentes: Barlow (OFL) y las de
RECURSOS/fuentes/notas (OFL / Apache 2.0). Todo se dibuja aqui: no hay imagenes de terceros salvo los pictogramas.
Uso: python tools/make_mine640_tex.py
"""
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = os.path.join(ROOT, 'RECURSOS', 'fuentes')
NOTAS = os.path.join(FONTS, 'notas')
PICT = os.path.join(ROOT, 'RECURSOS', 'pictogramas_iso7010')
ENV = os.path.join(ROOT, 'godot', 'textures', 'env')
NOTES = os.path.join(ROOT, 'godot', 'textures', 'notes')
os.makedirs(NOTES, exist_ok=True)
RNG = np.random.default_rng(640)


def F(size, w='SemiBold', cond=True):
    fp = os.path.join(FONTS, ('BarlowCondensed-' if cond else 'Barlow-') + w + '.ttf')
    if not os.path.exists(fp):
        fp = os.path.join(FONTS, 'BarlowCondensed-SemiBold.ttf')
    return ImageFont.truetype(fp, size)


def FN(name, size):
    return ImageFont.truetype(os.path.join(NOTAS, name), size)


def noise(w, h, cell, seed, blur=None):
    r = np.random.default_rng(seed)
    a = r.random((max(2, h // cell), max(2, w // cell)))
    im = Image.fromarray((a * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    if blur:
        im = im.filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(im).astype(np.float32) / 255.0


def ctext(d, cx, y, s, f, fill):
    w = d.textlength(s, font=f)
    d.text((cx - w / 2, y), s, font=f, fill=fill)


# ------------------------------------------------------------------ PAPELES
def paper_base(w, h, tint, seed, torn_top=False, fold=True):
    """Hoja con fibra, amarilleo en bordes, dos dobleces, una mancha de cafe y huellas de dedos con polvo de roca."""
    base = np.ones((h, w, 3), np.float32) * np.array(tint, np.float32)
    fib = noise(w, h, 3, seed) * 0.5 + noise(w, h, 9, seed + 1) * 0.5
    base *= (0.94 + 0.06 * fib)[..., None]
    # amarilleo y suciedad hacia los bordes
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    ek = np.clip(1.0 - edge / 70.0, 0, 1) ** 2 * (0.6 + 0.4 * noise(w, h, 40, seed + 2))
    base *= (1 - ek * 0.22)[..., None] * np.array([1.0, 0.97, 0.9])
    # dobleces: linea mas clara y sombra a un lado
    if fold:
        for fy in (h * 0.34 + RNG.integers(-8, 8), h * 0.67 + RNG.integers(-8, 8)):
            dd = (yy - fy)
            base *= (1 - 0.07 * np.exp(-(dd / 3.0) ** 2) + 0.035 * np.exp(-((dd - 4) / 6.0) ** 2))[..., None]
        fx = w * 0.5 + RNG.integers(-6, 6)
        dd = xx - fx
        base *= (1 - 0.05 * np.exp(-(dd / 3.0) ** 2))[..., None]
    # mancha de cafe (anillo)
    cx, cy, rr = w * RNG.uniform(0.6, 0.85), h * RNG.uniform(0.7, 0.9), w * RNG.uniform(0.09, 0.13)
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    ring = np.exp(-((dist - rr) / 4.0) ** 2) * 0.35 + (dist < rr) * 0.07 * noise(w, h, 12, seed + 3)
    base *= (1 - ring[..., None] * np.array([0.3, 0.5, 0.75]))
    # dedos con polvo de roca
    for k in range(3):
        px, py = w * RNG.uniform(0.05, 0.95), h * RNG.uniform(0.05, 0.95)
        dd = np.sqrt(((xx - px) / 22.0) ** 2 + ((yy - py) / 30.0) ** 2)
        ridges = 0.5 + 0.5 * np.sin(dd * 9.0)
        m = np.clip(1 - dd, 0, 1) * ridges * 0.16 * RNG.uniform(0.4, 1.0)
        base *= (1 - m[..., None] * np.array([0.6, 0.66, 0.75]))
    alpha = np.ones((h, w), np.float32)
    if torn_top:
        prof = (noise(w, 1, 6, seed + 9)[0] * 18 + 6).astype(np.int32)
        for x in range(w):
            alpha[:prof[x], x] = 0
            alpha[prof[x]:prof[x] + 3, x] = 0.6
    # esquinas un poco gastadas
    for (ax, ay) in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        dd = np.sqrt((xx - ax) ** 2 + (yy - ay) ** 2)
        alpha *= np.clip((dd - 6) / 6.0, 0, 1) * 0.0 + np.clip((dd - 3) / 4, 0, 1)
    rgb = np.clip(base, 0, 1)
    return Image.fromarray((np.dstack([rgb, alpha]) * 255).astype(np.uint8), 'RGBA')


def save_paper(im, name):
    im.save(os.path.join(NOTES, name + '.png'))


def papers():
    W, H = 900, 1160
    # cuaderno de rayas (letra a mano)
    im = paper_base(W, H, (0.93, 0.91, 0.84), 11, torn_top=True)
    d = ImageDraw.Draw(im)
    for y in range(150, H - 40, 46):
        d.line((0, y, W, y), fill=(120, 150, 190, 120), width=2)
    d.line((110, 0, 110, H), fill=(200, 90, 90, 140), width=2)
    for y in (60, 110):                       # perforaciones del espiral arrancado
        pass
    save_paper(im, 'papel_rayas')
    # cuaderno cuadriculado (geologa)
    im = paper_base(W, H, (0.94, 0.93, 0.88), 12)
    d = ImageDraw.Draw(im)
    for x in range(0, W, 30):
        d.line((x, 0, x, H), fill=(140, 160, 175, 70), width=1)
    for y in range(0, H, 30):
        d.line((0, y, W, y), fill=(140, 160, 175, 70), width=1)
    save_paper(im, 'papel_cuadro')
    # formulario impreso de Berilios-Z
    im = paper_base(W, H, (0.95, 0.95, 0.92), 13)
    d = ImageDraw.Draw(im)
    logo(d, 60, 50, 1.0)
    d.text((W - 60 - d.textlength('MINA SANTA BÁRBARA  ·  NIVEL -640', font=F(30, 'SemiBold')), 62), 'MINA SANTA BÁRBARA  ·  NIVEL -640', font=F(30, 'SemiBold'), fill=(60, 60, 60, 255))
    d.line((60, 140, W - 60, 140), fill=(40, 40, 40, 255), width=3)
    d.rectangle((60, H - 150, W - 60, H - 60), outline=(90, 90, 90, 255), width=2)
    d.text((76, H - 140), 'FIRMA RESPONSABLE', font=F(22), fill=(110, 110, 110, 255))
    d.text((W - 300, H - 140), 'V°B° SUPERVISOR', font=F(22), fill=(110, 110, 110, 255))
    d.text((60, H - 46), 'Formulario F-SB-112 rev.4  ·  Berilios-Z  ·  Uso interno', font=F(20), fill=(130, 130, 130, 255))
    save_paper(im, 'papel_form')
    # hoja impresa (correo / informe)
    im = paper_base(W, H, (0.96, 0.96, 0.94), 14, fold=True)
    d = ImageDraw.Draw(im)
    logo(d, 60, 44, 0.7)
    d.line((60, 116, W - 60, 116), fill=(150, 150, 150, 255), width=2)
    d.text((60, H - 50), 'CONFIDENCIAL  ·  No distribuir fuera de Berilios-Z', font=F(20), fill=(150, 40, 30, 255))
    save_paper(im, 'papel_impreso')
    # trozo de carton (nota apurada)
    w2, h2 = 760, 560
    im = paper_base(w2, h2, (0.62, 0.48, 0.33), 15, torn_top=True, fold=False)
    a = np.asarray(im).astype(np.float32)
    flutes = 0.5 + 0.5 * np.sin(np.arange(w2) / 5.0)
    a[..., :3] *= (0.96 + 0.04 * flutes)[None, :, None]
    Image.fromarray(a.astype(np.uint8), 'RGBA').save(os.path.join(NOTES, 'papel_carton.png'))


def logo(d, x, y, k, ink=(40, 30, 30, 255)):
    """Logo de Berilios-Z: hexagono (cristal de berilo visto de punta) con una Z cortada."""
    r = 38 * k
    cx, cy = x + r, y + r
    pts = [(cx + r * math.cos(math.pi / 6 + i * math.pi / 3), cy + r * math.sin(math.pi / 6 + i * math.pi / 3)) for i in range(6)]
    d.polygon(pts, fill=(120, 24, 30, 255))
    r2 = r * 0.62
    pts2 = [(cx + r2 * math.cos(math.pi / 6 + i * math.pi / 3), cy + r2 * math.sin(math.pi / 6 + i * math.pi / 3)) for i in range(6)]
    d.polygon(pts2, outline=(240, 220, 210, 255), width=max(2, int(3 * k)))
    fz = F(int(46 * k), 'Bold')
    ctext(d, cx, cy - 30 * k, 'Z', fz, (245, 235, 225, 255))
    d.text((x + 2 * r + 16 * k, y + 6 * k), 'BERILIOS-Z', font=F(int(44 * k), 'Bold'), fill=ink)
    d.text((x + 2 * r + 18 * k, y + 52 * k), 'MINERÍA PROFUNDA', font=F(int(20 * k), 'SemiBold'), fill=(120, 24, 30, 255))


# ------------------------------------------------------------------ CARTELES
WHT = (240, 238, 230, 255)
BLK = (24, 24, 24, 255)
BLUE = (22, 70, 150, 255)
AMB = (232, 168, 20, 255)
RED = (176, 32, 24, 255)


def grime(im, seed, k=0.45):
    a = np.asarray(im).astype(np.float32)
    h, w = a.shape[:2]
    n = noise(w, h, 70, seed, 25) * 0.7 + noise(w, h, 6, seed + 5) * 0.3
    a[..., :3] *= (1 - np.clip((n - 0.45) * k * 0.6, 0, 0.12))[..., None]
    # chorreo de oxido desde los remaches de arriba
    for x in (int(w * 0.06), int(w * 0.94)):
        col = np.zeros((h, w), np.float32)
        streak = noise(1, h, 30, seed + x)[:, 0]
        for dx in range(-5, 6):
            xx = min(w - 1, max(0, x + dx))
            col[:, xx] = np.exp(-(dx / 3.0) ** 2) * np.clip(1 - np.arange(h) / (h * 0.45 * (0.6 + streak)), 0, 1)
        a[..., :3] *= (1 - col[..., None] * np.array([0.25, 0.4, 0.55]))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')


def poster_iso(name, code, lines, band=BLUE, sub=''):
    im = Image.new('RGBA', (600, 800), (238, 236, 228, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((14, 14, 586, 786), outline=(30, 30, 30, 255), width=4)
    if code:
        pg = Image.open(os.path.join(PICT, 'ISO_7010_%s.png' % code)).convert('RGBA')
        pg.thumbnail((400, 400), Image.LANCZOS)
        im.paste(pg, ((600 - pg.width) // 2, 60), pg)
        top = 60 + pg.height + 40
    else:
        top = 120
    d.rectangle((14, top, 586, top + 64 * len(lines) + 40), fill=band)
    for k, ln in enumerate(lines):
        ctext(d, 300, top + 18 + k * 64, ln, F(56, 'Bold'), WHT)
    if sub:
        for k, s in enumerate(sub.split('\n')):
            ctext(d, 300, top + 64 * len(lines) + 60 + k * 36, s, F(30), (40, 40, 40, 255))
    ctext(d, 300, 735, 'BERILIOS-Z  ·  MINA SANTA BÁRBARA  ·  PREVENCIÓN DE RIESGOS', F(20), (90, 90, 90, 255))
    grime(im, hash(name) % 997).save(os.path.join(ENV, name + '.png'))


def explosivos():
    im = Image.new('RGBA', (600, 800), (238, 236, 228, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((14, 14, 586, 786), outline=(30, 30, 30, 255), width=4)
    # rombo naranja de explosivos clase 1 (dibujado: bomba estallando estilizada)
    cx, cy, r = 300, 230, 170
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=(232, 120, 20, 255), outline=BLK)
    d.polygon([(cx, cy - r + 14), (cx + r - 14, cy), (cx, cy + r - 14), (cx - r + 14, cy)], outline=BLK, width=3)
    d.ellipse((cx - 34, cy - 62, cx + 34, cy + 6), fill=BLK)
    for k in range(9):
        a = -math.pi * 0.9 + k * math.pi * 0.8 / 8
        d.line((cx + math.cos(a) * 48, cy - 28 + math.sin(a) * 48, cx + math.cos(a) * 92, cy - 28 + math.sin(a) * 92), fill=BLK, width=6)
    ctext(d, cx, cy + 40, '1.1D', F(54, 'Bold'), BLK)
    ctext(d, cx, cy + 96, '1', F(38, 'Bold'), BLK)
    d.rectangle((14, 440, 586, 590), fill=RED)
    ctext(d, 300, 455, 'POLVORÍN', F(64, 'Bold'), WHT)
    ctext(d, 300, 525, 'PELIGRO · EXPLOSIVOS', F(44, 'Bold'), WHT)
    ctext(d, 300, 610, 'Prohibido fumar, llamas abiertas y radios', F(30), (40, 40, 40, 255))
    ctext(d, 300, 650, 'Ingreso solo con el registro firmado', F(30), (40, 40, 40, 255))
    ctext(d, 300, 735, 'BERILIOS-Z  ·  MINA SANTA BÁRBARA  ·  PREVENCIÓN DE RIESGOS', F(20), (90, 90, 90, 255))
    grime(im, 61).save(os.path.join(ENV, 'poster_polvorin.png'))


def dias():
    """Tablero de 'dias sin accidentes' con numeros de placa intercambiable (el ultimo quedo a medio cambiar)."""
    im = Image.new('RGBA', (900, 520), (30, 34, 40, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((10, 10, 890, 510), outline=AMB, width=8)
    logo(d, 40, 34, 0.75, (236, 232, 220, 255))
    ctext(d, 450, 130, 'ESTA FAENA LLEVA', F(58, 'Bold'), WHT)
    for k, ch in enumerate('214'):
        x = 255 + k * 135
        d.rectangle((x, 205, x + 115, 365), fill=(236, 232, 220, 255), outline=(10, 10, 10, 255), width=4)
        ctext(d, x + 57, 210, ch, F(140, 'Bold'), (150, 28, 22, 255))
    ctext(d, 450, 385, 'DÍAS SIN ACCIDENTES CON TIEMPO PERDIDO', F(44, 'Bold'), WHT)
    ctext(d, 450, 445, 'Récord de la mina: 391 días  ·  La seguridad la hacemos todos', F(30), (200, 196, 186, 255))
    grime(im, 62, 0.6).save(os.path.join(ENV, 'poster_dias.png'))


def corporativo():
    im = Image.new('RGBA', (600, 800), (232, 228, 220, 255))
    d = ImageDraw.Draw(im)
    a = np.asarray(im).astype(np.float32)
    yy = np.mgrid[0:800, 0:600][0].astype(np.float32)
    a[..., :3] = a[..., :3] * (1 - (yy / 800.0)[..., None] * 0.15)
    im = Image.fromarray(a.astype(np.uint8), 'RGBA')
    d = ImageDraw.Draw(im)
    # cristal hexagonal grande (ilustracion plana)
    cx, cy = 300, 300
    for k, (r, col) in enumerate(((190, (90, 16, 22, 255)), (150, (150, 30, 38, 255)), (100, (196, 70, 70, 255)))):
        pts = [(cx + r * math.cos(math.pi / 6 + i * math.pi / 3), cy + r * math.sin(math.pi / 6 + i * math.pi / 3)) for i in range(6)]
        d.polygon(pts, fill=col)
    d.line((cx - 60, cy - 80, cx + 30, cy + 90), fill=(240, 200, 200, 120), width=4)
    ctext(d, 300, 520, 'MÁS PROFUNDO,', F(64, 'Bold'), (40, 20, 20, 255))
    ctext(d, 300, 585, 'MÁS FUTURO.', F(64, 'Bold'), (120, 24, 30, 255))
    ctext(d, 300, 670, 'Programa BRL-Z  ·  Meta 2071: 60 kg', F(30), (60, 60, 60, 255))
    logo(d, 160, 715, 0.6)
    grime(im, 63).save(os.path.join(ENV, 'poster_brlz.png'))


def bloqueo():
    im = Image.new('RGBA', (600, 800), (238, 236, 228, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((14, 14, 586, 786), outline=(30, 30, 30, 255), width=4)
    d.rectangle((14, 14, 586, 120), fill=(196, 40, 30, 255))
    ctext(d, 300, 30, 'BLOQUEO Y ETIQUETADO', F(56, 'Bold'), WHT)
    pasos = ['1. Avise al eléctrico de turno', '2. Corte el alimentador', '3. Ponga su candado y su tarjeta',
             '4. Compruebe ausencia de tensión', '5. Recién ahí intervenga', '', 'Un candado = una persona.',
             'Nadie saca el candado de otro.']
    for k, p in enumerate(pasos):
        d.text((50, 160 + k * 62), p, font=F(38, 'Bold' if k >= 6 else 'SemiBold'), fill=BLK)
    pg = Image.open(os.path.join(PICT, 'ISO_7010_W012.png')).convert('RGBA')
    pg.thumbnail((130, 130), Image.LANCZOS)
    im.paste(pg, (430, 600), pg)
    ctext(d, 300, 735, 'BERILIOS-Z  ·  MINA SANTA BÁRBARA  ·  PREVENCIÓN DE RIESGOS', F(20), (90, 90, 90, 255))
    grime(im, 64).save(os.path.join(ENV, 'poster_bloqueo.png'))


def evac640():
    """Plano de evacuacion del nivel -640 con las salas del rework."""
    W, H = 1100, 860
    im = Image.new('RGBA', (W, H), (240, 238, 230, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, W, 76), fill=(30, 30, 30, 255))
    d.text((24, 12), 'PLANO DE EVACUACIÓN', font=F(48, 'Bold'), fill=AMB)
    d.text((520, 24), 'NIVEL -640  ·  MINA SANTA BÁRBARA', font=F(30), fill=WHT)
    S = 19.0          # pixeles por celda de 3 m
    ox, oy = 330 - 13 * S, 96 - 8 * S
    G = (60, 60, 60, 255)
    rects = [(25, 9, 29, 11, 'ESTACIÓN'), (27, 12, 27, 21, ''), (28, 14, 30, 14, ''), (31, 12, 35, 16, 'TALLER'), (24, 17, 26, 17, ''),
             (20, 16, 23, 18, 'COMEDOR'), (26, 22, 28, 24, 'CRUCE 4'), (23, 23, 25, 23, ''), (19, 22, 22, 24, 'REFUGIO'),
             (29, 23, 31, 23, ''), (32, 22, 35, 24, 'SUBEST.'), (36, 23, 41, 23, 'VENT.'), (34, 25, 34, 27, ''), (33, 28, 36, 30, 'SUMIDERO'),
             (27, 25, 27, 37, ''), (24, 29, 26, 29, ''), (20, 28, 23, 30, 'GEOLOGÍA'), (28, 34, 28, 34, ''), (29, 33, 31, 35, 'POLVORÍN'),
             (17, 37, 26, 37, 'GALERÍA 7'), (13, 36, 16, 38, 'FRENTE')]
    for (x0, z0, x1, z1, lab) in rects:
        d.rectangle((ox + (x0 - 0.5) * S * 1.0 + 0, oy + (z0 - 0.5) * S, ox + (x1 + 0.5) * S, oy + (z1 + 0.5) * S), fill=(214, 210, 200, 255), outline=G, width=3)
    for (x0, z0, x1, z1, lab) in rects:
        if lab:
            f = F(20, 'Bold')
            cx = ox + (x0 + x1) * 0.5 * S
            cy = oy + (z1 + 0.5) * S + 4 if lab in ('GALERÍA 7', 'VENT.', 'FRENTE') else oy + (z0 + z1) * 0.5 * S - 10
            ctext(d, cx, cy, lab, f, (40, 40, 40, 255))
    # via de evacuacion: flechas hacia la estacion por la galeria de transporte
    for z in (34, 28, 20, 14):
        x = ox + 27 * S
        y = oy + z * S
        d.line((x, y + 40, x, y), fill=(210, 140, 20, 255), width=8)
        d.polygon([(x, y - 14), (x - 12, y + 6), (x + 12, y + 6)], fill=(210, 140, 20, 255))
    # refugio marcado y "usted esta aqui" en la estacion
    rx, ry = ox + 18.0 * S, oy + 23 * S
    d.rectangle((rx - 16, ry - 12, rx + 16, ry + 12), fill=BLUE)
    d.text((rx - 8, ry - 13), 'R', font=F(22, 'Bold'), fill=WHT)
    ux, uy = ox + 29.0 * S, oy + 10.4 * S
    d.ellipse((ux - 12, uy - 12, ux + 12, uy + 12), fill=(200, 30, 20, 255), outline=WHT, width=3)
    d.text((ux + 60, uy - 16), 'USTED ESTÁ AQUÍ', font=F(24, 'Bold'), fill=(200, 30, 20, 255))
    # leyenda
    d.rectangle((40, H - 90, W - 40, H - 24), outline=(120, 120, 120, 255), width=2)
    d.line((60, H - 57, 120, H - 57), fill=(210, 140, 20, 255), width=8)
    d.text((134, H - 72), 'VÍA DE EVACUACIÓN', font=F(26), fill=BLK)
    d.rectangle((400, H - 70, 428, H - 44), fill=BLUE)
    d.text((440, H - 72), 'CÁMARA REFUGIO (20 pers. · 36 h)', font=F(26), fill=BLK)
    d.text((820, H - 72), 'Escala: 1 cuadro = 3 m', font=F(24), fill=(90, 90, 90, 255))
    grime(im, 65, 0.5).save(os.path.join(ENV, 'poster_evac640.png'))


# ------------------------------------------------------------------ CALCOMANIAS
def decal_rgba(name, rgb, alpha):
    a = np.dstack([np.broadcast_to(np.array(rgb, np.float32), alpha.shape + (3,)), alpha])
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA').save(os.path.join(ENV, name + '.png'))


def huellas():
    """Huella de neumatico de scoop (banda de 50 cm con tacos en V), larga en x: se repite a lo largo de la galeria."""
    W, H = 1024, 256
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    al = np.zeros((H, W), np.float32)
    for c in (70, 186):
        band = np.abs(yy - c) < 46
        v = np.abs(((xx + np.abs(yy - c) * 1.1) % 48) - 24) < 9
        al = np.maximum(al, band * (0.35 + 0.65 * v))
    n = noise(W, H, 14, 70)
    al *= np.clip(n * 1.4 - 0.1, 0, 1)
    al *= np.clip(np.minimum(xx, W - xx) / 60.0, 0, 1)
    decal_rgba('decal_huellas', (0.13, 0.1, 0.08), al * 0.9)


def spray(name, text, col, size=150, w=900, h=300, drip=True):
    im = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(im)
    f = F(size, 'Bold')
    arrow = text.endswith('→')
    text = text.replace('→', '').strip()
    tw = d.textlength(text, font=f) + (size * 0.9 if arrow else 0)
    x0 = (w - tw) / 2
    d.text((x0, (h - size) / 2 - 10), text, font=f, fill=255)
    if arrow:
        ax = x0 + d.textlength(text, font=f) + size * 0.15
        ay = h / 2 + size * 0.05
        d.line((ax, ay, ax + size * 0.6, ay), fill=255, width=int(size * 0.14))
        d.polygon([(ax + size * 0.75, ay), (ax + size * 0.45, ay - size * 0.25), (ax + size * 0.45, ay + size * 0.25)], fill=255)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(2.2))).astype(np.float32) / 255.0
    # niebla de spray alrededor y chorreos
    over = np.asarray(im.filter(ImageFilter.GaussianBlur(9))).astype(np.float32) / 255.0
    a = np.clip(a * 1.2 + over * 0.25, 0, 1)
    if drip:
        rng = np.random.default_rng(len(text))
        for _ in range(7):
            x = int(rng.uniform(w * 0.2, w * 0.8))
            ys = np.nonzero(a[:, x] > 0.6)[0]
            if len(ys):
                y0 = ys.max()
                L = int(rng.uniform(15, 70))
                for y in range(y0, min(h, y0 + L)):
                    a[y, x - 1:x + 2] = np.maximum(a[y, x - 1:x + 2], 0.8 * (1 - (y - y0) / L))
    a *= np.clip(noise(w, h, 4, 71) * 0.5 + 0.7, 0, 1)
    decal_rgba(name, col, a)


def grieta():
    W = H = 512
    im = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(72)

    def br(x, y, a, L, wdt, depth):
        pts = [(x, y)]
        for i in range(int(L / 8)):
            a += rng.normal(0, 0.35)
            x += math.cos(a) * 8
            y += math.sin(a) * 8
            pts.append((x, y))
            if depth < 3 and rng.random() < 0.07:
                br(x, y, a + rng.choice([-1, 1]) * rng.uniform(0.5, 1.1), L * 0.45, max(1, wdt - 2), depth + 1)
        d.line(pts, fill=255, width=wdt)
    br(30, 256, 0.0, 520, 7, 0)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255.0
    decal_rgba('decal_grieta', (0.05, 0.04, 0.035), a)


def mano():
    """Mano abierta de barro sobre una puerta (huella con dedos y palma)."""
    W = H = 256
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    al = np.clip(1 - np.sqrt(((xx - 128) / 52) ** 2 + ((yy - 165) / 58) ** 2), 0, 1) ** 0.5
    for k, (dx, ln, ang) in enumerate(((-52, 70, -0.5), (-24, 95, -0.12), (4, 104, 0.0), (32, 92, 0.12), (56, 70, 0.4))):
        cx, cy = 128 + dx, 120
        tx, ty = cx + math.sin(ang) * ln, cy - math.cos(ang) * ln
        for t in np.linspace(0, 1, 30):
            px, py = cx + (tx - cx) * t, cy + (ty - cy) * t
            al = np.maximum(al, np.clip(1 - np.sqrt((xx - px) ** 2 + (yy - py) ** 2) / 12.0, 0, 1) ** 0.6)
    al *= np.clip(noise(W, H, 5, 73) * 1.3 - 0.1, 0, 1)
    # el barro corre un poco hacia abajo
    decal_rgba('decal_mano', (0.18, 0.12, 0.08), al * 0.85)


def etiquetas():
    # sello BRL-Z de la caja de muestras
    im = Image.new('RGBA', (512, 256), (238, 232, 220, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((6, 6, 506, 250), outline=(120, 24, 30, 255), width=8)
    logo(d, 22, 22, 0.75)
    d.text((24, 110), 'MUESTRAS BRL-Z  ·  G7-11 / G7-12 / G7-13', font=F(34, 'Bold'), fill=(40, 30, 30, 255))
    d.text((24, 156), 'SELLADO  ·  ABRIR SOLO EN LABORATORIO CENTRAL', font=F(28), fill=(120, 24, 30, 255))
    d.text((24, 198), 'Resp.: S. Opalinski  ·  Autoriza: E. Cinabar', font=F(26), fill=(70, 70, 70, 255))
    grime(im, 74, 0.4).save(os.path.join(ENV, 'label_brlz.png'))
    # caja negra de PERFO-2
    im = Image.new('RGBA', (512, 256), (232, 100, 18, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((10, 10, 502, 246), outline=(20, 20, 20, 255), width=6)
    ctext(d, 256, 26, 'REGISTRADOR DE EVENTOS', F(44, 'Bold'), BLK)
    ctext(d, 256, 86, 'PERFO-2  ·  INV-0461', F(40, 'Bold'), BLK)
    ctext(d, 256, 150, 'NO ABRIR  ·  ENTREGAR A MANTENCIÓN', F(30), BLK)
    grime(im, 75, 0.7).save(os.path.join(ENV, 'label_cajanegra.png'))


if __name__ == '__main__':
    papers()
    poster_iso('poster_telefono', 'E004', ['TELÉFONO DE', 'EMERGENCIA'], band=BLUE, sub='Pique principal: anexo 640\nSuperficie: anexo 100')
    poster_iso('poster_refugio', '', ['CÁMARA', 'REFUGIO'], band=BLUE, sub='20 personas · 36 horas\nCierre la puerta y abra el oxígeno')
    poster_iso('poster_alta_tension', 'W012', ['PELIGRO', 'ALTA TENSIÓN'], band=(30, 30, 30, 255), sub='Subestación -640 · 6,6 kV\nSolo personal autorizado')
    poster_iso('poster_ruido', 'M003', ['USO OBLIGATORIO', 'DE PROTECTOR'], sub='Ventilador principal\nsobre 95 dB(A)')
    poster_iso('poster_casco640', 'M014', ['USO OBLIGATORIO', 'DE CASCO'], sub='Desde la estación del pique')
    explosivos()
    dias()
    corporativo()
    bloqueo()
    evac640()
    huellas()
    spray('spray_g7', 'G7 →', (0.9, 0.55, 0.08))
    spray('spray_pk', 'PK 1+240', (0.85, 0.25, 0.4), 120)
    spray('spray_x', '× 640', (0.85, 0.25, 0.4), 140)
    spray('spray_nopasar', 'NO PASAR', (0.85, 0.12, 0.08), 150)
    spray('spray_ok', 'OK  14/11', (0.9, 0.55, 0.08), 120)
    grieta()
    mano()
    etiquetas()
    print('texturas -640 listas')
