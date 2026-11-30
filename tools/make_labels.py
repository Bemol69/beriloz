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
ctext(d, 62, 'AGUAS VELÚN', F(64, 'Bold', True), WHT)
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

# (23-11) gabinete de red humeda: franja superior (512 x 92) y adhesivo del vidrio (512 x 150)
im, d, xy = cell('red_humeda')
d.rectangle((0, 0, CW, 92), fill=RED)
ctext(d, 4, 'RED HÚMEDA', F(78, 'Bold', True), WHT)
d.rounded_rectangle((4, 104, CW - 4, CH - 4), 10, fill=WHT, outline=RED, width=5)
ctext(d, 112, 'EN CASO DE INCENDIO', F(40, 'Bold', True), RED)
ctext(d, 158, 'ABRA LA PUERTA · DESENROLLE LA MANGUERA', F(25, 'SemiBold', True), BLK)
ctext(d, 192, 'ABRA LA VÁLVULA Y DIRIJA EL CHORRO A LA BASE', F(23, 'SemiBold', True), BLK)
ctext(d, 222, 'GABINETE G-02  ·  25 mm × 30 m', F(20, 'Medium', True), (90, 90, 90, 255))
put(im, xy)

# (23-11) lata de cerveza (marca inventada): envoltura completa de la lata
im, d, xy = cell('lata')
d.rectangle((0, 0, CW, CH), fill=(120, 18, 22, 255))
d.rectangle((0, 18, CW, 30), fill=(200, 160, 70, 255))
d.rectangle((0, CH - 30, CW, CH - 18), fill=(200, 160, 70, 255))
for k in range(2):
    x0 = k * CW // 2
    ctext(d, 52, 'CUMBRE', F(70, 'Bold', True), (236, 214, 150, 255), x0, x0 + CW // 2)
    ctext(d, 128, 'CERVEZA LAGER', F(28, 'SemiBold', True), WHT, x0, x0 + CW // 2)
    ctext(d, 164, '350 cc  ·  4,8 % vol.', F(22, 'Medium', True), (230, 220, 200, 255), x0, x0 + CW // 2)
put(im, xy)

# (23-11) GPS de mano SB-NAV 4: serigrafia del bisel (marca arriba, iconos de las teclas abajo) en negro mate
im, d, xy = cell('gps_bisel')
d.rectangle((0, 0, CW, CH), fill=(22, 23, 24, 255))
d.text((18, 14), 'SB-NAV', font=F(56, 'Bold', True), fill=(178, 212, 224, 255))   # 24-11: sin naranja
d.text((190, 14), '4', font=F(56, 'Bold', True), fill=(230, 230, 226, 255))
d.text((230, 34), 'POSICIONADOR DE INTERIOR · UWB / MESH', font=F(22, 'SemiBold', True), fill=(160, 160, 156, 255))
d.text((18, 96), 'IP68   Ex ia I Ma   −20 … +60 °C', font=F(24, 'Medium', True), fill=(130, 130, 128, 255))
# iconos de las teclas: PAGE, MENU, MARK, QUIT (blanco gastado)
GR = (200, 200, 195, 255)
for k, lab in enumerate(('PAGE', 'MENU', 'MARK', 'QUIT')):
    cx = 64 + k * 128
    d.text((cx - d.textlength(lab, font=F(26, 'Bold', True)) / 2, 200), lab, font=F(26, 'Bold', True), fill=GR)
d.line((18, 170, CW - 18, 170), fill=(70, 70, 70, 255), width=2)
put(im, xy)

# etiqueta de activo en la tapa de la bateria (aluminio impreso, codigo de barras)
im, d, xy = cell('gps_activo')
d.rectangle((0, 0, CW, CH), fill=(196, 198, 196, 255))
d.rectangle((0, 0, CW, 54), fill=(120, 18, 22, 255))
d.text((16, 6), 'BERILIOS-Z  ·  ACTIVO FIJO', font=F(38, 'Bold', True), fill=WHT)
d.text((16, 66), 'N° 0417   GPS-MANO   NIVEL -640', font=F(34, 'Bold', True), fill=BLK)
d.text((16, 110), 'Resp.: JEFE DE TURNO  ·  Cal. 09/2026', font=F(26, 'Medium', True), fill=(50, 50, 50, 255))
rng = np.random.default_rng(417)
x = 16
while x < CW - 20:
    w = int(rng.integers(2, 6))
    d.rectangle((x, 156, x + w, 236), fill=BLK)
    x += w + int(rng.integers(2, 5))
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
    """(23-11) Plano a escala del pasillo real (corridor.gd), orientado como lo ve quien esta parado frente a
    el: el cartel esta en el muro ORIENTE mirando al poniente, asi que arriba del plano es el oriente (el muro
    donde esta el nicho de la subestacion), la izquierda es el norte (sala de control, vestibulo y jaula 1) y
    la derecha el sur (estacion operativa). Antes la subestacion salia abajo y al medio, al reves."""
    W, H = 990, 600
    im = Image.new('RGBA', (W, H), (240, 238, 230, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, W, 70), fill=(30, 30, 30, 255))
    d.text((24, 10), 'PLANO DE EVACUACIÓN', font=F(46, 'Bold', True), fill=AMB)
    d.text((450, 24), 'PASILLO DE ACCESO  ·  NIVEL -2  ·  ESTACIÓN OPERATIVA', font=F(25, 'SemiBold', True), fill=WHT)

    def X(z):                      # z del juego -> pixel horizontal (norte a la izquierda)
        return 112 + (z + 54.0) * 12.8

    def Y(x):                      # x del juego -> pixel vertical (oriente arriba), ancho exagerado x2
        return 300 - (x - 10.3) * 30.0

    G = (60, 60, 60, 255)
    FILL = (226, 223, 214, 255)

    def room(x0, x1, z0, z1, w=5):
        d.rectangle((X(z0), Y(x1), X(z1), Y(x0)), fill=FILL, outline=G, width=w)
    room(8.5, 12.4, -54.0, -43.0)           # vestibulo
    room(7.8, 12.8, -43.0, -36.0)           # sala de control de acceso
    room(8.8, 11.8, -36.0, 2.0, 6)          # pasillo
    room(11.8, 13.7, -27.4, -23.0)          # nicho de la subestacion (muro oriente)
    d.rectangle((X(2.0), Y(14.6), W - 22, Y(6.0)), fill=FILL, outline=G, width=6)    # estacion operativa
    d.rectangle((22, Y(12.0), X(-54.0) - 12, Y(8.6)), fill=FILL, outline=G, width=5)  # jaula 1
    # aberturas (puertas) en los muros: se tapa el trazo con el color del piso
    for zz in (-54.0, -43.0, -36.0, 2.0):
        d.rectangle((X(zz) - 4, Y(10.9), X(zz) + 4, Y(9.7)), fill=FILL)
    d.rectangle((X(-27.4) + 6, Y(11.8) - 4, X(-23.0) - 6, Y(11.8) + 4), fill=FILL)
    for z in range(-33, 0, 6):              # cerchas del pasillo
        d.line((X(z), Y(11.8) + 4, X(z), Y(8.8) - 4), fill=(170, 170, 170, 255), width=2)
    # via de evacuacion: hacia el REFUGIO de la estacion operativa (derecha). Con la emergencia en el nivel -640
    # la cuadrilla se reune en el refugio (18 personas, 36 h), no vuelve a la jaula
    OR = (210, 140, 20, 255)
    y = Y(10.0)
    for xa, xb in ((X(-53), X(-45)), (X(-42), X(-38)), (X(-35), X(-27)), (X(-24), X(-15)), (X(-13), X(-4))):
        d.line((xa, y, xb - 24, y), fill=OR, width=10)
        d.polygon([(xb, y), (xb - 28, y - 17), (xb - 28, y + 17)], fill=OR)
    d.line((X(-1), y, X(2.0) - 10, y), fill=OR, width=10)
    d.polygon([(X(2.0) + 18, y), (X(2.0) - 10, y - 17), (X(2.0) - 10, y + 17)], fill=OR)

    def lbl(x, yy, s, size=22, col=(40, 40, 40, 255)):
        for k, ln in enumerate(s.split('\n')):
            w = d.textlength(ln, font=F(size, 'Bold', True))
            d.text((x - w / 2, yy + k * (size + 2)), ln, font=F(size, 'Bold', True), fill=col)
    lbl(61, Y(12.0) - 30, 'JAULA 1')
    lbl((X(-54) + X(-43)) / 2, Y(12.4) - 30, 'VESTÍBULO')
    lbl((X(-43) + X(-36)) / 2, Y(12.8) - 52, 'CONTROL\nACCESO')
    lbl((X(-27.4) + X(-23.0)) / 2, Y(13.7) - 52, 'SUBEST.\nS-2')
    lbl((X(2.0) + W - 22) / 2, Y(10.3) - 40, 'ESTACIÓN\nOPERATIVA', 24)
    lbl((X(2.0) + W - 22) / 2, Y(10.3) + 22, '(REFUGIO)', 20, (90, 90, 90, 255))
    # equipos de emergencia en el muro poniente (abajo) con su simbolo
    def icon(z, kind):
        cx, cy = X(z), Y(8.8) + 20
        if kind == 'T':
            d.rectangle((cx - 13, cy - 13, cx + 13, cy + 13), fill=(220, 160, 20, 255), outline=BLK, width=2)
            lbl(cx, cy - 13, 'T', 20, BLK)
        elif kind == '+':
            d.rectangle((cx - 13, cy - 13, cx + 13, cy + 13), fill=(30, 140, 70, 255))
            d.rectangle((cx - 3, cy - 9, cx + 3, cy + 9), fill=WHT)
            d.rectangle((cx - 9, cy - 3, cx + 9, cy + 3), fill=WHT)
        elif kind == 'RH':
            d.rectangle((cx - 13, cy - 13, cx + 13, cy + 13), fill=RED)
            d.ellipse((cx - 8, cy - 8, cx + 8, cy + 8), outline=WHT, width=3)
        elif kind == 'EX':
            d.rectangle((cx - 13, cy - 13, cx + 13, cy + 13), fill=RED)
            d.rectangle((cx - 4, cy - 9, cx + 4, cy + 9), fill=WHT)
        elif kind == 'AR':
            d.rectangle((cx - 13, cy - 13, cx + 13, cy + 13), fill=BLUE)
            lbl(cx, cy - 12, 'AR', 18, WHT)
    for z, k in ((-31.0, 'AR'), (-27.6, 'T'), (-25.0, '+'), (-22.4, 'RH'), (-19.8, 'EX')):
        icon(z, k)
    lbl((X(-30) + X(-20)) / 2, Y(8.8) + 38, 'ESTACIÓN DE EMERGENCIA', 20)
    # usted esta aqui: el cartel esta en el muro oriente, PK 0+013 (z -10,6)
    ux, uy = X(-10.6), Y(11.8) + 16
    d.ellipse((ux - 18, uy - 18, ux + 18, uy + 18), fill=(200, 30, 20, 255), outline=WHT, width=3)
    d.text((ux - 110, Y(11.8) - 62), 'USTED ESTÁ AQUÍ', font=F(30, 'Bold', True), fill=(200, 30, 20, 255))
    d.line((ux, Y(11.8) - 26, ux, uy - 20), fill=(200, 30, 20, 255), width=3)
    # norte: hacia la izquierda (hacia la jaula)
    nx, ny = 64, 120
    d.polygon([(nx - 34, ny), (nx + 6, ny - 14), (nx + 6, ny + 14)], fill=BLK)
    d.text((nx + 14, ny - 17), 'N', font=F(30, 'Bold', True), fill=BLK)
    # leyenda
    d.rectangle((24, 500, 966, 584), outline=(120, 120, 120, 255), width=2)
    d.line((42, 528, 102, 528), fill=OR, width=10)
    d.text((112, 512), 'VÍA DE EVACUACIÓN', font=F(24, 'SemiBold', True), fill=BLK)
    d.ellipse((330, 516, 354, 540), fill=(200, 30, 20, 255))
    d.text((362, 512), 'POSICIÓN ACTUAL (PK 0+013)', font=F(24, 'SemiBold', True), fill=BLK)
    d.text((660, 512), 'REFUGIO: 18 pers. · 36 h', font=F(24, 'SemiBold', True), fill=BLK)
    d.text((42, 550), 'AR autorrescatadores  ·  T teléfono  ·  + botiquín  ·  rojo con anillo: red húmeda  ·  rojo con barra: extintor', font=F(22, 'Medium', True), fill=(60, 60, 60, 255))
    d.text((800, 512 + 38), '', font=F(20, 'Medium', True), fill=(90, 90, 90, 255))
    im.save(os.path.join(OUT, 'poster_evacuacion.png'))


evac_plan()
print('plano listo')


# ---- (23-11) stand de prevencion de riesgos (reemplaza el tablero de fichas): panel laminado 900 x 1200
def stand_panel():
    W, H = 900, 1200
    im = Image.new('RGBA', (W, H), (238, 236, 228, 255))
    d = ImageDraw.Draw(im)
    GRN = (24, 110, 60, 255)
    d.rectangle((0, 0, W, 150), fill=GRN)
    d.text((34, 14), 'PUNTO DE SEGURIDAD', font=F(70, 'Bold', True), fill=WHT)
    d.text((36, 98), 'PREVENCIÓN DE RIESGOS  ·  NIVEL -2  ·  MINA SANTA BÁRBARA', font=F(28, 'SemiBold', True), fill=(210, 235, 215, 255))
    # contador de dias sin accidentes: reiniciado hoy
    d.rectangle((W - 250, 168, W - 30, 300), fill=(30, 30, 30, 255))
    ctext_w2 = lambda y, s, f, col, x0, x1: d.text((x0 + (x1 - x0 - d.textlength(s, font=f)) / 2, y), s, font=f, fill=col)
    ctext_w2(174, 'DÍAS SIN ACCIDENTES', F(24, 'Bold', True), AMB, W - 250, W - 30)
    ctext_w2(202, '0', F(84, 'Bold', True), (230, 60, 40, 255), W - 250, W - 30)
    d.text((34, 176), 'Récord de la faena: 412 días', font=F(30, 'SemiBold', True), fill=BLK)
    d.text((34, 216), 'Su seguridad depende de lo que haga en los próximos 5 minutos.', font=F(26, 'Medium', True), fill=(70, 70, 70, 255))
    blocks = [
        ('1  ANTES DE INGRESAR', ['Autorrescatador al cinturón, lámpara cargada y detector', 'de gases encendido. Cuelgue su ficha en INTERIOR MINA.']),
        ('2  ATMÓSFERA', ['O2 mínimo 19,5 %. CO: límite permisible 40 ppm (DS 594).', 'Si el detector alarma, retírese a aire fresco y avise.']),
        ('3  FORTIFICACIÓN', ['Nunca transite bajo techo sin fortificar. Acuñe antes de', 'cualquier trabajo en la frente y revise pernos y malla.']),
        ('4  ENERGÍAS PELIGROSAS', ['Bloqueo y etiquetado: candado personal y tarjeta en cada', 'punto de corte. Verifique energía cero antes de intervenir.']),
        ('5  TRONADURA', ['Respete el tiempo de ventilación y la señal de despeje.', 'No ingrese a la frente sin autorización del jefe de turno.']),
        ('6  EN EMERGENCIA', ['Colóquese el autorrescatador, avise por radio canal 4', 'y diríjase al refugio de la estación. No se separe del grupo.']),
    ]
    picts = ['M014', 'M016', 'M008', 'W012', 'W012', 'E004']
    y = 320
    for bi, (title, lines) in enumerate(blocks):
        if bi in (0, 1, 3, 5):
            pg = Image.open(os.path.join(PICT, 'ISO_7010_%s.png' % picts[bi])).convert('RGBA')
            pg.thumbnail((104, 104), Image.LANCZOS)
            im.paste(pg, (W - 150, y + 4), pg)
        d.rectangle((34, y, 44, y + 112), fill=GRN)
        d.text((60, y - 4), title, font=F(36, 'Bold', True), fill=BLK)
        for k, ln in enumerate(lines):
            d.text((60, y + 42 + k * 32), ln, font=F(26, 'Medium', True), fill=(50, 50, 50, 255))
        y += 138
    d.rectangle((0, H - 56, W, H), fill=(30, 30, 30, 255))
    d.text((34, H - 46), 'Reglamento de Seguridad Minera DS 132  ·  Comité Paritario de Higiene y Seguridad', font=F(24, 'SemiBold', True), fill=(220, 220, 210, 255))
    a = np.asarray(im).astype(np.float32)
    rng = np.random.default_rng(31)
    n = Image.fromarray((rng.random((60, 45)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(14))
    n = np.asarray(n).astype(np.float32) / 255.0
    a[..., :3] *= (1 - np.clip((n - 0.55) * 0.22, 0, 0.07))[..., None]
    Image.fromarray(a.astype(np.uint8)).save(os.path.join(OUT, 'poster_stand.png'))


stand_panel()
print('stand listo')
