"""REVISION ARTISTICA 04: piezas de ingenieria de la galeria de transporte (godot/models/props_r04.glb).

Se construyen con las mismas primitivas de build_props.py (se ejecuta su cabecera, sin rehacer toda la
biblioteca) y usan las mismas familias de material (M_galv, M_steel, M_steel_dark...), asi en Godot reciben
las texturas compartidas del juego.

Convencion de las piezas de muro: la espalda apoya en el plano y = 0 y el cuerpo sale hacia -Y (en Godot,
+Z local apunta desde el muro hacia la galeria). Las piezas lineales (tubo, copla) van a lo largo de X.

Uso: blender -b -P tools/build_props_r04.py            -> godot/models/props_r04.glb
     blender -b -P tools/build_props_r04.py -- --tiles -> ademas renders/props_r04/<pieza>.png
Referencias reales consultadas: soporteria de servicios en galerias (mensulas de angulo con abrazaderas U,
tuberia de acero ranurada con coplas de dos mitades, HDPE con manguitos de electrofusion), ganchos
portacables, pernos de anclaje con planchuela abovedada, ventilador auxiliar axial con campana y reduccion a
manga, estaciones de servicio de aire y agua con valvula de bola y manometro.
"""
import os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_src = open(os.path.join(ROOT, 'tools', 'build_props.py'), encoding='utf-8').read()
exec(_src[:_src.index('# ------------------------------------------------------------------ SALA A')])
# (23-11) tambien las etiquetas impresas (LBL, print_arc) para la lata de la basura
for _fn in ('def print_quad(', 'def print_arc(', 'def LBL(', 'def LBLsub(', 'def armor('):
    _a = _src.index(_fn)
    _b = _src.index(chr(10) + 'def ', _a + 5)
    exec(_src[_a:_b])

HOSE = mat('hose_blue', '#2E4A66', 0.7)
PE = mat('duct_black', '#1C1E1F', 0.85)
EVAC = mat('evac_box', '#1E2A24', 0.5, 0.3)


def bar(a, b, r, m, n=10):
    a = Vector(a)
    b = Vector(b)
    d = b - a
    ob = cyl(r, d.length, (0, 0, 0), m, (0, 0, 0), n)
    ob.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    ob.location = (a + b) / 2
    return ob


def hexnut(loc, r=0.011, h=0.009, m=STEEL, rot=(90, 0, 0)):
    return cyl(r, h, loc, m, rot, 6)


def ubolt(x, y, z, r, m=STEEL):
    """Abrazadera U sobre un tubo de radio r centrado en (y, z), con las patas hacia abajo y sus tuercas."""
    rr = r + 0.006
    p = [tube([(x, y + rr * math.cos(math.pi * k / 8), z + rr * math.sin(math.pi * k / 8)) for k in range(9)], 0.005, m, 6)]
    for s in (-1, 1):
        p.append(cyl(0.005, r + 0.03, (x, y + s * (r + 0.006), z - (r + 0.03) / 2), m, n=6))
        p.append(cyl(0.011, 0.008, (x, y + s * (r + 0.006), z - r - 0.026), m, n=6))
    return p


# ------------------------------------------------------------------ SOPORTERIA
# centros de las tres lineas respecto al origen de la mensula (y hacia la galeria, z vertical)
LINES = {'aire': (-0.21, 0.27, 0.05), 'agua': (-0.21, 0.0, 0.04), 'dren': (-0.24, -0.33, 0.075)}


def mensula3():
    """Mensula de servicios: canal vertical apernado al muro con dos placas, tres brazos de angulo con su
    escuadra y una abrazadera U por linea. Origen en el plano del muro, a la altura de la linea del medio."""
    p = [box((0.06, 0.035, 0.86), (0, -0.0175, -0.03), GALV, 0.004)]
    for z in (0.34, -0.40):
        p.append(box((0.16, 0.008, 0.12), (0, -0.004, z), GALV, 0.003))
        for sx in (-0.055, 0.055):
            p.append(hexnut((sx, -0.012, z)))
            p.append(cyl(0.006, 0.02, (sx, -0.018, z), STEEL, (90, 0, 0), 6))
    for key in ('aire', 'agua', 'dren'):
        cy, cz, r = LINES[key]
        top = cz - r
        L = -cy + r + 0.05
        # brazo: angulo (ala horizontal + ala vertical)
        p.append(box((0.05, L, 0.006), (0, -L / 2 - 0.03, top - 0.003), GALV, 0.002))
        p.append(box((0.006, L, 0.045), (0.022, -L / 2 - 0.03, top - 0.026), GALV, 0.002))
        # escuadra diagonal
        p.append(bar((-0.02, -0.035, top - 0.14), (-0.02, -L * 0.8, top - 0.012), 0.006, GALV, 6))
        p += ubolt(0.0, cy, cz, r)
    prop('gn_mensula3', p)


def tubo():
    """Tubo liso de 1 m a lo largo de X, radio 5 cm (se escala en Godot)."""
    prop('gn_tubo', [cyl(0.05, 1.0, (0, 0, 0), STEEL, (0, 90, 0), 16, cap=False)])


def copla():
    """Copla ranurada de dos mitades (acero) para tubo de 5 cm de radio: dos orejas con perno."""
    p = [cyl(0.061, 0.055, (0, 0, 0), STEELD, (0, 90, 0), 16, 0.006)]
    for s in (-1, 1):
        p.append(box((0.05, 0.03, 0.022), (0, 0, s * 0.07), STEELD, 0.005))
        p.append(cyl(0.006, 0.05, (0, 0, s * 0.07), STEEL, (90, 0, 0), 6))
        p.append(cyl(0.011, 0.01, (0, 0.02, s * 0.07), STEEL, (90, 0, 0), 6))
        p.append(cyl(0.011, 0.01, (0, -0.02, s * 0.07), STEEL, (90, 0, 0), 6))
    prop('gn_copla', p)


def copla_pe():
    """Manguito de electrofusion (HDPE) para tubo de 5 cm de radio: camisa mas gruesa con dos bornes."""
    p = [cyl(0.06, 0.16, (0, 0, 0), PE, (0, 90, 0), 16, 0.008)]
    for x in (-0.05, 0.05):
        p.append(cyl(0.008, 0.016, (x, 0, 0.064), GALV, (0, 0, 0), 8))
    for x in (-0.08, 0.08):
        p.append(torus(0.0605, 0.0025, (x, 0, 0), PE, (0, 90, 0), 360, 16))
    prop('gn_copla_pe', p)


def codo():
    ob = sphere(0.0515, (0, 0, 0), STEEL, (1, 1, 1), 16, 10)
    for poly in ob.data.polygons:
        poly.use_smooth = True
    prop('gn_codo', [ob])


def pera():
    """Abrazadera colgante tipo pera para un tubo de 5 cm de radio (el tirante lo pone Godot): anillo
    partido, tuerca arriba."""
    p = [torus(0.058, 0.006, (0, 0, 0), GALV, (0, 90, 0), 360, 16),
         box((0.02, 0.03, 0.03), (0, 0, 0.07), GALV, 0.004),
         cyl(0.011, 0.01, (0, 0, 0.09), STEEL, n=6)]
    prop('gn_pera', p)


def gancho():
    """Gancho portacables: placa con perno de anclaje, pletina que baja y tres monturas en J.
    Los cables apoyan en y = -0.075 y z = -0.10, -0.22, -0.34."""
    p = [box((0.07, 0.006, 0.07), (0, -0.003, 0), GALV, 0.002), hexnut((0, -0.01, 0), 0.012),
         cyl(0.007, 0.03, (0, -0.02, 0), STEEL, (90, 0, 0), 6),
         box((0.03, 0.005, 0.42), (0, -0.0085, -0.2), GALV, 0.002)]
    for z in (-0.10, -0.22, -0.34):
        p.append(tube([(0, -0.011, z + 0.03), (0, -0.03, z - 0.02), (0, -0.075, z - 0.035), (0, -0.115, z - 0.01), (0, -0.12, z + 0.03)], 0.005, GALV, 6))
    prop('gn_gancho', p)


def perno():
    """Perno de anclaje: planchuela abovedada de 15 cm, tuerca hexagonal y punta de la barra."""
    pl = box((0.15, 0.006, 0.15), (0, -0.003, 0), STEELD, 0.004)
    p = [pl, cyl(0.045, 0.012, (0, -0.011, 0), STEELD, (90, 0, 0), 12, 0.004, r2=0.03),
         hexnut((0, -0.021, 0), 0.017, 0.014, STEELD), cyl(0.011, 0.05, (0, -0.045, 0), OXIDO, (90, 0, 0), 8)]
    prop('gn_perno', p)


def valvula(name='gn_valvula', hcol=PLR):
    """Valvula de bola para tubo de 2,5 cm de radio a lo largo de X, con palanca."""
    p = [sphere(0.045, (0, 0, 0), BRASS if 'BRASS' in globals() else STEEL, (1.0, 0.85, 0.85), 12, 8)]
    for s in (-1, 1):
        p.append(cyl(0.036, 0.03, (s * 0.055, 0, 0), STEELD, (0, 90, 0), 6))
    p.append(cyl(0.012, 0.035, (0, 0, 0.05), STEEL, n=8))
    p.append(box((0.16, 0.022, 0.008), (0.06, 0, 0.07), hcol, 0.003))
    p.append(box((0.06, 0.026, 0.012), (0.12, 0, 0.07), hcol, 0.004))
    return p


def toma():
    """Estacion de servicio de aire y agua: placa al muro, dos bajadas con valvula de bola, manometro en el
    aire, acoples rapidos abajo, gancho con la manguera enrollada y porta-etiqueta. Origen en el muro, al
    centro de la placa; las bajadas llegan desde arriba (z = +0.55) en x = -0.12 (aire) y x = +0.06 (agua)."""
    p = [box((0.62, 0.008, 0.8), (0.1, -0.004, 0), GALV, 0.004)]
    for sx in (-0.17, 0.37):
        for sz in (-0.35, 0.35):
            p.append(hexnut((sx, -0.012, sz)))
    for x, col in ((-0.12, SODIO), (0.06, PLB)):
        p.append(cyl(0.022, 0.42, (x, -0.06, 0.36), STEEL, n=12))          # bajada
        for z in (0.5, 0.25):
            p.append(box((0.07, 0.07, 0.012), (x, -0.035, z), GALV, 0.003))   # abrazadera a la placa
        v = valvula('v', col)
        for ob in v:
            ob.rotation_euler = (0, radians(90), 0)
            ob.location = Vector((x, -0.06, 0.1)) + Vector((ob.location.z, ob.location.y, -ob.location.x))
        p += v
        p.append(cyl(0.022, 0.16, (x, -0.06, -0.03), STEEL, n=12))
        p.append(cyl(0.03, 0.05, (x, -0.06, -0.13), STEELD, n=6))            # acople rapido
        p.append(cyl(0.018, 0.04, (x, -0.06, -0.17), GALV, n=10))
        p.append(torus(0.0235, 0.004, (x, -0.06, 0.3), col, (0, 0, 0), 360, 12))  # banda de color del servicio
    # manometro en la linea de aire
    p.append(cyl(0.008, 0.05, (-0.12, -0.095, 0.4), STEEL, (90, 0, 0), 8))
    p.append(cyl(0.04, 0.025, (-0.12, -0.13, 0.4), STEELD, (90, 0, 0), 16, 0.004))
    p.append(cyl(0.035, 0.004, (-0.12, -0.144, 0.4), PAPER, (90, 0, 0), 16))
    p.append(box((0.003, 0.003, 0.026), (-0.115, -0.147, 0.408), PLR, 0.0, rot=(0, -25, 0)))
    # gancho y manguera enrollada
    p.append(tube([(0.3, -0.008, 0.2), (0.3, -0.12, 0.2), (0.3, -0.14, 0.26)], 0.008, STEEL, 6))
    for k in range(5):
        p.append(torus(0.16 - (k % 2) * 0.01, 0.014, (0.3, -0.04 - k * 0.022, 0.04), HOSE, (90, 0, 0), 360, 20))
    p.append(tube([(0.3, -0.13, -0.11), (0.25, -0.12, -0.3), (0.16, -0.09, -0.36)], 0.014, HOSE, 8))
    p.append(cyl(0.017, 0.05, (0.14, -0.085, -0.37), GALV, (0, 60, 20), 8))
    # porta-etiqueta
    p.append(box((0.26, 0.004, 0.09), (0.26, -0.01, 0.32), PAPER, 0.002))
    prop('gn_toma', p)


def caja():
    """Caja de derivacion con tres prensacables abajo, tapa con cuatro tornillos y porta-etiqueta."""
    p = [box((0.22, 0.09, 0.26), (0, -0.045, 0), GALV, 0.008),
         box((0.2, 0.012, 0.24), (0, -0.094, 0), STEELD, 0.006),
         box((0.1, 0.003, 0.04), (0, -0.101, 0.06), PAPER, 0.001)]
    for sx in (-0.085, 0.085):
        for sz in (-0.105, 0.105):
            p.append(cyl(0.006, 0.006, (sx, -0.101, sz), STEEL, (90, 0, 0), 6))
    for x in (-0.06, 0.0, 0.06):
        p.append(cyl(0.016, 0.03, (x, -0.045, -0.143), STEELD, n=6))
        p.append(cyl(0.011, 0.02, (x, -0.045, -0.165), RUBBER, n=8))
    for sx in (-0.125, 0.125):
        p.append(box((0.03, 0.006, 0.05), (sx, -0.003, 0.09), GALV, 0.002))
        p.append(hexnut((sx, -0.008, 0.09), 0.008, 0.006))
    prop('gn_caja', p)


def fan_aux():
    """Ventilador auxiliar axial de 0,9 m: carcasa con bridas, campana de entrada con rejilla, cubo del motor
    con alabes, caja de bornes, reduccion a la manga de 0,5 m, dos orejas de izaje. Sopla hacia +X."""
    R, L = 0.45, 1.3
    body = cyl(R, L, (0, 0, 0), SODIO, (0, 90, 0), 28, cap=False)
    md = body.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.008
    p = [body]
    for x in (-L / 2, 0.0, L / 2):
        p.append(torus(R + 0.012, 0.016, (x, 0, 0), STEELD, (0, 90, 0), 360, 28))
    # campana de entrada (boca acampanada) y rejilla de proteccion
    bell = cyl(R, 0.22, (-L / 2 - 0.11, 0, 0), SODIO, (0, -90, 0), 28, r2=R + 0.14, cap=False)
    mb = bell.modifiers.new('Solid', 'SOLIDIFY')
    mb.thickness = 0.008
    p.append(bell)
    p.append(torus(R + 0.14, 0.012, (-L / 2 - 0.22, 0, 0), STEELD, (0, 90, 0), 360, 28))
    for k in range(-4, 5):
        h = (max(0.0, (R + 0.1) ** 2 - (k * 0.11) ** 2)) ** 0.5
        if h > 0.05:
            p.append(cyl(0.005, 2 * h, (-L / 2 - 0.2, k * 0.11, 0), GALV, n=6))
            p.append(cyl(0.005, 2 * h, (-L / 2 - 0.2, 0, k * 0.11), GALV, (90, 0, 0), 6))
    # cubo del motor y alabes (se ven por la rejilla)
    p.append(cyl(0.16, 0.5, (-0.2, 0, 0), STEELD, (0, 90, 0), 16, 0.02))
    p.append(sphere(0.16, (-0.47, 0, 0), STEELD, (0.6, 1, 1), 14, 8))
    for i in range(8):
        a = i * math.pi / 4
        bl = box((0.012, 0.16, 0.3), (-0.3, math.cos(a) * 0.3, math.sin(a) * 0.3), STEEL, 0.004)
        bl.rotation_euler = (a + math.pi / 2, 0, 0)
        bl.rotation_euler.rotate_axis('Z', radians(28))
        p.append(bl)
    for i in range(3):
        a = i * 2 * math.pi / 3 + 0.5
        p.append(bar((0.1, math.cos(a) * 0.15, math.sin(a) * 0.15), (0.1, math.cos(a) * R, math.sin(a) * R), 0.012, STEELD, 6))
    # caja de bornes y prensa del cable
    p.append(box((0.24, 0.18, 0.1), (0.15, 0, R + 0.05), STEELD, 0.01))
    p.append(cyl(0.02, 0.05, (0.15, 0.115, R + 0.05), STEELD, (90, 0, 0), 6))
    p.append(box((0.16, 0.1, 0.003), (0.15, 0, R + 0.102), PAPER, 0.001))
    # reduccion conica a la manga y collarin con zuncho
    red = cyl(R, 0.5, (L / 2 + 0.25, 0, 0), SODIO, (0, 90, 0), 28, r2=0.26, cap=False)
    mr = red.modifiers.new('Solid', 'SOLIDIFY')
    mr.thickness = 0.006
    p.append(red)
    col = cyl(0.26, 0.16, (L / 2 + 0.58, 0, 0), SODIO, (0, 90, 0), 24, cap=False)
    mc = col.modifiers.new('Solid', 'SOLIDIFY')
    mc.thickness = 0.006
    p.append(col)
    p.append(torus(0.268, 0.008, (L / 2 + 0.6, 0, 0), GALV, (0, 90, 0), 360, 24))
    # orejas de izaje con grillete
    for x in (-0.4, 0.4):
        p.append(box((0.07, 0.016, 0.1), (x, 0, R + 0.04), STEELD, 0.004))
        p.append(torus(0.03, 0.007, (x, 0, R + 0.1), STEEL, (90, 0, 0), 360, 10))
    prop('gn_ventilador_aux', p)


def letrero_evac():
    """Carcasa del letrero luminoso de evacuacion (la cara impresa la pone Godot): caja de 62 x 24 x 6 cm,
    visera, dos escuadras al muro, bateria con LED y prensacable arriba."""
    p = [box((0.62, 0.06, 0.24), (0, -0.05, 0), EVAC, 0.008),
         box((0.64, 0.05, 0.012), (0, -0.065, 0.126), STEELD, 0.003)]
    for sx in (-0.24, 0.24):
        p.append(box((0.03, 0.02, 0.2), (sx, -0.01, 0), GALV, 0.003))
        p.append(hexnut((sx, -0.022, 0.07), 0.008, 0.006))
    p.append(box((0.14, 0.04, 0.05), (0.2, -0.04, -0.145), STEELD, 0.006))
    p.append(cyl(0.005, 0.004, (0.25, -0.062, -0.145), LEDG, (90, 0, 0), 8))
    p.append(cyl(0.012, 0.03, (-0.2, -0.04, 0.135), STEELD, n=6))
    prop('gn_letrero_evac', p)


def delineador():
    """Delineador reflectante: pletina flexible apernada al muro con lamina reflectante."""
    p = [box((0.05, 0.004, 0.14), (0, -0.03, 0), STEELD, 0.002, rot=(0, 0, 0)),
         box((0.03, 0.03, 0.004), (0, -0.015, 0.06), STEELD, 0.001),
         box((0.042, 0.002, 0.1), (0, -0.033, -0.01), REFL, 0.001),
         hexnut((0, -0.004, 0.06), 0.007, 0.005)]
    prop('gn_delineador', p)


def tarjeta():
    """Tarjeta de bloqueo/aviso colgada de un amarracables (para valvulas y cajas)."""
    p = [box((0.07, 0.002, 0.12), (0, -0.004, -0.09), PLR, 0.003),
         box((0.05, 0.0025, 0.06), (0, -0.0052, -0.1), PAPER, 0.001),
         tube([(0, 0, 0), (0.006, -0.004, -0.02), (0, -0.004, -0.035)], 0.0015, RUBBER, 4)]
    prop('gn_tarjeta', p)


# ------------------------------------------------------------------ ZONA EN REPARACION (Cambios y Mejoras)
def andamio():
    """Andamio rodante de mantencion, 2,36 m de ancho (X) por 1,3 m de fondo (Y): dos marcos de escalera en
    los extremos, plataforma de tres bandejas metalicas a 1,30 m (se pasa agachado por debajo: los costados
    largos no llevan travesanos bajos), rodapie, doble baranda, diagonales sobre la plataforma y ruedas con
    freno. Origen en el piso, al centro."""
    W, D, HD, HT = 2.36, 1.3, 1.30, 2.12
    TUBE = mat('scaf_tube', '#A9ADAE', 0.45, 0.85)
    p = []
    for sx in (-1, 1):
        x = sx * W / 2
        for sy in (-1, 1):
            y = sy * D / 2
            p.append(cyl(0.024, HT - 0.16, (x, y, 0.16 + (HT - 0.16) / 2), GALV, n=10))
            # rueda con horquilla y freno
            p.append(cyl(0.075, 0.04, (x, y, 0.075), RUBBER, (0, 90, 0), 14, 0.008))
            p.append(box((0.07, 0.11, 0.1), (x, y, 0.13), STEELD, 0.008))
            p.append(box((0.03, 0.05, 0.012), (x, y - sy * 0.07, 0.15), PLR, 0.003))
            p.append(cyl(0.03, 0.03, (x, y, 0.19), STEELD, n=10))
        # marco de escalera del extremo: peldanos cada 30 cm
        z = 0.32
        while z < HT - 0.05:
            p.append(cyl(0.017, D, (x, 0, z), GALV, (90, 0, 0), 8))
            z += 0.3
        p.append(cyl(0.02, D, (x, 0, HT), GALV, (90, 0, 0), 8))
    # largueros de la plataforma y barandas (costados largos, solo desde la plataforma hacia arriba)
    for sy in (-1, 1):
        y = sy * D / 2
        for z in (HD - 0.04, HD + 0.5, HT - 0.06):
            p.append(cyl(0.02, W, (0, y, z), GALV, (0, 90, 0), 8))
        p.append(bar((-W / 2, y, HD + 0.02), (W / 2, y, HT - 0.1), 0.014, GALV, 8))
        p.append(box((W - 0.06, 0.02, 0.14), (0, y - sy * 0.03, HD + 0.09), WOOD, 0.004))     # rodapie
        for sx in (-1, 1):
            p.append(box((0.05, 0.06, 0.05), (sx * W / 2, y, HD - 0.04), STEELD, 0.006))      # abrazaderas
            p.append(box((0.05, 0.06, 0.05), (sx * W / 2, y, HT - 0.06), STEELD, 0.006))
    # tres bandejas metalicas con ganchos sobre los largueros de los marcos
    for k in (-1, 0, 1):
        y = k * 0.41
        p.append(box((W - 0.08, 0.39, 0.04), (0, y, HD), STEEL, 0.006))
        for i in range(9):
            p.append(box((0.012, 0.33, 0.006), (-W / 2 + 0.2 + i * 0.245, y, HD + 0.022), STEELD, 0.001))   # antideslizante
        for sx in (-1, 1):
            p.append(box((0.05, 0.08, 0.05), (sx * (W / 2 - 0.02), y, HD - 0.03), STEELD, 0.006))
    prop('andamio', p)


def carrete():
    """Carrete de cable de madera (60 cm) acostado sobre su canto, con cable negro enrollado y la punta suelta."""
    p = []
    for y in (-0.17, 0.17):
        p.append(cyl(0.3, 0.035, (0, y, 0.3), WOOD, (90, 0, 0), 20, 0.004))
        for i in range(6):
            a = i * math.pi / 3
            p.append(cyl(0.012, 0.012, (math.cos(a) * 0.2, y + (0.02 if y > 0 else -0.02), 0.3 + math.sin(a) * 0.2), STEEL, (90, 0, 0), 6))
    p.append(cyl(0.11, 0.3, (0, 0, 0.3), WOODO, (90, 0, 0), 14))
    for k in range(7):
        p.append(torus(0.2 - (k % 2) * 0.012, 0.02, (0, -0.125 + k * 0.042, 0.3), RUBBER, (90, 0, 0), 360, 20))
    p.append(tube([(0.2, 0.13, 0.3), (0.32, 0.16, 0.12), (0.45, 0.1, 0.02), (0.62, -0.05, 0.02)], 0.02, RUBBER, 8))
    p.append(cyl(0.012, 0.03, (0.64, -0.06, 0.02), COPPER, (70, 0, 60), 8))
    # cunas para que no ruede
    for sx in (-1, 1):
        p.append(box((0.1, 0.34, 0.06), (sx * 0.2, 0, 0.03), WOODO, 0.01, rot=(0, sx * -18, 0)))
    prop('carrete', p)


def _lathe(profile, m, n=40, name='lt', solid=0.0):
    """Superficie de revolucion (torno) a partir de un perfil (r, z): como se modela un cono o un balde real.
    Spin de bmesh sobre el eje Z; opcionalmente con espesor (Solidify hacia adentro)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    vs = [bm.verts.new((r, 0.0, z)) for r, z in profile]
    es = [bm.edges.new((vs[k], vs[k + 1])) for k in range(len(vs) - 1)]
    bmesh.ops.spin(bm, geom=vs + es, cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=n, use_merge=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, name)
    if solid > 0:
        md = ob.modifiers.new('Solid', 'SOLIDIFY')
        md.thickness = solid
        md.offset = -1
    return _setm(ob, m)


def _noisy(ob, strength, scale, seed=0, sub=0):
    """Desplazamiento con ruido (modificador Displace + textura Clouds): piedras y papel arrugado."""
    if sub:
        md = ob.modifiers.new('Sub', 'SUBSURF')
        md.levels = sub
        md.render_levels = sub
    tx = bpy.data.textures.new('n%d' % seed, 'CLOUDS')
    tx.noise_scale = scale
    tx.noise_depth = 2
    tx.noise_basis = ['BLENDER_ORIGINAL', 'VORONOI_F1', 'ORIGINAL_PERLIN'][seed % 3]
    md = ob.modifiers.new('Disp', 'DISPLACE')
    md.texture = tx
    md.strength = strength
    md.mid_level = 0.5
    return ob


def _ico(r, m, sub=2):
    me = bpy.data.meshes.new('ic')
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bm.to_mesh(me)
    bm.free()
    return _setm(_link(me, 'ic'), m)


def basura():
    """(23-11) Basura y restos reales en vez de cubitos: piedras irregulares (icosfera + Displace, aplastadas),
    papel arrugado (bola y hoja), cordon mojado, lata de cerveza de pie y aplastada, tuerca y amarras cortadas."""
    ROCK = mat('rock', '#6F5E4C', 0.9)
    PAP = mat('paper_crumple', '#CFC7B4', 0.92)
    CORD = mat('cord_wet', '#1E1B19', 0.45)
    ALU = mat('can_alu', '#B9BCBE', 0.3, 0.95)
    LB = mat('labels', '#FFFFFF', 0.55)
    import random
    for k, (r, sq) in enumerate(((0.035, 0.55), (0.025, 0.7), (0.05, 0.45), (0.018, 0.8))):
        # esquirla de roca: icosfera gruesa con cada vertice movido al azar (semilla distinta por piedra),
        # aplastada; caras duras (roca quebrada, no canto rodado)
        rnd = random.Random(70 + k)
        me = bpy.data.meshes.new('pd')
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        for v in bm.verts:
            v.co *= 1.0 + rnd.uniform(-0.38, 0.3)
            v.co.x *= 1.0 + 0.35 * (k % 2)
            v.co.z *= sq
        zmin = min(v.co.z for v in bm.verts)
        for v in bm.verts:
            v.co.z -= zmin
            if v.co.z < r * sq * 0.25:          # cara de apoyo plana: no flota ni se entierra
                v.co.z = 0.0
        bmesh.ops.split_edges(bm, edges=list(bm.edges))
        bm.to_mesh(me)
        bm.free()
        prop('piedra_%d' % k, [_setm(_link(me, 'pd'), ROCK)])
    bola = _noisy(_ico(0.04, PAP, 3), 0.025, 0.02, 1)
    bola.location = (0, 0, 0.035)
    prop('papel_bola', [bola])
    # hoja arrugada: plano subdividido con pliegues (Displace Voronoi) y esquinas levantadas
    me = bpy.data.meshes.new('hoja')
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=18, y_segments=24, size=0.5)
    bmesh.ops.scale(bm, vec=Vector((0.21, 0.297, 1)), verts=bm.verts)
    for v in bm.verts:
        v.co.z = 0.004 + 0.02 * (abs(v.co.x) / 0.105) ** 3 + 0.015 * (abs(v.co.y) / 0.15) ** 4
    bm.to_mesh(me)
    bm.free()
    hoja = _noisy(_setm(_link(me, 'hoja'), PAP), 0.012, 0.03, 4)
    md = hoja.modifiers.new('Sol', 'SOLIDIFY')
    md.thickness = 0.0008
    prop('papel_hoja', [hoja])
    # cordon mojado tirado: curva sinuosa pegada al piso
    pts = [(-0.25 + i * 0.05, 0.04 * math.sin(i * 1.3) + 0.015 * math.cos(i * 3.1), 0.004) for i in range(11)]
    prop('cordon', [tube(pts, 0.0035, CORD, 6), cyl(0.0045, 0.02, (pts[0][0] - 0.008, pts[0][1], 0.004), mat('aglet', '#2A2A2A', 0.4), (0, 90, 0), 8)])
    # lata de 350 cc: torno (fondo concavo, cuerpo, cuello y borde), etiqueta envolvente
    prof = [(0.0, 0.004), (0.022, 0.002), (0.028, 0.0), (0.0325, 0.008), (0.033, 0.012), (0.033, 0.108), (0.029, 0.118),
            (0.027, 0.122), (0.0275, 0.123), (0.0262, 0.1235), (0.024, 0.12), (0.0, 0.121)]
    can = _lathe(prof, ALU, 32, 'lata')
    prop('lata', [can, print_arc(0.0333, 0, 360, 0.016, 0.104, LB, LBL('lata'), 32),
                  cyl(0.006, 0.0008, (0.012, 0, 0.1215), ALU, n=10)])
    can2 = _lathe(prof, ALU, 32, 'lata2')
    lbl2 = print_arc(0.0333, 0, 360, 0.016, 0.104, LB, LBL('lata'), 32)
    for ob in (can2, lbl2):                  # aplastada de lado: misma deformacion para lata y etiqueta
        ob.scale = (1.12, 0.62, 0.62)
        ob.rotation_euler = (0, radians(90), 0.3)
        ob.location = (-0.04, 0, 0.022)
    prop('lata_aplastada', [can2, lbl2])
    prop('tuerca', [cyl(0.012, 0.009, (0, 0, 0.0045), STEEL, n=6), ])
    tie = []
    for k in range(3):
        a = k * 2.1
        tie.append(box((0.06, 0.0045, 0.0012), (math.cos(a) * 0.03, math.sin(a) * 0.03, 0.0006), mat('tie_black', '#141414', 0.5), 0.0, rot=(0, 0, math.degrees(a) + 40)))
    prop('amarras', tie)


def cono():
    """Cono vial de 50 cm (referencia: conos de PVC flexible de faena, NCh/MOP): cuerpo torneado hueco de
    PVC naranjo fluorescente con el labio de la boca enrollado y un leve ensanche al pie; dos laminas
    reflectantes blancas pegadas A RAS de la superficie (no anillos escalonados); base cuadrada de goma
    reciclada de 34 cm con esquinas redondeadas, borde biselado y un cuello donde calza el cono."""
    PVC = mat('cone_pvc', '#E2561A', 0.38)
    SLV = mat('cone_sleeve', '#E8E8E2', 0.3, 0.0, 0.25)
    RB = mat('cone_base', '#151515', 0.92)
    # base: losa de goma con esquinas redondeadas (bevel de vertices) y borde biselado
    me = bpy.data.meshes.new('cb')
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((0.34, 0.34, 0.032)), verts=bm.verts)
    vert_edges = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 0.01]
    bmesh.ops.bevel(bm, geom=vert_edges, offset=0.035, segments=5, profile=0.5, affect='EDGES')
    bm.to_mesh(me)
    bm.free()
    base = _link(me, 'cb')
    _bevel(base, 0.006, 2, 30)
    base.location = (0, 0, 0.016)
    _setm(base, RB)
    p = [base,
         _lathe([(0.135, 0.032), (0.128, 0.05), (0.122, 0.052)], RB, 40, 'cuello')]      # cuello de la base
    # cuerpo: perfil real (pie ensanchado, flanco recto, boca con labio redondeado)
    prof = [(0.128, 0.034), (0.124, 0.05), (0.116, 0.07), (0.0405, 0.49), (0.037, 0.5), (0.033, 0.505),
            (0.028, 0.503), (0.026, 0.495)]
    body = _lathe(prof, PVC, 48, 'cuerpo', solid=0.0035)
    p.append(body)

    def r_at(z):                      # radio del flanco recto
        return 0.116 + (0.0405 - 0.116) * (z - 0.07) / (0.49 - 0.07)
    # laminas reflectantes: tronco de cono a 0,7 mm por fuera del flanco, sin tapas (a ras, como el vinilo)
    for z0, z1 in ((0.2, 0.27), (0.33, 0.38)):
        p.append(_lathe([(r_at(z0) + 0.0007, z0), (r_at(z1) + 0.0007, z1)], SLV, 48, 'lamina'))
    prop('cono', p)


def trinquete():
    """Tensor de trinquete de una eslinga: cuerpo de chapa, eje con la cinta enrollada y manilla."""
    p = [box((0.045, 0.09, 0.03), (0, 0, 0), STEELD, 0.004),
         cyl(0.016, 0.05, (0, 0.01, 0.0), HIVIS, (0, 90, 0), 10),
         box((0.04, 0.1, 0.01), (0, 0.06, 0.02), STEEL, 0.003, rot=(18, 0, 0))]
    prop('trinquete', p)


# ------------------------------------------------------------------ MOCHILA DE BRIGADA v2 (16-11)
# Reemplaza a P_mochila de props.glb (props.gd carga props_r04.glb despues y pisa el nombre). Mismas medidas,
# bolsillos y pivotes que la v1 (world.gd PACK_GUSSET depende de ellos); cambia la silueta y el detalle:
# cuerpo que se angosta hacia arriba, tapa abombada, costuras laterales con ribete, tiradores de cierre con
# cordon, parches de goma en vez de los rectangulos naranjos y cinta de enganche en la base.
def _grab(name):
    i = _src.index('def %s(' % name)
    j = _src.index('\n\n\n', i)
    exec(_src[i:j], globals())


for _fn in ('soft_box', 'pocket_tub', 'loft_round'):
    _grab(_fn)

PATCH = mat('patch_rubber', '#262826', 0.75)
PULL = mat('pull_cord', '#B5612A', 0.8)
TAPER = 0.075          # el cuerpo es 7,5 % mas angosto arriba que en la base


def _taper(objs, H):
    """Angosta en X segun la altura (en coordenadas de mundo); se aplica a todas las piezas por igual,
    asi lo que va cosido al costado sigue pegado a la lona."""
    bpy.context.view_layer.update()
    for ob in objs:
        mw = ob.matrix_world.copy()
        inv = mw.inverted()
        for v in ob.data.vertices:
            w = mw @ v.co
            w.x *= 1.0 - TAPER * max(0.0, min(1.2, w.z / H))
            v.co = inv @ w


def _dome(ob, top_z, rise, hw, hd):
    """Abomba hacia arriba la cara superior de una pieza de lona (tapa rellena)."""
    apply_mods(ob)
    bpy.context.view_layer.update()
    mw = ob.matrix_world.copy()
    inv = mw.inverted()
    for v in ob.data.vertices:
        w = mw @ v.co
        if w.z > top_z:
            k = max(0.0, 1.0 - (w.x / hw) ** 2) * max(0.0, 1.0 - (w.y / hd) ** 2)
            w.z += rise * k * min(1.0, (w.z - top_z) / 0.02)
            v.co = inv @ w


def _zip_pull(x, y, z, face=-1):
    """Carro del cierre con tirador de cordon y puntera de goma (cuelga hacia abajo)."""
    return [box((0.014, 0.008, 0.012), (x, y + face * 0.004, z), STEELD, 0.002),
            torus(0.009, 0.0016, (x, y + face * 0.009, z - 0.016), PULL, (0, 90, 0), 360, 12),
            cyl(0.0045, 0.016, (x, y + face * 0.009, z - 0.03), PATCH, n=8, bev=0.0015)]


def mochila2():
    W, D, H = 0.34, 0.2, 0.46
    INNER = mat('fabric_inner', '#0A0A0A', 1.0)
    body = soft_box((W, D, H), (0, 0, H / 2), FABRIC, 0.06, 2)
    apply_mods(body)
    WW, WD, WH = W - 0.07, D - 0.06, 0.26
    boolean_cut(body, box((WW, WD, WH + 0.1), (0, 0, H - WH + (WH + 0.1) / 2), FABRIC, 0))
    p = [body,
         shell((WW, WD, WH), (0, 0, H - WH / 2), INNER, 0.004, 0.006),
         soft_box((W + 0.01, D + 0.01, 0.05), (0, 0, 0.025), CARBON, 0.02, 1)]
    p.append(torus(1.0, 0.004, (0, 0, H - 0.035), CARBON, (0, 0, 0), 360, 32))
    p[-1].scale = (W / 2 - 0.01, D / 2 - 0.005, 1)
    # costuras de los paneles laterales: ribete de cinta a lo alto de cada costado
    for sx in (-1, 1):
        for yy in (-0.034, 0.034):
            p.append(tube([(sx * (W / 2 + 0.0005), yy, 0.06), (sx * (W / 2 + 0.0005), yy, H - 0.07)], 0.0035, CARBON, 6))
    # costura horizontal donde la base reforzada se une a la lona
    p.append(torus(1.0, 0.003, (0, 0, 0.052), CARBON, (0, 0, 0), 360, 40))
    p[-1].scale = (W / 2 + 0.002, D / 2 + 0.002, 1)
    # tirantes acolchados (igual que la v1)
    for x in (-0.075, 0.075):
        sx = 1 if x > 0 else -1
        p.append(loft_round([((x, D / 2 + 0.008, H - 0.04), 0.05, 0.014), ((x * 1.05, D / 2 + 0.045, H - 0.11), 0.062, 0.022),
                             ((x * 1.2, D / 2 + 0.06, H - 0.24), 0.064, 0.024), ((x * 1.35, D / 2 + 0.05, 0.2), 0.058, 0.02),
                             ((x * 1.45, D / 2 + 0.03, 0.13), 0.04, 0.012)], CARBON, side=(1, 0, 0), n=12, power=3.0, subd=2))
        p.append(box((0.03, 0.006, 0.09), (x * 1.55, D / 2 + 0.018, 0.08), CARBON, 0.002, rot=(-25, 0, sx * 8)))
        p.append(box((0.038, 0.012, 0.022), (x * 1.5, D / 2 + 0.025, 0.115), STEELD, 0.004))
        p.append(box((0.03, 0.01, 0.04), (x * 1.62, D / 2 - 0.002, 0.045), CARBON, 0.004))
    # asa superior de cinta con funda de goma
    p.append(tube([(-0.05, D / 2 - 0.015, H - 0.01), (-0.04, D / 2 - 0.015, H + 0.05), (0.04, D / 2 - 0.015, H + 0.05), (0.05, D / 2 - 0.015, H - 0.01)], 0.008, CARBON))
    p.append(cyl(0.011, 0.06, (0, D / 2 - 0.015, H + 0.05), PATCH, (0, 90, 0), 10, 0.003))
    # correas de compresion laterales con hebilla de plastico de dos piezas
    for sx in (-1, 1):
        p.append(box((0.006, 0.15, 0.022), (sx * (W / 2 + 0.003), 0.0, 0.3), CARBON, 0.002))
        p.append(box((0.009, 0.026, 0.026), (sx * (W / 2 + 0.007), -0.045, 0.3), PATCH, 0.004))
        p.append(box((0.008, 0.018, 0.02), (sx * (W / 2 + 0.007), -0.02, 0.3), PATCH, 0.003))
    # bolsillos laterales de malla y botella
    for sx in (-1, 1):
        p.append(soft_box((0.05, 0.13, 0.17), (sx * (W / 2 + 0.018), 0.0, 0.11), CARBON, 0.022, 2))
        p.append(box((0.044, 0.112, 0.008), (sx * (W / 2 + 0.018), 0.0, 0.192), STEELD, 0.003))
    p.append(cyl(0.032, 0.2, (-(W / 2 + 0.02), 0.0, 0.15), WATER, n=14, bev=0.01))
    p.append(cyl(0.017, 0.03, (-(W / 2 + 0.02), 0.0, 0.265), PLB, n=10))
    # presilla inferior de cinta (para amarrar un piolet o una linterna, como en las mochilas tecnicas)
    p.append(tube([(-0.03, D / 2 - 0.02, 0.0), (-0.03, D / 2 + 0.015, -0.012), (0.03, D / 2 + 0.015, -0.012), (0.03, D / 2 - 0.02, 0.0)], 0.004, CARBON, 6))

    # 2 HERRAMIENTAS: tapa rellena y abombada, con el cierre de cremallera alrededor y su tirador
    lt = soft_box((W + 0.006, D + 0.006, 0.07), (0, 0, H + 0.005), FABRIC, 0.032, 2)
    _dome(lt, H + 0.02, 0.022, W / 2 + 0.01, D / 2 + 0.01)
    lid = [lt, torus(1.0, 0.004, (0, 0, H - 0.027), STEELD, (0, 0, 0), 360, 32)]
    lid[1].scale = (W / 2 + 0.003, D / 2 + 0.003, 1)
    lid += _zip_pull(0.1, -D / 2 - 0.004, H - 0.022)
    # parche de goma de la brigada con la franja reflectante
    lid.append(box((0.15, 0.005, 0.034), (0, -D / 2 - 0.006, H + 0.008), PATCH, 0.004))
    lid.append(box((0.13, 0.004, 0.008), (0, -D / 2 - 0.0085, H + 0.008), REFL, 0.001))
    # 1 PROVISIONES: bolsillo frontal grande con tapa hacia adelante
    PW, PD, PH, PZ = W - 0.05, 0.06, 0.225, 0.172
    PY = -D / 2 - PD / 2 + 0.004
    p.append(pocket_tub((PW, PD, PH), (0, PY, PZ), FABRIC, INNER))
    FY = PY - PD / 2
    fr = [soft_box((PW + 0.006, 0.022, PH + 0.004), (0, FY - 0.011, PZ), FABRIC, 0.02, 2)]
    for z in (0.11, 0.2):
        fr.append(box((PW - 0.02, 0.006, 0.026), (0, FY - 0.02, z), REFL, 0.002))
        fr.append(box((PW - 0.02, 0.007, 0.004), (0, FY - 0.0205, z + 0.015), CARBON, 0.001))
        fr.append(box((PW - 0.02, 0.007, 0.004), (0, FY - 0.0205, z - 0.015), CARBON, 0.001))
    # ribete alrededor de la tapa del frontal
    fr.append(tube([(-PW / 2, FY - 0.021, PZ - PH / 2 + 0.01), (-PW / 2, FY - 0.021, PZ + PH / 2 - 0.01),
                    (PW / 2, FY - 0.021, PZ + PH / 2 - 0.01), (PW / 2, FY - 0.021, PZ - PH / 2 + 0.01)], 0.003, CARBON, 6))
    fr += _zip_pull(0.11, FY - 0.022, PZ + PH / 2 - 0.012)
    # 3 OBJETOS CLAVE: organizador chico
    OW, OD, OH, OZ = 0.2, 0.04, 0.085, 0.35
    OYc = -D / 2 - OD / 2 + 0.004
    p.append(pocket_tub((OW, OD, OH), (0, OYc, OZ), FABRIC, INNER, 0.004, 0.008))
    OY = OYc - OD / 2
    org = [soft_box((OW + 0.006, 0.018, OH + 0.004), (0, OY - 0.009, OZ), FABRIC, 0.012, 2),
           box((0.08, 0.004, 0.03), (0.04, OY - 0.0185, OZ), PATCH, 0.003),
           box((0.064, 0.004, 0.016), (0.04, OY - 0.0205, OZ), PAPER, 0.001)]        # porta-nombre
    org += _zip_pull(-0.07, OY - 0.018, OZ + OH / 2 - 0.01)
    _taper(p + lid + fr + org, H)
    prop('mochila', p, [('tapa', lid, (0, D / 2, H - 0.03)),
                        ('frontal', fr, (0, FY, PZ - PH / 2 + 0.004)),
                        ('organizador', org, (0, OY, OZ - OH / 2 + 0.003))])


# ------------------------------------------------------------------ CANERIA CON BRIDAS, SUAVE (18-11)
# Reemplaza a P_tubo y P_codo de props.glb: la v1 tenia 14 lados con sombreado plano y se veia octogonal de
# cerca. Mismas medidas y pivotes (1 m en X, radio 5 cm, bridas en los extremos); 24 lados y sombreado suave en
# el cuerpo (las tapas y las caras de las bridas quedan planas para que el borde se lea).
def _smooth_side(ob, axis):
    ax = Vector(axis)
    for poly in ob.data.polygons:
        poly.use_smooth = abs(poly.normal.dot(ax)) < 0.5
    return ob


def tubo_suave(r=0.05):
    body = cyl(r, 1.0, (0, 0, 0), STEEL, (0, 0, 0), 24)
    _smooth_side(body, (0, 0, 1))
    body.rotation_euler = (0, radians(90), 0)
    p = [body]
    for x in (-0.5, 0.5):
        fl = cyl(r * 1.9, 0.02, (0, 0, 0), STEEL, (0, 0, 0), 24, 0.003)
        apply_mods(fl)
        _smooth_side(fl, (0, 0, 1))
        fl.location = (x, 0, 0)
        fl.rotation_euler = (0, radians(90), 0)
        p.append(fl)
        for i in range(6):
            a = i * pi / 3
            p.append(cyl(0.006, 0.04, (x, math.cos(a) * r * 1.55, math.sin(a) * r * 1.55), STEELD, (0, 90, 0), 6))
    prop('tubo', p)


def codo_suave(r=0.05):
    R = 0.18
    pts = [(R * math.cos(math.radians(a)), 0, R * math.sin(math.radians(a))) for a in range(0, 91, 6)]
    el = tube(pts, r, STEEL, res=24, smooth=True)
    p = [el]
    for loc, rot in (((R, 0, 0), (0, 0, 0)), ((0, 0, R), (0, 90, 0))):
        fl = cyl(r * 1.9, 0.02, (0, 0, 0), STEEL, (0, 0, 0), 24, 0.003)
        apply_mods(fl)
        _smooth_side(fl, (0, 0, 1))
        fl.location = loc
        fl.rotation_euler = [radians(a) for a in rot]
        p.append(fl)
    prop('codo', p)


# ------------------------------------------------------------------ MESON CON LAVAPLATOS (18-11)
# Reemplaza a P_meson de props.glb. La batea quedaba 1 cm mas chica que el corte de la cubierta y se veia una
# rendija clara hacia el mueble. Ahora la batea es de sobreponer: un reborde de acero de 3 cm apoya sobre la
# cubierta y tapa el corte, como un lavaplatos real.
_grab('counter')


def meson2():
    global prop
    real = prop
    got = {}

    def keep(name, parts, children=()):
        got['p'] = parts
    prop = keep
    try:
        counter()
    finally:
        prop = real
    p = got['p']
    H = 0.9
    sx, sy = 0.6, 0.04
    BW, BD = 0.48, 0.36
    rim = 0.035
    for yy in (sy - BD / 2 - rim / 2 + 0.008, sy + BD / 2 + rim / 2 - 0.008):
        p.append(box((BW + 2 * rim, rim, 0.005), (sx, yy, H + 0.0025), STEEL, 0.0015))
    for xx in (sx - BW / 2 - rim / 2 + 0.008, sx + BW / 2 + rim / 2 - 0.008):
        p.append(box((rim, BD + 2 * rim - 0.016, 0.005), (xx, sy, H + 0.0025), STEEL, 0.0015))
    prop('meson', p)


def gps_mano():
    """(24-11) GPS de mano SB-NAV 4, version metalica. Referencias: receptores rugerizados de uso militar e
    industrial (chasis de aluminio fresado con sobremolde de goma, tipo DAGR / localizadores de mina IP68).
    Piezas, de adentro hacia afuera:
      - chasis de aluminio 6061 anodizado gris grafito en DOS mitades (frontal y trasera) con chaflanes duros;
        entre ellas asoma la junta torica de goma (sello IP68) como una linea negra alrededor del aparato
      - bisel frontal de acero granallado con 6 tornillos avellanados Allen
      - pantalla de 48 x 58 mm hundida tras un marco de goma de sello (el quad M_gps_lcd no cambia de lugar:
        el menu y la mano calculan el mouse con esas medidas)
      - parachoques de goma sobremoldeada en las cuatro esquinas, cada uno sujeto con un perno y con estrias
      - agarres laterales de goma estriada calzados en canales fresados del aluminio
      - teclado de membrana de goma con guardas de acero, cruceta con anillo de acero, tecla de encendido
        naranja entre dos orejas de proteccion
      - antena: tuerca hexagonal, virola moleteada y funda de goma anillada con capuchon
      - tapas de goma de los puertos (arriba antena externa, abajo carga) con su correa de retencion
      - dorso: tapa de bateria con dos tornillos de mariposa moleteados, placa de serie de acero remachada,
        rieles del clip de cinturon y aletas fresadas; anilla D de acero con el cordon
    Frente = -Y, arriba = +Z, origen al centro."""
    ALU = mat('gps_alu', '#3A3D40', 0.42, 0.85)          # aluminio anodizado (en Godot: pintura con desgaste)
    STL = mat('gps_steel', '#8C8F91', 0.32, 0.95)        # acero inoxidable (tornilleria, anillas)
    BZ = mat('gps_bezel', '#4A4C4E', 0.55, 0.85)         # acero granallado del bisel
    RB = mat('gps_rubber', '#161616', 0.9)               # goma sobremoldeada
    ORG = mat('gps_orange', '#C35A1C', 0.75)             # goma naranja (encendido, tirador de la tapa)
    LCD = mat('gps_lcd', '#0B1512', 0.12, 0.0, 0.6)
    LED = mat('gps_led', '#46FF6A', 0.3, 0.0, 4.0)
    HOLE = mat('gps_hole', '#050505', 0.9)
    LB = mat('labels', '#FFFFFF', 0.55)
    EDGE = mat('gps_alu_edge', '#B8BBBE', 0.3, 1.0)      # canto diamantado: aluminio desnudo y brillante
    EDGES = mat('gps_steel_edge', '#A0A3A5', 0.3, 1.0)
    W, H = 0.064, 0.156                                  # chasis de aluminio (sin gomas)

    def diamond(ob, m=EDGE):
        """Chaflanes de 'armor' con su propio material: en los equipos de aluminio anodizado los cantos se
        fresan despues del anodizado (o se gastan con el uso) y quedan de metal desnudo que brilla."""
        ob.data.materials.append(m)
        for f in ob.data.polygons:
            n = f.normal
            if max(abs(n.x), abs(n.y), abs(n.z)) < 0.97:
                f.material_index = 1
        return ob
    yf = -0.0165                                         # cara del bisel (la LCD queda justo delante)
    yb = 0.0158                                          # espalda del chasis
    p = []

    def screw(x, y, z, r=0.0021, face='-y', m=STL):
        """Tornillo avellanado Allen: cabeza conica casi a ras y hueco hexagonal oscuro."""
        s = -1 if face == '-y' else 1
        rot = (90, 0, 0)
        p.append(cyl(r, 0.0008, (x, y + s * 0.0004, z), m, rot, 14, 0.0002, r2=r * 0.82))
        p.append(cyl(r * 0.42, 0.0004, (x, y + s * 0.00085, z), HOLE, rot, 6))

    def knurl(x, y, z, r, h, axis='z', m=STL, n=20):
        """Pieza moleteada: cilindro con nervios finos alrededor (virola de antena, tornillo de mariposa)."""
        rot = (0, 0, 0) if axis == 'z' else (90, 0, 0)
        p.append(cyl(r * 0.94, h, (x, y, z), m, rot, 24, 0.0003))
        for k in range(n):
            a = 2 * math.pi * k / n
            if axis == 'z':
                loc = (x + math.cos(a) * r * 0.95, y + math.sin(a) * r * 0.95, z)
                p.append(box((0.0007, 0.0007, h * 0.92), loc, m, 0.0002, rot=(0, 0, math.degrees(a) + 45)))
            else:
                loc = (x + math.cos(a) * r * 0.95, y, z + math.sin(a) * r * 0.95)
                p.append(box((0.0007, h * 0.92, 0.0007), loc, m, 0.0002, rot=(0, -math.degrees(a) + 45, 0)))

    # ---- chasis: dos mitades con chaflan duro y la junta de goma entre ellas
    p.append(diamond(armor((W, 0.0155, H), (0, -0.00715, 0), ALU, 0.0032, groove=None)))  # y -0.0149 .. 0.0006
    p.append(diamond(armor((W, 0.0146, H), (0, 0.0085, 0), ALU, 0.0038, groove=None)))  # y 0.0012 .. 0.0158
    p.append(box((W - 0.0024, 0.0012, H - 0.0024), (0, 0.0009, 0), RB, 0.0005))
    # ---- bisel de acero granallado y sus 6 tornillos
    p.append(diamond(armor((W - 0.010, 0.0016, H - 0.016), (0, yf + 0.0008, 0), BZ, 0.0012, groove=None), EDGES))
    for sx in (-1, 1):
        screw(sx * 0.0225, yf, -0.0105)
        screw(sx * 0.0140, yf, -0.0668)
    # ---- pantalla hundida tras el marco de goma de sello (LCD: 48 x 58 mm centrada en z = 0,03)
    SZ, SC = (0.048, 0.058), 0.03
    p.append(print_quad(SZ[0], SZ[1], (0, yf - 0.0002, SC), '-y', LCD))
    lip = 0.0032
    for sx in (-1, 1):
        p.append(box((lip, 0.0018, SZ[1] + 2 * lip), (sx * (SZ[0] / 2 + lip / 2), yf - 0.0009, SC), RB, 0.0007, segs=3))
    for sz in (-1, 1):
        p.append(box((SZ[0] + 2 * lip, 0.0018, lip), (0, yf - 0.0009, SC + sz * (SZ[1] / 2 + lip / 2)), RB, 0.0007, segs=3))
    # ---- serigrafia (marca arriba, nombres de teclas abajo) y LED en su anillo de acero
    p.append(print_quad(0.036, 0.009, (-0.004, yf - 0.0003, 0.0668), '-y', LB, LBLsub('gps_bisel', 0.0, 0.5)))
    p.append(print_quad(0.046, 0.0054, (0, yf - 0.0003, -0.0560), '-y', LB, LBLsub('gps_bisel', 0.74, 0.97)))
    p.append(torus(0.0019, 0.0005, (0.0175, yf - 0.0004, 0.0668), STL, (90, 0, 0), 360, 16))
    p.append(cyl(0.0014, 0.0012, (0.0175, yf - 0.0005, 0.0668), LED, (90, 0, 0), 10))
    # ---- cruceta: disco de goma, anillo de acero que la protege, flechas y boton ENTER
    rz = -0.0205
    p.append(torus(0.0152, 0.0011, (0, yf - 0.0009, rz), STL, (90, 0, 0), 360, 40))
    p.append(cyl(0.0133, 0.0028, (0, yf - 0.0014, rz), RB, (90, 0, 0), 32, 0.0011))
    p.append(cyl(0.0054, 0.0018, (0, yf - 0.0033, rz), RB, (90, 0, 0), 24, 0.0007))
    p.append(torus(0.0058, 0.0004, (0, yf - 0.0029, rz), HOLE, (90, 0, 0), 360, 24))
    for a in range(4):
        ang = math.radians(90 * a)
        p.append(box((0.0034, 0.0010, 0.0022), (math.cos(ang) * 0.0094, yf - 0.0030, rz + math.sin(ang) * 0.0094),
                     BZ, 0.0004, rot=(0, -90 * a, 0)))
    # ---- fila de 4 teclas de goma entre dos guardas de acero
    kz = -0.0455
    for k in range(4):
        p.append(box((0.0098, 0.0034, 0.0066), (-0.0183 + k * 0.0122, yf - 0.0015, kz), RB, 0.0016, segs=3))
    for gz in (kz + 0.0055, kz - 0.0055):
        p.append(diamond(armor((0.050, 0.0022, 0.0016), (0, yf - 0.0011, gz), STL, 0.0005, groove=None), EDGES))
    # ---- rejilla del parlante: ranuras fresadas
    for k in range(6):
        p.append(box((0.0014, 0.0006, 0.0058), (-0.0075 + k * 0.003, yf - 0.0001, -0.0668), HOLE, 0.0003))
    # ---- parachoques de goma sobremoldeada en L en cada esquina: una pieza por el costado y otra por el tope,
    # sin tapar la pantalla (que llega casi al canto). Sobresalen 2 mm por delante del bisel y protegen el vidrio.
    BD = 0.037
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.append(box((0.010, BD, 0.031), (sx * 0.0325, 0.0001, sz * 0.0675), RB, 0.0042, segs=4))
            p.append(box((0.0175, BD, 0.0115), (sx * 0.02875, 0.0001, sz * 0.07725), RB, 0.0042, segs=4))
            # perno pasante en el frente, en su rebaje
            p.append(cyl(0.0033, 0.0006, (sx * 0.0325, -BD / 2 - 0.0001, sz * 0.0645), HOLE, (90, 0, 0), 16))
            screw(sx * 0.0325, -BD / 2 - 0.0002, sz * 0.0645, 0.0022)
            # estrias horizontales en el canto exterior
            for k in range(5):
                p.append(box((0.0012, BD - 0.012, 0.0013), (sx * 0.0377, 0.0001, sz * (0.060 + k * 0.0042)), RB, 0.0004))
    # ---- canales fresados en los costados con el agarre de goma estriada
    gl = 0.058
    for sx in (-1, 1):
        x = sx * (W / 2)
        p.append(box((0.0012, 0.0168, gl + 0.003), (x + sx * 0.0001, 0.0001, -0.011), HOLE, 0.0003))
        p.append(box((0.0034, 0.0150, gl), (x + sx * 0.0011, 0.0001, -0.011), RB, 0.0013, segs=3))
        for k in range(16):
            p.append(box((0.0012, 0.0128, 0.0016), (x + sx * 0.0029, 0.0001, -0.011 - gl / 2 + 0.004 + k * (gl - 0.008) / 15),
                         RB, 0.0005))
    # ---- tecla de encendido naranja entre dos orejas de aluminio (canto derecho, arriba)
    px, pz = W / 2, 0.032
    for dz in (-0.0085, 0.0085):
        p.append(diamond(armor((0.0046, 0.012, 0.0028), (px + 0.0018, -0.004, pz + dz), ALU, 0.0008, groove=None)))
    p.append(box((0.0034, 0.0085, 0.011), (px + 0.0013, -0.004, pz), ORG, 0.0012, segs=3))
    # balancin de zoom (canto izquierdo, arriba): goma con dos topes
    p.append(box((0.0030, 0.0085, 0.020), (-px - 0.0011, -0.004, 0.034), RB, 0.0012, segs=3))
    for dz in (-0.006, 0.006):
        p.append(box((0.0012, 0.0045, 0.0045), (-px - 0.0027, -0.004, 0.034 + dz), RB, 0.0006))
    # ---- antena (esquina superior derecha): tuerca hexagonal, virola moleteada, funda de goma anillada
    ax, ay, az = 0.0245, 0.0035, H / 2 + 0.0045      # sale por el tope del parachoques
    p.append(cyl(0.0072, 0.0030, (ax, ay, az + 0.0015), STL, n=6, bev=0.0004))
    knurl(ax, ay, az + 0.0058, 0.0062, 0.0048)
    p.append(cyl(0.0063, 0.030, (ax, ay, az + 0.0232), RB, n=24, bev=0.0012, r2=0.0055))
    for k in range(5):
        p.append(torus(0.0064 - k * 0.00012, 0.0008, (ax, ay, az + 0.0108 + k * 0.0024), RB, (0, 0, 0), 360, 24))
    p.append(sphere(0.0056, (ax, ay, az + 0.0382), RB, (1, 1, 0.7), 20, 10))
    # ---- puerto de antena externa (arriba a la izquierda) con tapa de goma y correa
    p.append(box((0.016, 0.011, 0.0035), (-0.002, 0.002, H / 2 + 0.0012), RB, 0.0013, segs=3))
    p.append(box((0.006, 0.004, 0.0014), (-0.002, -0.0045, H / 2 + 0.0030), ORG, 0.0005))
    p.append(tube([(0.006, 0.0045, H / 2 + 0.002), (0.009, 0.006, H / 2 + 0.0035), (0.012, 0.0055, H / 2 + 0.0015)],
                  0.0009, RB, 6))
    # ---- puerto de carga (abajo) con tapa de goma y tirador naranja
    p.append(box((0.015, 0.012, 0.0035), (0.0055, 0.0, -H / 2 - 0.0012), RB, 0.0013, segs=3))
    p.append(box((0.005, 0.003, 0.0045), (0.0105, -0.0062, -H / 2 - 0.0018), ORG, 0.0006))
    # ---- anilla D de acero para el cordon (abajo a la izquierda) en una oreja fresada
    lx = -0.0095
    p.append(diamond(armor((0.010, 0.010, 0.0045), (lx, 0.003, -H / 2 - 0.0018), ALU, 0.0012, groove=None)))
    p.append(cyl(0.0013, 0.012, (lx, 0.003, -H / 2 - 0.0024), STL, (0, 90, 0), 10))
    p.append(tube([(lx - 0.005, 0.003, -H / 2 - 0.0024), (lx - 0.0055, 0.003, -H / 2 - 0.009), (lx, 0.003, -H / 2 - 0.0125),
                   (lx + 0.0055, 0.003, -H / 2 - 0.009), (lx + 0.005, 0.003, -H / 2 - 0.0024)], 0.0011, STL, 8))
    p.append(tube([(lx, 0.003, -H / 2 - 0.0125), (lx + 0.003, 0.005, -H / 2 - 0.024), (lx - 0.003, 0.008, -H / 2 - 0.037),
                   (lx + 0.002, 0.011, -H / 2 - 0.052)], 0.0016, mat('gps_cord', '#1A1A1C', 0.95), 6))
    # ---- dorso: tapa de bateria de aluminio con ranura de union y dos tornillos de mariposa moleteados
    dz0 = -0.024
    p.append(diamond(armor((0.050, 0.0022, 0.094), (0, yb + 0.0011, dz0), ALU, 0.0012, groove='y', gw=0.004)))
    for tz in (dz0 + 0.039, dz0 - 0.039):
        knurl(0, yb + 0.0035, tz, 0.0052, 0.0026, axis='y', n=18)
        p.append(box((0.0072, 0.0016, 0.0012), (0, yb + 0.0051, tz), STL, 0.0004))      # aleta de la mariposa
    # placa de serie de acero remachada sobre la tapa (lleva la etiqueta de activo)
    p.append(diamond(armor((0.042, 0.0008, 0.024), (0, yb + 0.0026, dz0 + 0.008), STL, 0.0005, groove=None), EDGES))
    p.append(print_quad(0.038, 0.019, (0, yb + 0.0031, dz0 + 0.008), '+y', LB, LBL('gps_activo')))
    for rx in (-0.0185, 0.0185):
        for rzz in (-0.0095, 0.0095):
            p.append(sphere(0.0011, (rx, yb + 0.0030, dz0 + 0.008 + rzz), STL, (1, 0.5, 1), 10, 6))
    # rieles del clip de cinturon (arriba del dorso) y aletas fresadas entre ellos
    for rx in (-0.021, 0.021):
        p.append(diamond(armor((0.006, 0.0032, 0.040), (rx, yb + 0.0016, 0.048), STL, 0.0008, groove=None), EDGES))
        screw(rx, yb + 0.0032, 0.034, 0.0013, '+y')
        screw(rx, yb + 0.0032, 0.062, 0.0013, '+y')
    for k in range(5):
        p.append(diamond(armor((0.028, 0.0016, 0.0022), (0, yb + 0.0008, 0.034 + k * 0.0065), ALU, 0.0005, groove=None)))
    prop('gps_mano', p)


for fn in (gps_mano, andamio, carrete, cono, basura, trinquete, mensula3, tubo, copla, copla_pe, codo, pera, gancho, perno, toma, caja, fan_aux, letrero_evac, delineador, tarjeta, mochila2, tubo_suave, codo_suave, meson2):
    fn()
prop('gn_valvula', valvula())

cols = 5
for i, ob in enumerate(PROPS):
    ob.location = ((i % cols) * 2.4, -(i // cols) * 2.4, 0)
out = os.path.join(ROOT, 'godot', 'models', 'props_r04.glb')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False, export_apply=True,
                          export_materials='EXPORT', export_yup=True)
print('EXPORTADO', out, len(PROPS), 'piezas')
tris = 0
dg = bpy.context.evaluated_depsgraph_get()
for ob in PROPS:
    me = ob.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    print('  %-20s %5d tri' % (ob.name, len(me.loop_triangles)))

if '--tiles' in ARGS:
    scene = SC
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'MATERIAL'
    scene.display.shading.show_cavity = True
    scene.display.shading.show_shadows = True
    scene.render.resolution_x = 700
    scene.render.resolution_y = 700
    cd = bpy.data.cameras.new('Cam')
    cd.lens = 50
    cam = bpy.data.objects.new('Cam', cd)
    COLL.objects.link(cam)
    scene.camera = cam
    tdir = os.path.join(ROOT, 'renders', 'props_r04')
    os.makedirs(tdir, exist_ok=True)
    only = [a[5:] for a in ARGS if a.startswith('solo=')]
    for ob in PROPS:
        if only and ob.name[2:] not in only:
            continue
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        ctr = (lo + hi) / 2
        rad = (hi - lo).length / 2
        d = Vector((0.7, -1.0, 0.45)).normalized() * rad * 2.7
        cam.location = ctr + d
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        cd.clip_start = rad * 0.05
        cd.clip_end = rad * 20
        scene.render.filepath = os.path.join(tdir, ob.name[2:] + '.png')
        bpy.ops.render.render(write_still=True)
    print('TILES', tdir)
