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


def cono():
    """Cono vial de 50 cm con base cuadrada de goma y dos bandas reflectantes."""
    p = [box((0.3, 0.3, 0.03), (0, 0, 0.015), RUBBER, 0.012),
         cyl(0.115, 0.47, (0, 0, 0.265), HIVIS, n=18, r2=0.03),
         cyl(0.086, 0.07, (0, 0, 0.31), REFL, n=18, r2=0.066),
         cyl(0.058, 0.05, (0, 0, 0.43), REFL, n=18, r2=0.045)]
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


for fn in (andamio, carrete, cono, trinquete, mensula3, tubo, copla, copla_pe, codo, pera, gancho, perno, toma, caja, fan_aux, letrero_evac, delineador, tarjeta, mochila2, tubo_suave, codo_suave):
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
    for ob in PROPS:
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
