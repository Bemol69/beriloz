"""Genera BERILOZ_Dialogos_Robots.pdf con TODAS las lineas de los robots, para que el usuario las corrija
y despues grabe las voces (ElevenLabs u otra) en mp3.

Las lineas se leen de godot/game/world.gd (const LINES y las respuestas cortas de _talk), asi el PDF siempre
coincide con el juego. Cada linea lleva un codigo (GUA-01, CAP-03...), cuando suena y el texto "para la voz"
con numeros y siglas escritos como se pronuncian.
Uso: python tools/make_dialogos_pdf.py
"""
import os
import re
from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
from reportlab.lib.colors import HexColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'BERILOZ_Dialogos_Robots.pdf')
W, H = A4
INK = HexColor('#252C2C')
SODIO = HexColor('#C99B50')
MUTED = HexColor('#6A6E6B')
BG = HexColor('#F4F1EA')
LINE = HexColor('#D6D0C2')

src = open(os.path.join(ROOT, 'godot', 'game', 'world.gd'), encoding='utf-8').read()
block = src[src.index('const LINES := {'):]
block = block[:block.index('\n}\n')]
LINES = {}
for m in re.finditer(r'"(\w+)": \[(.*?)\],?\n(?=\t"|\Z)', block + '\n', re.S):
    LINES[m.group(1)] = re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(2))
for m in re.finditer(r'"(\w+)": \["((?:[^"\\]|\\.)*)"\]', block):
    LINES.setdefault(m.group(1), [m.group(2)])

# respuestas cortas que estan escritas directo en _talk (se copian aqui tal cual el juego)
SHORT = {
    'guardia': [('Si le habla sin estar equipado (+ el objetivo actual)', 'Le recuerdo que para ingresar al pasillo debe equiparse, jefe: mochila, casco y lámpara encendida.'),
                ('Si le habla después de equiparse', 'Mantendré el acceso hasta que llegue la brigada, jefe.'),
                ('(sigue)', 'El CAPATAZ U-1 lo espera en la estación. Pase agachado bajo la bandeja: esos cables siguen energizados.')],
    'capataz': [('Si le habla otra vez', 'Seguimos sin señal del nivel -640, jefe. Cada minuto cuenta.')],
    'topo': [('Si le habla antes del CAPATAZ', 'Primero hable con el CAPATAZ, jefe. Él le explicará la situación.'),
             ('Si le habla a mitad del armado (+ el objetivo actual)', 'Siga las instrucciones, jefe.'),
             ('Con la compuerta ya abierta', 'La compuerta está abierta. El pique baja directo al nivel -640. Suerte, jefe.')],
}

ROBOTS = [
    ('guardia', 'CENTINELA S-1', 'GUA', 'Robot de seguridad del control de acceso (NUEVO). Vigila la salita entre el vestíbulo y el pasillo. '
     'Voz sugerida: grave, metálica, seca, autoridad; habla en frases cortas, como un protocolo.', [
        ('guardia_bienvenida', 'Al entrar a la sala de control de acceso (lo escanea con un haz rojo antes de hablar)'),
        ('guardia_casco', 'Al cerrar la mochila por primera vez'),
        ('guardia_lampara', 'Al encender la lámpara del casco por primera vez'),
        ('guardia_acceso', 'Cuando el jefe ya equipado le habla: después se corre a un lado con pasos firmes y abre la puerta'),
    ]),
    ('capataz', 'CAPATAZ U-1', 'CAP', 'Robot jefe de faena en la sala de control. Ya tiene voz grabada (capataz2): '
     'estas líneas CAMBIARON con la nueva historia y hay que grabarlas de nuevo.', [
        ('capataz_briefing', 'Primera charla en la estación'),
    ]),
    ('topo', 'TOPO-3', 'TOP', 'Robot topógrafo, guardia de la compuerta. Entrega el analizador y las raciones.', [
        ('topo_analizador', 'Primera charla después del CAPATAZ (CAMBIÓ: ya no entrega mochila ni casco)'),
        ('topo_raciones', 'Al cerrar la mochila con el analizador armado (texto igual que antes, sin voz aún)'),
    ]),
    ('mula', 'MULA-7', 'MUL', 'Robot de carga. Sus líneas NO cambiaron: la voz grabada sigue sirviendo.', [
        ('mula_trabajando', 'Si le habla mientras ordena las cajas'),
        ('mula_listo', 'Si le habla con las cajas ya ordenadas'),
        ('mula_relato', 'Solo en la primera charla: el relato de PERFO-2'),
    ]),
]

SAY = [(r'03:10', 'tres diez'), (r'03:12', 'tres doce'), (r'-640', 'menos seiscientos cuarenta'),
       (r'PERFO-2', 'Perfo dos'), (r'TOPO-3', 'Topo tres'), (r'U-1', 'U uno'), (r'S-1', 'Ese uno'),
       (r'CAPATAZ', 'capataz'), (r'CONTROL', 'control'), (r'galería 7', 'galería siete')]


def spoken(t):
    for a, b in SAY:
        t = t.replace(a, b)
    return t


c = canvas.Canvas(OUT, pagesize=A4)
c.setTitle('BERILOZ - Diálogos de los robots')
page = [0]
y = [0]


def wrap(text, font, size, width):
    out = []
    for para in text.split('\n'):
        cur = ''
        for w in para.split(' '):
            t = (cur + ' ' + w).strip()
            if c.stringWidth(t, font, size) <= width:
                cur = t
            else:
                out.append(cur)
                cur = w
        out.append(cur)
    return out


def new_page():
    if page[0]:
        c.showPage()
    page[0] += 1
    c.setFillColor(BG)
    c.rect(0, 0, W, H, stroke=0, fill=1)
    c.setFillColor(SODIO)
    c.rect(0, H - 5, W, 5, stroke=0, fill=1)
    c.setFont('Helvetica', 7.5)
    c.setFillColor(MUTED)
    c.drawString(40, 22, 'BERILOZ · Diálogos de los robots · versión 15-11-2026 · corregir y devolver')
    c.drawRightString(W - 40, 22, str(page[0]))
    y[0] = H - 50


def need(h):
    if y[0] - h < 50:
        new_page()


def text(x, s, size=9.5, font='Helvetica', color=INK, width=W - 80, lead=1.35):
    c.setFont(font, size)
    c.setFillColor(color)
    for ln in wrap(s, font, size, width):
        need(size * lead)
        c.drawString(x, y[0], ln)
        y[0] -= size * lead


new_page()
c.setFont('Helvetica-Bold', 22)
c.setFillColor(INK)
c.drawString(40, y[0], 'Diálogos de los robots')
y[0] -= 26
text(40, 'Nueva historia: hace minutos hubo un retumbo en el nivel -640 justo después de la tronadura de la galería 7. '
     'Ya se avisó a la Asociación de Seguridad y al resto del personal, pero el jugador (el JEFE DE MINA) es el primero en llegar '
     'y le toca hacer la inspección. El juego empieza en un vestíbulo silencioso frente a una puerta hermética con clave.', 10.5, width=W - 80)
y[0] -= 6
text(40, 'Cómo usar este documento', 11, 'Helvetica-Bold')
for s in ['Corrija el texto de cada línea a su gusto (puede tachar, reescribir o agregar líneas). Mantenga el código (GUA-01...) para que yo sepa cuál cambió.',
          'Para grabar: use la columna «Para la voz», que tiene los números y siglas escritos como se dicen.',
          'Mande UN mp3 por robot con todas sus líneas en orden y una pausa de ~1 segundo entre línea y línea. Yo las corto, les pongo el efecto de robot y las sincronizo con los subtítulos.',
          'Los subtítulos en pantalla usan la columna «Texto en pantalla» (con números normales).']:
    text(50, '•  ' + s, 9.5, width=W - 100)
img = os.path.join(ROOT, 'renders', 'props', 'robot_guardia.png')
if os.path.exists(img):
    y[0] -= 8
    need(190)
    c.drawImage(ImageReader(img), W - 230, y[0] - 180, 180, 180, mask='auto')
    c.setFont('Helvetica', 8)
    c.setFillColor(MUTED)
    c.drawString(W - 230, y[0] - 192, 'CENTINELA S-1 (modelo nuevo, Blender)')
    img_bottom = y[0] - 192
    text(40, 'Orden en que suenan', 11, 'Helvetica-Bold', width=W - 300)
    for s in ['1. El jefe abre la puerta del vestíbulo con su clave. CENTINELA S-1 lo recibe en la salita y le recuerda equiparse.',
              '2. Al cerrar la mochila: el casco.', '3. Al encender la lámpara: equipo completo, «hábleme cuando esté listo».',
              '3b. Al hablarle: acceso autorizado, advierte la bandeja caída, se corre y abre el pasillo.',
              '4. CAPATAZ U-1 en la estación: lo que pasó a las 03:10 y 03:12.',
              '5. TOPO-3: el analizador de gases y, al armarlo, las raciones. Abre la compuerta.',
              '6. MULA-7 (opcional): el relato de PERFO-2.']:
        text(50, s, 9.5, width=W - 310)
    y[0] = min(y[0], img_bottom - 16)

for key, title, code, desc, groups in ROBOTS:
    need(80)
    y[0] -= 10
    c.setFillColor(INK)
    c.rect(40, y[0] - 4, W - 80, 20, stroke=0, fill=1)
    c.setFont('Helvetica-Bold', 12)
    c.setFillColor(SODIO)
    c.drawString(48, y[0] + 2, title)
    y[0] -= 24
    text(40, desc, 9, 'Helvetica-Oblique', MUTED)
    y[0] -= 4
    n = 0
    all_groups = [(LINES.get(g, []), when) for g, when in groups] + [([t], when) for when, t in SHORT.get(key, [])]
    for lines, when in all_groups:
        need(30)
        text(40, when.upper(), 8, 'Helvetica-Bold', SODIO)
        for ln in lines:
            n += 1
            sp = spoken(ln)
            h1 = len(wrap(ln, 'Helvetica', 10, W - 150)) * 13.5
            h2 = len(wrap(sp, 'Helvetica', 8.5, W - 150)) * 11.5 if sp != ln else 0
            need(h1 + h2 + 26)
            c.setFont('Helvetica-Bold', 9)
            c.setFillColor(INK)
            c.drawString(40, y[0], '%s-%02d' % (code, n))
            yy = y[0]
            text(100, ln, 10, width=W - 150, lead=1.35)
            if sp != ln:
                text(100, 'Para la voz: ' + sp, 8.5, 'Helvetica-Oblique', MUTED, width=W - 150, lead=1.35)
            # renglon para la correccion a mano
            c.setStrokeColor(LINE)
            c.setLineWidth(0.6)
            c.line(100, y[0] - 2, W - 40, y[0] - 2)
            y[0] -= 14
c.save()
print('PDF', OUT, 'lineas:', {k: len(v) for k, v in LINES.items()})
