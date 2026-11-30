"""Texturas del documento "Cambios y Mejoras" (16-11-2026):
- godot/textures/env/pizarra_turno.png: lo escrito y dibujado con plumon en la pizarra de turno del pasillo
  (notas del turno C, un perrito, un gatito, un corazon y dos mensajes de la cuadrilla). Fondo transparente.
- con el argumento 'foto': toma renders/foto_turno_raw.png (render de Blender, tools/make_foto_turno.py) y la
  deja como foto impresa en blanco y negro -> godot/textures/env/foto_turno.png
Fuentes: Caveat y Reenie Beanie (SIL OFL), en godot/fonts.
"""
import math
import os
import random
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV = os.path.join(ROOT, 'godot', 'textures', 'env')
FD = os.path.join(ROOT, 'godot', 'fonts')
S = 2                                   # supermuestreo
W, H = 1360 * S, 860 * S

BLUE = (20, 36, 110, 255)
RED = (170, 24, 28, 255)
GREEN = (16, 92, 52, 255)
BLACK = (20, 20, 24, 255)
rnd = random.Random(7)


def font(name, size):
    return ImageFont.truetype(os.path.join(FD, name), size * S)


def stroke(d, pts, col, w=10):
    """Trazo de plumon: polilinea con puntas redondas y un temblor chico de la mano."""
    pts = [(x * S + rnd.uniform(-1.2, 1.2) * S, y * S + rnd.uniform(-1.2, 1.2) * S) for x, y in pts]
    d.line(pts, fill=col, width=w * S, joint='curve')
    r = w * S / 2
    for x, y in (pts[0], pts[-1]):
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)


def arc_pts(cx, cy, rx, ry, a0, a1, n=24):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def text(d, xy, s, f, col, rot=0.0, img=None):
    if rot == 0.0:
        d.text((xy[0] * S, xy[1] * S), s, font=f, fill=col, stroke_width=S + 1, stroke_fill=col)
        return
    bb = d.textbbox((0, 0), s, font=f)
    tmp = Image.new('RGBA', (bb[2] + 40, bb[3] + 40), (0, 0, 0, 0))
    ImageDraw.Draw(tmp).text((20, 20), s, font=f, fill=col, stroke_width=S + 1, stroke_fill=col)
    tmp = tmp.rotate(rot, expand=True, resample=Image.BICUBIC)
    img.alpha_composite(tmp, (int(xy[0] * S), int(xy[1] * S)))


def perrito(d, ox, oy, col):
    # cabeza, orejas caidas, hocico, cuerpo sentado, cola parada
    stroke(d, arc_pts(ox, oy, 46, 42, 0, 360), col)
    stroke(d, [(ox - 40, oy - 22), (ox - 66, oy - 8), (ox - 70, oy + 34), (ox - 50, oy + 44), (ox - 42, oy + 12)], col)
    stroke(d, [(ox + 40, oy - 22), (ox + 66, oy - 8), (ox + 70, oy + 34), (ox + 50, oy + 44), (ox + 42, oy + 12)], col)
    stroke(d, arc_pts(ox - 16, oy - 8, 4, 5, 0, 360, 8), col, 6)
    stroke(d, arc_pts(ox + 16, oy - 8, 4, 5, 0, 360, 8), col, 6)
    stroke(d, arc_pts(ox, oy + 12, 8, 6, 0, 360, 10), col, 7)
    stroke(d, [(ox, oy + 18), (ox, oy + 26)], col, 5)
    stroke(d, arc_pts(ox - 9, oy + 24, 9, 8, 0, 180, 8), col, 5)
    stroke(d, arc_pts(ox + 9, oy + 24, 9, 8, 0, 180, 8), col, 5)
    stroke(d, [(ox + 2, oy + 32), (ox + 4, oy + 44), (ox + 12, oy + 42)], RED, 5)                  # lengua
    stroke(d, [(ox - 30, oy + 36), (ox - 46, oy + 80), (ox - 44, oy + 128), (ox + 44, oy + 128), (ox + 48, oy + 80), (ox + 30, oy + 36)], col)
    stroke(d, [(ox - 18, oy + 80), (ox - 20, oy + 128)], col, 5)
    stroke(d, [(ox + 18, oy + 80), (ox + 20, oy + 128)], col, 5)
    stroke(d, [(ox + 46, oy + 110), (ox + 74, oy + 92), (ox + 86, oy + 62), (ox + 78, oy + 50)], col)
    for a in (-30, 0, 30):                                                                           # la cola se mueve
        stroke(d, [(ox + 98 + a * 0.1, oy + 46 + a * 0.5), (ox + 110 + a * 0.1, oy + 40 + a * 0.6)], col, 4)


def gatito(d, ox, oy, col):
    stroke(d, arc_pts(ox, oy, 44, 38, 0, 360), col)
    stroke(d, [(ox - 38, oy - 20), (ox - 40, oy - 62), (ox - 12, oy - 36)], col)
    stroke(d, [(ox + 38, oy - 20), (ox + 40, oy - 62), (ox + 12, oy - 36)], col)
    stroke(d, arc_pts(ox - 16, oy - 6, 6, 3, 180, 360, 8), col, 5)                                   # ojos cerrados, contento
    stroke(d, arc_pts(ox + 16, oy - 6, 6, 3, 180, 360, 8), col, 5)
    stroke(d, [(ox - 4, oy + 6), (ox + 4, oy + 6), (ox, oy + 11), (ox - 4, oy + 6)], RED, 4)
    stroke(d, arc_pts(ox - 7, oy + 14, 7, 6, 0, 180, 8), col, 4)
    stroke(d, arc_pts(ox + 7, oy + 14, 7, 6, 0, 180, 8), col, 4)
    for s in (-1, 1):
        for dy in (-6, 2, 10):
            stroke(d, [(ox + s * 22, oy + 8 + dy * 0.3), (ox + s * 62, oy + 4 + dy)], col, 3)
    stroke(d, [(ox - 26, oy + 32), (ox - 36, oy + 84), (ox - 30, oy + 116), (ox + 30, oy + 116), (ox + 36, oy + 84), (ox + 26, oy + 32)], col)
    stroke(d, [(ox + 32, oy + 104), (ox + 62, oy + 100), (ox + 76, oy + 76), (ox + 66, oy + 54), (ox + 78, oy + 40)], col)


def corazon(d, ox, oy, k, col):
    pts = []
    for i in range(41):
        t = math.pi * 2 * i / 40
        pts.append((ox + 16 * math.sin(t) ** 3 * k, oy - (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * k))
    stroke(d, pts, col, 8)


def pizarra():
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # borrones viejos (plumon mal borrado)
    sm = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ds = ImageDraw.Draw(sm)
    for k in range(9):
        x, y = rnd.randint(60, 1250) * S, rnd.randint(60, 760) * S
        ds.ellipse((x - 150 * S, y - 40 * S, x + 150 * S, y + 40 * S), fill=(70, 80, 110, 16))
    img.alpha_composite(sm.filter(ImageFilter.GaussianBlur(26 * S)))
    f_t = font('Caveat.ttf', 58)
    f_n = font('Caveat.ttf', 46)
    f_big = font('Caveat.ttf', 92)
    f_r = font('ReenieBeanie.ttf', 56)
    # notas del turno (azul, arriba a la izquierda)
    text(d, (46, 26), 'TURNO C  ·  -640  ·  G7', f_t, BLUE)
    stroke(d, [(48, 98), (470, 94)], BLUE, 5)
    for i, ln in enumerate(['- Tronadura 03:10', '- Sondaje G7-13: ¿hueco?', '- PERFO-2 baja c/ cuadrilla', '- Guardar el pan (Galen)']):
        text(d, (58, 112 + i * 54), ln, f_n, BLUE)
    text(d, (120, 340), '«el eco suena raro»', f_r, BLACK, 3.0, img)
    # mensaje grande al jefe (rojo, arriba a la derecha), con sus flechas
    text(d, (590, 20), 'JEFE SUBANOS', f_big, RED, 2.0, img)
    text(d, (640, 110), 'EL SUELDOOOO', f_big, RED, 2.0, img)
    stroke(d, [(660, 226), (1240, 204)], RED, 8)
    stroke(d, [(668, 244), (1230, 224)], RED, 6)
    for x in (1270, 1296, 1322):
        stroke(d, [(x, 110), (x - 4, 176)], RED, 9)
        stroke(d, [(x - 5, 196), (x - 5, 200)], RED, 10)
    # dibujos
    perrito(d, 250, 520, BLACK)
    text(d, (176, 668), 'el Cobre', f_r, BLACK, 0.0)
    gatito(d, 560, 548, BLUE)
    text(d, (500, 682), 'la Pirita', f_r, BLUE, 0.0)
    corazon(d, 410, 470, 2.6, RED)
    corazon(d, 716, 430, 1.3, RED)
    # la oferta de las cervezas (verde, abajo a la derecha)
    f_g = font('Caveat.ttf', 50)
    for i, ln in enumerate(['si el jefe trae unas cervezas frías', 'yo me encargo de limpiar a MULA-7']):
        text(d, (720, 500 + i * 62), ln, f_g, GREEN, 1.5, img)
    stroke(d, [(1000, 664), (1290, 654)], GREEN, 5)
    text(d, (1010, 674), '(va en serio)', f_r, GREEN, 0.0)
    img = img.resize((W // S, H // S), Image.LANCZOS)
    img.save(os.path.join(ENV, 'pizarra_turno.png'))
    print('pizarra_turno.png', img.size)


def foto():
    src = os.path.join(ROOT, 'renders', 'foto_turno_raw.png')
    im = Image.open(src).convert('RGB')
    g = ImageOps.grayscale(im)
    g = ImageOps.autocontrast(g, cutoff=1)
    g = ImageEnhance.Contrast(g).enhance(1.18)
    w, h = g.size
    # grano de pelicula y esquinas mas oscuras, como copia de laboratorio
    noise = Image.effect_noise((w, h), 22).filter(ImageFilter.GaussianBlur(0.6))
    g = Image.blend(g, noise, 0.1)
    vig = Image.new('L', (w, h), 0)
    dv = ImageDraw.Draw(vig)
    dv.ellipse((-w * 0.15, -h * 0.15, w * 1.15, h * 1.15), fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(w * 0.12))
    g = Image.composite(g, ImageEnhance.Brightness(g).enhance(0.55), vig)
    g = g.filter(ImageFilter.GaussianBlur(0.5))
    # papel fotografico: borde blanco y leyenda a mano
    bw, bb = int(w * 0.045), int(h * 0.16)
    out = Image.new('RGB', (w + 2 * bw, h + bw + bb), (232, 228, 218))
    out.paste(Image.merge('RGB', (g, g, g)), (bw, bw))
    d = ImageDraw.Draw(out)
    f = ImageFont.truetype(os.path.join(FD, 'Caveat.ttf'), int(bb * 0.52))
    d.text((bw + 10, h + bw + int(bb * 0.16)), 'Turno C · Santa Bárbara, 4 dic.', font=f, fill=(40, 38, 46))
    out = out.resize((1024, int(1024 * out.size[1] / out.size[0])), Image.LANCZOS)
    out.save(os.path.join(ENV, 'foto_turno.png'))
    print('foto_turno.png', out.size)


if 'foto' in sys.argv:
    foto()
else:
    pizarra()
