"""Planos de la ZONA 1 (estacion operativa nivel -2, sala de control de acceso y vestibulo), 30-11-2026.

Lee el registro "as built" que exporta el juego (godot -- --autotest --obra planos ->
renders/planos/obra_zona1_asbuilt.json): bovedas, tuberias EMT y coraza con su circuito, cajas, enchufes,
tableros y la huella de los muebles. Asi lo dibujado es exactamente lo construido.

Laminas (A3 apaisado, PDF vectorial):
  A-01  Planta de arquitectura y excavacion, estacion operativa (1:50)
  A-02  Planta de arquitectura, sala de control de acceso y vestibulo (1:75)
  A-03  Cortes A-A, B-B y C-C y detalle D-1 de sostenimiento (1:50 / 1:10)
  E-01  Planta electrica, estacion operativa (1:50)
  E-02  Planta electrica, sala de control de acceso y vestibulo (1:75)
  E-03  Diagramas unifilares TD-1 y TD-2 y cuadro de cargas
  E-04  Planta electrica y sostenimiento, pasillo de acceso (1:125)
Salida: BERILOZ_Planos_Zona1.pdf (raiz) y renders/planos/*.png

Uso: python tools/make_planos_zona1.py
"""
import json, math, os
from reportlab.lib.pagesizes import A3, landscape
from reportlab.lib.units import mm
from reportlab.pdfgen import canvas
from reportlab.lib import colors
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = json.load(open(os.path.join(ROOT, 'renders', 'planos', 'obra_zona1_asbuilt.json'), encoding='utf-8'))
OUT = os.path.join(ROOT, 'BERILOZ_Planos_Zona1.pdf')
pdfmetrics.registerFont(TTFont('N', 'C:/Windows/Fonts/ARIALN.TTF'))
pdfmetrics.registerFont(TTFont('NB', 'C:/Windows/Fonts/ARIALNB.TTF'))
PW, PH = landscape(A3)

INK = colors.Color(0.1, 0.1, 0.12)
GREY = colors.Color(0.55, 0.56, 0.58)
LIGHT = colors.Color(0.82, 0.83, 0.85)
CIRC = {'ALIM': colors.Color(0.05, 0.05, 0.05), 'C1': colors.Color(0.1, 0.3, 0.75), 'C2': colors.Color(0.2, 0.6, 0.85),
        'C3': colors.Color(0.8, 0.15, 0.15), 'C4': colors.Color(0.7, 0.2, 0.65), 'C5': colors.Color(0.9, 0.5, 0.05),
        'C6': colors.Color(0.4, 0.4, 0.4), 'R1': colors.Color(0.1, 0.3, 0.75), 'R2': colors.Color(0.8, 0.15, 0.15),
        'R3': colors.Color(0.45, 0.2, 0.7)}


def ccol(c):
    for k in CIRC:
        if c.startswith(k):
            return CIRC[k]
    return INK


# ------------------------------------------------------------------ geometria de la obra (la de base.gd / corridor.gd)
SALA = (2.0, 16.0, 2.0, 12.0)
ROOM = (7.8, 12.8, -43.0, -36.0)
VEST = (8.5, 12.4, -54.0, -43.0)
CORR = (8.8, 11.8, -36.0, 2.0)
EXIT = (13.2, 15.8, 12.0, 15.6)
# muros de la sala: (a, b, tipo) con a/b = (x, z)
SALA_WALLS = [((2, 2), (8.66, 2), 'shot'), ((11.8, 2), (16, 2), 'panel'), ((16, 2), (16, 6.4), 'panel'), ((16, 6.4), (16, 12), 'roca'),
              ((2, 12), (8.2, 12), 'panel'), ((9.8, 12), (13.2, 12), 'shot'), ((15.8, 12), (16, 12), 'shot'),
              ((2, 6.4), (2, 12), 'panel'), ((2, 2), (2, 4.2), 'roca'), ((2, 4.2), (2, 6.4), 'shot')]


class Sheet:
    def __init__(self, c, code, title, scale_txt):
        self.c = c
        self.code = code
        self.title = title
        self.scale_txt = scale_txt

    def frame(self):
        c = self.c
        c.setStrokeColor(INK)
        c.setLineWidth(0.8)
        c.rect(10 * mm, 10 * mm, PW - 20 * mm, PH - 20 * mm)
        c.setLineWidth(0.3)
        c.rect(12 * mm, 12 * mm, PW - 24 * mm, PH - 24 * mm)
        # cajetin
        x0, y0, w, h = PW - 12 * mm - 122 * mm, 12 * mm, 122 * mm, 42 * mm
        c.setLineWidth(0.5)
        c.rect(x0, y0, w, h)
        for yy in (14, 24, 32):
            c.line(x0, y0 + yy * mm, x0 + w, y0 + yy * mm)
        c.line(x0 + 96 * mm, y0, x0 + 96 * mm, y0 + 14 * mm)
        c.setFont('NB', 10)
        c.drawString(x0 + 3 * mm, y0 + 35 * mm, 'BERILIOS-Z S.A.  ·  YACIMIENTO SANTA BÁRBARA')
        c.setFont('N', 7)
        c.drawString(x0 + 3 * mm, y0 + 27 * mm, 'NIVEL -2 · ESTACIÓN OPERATIVA, CONTROL DE ACCESO Y VESTÍBULO')
        c.setFont('NB', 7.5)
        c.drawString(x0 + 3 * mm, y0 + 17.5 * mm, self.title)
        c.setFont('N', 7.5)
        c.setFont('N', 6.5)
        c.drawString(x0 + 3 * mm, y0 + 8 * mm, 'Rework de construcción zona 1 · Rev. B · 30-11-2026 · Medidas en m')
        c.drawString(x0 + 3 * mm, y0 + 3 * mm, 'Dibujó: obra.gd (as built) · Escala ' + self.scale_txt)
        c.setFont('NB', 18)
        c.drawCentredString(x0 + 109 * mm, y0 + 4 * mm, self.code)

    def view(self, ox, oy, scale, x0, z0):
        """origen de la vista en mm de hoja (esquina superior izquierda) y coordenadas de mundo x0,z0"""
        self.ox, self.oy, self.k, self.x0, self.z0 = ox, oy, scale, x0, z0

    def P(self, x, z):
        return self.ox + (x - self.x0) * 1000.0 / self.k * mm, self.oy - (z - self.z0) * 1000.0 / self.k * mm

    def line(self, a, b, w=0.4, col=INK, dash=None):
        c = self.c
        c.setStrokeColor(col)
        c.setLineWidth(w)
        c.setDash(dash or [], 0)
        c.line(*self.P(*a), *self.P(*b))
        c.setDash()

    def poly(self, pts, w=0.4, col=INK, dash=None, fill=None, close=False):
        c = self.c
        p = c.beginPath()
        q = [self.P(*a) for a in pts]
        p.moveTo(*q[0])
        for r in q[1:]:
            p.lineTo(*r)
        if close:
            p.close()
        c.setStrokeColor(col)
        c.setLineWidth(w)
        c.setDash(dash or [], 0)
        if fill is not None:
            c.setFillColor(fill)
            c.drawPath(p, stroke=1, fill=1)
        else:
            c.drawPath(p, stroke=1, fill=0)
        c.setDash()

    def rect(self, x0, z0, x1, z1, w=0.4, col=INK, fill=None, dash=None):
        self.poly([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], w, col, dash, fill, True)

    def text(self, x, z, t, size=7, col=INK, font='N', ang=0, center=True):
        c = self.c
        c.saveState()
        c.setFillColor(col)
        c.setFont(font, size)
        px, py = self.P(x, z)
        c.translate(px, py)
        c.rotate(ang)
        if center:
            c.drawCentredString(0, -size * 0.35, t)
        else:
            c.drawString(0, -size * 0.35, t)
        c.restoreState()

    def dim(self, a, b, off, txt=None, size=6.5):
        """cota entre a y b (x, z), desplazada 'off' metros hacia la izquierda del sentido a->b"""
        ax, az = a
        bx, bz = b
        dx, dz = bx - ax, bz - az
        L = math.hypot(dx, dz)
        nx, nz = dz / L, -dx / L
        A = (ax + nx * off, az + nz * off)
        B = (bx + nx * off, bz + nz * off)
        self.line(a, (A[0] + nx * 0.08, A[1] + nz * 0.08), 0.2, GREY)
        self.line(b, (B[0] + nx * 0.08, B[1] + nz * 0.08), 0.2, GREY)
        self.line(A, B, 0.25, INK)
        for p in (A, B):
            self.line((p[0] - (dx + dz) / L * 0.07, p[1] - (dz - dx) / L * 0.07), (p[0] + (dx + dz) / L * 0.07, p[1] + (dz - dx) / L * 0.07), 0.5, INK)
        ang = -math.degrees(math.atan2(-dz, dx)) if False else math.degrees(math.atan2(-dz, dx))
        if ang > 90 or ang < -90:
            ang += 180
        self.text((A[0] + B[0]) / 2 + nx * 0.12, (A[1] + B[1]) / 2 + nz * 0.12, txt or ('%.2f' % L).replace('.', ','), size, INK, 'N', ang)


def hatch_wall(s, a, b, kind, th=0.3):
    """muro en planta: poche de hormigon/roca hacia afuera de la sala (izquierda de a->b si se recorre con la sala a la derecha)"""
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    L = math.hypot(dx, dz)
    ux, uz = dx / L, dz / L
    # normal hacia afuera: se prueba contra el centro de la sala
    nx, nz = -uz, ux
    pts = [a, b, (bx + nx * th, bz + nz * th), (ax + nx * th, az + nz * th)]
    fill = {'shot': colors.Color(0.72, 0.72, 0.72), 'roca': colors.Color(0.62, 0.58, 0.54), 'panel': colors.Color(0.78, 0.78, 0.78)}[kind]
    s.poly(pts, 0.6, INK, None, fill, True)
    if kind == 'roca':
        k = 0.0
        while k < L:
            p = (ax + ux * k + nx * 0.05, az + uz * k + nz * 0.05)
            s.line(p, (p[0] + nx * 0.2 + ux * 0.1, p[1] + nz * 0.2 + uz * 0.1), 0.2, INK)
            k += 0.25
    if kind == 'panel':
        # revestimiento de chapa trapezoidal (linea quebrada hacia adentro)
        k = 0.0
        pts2 = []
        while k <= L:
            off = -0.04 if int(k / 0.1) % 2 else -0.015
            pts2.append((ax + ux * k + nx * off, az + uz * k + nz * off))
            k += 0.1
        s.poly(pts2, 0.25, INK)


def walls_sala(s):
    # recorrido con la sala a la derecha -> normal izquierda = afuera
    W = [((2, 2), (8.66, 2), 'shot'), ((11.8, 2), (16, 2), 'panel'), ((16, 2), (16, 6.4), 'panel'), ((16, 6.4), (16, 12), 'roca'),
         ((16, 12), (15.8, 12), 'shot'), ((13.2, 12), (9.8, 12), 'shot'), ((8.2, 12), (2, 12), 'panel'),
         ((2, 12), (2, 6.4), 'panel'), ((2, 6.4), (2, 4.2), 'shot'), ((2, 4.2), (2, 2), 'roca')]
    for a, b, k in W:
        hatch_wall(s, a, b, k)
    # boca al pasillo y salida (lineas de dintel discontinuas)
    s.line((8.8, 2.0), (11.8, 2.0), 0.3, GREY, [3, 2])
    s.line((13.2, 12.0), (15.8, 12.0), 0.3, GREY, [3, 2])
    s.line((8.2, 12.0), (9.8, 12.0), 0.3, GREY, [3, 2])
    for x in (8.8, 11.8):
        hatch_wall(s, (x, 2.0), (x, 0.3), 'shot') if x == 8.8 else hatch_wall(s, (x, 0.3), (x, 2.0), 'shot')
    for x, d in ((13.2, 1), (15.8, -1)):
        if d > 0:
            hatch_wall(s, (x, 15.0), (x, 12.0), 'shot')
        else:
            hatch_wall(s, (x, 12.0), (x, 15.0), 'shot')


def furniture(s, box, col=GREY, skip=()):
    for m in DATA['muebles']:
        if m['n'] in skip:
            continue
        x, z = m['x'], m['z']
        if not (box[0] - 0.2 <= x <= box[1] + 0.2 and box[2] - 0.2 <= z <= box[3] + 0.2):
            continue
        a, b = m['min'], m['max']
        if b[0] - a[0] > 4 or b[2] - a[2] > 4:
            continue
        s.rect(a[0], a[2], b[0], b[2], 0.25, col, None)


def vault_contours(s, v, levels):
    """curvas de nivel del cielo (intrados) de una boveda, segun la misma funcion de obra.gd"""
    def h(x, z):
        ax = v['axis']
        s0, s1 = (v['z0'], v['z1']) if ax == 'x' else (v['x0'], v['x1'])
        l0, l1 = (v['x0'], v['x1']) if ax == 'x' else (v['z0'], v['z1'])
        sv, lv = (z, x) if ax == 'x' else (x, z)
        t = max(-1, min(1, (sv - (s0 + s1) / 2) / ((s1 - s0) / 2)))
        f = math.sqrt(max(0, 1 - t * t))
        g = 1.0
        er = 1.4 if ax == 'x' else (0.9 if v['z1'] - v['z0'] < 8 else 0.8)
        ends = (True, True) if v['z1'] - v['z0'] < 8 or ax == 'x' else (False, True)
        if ends[0]:
            u = max(0, min(1, (l0 + er - lv) / er))
            g = min(g, math.sqrt(max(0, 1 - u * u)))
        if ends[1]:
            u = max(0, min(1, (lv - (l1 - er)) / er))
            g = min(g, math.sqrt(max(0, 1 - u * u)))
        return v['hs'] + v['rise'] * f * g
    n = 120
    xs = [v['x0'] + (v['x1'] - v['x0']) * i / n for i in range(n + 1)]
    zs = [v['z0'] + (v['z1'] - v['z0']) * j / n for j in range(n + 1)]
    H = [[h(x, z) for x in xs] for z in zs]
    for L in levels:
        for j in range(n):
            for i in range(n):
                q = [(xs[i], zs[j], H[j][i]), (xs[i + 1], zs[j], H[j][i + 1]), (xs[i + 1], zs[j + 1], H[j + 1][i + 1]), (xs[i], zs[j + 1], H[j + 1][i])]
                pts = []
                for k in range(4):
                    a, b = q[k], q[(k + 1) % 4]
                    if (a[2] - L) * (b[2] - L) < 0:
                        t = (L - a[2]) / (b[2] - a[2])
                        pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
                if len(pts) == 2:
                    s.line(pts[0], pts[1], 0.3, colors.Color(0.35, 0.45, 0.6), [2, 1.5])
    return h


def north(s, x, y):
    c = s.c
    c.setStrokeColor(INK)
    c.setFillColor(INK)
    c.setLineWidth(0.6)
    c.circle(x, y, 7 * mm)
    p = c.beginPath()
    p.moveTo(x, y + 6 * mm)
    p.lineTo(x - 2.5 * mm, y - 4 * mm)
    p.lineTo(x, y - 2 * mm)
    p.close()
    c.drawPath(p, stroke=0, fill=1)
    c.setFont('NB', 9)
    c.drawCentredString(x, y + 8 * mm, 'N')


def label_box(s, x, y, lines, w=95):
    c = s.c
    c.setStrokeColor(INK)
    c.setLineWidth(0.4)
    h = (len(lines) + 1) * 4.2 * mm
    c.rect(x, y - h, w * mm, h)
    c.setFillColor(INK)
    yy = y - 5 * mm
    for i, t in enumerate(lines):
        c.setFont('NB' if i == 0 else 'N', 7.5 if i == 0 else 6.5)
        c.drawString(x + 3 * mm, yy, t)
        yy -= 4.2 * mm


# ------------------------------------------------------------------ A-01 planta sala
def sheet_A01(c):
    s = Sheet(c, 'A-01', 'PLANTA ARQUITECTURA Y EXCAVACIÓN · ESTACIÓN OPERATIVA', '1:60')
    s.frame()
    s.view(22 * mm, PH - 22 * mm, 60, 0.6, -0.4)
    v = [o for o in DATA['obra'] if o['tipo'] == 'boveda' and o['x0'] == 2.0][0]
    vault_contours(s, v, [3.7, 4.0, 4.3, 4.55])
    walls_sala(s)
    furniture(s, SALA, GREY)
    # pernos de la boveda (patron 1,2 x 1,2 desfasado)
    row = 0
    z = 2.35
    while z < 11.8:
        x = 2.5 + (0.6 if row % 2 else 0.0)
        while x < 15.75:
            s.c.setFillColor(colors.Color(0.45, 0.3, 0.2))
            px, py = s.P(x, z)
            s.c.circle(px, py, 0.6, stroke=0, fill=1)
            x += 1.2
        z += 1.2
        row += 1
    # cotas
    s.dim((2, 12.3), (16, 12.3), -0.9)
    s.dim((1.7, 2), (1.7, 12), -0.9)
    s.dim((8.8, 1.8), (11.8, 1.8), 0.4, '3,00 (boca pasillo)')
    s.dim((13.2, 12.3), (15.8, 12.3), -0.45, '2,60 salida')
    s.dim((8.2, 12.3), (9.8, 12.3), -0.45, '1,60')
    for x, z, t in ((4.0, 3.2, 'A · CASILLEROS'), (12.2, 3.3, 'B · COMEDOR'), (4.6, 10.8, 'C · CONTROL'), (12.6, 10.6, 'D · TALLER')):
        s.text(x, z, t, 9, INK, 'NB')
    s.text(10.3, 0.6, 'PASILLO DE ACCESO →', 8, GREY, 'NB')
    s.text(14.5, 13.5, 'A GALERÍAS / PIQUE', 8, GREY, 'NB')
    s.text(9.0, 13.0, 'JAULA 2', 7, GREY, 'NB')
    # linea de corte A-A
    s.line((9.0, 1.2), (9.0, 12.8), 0.6, INK, [6, 2, 1, 2])
    for z in (1.2, 12.8):
        s.text(9.3, z, 'A', 10, INK, 'NB')
    north(s, PW - 28 * mm, 70 * mm)
    label_box(s, PW - 125 * mm, PH - 40 * mm, [
        'NOTAS DE EXCAVACIÓN Y SOSTENIMIENTO',
        'Excavación 14,0 x 10,0 m, hastiales verticales de 3,40 m.',
        'Bóveda: arco rebajado elíptico, flecha 1,25 m (clave a 4,65 m),',
        'tangente al hastial; frontones redondeados con R = 1,40 m.',
        'Shotcrete 75 mm con fibra sobre malla electrosoldada 100x100x4.',
        'Pernos helicoidales Ø22 L = 2,4 m, patrón 1,2 x 1,2 m',
        'desfasado, planchuela abovedada 150x150x6 mm.',
        'Curvas de nivel del intradós cada 0,3 m (línea de trazos).',
        'Revestimiento interior: chapa trapezoidal PV-4 hasta 2,20 m.',
        'Losa de piso: hormigón H-30, 150 mm, pendiente 1 % a rejilla.'], 113)
    c.showPage()


# ------------------------------------------------------------------ planta recepcion + vestibulo (girada: z horizontal)
class SheetRot(Sheet):
    def P(self, x, z):
        # z hacia la derecha, x hacia arriba (el vestibulo a la izquierda, el pasillo a la derecha)
        return self.ox + (z - self.z0) * 1000.0 / self.k * mm, self.oy + (x - self.x0) * 1000.0 / self.k * mm


def walls_rv(s):
    rx0, rx1, rz0, rz1 = ROOM
    vx0, vx1, vz0, vz1 = VEST
    # recepcion: muros poniente y oriente con revestimiento
    hatch_wall(s, (rx0, rz1), (rx0, rz0), 'panel')
    hatch_wall(s, (rx1, rz0), (rx1, rz1), 'panel')
    hatch_wall(s, (vx0, vz1), (vx0, vz0 + 4.4), 'shot')
    hatch_wall(s, (vx1, vz0 + 4.4), (vx1, vz1), 'shot')
    # muros de las puertas (30 cm, vano de 1,2 m)
    for z, xa, xb, dx in ((-43.0, 7.8, 12.8, 10.1), (-36.0, 7.8, 12.8, 10.3)):
        for a, b in ((xa, dx - 0.6), (dx + 0.6, xb)):
            s.rect(a, z - 0.3, b, z, 0.6, INK, colors.Color(0.72, 0.72, 0.72))
        # hoja corredera
        s.rect(dx - 0.68, z - 0.42, dx + 0.68, z - 0.36, 0.4, INK)
        s.line((dx - 0.68, z - 0.39), (dx - 2.1, z - 0.39), 0.3, GREY, [2, 1.5])
    # pasillo (inicio)
    hatch_wall(s, (8.8, -36.0), (8.8, -33.0), 'shot')
    hatch_wall(s, (11.8, -33.0), (11.8, -36.0), 'shot')
    # oscuridad hacia la jaula 1
    s.line((vx0, vz0 + 4.4), (vx1, vz0 + 4.4), 0.4, GREY, [4, 2])
    s.text((vx0 + vx1) / 2, vz0 + 3.7, 'A JAULA 1 (sin acceso)', 7, GREY, 'NB', 90)


def sheet_A02(c):
    s = SheetRot(c, 'A-02', 'PLANTA DE ARQUITECTURA · SALA DE CONTROL DE ACCESO Y VESTÍBULO', '1:75')
    s.frame()
    s.view(30 * mm, 100 * mm, 75, 7.0, -50.5)
    for v in [o for o in DATA['obra'] if o['tipo'] == 'boveda' and o['x0'] > 7.0]:
        vault_contours(s, v, [v['hs'] + 0.2, v['hs'] + 0.4, v['hs'] + 0.6])
    walls_rv(s)
    furniture(s, (7.5, 13.0, -50.0, -33.0), GREY)
    s.dim((12.8, -43.0), (12.8, -36.0), -0.6, '7,00')
    s.dim((7.8, -35.4), (12.8, -35.4), -0.4, '5,00')
    s.dim((12.4, -50.0), (12.4, -43.0), -0.9)
    s.dim((8.5, -50.3), (12.4, -50.3), 0.4, '3,90')
    s.text(10.3, -39.5, 'SALA DE CONTROL DE ACCESO', 9, INK, 'NB')
    s.text(10.3, -47.0, 'VESTÍBULO', 9, INK, 'NB')
    s.text(10.3, -34.0, 'PASILLO →', 8, GREY, 'NB')
    # cortes B-B y C-C
    s.line((7.3, -39.5), (13.3, -39.5), 0.6, INK, [6, 2, 1, 2])
    s.text(7.0, -39.5, 'B', 10, INK, 'NB')
    s.line((7.8, -46.0), (13.0, -46.0), 0.6, INK, [6, 2, 1, 2])
    s.text(7.5, -46.0, 'C', 10, INK, 'NB')
    label_box(s, PW - 125 * mm, PH - 30 * mm, [
        'NOTAS',
        'Sala de control de acceso: 5,00 x 7,00 m, hastiales de 3,00 m,',
        'bóveda flecha 0,75 m (clave 3,75 m), revestimiento PV-4.',
        'Vestíbulo: 3,90 m de ancho, hastiales 2,70 m, bóveda flecha 0,60 m.',
        'Puertas correderas herméticas 1,36 x 2,20 m con cabezal de riel.',
        'Escalerilla 300 mm por el eje de la sala de control (h = 2,98 m).',
        'Curvas de nivel del intradós cada 0,2 m.'], 113)
    c.showPage()


# ------------------------------------------------------------------ cortes
def section(c, ox, oy, k, half, hs, rise, title, extras):
    """corte transversal de una excavacion: hastiales, arco, losa, shotcrete, pernos y lo que pase por el corte"""
    def P(u, y):
        return ox + u * 1000.0 / k * mm, oy + y * 1000.0 / k * mm
    c.setStrokeColor(INK)
    # roca alrededor (sombreado)
    c.setFillColor(colors.Color(0.86, 0.84, 0.8))
    p = c.beginPath()
    p.moveTo(*P(-half - 2.6, -0.4))
    p.lineTo(*P(half + 2.6, -0.4))
    p.lineTo(*P(half + 2.6, hs + rise + 2.6))
    p.lineTo(*P(-half - 2.6, hs + rise + 2.6))
    p.close()
    c.drawPath(p, stroke=0, fill=1)
    # hueco excavado (blanco) = perfil
    prof = [(-half, 0.0), (-half, hs)]
    for i in range(1, 41):
        t = -1 + 2 * i / 40
        prof.append((t * half, hs + rise * math.sqrt(max(0, 1 - t * t))))
    prof += [(half, hs), (half, 0.0)]
    c.setFillColor(colors.white)
    p = c.beginPath()
    p.moveTo(*P(*prof[0]))
    for q in prof[1:]:
        p.lineTo(*P(*q))
    p.close()
    c.drawPath(p, stroke=0, fill=1)
    # shotcrete 75 mm (doble linea) y perfil
    c.setLineWidth(0.9)
    p = c.beginPath()
    p.moveTo(*P(*prof[0]))
    for q in prof[1:]:
        p.lineTo(*P(*q))
    c.drawPath(p, stroke=1, fill=0)
    c.setLineWidth(0.3)
    inner = [(-half + 0.075, 0.15), (-half + 0.075, hs)]
    for i in range(1, 40):
        t = -1 + 2 * i / 40
        inner.append((t * (half - 0.075), hs + (rise - 0.075) * math.sqrt(max(0, 1 - t * t))))
    inner += [(half - 0.075, hs), (half - 0.075, 0.15)]
    p = c.beginPath()
    p.moveTo(*P(*inner[0]))
    for q in inner[1:]:
        p.lineTo(*P(*q))
    c.drawPath(p, stroke=1, fill=0)
    # pernos de 2,4 m normales al arco (normal de la elipse: (x / a^2, (y - hs) / b^2))
    c.setLineWidth(0.6)
    c.setStrokeColor(colors.Color(0.45, 0.3, 0.2))
    for i in range(1, 9):
        t = -1 + 2 * i / 9
        x = t * half
        y = hs + rise * math.sqrt(max(0, 1 - t * t))
        n = (x / (half * half), (y - hs) / (rise * rise))
        L = math.hypot(*n)
        n = (n[0] / L, n[1] / L)
        c.line(*P(x, y), *P(x + n[0] * 2.4, y + n[1] * 2.4))
    for side in (-1, 1):
        for y in (1.0, 2.2):
            c.line(*P(side * half, y), *P(side * (half + 2.4), y + 0.1))
    # recorte de la roca dibujada (los pernos no salen del marco del corte)
    # losa 150 mm y sardinel
    c.setStrokeColor(INK)
    c.setFillColor(colors.Color(0.72, 0.72, 0.72))
    c.rect(*P(-half, -0.15), (2 * half) * 1000 / k * mm, 0.15 * 1000 / k * mm, stroke=1, fill=1)
    c.setFont('N', 6.5)
    c.setFillColor(INK)
    # cotas de altura
    for y, t in ((0.0, 'NPT ±0,00'), (hs, 'arranque +%.2f' % hs), (hs + rise, 'clave +%.2f' % (hs + rise))):
        px, py = P(half + 2.7, y)
        c.line(px - 3 * mm, py, px + 2 * mm, py)
        c.drawString(px + 3 * mm, py - 2, t.replace('.', ','))
    px, py = P(-half, -0.8)
    qx, _ = P(half, -0.8)
    c.line(px, py, qx, py)
    c.drawCentredString((px + qx) / 2, py - 9, ('%.2f' % (2 * half)).replace('.', ','))
    for fn in extras:
        fn(c, P)
    c.setFont('NB', 10)
    tx, ty = P(0, -1.7)
    c.drawCentredString(tx, ty, title)


def sheet_A03(c):
    s = Sheet(c, 'A-03', 'CORTES TRANSVERSALES Y DETALLE DE SOSTENIMIENTO', '1:100 / 1:10')
    s.frame()

    K = 1000.0 / 100 * mm

    def sala_extra(c, P):
        # escalerillas z 4,0 y 9,6 (h 3,08) con trapecios, ducto, luminarias colgadas
        c.setStrokeColor(colors.Color(0.2, 0.2, 0.2))
        c.setLineWidth(0.5)
        for zz in (4.0, 9.6):
            u = zz - 7.0
            c.rect(*P(u - 0.15, 3.08), 0.3 * K, 0.06 * K)
            c.line(*P(u, 2.62), *P(u, 3.08))
            c.rect(*P(u - 0.06, 2.55), 0.12 * K, 0.07 * K)
            top = 3.4 + 1.25 * math.sqrt(max(0, 1 - (u / 5.0) ** 2))
            c.setDash([1, 1], 0)
            for du in (-0.19, 0.19):
                c.line(*P(u + du, 3.06), *P(u + du, top))
            c.setDash([], 0)
        c.circle(*P(2.6 - 7.0, 2.9), 0.2 * K)
        c.setFont('N', 5.5)
        c.drawString(*P(4.0 - 7.0 + 0.25, 3.25), 'escalerilla 300, h 3,08')
        c.drawString(*P(2.6 - 7.0 + 0.25, 2.75), 'ducto Ø400')
    section(c, 100 * mm, 150 * mm, 100, 5.0, 3.4, 1.25, 'CORTE A-A · ESTACIÓN OPERATIVA  1:100', [sala_extra])
    section(c, 255 * mm, 150 * mm, 100, 2.5, 3.0, 0.75, 'CORTE B-B · CONTROL DE ACCESO  1:100', [])
    section(c, 255 * mm, 62 * mm, 100, 1.95, 2.7, 0.6, 'CORTE C-C · VESTÍBULO  1:100', [])
    # detalle D-1 (1:10): perno, planchuela, malla, shotcrete
    ox, oy = 40 * mm, 30 * mm
    k = 10.0

    def P(u, y):
        return ox + u * 1000.0 / k * mm, oy + y * 1000.0 / k * mm
    c.setFillColor(colors.Color(0.86, 0.84, 0.8))
    c.rect(*P(0, 0), 0.5 * 100 * mm, 0.6 * 100 * mm, stroke=0, fill=1)
    c.setFillColor(colors.Color(0.75, 0.75, 0.75))
    c.rect(*P(0, 0), 0.075 * 100 * mm, 0.6 * 100 * mm, stroke=1, fill=1)
    c.setStrokeColor(INK)
    c.setLineWidth(0.4)
    for y in [i * 0.1 for i in range(7)]:
        c.circle(*P(0.04, y), 0.6, stroke=1, fill=0)
    c.setLineWidth(1.2)
    c.setStrokeColor(colors.Color(0.45, 0.3, 0.2))
    c.line(*P(-0.03, 0.3), *P(0.5, 0.3))
    c.setLineWidth(0.6)
    c.rect(*P(-0.012, 0.225), 0.006 * 100 * mm, 0.15 * 100 * mm)
    c.rect(*P(-0.04, 0.285), 0.028 * 100 * mm, 0.03 * 100 * mm)
    c.setFont('N', 7)
    c.setFillColor(INK)
    for y, t in ((0.55, 'Roca'), (0.12, 'Shotcrete 75 mm c/fibra'), (0.04, 'Malla 100x100x4 mm'),
                 (0.37, 'Planchuela 150x150x6 abovedada'), (0.3, 'Perno helicoidal Ø22, L = 2,4 m, lechada')):
        c.drawString(*P(0.55 if y not in (0.37,) else 0.2, y), t)
    c.setFont('NB', 10)
    c.drawString(*P(0.0, -0.08), 'DETALLE D-1 · SOSTENIMIENTO  1:10')
    c.showPage()


# ------------------------------------------------------------------ planta electrica
SYM_DONE = set()


def elec(s, box, rot=False):
    obra = DATA['obra']
    # escalerillas (las de la obra: de la base)
    for o in obra:
        t = o['tipo']
        if t in ('emt', 'coraza'):
            pts = [(p[0], p[2]) for p in o['pts']]
            if box == SALA and any(p[1] < -1.0 for p in pts):
                continue
            if not any(box[0] - 0.5 <= p[0] <= box[1] + 0.5 and box[2] - 0.5 <= p[1] <= box[3] + 0.5 for p in pts):
                continue
            col = ccol(o.get('circ', ''))
            w = {16: 0.6, 20: 0.8, 25: 1.0, 32: 1.2, 40: 1.6}.get(o.get('d', 20), 0.8)
            s.poly(pts, w, col, [3, 1.5] if t == 'coraza' else None)
    for o in obra:
        t = o['tipo']
        if 'pos' not in o:
            continue
        x, y, z = o['pos']
        if not (box[0] - 0.3 <= x <= box[1] + 0.3 and box[2] - 0.3 <= z <= box[3] + 0.3):
            continue
        n = o['n']
        if t == 'enchufe_doble':
            px, py = s.P(x, z)
            s.c.setStrokeColor(colors.Color(0.8, 0.15, 0.15))
            s.c.setFillColor(colors.white)
            s.c.setLineWidth(0.6)
            s.c.circle(px, py, 2.2 * mm, stroke=1, fill=1)
            s.c.line(px - 2.2 * mm, py, px + 2.2 * mm, py)
            s.c.setFillColor(colors.Color(0.8, 0.15, 0.15))
            p = s.c.beginPath()
            p.arc(px - 2.2 * mm, py - 2.2 * mm, px + 2.2 * mm, py + 2.2 * mm, 0, 180)
            s.c.drawPath(p, stroke=0, fill=1)
        elif t.startswith('caja_paso'):
            px, py = s.P(x, z)
            s.c.setStrokeColor(INK)
            s.c.setFillColor(colors.white)
            s.c.setLineWidth(0.5)
            s.c.rect(px - 1.3 * mm, py - 1.3 * mm, 2.6 * mm, 2.6 * mm, stroke=1, fill=1)
        elif t == 'tablero_energia':
            px, py = s.P(x, z)
            s.c.setFillColor(INK)
            s.c.rect(px - 3 * mm, py - 3 * mm, 6 * mm, 6 * mm, stroke=0, fill=1)
        elif t == 'centro_enchufes':
            px, py = s.P(x, z)
            s.c.setFillColor(colors.Color(0.9, 0.5, 0.05))
            s.c.rect(px - 3 * mm, py - 2 * mm, 6 * mm, 4 * mm, stroke=1, fill=1)
        elif t == 'interruptor':
            px, py = s.P(x, z)
            s.c.setStrokeColor(INK)
            s.c.setLineWidth(0.6)
            s.c.circle(px, py, 1.4 * mm)
            s.c.line(px, py, px + 3 * mm, py + 3 * mm)
    for f in DATA['luminarias']:
        x, z = f['x'], f['z']
        if not (box[0] <= x <= box[1] and box[2] <= z <= box[3]):
            continue
        if f['n'] == 'luz_lineal':
            s.rect(x - 0.63, z - 0.05, x + 0.63, z + 0.05, 0.6, INK, colors.Color(1, 1, 0.75))
        else:
            px, py = s.P(x, z)
            s.c.setStrokeColor(INK)
            s.c.setFillColor(colors.Color(1, 1, 0.75))
            s.c.ellipse(px - 2.8 * mm, py - 1.6 * mm, px + 2.8 * mm, py + 1.6 * mm, stroke=1, fill=1)


def legend(c, x, y, items):
    c.setFont('NB', 8)
    c.setFillColor(INK)
    c.drawString(x, y, 'SIMBOLOGÍA Y CIRCUITOS')
    yy = y - 6 * mm
    for col, dash, t in items:
        c.setStrokeColor(col)
        c.setLineWidth(1.0)
        c.setDash(dash or [], 0)
        c.line(x, yy + 1, x + 10 * mm, yy + 1)
        c.setDash()
        c.setFont('N', 7)
        c.setFillColor(INK)
        c.drawString(x + 13 * mm, yy - 1, t)
        yy -= 4.6 * mm


def trays_sala(s):
    for z in (4.0, 9.6):
        s.rect(2.2, z - 0.15, 14.6, z + 0.15, 0.4, GREY)
        s.line((2.2, z), (14.6, z), 0.2, GREY, [1, 1])
    s.rect(8.85, 4.15, 9.15, 9.45, 0.4, GREY)


def sheet_E01(c):
    s = Sheet(c, 'E-01', 'PLANTA ELÉCTRICA · ESTACIÓN OPERATIVA', '1:60')
    s.frame()
    s.view(22 * mm, PH - 22 * mm, 60, 0.6, -0.4)
    walls_sala(s)
    furniture(s, SALA, LIGHT)
    trays_sala(s)
    elec(s, SALA)
    tags = [(2.5, 10.9, 'TD-1'), (2.7, 8.75, 'E-1 (C3)'), (15.5, 4.7, 'E-3 (C4)'), (14.95, 2.45, 'E-4 (C4)'), (15.5, 6.25, 'E-5 (C4)'),
            (12.45, 11.5, 'CE-1 (C5)'), (8.33, 2.5, 'S-1 (C1)'), (2.9, 9.95, 'pantalla'), (2.6, 8.2, 'PC + UPS')]
    for x, z, t in tags:
        s.text(x, z, t, 7, INK, 'NB')
    north(s, PW - 28 * mm, 70 * mm)
    legend(c, PW - 123 * mm, PH - 22 * mm, [
        (CIRC['ALIM'], None, 'Alimentador desde S/E unitaria (EMT 40) · XTU 4x16 + T10 mm²'),
        (CIRC['C1'], None, 'C1 alumbrado norte · 3x1,5 mm² · 10 A'),
        (CIRC['C2'], None, 'C2 alumbrado sur · 3x1,5 mm² · 10 A'),
        (CIRC['C3'], None, 'C3 enchufes control (UPS) · 3x2,5 mm² · 16 A + 30 mA'),
        (CIRC['C4'], None, 'C4 enchufes comedor · 3x2,5 mm² · 16 A + 30 mA'),
        (CIRC['C5'], None, 'C5 fuerza taller CE-1 · 5x6 mm² · 32 A 3P + 30 mA'),
        (CIRC['C6'], None, 'C6 emergencia y señalización · 3x1,5 mm² · 10 A'),
        (INK, [3, 1.5], 'Coraza flexible (bajada desde escalerilla)'),
        (GREY, None, 'Escalerilla portacables 300 mm, h = 3,08 m'),
    ])
    label_box(s, PW - 125 * mm, PH - 115 * mm, [
        'NOTAS DE INSTALACIÓN',
        'Tubería EMT sobrepuesta Ø20/25 mm sobre revestimiento; abrazadera',
        'de una perforación cada 1,0 m y a 0,20 m de curvas y cajas; coplas',
        'cada 3,05 m. Tramos aéreos con varilla roscada 3/8" a la roca.',
        'Bajadas de escalerilla en coraza a caja de paso a 2,0-2,1 m.',
        'Enchufes dobles sobrepuestos IP44 (10/16 A, 3 polos en línea).',
        'Luminarias LED estancas IP65 colgadas de la escalerilla con cadena',
        'y cordón de goma 3x1,5 mm²; tortugas con tallo de EMT 16.',
        'Equipos: PC y monitores conectados a UPS 1 kVA (E-1).',
        'Refrigerador, microondas, hervidor y dispensador a E-3/E-4/E-5.'], 113)
    c.showPage()


def sheet_E02(c):
    s = SheetRot(c, 'E-02', 'PLANTA ELÉCTRICA · SALA DE CONTROL DE ACCESO Y VESTÍBULO', '1:75')
    s.frame()
    s.view(30 * mm, 100 * mm, 75, 7.0, -50.5)
    walls_rv(s)
    furniture(s, (7.5, 13.0, -50.0, -33.0), LIGHT)
    s.rect(9.6, -42.9, 9.9, -36.1, 0.4, GREY)
    s.rect(11.93, -53.5, 12.23, -43.0, 0.4, GREY)
    elec(s, (7.5, 13.0, -54.0, -35.0))
    for x, z, t in ((8.0, -36.6, 'TD-2'), (12.2, -38.75, 'CJ-R'), (12.2, -38.2, 'sensor gases'), (12.2, -40.4, 'letrero LED'),
                    (11.9, -39.0, 'E-R1 (R2)'), (8.7, -43.6, 'teclado'), (11.9, -43.6, 'cabezal puerta')):
        s.text(x, z, t, 7, INK, 'NB')
    legend(c, PW - 123 * mm, PH - 22 * mm, [
        (CIRC['ALIM'], None, 'Alimentador desde pasillo (EMT 25)'),
        (CIRC['R1'], None, 'R1 alumbrado recepción y vestíbulo · 10 A'),
        (CIRC['R2'], None, 'R2 enchufes puesto del guardia · 16 A + 30 mA'),
        (CIRC['R3'], None, 'R3 control de acceso: teclado, cámara, puerta, sensor, LED'),
        (GREY, None, 'Escalerilla 300 mm (h 2,98 m) / escalerilla de muro (h 2,42 m)'),
    ])
    c.showPage()


# ------------------------------------------------------------------ unifilar y cuadro de cargas
def sheet_E03(c):
    s = Sheet(c, 'E-03', 'DIAGRAMAS UNIFILARES TD-1 / TD-2 Y CUADRO DE CARGAS', 'S/E')
    s.frame()

    def board(x, y, name, feeder, gen, circuits):
        c.setStrokeColor(INK)
        c.setFillColor(INK)
        c.setLineWidth(1.6)
        c.line(x, y + 30 * mm, x, y + 12 * mm)
        c.setFont('N', 7)
        c.drawString(x + 2 * mm, y + 26 * mm, feeder)
        c.rect(x - 3 * mm, y + 6 * mm, 6 * mm, 6 * mm)
        c.drawString(x + 5 * mm, y + 8 * mm, gen)
        c.setLineWidth(2.4)
        W = (len(circuits) - 1) * 26 * mm
        c.line(x, y + 6 * mm, x, y)
        c.line(x - 8 * mm, y, x + W + 8 * mm, y)
        c.setFont('NB', 9)
        c.drawString(x - 8 * mm, y + 2 * mm, name)
        c.setLineWidth(0.8)
        for i, (cid, prot, dif, cond, desc, kw) in enumerate(circuits):
            cx = x + i * 26 * mm
            c.line(cx, y, cx, y - 10 * mm)
            c.line(cx, y - 10 * mm, cx + 3 * mm, y - 15 * mm)     # interruptor
            c.line(cx, y - 16 * mm, cx, y - 22 * mm)
            if dif:
                c.circle(cx, y - 25 * mm, 2.5 * mm)
                c.setFont('N', 5.5)
                c.drawCentredString(cx, y - 26 * mm, 'ID')
            c.line(cx, y - 28 * mm, cx, y - 40 * mm)
            c.setFont('NB', 8)
            c.drawCentredString(cx, y - 45 * mm, cid)
            c.setFont('N', 6)
            for k, t in enumerate((prot, '30 mA' if dif else '', cond, desc, '%.2f kW' % kw)):
                c.drawCentredString(cx, y - (50 + 4 * k) * mm, t)
    board(40 * mm, PH - 70 * mm, 'TD-1  380/220 V 3F+N+T', 'Alim. EMT 40 · XTU 4x16 + T10 mm² desde S/E', 'IG 3x63 A', [
        ('C1', '1x10 A C', False, '3x1,5 mm²', 'Alumbrado norte', 0.18),
        ('C2', '1x10 A C', False, '3x1,5 mm²', 'Alumbrado sur', 0.15),
        ('C3', '1x16 A C', True, '3x2,5 mm²', 'Enchufes control', 0.75),
        ('C4', '1x16 A C', True, '3x2,5 mm²', 'Enchufes comedor', 3.95),
        ('C5', '3x32 A C', True, '5x6 mm²', 'Fuerza taller CE-1', 9.0),
        ('C6', '1x10 A C', False, '3x1,5 mm²', 'Emergencia/señal.', 0.1)])
    board(40 * mm, PH - 170 * mm, 'TD-2  220 V F+N+T', 'Alim. EMT 25 · 3x10 mm² desde S/E', 'IG 2x32 A', [
        ('R1', '1x10 A C', False, '3x1,5 mm²', 'Alumbrado recep./vest.', 0.2),
        ('R2', '1x16 A C', True, '3x2,5 mm²', 'Enchufes guardia', 0.6),
        ('R3', '1x16 A C', True, '3x2,5 mm²', 'Control de acceso', 1.1)])
    # cuadro de cargas
    x0, y0 = 230 * mm, PH - 40 * mm
    rows = [('Circ.', 'Descripción', 'Equipos', 'P inst. (kW)', 'Fd', 'P dem. (kW)'),
            ('C1', 'Alumbrado norte', '2 LED 36 W, 2 tortugas 20 W (+1 quemada)', '0,18', '1,0', '0,18'),
            ('C2', 'Alumbrado sur', '3 LED 36 W (+1 quemada), salida', '0,15', '1,0', '0,15'),
            ('C3', 'Enchufes control', 'PC 350 W, 2 monitores, UPS, radio, pantalla', '0,75', '0,8', '0,60'),
            ('C4', 'Enchufes comedor', 'Refrigerador, microondas, hervidor, dispensador', '3,95', '0,5', '1,98'),
            ('C5', 'Fuerza taller', 'CE-1 IEC 16 A 230 V + 32 A 400 V, cargador', '9,00', '0,4', '3,60'),
            ('C6', 'Emergencia', 'Equipos autónomos, letreros', '0,10', '1,0', '0,10'),
            ('R1', 'Alumbrado recep./vest.', '2 LED 36 W, 2 tortugas, baliza', '0,20', '1,0', '0,20'),
            ('R2', 'Enchufes guardia', 'PC, monitor, UPS, radio', '0,60', '0,8', '0,48'),
            ('R3', 'Control de acceso', 'Puertas 2x0,37 kW, teclado, cámara, sensor, LED', '1,10', '0,6', '0,66'),
            ('', '', 'TOTAL', '16,03', '', '7,95')]
    widths = [12, 32, 70, 18, 10, 18]
    yy = y0
    for i, r in enumerate(rows):
        xx = x0
        c.setFont('NB' if i in (0, len(rows) - 1) else 'N', 7)
        for w, t in zip(widths, r):
            c.setStrokeColor(INK)
            c.setLineWidth(0.3)
            c.rect(xx, yy - 5 * mm, w * mm, 5 * mm)
            c.setFillColor(INK)
            c.drawString(xx + 1.2 * mm, yy - 3.6 * mm, t)
            xx += w * mm
        yy -= 5 * mm
    c.setFont('N', 7)
    c.drawString(x0, yy - 6 * mm, 'Corriente de demanda TD-1 (3F, cos φ 0,9): 7,95 kW / (√3 · 0,38 · 0,9) ≈ 13,4 A por fase.')
    c.drawString(x0, yy - 10 * mm, 'Caída de tensión alimentador 16 mm², 40 m: < 1,5 %. Puesta a tierra a malla de la S/E.')
    c.showPage()


# ------------------------------------------------------------------ E-04 pasillo de acceso (girada, 1:125)
def sheet_E04(c):
    s = SheetRot(c, 'E-04', 'PLANTA ELÉCTRICA Y SOSTENIMIENTO · PASILLO DE ACCESO', '1:125')
    s.frame()
    s.view(40 * mm, 200 * mm, 125, 7.6, -37.0)
    XA, XB, ZN, ZS = 8.8, 11.8, -36.0, 2.0
    NX0, NX1, NZ0, NZ1 = 11.8, 13.7, -27.4, -23.0
    hatch_wall(s, (XA, ZS), (XA, ZN), 'shot', 0.25)
    hatch_wall(s, (XB, ZN), (XB, NZ0), 'shot', 0.25)
    hatch_wall(s, (XB, NZ1), (XB, ZS), 'shot', 0.25)
    hatch_wall(s, (XB, NZ0), (NX1, NZ0), 'shot', 0.25)
    hatch_wall(s, (NX1, NZ0), (NX1, NZ1), 'shot', 0.25)
    hatch_wall(s, (NX1, NZ1), (XB, NZ1), 'shot', 0.25)
    # cerchas cada 6 m
    z = ZN + 3.0
    while z < ZS - 1.0:
        s.line((XA, z), (XB, z), 1.2, colors.Color(0.2, 0.2, 0.2))
        s.text(XA - 0.35, z, 'M', 6, GREY, 'NB')
        z += 6.0
    # cuneta, escalerilla y ramal del nicho
    s.rect(XB - 0.38, ZN, XB - 0.02, ZS, 0.25, GREY, None, [1, 1])
    for za, zb in ((ZN + 0.15, -18.4), (-15.4, -2.4)):
        s.rect(XB - 0.47, za, XB - 0.17, zb, 0.4, GREY)
    s.rect(11.65, -24.9, 13.65, -24.6, 0.4, GREY)
    # mensajero por la clave
    s.line((10.3, ZN + 1.0), (10.3, ZS - 2.0), 0.7, CIRC['R1'], [5, 1.5, 1, 1.5])
    furniture(s, (XA, NX1, ZN, ZS), LIGHT)
    elec(s, (XA - 0.2, NX1 + 0.2, ZN, ZS))
    for o in DATA['obra']:
        if o['tipo'] == 'luz_emergencia':
            x, y, z = o['pos']
            px, py = s.P(x, z)
            c.setFillColor(colors.Color(0.85, 0.15, 0.1))
            c.rect(px - 2.2 * mm, py - 1.2 * mm, 4.4 * mm, 2.4 * mm, stroke=0, fill=1)
    for lz in [ZN + 2 + 5 * k for k in range(8)]:
        s.rect(9.67, lz - 0.05, 10.93, lz + 0.05, 0.5, INK, colors.Color(1, 1, 0.75))
    for x, z, t in ((12.75, -25.2, 'S/E S-2 13,2/0,4 kV'), (13.3, -23.6, 'TAB. S/E'), (12.9, -27.0, 'CE-2'), (11.2, -31.2, 'sensor'),
                    (8.6, -26.6, 'teléfono'), (10.3, -36.9, '← recepción (TD-2)'), (10.3, 3.0, 'a estación (TD-1)')):
        s.text(x, z, t, 6.5, INK, 'NB')
    for pk in (6, 15, 22, 30):
        s.text(XA + 0.25, ZS - pk, 'PK 0+%03d' % pk, 5.5, GREY, 'N', 90)
    legend(c, 30 * mm, 120 * mm, [
        (CIRC['R1'], [5, 1.5, 1, 1.5], 'Mensajero de acero por la clave + cable de alumbrado 3x1,5'),
        (INK, None, 'Alimentadores S/E (EMT 40): TD-1, TD-2 y nivel -640'),
        (CIRC['R3'], None, 'Sensor de gases (EMT 16)'),
        (CIRC['R1'], None, 'Equipos autónomos de emergencia (rojo)'),
        (GREY, None, 'Escalerilla 300 mm en ménsulas, h 2,55 m; ramal del nicho h 2,72 m'),
        (colors.Color(0.2, 0.2, 0.2), None, 'M: marco de acero W150 curvado cada 6,0 m'),
    ])
    label_box(s, 150 * mm, 125 * mm, [
        'NOTAS',
        'Galería 3,00 m de ancho, hastiales 2,60 m, bóveda con clave a 3,45 m.',
        'Marcos de viga doble T de 150 mm curvados en frío, placa base con 4',
        'pernos, empalme apernado en la clave y cuñas de madera contra la roca.',
        'Luminarias LED IP65 cada 5 m colgadas en V del mensajero (cadenas).',
        'Frente al nicho la escalerilla cuelga de trapecios (sin muro).',
        'Cables de MT de los aisladores del transformador suben al ramal.'], 113)
    c.showPage()


def main():
    c = canvas.Canvas(OUT, pagesize=landscape(A3))
    c.setTitle('BERILOZ · Planos zona 1')
    sheet_A01(c)
    sheet_A02(c)
    sheet_A03(c)
    sheet_E01(c)
    sheet_E02(c)
    sheet_E03(c)
    sheet_E04(c)
    c.save()
    import fitz
    d = fitz.open(OUT)
    odir = os.path.join(ROOT, 'renders', 'planos')
    names = ['A-01', 'A-02', 'A-03', 'E-01', 'E-02', 'E-03', 'E-04']
    for i, pg in enumerate(d):
        pg.get_pixmap(dpi=110).save(os.path.join(odir, names[i] + '.png'))
    print('PLANOS', OUT)


main()
