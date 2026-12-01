"""REVISION 25-11-2026 (15 puntos del usuario + muebles que se abren): godot/models/props_r05.glb.

Lo que va aqui reemplaza por nombre a lo de props.glb / props_r04.glb (props.gd carga esta biblioteca al final):
- gn_perno: perno de anclaje real (planchuela cuadrada de 150 x 150 x 6 mm abovedada en prensa, golilla
  semiesferica, tuerca hexagonal M20 y la punta de la barra helicoidal con su hilo), antes un cubo.
- consola: el teclado queda a la izquierda y el mouse a la derecha de quien se sienta (estaban al reves).
- meson: muebles bajos huecos con cuatro puertas que se abren (puerta_0..3) y repisa interior.
- panel_herramientas: tablero perforado sin las herramientas de cajitas (las cuelga el juego con modelos
  escaneados de Poly Haven).
- comida del inventario y de los muebles: barra de cereal, duraznos en conserva, jugo en caja, lata de
  bebida, galletas de agua, chocolate, mani, pan con queso (envoltorios con sello dentado, latas torneadas
  con pestana y doble cierre, caja Tetra con orejas dobladas y bombilla).
- muestras de mineral: cuarzo en drusa, pirita cubica, calcopirita y bornita masivas, bandeja de testigos de
  sondaje NQ, bolsa de muestra de tocuyo, etiquetas de muestra y martillo de geologo.
Referencias consultadas: planchuelas DSI/Minova 150x150 domed plate, latas 300x407 de conserva, latas
de aluminio 202/211 de 350 ml, Tetra Brik 200 ml Slim, bandejas de testigos NQ de 5 canales.

Uso: blender -b -P tools/build_props_r05.py [-- --tiles [solo=nombre]]
"""
import os, sys, random
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_src = open(os.path.join(ROOT, 'tools', 'build_props.py'), encoding='utf-8').read()
exec(_src[:_src.index('# ------------------------------------------------------------------ SALA A')])
for _fn in ('def print_quad(', 'def print_arc(', 'def LBL(', 'def soft_box(', 'def _lathe_g(', 'def loft_round('):
    _a = _src.index(_fn)
    _b = _src.index(chr(10) + 'def ', _a + 5)
    exec(_src[_a:_b])
import json
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
R = random.Random(2511)
_UV5 = json.load(open(os.path.join(ROOT, 'godot', 'textures', 'env', 'labels_r05.json')))


def LBL5(name):
    uv = _UV5[name]
    return (uv[0], 1 - uv[3], uv[2], 1 - uv[1])


L5 = mat('labels_r05', '#FFFFFF', 0.5)


def bar(a, b, r, m, n=10):
    a = Vector(a)
    b = Vector(b)
    d = b - a
    ob = cyl(r, d.length, (0, 0, 0), m, (0, 0, 0), n)
    ob.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    ob.location = (a + b) / 2
    return ob


def lathe(profile, m, n=40, thick=0.0006):
    ob = _lathe_g(profile, m, n)
    ob.modifiers['Solid'].thickness = thick
    return ob


def displaced(ob, strength, scale, seed=0, kind='CLOUDS'):
    md = ob.modifiers.new('Displace', 'DISPLACE')
    tx = bpy.data.textures.new('d%d' % seed, kind)
    if kind == 'CLOUDS':
        tx.noise_scale = scale
        tx.noise_depth = 3
    else:
        tx.noise_scale = scale
    md.texture = tx
    md.strength = strength
    md.texture_coords = 'OBJECT'
    return ob


def crimp(w, depth, thick, loc, m, axis='x', teeth=None):
    """Sello dentado de un envoltorio flow-pack: aleta plana de ancho w (a lo largo del otro eje), que sale
    'depth' del cuerpo, con dientes en el borde exterior (el corte en zigzag de la maquina)."""
    me = bpy.data.meshes.new('crimp')
    bm = bmesh.new()
    n = teeth or max(6, int(w / 0.004))
    outline = [(0.0, -w / 2), (0.0, w / 2)]
    for k in range(n * 2 + 1):
        t = w / 2 - w * k / (n * 2)
        outline.append((depth - (0.0 if k % 2 == 0 else 0.0022), t))
    vs = []
    for u, v in outline:
        if axis == 'x':
            vs.append(bm.verts.new((u, v, 0)))
        else:
            vs.append(bm.verts.new((v, u, 0)))
    f = bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=[f])
    bm.to_mesh(me)
    bm.free()
    ob = _link(me, 'crimp')
    md = ob.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = thick
    md.offset = 0
    ob.location = loc
    return _setm(ob, m)


# ------------------------------------------------------------------ perno de anclaje
def perno():
    """Planchuela 150 x 150 x 6 mm con la boveda prensada al centro (18 mm), golilla semiesferica, tuerca
    hexagonal y la punta de la barra helicoidal con su hilo, oxidada. La espalda apoya en y = 0."""
    PL = mat('perno_placa', '#6E6A64', 0.6, 0.75)
    me = bpy.data.meshes.new('plate')
    bm = bmesh.new()
    N = 8
    S = 0.15
    grid = {}
    for i in range(N + 1):
        for j in range(N + 1):
            x = -S / 2 + S * i / N
            z = -S / 2 + S * j / N
            r = math.hypot(x, z)
            dome = 0.018 * max(0.0, 1.0 - (r / 0.062) ** 2) ** 1.6
            # esquinas que no asientan del todo en el shotcrete (la plancha se deforma al apretar)
            warp = 0.0025 * (abs(x) / (S / 2)) ** 3 * (abs(z) / (S / 2)) ** 3 * (1 if (x > 0) == (z > 0) else 0.4)
            grid[(i, j)] = bm.verts.new((x, -dome - warp, z))
    for i in range(N):
        for j in range(N):
            bm.faces.new((grid[(i, j)], grid[(i + 1, j)], grid[(i + 1, j + 1)], grid[(i, j + 1)]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    pl = _link(me, 'plate')
    for poly in pl.data.polygons:
        poly.use_smooth = True
    md = pl.modifiers.new('Solid', 'SOLIDIFY')
    md.thickness = 0.006
    md.offset = 1
    _setm(pl, PL)
    _bevel(pl, 0.0015, 1, 30)
    yd = -0.018 - 0.006
    p = [pl,
         sphere(0.024, (0, yd, 0), PL, (1, 0.55, 1), 12, 5),                 # golilla semiesferica
         cyl(0.0175, 0.016, (0, yd - 0.018, 0), STEELD, (90, 0, 0), 6, 0.0015),
         cyl(0.019, 0.003, (0, yd - 0.0095, 0), STEELD, (90, 0, 0), 12)]      # golilla plana
    tip0 = yd - 0.026
    p.append(cyl(0.0105, 0.05, (0, tip0 - 0.025, 0), OXIDO, (90, 0, 0), 8))
    for k in range(6):                                                         # hilo de la barra helicoidal
        p.append(torus(0.0103, 0.0016, (0, tip0 - 0.006 - k * 0.0075, 0), OXIDO, (90, 0, 0), 360, 8))
    prop('gn_perno', p)


# ------------------------------------------------------------------ consola: teclado a la izquierda, mouse a la derecha
def consola():
    a = _src.index('def console_desk(')
    b = _src.index(chr(10) + 'def ', a + 5)
    s = _src[a:b]
    for old, new in (('(-0.3, 0.2, H + 0.011)', '(0.08, 0.2, H + 0.011)'), ('(-0.3 - (n - 1) * 0.0145', '(0.08 - (n - 1) * 0.0145'),
                     ('(-0.3, 0.138, H + 0.026)', '(0.08, 0.138, H + 0.026)'), ('(-0.43, 0.27, H + 0.023)', '(-0.05, 0.27, H + 0.023)'),
                     ('tube([(-0.3, 0.125, H + 0.011), (-0.3, 0.04, H + 0.005), (-0.6, -0.2, H + 0.003)',
                      'tube([(0.08, 0.125, H + 0.011), (0.08, 0.04, H + 0.005), (-0.45, -0.2, H + 0.003)'),
                     ('(0.06, 0.2, H + 0.0015)', '(-0.3, 0.2, H + 0.0015)'), ('(0.06, 0.2, H + 0.012)', '(-0.3, 0.2, H + 0.012)'),
                     ('(0.06, 0.225, H + 0.03)', '(-0.3, 0.225, H + 0.03)')):
        assert old in s, old
        s = s.replace(old, new)
    # cable del mouse al pasacables
    s = s.replace("box((0.002, 0.03, 0.002), (-0.3, 0.225, H + 0.03), STEELD, 0.0)]",
                  "box((0.002, 0.03, 0.002), (-0.3, 0.225, H + 0.03), STEELD, 0.0),\n          tube([(-0.3, 0.255, H + 0.006), (-0.32, 0.3, H + 0.003), (-0.5, 0.1, H + 0.003), (-0.75, -D / 2 + 0.08, H + 0.003)], 0.002, RUBBER)]")
    exec(s, globals())
    console_desk()


# ------------------------------------------------------------------ meson con muebles que se abren
def meson():
    L, D, H = 2.4, 0.6, 0.9
    t = 0.018
    y0, y1 = -D / 2, D / 2 - 0.05                # cuerpo
    BODY = PLW
    p = [box((L, t, H - 0.1), (0, y0 + t / 2, 0.1 + (H - 0.1) / 2), BODY, 0.003),          # fondo
         box((L, y1 - y0, t), (0, (y0 + y1) / 2, 0.1 + t / 2), BODY, 0.003),                # piso del mueble
         box((L, D - 0.12, 0.1), (0, -0.06, 0.05), CARBON, 0.003),                          # zocalo
         box((L + 0.02, D + 0.02, 0.035), (0, 0, H - 0.017), STEEL, 0.006)]                 # cubierta inox
    top = box((L, y1 - y0, t), (0, (y0 + y1) / 2, H - 0.035 - t / 2), BODY, 0.003)
    p.append(top)
    # bajo el lavaplatos (x 0..1,2) va un mueble doble sin division ni repisa: por ahi baja el sifon
    for x in (-L / 2 + t / 2, -0.6, 0.0, L / 2 - t / 2):
        p.append(box((t, y1 - y0, H - 0.135), (x, (y0 + y1) / 2, 0.1 + (H - 0.135) / 2), BODY, 0.003))
    for x in (-0.9, -0.3):                                                                  # repisas
        p.append(box((0.58, y1 - y0 - 0.04, 0.014), (x, (y0 + y1) / 2 - 0.01, 0.46), BODY, 0.002))
    sink_x, sink_y = 0.6, 0.04
    BW, BD, BH = 0.48, 0.36, 0.2
    for part in (top, p[3]):
        boolean_cut(part, box((BW + 0.02, BD + 0.02, 0.5), (sink_x, sink_y, H), STEEL, 0))
    p.append(shell((BW, BD, BH), (sink_x, sink_y, H - BH / 2 + 0.004), STEEL, 0.004, 0.025))
    rim = 0.035                                   # batea de sobreponer: reborde que tapa el corte (18-11)
    for yy in (sink_y - BD / 2 - rim / 2 + 0.008, sink_y + BD / 2 + rim / 2 - 0.008):
        p.append(box((BW + 2 * rim, rim, 0.005), (sink_x, yy, H + 0.0025), STEEL, 0.0015))
    for xx in (sink_x - BW / 2 - rim / 2 + 0.008, sink_x + BW / 2 + rim / 2 - 0.008):
        p.append(box((rim, BD + 2 * rim - 0.016, 0.005), (xx, sink_y, H + 0.0025), STEEL, 0.0015))
    p.append(cyl(0.035, 0.004, (sink_x, sink_y, H - BH + 0.006), STEELD, n=16))
    p.append(cyl(0.02, 0.005, (sink_x, sink_y, H - BH + 0.007), CARBON, n=12))
    # sifon y desague bajo el lavaplatos (se ve al abrir la puerta)
    p.append(tube([(sink_x, sink_y, H - BH), (sink_x, sink_y, 0.45), (sink_x, sink_y - 0.05, 0.4), (sink_x, -0.2, 0.42), (sink_x, y0 + 0.02, 0.42)], 0.019, PLW))
    fy = sink_y - BD / 2 - 0.05
    p.append(tube([(sink_x, fy, H), (sink_x, fy, H + 0.3), (sink_x, fy + 0.1, H + 0.33), (sink_x, fy + 0.17, H + 0.24)], 0.012, STEEL))
    p.append(cyl(0.025, 0.04, (sink_x, fy, H + 0.02), STEEL, n=12))
    p.append(cyl(0.012, 0.05, (sink_x + 0.08, fy, H + 0.03), STEEL, (0, 0, 0), 8))
    kids = []
    for i in range(4):
        x = -L / 2 + 0.3 + i * 0.6
        hx = x - 0.29 if i % 2 == 0 else x + 0.29              # bisagras a los costados de cada par
        dy = y1 + 0.011
        dp = [box((0.58, 0.02, 0.72), (x, dy, 0.48), PLW, 0.006),
              box((0.14, 0.03, 0.016), (x + (0.2 if i % 2 == 0 else -0.2), dy + 0.02, 0.78), STEELD, 0.006)]
        for zz in (0.2, 0.76):
            dp.append(cyl(0.006, 0.05, (hx + (0.004 if i % 2 == 0 else -0.004), dy - 0.006, zz), STEEL, n=8))
        kids.append(('puerta_%d' % i, dp, (hx, dy, 0)))
    prop('meson', p, kids)


# ------------------------------------------------------------------ panel perforado vacio
def panel():
    p = [box((1.5, 0.02, 0.8), (0, 0, 0.4), KRAFT, 0.004)]
    hole = cyl(0.005, 0.03, (-0.7, 0.0, 0.04), CARBON, (90, 0, 0), 6)
    array(hole, 28, (0.052, 0, 0))
    apply_mods(hole)
    array(hole, 15, (0, 0.052, 0))
    p.append(hole)
    for x in (-0.76, 0.76):                                   # canto de perfil de aluminio
        p.append(box((0.02, 0.03, 0.82), (x, 0.005, 0.4), STEEL, 0.003))
    for z in (-0.005, 0.805):
        p.append(box((1.54, 0.03, 0.02), (0, 0.005, z), STEEL, 0.003))
    prop('panel_herramientas', p)


# ------------------------------------------------------------------ comida
# ------------------------------------------------------------------ (25-11 c) envoltorios de una pieza
L5F = mat('labels_r05_film', '#FFFFFF', 0.32, 0.35)       # plastico metalizado impreso
L5C = mat('labels_r05_carton', '#FFFFFF', 0.6)            # carton de la caja de jugo y papel del chocolate


def pinch(ob, axis, center, half, taper, thin, keep=0.1):
    """Aplasta el cuerpo hacia las puntas a lo largo de 'axis' (el paquete se cierra en el sello, como un
    flow-pack real) reduciendo el eje 'thin' hasta 'keep' de su grosor."""
    apply_mods(ob)
    for v in ob.data.vertices:
        t = (abs(v.co[axis] - center) - (half - taper)) / taper
        if t > 0:
            f = 1.0 - (1.0 - keep) * min(1.0, t) ** 1.2
            v.co[thin] *= f
    return ob


def wrap_uv(ob, specs, side, m):
    """La etiqueta ES la superficie del paquete (antes era una lamina impresa flotando encima): cada cara
    toma su UV por proyeccion plana segun hacia donde mira. specs = [(normal, celda, eje_u, eje_v, invertir_u)];
    las caras que no calzan con ninguna (cantos) toman un punto de color de fondo: side = (celda, u, v)."""
    apply_mods(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uvl = bm.loops.layers.uv.verify()
    vs = [v.co for v in bm.verts]
    lo = [min(c[i] for c in vs) for i in range(3)]
    hi = [max(c[i] for c in vs) for i in range(3)]
    su0, sv0, su1, sv1 = LBL5(side[0])
    side_uv = (su0 + (su1 - su0) * side[1], sv1 - (sv1 - sv0) * side[2])
    for f in bm.faces:
        pick = None
        for sp in specs:
            if f.normal.dot(Vector(sp[0])) > 0.45:
                pick = sp
                break
        for lp in f.loops:
            if pick is None:
                lp[uvl].uv = side_uv
                continue
            u0, v0, u1, v1 = LBL5(pick[1])
            a, b = pick[2], pick[3]
            tu = (lp.vert.co[a] - lo[a]) / max(1e-6, hi[a] - lo[a])
            tv = (lp.vert.co[b] - lo[b]) / max(1e-6, hi[b] - lo[b])
            if pick[4]:
                tu = 1.0 - tu
            lp[uvl].uv = (u0 + (u1 - u0) * (0.015 + 0.97 * tu), v0 + (v1 - v0) * (0.015 + 0.97 * tv))
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.clear()
    ob.data.materials.append(m)
    return ob


def comida():
    # barra de cereal: flow-pack metalizado de una pieza (la impresion es la superficie) que se aplasta hacia
    # los sellos dentados de las puntas; aleta de cierre doblada en el dorso
    WRAP = mat('envase_barra', '#1A2844', 0.3, 0.5)
    body = soft_box((0.112, 0.034, 0.015), (0, 0, 0), WRAP, 0.006, 2)
    pinch(body, 0, 0.0, 0.056, 0.016, 2, 0.08)
    wrap_uv(body, [((0, 0, 1), 'barra_frente', 0, 1, False), ((0, 0, -1), 'barra_dorso', 0, 1, True)], ('barra_frente', 0.02, 0.5), L5F)
    b = [body, box((0.1, 0.006, 0.0012), (0, 0.004, -0.0074), WRAP, 0.0005)]            # aleta del dorso, doblada
    for sx in (-1, 1):
        c = crimp(0.034, 0.012, 0.0012, (sx * 0.053, 0, 0), WRAP, 'x')
        if sx < 0:
            c.rotation_euler = (0, 0, math.pi)
        b.append(c)
    prop('it_barra', b)

    # duraznos en conserva 590 g: lata de hojalata torneada (doble cierre, nervios de refuerzo), etiqueta
    # envolvente y tapa abre-facil con argolla
    TIN = mat('hojalata', '#B9BCBE', 0.3, 0.95)
    rr = 0.0375
    prof = [(0.0, 0.003), (0.031, 0.0025), (0.034, 0.001), (rr + 0.001, 0.0), (rr + 0.0012, 0.004), (rr, 0.0075),
            (rr - 0.0008, 0.010), (rr, 0.012)]
    for z in (0.016, 0.098):
        prof += [(rr, z - 0.002), (rr - 0.0009, z), (rr, z + 0.002)]
    prof += [(rr, 0.103), (rr + 0.0012, 0.106), (rr + 0.0013, 0.1095), (rr - 0.0005, 0.110), (rr - 0.0022, 0.107), (0.0, 0.1065)]
    can = lathe(prof, TIN, 48)
    du = [can, print_arc(rr + 0.0004, 0, 360, 0.019, 0.095, L5, LBL5('duraznos'), 40),
          torus(0.012, 0.0018, (0.016, 0, 0.1078), TIN, (0, 0, 0), 360, 16),        # argolla
          box((0.016, 0.008, 0.0012), (0.006, 0, 0.1075), TIN, 0.0004),
          cyl(0.0035, 0.0015, (0.0, 0, 0.1072), TIN, n=10),
          torus(0.028, 0.0006, (0, 0, 0.107), TIN, (0, 0, 0), 360, 32)]             # linea de corte de la tapa
    for ob in du:                       # (25-11 b) reemplazada por la lata escaneada (comida_escaneada)
        bpy.data.objects.remove(ob)

    # lata de bebida 350 ml (aluminio): fondo abovedado, cuello y pestana
    ALU = mat('aluminio_lata', '#C9CCCF', 0.22, 1.0)
    r2 = 0.033
    prof = [(0.0, 0.009), (0.017, 0.006), (0.024, 0.0), (0.028, 0.0005), (0.0315, 0.004), (r2, 0.011),
            (r2, 0.103), (0.031, 0.109), (0.028, 0.115), (0.0268, 0.1195), (0.027, 0.1222), (0.0262, 0.1228),
            (0.0252, 0.121), (0.0252, 0.1185), (0.0, 0.1180)]
    bb = [lathe(prof, ALU, 48), print_arc(r2 + 0.0003, 0, 360, 0.013, 0.102, L5, LBL5('bebida'), 40),
          box((0.019, 0.011, 0.0012), (0.006, 0, 0.1192), ALU, 0.0004),               # anilla
          cyl(0.0022, 0.0014, (0.0, 0, 0.119), ALU, n=8),
          box((0.012, 0.009, 0.0004), (-0.011, 0, 0.1183), mat('lata_boca', '#7E8184', 0.4, 1.0), 0.0015)]
    prop('it_bebida', bb)

    # jugo en caja 200 ml (Tetra Brik Slim): orejas dobladas, aleta superior, bombilla en su envoltorio
    BRIK = mat('carton_brik', '#F2EEE4', 0.5)
    W, D, Hh = 0.054, 0.034, 0.1
    caja = box((W, D, Hh), (0, 0, 0), BRIK, 0.0025)
    wrap_uv(caja, [((0, -1, 0), 'jugo_frente', 0, 2, False), ((0, 1, 0), 'jugo_frente', 0, 2, True),
                   ((1, 0, 0), 'jugo_lado', 1, 2, False), ((-1, 0, 0), 'jugo_lado', 1, 2, True)], ('jugo_frente', 0.5, 0.75), L5C)
    caja.location = (0, 0, Hh / 2)
    jj = [caja,
          box((W, 0.0016, 0.006), (0, 0, Hh + 0.0028), BRIK, 0.0005),                  # aleta de sellado arriba
          cyl(0.0045, 0.0006, (0.012, 0, Hh + 0.0003), mat('foil', '#B8BBBE', 0.3, 1.0), n=14)]      # agujero de la bombilla
    for sx in (-1, 1):                                                                 # orejas dobladas a los lados
        me = bpy.data.meshes.new('ear')
        bm = bmesh.new()
        x = sx * (W / 2 + 0.0002)
        vs = [bm.verts.new((x, -D / 2, Hh - 0.001)), bm.verts.new((x, D / 2, Hh - 0.001)), bm.verts.new((x, 0, Hh - D / 2 - 0.002))]
        bm.faces.new(vs)
        bm.to_mesh(me)
        bm.free()
        e = _link(me, 'ear')
        md = e.modifiers.new('Solid', 'SOLIDIFY')
        md.thickness = 0.0012
        md.offset = 0.0
        e.location = (sx * 0.0006, 0, 0)                 # la oreja apoya en el costado, sin rendija
        jj.append(_setm(e, BRIK))
    FILM = mat('film', '#E8EEF2', 0.08, 0.0, 0.0, 0.35)
    st = bar((-0.016, D / 2 + 0.0035, 0.012), (0.016, D / 2 + 0.0035, 0.088), 0.0034, FILM, 10)
    jj += [st, bar((-0.015, D / 2 + 0.0035, 0.014), (0.015, D / 2 + 0.0035, 0.086), 0.0024, mat('bombilla', '#D8D2C4', 0.4), 8)]
    prop('it_jugo', jj)

    # galletas de agua: paquete flow-pack con sellos dentados a los costados
    GW = mat('envase_galletas', '#1E3462', 0.35, 0.3)
    gb = soft_box((0.13, 0.062, 0.046), (0, 0, 0), GW, 0.012, 2)
    pinch(gb, 0, 0.0, 0.065, 0.016, 1, 0.08)
    wrap_uv(gb, [((0, 0, 1), 'galletas', 0, 1, False), ((0, -1, 0), 'galletas', 0, 2, False), ((0, 1, 0), 'galletas', 0, 2, True),
                 ((0, 0, -1), 'galletas', 0, 1, True)], ('galletas', 0.5, 0.04), L5F)
    gb.location = (0, 0, 0.023)
    g = [gb]
    for sx in (-1, 1):
        c = crimp(0.046, 0.011, 0.0012, (sx * 0.062, 0, 0.023), GW, 'x')
        c.rotation_euler = (math.radians(90), 0, 0 if sx > 0 else math.pi)
        g.append(c)
    prop('it_galletas', g)

    # chocolate 100 g: papel impreso con la punta del aluminio asomando
    FOIL = mat('foil', '#B8BBBE', 0.3, 1.0)
    cb = box((0.152, 0.074, 0.011), (0, 0, 0), mat('papel_choco', '#4A1A18', 0.6), 0.0012)
    wrap_uv(cb, [((0, 0, 1), 'chocolate', 0, 1, False), ((0, 0, -1), 'chocolate', 0, 1, True)], ('chocolate', 0.5, 0.3), L5C)
    cb.location = (0, 0, 0.0055)
    ch = [cb, box((0.008, 0.0735, 0.0108), (-0.0725, 0, 0.0055), FOIL, 0.0015)]          # aluminio que asoma, pegado al papel
    prop('it_chocolate', ch)

    # mani: bolsita metalizada inflada con sellos arriba y abajo
    MW = mat('envase_mani', '#9A1C1E', 0.3, 0.4)
    mb_ = soft_box((0.075, 0.022, 0.1), (0, 0, 0), MW, 0.01, 2)
    pinch(mb_, 2, 0.0, 0.05, 0.014, 1, 0.08)
    wrap_uv(mb_, [((0, -1, 0), 'mani', 0, 2, False), ((0, 1, 0), 'mani', 0, 2, True)], ('mani', 0.03, 0.5), L5F)
    mb_.location = (0, 0, 0.05)
    mm = [mb_]
    for sz in (0.0, 0.1):
        c = crimp(0.072, 0.01, 0.0012, (0, 0, 0.002 if sz < 0.05 else 0.098), MW, 'x')
        c.rotation_euler = (0, math.radians(-90 if sz > 0 else 90), math.radians(90))
        mm.append(c)
    prop('it_mani', mm)

    # pan con queso: marraqueta (cuatro lobulos de metaball con la greña al medio), queso que asoma,
    # envuelto en film con la etiqueta del casino
    CRUST = mat('pan_corteza', '#B8834C', 0.75)
    lobes = []
    for k, (x, y) in enumerate(((-0.03, -0.02), (0.03, -0.02), (-0.03, 0.02), (0.03, 0.02))):
        lb = unscale(sphere(0.036, (x, y, 0.024), CRUST, (1.05, 0.62, 0.62), 20, 12))
        displaced(lb, 0.003, 0.01, 20 + k)
        for poly in lb.data.polygons:
            poly.use_smooth = True
        lobes.append(lb)
    bread = lobes[0]
    pn = lobes + [ box((0.13, 0.085, 0.004), (0, 0, 0.026), mat('queso', '#E6C46A', 0.55), 0.002),
          soft_box((0.15, 0.1, 0.058), (0, 0, 0.029), FILM, 0.02, 2),
          print_quad(0.06, 0.03, (0.02, 0, 0.0592), '+z', L5, LBL5('pan'))]
    for ob in pn:                       # (25-11 b) reemplazado por el pan escaneado
        bpy.data.objects.remove(ob)


# ------------------------------------------------------------------ muestras de mineral
def unscale(ob):
    from mathutils import Matrix
    sx, sy, sz = ob.scale
    ob.data.transform(Matrix.Diagonal((sx, sy, sz, 1.0)))
    ob.scale = (1, 1, 1)
    return ob


def matrix_rock(size, seed, m):
    ob = unscale(sphere(1.0, (0, 0, 0), m, (size[0] / 2, size[1] / 2, size[2] / 2), 28, 16))
    displaced(ob, min(size) * 0.34, min(size) * 0.7, seed)
    md = ob.modifiers.new('Displace2', 'DISPLACE')
    tx = bpy.data.textures.new('v%d' % seed, 'VORONOI')
    tx.noise_scale = min(size) * 0.35
    md.texture = tx
    md.strength = min(size) * 0.12
    md.texture_coords = 'OBJECT'
    dc = ob.modifiers.new('Frac', 'DECIMATE')
    dc.ratio = 0.22
    for poly in ob.data.polygons:
        poly.use_smooth = False
    return ob


def crystal(base, direction, length, r, m, tip=0.35):
    """Cristal de cuarzo: prisma hexagonal con la punta piramidal (romboedros), apuntando en 'direction'."""
    d = Vector(direction).normalized()
    body = cyl(r, length * (1 - tip), (0, 0, 0), m, (0, 0, 0), 6)
    pyr = cyl(r, length * tip, (0, 0, 0), m, (0, 0, 0), 6, r2=0.0002)
    rot = d.to_track_quat('Z', 'Y').to_euler()
    for ob, off in ((body, length * (1 - tip) / 2), (pyr, length * (1 - tip) + length * tip / 2)):
        ob.rotation_euler = rot
        ob.location = Vector(base) + d * off
    return [body, pyr]


PH = os.path.join(ROOT, 'godot', 'models', 'polyhaven')


def ph_rock(pid, length, tris=3000):
    """Roca escaneada de Poly Haven (CC0) reducida a 'tris' triangulos y escalada para que su lado mas largo
    mida 'length'. Queda apoyada en z = 0 y centrada en x/y. Conserva su material y texturas escaneadas."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(PH, pid, pid + '_1k.gltf'))
    obs = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    for o in [o for o in bpy.data.objects if o not in before and o.type != 'MESH']:
        bpy.data.objects.remove(o)
    for o in obs:
        o.parent = None
        if o.name not in COLL.objects:
            for c in list(o.users_collection):
                c.objects.unlink(o)
            COLL.objects.link(o)
    bpy.context.view_layer.update()
    for o in obs:
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
    ob = obs[0]
    if len(obs) > 1:
        bpy.ops.object.select_all(action='DESELECT')
        for o in obs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.join()
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if n > tris:
        md = ob.modifiers.new('Dec', 'DECIMATE')
        md.ratio = tris / n
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=md.name)
    vs = [v.co for v in ob.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    k = length / max(hi - lo)
    c = (lo + hi) / 2
    ob.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(Vector((-c.x, -c.y, -lo.z))))
    for poly in ob.data.polygons:
        poly.use_smooth = True
    return ob


def surface_z(ob, x, y):
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromPolygons([v.co.copy() for v in ob.data.vertices], [list(p.vertices) for p in ob.data.polygons])
    hit = bvh.ray_cast(Vector((x, y, 1.0)), Vector((0, 0, -1)))
    if hit[0] is None:
        return None, None
    return hit[0].z, hit[1]


def minerales():
    QZ = mat('cuarzo', '#E9EEF1', 0.06, 0.0, 0.0, 0.62)
    # drusa de cuarzo: cristales hexagonales que salen de la cara de arriba de una andesita escaneada
    m = ph_rock('moon_rock_03', 0.12)
    p = [m]
    k = 0
    while k < 16:
        x, y = R.uniform(-0.035, 0.035), R.uniform(-0.022, 0.022)
        z, nrm = surface_z(m, x, y)
        if z is None or nrm.z < 0.5:
            continue
        dirv = (nrm + Vector((R.uniform(-0.3, 0.3), R.uniform(-0.3, 0.3), 0.6))).normalized()
        p += crystal((x, y, z - 0.004), dirv, R.uniform(0.018, 0.045), R.uniform(0.003, 0.0075), QZ)
        k += 1
    prop('min_cuarzo', p)
    # pirita: cubos de bronce palido encajados en la roca (medio enterrados, como salen al partirla)
    PY = mat('pirita', '#B9A15E', 0.2, 1.0)
    m = ph_rock('moon_rock_06', 0.1)
    p = [m]
    k = 0
    while k < 12:
        x, y = R.uniform(-0.032, 0.032), R.uniform(-0.024, 0.024)
        z, nrm = surface_z(m, x, y)
        if z is None or nrm.z < 0.4:
            continue
        s = R.uniform(0.009, 0.019)
        c = box((s, s, s), (x, y, z + s * 0.12), PY, s * 0.03)
        c.rotation_euler = (R.uniform(-0.35, 0.35), R.uniform(-0.35, 0.35), R.uniform(0, 3))
        p.append(c)
        k += 1
    prop('min_pirita', p)
    # calcopirita masiva (roca escaneada oscura y oxidada; el juego le pone el brillo de bronce y el empanado),
    # bornita sobre andesita y la andesita alterada de G5, tal cual
    prop('min_calcopirita', [ph_rock('rock_09', 0.1)])
    prop('min_bornita', [ph_rock('moon_rock_01', 0.1)])
    prop('min_andesita', [ph_rock('moon_rock_05', 0.085)])
    prop('min_cuarcita', [ph_rock('stone_01', 0.11)])
    # G7-13: el trozo "muy liso, casi pulido" del sondaje 13 (no se parece a nada de la caja)
    g = unscale(sphere(0.04, (0, 0, 0.028), mat('g713', '#3A1C20', 0.12, 0.35), (1.25, 0.85, 0.7), 32, 16))
    displaced(g, 0.004, 0.03, 31)
    for poly in g.data.polygons:
        poly.use_smooth = True
    prop('min_g713', [g])
    # bandeja de testigos de sondaje NQ (47,6 mm): cinco canales, trozos con cortes y quiebres, tacos de
    # profundidad de madera y la cabecera rotulada
    TRAY = mat('bandeja_pp', '#55595C', 0.6)
    CORE = mat('testigo', '#6D665E', 0.8)
    L, Wd, Hh = 1.02, 0.36, 0.055
    p = [box((L, Wd, 0.008), (0, 0, 0.004), TRAY, 0.003)]
    for k in range(6):
        y = -Wd / 2 + k * (Wd / 5)
        p.append(box((L, 0.008, Hh), (0, y, Hh / 2), TRAY, 0.002))
    for x in (-L / 2, L / 2):
        p.append(box((0.01, Wd, Hh), (x, 0, Hh / 2), TRAY, 0.002))
    p.append(print_quad(0.32, 0.045, (-L / 2 - 0.0055, 0, 0.03), '-x', L5, LBL5('bandeja')))
    for row in range(5):
        y = -Wd / 2 + (row + 0.5) * (Wd / 5)
        x = -L / 2 + 0.012
        while x < L / 2 - 0.05:
            seg = min(R.uniform(0.04, 0.22), L / 2 - 0.012 - x)
            tilt = R.uniform(-4, 4)
            p.append(cyl(0.0236, seg - 0.003, (x + seg / 2, y, 0.0245), CORE, (tilt, 90, 0), 14))
            x += seg + R.uniform(0.0, 0.006)
            if R.random() < 0.12 and x < L / 2 - 0.1:                         # taco de profundidad
                p.append(box((0.012, 0.05, 0.04), (x + 0.006, y, 0.022), WOOD, 0.002))
                x += 0.014
    prop('bandeja_testigos', p)
    # bolsa de muestra de tocuyo, amarrada, con el numero timbrado
    BAG = mat('tocuyo', '#BBAE8E', 0.95)
    bag = unscale(sphere(0.05, (0, 0, 0.055), BAG, (1.0, 0.72, 1.05), 18, 10))
    displaced(bag, 0.006, 0.02, 5)
    p = [bag, cyl(0.014, 0.03, (0, 0, 0.115), BAG, n=12), torus(0.015, 0.0025, (0, 0, 0.108), mat('cordel', '#6E5A3E', 0.9), (0, 0, 0), 360, 12),
         displaced(unscale(sphere(0.02, (0, 0, 0.138), BAG, (1.1, 0.9, 0.75), 14, 8)), 0.004, 0.006, 9),
         print_quad(0.05, 0.025, (0, -0.0365, 0.06), '-y', L5, LBL5('bolsa'))]
    prop('bolsa_muestra', p)
    # etiquetas de muestra (papel doblado bajo cada trozo)
    for code in ('G7-08', 'G7-09', 'G7-11', 'G7-12', 'G7-13', 'G5-02'):
        prop('tag_' + code.replace('-', '_'), [box((0.064, 0.032, 0.0006), (0, 0, 0.0003), PAPER, 0.0002),
                                                print_quad(0.062, 0.031, (0, 0, 0.00065), '+z', L5, LBL5('m_' + code))])
    # martillo de geologo (pico y cara cuadrada), mango con empunadura de goma
    HEAD = mat('acero_forjado', '#8C8F92', 0.35, 0.95)
    p = [box((0.03, 0.026, 0.035), (0, 0, 0.3), HEAD, 0.003),
         cyl(0.013, 0.05, (-0.035, 0, 0.3), HEAD, (0, 90, 0), 12, 0.003),
         cyl(0.012, 0.11, (0.07, 0, 0.3), HEAD, (0, 90, 0), 8, r2=0.002),
         cyl(0.013, 0.3, (0, 0, 0.15), HEAD, n=12),
         cyl(0.016, 0.14, (0, 0, 0.07), mat('goma_azul', '#24364E', 0.7), n=14, bev=0.005)]
    prop('martillo_geologo', p)
    # lupa de geologo 10x plegable
    p = [cyl(0.012, 0.012, (0, 0, 0.006), STEEL, n=20, bev=0.002), cyl(0.009, 0.004, (0, 0, 0.0125), GLASS, n=20),
         box((0.03, 0.026, 0.004), (0.02, 0, 0.002), STEELD, 0.002)]
    prop('lupa', p)


def _smooth_side(ob, axis):
    ax = Vector(axis)
    for poly in ob.data.polygons:
        poly.use_smooth = abs(poly.normal.dot(ax)) < 0.5
    return ob


def tubo():
    """Tramo de caneria de 1 m con bridas, 24 lados suave (como la version 18-11). (25-11) Las bridas quedan
    DENTRO del tramo (0,48..0,50) y los pernos solo en la union de +X: antes cada tramo tenia su brida centrada
    en la punta y dos tramos seguidos ponian dos bridas identicas en el mismo lugar, que parpadeaban."""
    r = 0.05
    body = cyl(r, 1.0, (0, 0, 0), STEEL, (0, 0, 0), 24)
    _smooth_side(body, (0, 0, 1))
    body.rotation_euler = (0, radians(90), 0)
    p = [body]
    for x in (-0.49, 0.49):
        fl = cyl(r * 1.9, 0.02, (0, 0, 0), STEEL, (0, 0, 0), 24, 0.003)
        apply_mods(fl)
        _smooth_side(fl, (0, 0, 1))
        fl.location = (x, 0, 0)
        fl.rotation_euler = (0, radians(90), 0)
        p.append(fl)
    for i in range(6):
        a = i * math.pi / 3
        p.append(cyl(0.006, 0.055, (0.5, math.cos(a) * r * 1.55, math.sin(a) * r * 1.55), STEELD, (0, 90, 0), 6))
    prop('tubo', p)


# ------------------------------------------------------------------ (25-11 b) comida escaneada (Poly Haven, CC0)
def ph_item(pid, node, name, tris=6000):
    """Un objeto de un modelo escaneado de Poly Haven (solo la malla 'node'), con su textura, la base en z = 0
    y centrado en x/y. Tamano real (no se escala)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(PH, pid, pid + '_1k.gltf'))
    new = [o for o in bpy.data.objects if o not in before]
    keep = None
    for o in new:
        if o.type == 'MESH' and (node is None or o.name.startswith(node)) and keep is None:
            keep = o
    bpy.context.view_layer.update()
    mw = keep.matrix_world.copy()
    for o in new:
        if o is not keep:
            bpy.data.objects.remove(o)
    keep.parent = None
    for c in list(keep.users_collection):
        c.objects.unlink(keep)
    COLL.objects.link(keep)
    keep.data = keep.data.copy()
    keep.data.transform(mw)
    keep.matrix_world = Matrix.Identity(4)
    n = sum(len(pp.vertices) - 2 for pp in keep.data.polygons)
    if n > tris:
        md = keep.modifiers.new('Dec', 'DECIMATE')
        md.ratio = tris / n
        bpy.context.view_layer.objects.active = keep
        bpy.ops.object.modifier_apply(modifier=md.name)
    vs = [v.co for v in keep.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    c = (lo + hi) / 2
    keep.data.transform(Matrix.Translation(Vector((-c.x, -c.y, -lo.z))))
    root = keep
    root.name = 'P_' + name
    PROPS.append(root)
    return root


def comida_escaneada():
    ph_item('long_life_food_es', 'long_life_food_tomatoes', 'it_duraznos')
    ph_item('long_life_food_es', 'long_life_food_beans', 'it_porotos')
    ph_item('long_life_food_es', 'long_life_food_milk', 'it_leche')
    ph_item('long_life_food_es', 'long_life_food_sardines', 'it_sardinas')
    ph_item('food_apple_01', None, 'it_manzana')
    ph_item('bananas', 'bananas_a', 'it_platano')
    ph_item('hamburger_buns', 'hamburger_buns_01', 'it_pan')
    ph_item('croissant', None, 'it_medialuna')


# ------------------------------------------------------------------ cajas con tapa que se abre
def maleta():
    """Maletin plastico de herramientas: base hueca con bandeja de compartimentos, tapa con bisagra atras,
    dos broches adelante y manilla. Antes era una caja maciza."""
    PL = mat('maletin_pp', '#4A4F52', 0.55)
    L, W, Hb, Ht = 0.55, 0.38, 0.15, 0.07
    p = [shell((L, W, Hb), (0, 0, Hb / 2), PL, 0.005, 0.02)]
    for x in (-0.14, 0.0, 0.14):
        p.append(box((0.004, W - 0.02, 0.06), (x, 0, 0.035), PL, 0.001))
    p.append(box((L - 0.02, 0.004, 0.06), (0, 0.05, 0.035), PL, 0.001))
    for x in (-0.15, 0.15):
        p.append(box((0.05, 0.02, 0.04), (x, W / 2 + 0.006, Hb - 0.02), CARBON, 0.006))
    lid = [shell((L + 0.006, W + 0.006, Ht), (0, 0, Hb + Ht / 2), PL, 0.005, 0.02, rot=(180, 0, 0)),
           tube([(-0.09, 0.0, Hb + Ht), (-0.08, 0.0, Hb + Ht + 0.035), (0.08, 0.0, Hb + Ht + 0.035), (0.09, 0.0, Hb + Ht)], 0.01, CARBON)]
    for x in (-0.15, 0.15):
        lid.append(box((0.04, 0.012, 0.03), (x, W / 2 + 0.008, Hb + 0.006), CARBON, 0.004))
    prop('maleta', p, [('tapa', lid, (0, -W / 2, Hb))])


def caja_metal():
    """Caja de herramientas de acero: base hueca con su bandeja, tapa con bisagra de piano atras, manilla
    abatible y broches."""
    L, W, Hb, Ht = 0.6, 0.4, 0.24, 0.08
    p = [shell((L, W, Hb), (0, 0, Hb / 2), STEELD, 0.008, 0.012),
         shell((L - 0.03, W / 2 - 0.02, 0.06), (0, -W / 4 + 0.01, Hb - 0.05), STEEL, 0.004, 0.004),
         cyl(0.006, L - 0.02, (0, -W / 2, Hb), STEEL, (0, 90, 0), 8)]
    for x in (-0.18, 0.18):
        p.append(box((0.05, 0.02, 0.07), (x, W / 2 + 0.008, Hb - 0.02), STEEL, 0.006))
    lid = [shell((L + 0.01, W + 0.01, Ht), (0, 0, Hb + Ht / 2), STEELD, 0.008, 0.012, rot=(180, 0, 0)),
           tube([(-0.08, 0, Hb + Ht), (-0.07, 0, Hb + Ht + 0.04), (0.07, 0, Hb + Ht + 0.04), (0.08, 0, Hb + Ht)], 0.008, CARBON)]
    prop('caja_metal', p, [('tapa', lid, (0, -W / 2, Hb))])


def lonchera():
    PLB2 = mat('lonchera_azul', '#2E4A60', 0.45)
    PLW2 = mat('lonchera_tapa', '#D9D6CC', 0.45)
    p = [shell((0.24, 0.16, 0.075), (0, 0, 0.0375), PLB2, 0.004, 0.012)]
    for x in (-0.07, 0.07):
        p.append(box((0.03, 0.012, 0.02), (x, 0.084, 0.066), CARBON, 0.004))
    lid = [shell((0.245, 0.165, 0.028), (0, 0, 0.075 + 0.014), PLW2, 0.004, 0.012, rot=(180, 0, 0)),
           box((0.09, 0.02, 0.012), (0, 0, 0.108), CARBON, 0.005)]
    prop('lonchera', p, [('tapa', lid, (0, -0.08, 0.075))])


perno()
tubo()
comida_escaneada()
maleta()
caja_metal()
lonchera()
consola()
meson()
panel()
comida()
minerales()

cols = 6
for i, ob in enumerate(PROPS):
    ob.location = ((i % cols) * 1.6, -(i // cols) * 1.6, 0)
out = os.path.join(ROOT, 'godot', 'models', 'props_r05.glb')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False, export_apply=True,
                          export_materials='EXPORT', export_yup=True)
print('EXPORTADO', out, len(PROPS), 'piezas')
dg = bpy.context.evaluated_depsgraph_get()
for ob in PROPS:
    me = ob.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    print('  %-22s %6d tri' % (ob.name, len(me.loop_triangles)))

if '--tiles' in ARGS:
    scene = SC
    scene.render.engine = 'BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_WORKBENCH'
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
    tdir = os.path.join(ROOT, 'renders', 'props_r05')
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
        d = Vector((0.6, -1.0, 0.6)).normalized() * rad * 2.6
        cam.location = ctr + d
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        cd.clip_start = rad * 0.02
        cd.clip_end = rad * 30
        scene.render.filepath = os.path.join(tdir, ob.name[2:] + '.png')
        bpy.ops.render.render(write_still=True)
    print('TILES', tdir)
