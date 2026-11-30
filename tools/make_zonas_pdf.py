"""BERILOZ_Zonas_Objetos_Mecanicas.pdf: cada zona del juego con su captura real, que objetos hay, que se puede
hacer y que pasa; la lista de objetos del juego; las mecanicas actuales y las que se podrian agregar.
Uso: python tools/make_zonas_pdf.py   (usa renders/juego_*.png de las pruebas --mina640, --pasillo, --menu)
"""
import os
from reportlab.lib.pagesizes import A4, landscape
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
from reportlab.lib.colors import HexColor
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')
OUT = os.path.join(ROOT, 'BERILOZ_Zonas_Objetos_Mecanicas.pdf')
F = os.path.join(ROOT, 'RECURSOS', 'fuentes')
pdfmetrics.registerFont(TTFont('Barlow', os.path.join(F, 'Barlow-Medium.ttf')))
pdfmetrics.registerFont(TTFont('BarlowB', os.path.join(F, 'Barlow-Bold.ttf')))
pdfmetrics.registerFont(TTFont('BarlowC', os.path.join(F, 'BarlowCondensed-SemiBold.ttf')))
pdfmetrics.registerFont(TTFont('BarlowCB', os.path.join(F, 'BarlowCondensed-Bold.ttf')))
W, H = landscape(A4)
INK = HexColor('#1E2222')
ACC = HexColor('#8E2A22')
SOD = HexColor('#C99B50')
MUT = HexColor('#5E625F')
BG = HexColor('#F3F0E9')
c = canvas.Canvas(OUT, pagesize=(W, H))
c.setTitle('BERILOZ - Zonas, objetos y mecánicas')
page = [0]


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


def block(x, y, text, size=10, width=300, font='Barlow', color=INK, lead=1.4):
    c.setFont(font, size)
    c.setFillColor(color)
    for ln in wrap(text, font, size, width):
        c.drawString(x, y, ln)
        y -= size * lead
    return y


def bullets(x, y, items, size=9.5, width=300, color=INK):
    for it in items:
        c.setFillColor(ACC)
        c.circle(x + 2.5, y + 3, 1.6, stroke=0, fill=1)
        y = block(x + 10, y, it, size, width - 10, 'Barlow', color, 1.35) - 2
    return y


def new_page(section=''):
    if page[0] > 0:
        c.showPage()
    page[0] += 1
    c.setFillColor(BG)
    c.rect(0, 0, W, H, stroke=0, fill=1)
    c.setFillColor(ACC)
    c.rect(0, H - 5, W, 5, stroke=0, fill=1)
    c.setFont('BarlowC', 8)
    c.setFillColor(MUT)
    c.drawString(36, 18, 'BERILOZ  ·  Zonas, objetos y mecánicas  ·  16-11-2026')
    c.drawRightString(W - 36, 18, '%s   %d' % (section, page[0]))


def title(t, sub=''):
    c.setFont('BarlowCB', 26)
    c.setFillColor(INK)
    c.drawString(36, H - 52, t)
    if sub:
        c.setFont('Barlow', 10.5)
        c.setFillColor(MUT)
        c.drawString(36, H - 70, sub)


def img(name, x, y, w, h=None):
    p = os.path.join(R, 'juego_%s.png' % name)
    if not os.path.exists(p):
        c.setFillColor(HexColor('#DDD8CE'))
        c.rect(x, y, w, h or w * 0.5625, stroke=0, fill=1)
        return
    ir = ImageReader(p)
    iw, ih = ir.getSize()
    h = h or w * ih / iw
    c.drawImage(ir, x, y, w, h)
    c.setStrokeColor(HexColor('#2A2A2A'))
    c.setLineWidth(0.5)
    c.rect(x, y, w, h, stroke=1, fill=0)


ZONES = [
    ('Estación del pique', 'm_llegada', 'm_jaula',
     'Llegada al nivel -640 en la jaula 1, que queda detenida con la reja cerrada. Sin energía: solo luces de emergencia a batería y la lámpara del casco.',
     ['Jaula 1 con malla, guías y su luz a batería', 'Puesto del señalero: teléfono del pique, tablero de señales, registro de la jaula', 'Estante de autorrescatadores, extintor, gabinete de incendio', 'Plano de evacuación del -640 y cartel de uso de casco', 'Carga en tarima esperando subir, tambores'],
     ['La jaula cruje y su luz se corta cuando uno se aleja', 'El teléfono suena una vez al volver; si contestas, hay alguien respirando', 'Nota: registro de la jaula (nadie anotó la subida del turno)']),
    ('Galería de transporte', 'm_galeria_n_luz', 'm_cruce_luz',
     'La columna del nivel: 84 m de galería con hormigón proyectado, malla y pernos, que conecta todas las salas.',
     ['Ducto de ventilación colgado con flejes', 'Cañerías de aire (amarilla) y agua (azul) en ménsulas; en cada abertura suben y cruzan por el techo', 'Cable de poder en colgadores, luminarias LED de red cada 9 m', 'Huellas de scoop en el barro y cuneta de drenaje', 'Letreros direccionales y marcas de topografía en spray'],
     ['Pasos que repiten los tuyos en el tramo sur y se callan si te detienes', 'Con energía, el tramo del cruce se apaga dos segundos cuando pasas']),
    ('Taller de mantención', 'm_taller_luz', 'm_scoop',
     'Sala de 15 x 15 m donde está el scoop LHD-06 en mantención.',
     ['Scoop LHD articulado con balde apoyado, cabina con ROPS, botellas contra incendio, faros', 'Viga con tecle (carga máx. 5 t), neumático de repuesto, batea antiderrame con tambores', 'Banco de trabajo, panel de herramientas, estante con repuestos', 'Chaqueta con el GPS, picota moderna, cizalla', 'Orden de trabajo del scoop (Kobel nota interferencia cerca de G7)'],
     ['Al entrar se cae un casco del estante', 'Se consiguen: picota, cizalla, cinta, fusible, GPS']),
    ('Comedor y gruta de Santa Bárbara', 'm_gruta', 'm_comedor_e',
     'Comedor subterráneo con la gruta de la santa patrona de los mineros.',
     ['Dos mesas con bancas y sillas, loncheras, termo, café todavía tibio (vapor)', 'Mesón con microondas y hervidor, refrigerador y dispensador conectados a un enchufe en el muro', 'Casilleros con el nombre de cada uno del turno C', 'Tablero "214 días sin accidentes" con el 5 tirado en el piso', 'Gruta: imagen de yeso, velas encendidas, flores de plástico, cascos dejados'],
     ['La radio de la mesa habla sola: es Paz, desde más allá de la frente', 'Notas: aviso del supervisor Galen y la nota de Paz a su mamá']),
    ('Cruce 4 y cámara refugio', 'm_refugio', 'm_cruce',
     'El cruce reparte hacia el refugio, la subestación, geología, el polvorín y la galería 7.',
     ['Cámara refugio de acero naranja (20 personas, 36 h) con puerta, visor, intercomunicador, baliza', 'Mano de barro en la puerta, control mensual del refugio', 'Camilla y botiquín en el cruce'],
     ['Golpes metálicos desde dentro del refugio que se cortan en seco cuando llegas', 'La puerta está trabada por dentro y nadie responde']),
    ('Subestación y ventilador', 'm_subest', 'm_vent_luz',
     'Aquí se repone la energía del nivel.',
     ['Transformador 6,6 kV, tableros, bandejas de cables, alfombra dieléctrica', 'Candado y tarjeta de bloqueo de Á. Litvak (03:05) en el alimentador', 'Bitácora eléctrica de Litvak, cartel de bloqueo y etiquetado', 'Ventilador axial principal con rejilla y patín, al fondo de su galería'],
     ['Hay que cortar el candado con la cizalla y puentear con un empalme (cable + cinta)', 'Al reponer: las luces se prenden por tramos, el ventilador arranca y la puerta de G7 sube']),
    ('Sumidero', 'm_sumidero', None,
     'Sala inundada (agua a la rodilla y un pozo al torso) con las bombas de achique paradas.',
     ['Plataforma de rejilla, dos bombas sumergibles con su manguera', 'Caja de herramientas con el cable de cobre', 'Aviso de las bombas: el agua sube tibia y con olor a hierro'],
     ['Algo chapotea detrás de ti en el pozo']),
    ('Container de geología y polvorín', 'm_geologia', 'm_polvorin',
     'La oficina de Opalinski y la bodega de explosivos.',
     ['Container con escritorio, notebook, estante de bandejas de testigos', 'Mesa con testigos de berilo rojo y la caja sellada BRL-Z (tibia)', 'Cuaderno de Opalinski y el correo impreso de Cinabar', 'Polvorín: reja, estantes con cajas de explosivo (falta una), registro de retiro'],
     ['El registro del polvorín tiene una firma que no es de nadie del turno']),
    ('Galería 7 y la caverna', 'm_caverna', 'm_laguna',
     'Tras la puerta de ventilación, la galería 7 rompió una caverna natural.',
     ['Lámparas de casco tiradas que marcan el camino (una se apaga al llegar)', 'Chaqueta y casco colgados de una cañería: de lejos parece alguien parado', 'Laguna oscura, paso con agua a la rodilla y un hoyo al torso, barro', 'Estalactitas y estalagmitas, cuerda guía en postes, foco a batería, casco flotando, una bota hundida en el barro'],
     ['Huellas de bota que van todas hacia la frente']),
    ('Frente de la galería 7', 'm_perfo', 'm_tapon',
     'Donde se hizo la tronadura de las 03:10.',
     ['PERFO-2 aplastado por un planchón, con fluido hidráulico y chispas', 'Caja negra de PERFO-2 (se reproduce su registro)', 'Libreta de Paz en el piso, spray NO PASAR sobre la grieta', 'Rocas sueltas que tapan una grieta con aire frío y brillo rojo'],
     ['Se pican las rocas con la picota para abrir la grieta']),
    ('La grieta', 'm_grieta', 'm_camara',
     'Un paso bajo y largo que se cruza agachado, con cristales de berilo rojo que laten.',
     ['Cristales hexagonales de berilo cada vez más grandes', 'Viento frío, vaho visible al respirar, la lámpara titila', 'Cámara natural con un hueco y una escalera de madera muy vieja'],
     ['A mitad de camino la grieta se derrumba detrás: no hay vuelta', 'La escalera lleva a la zona 2 (por ahora el mapa de prueba del monstruo)']),
]

ITEMS = [('Barra de cereal', 'Comida, quita el hambre'), ('Botella de agua', 'Bebida, quita la sed'), ('Pila', 'Pieza, con fusible arma una celda'),
         ('Fusible', 'Pieza'), ('Cable', 'Pieza, con cinta arma un empalme'), ('Cinta aislante', 'Pieza'), ('Empalme eléctrico', 'Repara el alimentador'),
         ('Carcasa + celda', 'Arman el analizador de gases'), ('Analizador', 'Mide O2 y CH4 en pantalla'), ('GPS minero', 'Mapa del nivel (M)'),
         ('Picota moderna', 'Rompe rocas sueltas (Q / clic)'), ('Cizalla', 'Corta candados'), ('Dinamita y mechero', 'Zona 2: abrir el derrumbe'),
         ('Chatarra, bengala', 'Sin uso todavía')]

MECH = ['Exploración en primera persona con lámpara de casco (F), agacharse (CTRL / C), correr con aliento',
        'Agua por profundidad: tobillo, rodilla y torso frenan distinto; barro con huellas',
        'Mochila 3D (TAB) con tres bolsillos, usar (E) y combinar piezas (C)',
        'Notas de papel que se leen en grande con la letra de quien las escribió',
        'Robots con diálogo, guardia con clave de acceso, terminal con correos y registros',
        'Energía del nivel: candado, empalme y reposición por tramos',
        'Picota contra rocas que se parten con física; derrumbes; paso agachado',
        'Eventos de tensión sin monstruo (golpes, radio, pasos, luces, teléfono)',
        'Zona 2 de prueba: IA del monstruo, cajones para esconderse, dinamita']

IDEAS = ['Radio de mano: canal 4 con la voz de Paz que guía (y que al final resulta ser Beriloz imitándolo)',
         'Fichas del turno C: recuperar las fichas de los cuerpos y colgarlas en el tablero al final',
         'Batería de la lámpara que se gasta; pilas y celdas como recurso escaso',
         'Cámara de fotos o casco con cámara: fotografiar pruebas para Cinabar o para la Asociación',
         'Minero cristalizado vivo: decisión moral sin respuesta correcta',
         'Gas: zonas con CO o poco O2 que el analizador marca y obligan a usar el autorrescatador',
         'Socavón colonial de 1741 con el diario de Fray Tomás',
         'Escuchar a través de la roca (mantener E contra un muro): golpes del otro lado',
         'Sello: final con dinamita para volver a cerrar la geoda mientras Beriloz persigue']


def cover():
    new_page('Portada')
    img('menu_tablero', 0, 0, W, H)
    c.setFillColor(HexColor('#000000'))
    c.setFillAlpha(0.45)
    c.rect(0, 0, W * 0.48, H, stroke=0, fill=1)
    c.setFillAlpha(1)
    c.setFont('BarlowCB', 54)
    c.setFillColor(HexColor('#EEE9DE'))
    c.drawString(48, H - 170, 'B E R I L O Z')
    c.setFillColor(ACC)
    c.rect(50, H - 186, 70, 3, stroke=0, fill=1)
    c.setFont('BarlowC', 16)
    c.setFillColor(HexColor('#E0D8C8'))
    c.drawString(50, H - 214, 'Zonas, objetos y mecánicas del juego')
    block(50, H - 250, 'Estado al 16 de noviembre de 2026, después del rework del nivel -640. Cada zona tiene su captura del juego real, lo que hay dentro, lo que se puede hacer y lo que pasa. Al final: los objetos, las mecánicas actuales y las que se podrían agregar.', 11, 330, 'Barlow', HexColor('#DCD4C4'))


def lore():
    new_page('Historia')
    title('La historia en una página', 'Berilios-Z, el berilo rojo y lo que encontró la tronadura')
    y = H - 100
    y = block(36, y, 'Año 2071. La mina Santa Bárbara la opera Berilios-Z. Oficialmente se saca cobre, pero en la galería 7 del nivel -640 el turno C sigue una veta de berilo rojo que la empresa llama BRL-Z y declara como cobre ante el Estado.', 11, 420)
    y = block(36, y - 8, 'El berilo rojo es el sello de un abismo. Debajo duerme Beriloz, un demonio encerrado y "preparado para la hora" en que Dios liberará a los demonios en el Apocalipsis. La tronadura de las 03:10 rompió el sello antes de tiempo. A las 03:12 se cortó todo: radio, telemetría y cámaras.', 11, 420)
    y = block(36, y - 8, 'El jugador es el jefe de mina, el primero en llegar a las 03:31. Arriba lo reciben los robots de faena; abajo lo esperan las pistas de lo que pasó.', 11, 420)
    c.setFont('BarlowCB', 14)
    c.setFillColor(INK)
    c.drawString(490, H - 100, 'El turno C')
    bullets(490, H - 120, ['R. Galen, supervisor', 'S. Opalinski, geóloga (sabía lo que era el berilo)', 'J. Talbot, operador', 'A. Kobel, mecánico', 'T. Paz, ayudante en su primer mes (su voz sale por la radio)', 'Á. Litvak, eléctrica (bloqueó el alimentador a las 03:05)', 'PERFO-2, robot perforador', 'Ing. Elías Cinabar, Berilios-Z: pregunta por las muestras antes que por la gente'], 10, 300)


def flow():
    new_page('Recorrido')
    title('Recorrido del nivel -640', 'De la jaula a la grieta, en orden')
    steps = ['Bajar en la jaula: todo a oscuras, solo emergencia', 'Recorrer la galería y las salas: notas, radio, golpes en el refugio',
             'La puerta de ventilación de G7 no abre sin energía', 'Taller: picota y cizalla. Sumidero: cable. Taller o casilleros: cinta',
             'Mochila: cable + cinta = empalme', 'Subestación: cortar el candado de Litvak y puentear el alimentador',
             'Se prenden las luces, arranca el ventilador, sube la puerta G7', 'Galería 7 y caverna: agua, barro, estalactitas, cuerda guía',
             'Frente: PERFO-2, la caja negra, la libreta de Paz', 'Picar las rocas que tapan la grieta', 'Cruzar la grieta agachado; se derrumba detrás',
             'Bajar por la escalera de madera a la zona 2']
    y = H - 100
    for i, st in enumerate(steps):
        c.setFillColor(ACC)
        c.circle(46, y + 3.5, 8, stroke=0, fill=1)
        c.setFont('BarlowCB', 10)
        c.setFillColor(HexColor('#FFFFFF'))
        c.drawCentredString(46, y, str(i + 1))
        block(62, y, st, 11, 330)
        y -= 34
    img('m_caverna_agua', 420, 250, 380)
    img('m_galeria_n_luz', 420, 40, 380)


def zone_pages():
    for (name, a, b, desc, objs, events) in ZONES:
        new_page(name)
        title(name)
        img(a, 36, H - 330, 420)
        if b:
            img(b, 36, 40, 420)
        x = 480
        y = block(x, H - 100, desc, 11, 320)
        c.setFont('BarlowCB', 13)
        c.setFillColor(INK)
        c.drawString(x, y - 10, 'Qué hay')
        y = bullets(x, y - 28, objs, 9.5, 320)
        c.setFont('BarlowCB', 13)
        c.setFillColor(INK)
        c.drawString(x, y - 10, 'Qué pasa / qué se hace')
        bullets(x, y - 28, events, 9.5, 320)


def items_page():
    new_page('Objetos')
    title('Objetos del inventario', 'Se ven en 3D dentro de la mochila abierta')
    img('ui_mochila_2', 36, 160, 420)
    y = H - 100
    for (n, d) in ITEMS:
        c.setFont('BarlowCB', 11)
        c.setFillColor(INK)
        c.drawString(480, y, n)
        c.setFont('Barlow', 10)
        c.setFillColor(MUT)
        c.drawString(620, y, d)
        y -= 22
    img('ui_nota_2', 36, 20, 200)


def mech_page():
    new_page('Mecánicas')
    title('Mecánicas actuales y propuestas')
    c.setFont('BarlowCB', 14)
    c.setFillColor(INK)
    c.drawString(36, H - 100, 'Lo que ya funciona')
    bullets(36, H - 120, MECH, 10, 360)
    c.setFont('BarlowCB', 14)
    c.drawString(430, H - 100, 'Lo que se podría agregar')
    bullets(430, H - 120, IDEAS, 10, 370, ACC)


cover()
lore()
flow()
zone_pages()
items_page()
mech_page()
c.save()
print('PDF', OUT, page[0], 'paginas')
