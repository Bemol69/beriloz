"""Genera BERILOZ_Informe_Rediseno.pdf: zonas del juego con capturas reales y el procedimiento de modelado 3D.
Uso: python tools/make_informe_pdf.py   (usa las capturas de renders/ generadas por las pruebas automaticas)
"""
import os
from PIL import Image
from reportlab.lib.pagesizes import A4, landscape
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
from reportlab.lib.colors import HexColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')
OUT = os.path.join(ROOT, 'BERILOZ_Informe_Rediseno.pdf')
W, H = landscape(A4)
INK = HexColor('#252C2C')
SODIO = HexColor('#C99B50')
MUTED = HexColor('#5E625F')
BG = HexColor('#F4F1EA')

c = canvas.Canvas(OUT, pagesize=(W, H))
c.setTitle('BERILOZ - Informe del rediseño')
page_no = [0]


def wrap(text, font, size, width):
    lines = []
    for para in text.split('\n'):
        words = para.split(' ')
        cur = ''
        for w in words:
            t = (cur + ' ' + w).strip()
            if c.stringWidth(t, font, size) <= width:
                cur = t
            else:
                lines.append(cur)
                cur = w
        lines.append(cur)
    return lines


def text_block(x, y, text, size=10.5, width=300, font='Helvetica', color=INK, lead=1.38):
    c.setFont(font, size)
    c.setFillColor(color)
    for ln in wrap(text, font, size, width):
        c.drawString(x, y, ln)
        y -= size * lead
    return y


def new_page(section=''):
    if page_no[0] > 0:
        c.showPage()
    page_no[0] += 1
    c.setFillColor(BG)
    c.rect(0, 0, W, H, stroke=0, fill=1)
    c.setFillColor(SODIO)
    c.rect(0, H - 6, W, 6, stroke=0, fill=1)
    c.setFont('Helvetica', 8)
    c.setFillColor(MUTED)
    c.drawString(36, 20, 'BERILOZ · Informe del rediseño de la primera sala y la mina · 12-11-2026')
    c.drawRightString(W - 36, 20, '%s   %d' % (section, page_no[0]))


def title(t, sub=''):
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 22)
    c.drawString(36, H - 48, t)
    if sub:
        c.setFont('Helvetica', 11)
        c.setFillColor(MUTED)
        c.drawString(36, H - 66, sub)


def img(path, x, y, w, h=None, border=True):
    if not os.path.exists(path):
        return y
    im = Image.open(path)
    ar = im.height / im.width
    if h is None:
        h = w * ar
    else:
        w2 = h / ar
        if w2 < w:
            x += (w - w2) / 2
            w = w2
        else:
            h = w * ar
    c.drawImage(ImageReader(im.convert('RGB')), x, y - h, w, h)
    if border:
        c.setStrokeColor(HexColor('#C9C3B5'))
        c.setLineWidth(0.6)
        c.rect(x, y - h, w, h, stroke=1, fill=0)
    return y - h


def zone(name, file, desc, section='Zonas'):
    new_page(section)
    title(name)
    bottom = img(os.path.join(R, file), 36, H - 80, 560, 330)
    text_block(612, H - 92, desc, 10.5, 196)


# ------------------------------------------------------------------ portada
new_page('Portada')
img(os.path.join(R, 'juego_menu_tablero.png'), 0, H - 6, W, H - 6, border=False)
c.setFillColor(HexColor('#000000'))
c.setFillAlpha(0.62)
c.rect(0, 0, W, 150, stroke=0, fill=1)
c.setFillAlpha(1)
c.setFillColor(HexColor('#F2E6CC'))
c.setFont('Helvetica-Bold', 30)
c.drawString(40, 100, 'BERILOZ · Informe del rediseño')
c.setFont('Helvetica', 13)
c.drawString(40, 76, 'Primera sala, mina, sistemas, menú, cinemática y procedimiento de modelado 3D')
c.setFont('Helvetica', 10)
c.drawString(40, 56, 'Capturas tomadas del juego en Godot 4.7 (pruebas automáticas) · 12 de noviembre de 2026')

# ------------------------------------------------------------------ resumen
new_page('Resumen')
title('Qué se hizo', 'Siguiendo BERILOZ_Plan_Rediseno_Primera_Sala_y_Mina.docx y los pedidos durante la sesión')
items = [
    ('Sala inicial nueva', '14 x 10 m en cuatro sectores (casilleros, comedor, control, mantenimiento), muros de shotcrete, roca vista y paneles, piso pintado con juntas, tránsito gastado y manchas solo donde se trabaja.'),
    ('Infraestructura con lógica', 'Cada luminaria cuelga de una bandeja, el ducto de ventilación tiene rejillas, el agua y el aire comprimido entran por pasamuros y llegan a válvulas y manómetros.'),
    ('Utilería modelada en Blender', '70 objetos (casilleros, refrigerador, microondas, consola, monitores, radio, banco con cajones, vagoneta, vía, marcos de madera A/B/C, luminarias, tuberías, robots, mochila...).'),
    ('Mochila 3D', 'TAB la saca de la espalda, el personaje baja la mirada, se abre el bolsillo (1/2/3 cambian de bolsillo físicamente) y el mundo no se pausa.'),
    ('Agua por profundidad', 'Tobillo, rodilla y torso con sonidos distintos, desaceleración gradual (1,9 a 0,8 m/s) y capa continua de vadeo al torso.'),
    ('Robots nuevos', 'Bípedos según tu referencia (casco-domo con franjas, núcleo en el pecho, chimeneas con vapor). Miran al jugador o a sus paneles con servos y pitidos.'),
    ('Detalles y eventos', 'Chicle bajo la mesa, migas, anillos de café, rayones, filtración con goteo, huellas embarradas hacia el casillero 05, reloj andando, polvo en la luz; radio del -640, cortes de luz, retumbos con polvo del techo.'),
    ('Menú y cinemática', 'Menú diegético: el tablero de control de fichas. Cinemática nueva que recorre las labores no documentadas sin cerrar el misterio.'),
    ('Gráficos e interfaz', 'Texturas reales CC0 (Poly Haven), 3D a resolución nativa, MSAA, oclusión ambiental, filtro PS2 suave. HUD, diálogos y pausa sobrios. Textos siempre sobre placas o papeles.'),
    ('Calidad', '100 FPS estables (tope del monitor) en sala y mina; MultiMesh redujo hasta 3x las llamadas de dibujo. Prueba de estrés de acciones simultáneas: 0 errores.'),
]
y = H - 96
for i, (h, d) in enumerate(items):
    x = 36 if i < 5 else 428
    yy = y - (i % 5) * 92
    c.setFillColor(SODIO)
    c.rect(x, yy - 4, 3, 16, stroke=0, fill=1)
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 12)
    c.drawString(x + 10, yy, h)
    text_block(x + 10, yy - 16, d, 9.5, 360)

# ------------------------------------------------------------------ zonas
zone('Menú principal: tablero de control de fichas', 'juego_menu_tablero.png',
     'En las minas cada trabajador cuelga su ficha de bronce al bajar y la devuelve al subir. Las fichas del turno C siguen en "INTERIOR MINA": nunca volvieron. Hay además una ficha 13 que no debería estar.\n\nLas opciones del menú son fichas en "SUPERFICIE". Para empezar, descuelgas tu ficha R-07 y la cuelgas del lado de la mina; la ampolleta parpadea y se corta.\n\nTodo es 3D en tiempo real: la ampolleta se mece y mueve las sombras, las fichas oscilan, hay polvo en el aire. Se usa con teclado o mouse.')
zone('Ajustes en el portapapeles', 'juego_menu_ajustes.png',
     'Al elegir AJUSTES la cámara se acerca al portapapeles colgado junto al tablero. Música, sonidos y pantalla completa se cambian con W/S y A/D, y ESC vuelve al tablero.')
zone('Cinemática', 'juego_prologo_galerias.png',
     'La cámara retrocede desde la frente de tronadura por las labores que no figuran en los planos, con la luz de un casco.\n\nEl texto separa decisión de hipótesis, como pide tu documento: el turno C seguía una veta, los instrumentos marcaban roca maciza, 03:10 tronadura, 03:12 se pierde la comunicación, detrás había galerías antiguas. "Nadie sabe quién las cavó. Ni por qué las abandonaron." No se revela nada sobrenatural.', 'Zonas')
zone('Sala inicial: llegada', 'juego_sala_entrada.png',
     'Llegas por la jaula de acceso (sur) y ves los cuatro sectores. Piso con juntas de corte cada 2 m, demarcación amarilla gastada donde más se pisa, desagüe con halo húmedo.\n\nArriba: vigas, malla de sostenimiento con pernos, dos bandejas portacables con su carga de cables de colores y el ducto de ventilación con rejillas.')
zone('A · Casilleros y EPP', 'juego_sala_casilleros.png',
     'Seis casilleros de la misma familia con distinto estado: 01 supervisor limpio, 02 mecánico usado, 03 operador entreabierto con chaqueta y botas, 04 geólogo con planos, 05 con el número cambiado y cerradura nueva (no abre), 06 vacío con un casco viejo.\n\nBanca, botas, guantes con nombre, señalética de EPP en carteles, extintor y tablero de turnos en corcho con papeles clavados.')
zone('B · Comedor', 'juego_sala_comedor.png',
     'Mesa metálica rayada con anillos de café, cuatro sillas distintas y una banca corrida, termos, tazas, lonchera, envoltorio y la libreta de turnos. Contra el muro: mesón con lavaplatos, hervidor, microondas con reloj parpadeando 03:12, refrigerador que se abre y zumba de forma intermitente, dispensador y basurero.\n\nLuz cálida (~3000 K) de luminarias tortuga.')
zone('C · Control y comunicaciones', 'juego_sala_control.png',
     'Consola con dos monitores que se encienden (cámaras sin señal y telemetría que cae a cero), radio con micrófono en espiral, tablero eléctrico que se abre ("G7 — NO TOCAR"), tablero de ventilación, plano de papel con labores dibujadas a lápiz y plano digital que solo muestra lo oficial.\n\nCAPATAZ U-1 mira los paneles o al jugador. Reloj de pared que sigue andando.')
zone('D · Mantenimiento y logística', 'juego_sala_taller.png',
     'Banco de trabajo con tres cajones que se abren, tornillo de banco, panel de herramientas de distintos tamaños, mancha de aceite y virutas en el piso. Cargador de lámparas, baterías, muestras de roca (una "pulida, casi lisa") y la zona de carga demarcada con contenedores rotulados.\n\nLas cañerías de agua (azul) y aire comprimido (amarillo) entran por pasamuros y bajan a válvulas y manómetro.')
zone('Salida a las galerías', 'juego_sala_salida.png',
     'La compuerta industrial con franjas de peligro sube al terminar el tutorial, con su sonido y una baliza ámbar que solo gira cuando la compuerta se mueve. Luz de transición más contrastada: se siente que se abandona la zona segura.')
zone('Corredor y compuerta', 'juego_compuerta.png',
     'Corredor de shotcrete con malla que lleva a la sala del pique. La hoja de la compuerta tiene colisión propia que sube con ella (la prueba de estrés confirma que no se atraviesa cerrada).')
zone('Sala del pique', 'juego_pique.png',
     'Roca vista, escotilla con barandas y escalera hacia el nivel -640. Las cañerías suben desde el nivel inferior por un ducto de servicio y cruzan el muro hacia la base.')
zone('Mochila 3D', 'juego_mochila.png',
     'La mochila (modelada en Blender: lona oscura, bandas reflectantes, bolsillos y botella lateral) se saca de la espalda en una curva por el costado. A la izquierda, la interfaz legible de objetos; a la derecha la etiqueta del objeto. 1/2/3 abren físicamente bolsillo frontal, compartimento principal u organizador. C marca y combina.')
zone('Detalles de cerca', 'juego_det_mesa.png',
     'Rayones y anillos de café como calcomanías (decals), migas sobre la mesa y bajo ella, tazas con café, la libreta. Bajo la mesa hay un chicle pegado. La sala debe verse usada y mantenida, no devastada.')
zone('Robots', 'juego_det_robot.png',
     'TOPO-3, MULA-7 y CAPATAZ U-1 con el nuevo modelo bípedo: casco-domo con franjas y foco, ojos y rejilla luminosa, núcleo en el pecho, chimeneas que echan vapor, cinturón con bolsillos de lona y rodilleras con franjas. Cada uno tiene su color de acento y voz.')
zone('Nivel -640 · Galería de transporte', 'juego_galeria_lampara.png',
     'Vía completa (rieles en I, durmientes, placas) en módulos de 3 m, vagoneta nueva cargada con mineral, ducto galvanizado colgado del techo, cañería con bridas y abrazaderas y luminarias antiguas con pantalla esmaltada y ampolleta visible. Roca escaneada real y piso de roca suelta.')
zone('Labores antiguas', 'juego_labor_antigua.png',
     'Marcos de madera de tres variantes (A/B/C) con cuñas, tirantes y tablones de techo; nunca iguales seguidos y con giros mínimos. Camino estrecho y no perfectamente recto.', 'Zonas')
zone('Refugio', 'juego_refugio.png',
     'Más desgaste y menos recursos que la base: casilleros oxidados, mesa vieja con bancas, termo volcado, una taza y un casco tirado.')
zone('Tramo inundado: agua al torso', 'juego_torso.png',
     'El piso cede en el tramo inundado: el agua llega al torso. La velocidad baja suavemente por umbrales (tobillo 0,88 · rodilla 0,66 · torso 0,42), no se puede correr y suena una capa continua de vadeo. Las ondas se generan alrededor del cuerpo incluso detenido.')
zone('Caverna y laguna', 'juego_caverna.png',
     'Gran escala vertical, estalactitas y estalagmitas, un foco de faena sobre trípode con su cable y goteo real con gotas que caen donde suena.')
zone('Frente de tronadura', 'juego_tronadura.png',
     'Derrumbe, cinta y letrero de peligro montado en su placa. Desde aquí parte la cinemática.')

# ------------------------------------------------------------------ procedimiento de modelado 3D
new_page('Modelado 3D')
title('Procedimiento de modelado 3D', 'Cómo se crean los modelos: todo por código en Blender, con herramientas reales y verificación visual')
steps = [
    ('1. Observar y describir', 'Antes de modelar se mira la referencia (foto, imagen tuya o documento) y se escribe una descripción por partes: medidas reales en metros, qué pieza se apoya en cuál, qué partes se mueven y de qué material es cada una.'),
    ('2. Construir con primitivas y modificadores', 'tools/build_props.py arma cada objeto con funciones propias: box() (cubo con Bevel para cantos de chapa o madera), cyl(), sphere(), shell() (cascarón con Solidify: tazas, contenedores, tolva), tube() (curva con grosor: cables, asas, cañerías curvas), torus(), array() (persianas, remaches, orificios) y boolean_cut() (lavaplatos, mitad del casco). Subdivision Surface para lona acolchada; Simple Deform para doblar tablones y dar forma de yugo.'),
    ('3. Unir y definir pivotes', 'join() aplica los modificadores, une las piezas en un solo objeto y deja el origen en la base. Las piezas móviles (puertas, cajones, tapas de la mochila, cabeza del robot) quedan como hijos con el pivote en su bisagra, para animarlas en Godot.'),
    ('4. Materiales por familia', 'Cada pieza recibe un material nombrado M_<familia> (M_frio, M_steel, M_wood, M_fabric, M_hazard...). No se pintan texturas en Blender: en Godot props.gd reemplaza cada familia por un material con texturas reales en proyección triplanar, así todos los objetos tienen la misma densidad de detalle.'),
    ('5. Exportar y revisar', 'Se exporta todo a godot/models/props.glb. Con "-- --tiles" se renderiza cada objeto por separado (renders/props/) para revisarlo de cerca y corregir antes de llevarlo al juego.'),
    ('6. Colocar en el juego', 'base.gd y level.gd llaman spawn("nombre", posición, giro) y, para cosas repetidas (vía, ductos, marcos), multi() que agrupa todas las copias en una MultiMesh. Luego se verifica en capturas reales del juego.'),
]
y = H - 96
for i, (h, d) in enumerate(steps):
    x = 36 if i < 3 else 428
    yy = y - (i % 3) * 150
    c.setFillColor(SODIO)
    c.rect(x, yy - 4, 3, 16, stroke=0, fill=1)
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 12)
    c.drawString(x + 10, yy, h)
    text_block(x + 10, yy - 17, d, 9.5, 360)

new_page('Modelado 3D')
title('Ejemplo: la vagoneta', 'Referencia de tu Word → descripción → modelo')
img(os.path.join(R, 'props', 'vagoneta.png'), 36, H - 84, 300)
text_block(356, H - 96, 'Descripción: tolva de chapa con costados inclinados (más angosta abajo), cantos superiores reforzados, nervios verticales y remaches; chasis de perfiles, topes y enganches en los extremos; soportes en A del eje de volteo; dos ejes con cuatro ruedas ferroviarias de pestaña interior y cinco rayos; trocha de 60 cm igual a la vía.\n\nCómo se hizo: la tolva es un cubo sin tapa (bmesh) con los vértices inferiores escalados, Solidify de 14 mm y Bevel de 6 cm; los nervios se inclinan con el mismo ángulo que la chapa; los remaches son una esfera con Array; cada rueda son cilindros biselados (llanta, pestaña, cubo) más cinco rayos rotados.\n\nEn el juego: se apoya sobre el módulo "via" de 3 m (rieles en I sobre durmientes) y lleva encima "carga_mineral" (esfera con Displace Voronoi).', 10, 440)

new_page('Modelado 3D')
title('Ejemplo: robot minero y mochila', 'Robot según tu imagen de referencia; mochila según la foto de tu Word')
img(os.path.join(R, 'juego_det_robot.png'), 36, H - 84, 250, 250)
img(os.path.join(R, 'props', 'mochila.png'), 300, H - 84, 250)
text_block(570, H - 96, 'Robot: piernas con botas y puntera de color, rodilleras y espinilleras con franjas (textura de peligro con desgaste), cadera con cinturón y siete bolsillos de lona, torso barril con placas, yugo de hombros con Simple Deform (Taper), pernos y núcleo luminoso, dos chimeneas con ventanillas y mangueras de cobre (curvas), brazos segmentados con manos de tres dedos. La cabeza es una pieza aparte con pivote en el cuello: ojos, rejilla y domo cortado con Boolean.\n\nMochila: cuerpo de lona con Bevel ancho + Subdivision (se ve acolchado), base reforzada, tirantes curvos, bolsillos laterales con botella; tapa principal, bolsillo frontal con bandas reflectantes y organizador, cada uno con su bisagra para abrirse en el juego.', 9.5, 236)

new_page('Modelado 3D')
title('Biblioteca de utilería (70 objetos)', 'Cada uno renderizado por separado para revisarlo')
tiles = sorted(f for f in os.listdir(os.path.join(R, 'props')) if f.endswith('.png'))
cols, size = 10, 74
for i, f in enumerate(tiles[:70]):
    x = 36 + (i % cols) * (size + 3)
    yy = H - 80 - (i // cols) * (size + 2)
    img(os.path.join(R, 'props', f), x, yy, size, size, border=False)
text_block(36, 52, 'Incluye: casilleros, banca, botas, guantes, casco, chaqueta, mesa, tres tipos de silla, termo, taza, lonchera, libreta, mesón con lavaplatos, microondas, refrigerador, hervidor, dispensador, basurero, consola, monitor, radio, tableros, mapas, banco de trabajo, panel de herramientas, contenedores, cargador, baterías, muestras, cajas (madera, metal, plástico, cartón), tambor, extintor, cuatro luminarias, bandeja, ducto, rejilla, tubo, codo, válvula, manómetro, abrazadera, caja de conexión, compuerta, reja, vagoneta, vía, tablones y marcos A/B/C, arco metálico, robot y mochila.', 8.5, 760)

# ------------------------------------------------------------------ recursos y pruebas
new_page('Recursos y pruebas')
title('Texturas, sonidos y pruebas')
y = text_block(36, H - 92, 'Texturas reales (Poly Haven, licencia CC0, dominio público): muro de roca, sendero de roca, concreto gastado, concreto rugoso, metal oxidado, chapa ondulada, madera rústica, barro, lona. tools/make_real_textures.py las lleva a la paleta del juego (ocre, pardo, sin tinte verde). El piso de la sala se pinta por coordenadas sobre concreto real (1 px = 1 cm).', 10, 360)
y = text_block(36, y - 10, 'Sonidos (Pixabay, licencia libre sin atribución obligatoria): comer, envoltorio, tapa de botella, beber, tragar, cierre de mochila, búsqueda en bolso, interruptor, cajón metálico, casillero, goteo de cueva, herramientas. Están en RECURSOS/pixabay con LICENCIA.txt. Más tus archivos de RECURSOS (puerta, mochila, pasos de la sala, agua al torso).', 10, 360)
y = text_block(36, y - 10, 'Atención: los decorados de texto ya no flotan; cada texto va sobre una placa con marco y pernos, en un papel o en un cartel.', 10, 360)
text_block(428, H - 92, 'Pruebas automáticas (godot --path godot res://game/game.tscn -- --autotest [modo]):\n\n• Recorrido completo: tutorial, compuerta, descenso y 20 vistas con FPS y llamadas de dibujo.\n• --bench: 100 FPS estables en cuatro vistas con niebla, SSAO y MSAA activos (tope del monitor, RX 580).\n• --agua: bandas de profundidad 0-1-2-3 vistas, velocidad gradual.\n• --estres: TAB repetido a media animación, teclas durante diálogos, pausa sobre inventario, rebuscar varias veces, eventos con la mochila abierta, empujar la compuerta cerrada, correr contra muros, muebles y robots → 0 errores.\n• --menu, --detalles, --mochila: capturas de menú, ajustes, cinemática y detalles.\n\nBug encontrado y corregido: la prueba de la pausa guardaba los volúmenes en tu configuración real; ahora las pruebas no escriben ajustes y se restauraron los valores por defecto.', 10, 370)

c.save()
print('PDF', OUT)
