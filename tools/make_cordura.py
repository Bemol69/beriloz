"""Textura de nylon Cordura 1000D para la mochila (godot/textures/env/cordura.png y cordura_n.png).

Se genera desde cero (sin recursos de terceros): tejido de cesta 2x2 con hilos gruesos, variacion de tono
por hilo, manchas suaves de uso y roces mas claros. Todo es periodico (ruido filtrado por FFT y patrones con
np.roll), asi la textura se repite sin costuras en la proyeccion triplanar de Godot.
Uso: python tools/make_cordura.py
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'godot', 'textures', 'env')
N = 1024
rng = np.random.default_rng(1000)


def fnoise(scale, power=2.0):
    """Ruido periodico: ruido blanco filtrado en frecuencia (1/f^power), normalizado a 0..1."""
    w = rng.standard_normal((N, N))
    fx = np.fft.fftfreq(N)[:, None]
    fy = np.fft.fftfreq(N)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    filt = 1.0 / (1.0 + (f * scale) ** power)
    filt[0, 0] = 0.0
    r = np.real(np.fft.ifft2(np.fft.fft2(w) * filt))
    r -= r.min()
    return r / r.max()


# --- tejido de cesta: cada celda de 8 px tiene dos hilos paralelos; las celdas alternan trama y urdimbre
P = 8
y, x = np.mgrid[0:N, 0:N]
cell = ((x // P) + (y // P)) % 2
u = (x % P) / P
v = (y % P) / P
# perfil redondeado de cada hilo (dos hilos por celda): 1 al centro, 0 en el borde
thread_h = np.where(cell == 0, np.abs(np.sin(np.pi * 2 * u)), np.abs(np.sin(np.pi * 2 * v)))
# el hilo se hunde donde pasa bajo el cruzado (extremos de la celda en su direccion)
along = np.where(cell == 0, v, u)
dip = 0.75 + 0.25 * np.sin(np.pi * along)
height = thread_h ** 0.6 * dip

# variacion por hilo (cada hilo tiene un tono algo distinto, como el nylon tenido)
tid = np.where(cell == 0, (x // (P // 2)) * 7919 + (y // P) * 104729, (y // (P // 2)) * 7919 + (x // P) * 104729 + 13)
tone = ((tid * 2654435761) % 1000) / 1000.0

mott = fnoise(18.0)                   # manchas grandes de tenido y suciedad
mid = fnoise(60.0, 2.5)               # manchas medianas
scuff = fnoise(5.0, 1.6)              # roces finos

base = 0.50 + 0.10 * (height - 0.5) + 0.035 * (tone - 0.5)
base *= 0.90 + 0.16 * (mott - 0.5) * 2.0 * 0.5 + 0.06 * (mid - 0.5)
# roces: zonas donde el nylon esta mas gastado y claro (solo en lo alto del tejido)
wear = np.clip((scuff - 0.72) * 4.0, 0.0, 1.0) * np.clip((mid - 0.45) * 3.0, 0.0, 1.0)
base += wear * 0.10 * height
# polvo en los valles del tejido
dust = np.clip((mott - 0.55) * 2.5, 0.0, 1.0) * (1.0 - height) * 0.06
base += dust
base = np.clip(base, 0.0, 1.0)

# color: gris neutro con un leve dejo calido de polvo (el tono lo pone el material en Godot)
rgb = np.stack([base * 1.02 + dust * 0.4, base * 1.0 + dust * 0.3, base * 0.96 + dust * 0.1], -1)
rgb = np.clip(rgb, 0, 1)
Image.fromarray((rgb * 255).astype(np.uint8), 'RGB').save(os.path.join(OUT, 'cordura.png'))

# normal: gradiente periodico de la altura (tejido + un poco de las manchas)
h = height * 1.0 + mid * 0.6 + scuff * 0.15
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
s = 2.2
nx, ny, nz = -gx * s, gy * s, np.ones_like(h)
ln = np.sqrt(nx * nx + ny * ny + nz * nz)
nrm = np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5
Image.fromarray((nrm * 255).astype(np.uint8), 'RGB').save(os.path.join(OUT, 'cordura_n.png'))
print('cordura.png y cordura_n.png en', OUT)
