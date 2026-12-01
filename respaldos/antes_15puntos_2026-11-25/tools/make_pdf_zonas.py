"""PDF con capturas de todas las zonas del juego (renders/BERILOZ_zonas.pdf).
Usa solo capturas recientes (las que sacan las pruebas automaticas: --mina640, --pasillo, --zona2, --viaje...)."""
import os
import sys
import time
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')
FB = os.path.join(ROOT, 'RECURSOS', 'fuentes', 'BarlowCondensed-Bold.ttf')
MAX_AGE_H = float(sys.argv[1]) if len(sys.argv) > 1 else 6.0

SECTIONS = [
    ('Menú', [('menu_tablero', 'Menú principal'), ('menu_ajustes', 'Ajustes')]),
    ('Estación de arriba y pasillo de acceso', [
        ('pas_inicio', 'Inicio del pasillo'), ('pas_primer_tramo', 'Primer tramo'), ('pas_guardia', 'Guardia S-1'),
        ('pas_teclado', 'Panel de acceso'), ('pas_puerta_abierta', 'Puerta abierta'), ('pas_sala', 'Sala de la estación'),
        ('pas_agachado', 'Paso agachado'), ('pas_lampara_sur', 'Tramo sur'), 
        ('pique', 'Sala del pique: la jaula 1 espera')]),
    ('Bajada en la jaula', [
        ('viaje_0_arriba', 'La jaula espera abierta'), ('viaje_1_timbre', 'Adentro, después del timbre'),
        ('viaje_2_reja', 'Baja la reja de la estación'), ('viaje_3_puerta', 'Se cierra la puerta de tijera'),
        ('viaje_4_bajando', 'Bajando por el pique'), ('viaje_5_llegando', 'Llegando al -640'),
        ('viaje_6_abierta', 'Se da vuelta hacia la salida'), ('viaje_7_sale', 'Estación del -640')]),
    ('Nivel -640: estación y galerías', [
        ('m_llegada', 'Llegada, sin energía'), ('m_jaula', 'Pique y jaula 1'), ('jaula_lado', 'Pique: collar, guías y barandas'),
        ('jaula_arriba', 'Mirando hacia arriba por el pique'), ('m_senalero', 'Puesto del señalero'), ('m_estacion_e', 'Estación, lado este'),
        ('m_galeria_n_luz', 'Galería con energía'), ('m_cruce_luz', 'Cruce 4'), ('m_tubos_2', 'Cañerías por la galería')]),
    ('Nivel -640: salas', [
        ('m_taller_luz', 'Taller de mantención'), ('m_scoop', 'Scoop'), ('m_taller_banco', 'Banco del taller'),
        ('m_comedor', 'Comedor'), ('m_gruta', 'Gruta de Santa Bárbara'), ('m_refugio', 'Cámara refugio'),
        ('m_subest', 'Subestación'), ('m_vent_luz', 'Ventilador principal'), ('m_sumidero', 'Sumidero'),
        ('m_geologia', 'Container de geología'), ('m_geo_mesa', 'Mesa de geología'), ('m_polvorin', 'Polvorín'),
        ('m_g7_puerta', 'Puerta de la galería 7'), ('m_g7_abierta', 'Galería 7 abierta')]),
    ('Caverna, frente y grieta', [
        ('m_caverna', 'Entrada a la caverna'), ('m_caverna_agua', 'Caverna con agua'), ('m_laguna', 'Laguna y estalactitas'),
        ('m_barro', 'Barro'), ('m_frente', 'Frente de la galería 7'), ('m_perfo', 'PERFO-2 bajo el planchón'),
        ('m_tapon', 'Tapón de rocas'), ('m_grieta_boca', 'Boca de la grieta'), ('m_grieta', 'La grieta'),
        ('m_grieta_honda', 'Grieta adentro'), ('m_camara', 'Cámara del fondo')]),
    ('Zona 2 (mapa de prueba del monstruo)', [
        ('z2_llegada', 'Llegada'), ('z2_caverna', 'Caverna'), ('z2_gran_caverna', 'Gran caverna'),
        ('z2_sala_maquinas', 'Sala de máquinas'), ('z2_pique_tapado', 'Pique tapado'), ('z2_monstruo', 'Beriloz'),
        ('z2_salida', 'Salida')]),
    ('Interfaz', [
        ('ui_mochila_1', 'Mochila: provisiones'), ('ui_mochila_2', 'Mochila: herramientas'), ('ui_mochila_3', 'Mochila: objetos clave'),
        ('ui_nota_0', 'Registro impreso'), ('ui_nota_2', 'Nota de papel'), ('ui_rotulo_r_topo', 'Rótulo de TOPO-3')]),
]

PW, PH = 1754, 1240                 # A4 horizontal a 150 ppp
M = 60
COLS, ROWS = 2, 2
GAP = 30
TOP = 150
CAP = 44
cw = (PW - 2 * M - GAP) // COLS
ch_img = int(cw * 9 / 16)
ft = ImageFont.truetype(FB, 64)
fc = ImageFont.truetype(FB, 32)
fs = ImageFont.truetype(FB, 24)
now = time.time()
pages = []


def fresh(n):
    p = os.path.join(R, 'juego_%s.png' % n)
    if not os.path.exists(p):
        return None
    if now - os.path.getmtime(p) > MAX_AGE_H * 3600:
        return None
    return p


# portada
pg = Image.new('RGB', (PW, PH), (14, 13, 12))
d = ImageDraw.Draw(pg)
d.text((M, PH // 2 - 120), 'BERILOZ', font=ImageFont.truetype(FB, 160), fill=(236, 228, 214))
d.text((M + 6, PH // 2 + 70), 'Capturas de todas las zonas · ' + time.strftime('%d-%m-%Y'), font=fc, fill=(201, 155, 80))
pages.append(pg)
skipped = []
for title, shots in SECTIONS:
    items = []
    for n, lab in shots:
        p = fresh(n)
        if p:
            items.append((p, lab))
        else:
            skipped.append(n)
    per = COLS * ROWS
    for k in range(0, len(items), per):
        pg = Image.new('RGB', (PW, PH), (14, 13, 12))
        d = ImageDraw.Draw(pg)
        d.text((M, 50), title + ('' if k == 0 else ' (cont.)'), font=ft, fill=(236, 228, 214))
        d.rectangle((M, 128, M + 120, 132), fill=(201, 155, 80))
        for i, (p, lab) in enumerate(items[k:k + per]):
            x = M + (i % COLS) * (cw + GAP)
            y = TOP + (i // COLS) * (ch_img + CAP + GAP)
            im = Image.open(p).convert('RGB').resize((cw, ch_img), Image.LANCZOS)
            pg.paste(im, (x, y))
            d.text((x, y + ch_img + 6), lab, font=fc, fill=(220, 212, 198))
        d.text((PW - M - 60, PH - 50), str(len(pages)), font=fs, fill=(120, 115, 108))
        pages.append(pg)
out = os.path.join(R, 'BERILOZ_zonas.pdf')
pages[0].save(out, save_all=True, append_images=pages[1:], resolution=150)
print(out, 'paginas=%d' % len(pages), 'faltan=', skipped)
