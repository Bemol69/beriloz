# Utileria del nivel -640 (rework 2026-11-16). Se ejecuta dentro de build_props.py (usa sus primitivas:
# box, cyl, sphere, tube, torus, shell, array, boolean_cut, prop, mat...). Frente = -Y salvo que se diga otra cosa.
# Referencias reales consultadas al modelar: scoop LHD subterraneo (cargador de bajo perfil articulado, cabina
# lateral con ROPS, balde frontal, motor atras), ventilador axial de mina (carcasa con campana de entrada, rejilla,
# motor central con aletas, patin), bomba sumergible de achique, camara refugio movil de acero, container de
# oficina, gruta de Santa Barbara de las faenas (nicho encalado, imagen de yeso con torre, caliz y corona).
import bmesh as _bm640

NARANJA = mat('naranja', '#C5651E', 0.55, 0.15)
BERILO = mat('berilo', '#7A0F16', 0.08, 0.1, 0.4)
BRASS = mat('brass', '#B08A3E', 0.35, 0.9)
PIEL = mat('yeso_piel', '#CDA886', 0.6)
YESO = mat('yeso', '#E2DCCD', 0.7)
MANTO = mat('yeso_manto', '#8E2A22', 0.55)
CROMO = mat('steel_polish', '#C9CDD0', 0.15, 1.0)


def lathe(profile, m, segs=24, arc=360.0, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Solido de revolucion alrededor de Z a partir de [(radio, z), ...] (cuerpo de una imagen, campana)."""
    me = bpy.data.meshes.new('lathe')
    bm = _bm640.new()
    rings = []
    k = segs if arc >= 360.0 else segs + 1
    for i in range(k):
        a = math.radians(arc) * i / segs
        ring = [bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for (r, z) in profile]
        rings.append(ring)
    for i in range(segs):
        r0 = rings[i]
        r1 = rings[(i + 1) % k] if arc >= 360.0 else rings[i + 1]
        for j in range(len(profile) - 1):
            bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1]))
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'lathe')
    ob.location = loc
    ob.rotation_euler = [radians(a) for a in rot]
    md = ob.modifiers.new('Sub', 'SUBSURF')
    md.levels = 1
    return _setm(ob, m)


def bar(a, b, r, m, n=12):
    """Cilindro de a hasta b (pasadores, travesanos)."""
    a = Vector(a)
    b = Vector(b)
    d = b - a
    ob = cyl(r, d.length, (0, 0, 0), m, (0, 0, 0), n)
    ob.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    ob.location = (a + b) / 2
    return ob


def beam(a, b, w, h, m, bev=0.02):
    """Viga de seccion w x h de a hasta b (brazos de levante)."""
    a = Vector(a)
    b = Vector(b)
    d = b - a
    ob = box((w, h, d.length), (0, 0, 0), m, bev)
    ob.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    ob.location = (a + b) / 2
    return ob


def ram(a, b, r, m):
    """Cilindro hidraulico de a hasta b: camisa pintada (60 %), vastago cromado y ojos con pasador en las puntas."""
    a = Vector(a)
    b = Vector(b)
    k = a.lerp(b, 0.6)
    parts = [bar(a, k, r, m, 14), bar(k - (k - a).normalized() * 0.04, b, r * 0.5, CROMO, 12),
             bar(k - (k - a).normalized() * 0.05, k + (k - a).normalized() * 0.01, r * 1.18, STEELD, 14)]
    for e in (a, b):
        parts.append(cyl(r * 0.9, r * 2.4, tuple(e), STEELD, (0, 90, 0), 12))
    return parts


def _solid(ob, t):
    md = ob.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = t
    md.offset = 0
    return ob


# ------------------------------------------------------------------ SCOOP LHD
def scoop():
    """Cargador LHD de bajo perfil (~9,4 m), articulado al centro, balde adelante (-Y) apoyado en el piso,
    cabina lateral a la izquierda con ROPS, motor y radiador atras. Pintura mostaza gastada (M_sodio)."""
    P_ = SODIO
    p = []
    # neumaticos con tacos en V y llantas
    for ay in (-2.35, 1.95):
        for sx in (-1, 1):
            x = sx * 1.02
            p.append(cyl(0.78, 0.6, (x, ay, 0.78), RUBBER, (0, 90, 0), 32, 0.05))
            p.append(cyl(0.47, 0.64, (x, ay, 0.78), STEELD, (0, 90, 0), 20))
            p.append(cyl(0.2, 0.68, (x, ay, 0.78), STEEL, (0, 90, 0), 12))
            for k in range(22):
                a = 2 * pi * k / 22
                for side in (-1, 1):
                    lug = box((0.24, 0.1, 0.07), (x + sx * 0.0 + side * 0.15, ay + math.cos(a) * 0.79, 0.78 + math.sin(a) * 0.79), RUBBER, 0.0,
                              rot=(-math.degrees(a), 0, side * 22))
                    p.append(lug)
            for k in range(8):
                a = 2 * pi * k / 8
                p.append(cyl(0.022, 0.05, (x + sx * 0.33, ay + math.cos(a) * 0.14, 0.78 + math.sin(a) * 0.14), STEEL, (0, 90, 0), 6))
    # chasis trasero (motor): caja con capot inclinado, guardabarros, radiador y escape
    p.append(box((2.1, 3.9, 1.05), (0, 2.55, 1.15), P_, 0.07, segs=3))
    p.append(box((1.9, 2.6, 0.35), (0, 2.8, 1.82), P_, 0.12, rot=(-3, 0, 0), segs=3))
    for sx in (-1, 1):
        p.append(box((0.68, 1.9, 0.07), (sx * 1.02, 1.95, 1.62), P_, 0.02))
        p.append(box((0.68, 0.07, 0.42), (sx * 1.02, 1.0, 1.4), P_, 0.02, rot=(25, 0, 0)))
        p.append(box((0.68, 0.07, 0.42), (sx * 1.02, 2.9, 1.4), P_, 0.02, rot=(-25, 0, 0)))
    p.append(box((1.8, 0.06, 0.9), (0, 4.52, 1.25), STEELD, 0.02))
    for k in range(14):
        p.append(box((1.7, 0.03, 0.025), (0, 4.56, 0.85 + k * 0.058), STEEL, 0.0))
    p.append(box((2.2, 0.35, 0.4), (0, 4.6, 0.55), P_, 0.05))
    p.append(box((2.22, 0.02, 0.16), (0, 4.78, 0.6), HAZ, 0.0))
    p.append(cyl(0.11, 0.6, (0.75, 3.7, 2.15), STEELD, (0, 0, 0), 14))
    p.append(cyl(0.065, 0.35, (0.75, 3.7, 2.6), OXIDO, (0, 0, 0), 12))
    p.append(cyl(0.2, 0.7, (0.75, 3.2, 1.98), STEEL, (90, 0, 0), 16, 0.02))
    # tanque de combustible a la derecha, detras de la rueda (no dentro de ella), y rejillas laterales
    p.append(box((0.32, 1.0, 0.6), (1.21, 3.75, 1.0), P_, 0.05))
    p.append(cyl(0.07, 0.06, (1.21, 3.5, 1.33), STEELD, (0, 0, 0), 12))
    for k in range(6):
        p.append(box((0.02, 0.9, 0.035), (-1.06, 3.3, 1.0 + k * 0.08), STEELD, 0.0))
    # ejes: carcasa del diferencial de lado a lado, une las dos ruedas con el chasis
    for ay in (-2.35, 1.95):
        p.append(cyl(0.17, 1.46, (0, ay, 0.78), STEELD, (0, 90, 0), 16, 0.02))
        p.append(sphere(0.3, (0, ay, 0.78), STEELD, (1.0, 0.9, 0.85), 16, 8))
    # articulacion central: enganche que une los dos chasis, pasadores arriba y abajo
    p.append(box((0.9, 1.15, 0.5), (0, 0.08, 1.0), STEELD, 0.04))
    for sz in (0.7, 1.3):
        p.append(cyl(0.13, 0.12, (0, 0.08, sz), STEEL, (0, 0, 0), 16, 0.01))
        p.append(cyl(0.05, 0.16, (0, 0.08, sz + (0.08 if sz > 1 else -0.08)), STEEL, (0, 0, 0), 8))
    # cilindros de direccion: de una oreja del chasis delantero a otra del trasero
    for sx in (-1, 1):
        a_ = (sx * 0.6, -0.7, 1.0)
        b_ = (sx * 0.98, 0.78, 1.02)
        p.append(box((0.1, 0.16, 0.16), (sx * 0.62, -0.7, 1.0), STEELD, 0.01))
        p.append(box((0.1, 0.16, 0.16), (sx * 0.98, 0.72, 1.02), STEELD, 0.01))
        p += ram(a_, b_, 0.075, P_)
    # chasis delantero (angosto: va entre las ruedas) con guardabarros apernados
    p.append(box((1.24, 2.5, 0.62), (0, -1.7, 0.9), P_, 0.06, segs=3))
    for sx in (-1, 1):
        p.append(box((0.68, 1.75, 0.05), (sx * 1.02, -2.35, 1.66), P_, 0.015))
        p.append(box((0.68, 0.05, 0.36), (sx * 1.02, -3.2, 1.5), P_, 0.015, rot=(-28, 0, 0)))
        p.append(box((0.68, 0.05, 0.36), (sx * 1.02, -1.5, 1.5), P_, 0.015, rot=(28, 0, 0)))
        p.append(box((0.42, 0.1, 0.42), (sx * 0.8, -2.35, 1.42), STEELD, 0.01))
    # torre de los brazos (dos placas y travesano) al fondo del chasis delantero
    for sx in (-1, 1):
        p.append(box((0.12, 0.55, 0.8), (sx * 0.5, -0.85, 1.55), P_, 0.03))
    p.append(bar((-0.56, -0.85, 1.88), (0.56, -0.85, 1.88), 0.07, STEELD))
    # balde: fondo, respaldo inclinado, costados, labio de corte y dientes; apoyado en el piso
    BY = -3.95
    p.append(box((2.6, 1.35, 0.06), (0, BY - 0.25, 0.08), STEELD, 0.01))
    p.append(box((2.6, 0.08, 1.05), (0, BY + 0.38, 0.6), P_, 0.02, rot=(-18, 0, 0)))
    p.append(box((2.6, 0.5, 0.06), (0, BY + 0.12, 1.12), P_, 0.02, rot=(30, 0, 0)))
    for sx in (-1, 1):
        p.append(box((0.06, 1.4, 1.0), (sx * 1.3, BY - 0.2, 0.55), P_, 0.02))
    p.append(box((2.66, 0.18, 0.05), (0, BY - 0.92, 0.07), STEEL, 0.01))
    for k in range(8):
        p.append(box((0.1, 0.22, 0.06), (-1.15 + k * 0.33, BY - 1.06, 0.07), STEEL, 0.01))
    p.append(box((2.6, 0.02, 0.22), (0, BY + 0.3, 0.95), HAZ, 0.0, rot=(-18, 0, 0)))
    # orejas del balde (donde llegan los brazos) y soporte del cilindro de volteo
    PIV = (-3.48, 0.72)
    for sx in (-1, 1):
        p.append(box((0.08, 0.38, 0.5), (sx * 0.42, PIV[0] - 0.02, PIV[1]), STEELD, 0.01))
        p.append(box((0.08, 0.38, 0.5), (sx * 0.6, PIV[0] - 0.02, PIV[1]), STEELD, 0.01))
    p.append(box((0.3, 0.3, 0.32), (0, -3.42, 1.22), STEELD, 0.02))
    # brazos de levante: de la torre a las orejas del balde, con sus pasadores
    for sx in (-1, 1):
        A = (sx * 0.5, -0.85, 1.82)
        B = (sx * 0.5, PIV[0], PIV[1])
        p.append(beam(A, B, 0.13, 0.3, P_))
        p.append(cyl(0.075, 0.34, A, STEEL, (0, 90, 0), 14))
        p.append(cyl(0.075, 0.3, B, STEEL, (0, 90, 0), 14))
        # cilindro de levante: del costado del chasis al brazo
        p.append(box((0.1, 0.2, 0.2), (sx * 0.47, -1.25, 1.05), STEELD, 0.01))
        p += ram((sx * 0.47, -1.25, 1.05), (sx * 0.5, -2.25, 1.43), 0.085, P_)
    # cilindro de volteo al centro: del travesano de la torre al soporte del balde
    p += ram((0, -0.85, 1.88), (0, -3.42, 1.22), 0.09, P_)
    # mangueras hidraulicas por encima de los brazos hasta los cilindros
    for sx in (-1, 1):
        p.append(tube([(sx * 0.35, -0.6, 1.25), (sx * 0.38, -0.95, 1.62), (sx * 0.4, -1.6, 1.62), (sx * 0.46, -2.1, 1.5)], 0.018, RUBBER))
    # cabina lateral izquierda con ROPS, techo, rejilla, asiento y palancas
    CX, CY = -1.05, 0.45
    # plataforma de la cabina: voladizo apernado al chasis trasero y al enganche (no flota)
    p.append(box((1.15, 1.5, 0.16), (-0.85, CY, 1.25), P_, 0.03))
    p.append(box((0.5, 0.18, 0.5), (-1.15, CY + 0.55, 0.98), STEELD, 0.02))
    for dx in (-0.36, 0.36):
        for dy in (-0.62, 0.62):
            p.append(box((0.08, 0.08, 1.05), (CX + dx, CY + dy, 2.0), P_, 0.015))
    p.append(box((0.9, 1.45, 0.07), (CX, CY, 2.55), P_, 0.02))
    p.append(box((0.84, 1.36, 0.3), (CX, CY, 1.48), P_, 0.03))
    p.append(box((0.5, 0.5, 0.12), (CX + 0.05, CY + 0.1, 1.68), FABRIC, 0.03))
    p.append(box((0.5, 0.1, 0.5), (CX + 0.05, CY + 0.37, 1.95), FABRIC, 0.03))
    for k in range(2):
        p.append(cyl(0.012, 0.3, (CX - 0.15 + k * 0.1, CY - 0.25, 1.82), STEELD, (15, 0, 0), 8))
        p.append(sphere(0.025, (CX - 0.15 + k * 0.1, CY - 0.29, 1.97), RUBBER, seg=8, rings=5))
    for k in range(6):
        p.append(box((0.012, 1.3, 0.012), (CX - 0.4, CY, 1.7 + k * 0.14), STEELD, 0.0))
    p.append(box((0.02, 1.25, 0.8), (CX + 0.4, CY, 2.1), GLASS, 0.0))
    # faros (apagados), baliza, escalera y pasamanos
    for sx in (-1, 1):
        p.append(cyl(0.09, 0.08, (sx * 0.55, -3.0, 1.38), STEELD, (90, 0, 0), 14))
        p.append(cyl(0.075, 0.02, (sx * 0.55, -3.045, 1.38), GLASS, (90, 0, 0), 14))
        p.append(cyl(0.07, 0.08, (sx * 0.7, 4.5, 1.85), STEELD, (90, 0, 0), 14))
        p.append(cyl(0.058, 0.02, (sx * 0.7, 4.545, 1.85), LAMPR, (90, 0, 0), 14))
    p.append(cyl(0.06, 0.12, (CX + 0.3, CY - 0.6, 2.65), mat('beacon_off', '#8A5A10', 0.3), (0, 0, 0), 12))
    for k in range(3):
        p.append(box((0.35, 0.18, 0.03), (-1.32, 0.0 + k * 0.0, 0.5 + k * 0.32), STEELD, 0.005))
    p.append(tube([(-1.5, -0.1, 0.5), (-1.55, -0.1, 1.2), (-1.5, -0.05, 1.5)], 0.02, SODIO))
    # mangueras hidraulicas de la articulacion
    for k in range(3):
        p.append(tube([(0.2 - k * 0.15, -0.5, 1.2), (0.25 - k * 0.15, 0.05, 1.42 + k * 0.05), (0.2 - k * 0.15, 0.68, 1.3)], 0.018, RUBBER))
    # --- detalle (pasada 2): pasamanos del capot, botellas del sistema contra incendio, caja de baterias,
    # tapas de inspeccion apernadas, faldones de goma, espejo, focos LED en el techo de la cabina, aletas del
    # capot, gancho de remolque, cadena de seguridad de la articulacion y mangueras del balde
    for sx in (-1, 1):
        p.append(tube([(sx * 0.95, 1.4, 2.0), (sx * 0.95, 1.45, 2.22), (sx * 0.95, 3.6, 2.22), (sx * 0.95, 3.7, 2.0)], 0.017, SODIO, smooth=False))
        p.append(box((0.62, 0.025, 0.36), (sx * 1.02, 2.95, 1.12), RUBBER, 0.005))
        p.append(box((0.62, 0.025, 0.3), (sx * 1.02, -1.45, 0.98), RUBBER, 0.005))
    for k in range(2):
        p.append(cyl(0.07, 0.42, (-0.55 + k * 0.17, 4.2, 2.18), ALERTA, n=14, bev=0.02))
        p.append(cyl(0.03, 0.06, (-0.55 + k * 0.17, 4.2, 2.42), STEEL, n=10))
        p.append(box((0.16, 0.02, 0.03), (-0.55 + k * 0.17, 4.2, 2.06), STEELD, 0.004))
    p.append(tube([(-0.55, 4.2, 2.45), (-0.4, 4.0, 2.5), (-0.1, 3.4, 2.1)], 0.008, RUBBER))
    p.append(box((0.6, 0.45, 0.35), (0.6, 1.25, 1.85), STEELD, 0.03))
    p.append(box((0.62, 0.47, 0.03), (0.6, 1.25, 2.04), SODIO, 0.01))
    for k in range(2):
        p.append(cyl(0.025, 0.04, (0.48 + k * 0.24, 1.25, 2.07), ALERTA if k == 0 else CARBON, n=10))
    for (x, y) in ((0.0, 3.1), (0.0, 2.2)):
        p.append(box((0.9, 0.7, 0.025), (x, y, 1.995), SODIO, 0.01, rot=(-3, 0, 0)))
        for dx in (-0.4, 0.4):
            for dy in (-0.3, 0.3):
                p.append(cyl(0.012, 0.015, (x + dx, y + dy, 2.01 - (y + dy - 2.8) * 0.05), STEEL, n=6))
    for k in range(7):
        p.append(box((1.3, 0.04, 0.025), (0.0, 3.35 + k * 0.12, 2.02), STEELD, 0.0, rot=(-25, 0, 0)))
    p.append(box((0.08, 0.3, 0.06), (CX - 0.48, CY - 0.75, 2.35), STEELD, 0.01))
    p.append(box((0.02, 0.18, 0.14), (CX - 0.53, CY - 0.88, 2.35), GLASS, 0.005))
    for dx in (-0.25, 0.25):
        p.append(box((0.16, 0.08, 0.1), (CX + dx, CY - 0.72, 2.62), STEELD, 0.015))
        p.append(box((0.13, 0.01, 0.07), (CX + dx, CY - 0.765, 2.62), LIGHTW, 0.0))
    p.append(box((0.3, 0.3, 0.25), (0, 4.82, 0.75), STEELD, 0.02))
    p.append(cyl(0.06, 0.32, (0, 4.95, 0.75), STEEL, (0, 90, 0), 12))
    # cadena de seguridad de la articulacion: de oreja a oreja sobre el enganche (no colgando al aire)
    for k in range(7):
        p.append(torus(0.035, 0.008, (0.47, -0.16 + k * 0.06, 1.27), STEEL, (0, 90 if k % 2 else 0, 90), 360, 10))
    # cuchilla de recambio en el labio y placas antidesgaste en el balde
    for k in range(4):
        p.append(box((0.55, 0.3, 0.02), (-0.95 + k * 0.63, BY - 0.35, 0.115), STEEL, 0.005))
    prop('scoop', p)


# ------------------------------------------------------------------ VENTILADOR AXIAL
def axial_fan():
    """Ventilador axial principal (Ø1,6 m): eje Y (entrada en -Y). Carcasa con bridas apernadas, campana de
    entrada con rejilla, motor central con aletas y patin. El rotor es hijo 'rotor' (gira sobre Y)."""
    Z = 1.05
    R = 0.8
    PNT = FRIO
    p = []
    hous = cyl(R, 2.2, (0, 0.2, Z), PNT, (90, 0, 0), 40, 0.0, cap=False)
    p.append(_solid(hous, 0.03))
    for y in (-0.9, 1.3):
        p.append(torus(R + 0.03, 0.035, (0, y, Z), STEELD, (90, 0, 0), 360, 40))
        for k in range(16):
            a = 2 * pi * k / 16
            p.append(cyl(0.016, 0.06, (math.cos(a) * (R + 0.07), y, Z + math.sin(a) * (R + 0.07)), STEEL, (90, 0, 0), 6))
    bell = cyl(R, 0.45, (0, -1.12, Z), PNT, (90, 0, 0), 40, 0.0, r2=R + 0.28, cap=False)
    p.append(_solid(bell, 0.025))
    p.append(torus(R + 0.29, 0.03, (0, -1.35, Z), HAZ, (90, 0, 0), 360, 40))
    # rejilla de proteccion de la entrada (anillos y rayos)
    for rr in (0.25, 0.5, 0.75, 1.0):
        p.append(torus(rr, 0.008, (0, -1.36, Z), STEELD, (90, 0, 0), 360, 28))
    for k in range(12):
        a = 2 * pi * k / 12
        p.append(box((0.012, 0.012, 1.05), (math.cos(a) * 0.52, -1.36, Z + math.sin(a) * 0.52), STEELD, 0.0, rot=(0, -math.degrees(a) + 90, 0)))
    # motor central con aletas y sus apoyos a la carcasa
    p.append(cyl(0.33, 1.0, (0, 0.55, Z), STEELD, (90, 0, 0), 24, 0.02))
    for k in range(16):
        a = 2 * pi * k / 16
        p.append(box((0.012, 0.9, 0.06), (math.cos(a) * 0.36, 0.55, Z + math.sin(a) * 0.36), STEELD, 0.0, rot=(0, -math.degrees(a), 0)))
    for k in range(4):
        a = pi / 4 + pi / 2 * k
        p.append(box((0.05, 0.25, R - 0.36), (math.cos(a) * (R + 0.36) / 2, 0.75, Z + math.sin(a) * (R + 0.36) / 2), PNT, 0.0, rot=(0, -math.degrees(a) + 90, 0)))
    # caja de conexion y conduit, placa de datos
    p.append(box((0.3, 0.2, 0.25), (0.0, 0.8, Z + R + 0.15), CARBON, 0.02))
    p.append(tube([(0.0, 0.9, Z + R + 0.27), (0.0, 1.4, Z + R + 0.4), (0.3, 2.2, Z + R + 0.45)], 0.025, RUBBER))
    p.append(box((0.3, 0.005, 0.18), (0.5, -0.4, Z + 0.55), PLW, 0.0, rot=(0, 0, 0)))
    # patin y cunas
    for sx in (-1, 1):
        p.append(box((0.14, 2.6, 0.14), (sx * 0.6, 0.2, 0.07), STEELD, 0.01))
    for y in (-0.6, 1.0):
        p.append(box((1.4, 0.14, 0.14), (0, y, 0.07), STEELD, 0.01))
        p.append(box((1.3, 0.12, 0.35), (0, y, 0.32), PNT, 0.02))
    # rotor: cubo conico y 9 alabes torcidos
    rot = [cyl(0.24, 0.3, (0, -0.25, Z), STEEL, (90, 0, 0), 20, 0.02, r2=0.08)]
    for k in range(9):
        a = 360.0 * k / 9
        ra = radians(a)
        rot.append(box((0.04, 0.2, 0.5), (math.cos(ra) * 0.48, -0.15, Z + math.sin(ra) * 0.48), STEEL, 0.01, rot=(0, -a + 90, 0)))
        rot[-1].rotation_mode = 'XYZ'
        rot[-1].rotation_euler.rotate_axis('Z', radians(28))
    prop('ventilador', p, [('rotor', rot, (0, -0.2, Z))])


# ------------------------------------------------------------------ BOMBA SUMERGIBLE
def sump_pump():
    p = [cyl(0.13, 0.5, (0, 0, 0.35), ALERTA, n=24, bev=0.02),
         cyl(0.15, 0.1, (0, 0, 0.05), STEELD, n=24, bev=0.01),
         cyl(0.11, 0.1, (0, 0, 0.66), STEELD, n=20, bev=0.01)]
    for k in range(12):
        a = 2 * pi * k / 12
        p.append(box((0.03, 0.01, 0.06), (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.05), CARBON, 0.0, rot=(0, 0, math.degrees(a))))
    p.append(torus(0.1, 0.012, (0, 0, 0.78), STEEL, (90, 0, 0), 180, 12))
    p.append(cyl(0.05, 0.25, (0.14, 0, 0.55), STEEL, (0, 90, 0), 14))
    p.append(cyl(0.075, 0.03, (0.27, 0, 0.55), STEELD, (0, 90, 0), 14))
    p.append(tube([(0.28, 0, 0.55), (0.6, 0.05, 0.65), (0.9, 0.3, 1.1), (1.0, 0.6, 1.4)], 0.045, mat('hose_blue', '#2E4A66', 0.6)))
    p.append(tube([(0, 0.05, 0.71), (-0.1, 0.2, 0.9), (-0.2, 0.5, 1.2), (-0.15, 0.8, 1.35)], 0.012, RUBBER))
    p.append(box((0.1, 0.004, 0.06), (0, -0.131, 0.4), PLW, 0.0))
    prop('bomba', p)


# ------------------------------------------------------------------ CAMARA REFUGIO
def refuge_chamber():
    """Camara refugio movil (6 x 2,4 x 2,6 m) de acero naranja: paredes con nervios, puerta al centro del
    frente (-Y) con visor y manilla de palanca, intercomunicador, conexion de aire, baliza y patines."""
    L, D, H = 6.0, 2.4, 2.5
    p = [box((L, D, H), (0, 0, 0.15 + H / 2), NARANJA, 0.05, segs=2)]
    for k in range(19):
        x = -L / 2 + 0.15 + k * 0.315
        if abs(x) < 0.55:
            continue
        for sy in (-1, 1):
            p.append(box((0.07, 0.05, H - 0.2), (x, sy * (D / 2 + 0.02), 0.15 + H / 2), NARANJA, 0.015))
    for sx in (-1, 1):
        p.append(box((0.2, D + 0.1, 0.15), (sx * 2.3, 0, 0.075), STEELD, 0.01))
        p.append(box((0.08, D + 0.06, H + 0.04), (sx * (L / 2 + 0.03), 0, 0.15 + H / 2), STEELD, 0.01))
    p.append(box((L + 0.06, D + 0.06, 0.08), (0, 0, 0.15 + H + 0.02), STEELD, 0.01))
    # marco de la puerta, visor e intercomunicador, conexion de aire y valvula
    p.append(box((1.06, 0.06, 2.06), (0, -D / 2 - 0.02, 1.2), STEELD, 0.02))
    p.append(box((0.42, 0.06, 0.28), (0.85, -D / 2 - 0.03, 1.45), CARBON, 0.02))
    p.append(cyl(0.05, 0.02, (0.85, -D / 2 - 0.065, 1.47), STEELD, (90, 0, 0), 14))
    p.append(box((0.08, 0.02, 0.04), (0.85, -D / 2 - 0.065, 1.38), LAMPR, 0.005))
    p.append(cyl(0.04, 0.3, (-2.4, -D / 2 - 0.15, 2.2), STEEL, (90, 0, 0), 12))
    p.append(cyl(0.06, 0.08, (-2.4, -D / 2 - 0.3, 2.2), ALERTA, (90, 0, 0), 12))
    p.append(cyl(0.09, 0.16, (2.6, 0, 0.15 + H + 0.12), mat('beacon_amber', '#C27A1A', 0.3, 0.0, 1.2), n=16))
    p.append(box((0.6, 0.02, 0.3), (-1.5, -D / 2 - 0.02, 2.2), PLW, 0.0))
    door = [box((0.92, 0.08, 1.92), (0, -D / 2 - 0.06, 1.2), NARANJA, 0.02),
            cyl(0.13, 0.03, (0, -D / 2 - 0.1, 1.55), STEELD, (90, 0, 0), 20),
            cyl(0.11, 0.02, (0, -D / 2 - 0.115, 1.55), GLASS, (90, 0, 0), 20),
            box((0.36, 0.04, 0.05), (0.2, -D / 2 - 0.13, 1.1), STEEL, 0.01),
            cyl(0.04, 0.06, (0.36, -D / 2 - 0.12, 1.1), STEEL, (90, 0, 0), 10)]
    for z in (0.45, 1.95):
        door.append(box((0.08, 0.06, 0.18), (-0.42, -D / 2 - 0.1, z), STEEL, 0.01))
    prop('refugio_cont', p, [('puerta', door, (-0.46, -D / 2 - 0.06, 1.2))])


# ------------------------------------------------------------------ CONTAINER DE GEOLOGIA
def geo_container():
    """Container de oficina (6 x 2,4 x 2,6 m) blanco gastado con puerta abierta (+X del frente) y ventana con
    rejas; por dentro se ve el escritorio con un notebook, el estante con bandejas de testigos y una silla."""
    L, D, H = 6.0, 2.4, 2.55
    t = 0.05
    p = [box((L, D, 0.12), (0, 0, 0.06), STEELD, 0.01),
         box((L, D, 0.06), (0, 0, H + 0.12), PLW, 0.01),
         box((L, t, H), (0, D / 2, 0.12 + H / 2), PLW, 0.01),
         box((t, D, H), (-L / 2, 0, 0.12 + H / 2), PLW, 0.01),
         box((t, D, H), (L / 2, 0, 0.12 + H / 2), PLW, 0.01)]
    # frente con hueco de puerta (x 1.4..2.3) y ventana (x -1.6..-0.4, z 1.0..2.0)
    for (x0, x1) in ((-L / 2, -1.6), (-0.4, 1.4), (2.3, L / 2)):
        p.append(box((x1 - x0, t, H), ((x0 + x1) / 2, -D / 2, 0.12 + H / 2), PLW, 0.01))
    p.append(box((1.2, t, 0.88), (-1.0, -D / 2, 0.12 + 0.44), PLW, 0.01))
    p.append(box((1.2, t, 0.47), (-1.0, -D / 2, 2.1 + 0.29), PLW, 0.01))
    p.append(box((0.9, t, 0.42), (1.85, -D / 2, 2.25 + 0.21), PLW, 0.01))
    for k in range(4):
        p.append(cyl(0.008, 1.0, (-1.45 + k * 0.3, -D / 2 - 0.04, 1.55), STEEL, n=6))
    p.append(box((1.24, 0.06, 0.04), (-1.0, -D / 2 - 0.01, 1.0), STEELD, 0.005))
    p.append(box((1.24, 0.06, 0.04), (-1.0, -D / 2 - 0.01, 2.1), STEELD, 0.005))
    p.append(box((1.2, 0.01, 1.08), (-1.0, -D / 2 + 0.02, 1.55), GLASS, 0.0))
    # nervios verticales en las paredes largas
    for k in range(20):
        x = -L / 2 + 0.2 + k * 0.295
        if -1.65 < x < -0.35 or 1.35 < x < 2.35:
            continue
        p.append(box((0.04, 0.04, H - 0.1), (x, -D / 2 - 0.035, 0.12 + H / 2), PLW, 0.01))
    for k in range(20):
        p.append(box((0.04, 0.04, H - 0.1), (-L / 2 + 0.2 + k * 0.295, D / 2 + 0.035, 0.12 + H / 2), PLW, 0.01))
    # interior: escritorio, notebook abierto, lampara, estante con bandejas, silla, pizarra
    p.append(box((2.2, 0.7, 0.04), (-1.4, D / 2 - 0.4, 0.86), WOOD, 0.01))
    for sx in (-1, 1):
        p.append(box((0.04, 0.65, 0.74), (-1.4 + sx * 1.05, D / 2 - 0.4, 0.49), STEELD, 0.005))
    p.append(box((0.34, 0.24, 0.015), (-1.7, D / 2 - 0.45, 0.89), CARBON, 0.004))
    p.append(box((0.34, 0.015, 0.22), (-1.7, D / 2 - 0.33, 1.0), SCREEN, 0.004, rot=(-12, 0, 0)))
    p.append(cyl(0.06, 0.02, (-0.6, D / 2 - 0.3, 0.89), STEELD, n=12))
    p.append(tube([(-0.6, D / 2 - 0.3, 0.9), (-0.62, D / 2 - 0.32, 1.25), (-0.75, D / 2 - 0.45, 1.3)], 0.008, STEELD))
    p.append(cyl(0.07, 0.09, (-0.78, D / 2 - 0.47, 1.27), LIGHTC, (25, 0, 0), 14, r2=0.04))
    for sz in (0.3, 0.85, 1.4, 1.95):
        p.append(box((1.5, 0.45, 0.03), (1.8, D / 2 - 0.3, 0.12 + sz), STEELD, 0.004))
        for k in range(3):
            p.append(box((0.42, 0.32, 0.06), (1.3 + k * 0.48, D / 2 - 0.3, 0.12 + sz + 0.045), WOOD, 0.004))
            for r in range(3):
                p.append(cyl(0.018, 0.38, (1.3 + k * 0.48, D / 2 - 0.4 + r * 0.1, 0.12 + sz + 0.08), BERILO if (k + r + int(sz * 10)) % 5 == 0 else ROCKM, (0, 90, 0), 8))
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.append(box((0.03, 0.03, 2.0), (1.8 + sx * 0.74, D / 2 - 0.3 + sy * 0.2, 1.12), STEELD, 0.0))
    p.append(box((0.45, 0.45, 0.06), (-1.3, D / 2 - 1.1, 0.5), FABRIC, 0.02))
    p.append(box((0.45, 0.06, 0.5), (-1.3, D / 2 - 0.88, 0.8), FABRIC, 0.02))
    p.append(cyl(0.025, 0.45, (-1.3, D / 2 - 1.1, 0.25), STEELD, n=8))
    p.append(box((1.2, 0.02, 0.8), (-L / 2 + 0.05, 0.0, 1.6), PLW, 0.005, rot=(0, 0, 90)))
    p.append(box((0.08, 0.6, 0.6), (-L / 2 + 0.25, 0.4, 0.42), mat('cooler', '#2A5E7A', 0.5), 0.02))
    # aire acondicionado de ventana y escalon de entrada
    p.append(box((0.6, 0.45, 0.4), (0.4, D / 2 + 0.25, 2.1), PLW, 0.02))
    p.append(box((1.0, 0.5, 0.12), (1.85, -D / 2 - 0.3, 0.06), STEELD, 0.01))
    door = [box((0.88, 0.05, 2.1), (1.85, -D / 2, 1.17), PLW, 0.01),
            box((0.12, 0.05, 0.03), (2.2, -D / 2 - 0.05, 1.1), STEEL, 0.005),
            box((0.4, 0.06, 0.5), (1.85, -D / 2 - 0.005, 1.7), GLASS, 0.0)]
    prop('container_geo', p, [('puerta', door, (1.41, -D / 2, 1.17))])


# ------------------------------------------------------------------ GRUTA DE SANTA BARBARA
def lathe_folds(profile, m, segs=48, arc=360.0, folds=11, amp=(0.0, 0.0), loc=(0, 0, 0), rot=(0, 0, 0), seed=0.0):
    """Revolucion con pliegues de tela: el radio ondula con el angulo, mas hondo abajo (amp[0]) que arriba
    (amp[1]), y la fase de cada pliegue deriva con la altura para que no queden rectos como columnas."""
    me = bpy.data.meshes.new('folds')
    bm = _bm640.new()
    z0 = profile[0][1]
    z1 = profile[-1][1]
    rings = []
    k = segs if arc >= 360.0 else segs + 1
    for i in range(k):
        a = math.radians(arc) * i / segs
        ring = []
        for (r, z) in profile:
            t = (z - z0) / max(z1 - z0, 1e-6)
            am = amp[0] + (amp[1] - amp[0]) * t
            w = math.sin(folds * a + seed + t * 1.7) + 0.35 * math.sin(folds * 2.3 * a + seed * 2.0 - t * 2.4)
            rr = r * (1.0 + am * w)
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
        rings.append(ring)
    for i in range(segs):
        r0 = rings[i]
        r1 = rings[(i + 1) % k] if arc >= 360.0 else rings[i + 1]
        for j in range(len(profile) - 1):
            bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1]))
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'folds')
    ob.location = loc
    ob.rotation_euler = [radians(x) for x in rot]
    md = ob.modifiers.new('Sub', 'SUBSURF')
    md.levels = 1
    return _setm(ob, m)


def shrine():
    """(18-11, rehecha) Gruta de faena como las de las minas chilenas: nicho de albanileria estucado y sucio,
    fondo azul, urna con puerta de vidrio entreabierta y una imagen de yeso pintada de Santa Barbara de 52 cm
    con proporciones reales (cabeza 1/7,5 de la altura): tunica con pliegues, manto rojo abierto adelante,
    velo, corona, caliz entre las manos y la torre de tres ventanas a su lado. Repisa para las velas de vaso
    (las pone Godot), floreros con flores de plastico, rosario y cruz de fierro arriba."""
    import mathutils
    p = []
    ESTUCO = mat('yeso_gruta', '#B9B2A2', 0.9)
    AZUL = mat('nicho_fondo', '#35506B', 0.85)
    TUNICA = mat('yeso_tunica', '#C9BC9C', 0.75)
    PELO = mat('yeso_pelo', '#3A2A1E', 0.75)
    TORRE = mat('yeso_torre', '#8E8676', 0.85)
    MARCO = mat('urna_marco', '#2B2E2F', 0.5, 0.6)
    block = box((1.0, 0.5, 1.75), (0, 0.05, 0.875), ESTUCO, 0.03)
    cut = box((0.62, 0.6, 0.85), (0, -0.2, 1.0), ESTUCO, 0.0)
    boolean_cut(block, cut)
    arch = cyl(0.31, 0.6, (0, -0.2, 1.42), ESTUCO, (90, 0, 0), 32)
    boolean_cut(block, arch)
    p.append(block)
    p.append(box((1.1, 0.42, 0.06), (0, -0.25, 0.55), ESTUCO, 0.015))
    p.append(box((0.62, 0.02, 0.85), (0, 0.04, 1.0), AZUL, 0.0))
    # urna: marco de fierro con vidrio, puerta abierta unos 25 grados (bisagra a la izquierda)
    W, H = 0.6, 1.1
    for sx in (-1, 1):
        p.append(box((0.02, 0.02, H), (sx * W / 2, -0.205, 0.58 + H / 2), MARCO, 0.003))
    p.append(box((W, 0.02, 0.02), (0, -0.205, 0.58 + H), MARCO, 0.003))
    door = [box((0.018, 0.018, H - 0.04), (0.009, 0, H / 2), MARCO, 0.003),
            box((0.018, 0.018, H - 0.04), (W - 0.03, 0, H / 2), MARCO, 0.003),
            box((W - 0.03, 0.018, 0.018), ((W - 0.03) / 2, 0, 0.01), MARCO, 0.003),
            box((W - 0.03, 0.018, 0.018), ((W - 0.03) / 2, 0, H - 0.04), MARCO, 0.003),
            box((W - 0.05, 0.004, H - 0.07), ((W - 0.03) / 2, 0, H / 2 - 0.015), GLASS, 0.0)]
    rotm = mathutils.Matrix.Rotation(radians(-25), 4, 'Z')
    for d in door:
        d.matrix_world = mathutils.Matrix.Translation((-W / 2 + 0.01, -0.225, 0.6)) @ rotm @ d.matrix_world
    p += door
    # imagen: peana dorada y figura
    S = (0, -0.03, 0.6)
    p.append(cyl(0.1, 0.04, (S[0], S[1], S[2] + 0.02), BRASS, n=24, bev=0.006))
    p.append(cyl(0.088, 0.03, (S[0], S[1], S[2] + 0.055), mat('peana', '#5B4632', 0.7), n=24, bev=0.006))
    z = S[2] + 0.07
    tun = [(0.074, 0.0), (0.078, 0.02), (0.072, 0.08), (0.062, 0.17), (0.05, 0.25), (0.047, 0.29), (0.054, 0.33),
           (0.058, 0.36), (0.05, 0.39), (0.02, 0.405), (0.014, 0.42)]
    p.append(lathe_folds(tun, TUNICA, 56, 360.0, 13, (0.07, 0.01), loc=(S[0], S[1], z), seed=0.4))
    # manto rojo abierto adelante (se ve la tunica), cae desde los hombros
    man = [(0.084, 0.005), (0.086, 0.04), (0.08, 0.12), (0.07, 0.22), (0.064, 0.3), (0.066, 0.355), (0.06, 0.385),
           (0.042, 0.402)]
    mt = lathe_folds(man, MANTO, 48, 250.0, 9, (0.09, 0.015), loc=(S[0], S[1], z), rot=(0, 0, 145), seed=1.3)
    p.append(_solid(mt, 0.006))
    # brazos doblados bajo el manto hasta el caliz, manos de piel
    for sx in (-1, 1):
        p.append(tube([(sx * 0.052, S[1], z + 0.37), (sx * 0.056, S[1] - 0.02, z + 0.3), (sx * 0.03, S[1] - 0.055, z + 0.275),
                       (sx * 0.012, S[1] - 0.064, z + 0.275)], 0.012, MANTO))
        p.append(sphere(0.011, (sx * 0.009, S[1] - 0.066, z + 0.278), PIEL, (1.0, 0.8, 0.9), 12, 8))
    p.append(cyl(0.011, 0.022, (S[0], S[1] - 0.07, z + 0.3), BRASS, n=14, r2=0.016))
    p.append(cyl(0.004, 0.022, (S[0], S[1] - 0.07, z + 0.28), BRASS, n=8))
    # cuello, cabeza ovalada con nariz y menton, velo/pelo y corona
    p.append(cyl(0.014, 0.03, (S[0], S[1], z + 0.43), PIEL, n=14))
    hz = z + 0.468
    p.append(sphere(0.028, (S[0], S[1] - 0.002, hz), PIEL, (0.82, 0.9, 1.12), 20, 14))
    p.append(cyl(0.004, 0.012, (S[0], S[1] - 0.027, hz - 0.002), PIEL, (75, 0, 0), 8, r2=0.0015))
    p.append(sphere(0.011, (S[0], S[1] - 0.016, hz - 0.024), PIEL, (1.1, 0.9, 0.7), 10, 6))
    veil = [(0.031, -0.075), (0.034, -0.04), (0.031, 0.0), (0.03, 0.02), (0.022, 0.035), (0.0, 0.04)]
    v = lathe_folds(veil, PELO, 32, 230.0, 5, (0.05, 0.0), loc=(S[0], S[1] + 0.004, hz), rot=(0, 0, 155), seed=0.7)
    p.append(_solid(v, 0.004))
    p.append(torus(0.024, 0.0035, (S[0], S[1], hz + 0.034), BRASS, (0, 0, 0), 360, 20))
    for k in range(8):
        a = 2 * pi * k / 8
        p.append(cyl(0.0035, 0.016, (S[0] + math.cos(a) * 0.024, S[1] + math.sin(a) * 0.024, hz + 0.044), BRASS, n=4, r2=0.0008))
    # la torre (su atributo): fuste de piedra con tres ventanas y almenas
    T = (S[0] + 0.115, S[1] + 0.015, S[2] + 0.07)
    p.append(cyl(0.032, 0.2, (T[0], T[1], T[2] + 0.1), TORRE, n=16, bev=0.002))
    for k in range(8):
        a = 2 * pi * k / 8
        p.append(box((0.012, 0.012, 0.016), (T[0] + math.cos(a) * 0.029, T[1] + math.sin(a) * 0.029, T[2] + 0.208), TORRE, 0.001))
    for k, zz in enumerate((0.06, 0.11, 0.155)):
        p.append(box((0.01, 0.004, 0.018), (T[0] + (k - 1) * 0.008, T[1] - 0.032, T[2] + zz), CARBON, 0.0))
    # floreros con flores de plastico (rojas, blancas, amarillas) y rosario
    for sx in (-1, 1):
        x = sx * 0.22
        p.append(cyl(0.032, 0.12, (x, -0.1, 0.6 + 0.06), GLASS, n=16, r2=0.026))
        for k in range(7):
            a = 2 * pi * k / 7
            tip = (x + math.cos(a) * 0.04, -0.1 + math.sin(a) * 0.04, 0.6 + 0.2 + (k % 3) * 0.025)
            p.append(tube([(x, -0.1, 0.63), ((x + tip[0]) / 2, (-0.1 + tip[1]) / 2, 0.73), tip], 0.0022, CARBON))
            col = [ALERTA, PLW, mat('flor_amarilla', '#D9A520', 0.5)][k % 3]
            p.append(sphere(0.018, tip, col, (1, 1, 0.55), 10, 6))
    for k in range(22):
        a = pi * 1.1 + pi * 0.8 * k / 21
        p.append(sphere(0.0045, (0.24 + math.cos(a) * 0.05, -0.26, 1.27 + math.sin(a) * 0.13), mat('rosario', '#5C2A1E', 0.4), seg=8, rings=5))
    p.append(box((0.024, 0.024, 0.26), (0, -0.05, 1.87), STEELD, 0.003))
    p.append(box((0.15, 0.024, 0.024), (0, -0.05, 1.93), STEELD, 0.003))
    prop('gruta', p)


# ------------------------------------------------------------------ CAJAS, TESTIGOS, CAJA NEGRA, CIZALLA
def black_box():
    p = [box((0.32, 0.2, 0.17), (0, 0, 0.085), NARANJA, 0.02, segs=3)]
    for k in range(3):
        p.append(box((0.33, 0.21, 0.012), (0, 0, 0.03 + k * 0.055), STEELD, 0.004))
    p.append(tube([(-0.09, 0, 0.17), (-0.07, 0, 0.23), (0.07, 0, 0.23), (0.09, 0, 0.17)], 0.008, STEELD))
    p.append(cyl(0.025, 0.02, (0.16, 0.03, 0.09), STEEL, (0, 90, 0), 12))
    p.append(box((0.22, 0.003, 0.09), (0, -0.101, 0.09), mat('label_cajanegra_dummy', '#E8641A', 0.6), 0.0))
    prop('caja_negra', p)


def core_tray():
    """Bandeja de testigos de sondaje (1 m) con 4 canales: roca gris-parda y tramos de berilo rojo."""
    p = [shell((1.0, 0.34, 0.06), (0, 0, 0.03), WOOD, 0.008, 0.004)]
    for k in range(3):
        p.append(box((0.98, 0.008, 0.05), (0, -0.085 + k * 0.085, 0.03), WOOD, 0.0))
    import random
    rnd = random.Random(640)
    for r in range(4):
        y = -0.1275 + r * 0.085
        x = -0.47
        while x < 0.45:
            ln = rnd.uniform(0.04, 0.22)
            ln = min(ln, 0.47 - x)
            red = (r == 2 and 0.0 < x < 0.3) or rnd.random() < 0.12
            p.append(cyl(0.025, ln - 0.008, (x + ln / 2, y, 0.032), BERILO if red else ROCKM, (0, 90, 0), 10))
            x += ln
        p.append(box((0.03, 0.06, 0.04), (0.485, y, 0.03), PLW, 0.0))
    prop('testigos', p)


def brlz_case():
    p = [box((0.6, 0.4, 0.33), (0, 0, 0.165), STEELD, 0.03, segs=3),
         box((0.61, 0.41, 0.02), (0, 0, 0.22), CARBON, 0.005)]
    for sx in (-1, 1):
        p.append(box((0.06, 0.03, 0.06), (sx * 0.2, -0.205, 0.22), STEEL, 0.008))
        p.append(tube([(sx * 0.31, -0.08, 0.2), (sx * 0.34, 0, 0.22), (sx * 0.31, 0.08, 0.2)], 0.01, RUBBER))
    p.append(box((0.04, 0.42, 0.006), (0.0, 0, 0.333), MANTO, 0.0))
    p.append(box((0.04, 0.006, 0.34), (0.0, -0.203, 0.17), MANTO, 0.0))
    p.append(cyl(0.02, 0.01, (0, -0.21, 0.22), ALERTA, (90, 0, 0), 12))
    p.append(box((0.3, 0.003, 0.14), (0.0, -0.202, 0.11), mat('label_brlz_dummy', '#E2D8C2', 0.6), 0.0))
    prop('caja_brlz', p)


def explosive_box():
    p = [box((0.42, 0.28, 0.22), (0, 0, 0.11), KRAFT, 0.008),
         box((0.425, 0.06, 0.003), (0, 0, 0.221), mat('tape_brown', '#8C6A3E', 0.4), 0.0),
         box((0.08, 0.004, 0.08), (-0.12, -0.141, 0.12), NARANJA, 0.0, rot=(0, 45, 0)),
         box((0.18, 0.004, 0.025), (0.08, -0.141, 0.15), CARBON, 0.0),
         box((0.14, 0.004, 0.015), (0.06, -0.141, 0.11), CARBON, 0.0)]
    prop('caja_explosivos', p)


def bolt_cutter():
    """Cizalla (napoleon) de 60 cm: mandibulas de acero, pivotes, brazos tubulares y mangos de goma."""
    p = []
    for sy in (-1, 1):
        p.append(cyl(0.011, 0.38, (0.1, sy * 0.03, 0.02), STEELD, (0, 90, sy * 4), 10))
        p.append(cyl(0.016, 0.16, (0.24, sy * 0.042, 0.02), PLR, (0, 90, sy * 4), 12))
        p.append(box((0.12, 0.02, 0.03), (-0.14, sy * 0.012, 0.02), STEELD, 0.004, rot=(0, 0, -sy * 6)))
        p.append(box((0.07, 0.014, 0.025), (-0.23, sy * 0.006, 0.02), STEEL, 0.003, rot=(0, 0, sy * 8)))
    for x in (-0.19, -0.09):
        p.append(cyl(0.012, 0.06, (x, 0, 0.02), STEEL, (90, 0, 0), 10))
    prop('it_cizalla', p)


for _fn in (scoop, axial_fan, sump_pump, refuge_chamber, geo_container, shrine, black_box, core_tray, brlz_case, explosive_box, bolt_cutter):
    _fn()
