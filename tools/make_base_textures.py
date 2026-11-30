"""Texturas de la estacion operativa (sala inicial) y de la biblioteca de utileria.

Piso pintado a mano por coordenadas reales (1 px = 1 cm) en vez de ruido uniforme: juntas de corte,
lineas de transito gastadas, demarcacion amarilla, manchas de aceite solo donde se trabaja, huellas
de neumaticos hacia la salida, desague con mancha humeda. Mas texturas en mosaico para muros
(shotcrete, malla, paneles) y para los materiales de los objetos (pintura, metal, lona).
Uso: python tools/make_base_textures.py   (luego: godot --headless --path godot --import)
"""
import os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_assets import fnoise, sm, normal_map, TEX  # noqa: E402

rng = np.random.default_rng(31)

# --- debe coincidir con base.gd
X0, Z0, X1, Z1 = 2.0, 2.0, 16.0, 12.0
PX = 100   # px por metro


def save(name, a, mode='RGB'):
    a = np.clip(a, 0, 1)
    Image.fromarray((a * 255).astype(np.uint8), mode).save(os.path.join(TEX, name))


def crop_noise(h, w, beta, seed, ax=1.0, ay=1.0):
    n = max(h, w)
    return fnoise(n, beta, seed, ax, ay)[:h, :w]


def seg_dist(px, pz, a, b):
    a = np.array(a); b = np.array(b)
    ab = b - a
    t = np.clip(((px - a[0]) * ab[0] + (pz - a[1]) * ab[1]) / (ab @ ab), 0, 1)
    dx = px - (a[0] + ab[0] * t); dz = pz - (a[1] + ab[1] * t)
    return np.sqrt(dx * dx + dz * dz)


def path_dist(px, pz, pts):
    d = np.full(px.shape, 99.0)
    for i in range(len(pts) - 1):
        d = np.minimum(d, seg_dist(px, pz, pts[i], pts[i + 1]))
    return d


def blob(px, pz, cx, cz, r, seed):
    n = crop_noise(px.shape[0], px.shape[1], 1.6, seed)
    n2 = crop_noise(px.shape[0], px.shape[1], 1.0, seed + 100)
    d = np.sqrt(((px - cx) * 1.3) ** 2 + (pz - cz) ** 2) / r
    core = sm(1.0 - d + (n - 0.5) * 2.2, 0.1, 0.5)
    drops = sm(n2, 0.86, 0.9) * sm(1.6 - d, 0.0, 0.6)
    return np.clip(core * (0.55 + 0.45 * n2) + drops * 0.6, 0, 1)


def floor():
    W, H = int((X1 - X0) * PX), int((Z1 - Z0) * PX)
    px = X0 + (np.arange(W)[None, :] + 0.5) / PX * np.ones((H, 1))
    pz = Z0 + (np.arange(H)[:, None] + 0.5) / PX * np.ones((1, W))
    big = crop_noise(H, W, 2.2, 1); med = crop_noise(H, W, 1.4, 2); fine = crop_noise(H, W, 0.7, 3)
    # base: concreto real escaneado (Poly Haven, CC0) en mosaico de 2.56 m + variacion grande
    src = os.path.join(os.path.dirname(TEX), '..', '..', 'RECURSOS', 'texturas_polyhaven', 'concrete_floor_worn_001_Diffuse.jpg')
    real = np.asarray(Image.open(os.path.abspath(src)).convert('L').resize((256, 256), Image.LANCZOS)).astype(np.float64) / 255.0
    real = np.tile(real, (H // 256 + 1, W // 256 + 1))[:H, :W]
    val = 0.44 + 0.55 * (real - real.mean()) + 0.08 * (big - 0.5) + 0.03 * (med - 0.5)
    hgt_real = real
    rough = 0.82 + 0.1 * (med - 0.5)
    hgt = fine * 0.1 + med * 0.15 + hgt_real * 0.6
    # juntas de corte cada 2 m (x) y 2.5 m (z), con bordes desportillados
    jx = np.abs(((px - X0) % 2.0) - 1.0) > 0.985
    jz = np.abs(((pz - Z0) % 2.5) - 1.25) > 1.235
    chip = crop_noise(H, W, 1.0, 4) > 0.62
    joint = (jx | jz).astype(float)
    joint = np.maximum(joint, ((jx | jz) & chip).astype(float) * 0.0)
    val *= 1 - 0.55 * joint
    hgt -= joint * 1.2
    # transito: camino gastado (mas oscuro y pulido) desde el acceso a cada sector y a la salida
    routes = [[(9.0, 12.0), (9.0, 6.6), (6.0, 5.2), (4.5, 4.4)],
              [(9.0, 6.6), (12.3, 5.4)],
              [(9.0, 9.0), (5.4, 9.2)],
              [(9.0, 8.6), (12.0, 8.8), (14.7, 11.0), (14.7, 12.0)]]
    tr = np.zeros((H, W))
    for r in routes:
        tr = np.maximum(tr, np.exp(-(path_dist(px, pz, r) / 0.55) ** 2))
    val *= 1 - 0.13 * tr * (0.6 + 0.4 * med)
    rough -= 0.25 * tr
    # demarcacion amarilla de pasillo peatonal (gastada donde mas se pisa)
    yellow = np.array([0.79, 0.61, 0.31])
    lane = np.zeros((H, W))
    for x in (8.25, 9.75):
        lane = np.maximum(lane, ((np.abs(px - x) < 0.05) & (pz > 6.9) & (pz < 11.9)).astype(float))
    for z in (6.2, 7.0):
        lane = np.maximum(lane, ((np.abs(pz - z) < 0.05) & (px > 2.4) & (px < 15.6) & ((px < 8.25) | (px > 9.75) | (z == 6.2))).astype(float))
    # zona de carga: rectangulo con achurado diagonal
    inbox = (px > 11.0) & (px < 14.2) & (pz > 7.8) & (pz < 10.3)
    edge = inbox & ((px < 11.08) | (px > 14.12) | (pz < 7.88) | (pz > 10.22))
    hatch = inbox & (((px + pz) * 3.0 % 1.0) < 0.14)
    lane = np.maximum(lane, edge.astype(float))
    lane = np.maximum(lane, hatch.astype(float) * 0.85)
    wear = sm(crop_noise(H, W, 1.2, 5) + tr * 0.5, 0.45, 0.8)
    lane *= 1 - 0.85 * wear
    rgb = np.stack([val, val * 0.98, val * 0.95], -1)
    rgb = rgb * (1 - lane[..., None]) + (yellow * (0.85 + 0.15 * fine[..., None])) * lane[..., None]
    # franjas de peligro en el umbral de la salida
    thr = (px > 13.3) & (px < 16.1) & (pz > 11.55)
    stripe = ((px - pz) * 2.5 % 1.0) < 0.5
    rgb[thr & stripe] = yellow * 0.9
    rgb[thr & ~stripe] = np.array([0.1, 0.11, 0.11])
    # huellas de neumaticos de la carretilla hacia la salida
    tire = np.zeros((H, W))
    for off in (-0.32, 0.32):
        tp = [(12.3 + off, 9.0), (13.8 + off, 10.4), (14.7 + off, 12.0)]
        tire = np.maximum(tire, np.exp(-(path_dist(px, pz, tp) / 0.07) ** 2) * (0.5 + 0.5 * (np.sin(pz * 90) > 0)))
    rgb *= (1 - 0.35 * tire * sm(crop_noise(H, W, 1.5, 6), 0.3, 0.7))[..., None]
    # manchas de aceite (solo en mantenimiento, junto a maquinas y cargadores) y de cafe bajo la mesa
    oil = np.zeros((H, W))
    for cx, cz, r, s in ((15.1, 8.0, 0.55, 11), (10.9, 11.5, 0.45, 12), (12.6, 9.4, 0.7, 13), (14.2, 10.8, 0.3, 14)):
        oil = np.maximum(oil, blob(px, pz, cx, cz, r, s))
    rgb *= (1 - 0.5 * oil)[..., None]
    rgb += np.array([0.02, 0.015, 0.0]) * oil[..., None]
    rough -= 0.55 * oil
    coffee = np.maximum(blob(px, pz, 11.6, 4.4, 0.12, 21), blob(px, pz, 12.9, 3.7, 0.09, 22))
    rgb = rgb * (1 - 0.4 * coffee[..., None]) + np.array([0.18, 0.11, 0.06]) * 0.4 * coffee[..., None]
    # desague: rejilla (se modela aparte) con halo humedo
    wet = np.exp(-(((px - 9.0) / 0.9) ** 2 + ((pz - 6.6) / 0.6) ** 2)) * (0.6 + 0.4 * med)
    rgb *= (1 - 0.3 * wet)[..., None]
    rough -= 0.45 * wet
    # el comedor se trapea: algo mas claro y limpio
    clean = sm(px, 9.0, 9.6) * (1 - sm(pz, 6.0, 6.6))
    rgb = rgb * (1 + 0.07 * clean[..., None])
    save('floor_base.png', rgb)
    save('floor_base_n.png', normal_map(hgt, 6.0))
    r = np.clip(rough, 0.05, 1)
    save('floor_base_r.png', np.stack([r, r, r], -1))


def tiles():
    N = 512
    v = (np.arange(N)[:, None] + 0.5) / N
    u = (np.arange(N)[None, :] + 0.5) / N
    # malla de sostenimiento (alfa): cuadricula de 10 cm (mosaico de 1 m) con oxido en los nudos
    M = 256
    a = np.zeros((M, M, 4))
    g = (np.arange(M) % (M // 10))
    wire = ((g[:, None] < 2) | (g[None, :] < 2)).astype(float)
    knot = ((g[:, None] < 3) & (g[None, :] < 3)).astype(float)
    rust = sm(fnoise(M, 2.0, 44), 0.5, 0.75)
    col = np.array([0.34, 0.35, 0.34]) * (1 - rust[..., None]) + np.array([0.4, 0.22, 0.1]) * rust[..., None]
    a[..., :3] = col * (1 - 0.2 * knot[..., None])
    a[..., 3] = wire
    save('malla.png', a, 'RGBA')


def hazard():
    # franjas de peligro pintadas (amarillo sodio / carbon) con desgaste y oxido en los bordes
    N = 512
    u = (np.arange(N)[None, :] + 0.5) / N
    v = (np.arange(N)[:, None] + 0.5) / N
    band = (((u + v) * 4.0) % 1.0) < 0.5
    wear = sm(fnoise(N, 1.6, 61), 0.68, 0.8)
    yel = np.array([0.79, 0.61, 0.31]); blk = np.array([0.12, 0.13, 0.13]); rust = np.array([0.4, 0.24, 0.12])
    rgb = np.where(band[..., None], yel, blk) * (0.9 + 0.1 * fnoise(N, 1.0, 62))[..., None]
    rgb = rgb * (1 - wear[..., None]) + rust * wear[..., None]
    save('hazard.png', rgb)
    save('hazard_n.png', normal_map(wear * 0.6 + fnoise(N, 0.9, 63) * 0.1, 5.0))


def decals():
    """Calcomanias RGBA para Decal de Godot: cafe, rayones, humedad, aceite y polvo."""
    N = 256
    yy, xx = np.mgrid[0:N, 0:N] / N
    # anillos de cafe (taza apoyada varias veces)
    a = np.zeros((N, N))
    for cx, cy, r in ((0.35, 0.4, 0.17), (0.6, 0.55, 0.16), (0.48, 0.7, 0.15)):
        d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        a = np.maximum(a, np.exp(-((d - r) / 0.012) ** 2) * (0.6 + 0.4 * fnoise(N, 1.2, int(cx * 100))))
        a = np.maximum(a, (d < r) * 0.12)
    rgb = np.ones((N, N, 3)) * np.array([0.25, 0.14, 0.07])
    save('decal_cafe.png', np.dstack([rgb, np.clip(a, 0, 1)]), 'RGBA')
    # rayones finos (claros) en superficies de trabajo
    M = 512
    a = np.zeros((M, M))
    r = np.random.default_rng(5)
    for i in range(140):
        x0, y0 = r.uniform(0, M, 2)
        ang = r.uniform(0, np.pi) if i % 3 else r.uniform(-0.2, 0.2)
        L = r.uniform(10, 90)
        for t in np.linspace(0, 1, int(L)):
            x = int(x0 + np.cos(ang) * L * t) % M
            y = int(y0 + np.sin(ang) * L * t) % M
            a[y, x] = max(a[y, x], r.uniform(0.3, 0.8))
    rgb = np.ones((M, M, 3)) * 0.85
    save('decal_rayas.png', np.dstack([rgb, a]), 'RGBA')
    # mancha de humedad que chorrea por un muro
    W, H = 256, 512
    u = np.arange(W)[None, :] / W
    v = np.arange(H)[:, None] / H
    n = fnoise(512, 1.6, 71, ay=6)[:H, :W]
    width = 0.18 + 0.12 * n
    a = sm(width - np.abs(u - 0.5 - (n - 0.5) * 0.2), 0.0, 0.08) * (1 - v) ** 0.6 * (0.6 + 0.4 * n)
    a = np.maximum(a, sm(0.5 - np.abs(u - 0.5), 0.1, 0.5) * sm(0.15 - v, 0, 0.15) * 0.8)
    rgb = np.ones((H, W, 3)) * np.array([0.08, 0.07, 0.05])
    save('decal_humedad.png', np.dstack([rgb, np.clip(a * 0.85, 0, 1)]), 'RGBA')
    # aceite y grasa
    d = np.sqrt((xx - 0.5) ** 2 + (yy - 0.5) ** 2)
    n = fnoise(N, 1.7, 72)
    a = sm(0.38 - d + (n - 0.5) * 0.35, 0.0, 0.12) * (0.7 + 0.3 * n)
    rgb = np.ones((N, N, 3)) * np.array([0.04, 0.035, 0.03])
    save('decal_aceite.png', np.dstack([rgb, np.clip(a, 0, 1)]), 'RGBA')


def decals3():
    """Revision 03: flechas de ruta, marcas de topografia, manchas de hierro, calcita y desgaste."""
    N = 256
    yy, xx = np.mgrid[0:N, 0:N] / N
    spray = lambda m, seed: np.clip(m * (0.75 + 0.25 * fnoise(N, 0.6, seed)) + sm(fnoise(N, 0.4, seed + 1), 0.93, 0.97) * sm(0.6 - np.abs(xx - 0.5), 0, 0.2), 0, 1)
    # flecha de ruta pintada con aerosol (borde difuso, sobrepintado)
    shaft = (np.abs(yy - 0.5) < 0.07) & (xx > 0.12) & (xx < 0.62)
    head = (xx >= 0.58) & (xx < 0.88) & (np.abs(yy - 0.5) < (0.88 - xx) * 0.75)
    m = (shaft | head).astype(float)
    from PIL import ImageFilter
    m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.5))).astype(float) / 255
    save('decal_flecha.png', np.dstack([np.ones((N, N, 3)), spray(m, 91)]), 'RGBA')
    # marca de topografia: cruz y punto con aerosol
    d = np.sqrt((xx - 0.5) ** 2 + (yy - 0.5) ** 2)
    cross = ((np.abs(xx - yy) < 0.05) | (np.abs(xx + yy - 1) < 0.05)) & (d < 0.4)
    m = np.maximum(cross.astype(float), (d < 0.06).astype(float))
    m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2))).astype(float) / 255
    save('decal_topo.png', np.dstack([np.ones((N, N, 3)), spray(m, 93)]), 'RGBA')
    # mancha ocre de hierro que chorrea desde una grieta
    W2, H2 = 256, 512
    u = np.arange(W2)[None, :] / W2
    v = np.arange(H2)[:, None] / H2
    n = fnoise(512, 1.5, 95, ay=4)[:H2, :W2]
    a = sm(0.22 + 0.15 * n - np.abs(u - 0.5 - (n - 0.5) * 0.25), 0, 0.1) * (1 - v) ** 0.7 * (0.5 + 0.5 * fnoise(512, 1.0, 96)[:H2, :W2])
    rgb = np.ones((H2, W2, 3)) * np.array([0.55, 0.27, 0.08])
    save('decal_ocre.png', np.dstack([rgb, np.clip(a * 1.2, 0, 1)]), 'RGBA')
    # costra de calcita blanca (colada mineral bajo un goteo)
    a = sm(0.25 + 0.12 * n - np.abs(u - 0.5), 0, 0.12) * (1 - v) ** 1.4 * (0.6 + 0.4 * fnoise(512, 0.8, 97)[:H2, :W2])
    rgb = np.ones((H2, W2, 3)) * np.array([0.86, 0.84, 0.77])
    save('decal_calcita.png', np.dstack([rgb, np.clip(a * 1.3, 0, 1)]), 'RGBA')
    # desgaste de maquina (hollin y rayones) para pintar los robots
    M = 512
    g = fnoise(M, 1.6, 98); sc = 1 - sm(np.abs(fnoise(M, 1.5, 99, ax=1, ay=8) - 0.5), 0, 0.008)
    soot = sm(g, 0.55, 0.85)
    val = (0.9 - 0.45 * soot) * (1 - 0.3 * sc) + 0.15 * sc
    save('worn.png', np.stack([val, val * 0.98, val * 0.95], -1))
    save('worn_n.png', normal_map(g * 0.3 - sc * 0.4, 5.0))


def props_bugs():
    """Texturas pedidas en Bugs.docx (2026-11-13): carton corrugado, tambor de acero pintado y sus impresos."""
    from PIL import ImageDraw, ImageFont, ImageFilter
    F = 'C:/Windows/Fonts/'
    N = 512
    # --- carton kraft: fibras, ondas del corrugado apenas marcadas, manchas de humedad y roce
    fib = fnoise(N, 1.0, 301, ax=1, ay=6)
    big = fnoise(N, 2.2, 302)
    flute = 0.5 + 0.5 * np.sin(np.arange(N)[None, :] / N * 2 * np.pi * 64) * np.ones((N, 1))
    stain = sm(big, 0.72, 0.9)
    v = 0.86 + 0.1 * (fib - 0.5) + 0.03 * (flute - 0.5) - 0.18 * stain
    rgb = np.stack([v * 0.69, v * 0.52, v * 0.33], -1)
    edge = sm(fnoise(N, 1.4, 303), 0.8, 0.95)                       # roce claro
    rgb = rgb * (1 - edge[..., None] * 0.25) + edge[..., None] * np.array([0.78, 0.66, 0.5]) * 0.25
    save('cardboard.png', rgb)
    save('cardboard_n.png', normal_map(fib * 0.25 + flute * 0.08 - stain * 0.1, 3.0))
    # --- tambor: pintura azul industrial con rayones a metal, oxido en los saltados y chorreos de suciedad
    g = fnoise(N, 1.8, 311)
    sc = 1 - sm(np.abs(fnoise(N, 1.5, 312, ax=1, ay=10) - 0.5), 0, 0.006)
    chips = sm(fnoise(N, 1.3, 313), 0.8, 0.84)
    drip = sm(fnoise(N, 1.2, 314, ax=1, ay=8), 0.62, 0.9) * 0.5
    base = np.array([0.2, 0.33, 0.43]) * (0.9 + 0.2 * (g[..., None] - 0.5))
    rgb = base * (1 - drip[..., None] * 0.45)
    rust = np.array([0.42, 0.22, 0.1]) * (0.7 + 0.6 * fnoise(N, 1.0, 315)[..., None])
    rgb = rgb * (1 - chips[..., None]) + rust * chips[..., None]
    rgb = rgb * (1 - sc[..., None] * 0.6) + np.array([0.55, 0.56, 0.56]) * sc[..., None] * 0.6
    save('drum.png', rgb)
    save('drum_n.png', normal_map(g * 0.15 - sc * 0.3 - chips * 0.4, 4.0))
    # --- impresos del carton (atlas 1024x512): izquierda marcas de flexografia, derecha etiqueta de despacho
    im = Image.new('RGBA', (1024, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ink = (38, 30, 24, 235)
    fb = ImageFont.truetype(F + 'arialbd.ttf', 64)
    fs = ImageFont.truetype(F + 'arialbd.ttf', 30)
    for k, x0 in enumerate((40, 150)):                       # dos flechas "este lado arriba" dentro de un marco
        d.polygon([(x0 + 40, 60), (x0 + 80, 120), (x0 + 55, 120), (x0 + 55, 200), (x0 + 25, 200), (x0 + 25, 120), (x0, 120)], fill=ink)
        d.rectangle([x0 - 6, 212, x0 + 86, 222], fill=ink)
    d.rectangle([20, 40, 262, 240], outline=ink, width=6)
    # copa (fragil)
    d.ellipse([310, 60, 390, 140], outline=ink, width=8)
    d.rectangle([300, 40, 400, 100], fill=(0, 0, 0, 0))
    d.line([(312, 100), (388, 100)], fill=ink, width=8)
    d.line([(350, 140), (350, 205)], fill=ink, width=8)
    d.line([(318, 210), (382, 210)], fill=ink, width=8)
    d.rectangle([290, 40, 410, 240], outline=ink, width=6)
    d.text((20, 280), 'FRÁGIL', font=fb, fill=ink)
    d.text((20, 360), 'MANTENER SECO', font=fs, fill=ink)
    d.text((20, 410), 'NO APILAR MÁS DE 4', font=fs, fill=ink)
    # etiqueta de despacho (papel blanco con texto, codigo de barras)
    lab = Image.new('RGBA', (440, 380), (236, 232, 222, 255))
    ld = ImageDraw.Draw(lab)
    f1 = ImageFont.truetype(F + 'consolab.ttf', 30)
    f2 = ImageFont.truetype(F + 'consola.ttf', 24)
    ld.rectangle([0, 0, 439, 379], outline=(60, 60, 60, 255), width=4)
    ld.text((18, 16), 'MINERA STA. BÁRBARA', font=f1, fill=(20, 20, 20, 255))
    ld.text((18, 58), 'DESTINO: NIVEL -640', font=f2, fill=(20, 20, 20, 255))
    ld.text((18, 90), 'SECTOR D · REPUESTOS', font=f2, fill=(20, 20, 20, 255))
    ld.text((18, 122), 'TURNO C   02/12', font=f2, fill=(20, 20, 20, 255))
    rr = np.random.default_rng(5)
    x = 20
    while x < 410:
        w = int(rr.integers(2, 7))
        ld.rectangle([x, 180, x + w, 300], fill=(15, 15, 15, 255))
        x += w + int(rr.integers(2, 6))
    ld.text((60, 312), '7 804120 640 213', font=f2, fill=(20, 20, 20, 255))
    im.paste(lab, (552, 66))
    a = np.asarray(im).astype(float) / 255
    wear = sm(fnoise(1024, 1.2, 321)[:512, :1024], 0.15, 0.4)       # tinta gastada en parches
    a[..., 3] *= np.where(a[..., 0] > 0.8, 1.0, wear)
    Image.fromarray((a * 255).astype(np.uint8), 'RGBA').save(os.path.join(TEX, 'carton_print.png'))
    # --- rotulo estarcido del tambor (atlas 1024x256)
    im = Image.new('RGBA', (1024, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    fst = ImageFont.truetype(F + 'STENCIL.TTF', 92)
    fst2 = ImageFont.truetype(F + 'STENCIL.TTF', 46)
    d.text((40, 20), 'ACEITE HIDRÁULICO', font=fst, fill=(226, 206, 150, 255))
    d.text((40, 140), 'ISO VG 68 - 200 L - LOTE 640-3', font=fst2, fill=(226, 206, 150, 255))
    im = im.filter(ImageFilter.GaussianBlur(1.2))
    a = np.asarray(im).astype(float) / 255
    spray = sm(fnoise(1024, 1.0, 331)[:256, :1024], 0.2, 0.45) * (0.75 + 0.25 * fnoise(1024, 0.6, 332)[:256, :1024])
    a[..., 3] = np.clip(a[..., 3] * spray * 1.2, 0, 1)
    Image.fromarray((a * 255).astype(np.uint8), 'RGBA').save(os.path.join(TEX, 'tambor_print.png'))


def fluid_decals():
    """Fluido hidraulico de PERFO-2 (pedido 2026-11-13: "aceite que le sale como si fuera sangre"):
    charco espeso rojo muy oscuro con bordes de dedos, gotas sueltas alrededor y brillo de liquido (ORM rugosidad baja).
    Un segundo decal alargado son los chorreos sobre piedras y chapa."""
    N = 512
    yy, xx = np.mgrid[0:N, 0:N] / N
    n1 = fnoise(N, 2.7, 401); n2 = fnoise(N, 2.2, 402)
    d = np.sqrt((xx - 0.5) ** 2 + ((yy - 0.52) * 1.15) ** 2)
    pool = sm(0.32 + (n1 - 0.5) * 0.45 - d, 0.0, 0.006)          # borde liso de liquido
    drops = np.zeros((N, N))
    rr = np.random.default_rng(404)
    for k in range(14):                       # salpicaduras: gotas redondas sueltas alrededor del charco
        ang = rr.uniform(0, 2 * np.pi); dist = rr.uniform(0.33, 0.46); rad = rr.uniform(0.006, 0.016)
        cx, cy = 0.5 + np.cos(ang) * dist, 0.52 + np.sin(ang) * dist / 1.15
        drops = np.maximum(drops, sm(rad - np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2), 0, 0.003))
    a = np.clip(pool + drops, 0, 1)
    depth = sm(0.3 - d + (n1 - 0.5) * 0.2, 0.0, 0.2)          # mas espeso al centro: mas oscuro
    rgb = np.stack([0.19 - 0.12 * depth, 0.035 - 0.02 * depth, 0.02 - 0.01 * depth], -1)
    save('decal_fluido.png', np.dstack([rgb, a]), 'RGBA')
    orm = np.stack([np.ones((N, N)), 0.06 + 0.25 * (1 - a), np.full((N, N), 0.15)], -1)
    save('decal_fluido_orm.png', orm)
    # chorreo vertical (gotea por la piedra / el pecho)
    W2, H2 = 256, 512
    u = np.arange(W2)[None, :] / W2; v = np.arange(H2)[:, None] / H2
    n = fnoise(512, 1.5, 403, ay=5)[:H2, :W2]
    streak = np.zeros((H2, W2))
    for cx, w, ln in ((0.5, 0.09, 0.95), (0.3, 0.04, 0.6), (0.68, 0.05, 0.75)):
        wv = w * (1.1 - 0.6 * v) * (0.8 + 0.4 * n)
        streak = np.maximum(streak, sm(wv - np.abs(u - cx - (n - 0.5) * 0.18 - 0.03 * np.sin(v * 9 + cx * 7)), 0, 0.006) * sm(ln - v, 0, 0.02))
        streak = np.maximum(streak, sm(w * 0.9 - np.sqrt((u - cx) ** 2 + ((v - ln) * 1.6) ** 2), 0, 0.006))   # gota gorda al final
    streak = np.maximum(streak, sm(0.18 - np.sqrt((u - 0.5) ** 2 + (v - 0.06) ** 2 * 3), 0, 0.03))
    rgb2 = np.ones((H2, W2, 3)) * np.array([0.15, 0.025, 0.015])
    save('decal_chorreo.png', np.dstack([rgb2, streak]), 'RGBA')


if __name__ == '__main__':
    props_bugs()
    fluid_decals()
    if '--solo-bugs' in sys.argv:
        sys.exit(0)
    decals3()
    decals()
    hazard()
    floor()
    tiles()
    print('texturas de la base listas')
