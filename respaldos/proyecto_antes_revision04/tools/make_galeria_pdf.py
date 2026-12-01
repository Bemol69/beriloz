"""Galeria grande del estado actual: una captura del juego por pagina, a pagina completa.
Uso: python tools/make_galeria_pdf.py  (antes: godot --path godot res://game/game.tscn -- --autotest --galeria  y los demas modos)
"""
import os
from PIL import Image
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
from reportlab.lib.colors import HexColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')
OUT = os.path.join(ROOT, 'BERILOZ_Galeria_Estado_Actual.pdf')
W, H = 1280, 820          # pagina panoramica: la imagen 1280x720 ocupa todo el ancho
SODIO = HexColor('#C99B50')

SECTIONS = [
    ('Menú y cinemática', [
        ('menu_tablero', 'Menú principal', 'Tablero de control de fichas del turno C. Opciones legibles abajo a la izquierda; la ampolleta se mece y mueve las sombras.'),
        ('menu_ajustes', 'Ajustes', 'La cámara se acerca al portapapeles colgado de su clavo. Barras de volumen e interruptor de pantalla completa.'),
        ('prologo', 'Cinemática', 'La cámara retrocede desde la frente de tronadura con la luz de un casco.'),
        ('prologo_galerias', 'Cinemática: las galerías', 'Detrás de la frente había labores que no figuran en los planos.'),
    ]),
    ('Estación operativa (sala inicial)', [
        ('g_sala_general_so', 'Vista general desde el control', 'Los cuatro sectores, los tres robots y la infraestructura del techo: vigas, malla, bandejas de cables, ducto y luminarias.'),
        ('g_sala_general_ne', 'Vista general desde el comedor', 'Zona de carga demarcada, la compuerta a la izquierda y la jaula de acceso al fondo.'),
        ('g_sala_general_se', 'Vista desde la salida', 'Hacia el comedor y los casilleros.'),
        ('g_sala_general_no', 'Vista desde los casilleros', 'Hacia el control y la salida.'),
        ('g_casilleros', 'A · Casilleros y EPP', 'Seis casilleros con distinto estado, banca, botas, guantes, carteles de EPP y extintor.'),
        ('casillero_abierto', 'Casillero 03 abierto', 'Las puertas se abren con su propio sonido.'),
        ('g_comedor_mesa', 'B · Mesa del comedor', 'Rayones, anillos de café, termos, tazas, lonchera, libreta de turnos y migas.'),
        ('g_cocina', 'B · Mesón y cocina', 'Refrigerador que se abre y zumba, microondas con el reloj en 03:12, hervidor, lavaplatos y dispensador.'),
        ('det_chicle', 'Bajo la mesa', 'Un chicle pegado.'),
        ('g_control_consola', 'C · Consola de control', 'Monitores (cámaras sin señal, telemetría), radio con micrófono y tablero de ventilación.'),
        ('g_control_mapas', 'C · Planos y tablero eléctrico', 'Plano de papel con labores a lápiz, plano digital oficial y tablero eléctrico que se abre.'),
        ('det_reloj', 'Reloj de pared', 'Sigue andando durante la partida.'),
        ('g_taller_banco', 'D · Banco de mantenimiento', 'Cajones que se abren, panel de herramientas, aceite y virutas.'),
        ('g_zona_carga', 'D · Zona de carga y robots', 'Contenedores rotulados, tambor y cajas; los robots echan vapor por sus chimeneas.'),
        ('g_carga_cargador', 'Cargador y jaula de acceso', 'Cargador de lámparas con baterías y la reja por donde llegó la brigada.'),
        ('g_canerias', 'Cañerías de agua y aire', 'Entran por el muro y bajan a su válvula y manómetro, junto al acceso.'),
        ('det_filtracion', 'Filtración', 'Mancha de humedad y goteo en la junta de la cañería.'),
        ('det_huellas', 'Huellas de barro', 'Entran desde la salida y van hacia el casillero 05.'),
        ('det_robot', 'Robots', 'TOPO-3, MULA-7 y CAPATAZ U-1 con el modelo nuevo.'),
        ('g_techo_servicios', 'Techo', 'Vigas, malla con pernos, bandejas portacables con su carga y el ducto de ventilación.'),
        ('evento_retumbo', 'Evento: retumbo', 'Cae polvo del techo y la cámara tiembla; los robots miran hacia el pique.'),
        ('g_compuerta', 'Compuerta abierta', 'Hoja industrial con franjas, baliza ámbar y corredor hacia el pique.'),
        ('g_pique', 'Sala del pique', 'Escotilla con barandas y escalera hacia el nivel -640.'),
    ]),
    ('Sistemas', [
        ('mochila', 'Mochila 3D', 'Se saca de la espalda; a la izquierda los objetos y a la derecha la etiqueta del seleccionado.'),
        ('dialogo', 'Diálogo por radio', 'Subtítulo sobrio con el nombre de quien habla y su vúmetro.'),
        ('pausa', 'Pausa', 'El mundo sigue atenuado detrás.'),
        ('gps', 'GPS', 'Muestra solo lo recorrido y lo oficial; las labores antiguas no aparecen hasta pisarlas.'),
        ('torso', 'Agua al torso', 'Movimiento lento y capa de vadeo; quieto no hay pasos ni ondas.'),
    ]),
    ('Nivel -640', [
        ('g_estacion', 'Estación del pique', 'Llegada al nivel -640: vía, ducto y cañería hacia la galería de transporte.'),
        ('g_apartadero', 'Apartadero', 'La vagoneta cargada en su tramo de vía con topes, fuera de la ruta.'),
        ('g_galeria', 'Galería de transporte', 'Vía, ducto galvanizado colgado, cañería con bridas y luminarias antiguas con su cable.'),
        ('g_refugio', 'Refugio', 'Más desgaste y menos recursos que la base.'),
        ('g_labor', 'Labores antiguas', 'Marcos de madera A/B/C con cuñas y tirantes.'),
        ('g_abertura', 'Abertura natural', 'Paso estrecho entre la excavación y la roca natural, con altura libre suficiente.'),
        ('g_inundado', 'Tramo inundado', 'El agua sube hasta el torso; orillas húmedas.'),
        ('humedad_muro2', 'Orilla: roca mojada', 'Franja húmeda irregular pegada al nivel del agua.'),
        ('g_barro', 'Barro', 'Transición gradual entre tierra y barro, con huellas.'),
        ('g_caverna', 'Caverna', 'Gran volumen, estalactitas y foco de faena sobre trípode.'),
        ('g_laguna', 'Laguna', 'Agua quieta bajo la caverna.'),
        ('g_taller_mina', 'Taller del GPS', 'Puesto de mantenimiento con bastidor, panel apernado, lámpara, estante y la chaqueta con el GPS.'),
        ('g_tronadura', 'Frente de tronadura', 'Cerramiento con postes, cintas tensadas y el cartel apernado; derrumbe detrás.'),
    ]),
]

c = canvas.Canvas(OUT, pagesize=(W, H))
c.setTitle('BERILOZ - Galería del estado actual')
# portada
cover = Image.open(os.path.join(R, 'juego_g_sala_general_so.png')).convert('RGB')
c.drawImage(ImageReader(cover), 0, 0, W, H)
c.setFillColor(HexColor('#000000'))
c.setFillAlpha(0.6)
c.rect(0, 0, W, 170, stroke=0, fill=1)
c.setFillAlpha(1)
c.setFillColor(HexColor('#F2E6CC'))
c.setFont('Helvetica-Bold', 44)
c.drawString(50, 100, 'BERILOZ · Galería del estado actual')
c.setFont('Helvetica', 18)
c.drawString(50, 66, 'Capturas tomadas dentro del juego (Godot 4.7, 1280x720) · 12 de noviembre de 2026')
count = 0
for sec, shots in SECTIONS:
    c.showPage()
    c.setFillColor(HexColor('#15171A'))
    c.rect(0, 0, W, H, stroke=0, fill=1)
    c.setFillColor(SODIO)
    c.rect(50, H / 2 - 4, 6, 60, stroke=0, fill=1)
    c.setFillColor(HexColor('#F2E6CC'))
    c.setFont('Helvetica-Bold', 40)
    c.drawString(72, H / 2 + 14, sec)
    c.setFont('Helvetica', 16)
    c.setFillColor(HexColor('#A9A39A'))
    c.drawString(72, H / 2 - 14, '%d imágenes' % len(shots))
    for name, title, desc in shots:
        path = os.path.join(R, 'juego_%s.png' % name)
        if not os.path.exists(path):
            print('falta', name)
            continue
        c.showPage()
        c.setFillColor(HexColor('#15171A'))
        c.rect(0, 0, W, H, stroke=0, fill=1)
        im = Image.open(path).convert('RGB')
        c.drawImage(ImageReader(im), 0, H - 720, 1280, 720)
        c.setFillColor(SODIO)
        c.rect(30, 30, 4, 56, stroke=0, fill=1)
        c.setFillColor(HexColor('#F2E6CC'))
        c.setFont('Helvetica-Bold', 22)
        c.drawString(46, 64, title)
        c.setFillColor(HexColor('#C9C3B5'))
        c.setFont('Helvetica', 14)
        c.drawString(46, 38, desc)
        c.setFont('Helvetica', 11)
        c.setFillColor(HexColor('#7E7A72'))
        c.drawRightString(W - 30, 38, sec)
        count += 1
c.save()
print('PDF', OUT, count, 'imágenes')
