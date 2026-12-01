"""PDF con la historia de Beriloz tal como esta hoy en el juego (renders/BERILOZ_historia.pdf).
Los documentos citados son los textos reales del juego (notas, registros y terminal)."""
import os
from reportlab.lib.pagesizes import A4
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_LEFT
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (SimpleDocTemplate, Paragraph, Spacer, PageBreak, Table, TableStyle, Image, KeepTogether)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = os.path.join(ROOT, 'godot', 'fonts')
R = os.path.join(ROOT, 'renders')
pdfmetrics.registerFont(TTFont('Barlow', os.path.join(F, 'Barlow-Medium.ttf')))
pdfmetrics.registerFont(TTFont('BarlowB', os.path.join(F, 'Barlow-Bold.ttf')))
pdfmetrics.registerFont(TTFont('Cond', os.path.join(F, 'BarlowCondensed-Bold.ttf')))
pdfmetrics.registerFont(TTFont('Courier', os.path.join(F, 'CourierPrime.ttf')))
pdfmetrics.registerFont(TTFont('Mano', os.path.join(F, 'Caveat.ttf')))

INK = colors.HexColor('#1E1B18')
OCRE = colors.HexColor('#9A6A1E')
GRIS = colors.HexColor('#6B655E')
PAPEL = colors.HexColor('#F3EEE4')

h1 = ParagraphStyle('h1', fontName='Cond', fontSize=26, leading=30, textColor=INK, spaceBefore=6, spaceAfter=10, keepWithNext=1)
h2 = ParagraphStyle('h2', fontName='Cond', fontSize=16, leading=20, textColor=OCRE, spaceBefore=12, spaceAfter=4, keepWithNext=1)
body = ParagraphStyle('b', fontName='Barlow', fontSize=10.5, leading=15.5, textColor=INK, spaceAfter=7, alignment=TA_LEFT)
small = ParagraphStyle('s', parent=body, fontSize=9, leading=13, textColor=GRIS)
doc_st = ParagraphStyle('d', fontName='Courier', fontSize=8.8, leading=12.2, textColor=INK)
mano = ParagraphStyle('m', fontName='Mano', fontSize=14, leading=16, textColor=INK)
cap = ParagraphStyle('c', parent=small, fontSize=8.5, leading=11, spaceBefore=2, spaceAfter=10)


def P(t, st=body):
    return Paragraph(t, st)


def docbox(title, text, st=doc_st):
    """Documento del juego citado tal cual, en una caja de papel."""
    lines = [Paragraph('<font name="BarlowB" size="8.5" color="#6B655E">%s</font>' % title.upper(), small)]
    lines.append(Paragraph(text.replace('\n', '<br/>'), st))
    t = Table([[lines]], colWidths=[15.2 * cm])
    t.setStyle(TableStyle([('BACKGROUND', (0, 0), (-1, -1), PAPEL), ('BOX', (0, 0), (-1, -1), 0.5, colors.HexColor('#CFC6B6')),
                           ('LEFTPADDING', (0, 0), (-1, -1), 10), ('RIGHTPADDING', (0, 0), (-1, -1), 10),
                           ('TOPPADDING', (0, 0), (-1, -1), 7), ('BOTTOMPADDING', (0, 0), (-1, -1), 8)]))
    return KeepTogether([t, Spacer(1, 9)])


def shot(name, caption, w=15.2 * cm):
    p = os.path.join(R, 'juego_%s.png' % name)
    if not os.path.exists(p):
        return Spacer(1, 1)
    im = Image(p, width=w, height=w * 9 / 16)
    return KeepTogether([im, P(caption, cap)])


def table(rows, widths):
    t = Table([[P(c, small if j else ParagraphStyle('k', parent=small, fontName='BarlowB', textColor=INK)) for j, c in enumerate(r)] for r in rows],
              colWidths=widths)
    t.setStyle(TableStyle([('VALIGN', (0, 0), (-1, -1), 'TOP'), ('LINEBELOW', (0, 0), (-1, -1), 0.3, colors.HexColor('#D8D0C2')),
                           ('TOPPADDING', (0, 0), (-1, -1), 3), ('BOTTOMPADDING', (0, 0), (-1, -1), 4)]))
    return KeepTogether([t, Spacer(1, 8)])


def deco(c, d):
    c.saveState()
    c.setFont('Barlow', 8)
    c.setFillColor(GRIS)
    if d.page > 1:
        c.drawString(2.2 * cm, 1.3 * cm, 'BERILOZ · La historia')
        c.drawRightString(A4[0] - 2.2 * cm, 1.3 * cm, str(d.page))
    c.restoreState()


def cover(c, d):
    c.saveState()
    c.setFillColor(colors.HexColor('#0E0D0C'))
    c.rect(0, 0, A4[0], A4[1], fill=1, stroke=0)
    p = os.path.join(R, 'juego_m_perfo.png')
    if os.path.exists(p):
        c.drawImage(p, 0, A4[1] * 0.42, width=A4[0], height=A4[0] * 9 / 16, preserveAspectRatio=False)
        c.setFillColor(colors.Color(0.055, 0.05, 0.047, 0.55))
        c.rect(0, A4[1] * 0.42, A4[0], A4[0] * 9 / 16, fill=1, stroke=0)
    c.setFillColor(colors.HexColor('#ECE4D6'))
    c.setFont('Cond', 64)
    c.drawString(2.2 * cm, A4[1] * 0.3, 'BERILOZ')
    c.setFont('Cond', 20)
    c.setFillColor(colors.HexColor('#C99B50'))
    c.drawString(2.3 * cm, A4[1] * 0.3 - 1.0 * cm, 'La historia')
    c.setFont('Barlow', 10)
    c.setFillColor(colors.HexColor('#A39A8C'))
    c.drawString(2.3 * cm, A4[1] * 0.3 - 1.8 * cm, 'Yacimiento Santa Bárbara · nivel -640 · noche del 16 de noviembre de 2071')
    c.drawString(2.3 * cm, 2.0 * cm, 'Documento de trabajo · estado del juego al 16-11-2026')
    c.restoreState()


S = []
S.append(PageBreak())

# ------------------------------------------------------------------ 1
S.append(P('1. Lo que hay debajo', h1))
S.append(P('Mucho antes de que existiera la mina, debajo de lo que hoy es el yacimiento Santa Bárbara quedó encerrado '
           'algo que la gente de antes llamaba Beriloz. En el Apocalipsis se habla de unos ángeles atados junto al gran río, '
           '«preparados para la hora, día, mes y año», que serán soltados cuando llegue el momento. Beriloz es uno de esos que '
           'esperan: un demonio sellado en el abismo, guardado para el final y no para ahora.'))
S.append(P('El sello es el berilo rojo, un cristal que en la roca de Santa Bárbara se presenta en masas grandes y que no se '
           'comporta como un mineral cualquiera. Sus canales tienen inclusiones que nadie ha podido identificar, se mantiene '
           'tibio aunque la galería esté fría y, cuando se lo saca de su lugar, algo del otro lado lo nota. Mientras el berilo '
           'siga entero en la roca, Beriloz sigue abajo.'))
S.append(P('Nada de esto aparece en los papeles de la compañía. Para la empresa, el berilo rojo es solo un material raro y '
           'muy valioso, y la cavidad que marcan los sondajes es un objetivo de producción.'))

# ------------------------------------------------------------------ 2
S.append(P('2. Santa Bárbara y Berilios-Z', h1))
S.append(P('Es el año 2071. El yacimiento Santa Bárbara lo opera Berilios-Z, que ante el Estado declara que saca cobre. En '
           'realidad, desde hace un tiempo la compañía sigue en el nivel -640 una veta de berilo rojo bajo un programa interno '
           'llamado BRL-Z, que ya lleva 41,2 kg extraídos. La galería 7 es la que tiene la ley más alta que la empresa ha '
           'registrado, y la meta del trimestre es llegar a la cavidad que el sondaje G7-13 marcó detrás de la frente.'))
S.append(P('El responsable del programa es el ingeniero Elías Cinabar, de la Gerencia de Proyectos. Es el villano humano de '
           'la historia: sabe que las muestras son raras, le pide a la geóloga que no lo escriba en los informes y mantiene la '
           'tronadura programada aunque la gente que está abajo le avisa que algo no anda bien.'))
S.append(docbox('Terminal de la estación · Programa BRL-Z · confidencial',
                'Berilios-Z · Resumen trimestral\n\nProducción acumulada de BRL-Z en Santa Bárbara: 41,2 kg.\n'
                'La galería 7 tiene la ley más alta que ha registrado la compañía.\n\n'
                'Meta del trimestre: llegar a la cavidad que marcó el sondaje G7-13.\n'
                'En los informes al Estado la producción se declara como cobre.'))

# ------------------------------------------------------------------ 3
S.append(PageBreak())
S.append(P('3. Quiénes estaban esa noche', h1))
S.append(P('El turno C', h2))
S.append(table([
    ['R. Galen', 'Supervisor del turno. Exige permiso de trabajo para entrar a la galería 7 y le dice a la gente que, si preguntan afuera, se sigue la veta de cobre «y punto». Firmó el retiro de explosivos de las 02:30.'],
    ['S. Opalinski', 'Geóloga. Es la primera en entender que el berilo de la galería 7 no es normal: anota que el testigo G7-13 marca 31 °C y no se enfría, y que de noche se escucha un golpe lento detrás de la frente, cada cuatro segundos.'],
    ['J. Talbot', 'Operador.'],
    ['A. Kobel', 'Mecánico. Arregló el freno del scoop y dejó por escrito que la radio del equipo se llena de estática al pasar por la galería 7 y que la brújula apunta hacia la frente.'],
    ['T. Paz', 'Ayudante, en su primer mes. Escribe notas para su mamá que no manda, se fija en las cosas que los demás callan y lleva una libreta. Su voz es la que se oye por radio.'],
    ['Á. Litvak', 'Eléctrica. A las 03:04 midió corriente en un cable que estaba abierto, bloqueó el alimentador del ramal G7 con su candado y se fue a la frente con Kobel. Dejó escrito que nadie lo repusiera sin ella.'],
], [3.2 * cm, 12.0 * cm]))
S.append(P('Los robots de faena', h2))
S.append(P('En Santa Bárbara los robots ayudan en todo, pero la regla es que no bajan al nivel sin un humano a cargo. Por eso, '
           'cuando se pierde el contacto, no pueden ir a ver qué pasó, y le corresponde al jefe de mina.'))
S.append(table([
    ['CENTINELA S-1', 'Guardia del control de acceso. Fue el que avisó al jefe de mina y a la Asociación de Seguridad. Tapa la puerta al pasillo hasta que uno está equipado.'],
    ['CAPATAZ U-1', 'Robot capataz de la estación de arriba. Explica la situación y manda al jefe de mina a buscar su equipo.'],
    ['TOPO-3', 'Robot de muestras, junto a la compuerta. Entrega el analizador de gases y las raciones.'],
    ['MULA-7', 'Robot de carga. Se quedó arriba ordenando cajas. Recibía los informes de PERFO-2 por el canal de servicio.'],
    ['PERFO-2', 'Robot perforador. Bajó con el turno C y avisó por el canal de servicio que el eco del georradar sonaba hueco, y después solo mandó estática. Quedó aplastado en el derrumbe de la frente.'],
], [3.2 * cm, 12.0 * cm]))
S.append(P('El jefe de mina', h2))
S.append(P('El jugador es el jefe de mina. Vive en el campamento, a cinco minutos del pique, y por eso llega a las 03:31, '
           'antes que la brigada de rescate, que viene desde la ciudad y tarda hora y media. Como los robots no pueden bajar '
           'solos, la gerencia le autoriza un reconocimiento inicial limitado: recorrer el nivel sin entrar a la galería 7, '
           'reponer la comunicación y esperar a la brigada en la estación. Lo que lo hace pasar de ahí es la voz de Paz por la '
           'radio. Su clave de acceso es 2071 y está impresa en su credencial.'))

# ------------------------------------------------------------------ 4
S.append(PageBreak())
S.append(P('4. La noche del 16 de noviembre', h1))
S.append(P('Lo que pasó antes de que llegara el jefe de mina se arma con los registros que hay repartidos por la estación de '
           'arriba y por el nivel -640.'))
S.append(table([
    ['22:00', 'Baja el turno C completo en la jaula 1, con PERFO-2. Se llevan casi todo el botiquín de la estación.'],
    ['22:40', 'Baja una caja sellada para geología, firmada por Cinabar.'],
    ['01:00', 'T. Paz hace el control de la cámara refugio y anota que se escucha algo raspando debajo del piso del contenedor.'],
    ['01:15', 'La jaula sube vacía para el cambio de baterías.'],
    ['02:30', 'Galen retira del polvorín 48 cartuchos de emulsión y 48 detonadores para la frente G7.'],
    ['02:41', 'Alguien retira una caja adicional de explosivos. La firma es ilegible, no corresponde a nadie del turno y la caja no aparece en la frente.'],
    ['02:55', 'Disparo del alimentador por falla a tierra en el ramal G7. Litvak lo repone.'],
    ['03:01', 'Vuelve a disparar. El aislamiento está perfecto.'],
    ['03:04', 'Litvak mide corriente con el ramal abierto: algo la está induciendo en el cable cerca de la frente.'],
    ['03:05', 'Litvak bloquea el alimentador con su candado y va a la frente con Kobel.'],
    ['03:10', 'Se dispara la tronadura en la frente de la galería 7, como estaba programada.'],
    ['03:11', 'La cámara 3 graba polvo y, detrás de la frente, marcos de madera muy antiguos. Paz anota que el eco volvió hueco, que sale aire frío por una grieta y que huele a moneda. Del otro lado se oyen tres golpes.'],
    ['03:12', 'Retumbo en el nivel. Por radio alguien alcanza a decir «...¿escucharon eso?...» y se corta. Se pierden la radio, la telemetría y las cámaras de todo el -640. El reloj del microondas de arriba queda parpadeando 03:12.'],
    ['03:14', 'Alarma de ventilación en el ramal G7, silenciada desde superficie. La jaula queda detenida arriba, en la estación de acceso.'],
    ['03:16', 'El CENTINELA S-1 avisa a la Asociación de Seguridad.'],
    ['03:19', 'La cámara refugio del -640 marca la puerta cerrada desde adentro. Nadie contesta el intercomunicador.'],
    ['03:31', 'Llega el jefe de mina.'],
], [1.6 * cm, 13.6 * cm]))
S.append(docbox('Libreta de T. Paz', '16/11, 03:11. El eco volvió hueco y la geóloga se puso blanca. Galen dice que nadie se acerca hasta que baje el polvo.\n\n'
                'Sale aire frío por una grieta del lado izquierdo de la frente, y huele a moneda.\n\n'
                'Tres golpes del otro lado. Kobel dice que es la roca asentándose, pero la roca no golpea tres veces.', mano))

# ------------------------------------------------------------------ 5
S.append(PageBreak())
S.append(P('5. Lo que vive el jugador', h1))
S.append(P('Arriba: el acceso y la estación', h2))
S.append(P('El juego empieza en un vestíbulo sellado y silencioso. El jefe de mina abre la puerta hermética con su clave y '
           'entra a la salita del control de acceso, donde el CENTINELA S-1 le cierra el paso al pasillo. Ahí están su casco y '
           'su mochila colgados en el perchero. Cuando está equipado, el guardia se hace a un lado y abre la puerta sur.'))
S.append(P('El pasillo de acceso tiene un tramo donde se cayó una bandeja de cables y hay que pasar agachado. En la estación '
           'de arriba lo esperan los robots: el CAPATAZ U-1 le cuenta lo que se sabe, TOPO-3 le entrega el analizador de gases '
           'y las raciones, y MULA-7 sigue ordenando cajas. Por todas partes hay rastros de una noche que se cortó de golpe: '
           'una taza de café a medio tomar, la foto del turno en la fiesta de Santa Bárbara, el tablero de fichas con las seis '
           'personas adentro y una ficha de más, la 13, que no es de nadie.'))
S.append(shot('pas_sala', 'Sala de la estación de arriba.'))
S.append(P('La bajada en la jaula', h2))
S.append(P('En la sala del pique espera la jaula 1, abierta. El jefe de mina entra, toca el timbre de la botonera y la reja de '
           'la estación baja delante suyo, la puerta de tijera se cierra y la jaula arranca con un tirón. Durante la bajada se ven '
           'pasar el hormigón y las vigas del pique a través de los barrotes. En el -640 la jaula frena de golpe, rebota en el '
           'cable y se abre del otro lado.'))
S.append(shot('viaje_4_bajando', 'Bajando por el pique en la jaula 1.'))
S.append(P('El nivel -640 a oscuras', h2))
S.append(P('El nivel está sin energía, con solo las luces de emergencia, que tienen batería propia. La jaula tiene retorno '
           'automático: si pasa noventa segundos sin carga cierra sus rejas y vuelve a superficie, y su luz '
           'se apaga allá arriba. Un letrero en la estación lo explica.'))
S.append(P('Para devolverle la energía al nivel hay que llegar a la subestación. El alimentador principal sigue con el '
           'candado de Litvak y no se toca, porque un candado de bloqueo solo lo saca su dueño. Al lado está el circuito auxiliar '
           'de emergencia, que alimenta el alumbrado, las puertas y la ventilación: con el retumbo se le cayó encima un paño de '
           'malla, que se corta con la cizalla del taller, y tiene el fusible reventado, que se cambia por uno de tablero. Con '
           'eso vuelve la luz, y la puerta de la galería 7 se abre aunque su tablero dice que depende del ramal que Litvak dejó '
           'bloqueado. Al volver la luz se pueden recorrer el taller y su scoop, el comedor con la gruta de Santa '
           'Bárbara, el cruce 4, la cámara refugio (donde se oyen golpes que se callan en seco cuando uno llega a la puerta), el '
           'ventilador principal, el sumidero con el agua tibia, el container de geología y el polvorín. En el taller, un casco '
           'se cae solo de su repisa.'))
S.append(shot('m_galeria_n_luz', 'La galería de transporte con la energía de vuelta.'))
S.append(docbox('Bitácora eléctrica, nivel -640 (Á. Litvak)', '02:55  Disparo del alimentador por falla a tierra en el ramal G7. Repuse.\n'
                '03:01  Disparó otra vez. Medí el aislamiento tres veces y está perfecto.\n'
                '03:04  El amperímetro marca corriente con el ramal abierto. No viene del transformador, algo la está induciendo en el cable cerca de la frente.\n'
                '03:05  Bloqueo el alimentador hasta revisar en terreno. Voy a la frente con Kobel.\n\nNadie lo reponga sin mí.'))
S.append(P('La galería 7 y la frente', h2))
S.append(P('Con energía se abre la puerta neumática de la galería 7. Más allá, la galería atraviesa una caverna natural con '
           'una laguna, estalactitas y barro, y termina en la frente de la tronadura. Ahí está PERFO-2, tendido de espaldas bajo '
           'un planchón de roca, con el brazo perforador arrancado, soltando chispas y un fluido rojo oscuro que parece sangre. '
           'Sus ojos todavía se apagan y se prenden.'))
S.append(shot('m_perfo', 'PERFO-2 aplastado en la frente de la galería 7.'))
S.append(P('La frente está tapada por rocas grandes. Con la picota se rompen y aparece la grieta por donde salía el aire frío, '
           'que solo se pasa agachado. Detrás de la grieta todo se derrumba y no hay vuelta atrás. Al fondo está el pique ciego '
           '7-B, que no está en ningún plano, con una escalera de madera vieja que baja.'))
S.append(P('Zona 2: las labores antiguas', h2))
S.append(P('La escalera estaba podrida y el último tramo cede. El jefe de mina cae a unas galerías antiguas, con marcos de '
           'madera, rieles angostos y herramientas de mano, las mismas que mostró la cámara 3. Ahí abajo está Beriloz. La '
           'criatura patrulla, escucha y busca; el jefe de mina tiene que esconderse en cajones, distraerla tirando piedras lejos '
           'y encontrar dinamita y un mechero para volar un derrumbe y salir. Si Beriloz lo alcanza dos veces, muere.'))
S.append(P('Esta zona todavía es un mapa de prueba para el monstruo y su comportamiento. Su historia y su forma final se van a '
           'trabajar más adelante.', small))
S.append(shot('z2_monstruo', 'Zona 2, mapa de prueba del monstruo.'))

# ------------------------------------------------------------------ 6
S.append(PageBreak())
S.append(P('6. Las pistas', h1))
S.append(P('El juego no le explica al jugador qué es Beriloz. Lo que hay son pistas sueltas en papeles, pantallas y objetos, '
           'que juntas dejan ver que la compañía sabía más de lo que decía y que algo empezó a moverse antes de la tronadura.'))
S.append(table([
    ['El berilo tibio', 'Opalinski anota que el testigo G7-13 marca 31 °C con 18 °C de ambiente y que no se enfría. En la estación de arriba hay otro testigo rotulado «G7-13: hueco?», liso y casi pulido.'],
    ['El golpe lento', 'La geóloga escuchó un golpe muy lento detrás de la frente, cada cuatro segundos, y apagó la bomba del sumidero para estar segura de que no era eso.'],
    ['La corriente', 'Litvak midió corriente en un ramal abierto que no venía del transformador.'],
    ['El agua tibia', 'Desde el 14 el sumidero sube aunque las bombas estén en marcha, y el agua sale tibia y con olor a hierro.'],
    ['Lo que raspa', 'En el control de la cámara refugio, Paz anotó que se escucha algo raspando debajo del piso del contenedor.'],
    ['La radio y la brújula', 'Kobel dejó escrito que la radio del scoop se llena de estática en la galería 7 y que la brújula apunta hacia la frente.'],
    ['La ficha 13', 'En el tablero de fichas hay seis en INTERIOR MINA y una séptima, la 13, que no corresponde a ningún trabajador activo.'],
    ['La caja de más', 'A las 02:41 alguien retiró una caja de explosivos con una firma ilegible que no es de nadie del turno, y esa caja no está en la frente.'],
    ['Los marcos viejos', 'Detrás de la frente hay labores muy antiguas, con marcos de madera y rieles angostos, que no figuran en los planos de la compañía ni en el catastro minero. En la estación de arriba alguien las dibujó a lápiz en un plano con la pregunta «¿labores viejas?».'],
    ['Cinabar', 'Pide las muestras G7-11 a G7-13 selladas y que no se le informe nada de la galería 7 a la Asociación de Seguridad.'],
    ['El cuerpo masivo', 'Los 41,2 kg extraídos eran vetillas de la periferia y se enfriaron enseguida. El G7-13 no se enfría: lo que hay detrás de la frente es un solo cuerpo, y la tronadura del 16 es la primera que lo fractura.'],
    ['El sondaje', 'El registro del G7-13 tiene 2,8 m «sin recuperación» donde las barras cayeron, corregido con otra letra a «roca maciza». Cerca del cuerpo masivo los instrumentos fallan: la brújula, la radio y el amperímetro.'],
    ['Las 412 toneladas', 'En la terminal de arriba, la declaración de octubre dice 412 t de cobre desde la galería 7, que ese mes no mandó marina a planta. Cinabar anotó al margen que se cuadra con el -580.'],
    ['El fluido rojo', 'El fluido hidráulico de la faena viene teñido de rojo para ver las fugas. Hay un tambor en la batea del taller y una mancha bajo el scoop, igual a la que deja PERFO-2.'],
    ['La puerta G7', 'Abre con el circuito auxiliar aunque su tablero dice que depende del ramal que Litvak bloqueó.'],
], [3.4 * cm, 11.8 * cm]))
S.append(docbox('Cuaderno de S. Opalinski', '14/11. Testigo G7-13: berilo rojo masivo. Los canales del cristal tienen inclusiones que no son agua ni CO2. A 18 °C ambiente el testigo marca 31 °C y no se enfría.\n\n'
                '15/11. Cinabar no quiere que lo anote. Dice que es "un activo estratégico".\n\n'
                '15/11, noche. Puse el oído contra la frente después del turno. Hay un golpe muy lento, cada cuatro segundos. No es la bomba del sumidero, la apagué para estar segura.'))
S.append(docbox('Correo impreso de E. Cinabar', 'De: Elías Cinabar <ecinabar@berilios-z.com>\nPara: Silvia Opalinski\nAsunto: RE: G7-13\n\n'
                'Silvia, te pido que no sigas enviando estas observaciones por correo. El programa BRL-Z depende de que la galería 7 llegue a la cavidad este trimestre.\n\n'
                'La tronadura se hace el 16 a las 03:10 como está programada. Las muestras me las entregas a mí, selladas.\n\nSaludos,\nE.'))

# ------------------------------------------------------------------ 7
# ------------------------------------------------------------------ 7 y 8: conversaciones y radio
import re
G = os.path.join(ROOT, 'godot', 'game')
wsrc = open(os.path.join(G, 'world.gd'), encoding='utf-8').read()
msrc = open(os.path.join(G, 'mine640.gd'), encoding='utf-8').read()
blk = wsrc[wsrc.index('const LINES := {'):]
blk = blk[:blk.index('\n}\n')]
LINES = {}
for m in re.finditer(r'"(\w+)": \[(.*?)\]', blk, re.S):
    LINES[m.group(1)] = [x.replace('\\n', ' ') for x in re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(2))]

COL = {'CENTINELA S-1': '#3E7FA0', 'CAPATAZ U-1': '#B5761C', 'TOPO-3': '#8C6E1E', 'MULA-7': '#5E6A63', 'JEFE DE MINA': '#6B655E',
       'T. PAZ (RADIO)': '#A23B2A', 'PERFO-2': '#A23B2A'}
line_st = ParagraphStyle('ln', parent=body, leftIndent=0.4 * cm, spaceAfter=3)
when_st = ParagraphStyle('w', parent=small, fontName='BarlowB', textColor=GRIS, spaceBefore=8, spaceAfter=3, keepWithNext=1)


def talk(who, lines, when):
    out = [P(when, when_st)]
    # un titulo de seccion justo antes no queda solo al pie de la pagina
    while S and isinstance(S[-1], Paragraph) and S[-1].style.name in ('h2',) :
        out.insert(0, S.pop())
    for t in lines:
        if t.startswith('(') and t.endswith(')'):
            out.append(P('<i>%s</i>' % t, ParagraphStyle('e', parent=line_st, textColor=GRIS)))
        else:
            out.append(P('<font name="BarlowB" color="%s">%s</font>   %s' % (COL.get(who, '#1E1B18'), who, t), line_st))
    S.append(KeepTogether(out))


S.append(PageBreak())
S.append(P('7. Las conversaciones de los robots', h1))
S.append(P('Estas son todas las líneas que dicen los robots, en el orden en que el jugador las escucha. Se sacan directo '
           'del juego, así que si se cambia un texto allá, este documento se actualiza al volver a generarlo.'))
S.append(P('Control de acceso · CENTINELA S-1', h2))
talk('CENTINELA S-1', LINES.get('guardia_bienvenida', []), 'Al entrar a la salita (antes de hablar lo escanea con un haz rojo)')
talk('CENTINELA S-1', LINES.get('guardia_casco', []), 'Cuando el jefe toma la mochila')
talk('CENTINELA S-1', LINES.get('guardia_lampara', []), 'Cuando enciende la lámpara del casco')
talk('CENTINELA S-1', ['Antes de entrar al pasillo tiene que equiparse con la mochila, el casco y la lámpara encendida. (+ el objetivo del momento)'], 'Si le habla sin estar equipado')
talk('CENTINELA S-1', LINES.get('guardia_acceso', []), 'Cuando le habla ya equipado (después se corre a un lado y abre la puerta)')
talk('CENTINELA S-1', ['Mantendré el acceso hasta que llegue la brigada, jefe.', 'El CAPATAZ U-1 lo espera en la estación. Pase agachado bajo la bandeja, que esos cables siguen con corriente.'], 'Si le habla otra vez')
S.append(P('Estación de arriba · CAPATAZ U-1', h2))
talk('CAPATAZ U-1', LINES.get('capataz_briefing', []), 'Primera charla en la estación')
talk('CAPATAZ U-1', ['Seguimos sin señal del nivel -640, jefe. Cada minuto cuenta.'], 'Si le habla otra vez')
S.append(P('La compuerta · TOPO-3', h2))
talk('TOPO-3', ['Primero hable con el CAPATAZ, jefe. Él le explicará la situación.'], 'Si le habla antes que al CAPATAZ')
talk('TOPO-3', LINES.get('topo_analizador', []), 'Primera charla (entrega la carcasa y la celda del analizador)')
talk('TOPO-3', LINES.get('topo_raciones', []), 'Cuando el analizador ya está armado (entrega barras de cereal y agua, y abre la compuerta)')
S.append(P('Control de faena · MULA-7', h2))
talk('MULA-7', LINES.get('mula_trabajando', []), 'Mientras ordena las cajas')
talk('MULA-7', LINES.get('mula_listo', []), 'Cuando terminó de ordenar')
talk('MULA-7', LINES.get('mula_relato', []), 'Lo que cuenta de PERFO-2 (sigue a cualquiera de las dos anteriores)')

S.append(PageBreak())
S.append(P('8. La radio y las grabaciones', h1))
S.append(P('En el nivel -640 no queda nadie para hablar. Lo que se escucha llega por la radio, por el teléfono del pique y '
           'por la caja negra de PERFO-2.'))
S.append(P('Arriba: la radio de la estación', h2))
talk('JEFE DE MINA', ['«Nivel -640, aquí superficie, cambio.»', '(solo estática; el canal 4 sigue abierto)'], 'Al usar la radio de la sala de control')
m = re.search(r'func _radio_voice\(\).*?start_dialog\(null, \[(.*?)\], Callable', msrc, re.S)
paz = re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1)) if m else []
S.append(P('Abajo: la radio del comedor, canal 4', h2))
S.append(P('Cuando el jefe de mina entra al comedor, la radio que está sobre la mesa habla sola. Es la voz de T. Paz, el '
           'ayudante del primer mes.'))
talk('T. PAZ (RADIO)', paz, 'La radio del comedor se enciende sola al entrar')
talk('JEFE DE MINA', ['«Aquí el jefe de mina, ¿me copian?»', '(solo vuelve estática del canal 4)'], 'Si después aprieta el botón de la radio')
S.append(P('El teléfono del pique', h2))
S.append(P('Después de oír a Paz, cuando el jefe de mina vuelve a la estación, el teléfono del pique suena una vez. Si lo '
           'contesta, la línea está abierta y se oye un eco grande, como de una sala vacía; alguien respira muy despacio y '
           'después cortan. Si llama él a la superficie, al anexo 100, suena ocupado.'))
m = re.search(r'func _blackbox\(w\).*?start_dialog\(null, \[(.*?)\], func', msrc, re.S)
bb = re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1)) if m else []
S.append(KeepTogether([P('La caja negra de PERFO-2', h2),
                       P('En la frente, junto a PERFO-2 aplastado, se puede leer el registro de su caja negra. Es lo más cercano a saber '
                         'qué pasó en la galería 7 entre las 03:09 y las 03:12.'),
                       docbox('Caja negra · PERFO-2 · INV-0461', '\n'.join(bb))]))

S.append(PageBreak())
S.append(P('9. Lo que todavía no se sabe', h1))
S.append(P('Hay preguntas que el juego deja abiertas a propósito: dónde está el turno C, quién cerró la cámara refugio desde '
           'adentro a las 03:19, de quién es la ficha 13, quién se llevó la caja de explosivos de las 02:41 y para qué, y qué '
           'hay en la caja sellada BRL-Z que bajó a las 22:40.'))
S.append(P('Ideas conversadas que todavía no están en el juego', h2))
S.append(P('Estas ideas se propusieron durante el trabajo, pero no están construidas ni decididas. Quedan anotadas para '
           'elegir cuáles usar.', small))
S.append(table([
    ['Socavón colonial de 1741', 'Las labores antiguas detrás de la frente serían un socavón de la Colonia, trabajado bajo un tal Fray Tomás, que habría encontrado el berilo y lo habría dejado en su lugar a propósito.'],
    ['Paz desde las 03:12', 'La voz de T. Paz que se oye por radio seguiría hablando, pero Paz habría muerto a las 03:12.'],
    ['El minero cristalizado', 'Un minero del turno encontrado vivo y cubierto de berilo rojo, como si la roca lo estuviera tomando.'],
    ['El Alicanto', 'Usar el mito minero del Alicanto, el ave que brilla de noche y lleva a los mineros a las vetas o a la muerte, como lo que los antiguos vieron de Beriloz.'],
], [4.0 * cm, 11.2 * cm]))

doc = SimpleDocTemplate(os.path.join(R, 'BERILOZ_historia.pdf'), pagesize=A4, leftMargin=2.2 * cm, rightMargin=2.2 * cm,
                        topMargin=2.0 * cm, bottomMargin=2.0 * cm, title='Beriloz · La historia', author='Beriloz')
doc.build(S, onFirstPage=cover, onLaterPages=deco)
print(os.path.join(R, 'BERILOZ_historia.pdf'))
