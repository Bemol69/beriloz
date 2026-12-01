"""Entrega de la Revision 02: antes (capturas del documento de correcciones) / despues (capturas del juego real),
estado por requisito y origen tecnico de cada falla.  Uso: python tools/make_entrega_rev02.py <carpeta_imagenes_doc>
"""
import os
import sys
from PIL import Image
from reportlab.lib.pagesizes import A4, landscape
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
from reportlab.lib.colors import HexColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')
DOC = sys.argv[1] if len(sys.argv) > 1 else ''
OUT = os.path.join(ROOT, 'BERILOZ_Revision02_Entrega.pdf')
W, H = landscape(A4)
INK = HexColor('#252C2C')
SODIO = HexColor('#C99B50')
MUTED = HexColor('#5E625F')
BG = HexColor('#F4F1EA')
OK = HexColor('#4F7A3A')
WARN = HexColor('#A06A1E')
c = canvas.Canvas(OUT, pagesize=(W, H))
c.setTitle('BERILOZ - Revisión 02: entrega')
n = [0]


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


def block(x, y, text, size=9.5, width=300, font='Helvetica', color=INK):
    c.setFont(font, size)
    c.setFillColor(color)
    for ln in wrap(text, font, size, width):
        c.drawString(x, y, ln)
        y -= size * 1.35
    return y


def page(sec):
    if n[0]:
        c.showPage()
    n[0] += 1
    c.setFillColor(BG)
    c.rect(0, 0, W, H, stroke=0, fill=1)
    c.setFillColor(SODIO)
    c.rect(0, H - 6, W, 6, stroke=0, fill=1)
    c.setFont('Helvetica', 8)
    c.setFillColor(MUTED)
    c.drawString(30, 18, 'BERILOZ · Revisión 02 · correcciones de calidad visual y jugabilidad')
    c.drawRightString(W - 30, 18, '%s  %d' % (sec, n[0]))


def img(path, x, y, w, h):
    if not os.path.exists(path):
        c.setFillColor(MUTED)
        c.drawString(x, y - 12, '(sin imagen)')
        return
    im = Image.open(path).convert('RGB')
    ar = im.height / im.width
    ww, hh = w, w * ar
    if hh > h:
        hh, ww = h, h / ar
    c.drawImage(ImageReader(im), x + (w - ww) / 2, y - hh, ww, hh)


def pair(title, req, before, after, origin, fix, status='Hecho'):
    page(req)
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 17)
    c.drawString(30, H - 40, '%s  ·  %s' % (req, title))
    c.setFillColor(OK if status == 'Hecho' else WARN)
    c.setFont('Helvetica-Bold', 10)
    c.drawRightString(W - 30, H - 40, status.upper())
    c.setFont('Helvetica-Bold', 9)
    c.setFillColor(MUTED)
    c.drawString(30, H - 60, 'ANTES (captura del documento)')
    c.drawString(W / 2 + 6, H - 60, 'DESPUÉS (captura del juego, Godot)')
    img(before, 30, H - 66, W / 2 - 40, 250)
    img(after, W / 2 + 6, H - 66, W / 2 - 36, 250)
    y = block(30, 205, 'Origen: ' + origin, 9.5, W / 2 - 40)
    block(W / 2 + 6, 205, 'Solución: ' + fix, 9.5, W / 2 - 36)


d = lambda i: os.path.join(DOC, 'image%d.jpg' % i)
g = lambda name: os.path.join(R, 'juego_%s.png' % name)

page('Resumen')
c.setFillColor(INK)
c.setFont('Helvetica-Bold', 22)
c.drawString(30, H - 46, 'Revisión 02 · Estado por requisito')
rows = open(os.path.join(ROOT, 'tools', 'rev02_estado.txt'), encoding='utf-8').read().strip().split('\n')
y = H - 76
for r in rows:
    req, st, txt = r.split('|', 2)
    c.setFont('Helvetica-Bold', 9.5)
    c.setFillColor(INK)
    c.drawString(30, y, req)
    c.setFillColor(OK if st.startswith('Hecho') else WARN)
    c.drawString(80, y, st)
    y2 = block(170, y, txt, 8.6, W - 200)
    y = min(y - 14, y2 - 4)

pair('Agua: franja de humedad', 'P0.1', d(1), g('humedad_muro2'),
     'la roca usaba el mismo material seco hasta la línea del agua; no existía ninguna variación por altura.',
     'shader de terreno (terrain.gdshader) que oscurece y abrillanta la roca bajo una línea irregular ligada a WATER_Y, con escurrimientos verticales y una máscara que solo actúa cerca de las zonas inundadas.')
pair('Taller del GPS', 'P0.5', d(2), g('taller_gps'),
     'el banco estaba en medio de la sala y el panel de herramientas se colocó con un desplazamiento propio, sin soporte.',
     'puesto delimitado: alfombra de goma, banco envejecido con bastidor de dos postes donde va apernado el panel, luminaria colgada con su cable, estante de repuestos y la chaqueta con el GPS en el perchero del bastidor.')
pair('Carteles y frente de tronadura', 'P0.6', d(3), g('tronadura_cerca'),
     'los letreros usaban letra de 15–25 cm, placa clara brillante y colgaban de cables al vacío; la cinta era una barra rígida.',
     'placas compactas (letra ~7–9 cm), pintura mate, marco delgado y pernos; en la mina van sobre dos postes al piso. Frente: cerramiento con postes, travesaño, dos cintas tensadas y el cartel apernado.')
pair('Transición de suelo', 'P0.7', d(4), g('barro'),
     'cada celda tenía un solo material (tierra o barro) y el cambio coincidía con el borde de la celda.',
     'una sola malla de terreno: tierra, roca y barro se mezclan en el shader con máscaras suavizadas y ruido, sin cortes de celda; el barro siempre algo húmedo.')
pair('Conductos que parecían aros', 'P0.8', d(5), g('galeria_ductos'),
     'error de transformación: el ducto se alargaba con Basis.scaled(), que escala en ejes globales; en los tramos norte-sur se ensanchaba el diámetro en vez del largo.',
     'escala en espacio local (Basis * Basis.from_scale) en mina, base y spawn(). Ahora es un tubo continuo con bridas y colgadores; las lámparas antiguas también se rehicieron.')
pair('Uniones y esquinas de roca', 'P0.4', d(6), g('esq_galeria2'),
     'el túnel se genera por celdas con muros perpendiculares; las normales se calculaban por cara, sin unir vértices entre celdas.',
     'deformación horizontal hacia el contorno suavizado de la planta (esquinas y finales redondeados) y vértices fundidos con normales suaves; la colisión usa la misma malla.')
pair('Menú principal', 'P0.9', d(7), g('menu_tablero'),
     'todo el texto era Label3D pequeño sobre el escenario; el tablero colgaba sin fijaciones visibles.',
     'opciones y ayudas como interfaz 2D nítida con estados elegido/confirmado y mouse; tablero con cuatro pernos y escuadras; título pintado más sobrio.')
pair('Ajustes', 'P0.9', d(8), g('menu_ajustes'),
     'los ajustes eran texto 3D diminuto en el portapapeles.',
     'panel legible con barras de volumen (clic o A/D), interruptor de pantalla completa, volver con ESC; el portapapeles cuelga de un clavo por el ojal de su pinza.')
pair('Techo bajo en la abertura', 'P0.3', os.path.join(R, 'antes_rev2', 'juego_abertura.png'), g('esq_abertura'),
     'el techo de la abertura natural era 2,5 m con ruido de ±0,8 m: la altura libre medida bajaba a 1,95 m (cápsula de 1,75 m).',
     'altura libre mínima garantizada de 2,45 m en cada punto de la malla y techos base más altos; medido: 0 puntos centrales bajo 2,3 m.')
c.save()
print('PDF', OUT)
