"""REVISION 30-11-2026 (rework de construccion de la zona 1): godot/models/props_r06.glb.

Instalacion electrica y equipos como los pondria un contratista en una estacion subterranea:
- enchufe_doble: caja sobrepuesta IP44 (tipo Plexo) con dos enchufes 10/16 A de tres polos en linea
  (norma chilena, tipo L), tapas con bisagra (una abierta) y entrada de tuberia por arriba.
- enchufe_ind_azul / enchufe_ind_rojo: tomas industriales IEC 60309 de sobreponer, cuerpo inclinado
  hacia abajo con tapa de resorte (azul 230 V 16 A 2P+T, rojo 400 V 32 A 3P+N+T).
- centro_enchufes: caja de tomas del taller con ventana para los automaticos y dos tomas IEC.
- interruptor: interruptor de sobreponer con tecla basculante.
- caja_paso / caja_paso_grande: cajas de derivacion de PVC con tapa atornillada y troqueles.
- abrazadera_emt (una perforacion) y copla_emt (union de tornillo) para tuberia EMT de 20 mm.
- pc_torre: gabinete ATX de torre con frontal ventilado, puertos USB, fuente atras con ventilador,
  entrada IEC C14, panel de E/S, ranuras de expansion con salidas de video y patas de goma.
- ups: UPS de torre de 1 kVA con pantalla, botonera y cuatro salidas IEC C13 atras.
- zapatilla: alargador de 4 enchufes tipo L con interruptor iluminado.
- clavija_l, clavija_c13, clavija_ind: los enchufes macho donde termina cada cordon.
- luz_lineal (reemplaza): luminaria hermetica IP65 de 1,27 m, base gris, difusor opal, broches de acero.
- luz_tortuga (reemplaza): tortuga ovalada de fundicion con vidrio y rejilla.
- escalerilla: bandeja escalerilla de 300 mm con largueros en C, peldanos, cables y amarras.
- colgador (reemplaza): trapecio de dos varillas roscadas con tuercas y perfil canal 41 x 41.
Referencias consultadas: Legrand Plexo 55, Mennekes/Marechal IEC 60309, gabinetes ATX mid-tower
(200 x 440 x 440 mm), UPS torre 1 kVA, luminarias estancas LED 2x18 W, escalerillas portacables 300 mm.
Convencion: frente = +Y (en Godot mira a -Z), y los equipos de muro tienen el pivote en el muro (y = 0).

Uso: blender -b -P tools/build_props_r06.py [-- --tiles [solo=nombre]]
"""
import os, sys, random
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_src = open(os.path.join(ROOT, 'tools', 'build_props.py'), encoding='utf-8').read()
exec(_src[:_src.index('# ------------------------------------------------------------------ SALA A')])
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
R = random.Random(3011)

BOXG = mat('caja_gris', '#C3C6C1', 0.5)           # PVC gris claro RAL 7035 de cajas y tapas
SOCKW = mat('enchufe_blanco', '#E2E0D8', 0.42)
HOLE = mat('hueco', '#0A0A0A', 0.9)
IECB = mat('iec_azul', '#2C4F8A', 0.45)
IECR = mat('iec_rojo', '#9B2620', 0.45)
PCB = mat('pc_chasis', '#1B1D1F', 0.45, 0.55)
PCF = mat('pc_frente', '#141516', 0.5)
ALU = mat('aluminio', '#B8BCBE', 0.35, 0.9)
LEDW = mat('led_blanco', '#DDEBFF', 0.3, 0.0, 4.0)
LEDR = mat('led_rojo', '#FF3020', 0.3, 0.0, 3.0)
PCGRAY = mat('pc_gris', '#2A2C2E', 0.55)
OPAL = mat('light_cool', '#E8EEF2', 0.3, 0.0, 6.0)
LUMB = mat('lum_base', '#9A9E9C', 0.5)
ZINC = mat('galv', '#A9ADAE', 0.45, 0.85)


def bar(a, b, r, m, n=10):
    a = Vector(a)
    b = Vector(b)
    d = b - a
    ob = cyl(r, d.length, (0, 0, 0), m, (0, 0, 0), n)
    ob.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    ob.location = (a + b) / 2
    return ob


def holes3(cx, cy, cz, axis='y', d=0.0095, r=0.0024):
    """tres agujeros en linea (enchufe tipo L): en el plano de la cara que mira a +axis"""
    out = []
    for k in (-1, 0, 1):
        if axis == 'y':
            out.append(cyl(r, 0.002, (cx + k * d, cy, cz), HOLE, (90, 0, 0), 10))
        else:
            out.append(cyl(r, 0.002, (cx + k * d, cy, cz), HOLE, (0, 0, 0), 10))
    return out


def half_ring(rad, width, thick, loc, m, n=16):
    """media abrazadera: cascaron cilindrico (eje X) solo del lado +Y"""
    me = bpy.data.meshes.new('hr')
    bm = bmesh.new()
    vs = []
    for i in range(n + 1):
        a = pi * i / n
        for rr in (rad, rad + thick):
            for x in (-width / 2, width / 2):
                vs.append(bm.verts.new((x, math.sin(a) * rr, math.cos(a) * rr)))
    bm.verts.ensure_lookup_table()
    for i in range(n):
        q = [i * 4 + k for k in range(4)]
        w = [(i + 1) * 4 + k for k in range(4)]
        # interior (rad), exterior (rad+thick), cantos x-, x+
        for f in ((q[0], q[1], w[1], w[0]), (q[2], w[2], w[3], q[3]), (q[0], w[0], w[2], q[2]), (q[1], q[3], w[3], w[1])):
            bm.faces.new([vs[j] for j in f])
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'hr')
    ob.location = loc
    return _setm(ob, m)


# ------------------------------------------------------------------ enchufes e interruptores
def enchufe_doble():
    W, H, D = 0.15, 0.085, 0.05
    p = [box((W, D - 0.01, H), (0, (D - 0.01) / 2, 0), BOXG, 0.01, segs=3),
         box((W - 0.006, 0.012, H - 0.006), (0, D - 0.006, 0), BOXG, 0.006, segs=3),
         cyl(0.013, 0.014, (0, 0.022, H / 2 + 0.005), BOXG, n=14),                    # entrada de tuberia arriba
         cyl(0.009, 0.004, (0, 0.022, H / 2 + 0.013), HOLE, n=12)]
    for sx in (-1, 1):
        x = sx * 0.036
        p.append(cyl(0.025, 0.006, (x, D - 0.0005, 0), SOCKW, (90, 0, 0), 24))        # placa del enchufe
        p.append(cyl(0.019, 0.004, (x, D + 0.0018, 0), SOCKW, (90, 0, 0), 24, bev=0.0015))
        p += holes3(x, D + 0.004, 0)
        p.append(box((0.003, 0.002, 0.003), (x, D + 0.004, -0.013), STEEL, 0.0))     # tornillo de tierra
    # tapas con bisagra arriba, las dos levantadas (asi entran las clavijas)
    th = radians(100)
    for sx in (-1, 1):
        lid = box((0.064, 0.008, 0.07), (0, 0, 0), BOXG, 0.006, segs=2)
        lid.rotation_euler = (th, 0, 0)
        lid.location = (sx * 0.036, D + 0.012 + 0.035 * math.sin(th), 0.035 - 0.035 * math.cos(th))
        p.append(lid)
    for x in (-0.06, 0.06):
        p.append(cyl(0.0035, 0.002, (x, D + 0.0005, 0.03), STEEL, (90, 0, 0), 8))
    prop('enchufe_doble', p)


def enchufe_ind(name, col, rr, pins):
    W, H = 0.085 + rr, 0.1 + rr
    p = [box((W, 0.03, H), (0, 0.015, 0), BOXG, 0.008, segs=2),
         cyl(0.013, 0.014, (0, 0.02, H / 2 + 0.005), BOXG, n=14)]
    # cuerpo cilindrico inclinado 30 grados hacia abajo
    body = cyl(rr, 0.07, (0, 0, 0), col, n=24, bev=0.004)
    body.rotation_euler = (radians(90 + 30), 0, 0)
    body.location = (0, 0.03 + 0.03 * math.cos(radians(30)), -0.012 - 0.03 * math.sin(radians(30)))
    p.append(body)
    # tapa de resorte cerrada sobre la boca, con su bisagra arriba
    tip = Vector((0, 0.03 + 0.065 * math.cos(radians(30)), -0.012 - 0.065 * math.sin(radians(30))))
    capo = cyl(rr + 0.003, 0.012, (0, 0, 0), col, n=24, bev=0.003)
    capo.rotation_euler = (radians(90 + 30), 0, 0)
    capo.location = tip
    p.append(capo)
    p.append(cyl(0.004, rr * 1.4, tip + Vector((0, -0.006, rr + 0.002)), STEELD, (0, 90, 0), 8))
    p.append(box((0.022, 0.008, 0.016), tip + Vector((0, 0.004, -rr - 0.004)), col, 0.003))     # lengueta
    for x in (-W / 2 + 0.01, W / 2 - 0.01):
        for z in (-H / 2 + 0.012, H / 2 - 0.012):
            p.append(cyl(0.003, 0.002, (x, 0.031, z), STEEL, (90, 0, 0), 8))
    prop(name, p)


def centro_enchufes():
    """caja de tomas del taller: automaticos tras una ventana y dos tomas IEC abajo"""
    W, H, D = 0.3, 0.4, 0.13
    p = [box((W, D, H), (0, D / 2, 0), BOXG, 0.012, segs=3),
         box((0.2, 0.006, 0.11), (0, D + 0.001, 0.09), GLASS, 0.004),
         box((0.21, 0.004, 0.12), (0, D - 0.001, 0.09), PCF, 0.003),
         cyl(0.018, 0.02, (0, 0.06, H / 2 + 0.008), BOXG, n=14)]
    for i in range(5):
        x = -0.07 + i * 0.035
        p.append(box((0.017, 0.03, 0.07), (x, D - 0.016, 0.09), PLW, 0.002))
        p.append(box((0.006, 0.012, 0.016), (x, D - 0.0, 0.1), CARBON, 0.001))
    p.append(box((0.12, 0.003, 0.025), (0, D + 0.001, H / 2 - 0.035), PAPER, 0.001))
    for x, col, rr in ((-0.075, IECB, 0.03), (0.07, IECR, 0.038)):
        body = cyl(rr, 0.07, (0, 0, 0), col, n=24, bev=0.004)
        body.rotation_euler = (radians(90 + 30), 0, 0)
        body.location = (x, D + 0.025, -0.1)
        p.append(body)
        tip = Vector((x, D + 0.025 + 0.035 * math.cos(radians(30)), -0.1 - 0.035 * math.sin(radians(30))))
        capo = cyl(rr + 0.003, 0.012, (0, 0, 0), col, n=24, bev=0.003)
        capo.rotation_euler = (radians(90 + 30), 0, 0)
        capo.location = tip
        p.append(capo)
    for x in (-W / 2 + 0.02, W / 2 - 0.02):
        for z in (-H / 2 + 0.02, H / 2 - 0.02):
            p.append(cyl(0.004, 0.003, (x, D + 0.001, z), STEEL, (90, 0, 0), 8))
    prop('centro_enchufes', p)


def interruptor():
    p = [box((0.085, 0.035, 0.085), (0, 0.0175, 0), BOXG, 0.009, segs=3),
         box((0.07, 0.006, 0.07), (0, 0.037, 0), BOXG, 0.006),
         box((0.03, 0.008, 0.046), (0, 0.042, 0), SOCKW, 0.004, rot=(6, 0, 0)),
         cyl(0.012, 0.012, (0, 0.018, 0.048), BOXG, n=14)]
    prop('interruptor', p)


def caja_paso(name, s, d):
    p = [box((s, d - 0.008, s), (0, (d - 0.008) / 2, 0), BOXG, 0.006, segs=2),
         box((s + 0.004, 0.008, s + 0.004), (0, d - 0.004, 0), BOXG, 0.005, segs=2)]
    for x in (-s / 2 + 0.012, s / 2 - 0.012):
        for z in (-s / 2 + 0.012, s / 2 - 0.012):
            p.append(cyl(0.0035, 0.003, (x, d + 0.0005, z), STEEL, (90, 0, 0), 8))
            p.append(box((0.0045, 0.001, 0.0008), (x, d + 0.002, z), HOLE, 0.0))
    for ax in range(4):                                   # troqueles en los cuatro cantos
        a = ax * pi / 2
        p.append(cyl(0.011, 0.002, (math.cos(a) * (s / 2 + 0.0005), (d - 0.008) / 2, math.sin(a) * (s / 2 + 0.0005)), BOXG,
                     (0 if ax % 2 else 0, 90 if ax % 2 == 0 else 0, 0) if ax % 2 == 0 else (0, 0, 0), 14))
    prop(name, p)


def abrazadera_emt():
    """abrazadera de una perforacion para EMT 20 mm (diam. ext. 23,4 mm). Eje del tubo = X, a 11,7 mm del muro"""
    r = 0.0119
    c = 0.0119
    p = [half_ring(r, 0.014, 0.0016, (0, c, 0), ZINC)]
    p[0].rotation_euler = (0, 0, 0)
    p.append(box((0.014, 0.0016, 0.024), (0, 0.0008, -(r + 0.012)), ZINC, 0.001))       # ala con perno
    p.append(box((0.014, 0.0016, 0.006), (0, 0.0008, r + 0.003), ZINC, 0.0005))
    p.append(cyl(0.0055, 0.004, (0, 0.0035, -(r + 0.012)), STEEL, (90, 0, 0), 6))      # cabeza hexagonal
    p.append(cyl(0.007, 0.001, (0, 0.0018, -(r + 0.012)), STEEL, (90, 0, 0), 12))      # golilla
    prop('abrazadera_emt', p)


def copla_emt():
    p = [cyl(0.0137, 0.042, (0, 0, 0), ZINC, (0, 90, 0), 16, bev=0.001)]
    for x in (-0.011, 0.011):
        p.append(box((0.006, 0.006, 0.005), (x, 0, 0.0155), ZINC, 0.001))
        p.append(cyl(0.0035, 0.004, (x, 0, 0.019), STEEL, (0, 0, 0), 8))
    prop('copla_emt', p)


def conector_emt():
    """conector EMT a caja: cuerpo con tornillo y contratuerca hexagonal (eje = +Y, entra a la caja en y=0)"""
    p = [cyl(0.0135, 0.026, (0, 0.016, 0), ZINC, (90, 0, 0), 16),
         cyl(0.017, 0.004, (0, 0.002, 0), ZINC, (90, 0, 0), 6),
         box((0.006, 0.006, 0.005), (0, 0.02, 0.0155), ZINC, 0.001),
         cyl(0.0035, 0.004, (0, 0.02, 0.0195), STEEL, (0, 0, 0), 8)]
    prop('conector_emt', p)


# ------------------------------------------------------------------ computacion
def pc_torre():
    W, D, H = 0.2, 0.44, 0.44
    p = [box((W, D, H - 0.02), (0, 0, 0.012 + (H - 0.02) / 2), PCB, 0.006, segs=2)]
    for x in (-W / 2 + 0.025, W / 2 - 0.025):
        for y in (-D / 2 + 0.04, D / 2 - 0.04):
            p.append(cyl(0.016, 0.012, (x, y, 0.006), RUBBER, n=14, bev=0.003))
    fy = D / 2 + 0.01
    p.append(box((W + 0.004, 0.022, H - 0.016), (0, D / 2 + 0.002, 0.012 + (H - 0.02) / 2), PCF, 0.012, segs=3))
    # frontal ventilado: marco hundido con ranuras horizontales
    p.append(box((0.15, 0.004, 0.27), (0, fy + 0.002, 0.17), HOLE, 0.002))
    slot = box((0.146, 0.006, 0.0045), (0, fy + 0.004, 0.045), PCGRAY, 0.001)
    p.append(array(slot, 26, (0, 0, 0.0098)))
    # panel superior frontal: encendido con anillo LED, reset, USB y audio
    top = 0.405
    p += [cyl(0.0125, 0.006, (0.03, fy + 0.003, top), ALU, (90, 0, 0), 24, bev=0.001),
          torus(0.0135, 0.0012, (0.03, fy + 0.006, top), LEDW, (90, 0, 0), 360, 24),
          cyl(0.004, 0.004, (0.056, fy + 0.003, top), PCGRAY, (90, 0, 0), 10)]
    for k, x in enumerate((-0.06, -0.04)):
        p.append(box((0.0135, 0.004, 0.006), (x, fy + 0.003, top), HOLE, 0.0005))
        p.append(box((0.011, 0.005, 0.0016), (x, fy + 0.003, top + 0.0008), mat('usb_azul', '#24476E', 0.4), 0.0))
    for x in (-0.018, -0.006):
        p.append(cyl(0.0035, 0.004, (x, fy + 0.003, top), HOLE, (90, 0, 0), 10))
    p.append(box((0.16, 0.003, 0.002), (0, fy + 0.002, 0.38), PCGRAY, 0.0))          # linea de la bahia
    p.append(box((0.03, 0.002, 0.008), (0, fy + 0.003, 0.03), ALU, 0.001))           # placa de la marca
    # costado con ventilacion perforada (lado +X)
    for i in range(9):
        for j in range(7):
            p.append(cyl(0.0035, 0.004, (W / 2 + 0.0015, -0.12 + i * 0.022, 0.18 + j * 0.022), HOLE, (0, 90, 0), 8))
    p.append(box((0.002, 0.3, 0.32), (W / 2 + 0.001, -0.02, 0.24), PCGRAY, 0.001))     # tapa lateral (canto)
    # trasera (-Y): fuente abajo, panel de E/S, ventilador y ranuras
    by = -D / 2 - 0.0015
    p.append(box((0.15, 0.003, 0.086), (0, by, 0.07), ALU, 0.001))
    for rr in (0.034, 0.026, 0.018, 0.01):
        p.append(torus(rr, 0.0013, (0.035, by - 0.002, 0.07), STEEL, (90, 0, 0), 360, 20))
    p.append(bar((0.035 - 0.036, by - 0.002, 0.07), (0.035 + 0.036, by - 0.002, 0.07), 0.0012, STEEL, 6))
    p.append(box((0.03, 0.004, 0.024), (-0.045, by - 0.001, 0.08), HOLE, 0.002))       # entrada IEC C14
    p.append(box((0.012, 0.004, 0.018), (-0.045, by - 0.002, 0.05), PCF, 0.001))
    p.append(box((0.008, 0.003, 0.012), (-0.045, by - 0.004, 0.051), LEDR, 0.001))     # interruptor de la fuente
    p.append(box((0.048, 0.003, 0.165), (-0.055, by, 0.33), ALU, 0.001))                # placa de E/S
    for k in range(5):
        p.append(box((0.014, 0.004, 0.006), (-0.065, by - 0.001, 0.38 - k * 0.022), HOLE, 0.0005))
        p.append(box((0.014, 0.004, 0.006), (-0.045, by - 0.001, 0.38 - k * 0.022), HOLE, 0.0005))
    p.append(box((0.017, 0.005, 0.014), (-0.055, by - 0.001, 0.27), HOLE, 0.001))      # RJ45
    for rr in (0.04, 0.03, 0.02, 0.01):
        p.append(torus(rr, 0.0013, (0.045, by - 0.002, 0.33), STEEL, (90, 0, 0), 360, 20))
    for k in range(7):                                                                 # ranuras de expansion
        z = 0.24 - k * 0.0205
        p.append(box((0.12, 0.003, 0.012), (0.01, by, z), ALU, 0.0005))
    for k in range(3):                                                                 # salidas de video
        p.append(box((0.016, 0.004, 0.006), (-0.025 + k * 0.024, by - 0.002, 0.2), HOLE, 0.0005))
    for x in (0.08, 0.08):
        p.append(cyl(0.005, 0.008, (x, by - 0.004, 0.42), STEEL, (90, 0, 0), 10))
    prop('pc_torre', p)


def ups():
    W, D, H = 0.145, 0.36, 0.22
    p = [box((W, D, H - 0.01), (0, 0, 0.01 + (H - 0.01) / 2), PCB, 0.01, segs=3),
         box((W + 0.004, 0.02, H - 0.006), (0, D / 2, 0.01 + (H - 0.01) / 2), PCF, 0.014, segs=3),
         box((0.07, 0.004, 0.035), (0, D / 2 + 0.011, 0.16), SCREEN, 0.002),
         box((0.06, 0.002, 0.004), (0, D / 2 + 0.013, 0.166), LEDW, 0.0),
         cyl(0.01, 0.005, (0, D / 2 + 0.011, 0.105), ALU, (90, 0, 0), 20),
         torus(0.011, 0.001, (0, D / 2 + 0.013, 0.105), LEDW, (90, 0, 0), 360, 20)]
    slot = box((0.1, 0.005, 0.004), (0, D / 2 + 0.01, 0.03), HOLE, 0.001)
    p.append(array(slot, 5, (0, 0, 0.009)))
    for x in (-W / 2 + 0.02, W / 2 - 0.02):
        for y in (-D / 2 + 0.03, D / 2 - 0.03):
            p.append(cyl(0.012, 0.01, (x, y, 0.005), RUBBER, n=12))
    by = -D / 2 - 0.0015
    for k in range(4):                                                                 # salidas C13 atras
        x = -0.035 + (k % 2) * 0.07
        z = 0.15 - (k // 2) * 0.045
        p.append(box((0.03, 0.004, 0.024), (x, by, z), HOLE, 0.002))
    p.append(box((0.03, 0.004, 0.024), (0, by, 0.05), HOLE, 0.002))                    # entrada C14
    p.append(cyl(0.006, 0.01, (0.045, by - 0.003, 0.05), PCF, (90, 0, 0), 10))         # fusible
    p.append(box((0.08, 0.002, 0.03), (0, by - 0.0005, 0.2), PAPER, 0.0005))
    prop('ups', p)


def zapatilla():
    L, Wd, H = 0.34, 0.056, 0.04
    p = [box((L, Wd, H), (0, 0, H / 2), PLW, 0.012, segs=3)]
    for k in range(4):
        x = -L / 2 + 0.07 + k * 0.06
        p.append(cyl(0.02, 0.003, (x, 0, H + 0.0005), PLW, n=24, bev=0.001))
        for j in (-1, 0, 1):
            p.append(cyl(0.0024, 0.002, (x, j * 0.0095, H + 0.0015), HOLE, n=10))
    p.append(box((0.022, 0.03, 0.006), (L / 2 - 0.03, 0, H + 0.002), LEDR, 0.003, rot=(0, 8, 0)))
    p.append(cyl(0.006, 0.02, (-L / 2 - 0.008, 0, 0.018), PCF, (0, 90, 0), 10))       # pasacable
    prop('zapatilla', p)


def clavijas():
    # tipo L: cuerpo blanco, pivote en la cara que toca el enchufe, sobresale hacia +Y; el cable sale abajo
    p = [box((0.036, 0.034, 0.024), (0, 0.017, 0), PLW, 0.008, segs=3),
         cyl(0.0075, 0.016, (0, 0.03, -0.018), PLW, (0, 0, 0), 12, r2=0.0045)]
    prop('clavija_l', p)
    p = [box((0.032, 0.03, 0.024), (0, 0.015, 0), RUBBER, 0.006, segs=2),
         cyl(0.007, 0.02, (0, 0.035, 0), RUBBER, (90, 0, 0), 12, r2=0.004)]
    prop('clavija_c13', p)
    p = [cyl(0.03, 0.06, (0, 0.03, 0), IECB, (90, 0, 0), 24, bev=0.004),
         cyl(0.014, 0.05, (0, 0.08, 0), RUBBER, (90, 0, 0), 14, r2=0.008)]
    for k in range(6):
        a = k * pi / 3
        p.append(box((0.006, 0.05, 0.004), (math.cos(a) * 0.03, 0.03, math.sin(a) * 0.03), IECB, 0.001, rot=(0, -math.degrees(a), 0)))
    prop('clavija_ind', p)


# ------------------------------------------------------------------ luminarias y bandeja (reemplazan)
def luz_lineal():
    """estanca IP65 de 1,27 m: base gris (arriba), difusor opal (abajo), broches y prensaestopa"""
    L = 1.27
    base = box((L, 0.1, 0.045), (0, 0, 0.05), LUMB, 0.016, segs=3)
    dif = cyl(0.05, L - 0.03, (0, 0, 0.03), OPAL, (0, 90, 0), 24)
    dif.scale = (1.0, 1.0, 0.55)
    p = [base, dif]
    for x in (-L / 2 + 0.01, L / 2 - 0.01):
        p.append(box((0.03, 0.104, 0.07), (x, 0, 0.04), LUMB, 0.012, segs=2))         # tapas
    for k in range(6):
        x = -0.5 + k * 0.2
        for sy in (-1, 1):
            p.append(box((0.018, 0.004, 0.035), (x, sy * 0.052, 0.04), STEEL, 0.001))  # broches de acero
    p.append(cyl(0.008, 0.02, (L / 2 - 0.06, 0, 0.08), PCF, n=10))                    # prensaestopa arriba
    for x in (-0.45, 0.45):
        p.append(torus(0.008, 0.0018, (x, 0, 0.082), STEEL, (90, 0, 0), 360, 10))      # ojos de suspension
    prop('luz_lineal', p)


def luz_tortuga():
    """tortuga ovalada de aluminio fundido con vidrio prismatico y rejilla (pivote arriba, cuelga hacia -Z)"""
    p = [box((0.27, 0.15, 0.04), (0, 0, 0.02), CARBON, 0.02, segs=3),
         sphere(0.1, (0, 0, 0.0), LIGHTC, (1.2, 0.62, 0.42), 20, 10)]
    ring = torus(0.105, 0.007, (0, 0, 0.0), CARBON, (0, 0, 0), 360, 24)
    ring.scale = (1.22, 0.64, 1.0)
    p.append(ring)
    for k in range(3):
        x = -0.07 + k * 0.07
        pts = [(x, -0.066, 0.0), (x, -0.05, -0.034), (x, 0.0, -0.046), (x, 0.05, -0.034), (x, 0.066, 0.0)]
        p.append(tube(pts, 0.0045, CARBON, res=6))
    p.append(tube([(-0.12, 0, -0.03), (0, 0, -0.046), (0.12, 0, -0.03)], 0.0045, CARBON, res=6))
    p.append(cyl(0.012, 0.025, (0.11, 0, 0.05), CARBON, n=12))                        # entrada de tuberia
    for x in (-0.1, 0.1):
        p.append(cyl(0.005, 0.004, (x, 0.05, 0.041), STEEL, n=8))
    prop('luz_tortuga', p)


def bandeja(cables=True):
    """escalerilla portacables de 300 mm (1 m): largueros en C de 60 mm, peldanos cada 250 mm. Eje = X; pivote
    en el centro, al nivel del piso de la bandeja. Con cables = version de exhibicion; el juego usa la vacia y
    tiende cables continuos por todo el recorrido (sin cortes entre tramos)."""
    p = []
    for sy in (-1, 1):
        y = sy * 0.155
        p.append(box((1.0, 0.0018, 0.06), (0, y, 0.03), ZINC, 0.0005))
        p.append(box((1.0, 0.016, 0.0018), (0, y - sy * 0.008, 0.0605), ZINC, 0.0005))
        p.append(box((1.0, 0.016, 0.0018), (0, y - sy * 0.008, 0.0), ZINC, 0.0005))
    rung = box((0.04, 0.3, 0.012), (-0.375, 0, 0.006), ZINC, 0.001)
    p.append(array(rung, 4, (0.25, 0, 0)))
    if not cables:
        prop('escalerilla_vacia', p)
        return
    cab = [(-0.1, 0.012, CARBON), (-0.07, 0.011, CARBON), (-0.04, 0.009, mat('cable_gris', '#4A4D4E', 0.6)),
           (-0.018, 0.009, mat('cable_gris', '#4A4D4E', 0.6)), (0.004, 0.006, CARBON), (0.02, 0.007, ALERTA),
           (0.06, 0.013, CARBON)]
    for y, r, m in cab:
        pts = []
        for k in range(6):
            x = -0.5 + k * 0.2
            pts.append((x, y + R.uniform(-0.004, 0.004), 0.012 + r + R.uniform(0.0, 0.004)))
        pts[0] = (-0.5, y, 0.012 + r)
        pts[-1] = (0.5, y, 0.012 + r)
        p.append(tube(pts, r, m, res=8))
    for x in (-0.25, 0.25):
        p.append(torus(0.075, 0.0016, (x, -0.035, 0.03), CARBON, (0, 90, 0), 360, 18))   # amarra
    prop('escalerilla', p)


def colgador():
    """trapecio: dos varillas roscadas de 3/8 con tuerca y golilla sobre un perfil canal 41 x 41 de 0,42 m.
    Las varillas miden 0,5 m (el juego las escala hasta el cielo)."""
    p = []
    for x in (-0.19, 0.19):
        p.append(cyl(0.0048, 0.5, (x, 0, 0.25), STEEL, n=8))
        p.append(cyl(0.009, 0.008, (x, 0, 0.0255), ZINC, n=6))
        p.append(cyl(0.011, 0.0015, (x, 0, 0.021), ZINC, n=12))
    # perfil canal (C) con la ranura hacia abajo
    p.append(box((0.42, 0.041, 0.0025), (0, 0, 0.0195), ZINC, 0.0005))
    for sy in (-1, 1):
        p.append(box((0.42, 0.0025, 0.041), (0, sy * 0.0195, 0.0), ZINC, 0.0005))
        p.append(box((0.42, 0.009, 0.0025), (0, sy * 0.0145, -0.0195), ZINC, 0.0005))
    prop('colgador', p)


def luz_emergencia():
    """equipo autonomo de emergencia de muro: caja con bateria, rejilla, LED rojo de carga, dos focos
    orientables con aro y lente, prensaestopa arriba. Pivote en el muro, frente +Y."""
    W, D, H = 0.3, 0.075, 0.13
    p = [box((W, D, H), (0, D / 2, 0), PLW, 0.012, segs=3),
         box((W - 0.03, 0.004, 0.05), (0, D + 0.001, -0.02), mat('rejilla_em', '#3A3C3D', 0.6), 0.002),
         cyl(0.004, 0.004, (0.11, D + 0.002, 0.04), LEDR, (90, 0, 0), 10),
         box((0.07, 0.003, 0.018), (-0.07, D + 0.001, 0.04), PAPER, 0.001),
         cyl(0.011, 0.018, (0.1, 0.035, H / 2 + 0.008), PCF, n=12)]
    for sx in (-1, 1):
        x = sx * 0.085
        p.append(box((0.03, 0.03, 0.035), (x, D + 0.012, H / 2 - 0.02), PLW, 0.006))      # rotula
        head = cyl(0.036, 0.065, (0, 0, 0), PLW, n=24, bev=0.006)
        head.rotation_euler = (radians(90 - 25), 0, radians(-sx * 15))
        head.location = (x, D + 0.05, H / 2 + 0.005)
        p.append(head)
        lens = cyl(0.029, 0.006, (0, 0, 0), mat('lente_em', '#DDE6EE', 0.15, 0.0, 0.6), n=24)
        lens.rotation_euler = (radians(90 - 25), 0, radians(-sx * 15))
        dv = Vector((math.sin(radians(-sx * 15)) * -1, math.cos(radians(25)), -math.sin(radians(25))))
        lens.location = Vector((x, D + 0.05, H / 2 + 0.005)) + dv.normalized() * 0.032
        p.append(lens)
    prop('luz_emergencia', p)


luz_emergencia()
enchufe_doble()
enchufe_ind('enchufe_ind_azul', IECB, 0.03, 3)
enchufe_ind('enchufe_ind_rojo', IECR, 0.038, 5)
centro_enchufes()
interruptor()
caja_paso('caja_paso', 0.1, 0.06)
caja_paso('caja_paso_grande', 0.2, 0.09)
abrazadera_emt()
copla_emt()
conector_emt()
pc_torre()
ups()
zapatilla()
clavijas()
luz_lineal()
luz_tortuga()
bandeja()
bandeja(False)
colgador()

cols = 6
for i, ob in enumerate(PROPS):
    ob.location = ((i % cols) * 1.6, -(i // cols) * 1.6, 0)
out = os.path.join(ROOT, 'godot', 'models', 'props_r06.glb')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False, export_apply=True,
                          export_materials='EXPORT', export_yup=True)
print('EXPORTADO', out, len(PROPS), 'piezas')
dg = bpy.context.evaluated_depsgraph_get()
tot = 0
for ob in PROPS:
    me = ob.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    n = len(me.loop_triangles)
    for ch in ob.children:
        m2 = ch.evaluated_get(dg).to_mesh()
        m2.calc_loop_triangles()
        n += len(m2.loop_triangles)
    print('TRIS', ob.name, n)
    tot += n

if '--tiles' in ARGS:
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE_NEXT'
    scene.render.resolution_x = 600
    scene.render.resolution_y = 600
    world = bpy.data.worlds.new('w') if scene.world is None else scene.world
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes['Background'].inputs[0].default_value = (0.25, 0.25, 0.27, 1)
    world.node_tree.nodes['Background'].inputs[1].default_value = 1.2
    sun = bpy.data.lights.new('sun', 'SUN')
    sun.energy = 3.5
    so = bpy.data.objects.new('sun', sun)
    so.rotation_euler = (0.8, 0.3, 0.6)
    COLL.objects.link(so)
    cd = bpy.data.cameras.new('Cam')
    cd.lens = 50
    cam = bpy.data.objects.new('Cam', cd)
    COLL.objects.link(cam)
    scene.camera = cam
    tdir = os.path.join(ROOT, 'renders', 'props_r06')
    os.makedirs(tdir, exist_ok=True)
    only = [a[5:] for a in ARGS if a.startswith('solo=')]
    for ob in PROPS:
        for o2 in PROPS:
            o2.hide_render = o2 is not ob and o2.parent is not ob
            for ch in o2.children:
                ch.hide_render = o2.hide_render
        if only and ob.name[2:] not in only:
            continue
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        ctr = (lo + hi) / 2
        rad = (hi - lo).length / 2
        d = Vector((0.6, 1.0, 0.5)).normalized() * rad * 2.6
        if ob.name[2:] in ('pc_torre', 'ups'):
            d = Vector((0.7, -1.0, 0.5)).normalized() * rad * 2.6
        if ob.name[2:] in ('luz_lineal', 'luz_tortuga'):
            d = Vector((0.5, 0.8, -0.6)).normalized() * rad * 2.6
        cam.location = ctr + d
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        cd.clip_start = rad * 0.02
        cd.clip_end = rad * 30
        scene.render.filepath = os.path.join(tdir, ob.name[2:] + '.png')
        bpy.ops.render.render(write_still=True)
    print('TILES', tdir)
