"""Entrega Revision 03: antes (paginas de BERILOZ_Galeria_Estado_Actual.pdf) / despues (capturas nuevas del juego)."""
import os
import pypdfium2
from PIL import Image
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
from reportlab.lib.colors import HexColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')
OUT = os.path.join(ROOT, 'BERILOZ_Revision03_Entrega.pdf')
W, H = 1280, 900
SODIO = HexColor('#C99B50')
BGC = HexColor('#15171A')
INK = HexColor('#F2E6CC')
MUT = HexColor('#A9A39A')

# indice de paginas de la galeria anterior (antes)
src = open(os.path.join(ROOT, 'tools', 'make_galeria_pdf.py'), encoding='utf-8').read()
ns = {}
exec(src[src.index('SECTIONS = ['):src.index("c = canvas.Canvas")], {'os': os}, ns)
page_of = {}
pg = 1
for sec, shots in ns['SECTIONS']:
    pg += 1
    for name, _, _ in shots:
        page_of[name] = pg
        pg += 1
gal = pypdfium2.PdfDocument(os.path.join(ROOT, 'BERILOZ_Galeria_Estado_Actual.pdf'))


def before(name):
    if name not in page_of:
        return None
    im = gal[page_of[name]].render(scale=1.0).to_pil().convert('RGB')
    return im.crop((0, 0, 1280, 720))


def after(name):
    p = os.path.join(R, 'juego_%s.png' % name)
    return Image.open(p).convert('RGB') if os.path.exists(p) else None


c = canvas.Canvas(OUT, pagesize=(W, H))
c.setTitle('BERILOZ - Revisión 03: entrega')


def bg():
    c.setFillColor(BGC)
    c.rect(0, 0, W, H, stroke=0, fill=1)
    c.setFillColor(SODIO)
    c.rect(0, H - 6, W, 6, stroke=0, fill=1)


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


def text(x, y, s, size=13, width=600, color=MUT, font='Helvetica'):
    c.setFont(font, size)
    c.setFillColor(color)
    for ln in wrap(s, font, size, width):
        c.drawString(x, y, ln)
        y -= size * 1.4
    return y


def compare(title, b_name, a_name, txt):
    c.showPage()
    bg()
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 24)
    c.drawString(30, H - 46, title)
    c.setFont('Helvetica-Bold', 11)
    c.setFillColor(MUT)
    c.drawString(30, H - 72, 'ANTES · galería anterior')
    c.drawString(W / 2 + 5, H - 72, 'DESPUÉS · juego actual')
    for im, x in ((before(b_name) if b_name else None, 30), (after(a_name), W / 2 + 5)):
        if im is not None:
            c.drawImage(ImageReader(im), x, H - 80 - 342, 608, 342)
    text(30, H - 460, txt, 14, W - 60, INK)


def single(title, a_name, txt):
    c.showPage()
    bg()
    im = after(a_name)
    if im is not None:
        c.drawImage(ImageReader(im), 0, H - 726, 1280, 720)
    c.setFillColor(SODIO)
    c.rect(30, 40, 4, 120, stroke=0, fill=1)
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 22)
    c.drawString(46, 140, title)
    text(46, 114, txt, 14, W - 100, MUT)


# portada / estado
bg()
c.setFillColor(INK)
c.setFont('Helvetica-Bold', 34)
c.drawString(40, H - 70, 'BERILOZ · Revisión 03 · Dirección de arte')
c.setFont('Helvetica', 15)
c.setFillColor(MUT)
c.drawString(40, H - 98, 'Dos capas temporales (mina antigua / intervención reciente), sistema de líneas, geología, lore y mochila más material.')
rows = open(os.path.join(ROOT, 'tools', 'rev03_estado.txt'), encoding='utf-8').read().strip().split('\n')
y = H - 140
for r in rows:
    req, st, txt = r.split('|', 2)
    c.setFont('Helvetica-Bold', 13)
    c.setFillColor(INK)
    c.drawString(40, y, req)
    c.setFillColor(HexColor('#8DB36E') if st == 'Hecho' else HexColor('#D9A441'))
    c.drawString(330, y, st)
    y2 = text(440, y, txt, 11.5, W - 480, MUT)
    y = min(y - 22, y2 - 6)

compare('Zona investigada antes del agua', 'g_inundado', 'g_orilla_investigada',
        'Perímetro con postes de seguridad y cinta, ruta segura con postes guía y cuerda que baja al agua, cartel "PELIGRO · ORILLA INESTABLE · AGUA PROFUNDA" y "RUTA SEGURA · SIGA LA CUERDA" sobre postes, foco LED de faena encendido. Se lee como un lugar que alguien evaluó, marcó y abandonó.')
single('Huellas de las dos épocas', 'g_orilla_detalle',
       'Capa reciente: caja de muestras, cinta métrica, estacas de topografía, marca rosada en el piso y flecha de ruta pintada. Capa antigua: farol de carburo, picota, polea, cuerda podrida y tablones caídos al pie de la pared.')
compare('Frente de tronadura restringido', 'g_tronadura', 'g_tronadura_zona',
        'El cerramiento existente ahora tiene un foco LED de investigación, estaca, caja de muestras y flecha de ruta; del otro tiempo, una pala, un balde y restos de rieles y cadena.')
compare('Sistema de líneas en la galería', 'g_galeria', 'g_galeria',
        'Ventilación auxiliar: ducto flexible negro mate, continuo, colgado con flejes y cadena a pernos de roca cada 1,5 m, que termina en una boca de descarga. Aire comprimido: acero amarillo industrial en ménsulas de muro cada 1,5 m, con tapones en los extremos. La cañería oxidada quedó solo para la mina antigua.')
single('Cañería antigua abandonada', 'g_labor_restos',
       'En las labores antiguas aparece una cañería de hierro oxidada, baja junto a la pared, sobre soportes viejos de madera. Las labores ya no tienen casilleros ni cajas metálicas: solo cajones de madera con herrajes corroídos.')
compare('Geología: roca natural vs excavada', 'g_abertura', 'g_abertura',
        'Las cavidades naturales (abertura, caverna, laguna) usan otra roca: más gris y lavada. En las labores excavadas aparecen manchas ocre de hierro que chorrean desde fracturas. Las estalactitas quedan solo en cavidades naturales y tienen color de calcita.')
compare('Humedad, calcita y agua por zona', 'g_inundado', 'g_inundado',
        'Sobre el agua hay costras blancas de calcita, coladas bajo los goteos y roca más oscura y brillante. El agua del túnel es parda y turbia con sedimento; la de la laguna es oscura, limpia y casi inmóvil.')
compare('Caverna', 'g_caverna', 'g_caverna', 'Estalactitas de calcita y roca natural distinta a la de las labores.')
single('Cajones que se abren', 'r3_cajon_abierto',
       'Al rebuscar un cajón de madera, la tapa se abre de verdad (con bisagra) y queda abierta; los casilleros de la mina abren su puerta. Cada mueble tiene su sonido.')
compare('Casilleros de la base', 'g_casilleros', 'r3_casilleros',
        'Los casilleros de la estación ya no tienen óxido: acero pintado en uso, con rayones, hollín y grasa. El óxido quedó para el refugio y las zonas viejas. Junto a ellos hay un perchero atornillado al muro con chaquetas, y en el corcho el procedimiento de ingreso.')
single('Terminal de control', 'r3_terminal',
       'En la consola hay un terminal de fósforo ámbar con secciones INBOX / REPORTES / MAPAS / INCIDENTES / PERSONAL y seis entradas cortas: orden de salida de la brigada R-07, hallazgo no documentado, nota de la geóloga, plano oficial, registro de 03:10 a 03:14 y nómina del turno C.')
single('Entrada del terminal', 'r3_terminal_doc',
       'Cada entrada se lee en pocos segundos y genera dudas sin revelar nada sobrenatural. Se navega con A/D, W/S, E y ESC.')
single('Mochila más material', 'r3_mochila_item',
       'La mochila usa lona con relieve y correas gastadas. El panel es de lona cosida con remaches. El objeto elegido aparece en 3D girando sobre la mochila abierta; se modelaron los 13 objetos del inventario.')
compare('Robots con historia material', 'det_robot', 'g_zona_carga',
        'Pintura y blindaje con hollín y rayones, etiqueta de inventario y mantenimiento en el pecho, barro en los pies.')
c.save()
print('PDF', OUT)
