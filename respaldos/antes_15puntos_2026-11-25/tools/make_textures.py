"""Texturas procedurales en mosaico para Beriloz (se ejecuta dentro de Blender, usa su numpy)."""
import bpy, os
import numpy as np


def fnoise(n, beta, seed, ax=1.0, ay=1.0, m=None):
    """Ruido fractal periodico (filtrado 1/f^beta en frecuencia). ay>1 estira los rasgos a lo largo de v."""
    m = m or n
    rng = np.random.default_rng(seed)
    F = np.fft.fft2(rng.standard_normal((m, n)))
    fy = np.fft.fftfreq(m)[:, None] * ay
    fx = np.fft.fftfreq(n)[None, :] * ax
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1
    F = F / f ** beta
    F[0, 0] = 0
    r = np.real(np.fft.ifft2(F))
    return (r - r.min()) / (r.max() - r.min())


def normal_map(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(dx * dx + dy * dy + 1)
    return np.stack([-dx / l * .5 + .5, -dy / l * .5 + .5, 1 / l * .5 + .5], -1)


def save(arr, path):
    h, w = arr.shape[:2]
    if arr.shape[2] == 3:
        arr = np.concatenate([arr, np.ones((h, w, 1))], -1)
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    img.pixels.foreach_set(np.clip(arr, 0, 1).astype(np.float32).ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def sm(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


RES = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'RECURSOS', 'texturas')


def load(rel, size, rep=1):
    """Imagen de RECURSOS/texturas (CC0) como array (alto, ancho, 4) en el orden de pixeles de Blender, reescalada a
    size/rep y repetida rep x rep (mosaico). None si el archivo no esta (el pipeline sigue con lo procedural)."""
    p = os.path.join(RES, rel)
    if not os.path.exists(p):
        print('[texturas] falta', rel, '- se usa solo lo procedural')
        return None
    im = bpy.data.images.load(p)
    t = size // rep
    im.scale(t, t)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(t, t, 4)
    bpy.data.images.remove(im)
    return np.tile(a, (rep + 1, rep + 1, 1))[:size, :size] if rep > 1 else a


def lum(a):
    return a[..., 0] * 0.3 + a[..., 1] * 0.55 + a[..., 2] * 0.15


def stain_mask(a):
    """Mascara 0..1 de una mancha del paquete de terror: solo lo que es MAS OSCURO que el fondo de esa imagen (varias
    traen fondo gris opaco; medir oscuridad absoluta pintaba la textura entera)."""
    L = lum(a)
    al = a[..., 3]
    bg = np.median(L[al > 0.5]) if (al > 0.5).any() else 1.0
    return np.clip(al * (bg - L) / max(bg * 0.6, 0.05), 0, 1)


def make_all(out):
    os.makedirs(out, exist_ok=True)
    N = 1024
    # texturas CC0 descargadas (ver RECURSOS/texturas/LICENCIAS.txt)
    st_drip = [load(f'horror_sbs/512x512/Stains/Horror_Stain_{i:02d}-512x512.png', N) for i in (10, 11, 12)]
    st_blot = [load(f'horror_sbs/512x512/Stains/Horror_Stain_{i:02d}-512x512.png', N) for i in (1, 2, 3)]
    st_grime = load('horror_sbs/512x512/Stains/Horror_Stain_07-512x512.png', N)
    # ---------------- hueso: poros, grietas, manchas
    base = fnoise(N, 1.7, 1)
    fine = fnoise(N, 0.9, 2)
    crack = 1 - sm(np.abs(fnoise(N, 2.1, 3) - 0.5), 0.0, 0.012)
    crack2 = 1 - sm(np.abs(fnoise(N, 1.8, 4) - 0.5), 0.0, 0.006)
    cracks = np.clip(crack + 0.6 * crack2, 0, 1)
    pores = sm(fnoise(N, 0.6, 5), 0.72, 0.8)
    stain = sm(fnoise(N, 2.6, 6), 0.45, 0.8)
    blood = sm(fnoise(N, 2.2, 7), 0.78, 0.86) * (0.5 + 0.5 * fine)
    val = (0.80 + 0.20 * base) * (0.92 + 0.08 * fine) * (1 - 0.55 * cracks) * (1 - 0.3 * pores)
    rgb = np.stack([val * (1 - 0.10 * stain), val * (1 - 0.24 * stain), val * (1 - 0.42 * stain)], -1)
    bl = np.array([0.36, 0.05, 0.04])
    rgb = rgb * (1 - 0.8 * blood[..., None]) + bl * 0.8 * blood[..., None]
    # sangre corrida y costras reales (paquete CC0 de Screaming Brain Studios): chorreados verticales + manchas secas
    dried = np.array([0.30, 0.045, 0.035])
    if all(s is not None for s in st_drip):
        patch = sm(fnoise(N, 2.4, 31), 0.55, 0.75)        # parches grandes: que no se repita como bandas en los tubos
        drip = np.clip(sum(stain_mask(s) for s in st_drip) / 3, 0, 1)
        drip = drip * patch * (0.6 + 0.4 * fine)
        rgb = rgb * (1 - 0.6 * drip[..., None]) + dried * 0.6 * drip[..., None]
    if all(s is not None for s in st_blot):
        blot = np.clip(sum(np.roll(stain_mask(s), (k * 300, k * 170), (0, 1)) for k, s in enumerate(st_blot)) * 0.5, 0, 1)
        blot = blot * sm(fnoise(N, 2.2, 32), 0.5, 0.7)
        rgb = rgb * (1 - 0.55 * blot[..., None]) + dried * 0.45 * blot[..., None]
    save(rgb, os.path.join(out, 'bone_albedo.png'))
    hgt = base * 0.6 + fine * 0.12 - cracks * 0.5 - pores * 0.25
    save(normal_map(hgt, 14.0), os.path.join(out, 'bone_normal.png'))
    # ---------------- fibras (musculo, caparazon, cabello): vetas a lo largo de v
    fib = fnoise(N, 1.25, 11, ay=18)
    fib2 = fnoise(N, 0.8, 12, ay=40)
    big = fnoise(N, 2.0, 13, ay=3)
    h = 0.6 * fib + 0.25 * fib2 + 0.3 * big
    h = (h - h.min()) / (h.max() - h.min())
    val = 0.45 + 0.75 * h
    save(np.stack([val, val, val], -1), os.path.join(out, 'fiber_albedo.png'))
    save(normal_map(h, 22.0), os.path.join(out, 'fiber_normal.png'))
    # ---------------- piel/caparazon: poro y grano de cuero real (ambientCG Leather030, CC0) + fibras musculares
    lc = load('Leather030/Leather030_2K-JPG_Color.jpg', N, 3)
    ln = load('Leather030/Leather030_2K-JPG_NormalGL.jpg', N, 3)
    if lc is not None and ln is not None:
        g = lum(lc)
        g = (g - g.mean()) / (g.std() + 1e-6)
        val = np.clip(0.88 + 0.10 * g, 0.55, 1.1) * (0.82 + 0.25 * h)      # detalle centrado en ~1: manda el color por vertice
        save(np.stack([val, val, val], -1), os.path.join(out, 'skin_albedo.png'))
        fn = normal_map(h, 16.0)
        nn = ln[..., :3] * 2 - 1
        fv = fn * 2 - 1
        mix = np.stack([nn[..., 0] + fv[..., 0], nn[..., 1] + fv[..., 1], nn[..., 2] * fv[..., 2]], -1)   # mezcla tipo "whiteout"
        mix /= np.linalg.norm(mix, axis=-1, keepdims=True)
        save(mix * 0.5 + 0.5, os.path.join(out, 'skin_normal.png'))
    else:
        save(np.stack([val, val, val], -1), os.path.join(out, 'skin_albedo.png'))
        save(normal_map(h, 22.0), os.path.join(out, 'skin_normal.png'))
    # ---------------- mascara: porcelana blanca lisa con sangre (UV propia: u de lado a lado, v de abajo hacia los ojos)
    M = 1024
    porc = fnoise(M, 2.2, 41)
    rgb = np.stack([0.93 + 0.03 * porc, 0.92 + 0.03 * porc, 0.90 + 0.03 * porc], -1)
    hgt = np.zeros((M, M))
    fresh, dry = np.array([0.42, 0.02, 0.025]), np.array([0.24, 0.025, 0.02])
    sp = load('sangre_oga/blood_splatter.png', M)
    d10 = load('horror_sbs/512x512/Stains/Horror_Stain_10-512x512.png', M)
    b1 = load('horror_sbs/512x512/Stains/Horror_Stain_01-512x512.png', M)
    b2 = load('horror_sbs/512x512/Stains/Horror_Stain_02-512x512.png', M)
    vv = (np.arange(M)[:, None] + 0.5) / M
    uu = (np.arange(M)[None, :] + 0.5) / M
    layers = []
    if d10 is not None:      # lagrimas de sangre que bajan desde el borde de los ojos (v alto) por las mejillas
        tear = stain_mask(d10) * sm(vv, 0.35, 0.75) * (sm(np.abs(uu - 0.5), 0.12, 0.2) * (1 - sm(np.abs(uu - 0.5), 0.33, 0.42)))
        layers.append((np.clip(tear * 1.3, 0, 1), fresh, 0.85))
    if b1 is not None and b2 is not None:   # costras sobre la boca y un lado del pico
        blot = np.roll(stain_mask(b1), (-int(M * 0.22), 0), (0, 1)) * 0.9 + np.roll(stain_mask(b2), (-int(M * 0.3), int(M * 0.18)), (0, 1)) * 0.7
        layers.append((np.clip(blot, 0, 1) * (1 - sm(vv, 0.55, 0.8)), dry, 0.8))
    if sp is not None:       # salpicadura fina (OpenGameArt, CC0): su alfa es la forma
        spm = np.roll(sp[..., 3], (int(M * 0.05), -int(M * 0.12)), (0, 1))
        for _ in range(6):        # es pixel art: se desenfoca y se vuelve a recortar con borde suave (sin escalones)
            spm = (spm * 2 + np.roll(spm, 1, 0) + np.roll(spm, -1, 0) + np.roll(spm, 1, 1) + np.roll(spm, -1, 1)) / 6
        spm = sm(spm, 0.3, 0.6)
        layers.append((np.clip(spm, 0, 1), fresh, 0.9))
    for m_, col, k in layers:
        rgb = rgb * (1 - k * m_[..., None]) + col * k * m_[..., None]
        hgt = hgt + m_ * 0.4
    save(rgb, os.path.join(out, 'mask_albedo.png'))
    save(normal_map(hgt + porc * 0.05, 2.0), os.path.join(out, 'mask_normal.png'))
    # ---------------- pluma: forma con alfa, raquis y barbas
    W, H = 256, 1024
    v = (np.arange(H)[:, None] + 0.5) / H
    u = (np.arange(W)[None, :] + 0.5) / W
    d = np.abs(u - 0.5)
    half = 0.47 * np.clip(v / 0.10, 0, 1) ** 0.6 * (1 - np.clip((v - 0.55) / 0.45, 0, 1) ** 2.2)
    s = v - d * 0.9                                  # coordenada a lo largo de la barba
    rng = np.random.default_rng(21)
    notch_src = rng.random(400)
    idx = np.clip((s * 60 + 100).astype(int), 0, 399)
    notch = (notch_src[idx] > 0.80) & (d > half * 0.45) & (((s * 60 + 100) % 1.0) < 0.35)
    alpha = ((d < half) & ~notch).astype(float)
    barbs = 0.5 + 0.5 * np.sin(s * 2 * np.pi * 55 + 6 * fnoise(W, 2.0, 22, m=H))
    rachis = 1 - sm(d, 0.0, 0.03)
    mott = fnoise(W, 1.6, 23, m=H)
    val = (0.62 + 0.38 * barbs) * (0.8 + 0.2 * mott) * (1 - 0.6 * sm(d / np.maximum(half, 1e-3), 0.45, 1.0))
    val = val * (1 - 0.7 * rachis) + 0.7 * rachis * 0.35
    rgb = np.stack([val, val, val], -1)
    # sangre que corre hacia la punta y suciedad fina (paquete CC0); v crece hacia la punta de la pluma
    drip = load('horror_sbs/512x512/Stains/Horror_Stain_11-512x512.png', H)
    grime = load('horror_sbs/512x512/Stains/Horror_Stain_07-512x512.png', H)
    if drip is not None:
        dm = stain_mask(drip)[:, :W] * sm(v, 0.55, 0.95)
        rgb = rgb * (1 - 0.4 * dm[..., None]) + np.array([0.33, 0.04, 0.04]) * 0.4 * dm[..., None]
    if grime is not None:
        rgb = rgb * (1 - 0.25 * stain_mask(grime)[:, :W, None])
    rgba = np.concatenate([rgb, alpha[..., None]], -1)
    save(rgba, os.path.join(out, 'feather_albedo.png'))
    save(normal_map(barbs * 0.25 + rachis * 1.0 - d * 1.5, 5.0), os.path.join(out, 'feather_normal.png'))
