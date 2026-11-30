"""(23-11) Teclado de acceso y credencial del jefe de mina con aspecto real (pedido del usuario: la vista
del teclado parecia "interfaz de ninos"). Genera texturas para ui._draw_keypad:

  godot/textures/ui/keypad_face.png  placa de acero cepillado con tornillos, carcasa de policarbonato azul
                                      con brillo y desgaste, pantalla LCD hundida y 12 teclas de acero con
                                      la cifra grabada. Misma grilla que la UI (1 unidad = 4 px, origen -12).
  godot/textures/ui/credencial.png    tarjeta PVC laminada (85,6 x 54 mm): franja corporativa, foto impresa,
                                      RUT, codigo de barras, holograma, chip, roce del laminado y la clave
                                      escrita a mano en un trozo de cinta de enmascarar.
Fuentes: Barlow (OFL), Caveat (OFL). Foto: render propio del trabajador (tools/build_worker.py).
Uso: python tools/make_keypad_ui.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'godot', 'textures', 'ui')
FONTS = os.path.join(ROOT, 'RECURSOS', 'fuentes')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(2071)


def F(size, w='SemiBold', cond=True):
    return ImageFont.truetype(os.path.join(FONTS, ('BarlowCondensed-' if cond else 'Barlow-') + w + '.ttf'), size)


def blur_noise(h, w, k, sigma):
    n = Image.fromarray((rng.random((max(2, h // k), max(2, w // k))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(n.filter(ImageFilter.GaussianBlur(sigma))).astype(np.float32) / 255.0


def brushed(h, w, base, amp=0.08):
    """acero cepillado: vetas horizontales finas"""
    v = rng.random((h, 1)) * 0.5 + rng.random((h, w)) * 0.5
    v = np.asarray(Image.fromarray((v * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(1)).resize((w, h))).astype(np.float32) / 255
    streak = np.asarray(Image.fromarray((rng.random((h, w // 40 + 1)) * 255).astype(np.uint8)).resize((w, h), Image.BILINEAR)).astype(np.float32) / 255
    lum = base + (v - 0.5) * amp + (streak - 0.5) * amp * 0.6
    return lum


def rrect_mask(w, h, box, r):
    m = Image.new('L', (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle(box, r, fill=255)
    return np.asarray(m).astype(np.float32) / 255.0


def compose(dst, rgb, mask):
    dst[..., :3] = dst[..., :3] * (1 - mask[..., None]) + rgb * mask[..., None]
    dst[..., 3] = np.maximum(dst[..., 3], mask)


def scratches(img, box, n, col=(1, 1, 1), alpha=0.12, length=40):
    d = ImageDraw.Draw(img, 'RGBA')
    x0, y0, x1, y1 = box
    for _ in range(n):
        x = rng.uniform(x0, x1)
        y = rng.uniform(y0, y1)
        a = rng.uniform(0, np.pi)
        L = rng.uniform(length * 0.3, length)
        d.line((x, y, x + np.cos(a) * L, y + np.sin(a) * L), fill=tuple(int(c * 255) for c in col) + (int(alpha * 255),), width=1)


def screw(img, cx, cy, r):
    s = int(r + 6)
    y, x = np.mgrid[-s:s, -s:s].astype(np.float32)
    d = np.sqrt(x * x + y * y)
    head = np.clip(r - d, 0, 1)
    shade = 0.75 + 0.25 * (-(x + y) / (r * 2.0))
    lum = np.clip(shade * 0.72 + 0.1 * (d / r), 0, 1)
    slot = ((np.abs(x - y) < r * 0.13) | (np.abs(x + y) < r * 0.13)) & (d < r * 0.72)
    lum = np.where(slot, 0.18, lum)
    sh = np.clip(r + 3 - np.sqrt((x - 2) ** 2 + (y - 2) ** 2), 0, 1) * 0.5
    a = np.asarray(img).astype(np.float32) / 255
    Y0, X0 = int(cy) - s, int(cx) - s
    reg = a[Y0:Y0 + 2 * s, X0:X0 + 2 * s]
    reg[..., :3] *= (1 - sh[..., None])
    reg[..., :3] = reg[..., :3] * (1 - head[..., None]) + lum[..., None] * head[..., None]
    reg[..., 3] = np.maximum(reg[..., 3], np.maximum(head, sh))
    a[Y0:Y0 + 2 * s, X0:X0 + 2 * s] = reg
    return Image.fromarray((a * 255).astype(np.uint8))


def keypad():
    S = 4
    PW, PH = 184, 214
    W, H = (PW + 24) * S, (PH + 24) * S
    ox = oy = 12 * S
    a = np.zeros((H, W, 4), np.float32)
    # placa de inox cepillado con borde biselado y sombra propia
    pm = rrect_mask(W, H, (0, 0, W - 1, H - 1), 10 * S)
    st = brushed(H, W, 0.62, 0.12)
    yy = np.linspace(0, 1, H)[:, None]
    st = st * (0.92 + 0.12 * (1 - yy)) - 0.06 * blur_noise(H, W, 40, 30)
    edge = pm - rrect_mask(W, H, (6, 6, W - 7, H - 7), 9 * S)
    st = st + edge * 0.15
    compose(a, np.stack([st, st * 1.01, st * 1.03], -1), pm)
    # sombra de la carcasa sobre la placa
    sh = Image.fromarray((rrect_mask(W, H, (ox + 8, oy + 14, ox + PW * S + 8, oy + PH * S + 14), 16 * S) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14))
    sh = np.asarray(sh).astype(np.float32) / 255 * 0.55
    a[..., :3] *= (1 - sh[..., None])
    # carcasa de policarbonato azul: degradado, brillo especular arriba, borde mas oscuro, rayones
    cm = rrect_mask(W, H, (ox, oy, ox + PW * S, oy + PH * S), 16 * S)
    g = np.linspace(0, 1, H)[:, None] * np.ones((1, W))
    blue = np.stack([0.08 + 0.05 * (1 - g), 0.22 + 0.1 * (1 - g), 0.48 + 0.14 * (1 - g)], -1)
    inner = rrect_mask(W, H, (ox + 10, oy + 10, ox + PW * S - 10, oy + PH * S - 10), 14 * S)
    rim = np.clip(cm - inner, 0, 1)
    blue = blue * (1 - rim[..., None] * 0.45)
    spec = rrect_mask(W, H, (ox + 30, oy + 18, ox + PW * S - 30, oy + 60), 20) * 0.12
    blue = blue + spec[..., None]
    blue = blue * (0.93 + 0.07 * blur_noise(H, W, 30, 20))[..., None]
    compose(a, blue, cm)
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    scratches(img, (ox + 20, oy + 20, ox + PW * S - 20, oy + PH * S - 20), 22, (0.8, 0.9, 1.0), 0.05, 50)
    d = ImageDraw.Draw(img, 'RGBA')
    d.text((ox + 12 * S, oy + 9 * S), 'S-1 · ACCESO', font=F(11 * S), fill=(200, 220, 255, 190))
    # LED de estado: hueco (la luz la pone la UI)
    lx, ly = ox + (PW - 22) * S, oy + 18 * S
    d.ellipse((lx - 7 * S, ly - 7 * S, lx + 7 * S, ly + 7 * S), fill=(10, 18, 30, 255))
    # pantalla LCD hundida
    sx0, sy0, sx1, sy1 = ox + 18 * S, oy + 34 * S, ox + 166 * S, oy + 74 * S
    d.rounded_rectangle((sx0 - 6, sy0 - 6, sx1 + 6, sy1 + 6), 10, fill=(8, 14, 22, 255))
    d.rounded_rectangle((sx0, sy0, sx1, sy1), 6, fill=(8, 24, 26, 255))
    lcd = np.asarray(img).astype(np.float32) / 255
    gl = rrect_mask(W, H, (sx0, sy0, sx1, sy1), 6) * np.clip(np.linspace(0.12, -0.02, H), 0, 1)[:, None]
    lcd[..., :3] += gl[..., None] * np.array([0.3, 0.5, 0.55])
    img = Image.fromarray((np.clip(lcd, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img, 'RGBA')
    # teclas: acero con relieve, sombra, cifra grabada
    keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#']
    kw, kh = 40 * S, 22 * S
    k0x, k0y = ox + 24 * S, oy + 84 * S
    for i, k in enumerate(keys):
        x0 = k0x + (i % 3) * 48 * S
        y0 = k0y + (i // 3) * 28 * S
        d.rounded_rectangle((x0 - 2, y0 + 6, x0 + kw + 2, y0 + kh + 10), 14, fill=(4, 10, 22, 190))
        km = rrect_mask(W, H, (x0, y0, x0 + kw, y0 + kh), 14)
        arr = np.asarray(img).astype(np.float32) / 255
        kl = brushed(H, W, 0.66, 0.1)
        grad = np.clip((np.arange(H)[:, None] - y0) / kh, 0, 1)
        kl = kl * (1.08 - 0.25 * grad)
        compose(arr, np.stack([kl, kl * 1.01, kl * 1.02], -1), km)
        img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
        d = ImageDraw.Draw(img, 'RGBA')
        d.rounded_rectangle((x0 + 2, y0 + 2, x0 + kw - 2, y0 + 8), 6, fill=(255, 255, 255, 40))
        f = F(15 * S, 'Bold')
        tw = d.textlength(k, font=f)
        tx, ty = x0 + (kw - tw) / 2, y0 + 2 * S - 6
        d.text((tx, ty + 2), k, font=f, fill=(255, 255, 255, 70))
        d.text((tx, ty), k, font=f, fill=(28, 30, 34, 235))
    for q in ((-6, -6), (PW + 6, -6), (-6, PH + 6), (PW + 6, PH + 6)):
        img = screw(img, ox + q[0] * S, oy + q[1] * S, 4.2 * S)
    # mugre en el borde inferior y en las teclas de uso frecuente (2, 0, 7, 1: la clave del jefe)
    arr = np.asarray(img).astype(np.float32) / 255
    dirt = blur_noise(H, W, 18, 10) * np.clip(np.linspace(-0.6, 1.0, H), 0, 1)[:, None]
    arr[..., :3] *= (1 - dirt[..., None] * 0.25)
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    img.save(os.path.join(OUT, 'keypad_face.png'))


def card():
    W, H = 1080, 682
    a = np.zeros((H, W, 4), np.float32)
    m = rrect_mask(W, H, (0, 0, W - 1, H - 1), 44)
    base = 0.9 + 0.03 * blur_noise(H, W, 6, 2) - 0.05 * blur_noise(H, W, 60, 40)
    compose(a, np.stack([base, base * 0.985, base * 0.95], -1), m)
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img, 'RGBA')
    # franja corporativa con guilloche
    band = Image.new('RGBA', (W, 150), (22, 62, 128, 255))
    bd = ImageDraw.Draw(band, 'RGBA')
    for k in range(12):
        pts = [(x, 75 + 50 * np.sin(x / 90.0 + k * 0.5) * np.cos(k * 0.3)) for x in range(0, W, 8)]
        bd.line(pts, fill=(255, 255, 255, 9), width=1)
    img.paste(band, (0, 0), Image.fromarray((rrect_mask(W, 150, (0, 0, W - 1, 190), 44) * 255).astype(np.uint8)))
    d = ImageDraw.Draw(img, 'RGBA')
    d.text((44, 22), 'BERILIOS-Z', font=F(64, 'Bold'), fill=(255, 255, 255, 255))
    d.text((48, 92), 'MINA SANTA BÁRBARA  ·  CREDENCIAL DE ACCESO', font=F(30), fill=(200, 215, 240, 255))
    d.ellipse((W - 150, 26, W - 50, 126), outline=(255, 255, 255, 200), width=5)
    d.text((W - 128, 52), 'S·B', font=F(40, 'Bold'), fill=(255, 255, 255, 220))
    # foto impresa (desaturada, con trama de impresion)
    fp = os.path.join(ROOT, 'renders', 'trabajador', 'rostro.png')
    ph = Image.open(fp).convert('L').crop((180, 300, 880, 1000)).resize((250, 250), Image.LANCZOS) if os.path.exists(fp) else Image.new('L', (250, 250), 120)
    pa = np.asarray(ph).astype(np.float32) / 255
    pa = 0.2 + pa * 0.7 + (rng.random(pa.shape) - 0.5) * 0.06
    col = np.stack([pa * 1.02, pa * 0.98, pa * 0.92], -1)
    photo = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))
    img.paste(photo, (48, 190))
    d.rectangle((48, 190, 298, 440), outline=(120, 120, 115, 255), width=2)
    # datos
    d.text((330, 186), 'JEFE DE MINA', font=F(64, 'Bold'), fill=(25, 25, 28, 255))
    rows = [('NIVEL DE ACCESO', 'TOTAL · TODOS LOS NIVELES'), ('RUT', '13.402.711-K'), ('VIGENCIA', '03 / 2027'), ('N.° CREDENCIAL', 'SB-0001')]
    for k, (l, v) in enumerate(rows):
        d.text((332, 268 + k * 50), l, font=F(24), fill=(110, 110, 110, 255))
        d.text((560, 264 + k * 50), v, font=F(30, 'Bold'), fill=(35, 35, 40, 255))
    # codigo de barras
    x = 48
    while x < 640:
        w = int(rng.choice([2, 3, 5, 6]))
        if rng.random() < 0.55:
            d.rectangle((x, 500, x + w, 600), fill=(20, 20, 20, 255))
        x += w + int(rng.choice([2, 3, 4]))
    d.text((48, 606), '7  804512  000171  3', font=F(26), fill=(60, 60, 60, 255))
    # chip de contacto
    d.rounded_rectangle((700, 470, 810, 556), 12, fill=(196, 160, 82, 255), outline=(140, 108, 50, 255), width=3)
    for yy in (498, 528):
        d.line((700, yy, 810, yy), fill=(140, 108, 50, 255), width=3)
    d.line((755, 470, 755, 556), fill=(140, 108, 50, 255), width=3)
    # holograma (arcoiris tenue)
    hx0, hy0 = 860, 470
    hol = np.zeros((110, 160, 4), np.float32)
    yy2, xx2 = np.mgrid[0:110, 0:160]
    t = (xx2 + yy2 * 0.6) / 50.0
    hol[..., 0] = 0.75 + 0.2 * np.sin(t)
    hol[..., 1] = 0.75 + 0.2 * np.sin(t + 2.1)
    hol[..., 2] = 0.78 + 0.2 * np.sin(t + 4.2)
    hol[..., 3] = rrect_mask(160, 110, (0, 0, 159, 109), 55) * 0.4
    img.alpha_composite(Image.fromarray((hol * 255).astype(np.uint8)), (hx0, hy0))
    # perforacion para el cordon
    d.rounded_rectangle((W // 2 - 70, 160 - 150 + 140, W // 2 + 70, 160 - 150 + 162), 10, fill=(0, 0, 0, 0))
    # cinta de enmascarar con la clave escrita a mano (asi la anota la gente de verdad)
    tape = Image.new('RGBA', (330, 120), (0, 0, 0, 0))
    ta = np.zeros((120, 330, 4), np.float32)
    tn = blur_noise(120, 330, 4, 1)
    ta[..., 0] = 0.86 + 0.05 * tn
    ta[..., 1] = 0.8 + 0.05 * tn
    ta[..., 2] = 0.62 + 0.05 * tn
    edge = np.ones((120, 330), np.float32)
    for x in range(330):
        e1 = int(4 + 4 * rng.random())
        edge[:e1, x] = 0
        edge[120 - int(4 + 4 * rng.random()):, x] = 0
    edge[:, :6] = 0
    edge[:, -6:] = 0
    ta[..., 3] = edge * 0.93
    tape = Image.fromarray((ta * 255).astype(np.uint8))
    td = ImageDraw.Draw(tape)
    td.text((40, 4), '2071', font=ImageFont.truetype(os.path.join(FONTS, 'notas', 'Caveat.ttf'), 96), fill=(32, 36, 70, 235))
    tape = tape.rotate(-6, resample=Image.BICUBIC, expand=True)
    img.alpha_composite(tape, (690, 290))
    # laminado: brillo diagonal, roces y un poco de mugre en los bordes
    arr = np.asarray(img).astype(np.float32) / 255
    yy3, xx3 = np.mgrid[0:H, 0:W]
    glare = np.clip(1 - np.abs((xx3 - yy3 * 1.4) - 260) / 180, 0, 1) * 0.1
    arr[..., :3] = np.clip(arr[..., :3] + glare[..., None], 0, 1)
    edge_d = 1 - rrect_mask(W, H, (14, 14, W - 15, H - 15), 34)
    arr[..., :3] *= 1 - (edge_d * 0.25 + blur_noise(H, W, 40, 30) * 0.06)[..., None]
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    scratches(img, (10, 10, W - 10, H - 10), 35, (1, 1, 1), 0.06, 70)
    img.putalpha(Image.fromarray((m * 255).astype(np.uint8)))
    img.save(os.path.join(OUT, 'credencial.png'))


keypad()
card()
print('ui lista', OUT)


def gps_device():
    """(23-11) GPS de faena para el menu principal: carcasa de policarbonato con sobremoldeo de goma negra y
    esquinas naranjas, antena, tornillos, cuatro botones, rejilla del parlante, logo y roces. La pantalla queda
    transparente (rect 30,90 - 300,330 en unidades de UI) para dibujar el menu encima."""
    S = 3
    UW, UH = 330, 420
    W, H = UW * S, UH * S
    a = np.zeros((H, W, 4), np.float32)
    body = rrect_mask(W, H, (0, 60, W - 1, H - 1), 40 * S)
    ant = rrect_mask(W, H, (W - 92 * S, 0, W - 62 * S, 90 * S), 10 * S)
    m = np.maximum(body, ant)
    g = np.linspace(0, 1, H)[:, None] * np.ones((1, W))
    rub = 0.07 + 0.03 * (1 - g) + 0.025 * blur_noise(H, W, 3, 1)
    col = np.stack([rub, rub, rub * 1.05], -1)
    # esquinas naranjas de goma (proteccion contra golpes)
    for (x0, y0) in ((0, 60), (W - 70 * S, 60), (0, H - 70 * S), (W - 70 * S, H - 70 * S)):
        cm = rrect_mask(W, H, (x0, y0, x0 + 70 * S, y0 + 70 * S), 30 * S) * body
        orng = np.stack([0.75 + 0.1 * (1 - g), 0.33 + 0.05 * (1 - g), 0.06 + 0 * g], -1) * (0.9 + 0.1 * blur_noise(H, W, 4, 1))[..., None]
        col = col * (1 - cm[..., None]) + orng * cm[..., None]
    # bisel interior y brillo de borde
    inner = rrect_mask(W, H, (10 * S, 60 + 10 * S, W - 10 * S, H - 10 * S), 32 * S)
    rim = np.clip(body - inner, 0, 1)
    col = col + rim[..., None] * 0.06
    compose(a, col, m)
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img, 'RGBA')
    # marco de la pantalla hundido
    sx0, sy0, sx1, sy1 = 30 * S, 90 * S, 300 * S, 330 * S
    d.rounded_rectangle((sx0 - 14, sy0 - 14, sx1 + 14, sy1 + 14), 18, fill=(14, 14, 16, 255))
    d.rounded_rectangle((sx0 - 5, sy0 - 5, sx1 + 5, sy1 + 5), 10, fill=(4, 5, 6, 255))
    d.rounded_rectangle((sx0, sy0, sx1, sy1), 6, fill=(0, 0, 0, 0))
    # rotulos
    d.text((34 * S, 66 * S), 'SB-NAV 4', font=F(16 * S, 'Bold'), fill=(210, 210, 205, 230))
    d.text((112 * S, 70 * S), 'NAVEGADOR SUBTERRÁNEO · IP67', font=F(9 * S), fill=(150, 150, 145, 200))
    # botones (4 abajo) con sobremoldeo
    for i, lab in enumerate(['▲', '▼', 'OK', 'ESC']):
        bx = 40 * S + i * 66 * S
        by = 352 * S
        d.rounded_rectangle((bx - 4, by - 4 + 6, bx + 52 * S + 4, by + 30 * S + 10), 22, fill=(0, 0, 0, 150))
        d.rounded_rectangle((bx, by, bx + 52 * S, by + 30 * S), 20, fill=(48, 48, 52, 255), outline=(80, 80, 85, 255), width=3)
        f = F(13 * S, 'Bold')
        tw = d.textlength(lab, font=f) if lab not in ('▲', '▼') else 0
        if lab == '▲':
            cx, cy = bx + 26 * S, by + 15 * S
            d.polygon([(cx, cy - 18), (cx - 20, cy + 12), (cx + 20, cy + 12)], fill=(200, 200, 195, 255))
        elif lab == '▼':
            cx, cy = bx + 26 * S, by + 15 * S
            d.polygon([(cx, cy + 18), (cx - 20, cy - 12), (cx + 20, cy - 12)], fill=(200, 200, 195, 255))
        else:
            d.text((bx + (52 * S - tw) / 2, by + 5 * S), lab, font=f, fill=(200, 200, 195, 255))
    # rejilla del parlante y LED
    for k in range(6):
        d.rounded_rectangle((W // 2 - 40 * S + k * 14 * S, 398 * S, W // 2 - 32 * S + k * 14 * S, 402 * S), 4, fill=(5, 5, 6, 255))
    d.ellipse((W - 60 * S, 66 * S, W - 52 * S, 74 * S), fill=(30, 10, 8, 255))
    img = Image.fromarray(np.asarray(img))
    for (x, y) in ((22, 84), (UW - 22, 84), (22, UH - 18), (UW - 22, UH - 18)):
        img = screw(img, x * S, y * S, 4.5 * S)
    scratches(img, (10, 70, W - 10, H - 10), 18, (0.6, 0.6, 0.6), 0.04, 50)
    # barro seco en la parte de abajo
    arr = np.asarray(img).astype(np.float32) / 255
    dirt = blur_noise(H, W, 20, 8) * np.clip(np.linspace(-1.4, 1.0, H), 0, 1)[:, None]
    arr[..., :3] = arr[..., :3] * (1 - dirt[..., None] * 0.5) + np.array([0.18, 0.14, 0.1]) * dirt[..., None] * 0.5
    Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, 'gps_device.png'))
    # plano de la mina para el fondo de la pantalla (lineas ambar tenues)
    MW, MH = 810, 720
    mp = Image.new('RGBA', (MW, MH), (0, 0, 0, 0))
    md = ImageDraw.Draw(mp, 'RGBA')
    pts = [(60, 640), (60, 420), (230, 420), (230, 200), (520, 200), (520, 90), (760, 90)]
    for w_, al in ((26, 40), (14, 90)):
        md.line(pts, fill=(175, 214, 228, al), width=w_, joint='curve')
        md.line([(230, 300), (420, 300), (420, 520), (700, 520)], fill=(175, 214, 228, al), width=w_, joint='curve')
        md.line([(520, 200), (700, 330)], fill=(175, 214, 228, al), width=w_)
    for x in range(0, MW, 45):
        md.line((x, 0, x, MH), fill=(175, 214, 228, 12))
    for y in range(0, MH, 45):
        md.line((0, y, MW, y), fill=(175, 214, 228, 12))
    for (x, y, t) in ((60, 640, 'PIQUE'), (230, 420, 'G-3'), (520, 90, 'G-7'), (700, 520, 'TALLER'), (700, 330, 'FRENTE')):
        md.ellipse((x - 8, y - 8, x + 8, y + 8), outline=(175, 214, 228, 140), width=3)
        md.text((x + 14, y - 14), t, font=F(22), fill=(175, 214, 228, 120))
    mp.save(os.path.join(OUT, 'gps_mapa.png'))



def analizador():
    """(23-11) Detector multigas MX-4 para la esquina de la pantalla (pedido: "mas metalico, como un objeto").
    Carcasa de aluminio anodizado gris oscuro cepillado con bisel mecanizado brillante, grips laterales de goma,
    4 tornillos torx, dos lentes rojos de alarma (apagados: vidrio rojo oscuro), LED verde, rejilla de sensores
    abajo y rotulo grabado. Pantalla transparente: rect 12,20 - 158,96 en unidades de UI (S = 4 px)."""
    S = 4
    UW, UH = 170, 122
    W, H = UW * S, UH * S
    a = np.zeros((H, W, 4), np.float32)
    body = rrect_mask(W, H, (0, 0, W - 1, H - 1), 16 * S)
    lum = brushed(H, W, 0.26, 0.07)
    g = np.linspace(1, 0, H)[:, None] * np.ones((1, W))
    lum = lum + g * 0.06
    col = np.stack([lum, lum * 1.01, lum * 1.04], -1)
    # grips de goma en los costados
    for x0 in (0, W - 9 * S):
        gm = rrect_mask(W, H, (x0, 14 * S, x0 + 9 * S, H - 14 * S), 4 * S)
        rub = 0.06 + 0.02 * blur_noise(H, W, 3, 1)
        col = col * (1 - gm[..., None]) + np.stack([rub] * 3, -1) * gm[..., None]
    # bisel mecanizado: borde brillante arriba-izquierda, oscuro abajo-derecha
    inner = rrect_mask(W, H, (3 * S, 3 * S, W - 3 * S, H - 3 * S), 13 * S)
    rim = np.clip(body - inner, 0, 1)
    light = np.clip((1 - np.linspace(0, 1, W))[None, :] * 0.5 + g * 0.5, 0, 1)
    col = col + rim[..., None] * (light[..., None] * 0.35 - 0.08)
    compose(a, col, body)
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img, 'RGBA')
    # marco de la pantalla: rebaje negro con chaflan claro
    sx0, sy0, sx1, sy1 = 12 * S, 20 * S, 158 * S, 96 * S
    d.rounded_rectangle((sx0 - 9, sy0 - 9, sx1 + 9, sy1 + 9), 14, fill=(150, 152, 155, 255))
    d.rounded_rectangle((sx0 - 6, sy0 - 6, sx1 + 6, sy1 + 6), 12, fill=(10, 11, 12, 255))
    d.rounded_rectangle((sx0, sy0, sx1, sy1), 6, fill=(0, 0, 0, 0))
    # lentes de alarma (vidrio rojo oscuro con reflejo)
    for cx in (52 * S, 118 * S):
        d.rounded_rectangle((cx - 16 * S, 6 * S, cx + 16 * S, 14 * S), 4 * S, fill=(20, 8, 8, 255))
        d.rounded_rectangle((cx - 15 * S, 7 * S, cx + 15 * S, 13 * S), 3 * S, fill=(70, 12, 10, 255))
        d.rounded_rectangle((cx - 12 * S, 7.5 * S, cx + 2 * S, 9 * S), 2 * S, fill=(255, 200, 190, 50))
    # LED verde (apagado) y rotulo grabado
    d.ellipse((150 * S, 8 * S, 156 * S, 14 * S), fill=(8, 22, 10, 255), outline=(120, 125, 128, 255), width=2)
    d.text((16 * S + 2, 99 * S + 2), 'MX-4', font=F(8 * S, 'Bold'), fill=(5, 5, 6, 200))
    d.text((16 * S, 99 * S), 'MX-4', font=F(8 * S, 'Bold'), fill=(190, 192, 195, 235))
    d.text((40 * S, 101 * S), 'DETECTOR MULTIGAS · Ex ia I Ma · IP68', font=F(5 * S, 'SemiBold'), fill=(175, 178, 180, 170))
    # rejilla de los sensores (agujeros con sombra)
    for k in range(9):
        x = 46 * S + k * 9 * S
        d.ellipse((x - 2.5 * S, 109 * S, x + 2.5 * S, 114 * S), fill=(6, 6, 7, 255), outline=(170, 172, 175, 120), width=2)
    # tecla de encendido
    d.rounded_rectangle((136 * S, 106 * S, 152 * S, 115 * S), 4 * S, fill=(18, 18, 20, 255), outline=(150, 150, 152, 160), width=2)
    for (x, y) in ((8, 8), (UW - 8, 8), (8, UH - 8), (UW - 8, UH - 8)):
        img = screw(img, x * S, y * S, 3.2 * S)
    scratches(img, (10, 10, W - 10, H - 10), 26, (0.8, 0.8, 0.8), 0.022, 26)
    # roce y polvo en los bordes
    arr = np.asarray(img).astype(np.float32) / 255
    dirt = blur_noise(H, W, 16, 6) * (1 - inner) * 0.6 + blur_noise(H, W, 30, 10) * 0.15
    arr[..., :3] = arr[..., :3] * (1 - dirt[..., None] * 0.35) + np.array([0.2, 0.17, 0.13]) * dirt[..., None] * 0.35
    Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, 'analizador.png'))


analizador()
print('analizador listo')

gps_device()
print('gps listo')
