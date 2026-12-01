"""Hoja de etiquetas impresas para la utileria (Cambios.docx 15-11-2026): autorrescatador, extintor,
telefono, camilla, dispensador, analizador, pila, celda, barra de cereal, botella... Cada etiqueta ocupa
una celda de 512 x 256 en godot/textures/env/labels.png; build_props.py las pega con print_quad usando
las UV de godot/textures/env/labels.json. Fuente: Barlow / Barlow Condensed (SIL OFL, RECURSOS/fuentes).
Uso: python tools/make_labels.py
"""
import json
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = os.path.join(ROOT, 'RECURSOS', 'fuentes')
OUT = os.path.join(ROOT, 'godot', 'textures', 'env')
CW, CH = 512, 256
COLS, ROWS = 4, 8
IMG = Image.new('RGBA', (CW * COLS, CH * ROWS), (0, 0, 0, 0))
UV = {}
slot = [0]


def F(size, w='SemiBold', cond=False):
    fp = os.path.join(FONTS, ('BarlowCondensed-' if cond else 'Barlow-') + w + '.ttf')
    if not os.path.exists(fp):
        fp = os.path.join(FONTS, ('BarlowCondensed-' if cond else 'Barlow-') + 'SemiBold.ttf')
    return ImageFont.truetype(fp, size)


def cell(name):
    i = slot[0]
    slot[0] += 1
    x, y = (i % COLS) * CW, (i // COLS) * CH
    UV[name] = [x / IMG.width, y / IMG.height, (x + CW) / IMG.width, (y + CH) / IMG.height]
    im = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im), (x, y)


def put(im, xy):
    # suciedad leve: manchas y bordes gastados (impreso real en faena)
    a = np.asarray(im).astype(np.float32)
    rng = np.random.default_rng(len(UV) * 7)
    noise = Image.fromarray((rng.random((CH // 8, CW // 8)) * 255).astype(np.uint8)).resize((CW, CH), Image.BICUBIC)
    n = np.asarray(noise.filter(ImageFilter.GaussianBlur(6))).astype(np.float32) / 255.0
    dirt = np.clip((n - 0.55) * 0.35, 0, 0.12)
    a[..., :3] *= (1 - dirt[..., None])
    IMG.paste(Image.fromarray(a.astype(np.uint8)), xy)


def ctext(d, y, s, f, fill, x0=0, x1=CW):
    w = d.textlength(s, font=f)
    d.text((x0 + (x1 - x0 - w) / 2, y), s, font=f, fill=fill)


RED = (176, 32, 24, 255)
BLK = (24, 24, 24, 255)
WHT = (240, 238, 230, 255)
BLUE = (22, 70, 150, 255)
AMB = (232, 168, 20, 255)

# 1 autorrescatador
im, d, xy = cell('rescuer')
d.rounded_rectangle((4, 4, CW - 4, CH - 4), 18, fill=WHT, outline=BLK, width=4)
d.rectangle((4, 4, CW - 4, 64), fill=BLUE)
ctext(d, 10, 'AUTORRESCATADOR', F(44, 'Bold', True), WHT)
d.ellipse((24, 84, 144, 204), fill=BLUE)
ctext(d, 112, 'O₂' if False else 'O2', F(54, 'Bold'), WHT, 24, 144)
d.text((166, 80), 'OXÍGENO QUÍMICO', font=F(36, 'Bold', True), fill=BLK)
d.text((166, 120), 'DURACIÓN 60 MIN', font=F(30, 'SemiBold', True), fill=BLK)
d.text((166, 158), 'ROMPA EL SELLO SOLO EN', font=F(24, 'SemiBold', True), fill=RED)
d.text((166, 186), 'CASO DE EMERGENCIA', font=F(24, 'SemiBold', True), fill=RED)
d.text((24, 216), 'N° SERIE  AR-07-1143   ·   REV. 03/2026', font=F(20, 'Medium'), fill=(90, 90, 90, 255))
put(im, xy)

# 2 extintor
im, d, xy = cell('extinguisher')
d.rectangle((0, 0, CW, CH), fill=WHT)
d.rectangle((0, 0, CW, 70), fill=RED)
ctext(d, 6, 'EXTINTOR', F(60, 'Bold', True), WHT)
ctext(d, 78, 'POLVO QUÍMICO SECO  ·  6 kg', F(34, 'Bold', True), BLK)
for k, (lt, col) in enumerate((('A', (60, 60, 60, 255)), ('B', RED), ('C', BLUE))):
    x = 40 + k * 150
    d.rounded_rectangle((x, 124, x + 120, 200), 10, fill=col)
    ctext(d, 128, lt, F(56, 'Bold'), WHT, x, x + 120)
d.text((40, 210), '1 RETIRE EL SEGURO  2 APUNTE A LA BASE  3 PRESIONE', font=F(21, 'SemiBold', True), fill=BLK)
put(im, xy)

# 3 telefono (placa de la caja)
im, d, xy = cell('phone')
d.rectangle((0, 0, CW, CH), fill=(30, 30, 30, 255))
d.rectangle((8, 8, CW - 8, CH - 8), outline=AMB, width=5)
ctext(d, 22, 'TELÉFONO DE EMERGENCIA', F(46, 'Bold', True), AMB)
ctext(d, 86, 'DESCUELGUE Y PRESIONE EL BOTÓN ROJO', F(28, 'SemiBold', True), WHT)
ctext(d, 126, 'LÍNEA DIRECTA  ·  CONTROL DE FAENA', F(28, 'SemiBold', True), WHT)
ctext(d, 180, 'ANEXO 4410   ·   NIVEL -2', F(32, 'Bold', True), AMB)
put(im, xy)

# 4 camilla
im, d, xy = cell('stretcher')
d.rectangle((0, 0, CW, CH), fill=WHT)
d.rectangle((0, 0, 70, CH), fill=RED)
d.rectangle((24, 100, 46, 156), fill=WHT)
d.rectangle((7, 117, 63, 139), fill=WHT)
d.text((92, 22), 'CAMILLA DE RESCATE', font=F(48, 'Bold', True), fill=BLK)
d.text((92, 86), 'TIPO CANASTILLO  ·  CARGA 270 kg', font=F(30, 'SemiBold', True), fill=BLK)
d.text((92, 130), 'BRIGADA DE RESCATE R-07', font=F(34, 'Bold', True), fill=RED)
d.text((92, 186), 'REVISIÓN MENSUAL: OK  ·  OCT 2026', font=F(24, 'Medium', True), fill=(80, 80, 80, 255))
put(im, xy)

# 5 dispensador (frente)
im, d, xy = cell('dispenser')
d.rectangle((0, 0, CW, CH), fill=(232, 232, 226, 255))
ctext(d, 16, 'AGUA PURIFICADA', F(48, 'Bold', True), BLUE)
d.rounded_rectangle((60, 92, 230, 150), 10, fill=BLUE)
ctext(d, 98, 'FRÍA', F(40, 'Bold', True), WHT, 60, 230)
d.rounded_rectangle((282, 92, 452, 150), 10, fill=RED)
ctext(d, 98, 'CALIENTE', F(40, 'Bold', True), WHT, 282, 452)
ctext(d, 178, 'PRECAUCIÓN: AGUA CALIENTE', F(28, 'SemiBold', True), RED)
put(im, xy)

# 6 bidon (etiqueta envolvente)
im, d, xy = cell('jug')
d.rectangle((0, 40, CW, CH - 40), fill=(28, 80, 160, 230))
ctext(d, 62, 'AGUA PURIFICADA', F(52, 'Bold', True), WHT)
ctext(d, 128, '20 LITROS  ·  RETORNABLE', F(30, 'SemiBold', True), (200, 225, 255, 255))
put(im, xy)

# 7 botella de agua
im, d, xy = cell('bottle')
d.rectangle((0, 30, CW, CH - 30), fill=(30, 90, 175, 255))
d.rectangle((0, 30, CW, 50), fill=WHT)
d.rectangle((0, CH - 50, CW, CH - 30), fill=WHT)
ctext(d, 62, 'CORDILLERA', F(64, 'Bold', True), WHT)
ctext(d, 140, 'AGUA MINERAL SIN GAS  ·  500 ml', F(28, 'SemiBold', True), (210, 230, 255, 255))
put(im, xy)

# 8 barra de cereal (envoltorio)
im, d, xy = cell('cereal')
d.rectangle((0, 0, CW, CH), fill=(170, 40, 30, 255))
for k in range(0, CW, 24):
    d.line((k, 0, k, 10), fill=(140, 30, 24, 255), width=10)
    d.line((k, CH - 10, k, CH), fill=(140, 30, 24, 255), width=10)
d.ellipse((330, 40, 500, 210), fill=(220, 160, 60, 255))
d.ellipse((350, 60, 480, 190), fill=(190, 120, 40, 255))
for k in range(18):
    import math
    a = k * 0.9
    d.ellipse((415 + math.cos(a) * 40 - 8, 125 + math.sin(a) * 40 - 5, 415 + math.cos(a) * 40 + 8, 125 + math.sin(a) * 40 + 5), fill=(240, 205, 130, 255))
d.text((24, 30), 'BARRA DE', font=F(40, 'Bold', True), fill=(255, 225, 150, 255))
d.text((24, 70), 'CEREAL', font=F(76, 'Bold', True), fill=WHT)
d.text((24, 160), 'AVENA Y MIEL  ·  25 g', font=F(28, 'SemiBold', True), fill=(255, 225, 150, 255))
put(im, xy)

# 9 pila
im, d, xy = cell('battery')
d.rectangle((0, 0, CW, CH), fill=(20, 20, 20, 255))
d.rectangle((0, 0, 150, CH), fill=(200, 140, 30, 255))
d.text((176, 40), 'ALCALINA', font=F(58, 'Bold', True), fill=(200, 140, 30, 255))
d.text((176, 110), 'LR20  ·  TIPO D  ·  1,5 V', font=F(34, 'SemiBold', True), fill=WHT)
d.text((176, 170), '+  LARGA DURACIÓN', font=F(28, 'SemiBold', True), fill=(170, 170, 170, 255))
put(im, xy)

# 10 celda de energia
im, d, xy = cell('cell')
d.rectangle((0, 0, CW, CH), fill=(36, 36, 38, 255))
d.rectangle((0, 0, CW, 60), fill=AMB)
ctext(d, 6, 'CELDA DE ENERGÍA', F(44, 'Bold', True), BLK)
ctext(d, 84, 'Li-ion  7,4 V  ·  5200 mAh', F(38, 'SemiBold', True), WHT)
d.polygon([(70, 160), (110, 160), (95, 190), (120, 190), (75, 240), (85, 205), (60, 205)], fill=AMB)
d.text((150, 168), 'NO CORTOCIRCUITAR', font=F(30, 'Bold', True), fill=AMB)
put(im, xy)

# 11 analizador (placa frontal)
im, d, xy = cell('analyzer')
d.rectangle((0, 0, CW, CH), fill=(30, 30, 32, 255))
d.text((20, 14), 'MULTIGAS', font=F(46, 'Bold', True), fill=AMB)
d.text((240, 26), 'MX-4  ·  O2 CO CH4 H2S', font=F(26, 'SemiBold', True), fill=(200, 200, 200, 255))
for k, s in enumerate(('ENCENDER', 'MODO', 'ALARMA')):
    x = 30 + k * 160
    d.rounded_rectangle((x, 150, x + 130, 230), 14, fill=(55, 55, 58, 255), outline=(90, 90, 95, 255), width=3)
    ctext(d, 176, s, F(26, 'Bold', True), WHT, x, x + 130)
d.text((20, 90), 'BRIGADA R-07  ·  CALIBRADO 11/2026', font=F(24, 'Medium', True), fill=(150, 150, 150, 255))
put(im, xy)

# 12 GPS minero
im, d, xy = cell('gps')
d.rectangle((0, 0, CW, CH), fill=(30, 30, 32, 255))
d.text((20, 20), 'POSICIONADOR DE INTERIOR', font=F(38, 'Bold', True), fill=(90, 200, 220, 255))
d.text((20, 80), 'MINE-NAV 3  ·  RED UWB', font=F(30, 'SemiBold', True), fill=WHT)
put(im, xy)

# 13 cinta aislante (rotulo del rollo)
im, d, xy = cell('tape')
d.rectangle((0, 0, CW, CH), fill=(18, 18, 20, 255))
ctext(d, 60, 'CINTA AISLANTE', F(52, 'Bold', True), WHT)
ctext(d, 140, 'PVC  ·  19 mm x 20 m  ·  600 V', F(30, 'SemiBold', True), (180, 180, 180, 255))
put(im, xy)

# 14 fusible
im, d, xy = cell('fuse')
d.rectangle((0, 0, CW, CH), fill=(236, 232, 220, 255))
ctext(d, 50, 'NH 00  ·  63 A', F(70, 'Bold', True), BLK)
ctext(d, 150, 'gG  ·  500 V AC', F(40, 'SemiBold', True), (80, 80, 80, 255))
put(im, xy)

# 15 bengala
im, d, xy = cell('flare')
d.rectangle((0, 0, CW, CH), fill=(200, 50, 25, 255))
ctext(d, 40, 'BENGALA DE EMERGENCIA', F(46, 'Bold', True), WHT)
ctext(d, 120, 'ENCENDER LEJOS DEL CUERPO', F(30, 'SemiBold', True), (255, 220, 200, 255))
put(im, xy)

# 16 dinamita (papel del cartucho)
im, d, xy = cell('dynamite')
d.rectangle((0, 0, CW, CH), fill=(196, 64, 40, 255))
ctext(d, 30, 'EXPLOSIVO', F(64, 'Bold', True), (250, 230, 200, 255))
ctext(d, 120, 'DINAMITA GELATINOSA 60%', F(32, 'SemiBold', True), (250, 230, 200, 255))
ctext(d, 170, 'CLASE 1.1D', F(34, 'Bold', True), BLK)
put(im, xy)

# 17 aviso puerta (adhesivo)
im, d, xy = cell('door_sticker')
d.rectangle((0, 0, CW, CH), fill=WHT)
d.rectangle((0, 0, CW, 70), fill=BLUE)
ctext(d, 8, 'SALA DE CONTROL DE ACCESO', F(44, 'Bold', True), WHT)
ctext(d, 96, 'SOLO PERSONAL AUTORIZADO', F(40, 'Bold', True), BLK)
ctext(d, 160, 'MANTENGA LA PUERTA CERRADA', F(32, 'SemiBold', True), RED)
put(im, xy)

# 18 refrigerador (adhesivo del turno)
im, d, xy = cell('fridge_note')
d.rectangle((0, 0, CW, CH), fill=(245, 225, 120, 255))
d.text((26, 24), 'TURNO C:', font=F(52, 'Bold', True), fill=BLK)
d.text((26, 92), 'rotular las viandas', font=F(40, 'Medium'), fill=(40, 40, 40, 255))
d.text((26, 150), 'con nombre y fecha!!', font=F(40, 'Medium'), fill=(40, 40, 40, 255))
put(im, xy)

# 19 mechero
im, d, xy = cell('lighter')
d.rectangle((0, 0, CW, CH), fill=(150, 150, 152, 255))
ctext(d, 80, 'SANTA BÁRBARA', F(56, 'Bold', True), (40, 40, 40, 255))
put(im, xy)

# 20 tablero electrico (unifilar)
im, d, xy = cell('panel_plate')
d.rectangle((0, 0, CW, CH), fill=(236, 232, 220, 255))
d.rectangle((0, 0, CW, 60), fill=(30, 30, 30, 255))
ctext(d, 8, 'TABLERO S-2  ·  380 V', F(42, 'Bold', True), AMB)
for k in range(6):
    x = 40 + k * 76
    d.line((x, 90, x, 200), fill=BLK, width=4)
    d.rectangle((x - 14, 120, x + 14, 150), outline=BLK, width=4)
    d.text((x - 16, 205), 'C%d' % (k + 1), font=F(26, 'SemiBold', True), fill=BLK)
d.line((40, 90, 420, 90), fill=BLK, width=5)
put(im, xy)

IMG.save(os.path.join(OUT, 'labels.png'))
json.dump(UV, open(os.path.join(OUT, 'labels.json'), 'w'), indent=1)
print('etiquetas', len(UV), list(UV))


# ---- carteles de EPP con pictogramas ISO 7010 (Wikimedia Commons, dominio publico): 600 x 800 cada uno
PICT = os.path.join(ROOT, 'RECURSOS', 'pictogramas_iso7010')


def poster(name, code, lines, band=BLUE, sub=''):
    im = Image.new('RGBA', (600, 800), (238, 236, 228, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((14, 14, 586, 786), outline=(30, 30, 30, 255), width=4)
    pg = Image.open(os.path.join(PICT, 'ISO_7010_%s.png' % code)).convert('RGBA')
    pg.thumbnail((400, 400), Image.LANCZOS)
    im.paste(pg, ((600 - pg.width) // 2, 60), pg)
    top = 60 + pg.height + 40
    d.rectangle((14, top, 586, top + 64 * len(lines) + 40), fill=band)
    for k, ln in enumerate(lines):
        ctext_w(d, top + 18 + k * 64, ln, F(56, 'Bold', True), WHT, 600)
    if sub:
        ctext_w(d, top + 64 * len(lines) + 60, sub, F(30, 'SemiBold', True), (40, 40, 40, 255), 600)
    ctext_w(d, 735, 'BERILIOS-Z  ·  MINA SANTA BÁRBARA  ·  PREVENCIÓN DE RIESGOS', F(22, 'SemiBold', True), (90, 90, 90, 255), 600)
    a = np.asarray(im).astype(np.float32)
    rng = np.random.default_rng(hash(name) % 1000)
    n = Image.fromarray((rng.random((100, 75)) * 255).astype(np.uint8)).resize((600, 800), Image.BICUBIC).filter(ImageFilter.GaussianBlur(10))
    n = np.asarray(n).astype(np.float32) / 255.0
    a[..., :3] *= (1 - np.clip((n - 0.5) * 0.45, 0, 0.16))[..., None]
    Image.fromarray(a.astype(np.uint8)).save(os.path.join(OUT, name + '.png'))


def ctext_w(d, y, s, f, fill, W):
    w = d.textlength(s, font=f)
    d.text(((W - w) / 2, y), s, font=f, fill=fill)


poster('poster_casco', 'M014', ['USO OBLIGATORIO', 'DE CASCO'], sub='En toda la faena subterránea')
poster('poster_botas', 'M008', ['USO OBLIGATORIO', 'DE CALZADO'], sub='Botas de seguridad con puntera y guantes')
poster('poster_auditivo', 'M003', ['USO OBLIGATORIO', 'DE PROTECTOR'], sub='Zona de ruido sobre 85 dB(A)')
poster('poster_mascarilla', 'M016', ['USO OBLIGATORIO', 'DE RESPIRADOR'], sub='Polvo en suspensión: sílice')
poster('poster_electrico', 'W012', ['PELIGRO', 'ALTA TENSIÓN'], band=(30, 30, 30, 255), sub='6,6 kV  ·  Solo personal autorizado')
print('carteles listos')


# ---- plano de evacuacion del pasillo de acceso (990 x 600)
def evac_plan():
    im = Image.new('RGBA', (990, 600), (240, 238, 230, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 990, 70), fill=(30, 30, 30, 255))
    d.text((24, 10), 'PLANO DE EVACUACIÓN', font=F(46, 'Bold', True), fill=AMB)
    d.text((470, 22), 'PASILLO DE ACCESO  ·  NIVEL -2  ·  ESTACIÓN OPERATIVA', font=F(28, 'SemiBold', True), fill=WHT)
    # planta: sala de control (izq), pasillo largo, nicho de subestacion, estacion (der)
    G = (60, 60, 60, 255)
    d.rectangle((40, 190, 190, 380), outline=G, width=6)                     # sala de control de acceso
    d.rectangle((190, 250, 820, 330), outline=G, width=6)                    # pasillo
    d.rectangle((470, 330, 560, 400), outline=G, width=5)                    # subestacion
    d.rectangle((820, 150, 960, 430), outline=G, width=6)                    # estacion operativa
    d.rectangle((40, 400, 190, 470), outline=G, width=5)                     # jaula 1
    for x in range(250, 800, 75):                                             # cerchas
        d.line((x, 250, x, 330), fill=(150, 150, 150, 255), width=2)
    for k, (x0, x1) in enumerate(((210, 330), (360, 480), (600, 720))):     # flechas de la via de evacuacion
        y = 290
        d.line((x1, y, x0 + 20, y), fill=(210, 140, 20, 255), width=10)
        d.polygon([(x0, y), (x0 + 30, y - 18), (x0 + 30, y + 18)], fill=(210, 140, 20, 255))
    d.line((115, 380, 115, 400), fill=(210, 140, 20, 255), width=10)
    d.polygon([(115, 410), (97, 384), (133, 384)], fill=(210, 140, 20, 255))
    d.ellipse((622, 272, 658, 308), fill=(200, 30, 20, 255), outline=WHT, width=3)
    d.text((600, 200), 'USTED ESTÁ AQUÍ', font=F(30, 'Bold', True), fill=(200, 30, 20, 255))
    for (x, y, s) in ((115, 280, 'CONTROL\nACCESO'), (515, 410, 'SUBEST.\nS-2'), (890, 280, 'ESTACIÓN\nREFUGIO'), (115, 430, 'JAULA 1')):
        for k, ln in enumerate(s.split('\n')):
            w = d.textlength(ln, font=F(24, 'Bold', True))
            d.text((x - w / 2, y - 14 + k * 26), ln, font=F(24, 'Bold', True), fill=(40, 40, 40, 255))
    # leyenda
    d.rectangle((40, 500, 950, 580), outline=(120, 120, 120, 255), width=2)
    d.line((60, 540, 120, 540), fill=(210, 140, 20, 255), width=10)
    d.text((134, 524), 'VÍA DE EVACUACIÓN', font=F(26, 'SemiBold', True), fill=BLK)
    d.ellipse((380, 526, 408, 554), fill=(200, 30, 20, 255))
    d.text((420, 524), 'POSICIÓN ACTUAL (PK 0+035)', font=F(26, 'SemiBold', True), fill=BLK)
    d.text((740, 524), 'REFUGIO: 18 pers. · 36 h', font=F(26, 'SemiBold', True), fill=BLK)
    im.save(os.path.join(OUT, 'poster_evacuacion.png'))


evac_plan()
print('plano listo')
