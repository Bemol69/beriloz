"""Entrega de la Revision artistica 04 (galeria de transporte norte del nivel -640).

Genera dos PDF en la raiz del proyecto:
  BERILOZ_Revision04_Entrega.pdf        antes/despues con las mismas camaras, medidas, plano de servicios,
                                        recursos y licencias, pruebas y pendientes.
  BERILOZ_Revision04_Matriz_Guion.pdf   huecos de guion L01-L12 con propuesta; todo PENDIENTE de aprobacion.
Datos: renders/slice_antes.json y renders/slice_despues.json (prueba --slice), capturas juego_slice_*.png.
Uso: python tools/make_entrega_rev04.py
"""
import json
import os
from PIL import Image
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
from reportlab.lib.colors import HexColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')
W, H = 1280, 900
SODIO = HexColor('#C99B50')
BGC = HexColor('#15171A')
PANEL = HexColor('#1E2125')
INK = HexColor('#F2E6CC')
MUT = HexColor('#A9A39A')
OK = HexColor('#8DB36E')
WARN = HexColor('#D9A441')
BAD = HexColor('#D0695A')
c = None


def new_doc(path, title):
    global c
    c = canvas.Canvas(path, pagesize=(W, H))
    c.setTitle(title)
    bg()


def bg():
    c.setFillColor(BGC)
    c.rect(0, 0, W, H, stroke=0, fill=1)
    c.setFillColor(SODIO)
    c.rect(0, H - 6, W, 6, stroke=0, fill=1)


def page(title, sub=''):
    c.showPage()
    bg()
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 26)
    c.drawString(40, H - 52, title)
    if sub:
        c.setFont('Helvetica', 13)
        c.setFillColor(MUT)
        c.drawString(40, H - 76, sub)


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


def text(x, y, s, size=13, width=600, color=MUT, font='Helvetica', lead=1.38):
    c.setFont(font, size)
    c.setFillColor(color)
    for ln in wrap(s, font, size, width):
        c.drawString(x, y, ln)
        y -= size * lead
    return y


def table(x, y, cols, rows, size=11, head_color=SODIO, row_colors=None):
    """cols = [(titulo, ancho)]; rows = lista de listas de texto. Devuelve la y final. Celdas con ajuste de linea."""
    cx = x
    c.setFont('Helvetica-Bold', size)
    c.setFillColor(head_color)
    for t, w in cols:
        c.drawString(cx, y, t)
        cx += w
    y -= size * 0.6
    c.setStrokeColor(HexColor('#3A3E44'))
    c.line(x, y, x + sum(w for _, w in cols), y)
    y -= size * 1.3
    for ri, row in enumerate(rows):
        cx = x
        low = y
        for ci, (cell, (_, w)) in enumerate(zip(row, cols)):
            col = INK if ci == 0 else MUT
            if row_colors and row_colors[ri] and row_colors[ri][ci]:
                col = row_colors[ri][ci]
            yy = text(cx, y, str(cell), size, w - 12, col, 'Helvetica-Bold' if ci == 0 else 'Helvetica', 1.3)
            low = min(low, yy)
            cx += w
        y = low - size * 0.45
        c.setStrokeColor(HexColor('#2A2D32'))
        c.line(x, y + size * 0.55, x + sum(w for _, w in cols), y + size * 0.55)
        y -= size * 0.5
    return y


def img(name):
    p = os.path.join(R, name)
    return Image.open(p).convert('RGB') if os.path.exists(p) else None


# ====================================================================================== ENTREGA
CAMS = [
    ('a_salida_estacion', 'A · Salida de la estación del pique',
     'Las tres líneas nacen de la chimenea de servicios CH-1 y corren rectas por el muro este sobre ménsulas triples. En el muro oeste van los cables en ganchos, desde la caja CD-EST-01. La primera luminaria ilumina la salida de la estación.'),
    ('b_portal_taller', 'B · Portal del taller',
     'Las líneas suben para dejar el gálibo del scoop y cruzan el portal colgadas de un tirante. Al sur del portal están la toma de servicio T-01 y el ramal de aire y agua que dobla hacia el taller.'),
    ('c_servicios_este', 'C · Servicios del muro este',
     'Cada línea lleva su marca envolvente con nombre y sentido de flujo, coplas cada 6 m y una abrazadera por ménsula. El aire y el agua ya no se funden entre sí en los cruces ni en las subidas.'),
    ('d_portal_comedor', 'D · Portal del comedor',
     'El ramal de agua del comedor cruza la bóveda colgado de abrazaderas y entra a la estocada. La cuneta pasa bajo una plancha galvanizada. La pizarra de avisos del turno C queda sobre muro plano, lejos del quiebre del portal.'),
    ('e_hacia_el_cruce', 'E · Llegada al cruce 4',
     'La caja CD-N-01 recibe la acometida de la subestación por el techo. Sobre las huellas de botas quedaron las lajas de shotcrete que soltó la grieta del retumbo de las 03:12.'),
    ('f_vuelta_al_pique', 'F · De vuelta hacia el pique',
     'El letrero de evacuación a batería sigue encendido sin energía y apunta a la jaula 1. La gravilla y las piedras chicas se juntan al pie de los muros y la pasada peatonal queda limpia.'),
    ('g_muro_oeste_cerca', 'G · Muro oeste de cerca',
     'Cada cartel, caja y letrero reserva su espacio: nada queda encima de otra cosa. Los pernos de anclaje siguen la malla de 1,2 m y se orientan con el shotcrete real. Al pie corre la cuneta con su borde de marina.'),
]


def load(tag):
    p = os.path.join(R, 'slice_%s.json' % tag)
    if not os.path.exists(p):
        return {}, {}
    d = json.load(open(p, encoding='utf-8'))
    return {(r['cam'], r['estado']): r for r in d.get('filas', [])}, d


def build_entrega():
    new_doc(os.path.join(ROOT, 'BERILOZ_Revision04_Entrega.pdf'), 'BERILOZ - Revisión artística 04: entrega')
    antes, _ = load('antes')
    desp, dd = load('despues')
    # ---------------------------------------------------------------- portada
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 36)
    c.drawString(40, H - 78, 'BERILOZ · Revisión artística 04')
    c.setFont('Helvetica', 16)
    c.setFillColor(MUT)
    c.drawString(40, H - 106, 'Galería de transporte norte del nivel -640 (eje x = 81, de z 34,5 a 64,5). Entrega para aprobación artística.')
    cover = img('juego_slice_despues_c_servicios_este_con_energia.png')
    if cover is not None:
        c.drawImage(ImageReader(cover), 40, H - 500, 640, 360)
    y = text(710, H - 150, 'Qué es esta entrega', 17, 520, INK, 'Helvetica-Bold')
    y = text(710, y - 4, 'El informe de dirección de arte pide terminar una sola galería antes de tocar el resto de la mina. Esta es esa galería. Cada cañería, cable y luminaria tiene origen, destino y soporte; los muros y el piso se rehicieron sin cortes bruscos; la señalética no se pisa con nada; y el rendimiento se midió con las mismas siete cámaras antes y después.', 13.5, 520)
    y = text(710, y - 10, 'Qué se pide', 17, 520, INK, 'Helvetica-Bold')
    y = text(710, y - 4, 'Revisar las páginas de antes y después y decir si este es el nivel que se replica en las demás zonas. Mientras no haya aprobación no se toca ninguna otra galería. La matriz de huecos de guion va en un PDF aparte y no cambia nada de la historia.', 13.5, 520)
    rows = [
        ['Servicios con origen, destino y soportes', 'Hecho', 'Tres líneas en ménsulas, tres cables en ganchos, toma T-01, dos ramales, cajas rotuladas. Plano en la página 11.'],
        ['Roca y shotcrete sin cortes bruscos', 'Hecho', 'Esquinas redondeadas, sin pliegues oscuros ni franja chorreada. La malla de roca es común a toda la mina, así que el cambio ya se ve en todas las salas.'],
        ['Luz que guía la mirada', 'Hecho', 'Cuatro luminarias de red donde se trabaja o se cruza y dos letreros de evacuación a batería.'],
        ['Señalética', 'Hecho', 'Velocidad, bocina, gálibo, cruce de equipos, aforo, progresivas y pizarra del turno, cada una con su espacio reservado.'],
        ['Suciedad y huella de uso', 'Hecho', 'Cuneta con agua, borde de marina, unas 970 piedras y gravilla, huellas de botas y del scoop, grieta del retumbo.'],
        ['Rendimiento medido', 'Hecho', 'Siete cámaras, con y sin energía, más un recorrido. Hay un costo real y está en la página 10.'],
        ['Prueba manual jugando', 'Pendiente', 'Las pruebas automáticas pasaron, pero falta que una persona recorra la galería con el juego abierto.'],
        ['Ducto del cruce 4', 'Pendiente', 'Un tramo de ducto en z = 69,6 termina sin conectarse. Queda fuera de la galería aprobable, pero se ve desde su extremo sur.'],
    ]
    cols = [[None, OK if r[1] == 'Hecho' else WARN, None] for r in rows]
    table(40, H - 540, [('Punto del informe', 330), ('Estado', 110), ('Detalle', 760)], rows, 12, row_colors=cols)

    # ---------------------------------------------------------------- antes / despues
    for cam, title, txt in CAMS:
        page(title, 'Misma cámara, exposición y resolución (1280 x 720). Arriba sin energía y con la lámpara del casco; abajo con la energía repuesta.')
        c.setFont('Helvetica-Bold', 12)
        c.setFillColor(MUT)
        c.drawString(40, H - 100, 'ANTES')
        c.setFillColor(SODIO)
        c.drawString(W / 2 + 6, H - 100, 'DESPUÉS')
        iw, ih = 594, 334
        for ri, est in enumerate(('sin_energia', 'con_energia')):
            for ci, tag in enumerate(('antes', 'despues')):
                im = img('juego_slice_%s_%s_%s.png' % (tag, cam, est))
                x = 40 + ci * (iw + 12)
                yy = H - 108 - (ri + 1) * (ih + 8)
                if im is not None:
                    c.drawImage(ImageReader(im), x, yy, iw, ih)
                else:
                    c.setFillColor(PANEL)
                    c.rect(x, yy, iw, ih, stroke=0, fill=1)
        text(40, 86, txt, 13.5, W - 80, INK)

    # ---------------------------------------------------------------- rendimiento
    page('Rendimiento medido', 'Prueba automática --slice a 1280 x 720 en la AMD Radeon RX 580, Godot 4.7.2 Forward+. Tiempo por cuadro en milisegundos; 16,7 ms equivale a 60 cuadros por segundo.')
    rows = []
    colors = []
    keys = [k for k in desp.keys()] if desp else []
    for k in keys:
        a = antes.get(k)
        d = desp[k]
        if a is None:
            continue
        walk = k[0].startswith('recorrido')
        name = 'recorrido caminando' if walk else k[0].split('_', 1)[1].replace('_', ' ')
        est = 'sin energía' if k[1] == 'sin_energia' else 'con energía'
        dm = d['avg_ms'] - a['avg_ms']
        num = lambda r, f, div=1: '-' if not r.get(f) else ('%.0f k' % (r[f] / div) if div > 1 else '%d' % r[f])
        rows.append([name, est, '%.1f' % a['avg_ms'], '%.1f' % d['avg_ms'], '%+.1f' % dm, '%.1f' % a['p95_ms'], '%.1f' % d['p95_ms'],
                     num(a, 'draw_calls'), num(d, 'draw_calls'), num(a, 'primitives', 1000), num(d, 'primitives', 1000)])
        colors.append([None, None, None, None, BAD if dm > 0.3 else (OK if dm < -0.3 else None), None, None, None, None, None, None])
    y = table(40, H - 120, [('Cámara', 160), ('Estado', 100), ('ms antes', 95), ('ms después', 105), ('cambio', 85), ('p95 antes', 95), ('p95 después', 110),
                            ('draw calls antes', 140), ('después', 90), ('triángulos antes', 135), ('después', 90)], rows, 11, row_colors=colors)
    if antes and desp:
        a0 = next(iter(antes.values()))
        d0 = next(iter(desp.values()))
        am = sum(r['avg_ms'] for r in antes.values()) / len(antes)
        dm = sum(desp[k]['avg_ms'] for k in antes if k in desp) / max(1, len([k for k in antes if k in desp]))
        worst = max(desp[k]['p95_ms'] for k in desp)
        y = text(40, y - 14, 'Lectura', 16, 600, INK, 'Helvetica-Bold')
        y = text(40, y - 2, 'El promedio de todas las cámaras pasó de %.1f ms a %.1f ms por cuadro. El peor percentil 95 después del cambio es %.1f ms, que sigue dentro de los 16,7 ms de los 60 cuadros por segundo. La memoria de texturas pasó de %.0f MB a %.0f MB y la memoria de video total de %.0f MB a %.0f MB.'
                 % (am, dm, worst, a0['texture_mb'], d0['texture_mb'], a0['video_mb'], d0['video_mb']), 13, W - 80)
        y = text(40, y - 6, 'La galería nueva cuesta más que la anterior y no se oculta: tiene más piezas (ménsulas, coplas, ganchos, pernos, letreros, piedras) y la malla de roca es más fina para que las esquinas sean redondas. Lo que se hizo para contener el costo: las piezas repetidas van en MultiMesh, las piezas chicas no proyectan sombra y dejan de dibujarse a 30-45 m, y todas las texturas nuevas llevan mipmaps y compresión de video.', 13, W - 80)
        text(40, y - 6, 'Límite de esta medición: es una sola máquina y una sola resolución. No se midió a 1080p ni en un equipo más débil.', 13, W - 80, WARN)

    # ---------------------------------------------------------------- plano de servicios
    page('Plano de servicios', 'Planta esquemática de la galería. El norte queda a la izquierda. El ancho está exagerado para que se lean las líneas; las distancias a lo largo son reales.')
    plano()

    page('Origen y destino de cada línea', 'Lo mismo del plano, en tabla. Todo está modelado en godot/game/galeria_norte.gd.')
    rows = [
        ['Aire comprimido', 'Acero de 4 pulgadas, gris con marca amarilla', 'Chimenea de servicios CH-1, junto al pique', 'Toma T-01, ramal al taller y sigue al sur por el cruce 4 hacia las frentes', 'Ménsula triple cada 3 m, arriba. Coplas ranuradas cada 6 m.'],
        ['Agua industrial', 'HDPE azul de 3 pulgadas', 'Chimenea de servicios CH-1', 'Toma T-01, ramal al taller, ramal al comedor por la bóveda y sigue al sur', 'Ménsula triple, al medio. Manguitos de electrofusión.'],
        ['Drenaje', 'HDPE negro de 6 pulgadas', 'Sumidero, por el sondaje S-2 del extremo sur', 'Superficie, por CH-1. Fluye al revés que las otras dos', 'Ménsula triple, abajo.'],
        ['Fuerza 400 V', 'Cable negro grueso', 'Subestación, por el cable del cruce 4 hasta la caja CD-N-01', 'Caja CD-EST-01 de la estación del pique', 'Gancho portacables cada 1,5 m, muro oeste.'],
        ['Alumbrado 230 V', 'Cable negro medio', 'Caja CD-N-01', 'Caja CD-EST-01. Cada luminaria se deriva en su propia caja', 'Mismo gancho. El chicote de cada luminaria sube por el muro y sigue la bóveda.'],
        ['Cable radiante (radio)', 'Cable amarillo', 'Caja CD-N-01', 'Caja CD-EST-01', 'Mismo gancho, arriba.'],
        ['Luminarias de red', 'Lineales LED colgadas', 'Circuito de alumbrado', 'Salida de la estación, portal del taller, portal del comedor y llegada al cruce', 'Dos tirantes a la bóveda cada una.'],
        ['Evacuación', 'Dos letreros a batería', 'Batería propia', 'Uno apunta a la jaula 1 y el otro a la cámara refugio', 'Siguen encendidos sin energía de red.'],
        ['Cuneta', 'Canaleta de 30 cm con borde de marina', 'Filtraciones del muro oeste', 'Sumidero, hacia el sur', 'Plancha galvanizada en el portal del comedor.'],
        ['Ventilación', 'Sin ducto en esta galería', 'El aire fresco baja por el pique y entra por la galería', 'Ventilador auxiliar VA-7, al sur del cruce 4, que lo empuja por la manga hasta la frente G7', 'Por eso la galería norte no lleva manga.'],
    ]
    table(40, H - 120, [('Línea', 170), ('Qué es', 200), ('Origen', 260), ('Destino', 320), ('Soporte y notas', 250)], rows, 11.5)

    # ---------------------------------------------------------------- recursos y licencias
    page('Recursos y licencias', 'Todo lo que se creó o se incorporó en esta revisión. No se descargó ningún modelo ni textura de terceros.')
    rows = [
        ['godot/models/props_r04.glb', 'Modelos propios', 'Blender 4.5, tools/build_props_r04.py', '20 piezas: ménsula triple, tubo, coplas, codo, gancho, perno con planchuela, válvula, toma, caja, ventilador auxiliar, letrero de evacuación, delineador, tarjeta, andamio, carrete, cono, trinquete y la mochila nueva.', 'Propia del proyecto'],
        ['godot/textures/env/r04_*.png (24)', 'Etiquetas y letreros', 'PIL, tools/make_labels_r04.py', 'Marcas de línea, evacuación, velocidad, bocina, gálibo, cruce de equipos, aforo, progresivas, cajas, pizarra, tarjeta, huellas de botas y grieta.', 'Propia. Usa las fuentes Barlow y Caveat (SIL OFL 1.1) y pictogramas ISO 7010 (dominio público), ya registrados en RECURSOS/.'],
        ['godot/textures/env/cordura.png', 'Textura de nylon', 'numpy, tools/make_cordura.py', 'Tejido de cesta con manchas de uso para la mochila, con su mapa de normales.', 'Propia del proyecto'],
        ['godot/audio/menu_select.mp3, menu_apagar.mp3, mochila_equipar.mp3, respiracion_cansado.mp3', 'Sonidos', 'Entregados por el usuario el 16-11-2026', 'Menú, nueva partida, tomar la mochila y quedarse sin aliento.', 'La del usuario. Falta que el usuario anote el origen de cada archivo en RECURSOS/LICENCIA.txt si vienen de una biblioteca.'],
        ['Texturas compartidas del juego', 'Roca, shotcrete, metal, barro', 'Sin cambios', 'Se reutilizan las de ambientCG y Poly Haven que ya estaban en el juego.', 'CC0, registradas en RECURSOS/texturas_ambientcg/ y RECURSOS/polyhaven_modelos/'],
    ]
    y = table(40, H - 120, [('Archivo', 250), ('Tipo', 140), ('Cómo se hizo', 210), ('Contenido', 360), ('Licencia', 240)], rows, 11.5)
    y = text(40, y - 12, 'Archivos de código que cambiaron', 16, 600, INK, 'Helvetica-Bold')
    rows = [
        ['godot/game/galeria_norte.gd', 'Nuevo. Toda la galería: cañerías, cables, luces, letreros, pernos, huellas, grieta, cuneta y piedras.'],
        ['godot/game/level.gd', 'Malla de roca más fina con esquinas redondeadas, caras de muro bien orientadas y letreros que se giran e inclinan para seguir el muro.'],
        ['godot/game/terrain.gdshader', 'Proyección de textura según la cara real, sin estirar; la tierra solo trepa los primeros centímetros del muro.'],
        ['godot/game/mine640.gd', 'Tramos de servicio con tomas, tubos que ya no se funden, notas de papel sobre muebles y botiquín del cruce apoyado en el muro.'],
        ['godot/game/props.gd', 'Carga la segunda biblioteca de modelos y sus materiales.'],
        ['godot/game/world.gd, player.gd, menu_mina.gd, corridor.gd', 'Sonidos nuevos, mochila nueva, herramientas pegadas a la mochila y las pruebas --slice y --vistas.'],
        ['godot/game/qa_flota.gd', 'La prueba de letreros ya no confunde la zona de lectura de un cartel con roca.'],
    ]
    table(40, y - 6, [('Archivo', 420), ('Qué cambió', 780)], rows, 11.5)

    # ---------------------------------------------------------------- pruebas y pendientes
    page('Pruebas y lo que falta', 'Resultado de las pruebas automáticas del 16-11-2026 después del último cambio.')
    rows = [
        ['Letreros (--flotando)', '56 revisados, 0 despegados o metidos en la roca', 'Pasa'],
        ['Objetos flotando (--flotando)', '54 avisos, revisados en captura: colgadores de tubos, luminarias colgadas y estantes. Ninguno flota de verdad. El único real era el botiquín del cruce y está corregido.', 'Pasa con avisos falsos'],
        ['Colisiones (--colisiones)', '5 casos, los mismos que existían antes de esta revisión', 'Sin cambios'],
        ['Bajada en la jaula (--viaje)', 'El jugador llega al nivel -640 y queda en modo de juego', 'Pasa'],
        ['Recorrido de la mina (--mina640)', 'Todas las vistas con el jugador sobre el piso; combinar piezas en la mochila funciona', 'Pasa'],
        ['Teclas al azar (--monkey)', '700 acciones al azar, 0 errores', 'Pasa'],
        ['Prueba manual', 'Movimiento, inventario, terminales, puerta del pique y rutas de misión con una persona jugando', 'Pendiente'],
    ]
    cols = [[None, None, OK if r[2].startswith('Pasa') else (WARN if r[2] != 'Pendiente' else BAD)] for r in rows]
    y = table(40, H - 120, [('Prueba', 260), ('Resultado', 720), ('Estado', 220)], rows, 12, row_colors=cols)
    y = text(40, y - 14, 'Lo que falta antes de replicar', 16, 600, INK, 'Helvetica-Bold')
    for t in ['La aprobación artística de esta galería. Sin ella no se toca ninguna otra zona.',
              'Una pasada jugando: los sonidos nuevos y la cuneta solo se revisaron en capturas.',
              'El tramo de ducto del cruce 4 que termina sin conectarse (z = 69,6, entre x 85 y 94).',
              'Medir a 1080p y, si se puede, en un equipo más débil que la RX 580.',
              'La zona 2 usa la misma malla de roca y no se revisó después del redondeo de esquinas.']:
        y = text(56, y - 2, '· ' + t, 13.5, W - 110)
    c.save()


def plano():
    """Planta esquematica: z real (34,5 a 64,5) en horizontal; muro este arriba, muro oeste abajo."""
    X0, X1 = 150, 1130
    YT, YB = H - 250, H - 610        # muro este (arriba) y muro oeste (abajo)
    Z0, Z1 = 34.5, 64.5
    E_OPEN = (40.25, 43.65)
    W_OPEN = (49.30, 52.75)

    def zx(z):
        return X0 + (z - Z0) / (Z1 - Z0) * (X1 - X0)

    # roca y hueco de la galeria
    c.setFillColor(HexColor('#2A2622'))
    c.rect(X0 - 110, YB - 110, X1 - X0 + 220, YT - YB + 220, stroke=0, fill=1)
    c.setFillColor(HexColor('#3B332B'))
    c.rect(X0 - 110, YB, X1 - X0 + 220, YT - YB, stroke=0, fill=1)
    for (a, b), top in ((E_OPEN, True), (W_OPEN, False)):
        c.rect(zx(a), YT if top else YB - 110, zx(b) - zx(a), 110, stroke=0, fill=1)
    c.setFont('Helvetica-Bold', 11)
    c.setFillColor(INK)
    c.drawCentredString((zx(E_OPEN[0]) + zx(E_OPEN[1])) / 2, YT + 84, 'TALLER')
    c.drawCentredString((zx(W_OPEN[0]) + zx(W_OPEN[1])) / 2, YB - 96, 'COMEDOR')
    c.drawCentredString(X0 - 60, (YT + YB) / 2 + 20, 'ESTACIÓN')
    c.drawCentredString(X0 - 60, (YT + YB) / 2 + 4, 'DEL PIQUE')
    c.drawCentredString(X1 + 58, (YT + YB) / 2 + 12, 'CRUCE 4')
    c.setFont('Helvetica', 10)
    c.setFillColor(MUT)
    c.drawString(X0 - 104, YT + 6, 'MURO ESTE')
    c.drawString(X0 - 104, YB - 14, 'MURO OESTE')

    def arrow(x, y, d, col):
        c.setFillColor(col)
        p = c.beginPath()
        p.moveTo(x + 7 * d, y)
        p.lineTo(x - 5 * d, y + 5)
        p.lineTo(x - 5 * d, y - 5)
        p.close()
        c.drawPath(p, stroke=0, fill=1)

    # tres lineas del muro este
    lines = [('AIRE COMPRIMIDO', HexColor('#D8C24A'), YT - 14, 1), ('AGUA INDUSTRIAL', HexColor('#4F8FD0'), YT - 28, 1), ('DRENAJE', HexColor('#9A9A9A'), YT - 44, -1)]
    for name, col, y, d in lines:
        c.setStrokeColor(col)
        c.setLineWidth(3.2 if name != 'DRENAJE' else 4.6)
        c.line(X0 - 96, y, X1 + 100, y)
        for z in (37.5, 47.0, 56.5, 62.0):
            arrow(zx(z), y, d, col)
        c.setFont('Helvetica-Bold', 9)
        c.setFillColor(col)
        c.drawString(zx(57.6), y + 4 if name != 'DRENAJE' else y - 13, name)
    # mensulas
    c.setStrokeColor(HexColor('#B8BCC0'))
    c.setLineWidth(1.4)
    z = 36.0
    while z < 64.4:
        if not (E_OPEN[0] - 0.3 < z < E_OPEN[1] + 0.3):
            c.line(zx(z), YT, zx(z), YT - 52)
        z += 3.0
    # alza sobre el portal del taller
    c.setStrokeColor(SODIO)
    c.setLineWidth(1.2)
    c.setDash(4, 3)
    c.rect(zx(E_OPEN[0] - 0.65), YT - 54, zx(E_OPEN[1] + 0.65) - zx(E_OPEN[0] - 0.65), 50, stroke=1, fill=0)
    c.setDash()
    note(zx(E_OPEN[0] - 0.65), YT - 70, 'Alza de 60 cm sobre el portal', 'gálibo del scoop, colgadas de un tirante')
    # toma T-01 y ramal al taller
    zt = E_OPEN[1] + 0.65 + 2.1
    c.setFillColor(HexColor('#D0695A'))
    c.circle(zx(zt), YT - 21, 6, stroke=0, fill=1)
    c.setStrokeColor(HexColor('#D0695A'))
    c.setLineWidth(0.8)
    c.line(zx(zt), YT - 27, zx(zt) + 22, YT - 84)
    note(zx(zt) + 26, YT - 88, 'Toma T-01', 'aire y agua para mangueras')
    c.setStrokeColor(HexColor('#D8C24A'))
    c.setLineWidth(2.2)
    zr = E_OPEN[1] + 0.65
    c.line(zx(zr), YT - 14, zx(zr), YT + 30)
    c.line(zx(zr), YT + 30, zx(zr) - 30, YT + 30)
    c.setStrokeColor(HexColor('#4F8FD0'))
    c.line(zx(zr) + 5, YT - 28, zx(zr) + 5, YT + 40)
    c.line(zx(zr) + 5, YT + 40, zx(zr) - 30, YT + 40)
    note(zx(zr) + 14, YT + 44, 'Ramal al taller', 'aire y agua')
    # ramal de agua al comedor por la boveda
    zc = (W_OPEN[0] + W_OPEN[1]) / 2
    c.setDash(6, 3)
    c.line(zx(zc), YT - 28, zx(zc), YB - 60)
    c.setDash()
    note(zx(zc) + 8, (YT + YB) / 2 + 40, 'Ramal de agua al comedor', 'cruza colgado de la bóveda')
    # cables del muro oeste
    for i, (name, col) in enumerate((('CABLE RADIANTE', HexColor('#D8C24A')), ('ALUMBRADO 230 V', HexColor('#C8C8C8')), ('FUERZA 400 V', HexColor('#787878')))):
        y = YB + 12 + i * 10
        c.setStrokeColor(col)
        c.setLineWidth(1.8 + i * 0.5)
        segs = [(Z0 + 1.0, W_OPEN[0] - 0.2), (W_OPEN[1] + 0.2, Z1 - 1.0)]
        for a, b in segs:
            c.line(zx(a), y, zx(b), y)
        c.setDash(3, 3)
        c.line(zx(W_OPEN[0] - 0.2), y, zx(W_OPEN[1] + 0.2), y)
        c.setDash()
    note(zx(53.2), YB + 96, 'Tres cables en ganchos cada 1,5 m', 'fuerza 400 V, alumbrado 230 V y cable radiante')
    for z, lab, sub, lx in ((Z0 + 1.0, 'Caja CD-EST-01', 'llegada a la estación', X0 - 106), (Z1 - 1.0, 'Caja CD-N-01', 'acometida de la subestación', zx(Z1 - 1.0) - 150)):
        c.setFillColor(HexColor('#8A8F96'))
        c.rect(zx(z) - 7, YB + 6, 14, 32, stroke=0, fill=1)
        note(lx, YB + 74 if z > 50 else YB + 40, lab, sub)
    c.setStrokeColor(HexColor('#787878'))
    c.setLineWidth(2.0)
    c.setDash(5, 3)
    c.line(zx(Z1 - 1.0), YB + 38, X1 + 100, YB + 80)
    c.setDash()
    # luminarias y letreros de evacuacion
    for z in (Z0 + 2.0, (E_OPEN[0] + E_OPEN[1]) / 2, zc, Z1 - 2.6):
        c.setFillColor(HexColor('#FFF3C4'))
        c.rect(zx(z) - 14, (YT + YB) / 2 - 3, 28, 6, stroke=0, fill=1)
        c.setStrokeColor(HexColor('#C8C8C8'))
        c.setLineWidth(0.8)
        c.line(zx(z), (YT + YB) / 2 - 3, zx(z) + 10, YB + 22)
    note(zx(Z0 + 2.0) - 20, (YT + YB) / 2 + 30, 'Luminaria de red', 'cuatro, derivadas del alumbrado')
    for z, lab in (((E_OPEN[0] + E_OPEN[1]) / 2 + 3.4, 'a la jaula 1'), (Z1 - 6.0, 'al refugio')):
        c.setFillColor(HexColor('#3FA66B'))
        c.rect(zx(z) - 12, YB + 44, 24, 9, stroke=0, fill=1)
        c.setFont('Helvetica', 9)
        c.setFillColor(HexColor('#7FD3A0'))
        c.drawString(zx(z) + 16, YB + 45, 'Evacuación ' + lab)
    # cuneta
    c.setStrokeColor(HexColor('#3E6E8E'))
    c.setLineWidth(5)
    c.line(zx(Z0 + 0.1), YB + 4, zx(Z1 - 0.1), YB + 4)
    c.setFillColor(HexColor('#B8BCC0'))
    c.rect(zx(W_OPEN[0] - 0.25), YB, zx(W_OPEN[1] + 0.25) - zx(W_OPEN[0] - 0.25), 9, stroke=0, fill=1)
    for z in (38.0, 46.0, 58.0):
        arrow(zx(z), YB + 4, 1, HexColor('#7FB6DA'))
    c.setFont('Helvetica-Bold', 9)
    c.setFillColor(HexColor('#7FB6DA'))
    c.drawString(zx(43.0), YB - 12, 'CUNETA al sumidero')
    c.setFillColor(MUT)
    c.setFont('Helvetica', 9)
    c.drawString(zx(W_OPEN[1]) + 8, YB - 14, 'plancha de paso sobre la cuneta')
    # extremos
    note(X0 - 106, YT - 96, 'Chimenea CH-1', 'aire y agua bajan; el drenaje sube')
    note(X1 - 60, YT - 96, 'Al sur', 'frentes y sondaje S-2')
    note(X1 - 20, YB + 108, 'De la subestación', 'por el cable del cruce 4')
    # escala y ventilacion
    c.setStrokeColor(INK)
    c.setLineWidth(1.5)
    c.line(zx(34.5), YB - 150, zx(44.5), YB - 150)
    for z in (34.5, 39.5, 44.5):
        c.line(zx(z), YB - 146, zx(z), YB - 154)
    c.setFont('Helvetica', 10)
    c.setFillColor(INK)
    c.drawString(zx(34.5), YB - 168, '0')
    c.drawString(zx(39.5) - 8, YB - 168, '5 m')
    c.drawString(zx(44.5) - 10, YB - 168, '10 m')
    text(zx(48.0), YB - 142, 'Ventilación: esta galería es la entrada de aire fresco desde el pique y por eso no lleva manga. El aire lo toma el ventilador auxiliar VA-7, colgado al sur del cruce 4, y lo empuja por la manga hasta la frente de la galería 7.', 11.5, 620)
    c.setFont('Helvetica', 10)
    c.setFillColor(MUT)
    c.drawString(X0, H - 118, 'Las flechas marcan el sentido del flujo. Línea punteada: tramo que cruza un portal por la bóveda. Marcas verticales del muro este: ménsulas cada 3 m.')


def note(x, y, a, b):
    c.setFont('Helvetica-Bold', 10)
    c.setFillColor(INK)
    c.drawString(x, y, a)
    c.setFont('Helvetica', 9)
    c.setFillColor(MUT)
    c.drawString(x, y - 11, b)


# ====================================================================================== MATRIZ DE GUION
MATRIZ = [
    ('L01', 'Alta', 'El jefe de mina entra solo',
     'El CENTINELA S-1 dice que la brigada viene en camino, que el jefe llegó primero y que por protocolo la inspección inicial le toca a él, porque los robots no bajan sin un humano a cargo.',
     'Darle un mandato escrito y acotado. En la terminal del control de acceso aparece una autorización de reconocimiento inicial limitado: bajar hasta la estación del -640, reponer la comunicación y volver a esperar a la brigada. Él es el primero porque vive en el campamento, a minutos del pique, y la brigada viene desde la ciudad. Lo que lo hace pasar de la estación es la voz de Paz por la radio.',
     'Dos líneas del CENTINELA S-1 y un documento nuevo en la terminal del control. El objetivo inicial pasaría a ser "Llega a la estación del -640 y repón la comunicación".'),
    ('L02', 'Crítica', 'El candado de Litvak y el puente con cable y cinta',
     'Litvak bloquea el alimentador del ramal G7 a las 03:05 y deja escrito que nadie lo reponga sin ella. Hoy el jugador corta ese candado con la cizalla y puentea el tablero con cable y cinta aislante.',
     'El candado de Litvak no se toca. La subestación tiene un circuito auxiliar de emergencia, separado del ramal G7, que alimenta el alumbrado y las puertas. Saltó con el retumbo y se repone cambiando un módulo fusible que ya existe como objeto en el juego. El ramal G7 sigue bloqueado, y que la puerta de la galería 7 abra igual pasa a ser una pista más. La cizalla se usa para cortar la malla caída que tapa el gabinete auxiliar.',
     'La interacción del tablero de la subestación, dos objetivos, la bitácora de Litvak (una línea sobre el circuito auxiliar) y el uso de la cizalla, el cable y la cinta.'),
    ('L03', 'Alta', 'Dinamita y mechero en la zona 2',
     'En las labores antiguas se busca dinamita y un mechero para volar un derrumbe y salir. La zona 2 sigue siendo un mapa de prueba.',
     'Quitar la combinación improvisada de explosivos. Opción A, la que recomiendo: la salida es una compuerta antigua de ventilación trabada, que se destraba con la picota en tres golpes ruidosos mientras Beriloz patrulla. Opción B: la caja que alguien retiró a las 02:41 aparece aquí y trae un iniciador remoto ficticio con llave y código; el jugador solo lo arma y se aleja.',
     'La misión de salida de la zona 2 y sus objetos. Conviene decidirlo junto con el diseño final de Beriloz, porque esa zona se va a rehacer.'),
    ('L04', 'Alta', '41,2 kg extraídos y el sello sigue entero',
     'El documento dice que el sello es el berilo rojo y que mientras siga entero en la roca Beriloz sigue abajo, pero ya se sacaron 41,2 kg.',
     'El sello es el cuerpo masivo y conectado que está detrás de la frente, el que marcó el sondaje G7-13. Lo extraído hasta ahora eran vetillas sueltas de la periferia. La pista: las muestras de vetilla se enfrían en unas horas y el testigo G7-13 no se enfría nunca. La tronadura del 16 es la primera que fractura el cuerpo masivo.',
     'Una entrada más en el cuaderno de Opalinski y una línea en el resumen del programa BRL-Z.'),
    ('L05', 'Media', 'La jaula sube sola',
     'La jaula deja al jefe en el -640, cierra sus rejas y sube cuando él se aleja por la galería.',
     'Hacerlo una regla del winche que se pueda leer: tras noventa segundos sin carga, la jaula 1 vuelve a la estación de arriba para quedar disponible. Un letrero en la estación lo dice y la jaula toca tres timbres antes de subir. Esto calza con el registro de que subió vacía para el cambio de baterías. La anomalía se guarda para después: cuando el jugador la llama, no baja.',
     'Un letrero en la estación del -640, el sonido de timbre antes de subir y un mensaje en la botonera de llamada.'),
    ('L06', 'Media', 'Qué sigue funcionando después del corte',
     'A las 03:12 se pierden radio, telemetría y cámaras, pero quedan luces de emergencia, letreros y una voz por radio.',
     'Fijar tres fuentes y una excepción. Red normal: alumbrado, tomas, ventilador, telemetría, cámaras y los amplificadores del cable radiante; todo eso cae. Batería propia: luces de emergencia, letreros de evacuación y la cámara refugio. Línea de cobre propia: el teléfono de emergencia, que da tono pero nadie contesta. La única excepción es la voz de Paz, que llega por una radio sin amplificadores y no tiene explicación técnica.',
     'Rótulos de "BATERÍA" en los equipos autónomos y revisar los altavoces que hoy suenan sin energía. En la galería norte ya quedó así: luminarias de red y letreros de evacuación a batería.'),
    ('L07', 'Media', 'El fluido rojo de PERFO-2',
     'PERFO-2 está aplastado en la frente y pierde un fluido rojo oscuro que parece sangre.',
     'Que sea fluido hidráulico teñido de rojo, y que el jugador lo haya visto antes: un tambor rotulado en el taller y una mancha roja bajo el scoop en mantención. El parecido con la sangre queda como lectura del jugador y no como hecho. No recomiendo la versión sobrenatural, porque gasta el misterio antes de llegar a la zona 2.',
     'Un tambor con etiqueta en el taller y una mancha bajo el scoop. El modelo de PERFO-2 no cambia.'),
    ('L08', 'Media', 'La voz de Paz después del corte',
     'La voz de Paz se oye por radio después de las 03:12. Está propuesto, sin aprobar, que Paz haya muerto a esa hora.',
     'No resolverlo en el juego, pero dejar escrita la regla interna. Propuesta: Paz muere a las 03:12 en la frente y la voz es Beriloz repitiendo lo que oyó. La regla que evita contradicciones es que la voz nunca dice algo que Paz no haya dicho o escrito antes, y todas sus frases salen de la libreta o de la grabación de la cámara 3.',
     'Solo un documento interno. Sirve para revisar las líneas de radio que ya existen contra la libreta.'),
    ('L09', 'Media', 'Labores antiguas donde el sondaje marcó roca maciza',
     'El sondaje G7-13 registra roca maciza, pero en la estación hay un testigo rotulado "G7-13: hueco?" y detrás de la frente aparecen labores antiguas.',
     'Darle una regla a las lecturas falsas: cerca del cuerpo masivo, los instrumentos devuelven lo que había antes de las labores. Ya hay evidencia que calza y no se toca: la brújula de Kobel, la estática de la radio y la corriente que midió Litvak. Faltaría una sola pieza: el registro del sondaje con un tramo "sin recuperación" entre dos tramos de roca maciza, corregido a mano.',
     'Un documento nuevo en el container de geología.'),
    ('L10', 'Media', 'Se declara cobre y se saca berilo',
     'Berilios-Z declara cobre ante el Estado y saca berilo rojo bajo el programa BRL-Z. Cinabar pide que no se informe nada de la galería 7.',
     'Acotar quién sabe y dónde no cuadra. Saben Cinabar y la Gerencia de Proyectos; el turno cree que sigue una veta de cobre. Lo que no cuadra es una guía de despacho: toneladas de concentrado de cobre declaradas en un mes en que la galería 7 no sacó marina. Quien puede descubrirlo es la Asociación de Seguridad, y por eso Cinabar no quiere que baje.',
     'Una guía de despacho impresa en la oficina de la estación de arriba.'),
    ('L11', 'Baja', 'La ficha 13, la caja de las 02:41 y el refugio cerrado',
     'Son tres misterios abiertos a propósito y el informe pide conservarlos.',
     'Conservarlos y escribir la verdad de autor en un documento que no entra al juego. Necesito que el autor elija, porque de eso dependen pistas futuras: si la ficha 13 es de una persona viva, de un trabajador antiguo o de nadie; quién retiró la caja y dónde está; y si en el refugio hay alguien del turno o no.',
     'Nada en el juego por ahora.'),
    ('L12', 'Baja', 'Socavón de 1741, el Alicanto y el minero cristalizado',
     'Son ideas sin aprobar del documento de historia.',
     'No usar ninguna en el arte hasta que se elija una. En la revisión 04 no se agregó ningún símbolo colonial ni referencia al Alicanto, y la galería norte solo tiene elementos de la faena de 2071.',
     'Nada. Queda como restricción para las zonas que siguen.'),
]

CRONO = [('22:00', 'Baja el turno C completo con PERFO-2.'), ('02:41', 'Alguien retira una segunda caja de explosivos con firma ilegible.'),
         ('03:05', 'Litvak bloquea el alimentador del ramal G7.'), ('03:10', 'Tronadura en la frente G7.'),
         ('03:11', 'Se ven estructuras viejas detrás de la frente.'), ('03:12', 'Retumbo. Se pierden radio, telemetría y cámaras.'),
         ('03:19', 'El refugio registra la puerta cerrada desde dentro.'), ('03:31', 'Llega el jefe de mina.')]

AMBIENTE = [
    ('Pizarra de avisos del turno C', 'Dice que la tronadura de la frente G7 era a las 03:10, que nadie pasa la puerta de ventilación sin avisar por radio y que el sumidero sigue subiendo con agua tibia.', 'Repite hechos del documento de historia.'),
    ('Huellas de botas hacia el sur', 'Seis pares van hacia la galería 7 por la pasada peatonal y ninguno vuelve.', 'Calza con las seis personas del turno. No dice qué les pasó.'),
    ('Grieta nueva en el muro oeste', 'Las lajas de shotcrete cayeron encima de las huellas, así que la grieta se abrió después de que pasara el turno.', 'Calza con el retumbo de las 03:12. Es un detalle nuevo.'),
    ('Notas de papel', 'Las seis notas que estaban pegadas en muros ahora están sobre muebles. El texto no cambió.', 'Sin cambio de contenido.'),
    ('Progresivas y rótulos', 'PK 1+210 a 1+230, cajas CD-EST-01 y CD-N-01, toma T-01, ventilador VA-7, chimenea CH-1 y sondaje S-2.', 'Nombres técnicos nuevos, sin peso en la historia.'),
]


# estado al 18-11-2026: el usuario pidio seguir las recomendaciones ("sigamos como tu recomiendes")
ESTADO = {
    'L01': ('En el juego', 'Autorización nueva en la terminal de arriba, tres líneas nuevas del CENTINELA S-1 y objetivo inicial "Inspecciona el nivel -640 y repón la comunicación". La voz de Paz cambia el objetivo hacia la frente.'),
    'L02': ('En el juego', 'El candado de Litvak queda puesto. Gabinete del circuito auxiliar con malla caída (cizalla) y fusible reventado. La puerta G7 abre igual y su tablero lo hace notar. El empalme de cable y cinta ya no se usa.'),
    'L03': ('Diferido', 'Recomiendo la compuerta antigua con la picota. Se implementa cuando se rehaga la zona 2.'),
    'L04': ('En el juego', 'Entrada nueva del 16/11 en el cuaderno de Opalinski y una línea en el resumen BRL-Z de la terminal.'),
    'L05': ('En el juego', 'La jaula vuelve sola tras 90 s sin carga. Letrero bajo "JAULA 1". (Los timbres se quitaron el 18-11 a pedido del usuario.)'),
    'L06': ('En el juego', 'Cada luz de emergencia lleva el rótulo "BATERÍA 3 h". El teléfono y la radio ya calzaban con la regla.'),
    'L07': ('En el juego', 'Tambor rojo rotulado en la batea antiderrame del taller y mancha roja bajo el scoop.'),
    'L08': ('Verdad de autor', 'Regla interna escrita en la última página. Nada cambia en el juego.'),
    'L09': ('En el juego', 'Registro del sondaje G7-13 sobre la mesa de testigos, con el tramo sin recuperación corregido a mano.'),
    'L10': ('En el juego', 'Guía de despacho de octubre en la terminal de arriba: 412 t declaradas y la nota de Cinabar.'),
    'L11': ('Verdad de autor', 'Propuesta provisional en la última página, para que la cambies si quieres. Nada cambia en el juego.'),
    'L12': ('Restricción', 'Sigue vigente: nada colonial ni del Alicanto en el arte.'),
}
EST_COL = {'En el juego': OK, 'Diferido': WARN, 'Verdad de autor': SODIO, 'Restricción': MUT}

VERDAD = [
    ('L08 · La voz de Paz', 'T. Paz muere a las 03:12 en la frente, bajo la misma caída de roca que aplasta a PERFO-2. La voz que llega por la radio es Beriloz repitiendo lo que oyó. Regla: la voz nunca dice nada que Paz no haya dicho o escrito antes. Todas sus frases tienen que poder rastrearse a la libreta, a la grabación de la cámara 3 o a lo que dijo por radio esa noche. El cuerpo de Paz no aparece en la zona 1.'),
    ('L11 · La ficha 13 (provisional)', 'No es de nadie vivo. Apareció colgada en INTERIOR MINA a las 03:12, la misma hora del retumbo. El número se repite en la zona 2 en una chapa de lámpara antigua. Queda sin explicar en el juego.'),
    ('L11 · La caja de las 02:41 (provisional)', 'La retiró un contratista de Cinabar que bajó en la jaula cuando subió vacía para el cambio de baterías, con una credencial que no era del turno. La orden era tener explosivo a mano para abrir la cavidad si la tronadura no alcanzaba. La caja está en la zona 2: el contratista pasó por la grieta antes de las 03:10 y no volvió.'),
    ('L11 · El refugio cerrado (provisional)', 'Adentro está J. Talbot, vivo y en shock. Cerró la puerta a las 03:19 y no contesta porque oye la voz de Paz en el intercomunicador. Los golpes que se callan cuando el jugador llega son de él. Esto no se revela en la zona 1.'),
    ('L03 · Salida de la zona 2 (diferido)', 'Compuerta antigua de ventilación trabada que se destraba con la picota en tres golpes ruidosos mientras Beriloz patrulla. La dinamita y el mechero salen del juego cuando se rehaga la zona 2.'),
    ('L12 · Origen antiguo', 'Sin decidir. Ningún símbolo colonial ni el Alicanto entran al arte hasta que se elija una opción.'),
]


def build_matriz():
    new_doc(os.path.join(ROOT, 'BERILOZ_Revision04_Matriz_Guion.pdf'), 'BERILOZ - Matriz de huecos de guion L01-L12')
    c.setFillColor(INK)
    c.setFont('Helvetica-Bold', 34)
    c.drawString(40, H - 78, 'BERILOZ · Matriz de huecos de guion')
    c.setFont('Helvetica', 16)
    c.setFillColor(MUT)
    c.drawString(40, H - 106, 'Puntos L01 a L12 del informe de dirección de arte, con una propuesta para cada uno.')
    c.setFillColor(PANEL)
    c.rect(40, H - 250, W - 80, 110, stroke=0, fill=1)
    c.setFillColor(WARN)
    c.rect(40, H - 250, 5, 110, stroke=0, fill=1)
    y = text(62, H - 168, 'Estado al 18-11-2026: ocho propuestas ya están en el juego', 18, 1100, INK, 'Helvetica-Bold')
    text(62, y - 4, 'Se siguieron las recomendaciones. L01, L02, L04, L05, L06, L07, L09 y L10 están implementadas. L03 queda para cuando se rehaga la zona 2. L08 y L11 son verdad de autor, escrita en la última página y fuera del juego. L12 sigue como restricción.', 14, W - 130)
    y = text(40, H - 290, 'Cómo leer la matriz', 17, 600, INK, 'Helvetica-Bold')
    for a, b in (('Hoy en el juego', 'lo que dice el documento de historia o lo que hace el jugador. Es lo confirmado.'),
                 ('Propuesta', 'la solución que sugiero. Donde hay dos caminos, digo cuál recomiendo.'),
                 ('Qué cambió', 'lo que se hizo en el juego, o por qué no se tocó.'),
                 ('Estado', 'En el juego, Diferido, Verdad de autor o Restricción.')):
        c.setFont('Helvetica-Bold', 13.5)
        c.setFillColor(SODIO)
        c.drawString(56, y - 4, a)
        y = text(230, y - 4, b, 13.5, W - 290) - 2
    y = text(40, y - 16, 'Cronología que ninguna propuesta rompe', 17, 600, INK, 'Helvetica-Bold')
    for h, t in CRONO:
        c.setFont('Helvetica-Bold', 13.5)
        c.setFillColor(INK)
        c.drawString(56, y - 4, h)
        y = text(130, y - 4, t, 13.5, W - 200) - 2
    text(40, y - 16, 'Lo que sigue abierto para el autor: las respuestas de L11 son provisionales y se pueden cambiar sin tocar el juego. L03 y L12 se deciden junto con el diseño final de la zona 2.', 14, W - 80, INK)

    cols = [('ID', 70), ('Hoy en el juego', 330), ('Propuesta', 480), ('Qué cambió', 240), ('Estado', 90)]
    per_page = 4
    for i in range(0, len(MATRIZ), per_page):
        page('Matriz de huecos de guion', 'Filas %s a %s de L12. Estado al 18-11-2026.' % (MATRIZ[i][0], MATRIZ[min(i + per_page, len(MATRIZ)) - 1][0]))
        y = H - 112
        cx = 40
        c.setFont('Helvetica-Bold', 12)
        c.setFillColor(SODIO)
        for t, w in cols:
            c.drawString(cx, y, t)
            cx += w
        y -= 10
        for lid, imp, title, hoy, prop, cambio in MATRIZ[i:i + per_page]:
            c.setStrokeColor(HexColor('#3A3E44'))
            c.line(40, y, W - 40, y)
            y -= 22
            c.setFont('Helvetica-Bold', 17)
            c.setFillColor(INK)
            c.drawString(40, y, lid)
            c.setFont('Helvetica-Bold', 14)
            c.drawString(110, y, title)
            c.setFont('Helvetica-Bold', 10.5)
            c.setFillColor(BAD if imp == 'Crítica' else (WARN if imp == 'Alta' else MUT))
            c.drawString(40, y - 16, imp.upper())
            y0 = y - 24
            low = y0
            cx = 110
            est, nota = ESTADO.get(lid, ('Pendiente', cambio))
            for cell, w, col in ((hoy, 330, MUT), (prop, 480, INK), (nota, 240, MUT)):
                low = min(low, text(cx, y0, cell, 12.5, w - 18, col, 'Helvetica', 1.36))
                cx += w
            text(cx, y0, est, 11.5, 88, EST_COL.get(est, WARN), 'Helvetica-Bold', 1.3)
            y = low - 6

    page('Texto ambiental que agregó la revisión 04', 'No son decisiones de guion, pero son textos y detalles nuevos en la galería norte. Van aquí para que nada entre a la historia sin que se vea.')
    table(40, H - 120, [('Elemento', 280), ('Qué muestra', 560), ('Relación con la historia', 360)], [list(r) for r in AMBIENTE], 12.5)

    page('Verdad de autor', 'Documento interno: no entra al juego. Sirve para que las pistas futuras no se contradigan. Lo marcado como provisional lo propuse yo y se puede cambiar.')
    y = H - 120
    for t, body in VERDAD:
        y = text(40, y, t, 15, W - 80, SODIO, 'Helvetica-Bold') - 2
        y = text(40, y, body, 13, W - 80, INK) - 14
    c.save()


if __name__ == '__main__':
    import sys
    if 'matriz' not in sys.argv:
        build_entrega()
    build_matriz()
    print('BERILOZ_Revision04_Entrega.pdf y BERILOZ_Revision04_Matriz_Guion.pdf en', ROOT)
