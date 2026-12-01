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


def make_all(out):
    os.makedirs(out, exist_ok=True)
    N = 1024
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
    rgba = np.stack([val, val, val, alpha], -1)
    save(rgba, os.path.join(out, 'feather_albedo.png'))
    save(normal_map(barbs * 0.25 + rachis * 1.0 - d * 1.5, 5.0), os.path.join(out, 'feather_normal.png'))
