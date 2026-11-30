"""(23-11) Silbido de la picota al cortar el aire (golpe que no pega en nada). Antes sonaba el cierre de la
mochila. Ruido blanco por un filtro pasabanda que barre de grave a agudo y vuelve (la cabeza de acero pasa
frente a la oreja), envolvente con ataque suave. Sintetizado aqui: sin licencias de terceros.
Uso: python tools/make_swing.py  -> godot/audio/swing_0.wav .. swing_2.wav
"""
import os
import wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 44100


def swing(seed, dur=0.34, f0=380.0, f1=1900.0):
    rng = np.random.default_rng(seed)
    n = int(SR * dur)
    t = np.arange(n) / SR
    x = rng.standard_normal(n)
    # frecuencia central: sube rapido hasta el paso frente a la oreja y baja
    k = t / dur
    fc = f0 + (f1 - f0) * np.sin(np.pi * np.clip(k * 1.1, 0, 1)) ** 1.5
    # pasabanda de 2 polos con coeficientes variables (resonador)
    y = np.zeros(n)
    y1 = y2 = 0.0
    q = 2.2
    for i in range(n):
        w = 2 * np.pi * fc[i] / SR
        r = np.exp(-w / (2 * q))
        a1 = -2 * r * np.cos(w)
        a2 = r * r
        g = (1 - r * r) * 0.5
        v = g * x[i] - a1 * y1 - a2 * y2
        y2, y1 = y1, v
        y[i] = v
    env = np.sin(np.pi * np.clip(k, 0, 1)) ** 2.2
    env *= 1.0 - 0.3 * k
    y *= env
    # un poco de aire grave debajo (el mango)
    lo = np.convolve(x, np.ones(80) / 80, mode='same') * env * 0.35
    y = y + lo
    y = y / (np.max(np.abs(y)) + 1e-9) * 0.7
    return (y * 32767).astype(np.int16)


for i, (s, d, a, b) in enumerate(((1, 0.34, 380, 1900), (2, 0.3, 420, 2200), (3, 0.37, 340, 1700))):
    out = os.path.join(ROOT, 'godot', 'audio', 'swing_%d.wav' % i)
    with wave.open(out, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(swing(s, d, a, b).tobytes())
    print(out)
