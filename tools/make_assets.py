import sys
"""Prepara los recursos del juego a partir de RECURSOS/ (python del sistema + ffmpeg):
 - pisadas mezcladas (roca, concreto, barro, agua, monstruo) en godot/audio/
 - musica y sonidos de interfaz copiados con nombres simples
 - iconos con transparencia
 - texturas realistas en mosaico (roca, concreto, barro, oxido, madera) en godot/textures/env/
Uso: python tools/make_assets.py
"""
import os, shutil, subprocess, wave
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'RECURSOS')
AUD = os.path.join(ROOT, 'godot', 'audio')
TEX = os.path.join(ROOT, 'godot', 'textures', 'env')
ICO = os.path.join(ROOT, 'godot', 'textures', 'icons')
for d in (AUD, TEX, ICO):
    os.makedirs(d, exist_ok=True)
SR = 44100
rng = np.random.default_rng(12)


# ------------------------------------------------------------------ audio
def load(name):
    p = subprocess.run(['ffmpeg', '-v', 'error', '-i', os.path.join(RES, name), '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'],
                       capture_output=True, check=True)
    return np.frombuffer(p.stdout, dtype=np.float32).astype(np.float64)


def save_wav(name, a, peak=0.85):
    a = a / (np.max(np.abs(a)) + 1e-9) * peak
    with wave.open(os.path.join(AUD, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((a * 32767).astype(np.int16).tobytes())


def fade(a, n_in=64, n_out=2500):
    a = a.copy()
    a[:n_in] *= np.linspace(0, 1, n_in)
    n_out = min(n_out, len(a))
    a[-n_out:] *= np.linspace(1, 0, n_out) ** 1.5
    return a


def lowpass(a, k):
    out = np.empty_like(a); y = 0.0
    for i, v in enumerate(a):
        y += (v - y) * k
        out[i] = y
    return out


def resample(a, factor):          # factor < 1 -> mas grave y largo
    idx = np.arange(0, len(a) - 1, factor)
    return np.interp(idx, np.arange(len(a)), a)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def slice_steps(a, count, length=0.34):
    win = int(SR * 0.02)
    env = np.sqrt(np.convolve(a * a, np.ones(win) / win, mode='same'))
    thr = np.percentile(env, 90) * 0.6
    gap = int(SR * 0.38)
    peaks = []
    i = int(SR * 2)
    while i < len(env) - int(SR * 2):
        if env[i] > thr and env[i] == env[max(0, i - win):i + win].max():
            peaks.append(i); i += gap
        else:
            i += 1
    peaks = sorted(peaks, key=lambda p: -env[p])[:count * 2]
    rng.shuffle(peaks)
    out = []
    for p in peaks[:count]:
        s = max(0, p - int(SR * 0.04))
        out.append(fade(a[s:s + int(SR * length)]))
    return out


def squelch(dur=0.32):
    t = np.arange(int(SR * dur)) / SR
    n = lowpass(rng.uniform(-1, 1, len(t)), 0.06)
    wob = np.sin(2 * np.pi * (140 - 260 * t) * t) * 0.5
    env = np.minimum(1, t / 0.05) * np.exp(-t * 9)
    return (n * 3.0 + wob) * env


def splash(dur=0.45):
    t = np.arange(int(SR * dur)) / SR
    n = rng.uniform(-1, 1, len(t))
    hp = n - lowpass(n, 0.15)
    body = lowpass(n, 0.03) * 2.5
    env = np.minimum(1, t / 0.02) * np.exp(-t * 7)
    return (hp * 0.6 + body) * env


def make_audio():
    for src, dst in (('Musica para el prologo.mp3', 'prologo.mp3'), ('Primera Zona.mp3', 'zona1.mp3'),
                     ('Conseguir gps.mp3', 'gps.mp3'), ('Notificacion.mp3', 'notif.mp3'),
                     ('Nuevo Objeto (no recurso como comida o herramientas).mp3', 'nuevo_objeto.mp3'),
                     ('moverte en el inventario de la mochila.mp3', 'inv_move.mp3'),
                     ('objeto creado con exito.mp3', 'craft_ok.mp3'), ('volver atras.mp3', 'volver.mp3')):
        shutil.copyfile(os.path.join(RES, src), os.path.join(AUD, dst))
    dirt = [fade(load(f'joentnt-walk-on-dirt-{i}-29198{i}.mp3')) for i in (1, 2, 3)]
    gravel = slice_steps(load('freesound_community-walking-on-the-gravel-by-the-canal-54578.mp3'), 6)
    print('pasos de grava recortados:', len(gravel))
    for i in range(6):          # roca: grava + un poco de tierra debajo
        save_wav(f'step_rock_{i}.wav', mix(gravel[i % len(gravel)], lowpass(dirt[i % 3], 0.2) * 0.5))
    for i in range(4):          # concreto: golpe seco y corto
        d = dirt[i % 3][:int(SR * 0.16)]
        t = np.arange(len(d)) / SR
        save_wav(f'step_conc_{i}.wav', fade((d - lowpass(d, 0.08)) * np.exp(-t * 22) + np.sin(2 * np.pi * 110 * t) * np.exp(-t * 60) * 0.25, n_out=1500))
    # barro: el paso mojado del usuario, mas grave y apagado, sobre un golpe de tierra y una succion suave
    wet = fade(load('freesound_community-water-step-90358.mp3'), n_out=6000)
    for i, (pitch, lp) in enumerate(((0.62, 0.16), (0.70, 0.2), (0.78, 0.14), (0.66, 0.24))):
        body = lowpass(resample(wet, pitch), lp) * 1.6
        thud = lowpass(resample(dirt[i % 3], 0.7), 0.12) * 0.9
        suck = np.concatenate([np.zeros(int(SR * 0.09)), squelch(0.28) * 0.45])
        save_wav(f'step_mud_{i}.wav', fade(mix(body, thud, suck), n_out=5000))
    # agua: pasos reales vadeando agua profunda, recortados de la pista del usuario
    deep = slice_steps(load('agua hasta el torso.mp3'), 6, length=0.75)
    print('pasos de agua recortados:', len(deep))
    for i in range(6):
        save_wav(f'step_water_{i}.wav', fade(mix(deep[i % len(deep)], lowpass(deep[(i + 3) % len(deep)], 0.05) * 0.4), n_out=9000))
    for i in range(3):          # monstruo (para mas adelante): pesado y grave, con crujido oseo
        heavy = mix(resample(gravel[i], 0.55), resample(dirt[i], 0.5) * 1.2)
        t = np.arange(len(heavy)) / SR
        save_wav(f'step_monster_{i}.wav', heavy + np.sin(2 * np.pi * 48 * t) * np.exp(-t * 14) * 0.6 + np.sin(2 * np.pi * 1700 * t) * np.exp(-t * 180) * 0.15)
    make_audio_base(dirt, wet)


def loop_xfade(a, n=4000):
    """Hace un bucle sin clic: mezcla la cola con el comienzo."""
    body = a[:-n].copy()
    body[:n] = body[:n] * np.linspace(0, 1, n) + a[-n:] * np.linspace(1, 0, n)
    return body


def tone(t, f, amp=1.0):
    return np.sin(2 * np.pi * f * t) * amp


def make_robot_sfx():
    """Sonidos del robot (usuario, 2026-11-13) en RECURSOS/robot:
    - 'Robot Pisada': 10 pisadas metalicas -> robot_paso_0..9 (cortadas en cada golpe, cola corta).
    - 'Robot Caminando': zumbido del actuador de la pierna -> robot_motor (capa bajo cada paso).
    - 'Robot agachandose o manipulando cosas': hidraulica larga -> robot_manip_0..5 (tramos de 2,4 s con fundido)."""
    def ld(n):
        return load(os.path.join('robot', n))

    def fade(a, fi, fo):
        a = a.copy()
        ni, no = int(SR * fi), int(SR * fo)
        if ni:
            a[:ni] *= np.linspace(0, 1, ni)
        if no:
            a[-no:] *= np.linspace(1, 0, no) ** 1.5
        return a
    st = ld('Robot Pisada.mp3')
    env = np.convolve(np.abs(st), np.ones(int(SR * 0.01)) / (SR * 0.01), 'same')
    thr = env.max() * 0.12
    onsets, i = [], 0
    while i < len(env):
        if env[i] > thr:
            onsets.append(max(0, i - int(SR * 0.008)))
            i += int(SR * 0.4)
        else:
            i += 1
    for k, o in enumerate(onsets[:10]):
        save_wav('robot_paso_%d.wav' % k, fade(st[o:o + int(SR * 0.42)], 0.002, 0.12), peak=0.9)
    print('pisadas de robot:', min(10, len(onsets)))
    mo = ld('Robot Caminando.mp3')
    save_wav('robot_motor.wav', fade(mo, 0.005, 0.15), peak=0.8)
    ma = ld('Robot agachandose o manipulando cosas.mp3')
    for k, t0 in enumerate((0.2, 2.0, 6.5, 12.0, 17.5, 27.0)):
        a = ma[int(SR * t0):int(SR * (t0 + 2.4))]
        save_wav('robot_manip_%d.wav' % k, fade(a, 0.12, 0.5), peak=0.8)


# cortes de las voces (s), sacados de la transcripcion con marcas por palabra y de las pausas del audio
# robot -> (carpeta en RECURSOS/voces, archivo, cortes en s, estilo, semitonos)
# estilo 'liviano' = la voz elegida por el usuario con solo el parlante del casco (robot_voice_light);
# estilo 'pesado' = vocoder en notas + mascara (probado y descartado, se deja por si acaso)
VOICES = {
    'capataz': ('capataz2', 'capataz2_completo.mp3', [0.0, 1.83, 11.58, 15.58, 23.66, 28.8, None], 'liviano', -1),
    'topo': ('topo', 'topo_completo.mp3', [0.0, 4.3, 8.7, 13.08, 15.28, None], 'liviano', 1),
    'mula': ('mula', 'mula_completo.mp3', [0.0, 5.26, 11.23, 16.9, 24.41, 34.46, 41.43, None], 'liviano', -3),
}


def _peak(f, gain_db, q):
    """Biquad de pico (RBJ) para resonancias de cavidad."""
    A = 10 ** (gain_db / 40)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    b = np.array([1 + al * A, -2 * np.cos(w), 1 - al * A])
    a = np.array([1 + al / A, -2 * np.cos(w), 1 - al / A])
    return b / a[0], a / a[0]


def robot_vocoder(a, scale=(0, 3, 5, 7, 10), root=36.71, flat=0.3):
    """Zumbido de voz robotica clasica (vocoder): una portadora de diente de sierra que toma la entonacion de la voz
    pero SALTANDO DE NOTA EN NOTA (afinada a una escala menor pentatonica sobre Re), con la envolvente espectral
    de la voz encima. Las consonantes van con ruido para que se sigan entendiendo."""
    from scipy.signal import stft, istft
    N, H = 2048, 512
    # 1) altura por cuadro (autocorrelacion 45-260 Hz)
    nfr = 1 + (len(a) - N) // H
    f0 = np.zeros(max(nfr, 1)); voiced = np.zeros(max(nfr, 1))
    lo, hi = int(SR / 260), int(SR / 45)
    for i in range(nfr):
        fr = a[i * H:i * H + N] * np.hanning(N)
        e = fr @ fr
        if e < 1e-5:
            continue
        ac = np.correlate(fr, fr, 'full')[N - 1:]
        lag = lo + int(np.argmax(ac[lo:hi]))
        c = ac[lag] / (ac[0] + 1e-9)
        if c > 0.35:
            f0[i] = SR / lag; voiced[i] = min(1.0, (c - 0.35) / 0.3)
    # 2) afinar a notas de la escala; los cuadros sordos mantienen la ultima nota
    notes = np.array([root * 2 ** ((o * 12 + d) / 12) for o in range(0, 4) for d in scale])
    # voz "muerta": la entonacion se aplasta hacia el tono medio (flat = cuanto queda de la variacion humana)
    vf = f0[f0 > 0]
    center = float(np.exp(np.median(np.log(vf)))) if len(vf) else 90.0
    last = notes[np.argmin(np.abs(np.log(notes / center)))]
    q = np.zeros_like(f0)
    for i in range(len(f0)):
        if f0[i] > 0:
            ff = center * (f0[i] / center) ** flat
            last = notes[np.argmin(np.abs(np.log(notes / ff)))]
        q[i] = last
    # 3) portadora: diente de sierra que salta de nota (glissando de 25 ms) + ruido
    fs = np.interp(np.arange(len(a)), np.arange(len(q)) * H + N / 2, q)
    k = int(SR * 0.025)
    fs = np.convolve(fs, np.ones(k) / k, 'same')
    ph = np.cumsum(fs / SR) % 1.0
    saw = 2 * ph - 1
    noise = np.random.default_rng(7).standard_normal(len(a)) * 0.3
    vs = np.interp(np.arange(len(a)), np.arange(len(voiced)) * H + N / 2, voiced)
    car = saw * (0.35 + 0.65 * vs) + noise * (1 - vs) * 0.9 + noise * 0.08
    # 4) vocoder por STFT: envolvente suavizada de la voz x portadora blanqueada
    _, _, V = stft(a, SR, nperseg=1024, noverlap=768)
    _, _, C = stft(car, SR, nperseg=1024, noverlap=768)
    ker = np.ones(7) / 7
    sm_ = lambda m: np.apply_along_axis(lambda c: np.convolve(c, ker, 'same'), 0, m)
    env = sm_(np.abs(V))
    cw = C / (sm_(np.abs(C)) + 1e-6)
    _, y = istft(cw * env, SR, nperseg=1024, noverlap=768)
    y = y[:len(a)]
    if len(y) < len(a):
        y = np.pad(y, (0, len(a) - len(y)))
    return y / (np.max(np.abs(y)) + 1e-9) * np.max(np.abs(a))


# timbre por robot (cada uno con su parlante): anillo (Hz, mezcla), chapa (ms, realimentacion), cavidad (Hz, dB), banda
VOICE_TONE = {
    'capataz': dict(ring=80, ring_mix=0.10, comb=2.8, fb=0.45, cav=1100, cav_db=4.0, hp=120, lp=6500),
    # TOPO-3: tecnico chico y preciso; parlante pequeno y brillante, zumbido electronico mas agudo
    'topo': dict(ring=140, ring_mix=0.14, comb=1.6, fb=0.5, cav=1900, cav_db=5.0, hp=220, lp=7500),
    # MULA-7: maquina de carga grande; pecho hueco, voz grave y apagada
    'mula': dict(ring=55, ring_mix=0.12, comb=4.6, fb=0.5, cav=650, cav_db=5.0, hp=80, lp=5000),
}


def robot_voice_light(a, ring=80, ring_mix=0.10, comb=2.8, fb=0.45, cav=1100, cav_db=4.0, hp=120, lp=6500):
    """Tratamiento LIVIANO (segunda voz de ElevenLabs, 2026-11-13: "un par de cambios para que suene dicho por el robot"):
    la voz se respeta casi entera; solo se le pone el parlante metalico del casco.
    1) un semitono mas grave (cuerpo de maquina), 2) resonancia corta de chapa (peine 2,8 ms) al 30 %,
    3) un hilo de modulacion en anillo a 80 Hz al 10 %, 4) banda de parlante 120 Hz - 6,5 kHz con una cavidad en 1,1 kHz."""
    from scipy.signal import lfilter, butter
    t = np.arange(len(a)) / SR
    y = a * (1 - ring_mix) + a * np.sin(2 * np.pi * ring * t) * ring_mix
    D = int(SR * comb / 1000)
    den = np.zeros(D + 1); den[0] = 1.0; den[D] = -fb
    y = y * 0.8 + lfilter([1.0], den, y) * 0.55 * 0.3      # chapa: 30 % de resonancia
    b, aa = _peak(cav, cav_db, 2.5); y = lfilter(b, aa, y)
    b, aa = butter(2, hp / (SR / 2), 'high'); y = lfilter(b, aa, y)
    b, aa = butter(4, lp / (SR / 2), 'low'); y = lfilter(b, aa, y)
    y = y / (np.max(np.abs(y)) + 1e-9)
    return np.tanh(y * 1.4) / np.tanh(1.4)


def robot_voice(a):
    """Voz de robot con mascara de metal (pedido 2026-11-13: "mas robotizada, como tapada por una mascara de metal"):
    1) modulacion en anillo a 62 Hz al 35 % (zumbido sintetico de la voz),
    2) cuantizacion y muestreo reducido mezclados (grano digital del parlante),
    3) dos peines con realimentacion de 2,3 y 3,7 ms (resonancia de tubo metalico),
    4) cavidad de la mascara: resonancias en 900 y 1700 Hz, todo apagado sobre 3 kHz y sin graves bajo 180 Hz,
    5) reflexiones muy cortas dentro del casco (7 y 13 ms) y saturacion suave."""
    from scipy.signal import lfilter, butter
    t = np.arange(len(a)) / SR
    y = a * 0.65 + a * np.sin(2 * np.pi * 48 * t) * 0.35
    # grano digital: 6 bits a ~11 kHz, mezclado al 18 %
    hold = np.repeat(y[::4], 4)[:len(y)]
    crush = np.round(hold * 32) / 32
    y = y * 0.82 + crush * 0.18
    # tubo metalico: peines con realimentacion en paralelo
    tube = np.zeros_like(y)
    for ms, g in ((2.3, 0.55), (3.7, 0.45)):
        D = int(SR * ms / 1000)
        den = np.zeros(D + 1); den[0] = 1.0; den[D] = -g
        tube += lfilter([1.0], den, y) * (1 - g)
    y = y * 0.45 + tube * 0.55
    # cavidad de la mascara
    for f, gdb, q in ((160, 6.0, 0.9), (700, 6.0, 3.0), (1500, 4.0, 4.0), (2600, -4.0, 1.5)):
        b, aa = _peak(f, gdb, q)
        y = lfilter(b, aa, y)
    b, aa = butter(2, 75 / (SR / 2), 'high'); y = lfilter(b, aa, y)
    b, aa = butter(4, 3000 / (SR / 2), 'low'); y = lfilter(b, aa, y)
    # reflexiones dentro del casco
    out = y.copy()
    for ms, g in ((7.0, 0.25), (13.0, 0.15)):
        D = int(SR * ms / 1000)
        out[D:] += y[:-D] * g
    out = out / (np.max(np.abs(out)) + 1e-9)
    return np.tanh(out * 2.6) / np.tanh(2.6)


VOICE_SPEED = 1.2     # el usuario pidio que el robot hable mas rapido (2026-11-13)


def _pitched(path, factor, speed=1.0):
    """Baja el tono (factor < 1); 'speed' acelera sin cambiar el tono (los cortes se dividen por speed)."""
    tempo = speed / factor
    chain = []
    while tempo > 2.0:
        chain.append('atempo=2.0'); tempo /= 2.0
    chain.append('atempo=%.5f' % tempo)
    p = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-af', 'aresample=%d,asetrate=%d,aresample=%d,%s' % (SR, int(SR * factor), SR, ','.join(chain)),
                        '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True, check=True)
    return np.frombuffer(p.stdout, dtype=np.float32).astype(np.float64)


def _gate(a, floor_db=-38.0):
    """Puerta de ruido: borra respiraciones y colas humanas entre palabras (ganancia suave por cuadros de 10 ms)."""
    n = int(SR * 0.01)
    m = len(a) // n
    e = np.sqrt((a[:m * n].reshape(m, n) ** 2).mean(1) + 1e-12)
    db = 20 * np.log10(e / (e.max() + 1e-9))
    g = np.clip((db - floor_db) / 8.0, 0, 1)
    g = np.convolve(g, np.ones(3) / 3, 'same')
    gg = np.interp(np.arange(len(a)), np.arange(m) * n + n / 2, g)
    return gg


def make_voices():
    for who, (folder, src, cuts, style, semis) in VOICES.items():
        path = os.path.join(RES, 'voces', folder, src)
        if style == 'pesado':
            a = _pitched(path, 2 ** (semis / 12), VOICE_SPEED)
            sub = _pitched(path, 0.5, VOICE_SPEED)
            cuts = [c / VOICE_SPEED if c is not None else None for c in cuts]
            n = min(len(a), len(sub))
            a = a[:n] * 0.85 + sub[:n] * 0.3
            a = (a * 0.18 + robot_vocoder(a) * 0.95) * _gate(a)
            fx = robot_voice
        else:
            a = _pitched(path, 2 ** (semis / 12))
            tone = VOICE_TONE.get(who, {})
            fx = lambda x, tone=tone: robot_voice_light(x, **tone)
        dur = len(a) / SR
        for i in range(len(cuts) - 1):
            t0 = cuts[i]
            t1 = cuts[i + 1] if cuts[i + 1] is not None else dur
            raw = a[int(SR * t0):int(SR * t1)]
            # sin silencio de cola (alargaba el subtitulo): corta 0,15 s despues de lo ultimo audible
            env = np.abs(raw)
            loud = np.nonzero(env > env.max() * 0.02)[0]
            if len(loud):
                raw = raw[:min(len(raw), loud[-1] + int(SR * 0.15))]
            seg = fx(raw)
            n = int(SR * 0.012)
            seg[:n] *= np.linspace(0, 1, n)
            seg[-int(SR * 0.08):] *= np.linspace(1, 0, int(SR * 0.08))
            save_wav('voz_%s_%02d.wav' % (who, i + 1), seg, peak=0.9)
        print('voces', who, len(cuts) - 1, style)


def make_ac():
    """Aire acondicionado viejo de la sala (sonido del usuario, freesound 73528): bucle sin clic,
    algo apagado (va detras de las rejillas del ducto) para que quede sutil."""
    from scipy.signal import butter, lfilter
    a = load(os.path.join('ambiente', 'freesound_community-old-air-conditioning-unit-73528.mp3'))
    a = a[int(SR * 0.5):int(SR * 15.5)]
    b, aa = butter(2, 4500 / (SR / 2), 'low'); a = lfilter(b, aa, a)
    save_wav('amb_ac.wav', loop_xfade(a, int(SR * 1.5)), peak=0.6)


def make_sparks():
    """Chisporroteo de cables cortados (PERFO-2): rafagas de chasquidos electricos (ruido filtrado en pulsos
    muy cortos) con un zumbido de arco de 120 Hz debajo."""
    from scipy.signal import butter, lfilter
    rng = np.random.default_rng(77)
    for k in range(4):
        n = int(SR * rng.uniform(0.35, 0.7))
        out = np.zeros(n)
        t = 0
        while t < n - 2000:
            ln = int(rng.uniform(0.002, 0.012) * SR)
            burst = rng.standard_normal(ln) * np.exp(-np.arange(ln) / (ln * 0.25)) * rng.uniform(0.3, 1.0)
            out[t:t + ln] += burst
            t += int(rng.uniform(0.006, 0.05) * SR)
        b, a = butter(2, [1800 / (SR / 2), 9000 / (SR / 2)], 'band')
        out = lfilter(b, a, out)
        tt = np.arange(n) / SR
        hum = np.sign(np.sin(2 * np.pi * 120 * tt)) * 0.08 * np.exp(-tt * 6)
        out = out + hum
        out *= np.minimum(1, (n - np.arange(n)) / (SR * 0.05))
        save_wav('chispa_%d.wav' % k, out, peak=0.85)


def make_temblor():
    """TEMBLOR.mp3 del usuario (Bugs.docx 2026-11-13) para el retumbo de la sala: los primeros 22 s
    (despues ya casi no se oye) con desvanecido final."""
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', os.path.join(RES, 'TEMBLOR.mp3'), '-t', '22',
                    '-af', 'afade=t=out:st=14:d=8', '-b:a', '160k', os.path.join(AUD, 'temblor.mp3')], check=True)


def make_audio_base(dirt, wet):
    """Sonidos nuevos del rediseno de la sala inicial (plan 11-11-2026)."""
    # puerta principal y mochila: archivos del usuario
    for src, dst in (('Se abre primera puerta.mp3', 'puerta.mp3'), ('se abre la mochila.mp3', 'mochila_abre.mp3'),
                     ('mochila la piso.mp3', 'mochila_baja.mp3')):
        shutil.copyfile(os.path.join(RES, src), os.path.join(AUD, dst))
    make_temblor()
    make_ac()
    make_sparks()
    make_robot_sfx()
    make_voices()
    # pisadas sobre concreto de la sala: caminar = golpe suave con taco y punta; correr = impacto seco y mas agudo
    conc = slice_steps(load('Pasos para la sala principal.mp3'), 8, length=0.32)
    print('pasos de concreto recortados:', len(conc))
    for i in range(8):
        a = conc[i % len(conc)]
        save_wav(f'step_slab_{i}.wav', fade(lowpass(a, 0.35), n_out=4000), peak=0.7)
        t = np.arange(len(a)) / SR
        hit = (a - lowpass(a, 0.1)) * 1.6 + a
        save_wav(f'step_slabrun_{i}.wav', fade(resample(hit * np.exp(-t * 9), 1.06), n_out=2500), peak=0.9)
    # agua por profundidad: tobillo (chapoteo corto y agudo) y torso (capa continua de vadeo)
    for i, pitch in enumerate((1.25, 1.12, 1.35, 1.18)):
        save_wav(f'step_ankle_{i}.wav', fade(resample(wet, pitch)[:int(SR * 0.3)], n_out=5000), peak=0.6)
    deep_all = load('agua hasta el torso.mp3')
    seg = deep_all[int(SR * 20):int(SR * 32.1)]
    save_wav('vadeo_torso.wav', loop_xfade(lowpass(seg, 0.45), int(SR * 0.1)), peak=0.8)
    # bucles de ambiente (se reproducen en emisores 3D)
    t = np.arange(int(SR * 4.0)) / SR
    n = rng.uniform(-1, 1, len(t))
    vent = lowpass(n, 0.02) * 4 + lowpass(n, 0.12) * 0.5 + tone(t, 50, 0.08) + tone(t, 100, 0.05) + tone(t, 147.5, 0.03)
    vent *= 1 + 0.08 * np.sin(2 * np.pi * 0.5 * t)
    save_wav('amb_vent.wav', loop_xfade(vent, 6000), peak=0.6)
    t = np.arange(int(SR * 2.0)) / SR
    comp = tone(t, 100, 0.5) + tone(t, 200, 0.25) + tone(t, 300, 0.08) + tone(t, 50, 0.3) + lowpass(rng.uniform(-1, 1, len(t)), 0.05) * 0.6
    comp *= 1 + 0.1 * np.sin(2 * np.pi * 7 * t)
    save_wav('amb_fridge.wav', loop_xfade(comp, 3000), peak=0.5)
    hum = tone(t, 100, 0.4) + tone(t, 200, 0.1) + tone(t, 1000, 0.012) + lowpass(rng.uniform(-1, 1, len(t)), 0.3) * 0.05
    save_wav('amb_panel.wav', loop_xfade(hum, 3000), peak=0.4)
    micro = tone(t, 60, 0.3) + tone(t, 120, 0.4) + lowpass(rng.uniform(-1, 1, len(t)), 0.08) * 0.5
    save_wav('amb_micro.wav', loop_xfade(micro, 3000), peak=0.4)
    t = np.arange(int(SR * 3.0)) / SR
    stat = (rng.uniform(-1, 1, len(t)) - lowpass(rng.uniform(-1, 1, len(t)), 0.2)) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.7 * t) ** 2)
    stat = lowpass(stat, 0.5)
    save_wav('amb_radio.wav', loop_xfade(stat, 4000), peak=0.35)
    # golpes y mecanismos (uno distinto por mueble)
    def env(t, a, d):
        return np.minimum(1, t / a) * np.exp(-t * d)
    t = np.arange(int(SR * 0.9)) / SR
    creak = np.sin(2 * np.pi * (380 + 90 * np.sin(2 * np.pi * 3 * t)) * t) * env(t, 0.05, 6) * 0.35
    clank = (tone(t, 820, 1) + tone(t, 1310, 0.6) + tone(t, 2270, 0.3)) * np.exp(-t * 18) * (t < 0.6)
    latch = np.concatenate([np.zeros(int(SR * 0.04)), (rng.uniform(-1, 1, int(SR * 0.03)) * np.exp(-np.arange(int(SR * 0.03)) / SR * 120))])
    save_wav('casillero_abre.wav', fade(mix(latch, np.concatenate([np.zeros(int(SR * 0.08)), creak]))))
    save_wav('casillero_cierra.wav', fade(mix(clank * 0.8, lowpass(rng.uniform(-1, 1, len(t)), 0.1) * np.exp(-t * 30) * 2)))
    t = np.arange(int(SR * 0.7)) / SR
    slide = lowpass(rng.uniform(-1, 1, len(t)), 0.25) * env(t, 0.1, 3) * (0.6 + 0.4 * np.sin(2 * np.pi * 40 * t))
    stop = np.concatenate([np.zeros(int(SR * 0.5)), (tone(t, 640, 1) + tone(t, 1500, 0.4))[:int(SR * 0.2)] * np.exp(-t[:int(SR * 0.2)] * 30)])
    save_wav('cajon.wav', fade(mix(slide, stop * 0.5)))
    t = np.arange(int(SR * 0.6)) / SR
    save_wav('taza.wav', fade((tone(t, 2350, 1) + tone(t, 3900, 0.5) + tone(t, 1250, 0.4)) * np.exp(-t * 14)))
    t = np.arange(int(SR * 0.5)) / SR
    paper = rng.uniform(-1, 1, len(t)) - lowpass(rng.uniform(-1, 1, len(t)), 0.3)
    save_wav('papel.wav', fade(paper * env(t, 0.03, 6) * (0.5 + 0.5 * (rng.uniform(0, 1, len(t)) > 0.7)), n_out=4000), peak=0.5)
    t = np.arange(int(SR * 0.55)) / SR
    f = 900 + 500 * np.sin(np.pi * t / 0.55)
    servo = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.25 + np.sin(2 * np.pi * np.cumsum(f * 0.5) / SR) * 0.5
    save_wav('servo.wav', fade(lowpass(servo, 0.3) * env(t, 0.06, 2.5)), peak=0.5)
    t = np.arange(int(SR * 0.9)) / SR
    mon = (np.sin(2 * np.pi * np.cumsum(9000 + 6000 * t) / SR) * 0.15 * np.exp(-t * 3)) + (rng.uniform(-1, 1, len(t)) * np.exp(-t * 80))
    save_wav('monitor.wav', fade(mon), peak=0.5)
    t = np.arange(int(SR * 0.45)) / SR
    beep = tone(t, 1760, 1) * ((t < 0.12) | ((t > 0.2) & (t < 0.32)))
    save_wav('micro_bip.wav', fade(beep * 0.6), peak=0.4)


# ------------------------------------------------------------------ iconos
def make_icons():
    im = np.asarray(Image.open(os.path.join(RES, 'Barra de Cereal Retro Pixelada.png')).convert('RGB')).astype(float)
    a = np.clip((im.max(axis=2) - 18) / 30, 0, 1)
    out = Image.fromarray(np.dstack([im, a * 255]).astype(np.uint8), 'RGBA')
    out = out.crop(out.getbbox()); out.thumbnail((128, 128), Image.NEAREST); out.save(os.path.join(ICO, 'barra.png'))
    im = np.asarray(Image.open(os.path.join(RES, 'Botella de agua pixelada retro.png')).convert('RGB')).astype(float)
    green = (im[..., 1] > 160) & (im[..., 0] < 110) & (im[..., 2] < 110)
    out = Image.fromarray(np.dstack([im, np.where(green, 0, 255)]).astype(np.uint8), 'RGBA')
    out = out.crop(out.getbbox()); out.thumbnail((128, 128), Image.NEAREST); out.save(os.path.join(ICO, 'agua.png'))
    pixel_icons()


def pixel_icons():
    """Iconos de 32x32 dibujados por codigo (estilo pixel retro) y ampliados a 96."""
    from PIL import ImageDraw
    K = (20, 18, 16, 255)

    def new():
        im = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
        return im, ImageDraw.Draw(im)

    def save(im, name):
        im.resize((96, 96), Image.NEAREST).save(os.path.join(ICO, name + '.png'))

    im, d = new()                                   # carcasa de analizador (vacia)
    d.rectangle([8, 5, 23, 27], fill=(120, 128, 138, 255), outline=K)
    d.rectangle([10, 8, 21, 15], fill=(30, 34, 38, 255), outline=K)
    d.rectangle([11, 19, 20, 24], fill=(55, 58, 62, 255), outline=K)
    d.line([12, 20, 19, 23], fill=(200, 60, 40, 255))
    d.rectangle([14, 2, 17, 5], fill=(90, 96, 104, 255), outline=K)
    save(im, 'carcasa')
    im, d = new()                                   # celda de energia
    d.rectangle([7, 8, 24, 26], fill=(225, 185, 40, 255), outline=K)
    d.rectangle([11, 5, 14, 8], fill=(150, 150, 150, 255), outline=K)
    d.rectangle([17, 5, 20, 8], fill=(150, 150, 150, 255), outline=K)
    for y in (12, 16, 20):
        d.line([9, y + 3, 22, y], fill=K)
    d.polygon([(16, 11), (12, 18), (15, 18), (14, 24), (20, 15), (16, 15)], fill=(40, 40, 40, 255))
    save(im, 'celda')
    im, d = new()                                   # analizador portatil armado
    d.rectangle([8, 5, 23, 27], fill=(135, 142, 150, 255), outline=K)
    d.rectangle([10, 8, 21, 15], fill=(40, 200, 215, 255), outline=K)
    d.line([11, 13, 13, 10], fill=(230, 255, 255, 255)); d.line([13, 10, 16, 13], fill=(230, 255, 255, 255)); d.line([16, 13, 20, 9], fill=(230, 255, 255, 255))
    d.rectangle([11, 19, 20, 24], fill=(225, 185, 40, 255), outline=K)
    d.rectangle([14, 1, 17, 5], fill=(90, 96, 104, 255), outline=K)
    d.point([21, 18], fill=(80, 255, 90, 255)); d.point([22, 18], fill=(80, 255, 90, 255))
    save(im, 'analizador')
    im, d = new()                                   # pila
    d.rectangle([12, 7, 19, 27], fill=(60, 70, 85, 255), outline=K)
    d.rectangle([12, 7, 19, 13], fill=(215, 175, 50, 255), outline=K)
    d.rectangle([14, 4, 17, 7], fill=(180, 180, 180, 255), outline=K)
    d.line([15, 16, 15, 20], fill=(230, 230, 230, 255)); d.line([13, 18, 17, 18], fill=(230, 230, 230, 255))
    save(im, 'pila')
    im, d = new()                                   # picota moderna: mango amarillo, goma negra, cabeza forjada
    Y = (214, 161, 28, 255); R = (25, 25, 25, 255); H = (52, 56, 62, 255); P = (190, 194, 198, 255)
    d.line([8, 27, 21, 9], fill=K, width=4)
    d.line([8, 27, 21, 9], fill=Y, width=2)
    d.line([7, 28, 12, 21], fill=R, width=3)
    d.line([14, 18, 15, 17], fill=(225, 225, 210, 255), width=2)
    d.polygon([(10, 7), (16, 5), (22, 6), (27, 10), (29, 15), (25, 11), (21, 10), (16, 9), (11, 10), (5, 13)], fill=H, outline=K)
    d.point([28, 14], fill=P); d.point([27, 13], fill=P); d.point([6, 12], fill=P); d.point([7, 11], fill=P)
    d.rectangle([19, 6, 23, 10], fill=H, outline=K)
    save(im, 'picota')
    im, d = new()                                   # dinamita: tres cartuchos rojos atados con mecha
    for i, x in enumerate((8, 14, 20)):
        d.rectangle([x, 9, x + 5, 27], fill=(165, 30, 22, 255), outline=K)
        d.line([x + 1, 10, x + 1, 26], fill=(205, 70, 50, 255))
    d.rectangle([7, 15, 26, 17], fill=(60, 50, 40, 255), outline=K)
    d.line([16, 9, 17, 5], fill=K, width=2); d.line([17, 5, 22, 3], fill=(90, 80, 60, 255), width=1)
    d.point([23, 2], fill=(255, 200, 80, 255))
    save(im, 'dinamita')
    im, d = new()                                   # mechero de bencina
    d.rectangle([10, 12, 21, 28], fill=(170, 172, 176, 255), outline=K)
    d.rectangle([10, 7, 21, 12], fill=(150, 152, 156, 255), outline=K)
    d.rectangle([12, 8, 15, 11], fill=(60, 60, 60, 255))
    d.polygon([(17, 6), (19, 1), (21, 6)], fill=(255, 170, 50, 255))
    d.line([12, 14, 12, 26], fill=(220, 222, 226, 255))
    save(im, 'mechero')
    im, d = new()                                   # fusible
    d.rectangle([4, 12, 9, 19], fill=(170, 170, 175, 255), outline=K)
    d.rectangle([22, 12, 27, 19], fill=(170, 170, 175, 255), outline=K)
    d.rectangle([9, 13, 22, 18], fill=(215, 225, 225, 200), outline=K)
    d.line([10, 16, 14, 14], fill=(120, 90, 40, 255)); d.line([14, 14, 18, 17], fill=(120, 90, 40, 255)); d.line([18, 17, 21, 15], fill=(120, 90, 40, 255))
    save(im, 'fusible')
    im, d = new()                                   # cable enrollado
    for r, c in ((11, (205, 110, 45, 255)), (8, (170, 85, 35, 255)), (5, (215, 125, 55, 255))):
        d.ellipse([16 - r, 17 - r, 16 + r, 17 + r], outline=c, width=2)
    d.line([24, 9, 28, 4], fill=(205, 110, 45, 255), width=2)
    d.point([28, 4], fill=(240, 200, 120, 255))
    save(im, 'cable')
    im, d = new()                                   # cinta aislante
    d.ellipse([5, 6, 26, 27], fill=(30, 30, 34, 255), outline=K)
    d.ellipse([11, 12, 20, 21], fill=(150, 140, 120, 255), outline=K)
    d.ellipse([13, 14, 18, 19], fill=(0, 0, 0, 0))
    d.arc([7, 8, 24, 25], 200, 300, fill=(80, 80, 90, 255))
    save(im, 'cinta')
    im, d = new()                                   # empalme electrico
    d.line([3, 22, 12, 15], fill=(205, 110, 45, 255), width=3)
    d.line([20, 13, 29, 7], fill=(205, 110, 45, 255), width=3)
    d.line([11, 16, 21, 12], fill=(30, 30, 34, 255), width=6)
    d.line([13, 17, 15, 12], fill=(70, 70, 80, 255)); d.line([17, 16, 19, 11], fill=(70, 70, 80, 255))
    d.point([3, 22], fill=(240, 200, 120, 255)); d.point([29, 7], fill=(240, 200, 120, 255))
    save(im, 'empalme')
    im, d = new()                                   # chatarra
    d.polygon([(5, 22), (9, 10), (17, 8), (20, 16), (14, 25)], fill=(110, 70, 45, 255), outline=K)
    d.polygon([(17, 20), (22, 12), (28, 17), (25, 26), (19, 27)], fill=(140, 85, 50, 255), outline=K)
    d.line([8, 19, 13, 12], fill=(170, 110, 70, 255)); d.point([23, 18], fill=K); d.point([11, 17], fill=K)
    save(im, 'chatarra')
    im, d = new()                                   # bengala
    d.line([6, 26, 24, 8], fill=(200, 45, 30, 255), width=5)
    d.line([22, 10, 26, 6], fill=(235, 235, 225, 255), width=5)
    d.line([8, 24, 11, 21], fill=(230, 190, 60, 255), width=5)
    d.line([4, 28, 2, 24], fill=(150, 140, 120, 255))
    save(im, 'bengala')
    im, d = new()                                   # GPS minero
    d.rectangle([7, 6, 24, 28], fill=(50, 56, 62, 255), outline=K)
    d.rectangle([9, 8, 22, 20], fill=(10, 60, 70, 255), outline=K)
    d.line([10, 17, 14, 12], fill=(60, 230, 245, 255)); d.line([14, 12, 18, 15], fill=(60, 230, 245, 255)); d.line([18, 15, 21, 10], fill=(60, 230, 245, 255))
    d.rectangle([15, 13, 16, 14], fill=(255, 215, 60, 255))
    d.rectangle([20, 1, 22, 6], fill=(50, 56, 62, 255), outline=K)
    for x in (10, 14, 18):
        d.rectangle([x, 23, x + 2, 25], fill=(120, 126, 132, 255))
    save(im, 'gps')


# ------------------------------------------------------------------ texturas
def fnoise(n, beta, seed, ax=1.0, ay=1.0):
    r = np.random.default_rng(seed)
    F = np.fft.fft2(r.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None] * ay; fx = np.fft.fftfreq(n)[None, :] * ax
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1
    F = F / f ** beta; F[0, 0] = 0
    x = np.real(np.fft.ifft2(F))
    return (x - x.min()) / (x.max() - x.min())


def sm(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normal_map(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(dx * dx + dy * dy + 1)
    return np.stack([-dx / l * .5 + .5, -dy / l * .5 + .5, 1 / l * .5 + .5], -1)


def save_tex(name, rgb):
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), 'RGB').save(os.path.join(TEX, name))


def col(c):
    return np.array(c)[None, None, :]


def make_textures():
    N = 512
    v = (np.arange(N)[:, None] + 0.5) / N
    # --- roca volada: gris pardo con estratos, vetas ocres de oxido de hierro y fracturas
    big = fnoise(N, 2.2, 1); med = fnoise(N, 1.5, 2); fine = fnoise(N, 0.9, 3)
    strata = 0.5 + 0.5 * np.sin((v * 5 + big * 1.6) * 2 * np.pi)
    crack = np.clip((1 - sm(np.abs(fnoise(N, 2.0, 4) - 0.5), 0, 0.012)) + 0.7 * (1 - sm(np.abs(fnoise(N, 1.7, 5) - 0.5), 0, 0.006)), 0, 1)
    iron = sm(fnoise(N, 2.4, 6), 0.52, 0.75)
    vein = 1 - sm(np.abs(fnoise(N, 2.3, 7) - 0.5), 0, 0.008)
    t = np.clip(0.25 + 0.5 * med + 0.25 * strata - 0.15, 0, 1)[..., None]
    rgb = col((0.19, 0.165, 0.14)) * (1 - t) + col((0.47, 0.40, 0.31)) * t
    rgb = rgb * (1 - 0.65 * iron[..., None]) + col((0.50, 0.29, 0.12)) * 0.65 * iron[..., None]
    rgb = rgb * (1 - 0.5 * vein[..., None]) + col((0.68, 0.65, 0.58)) * 0.5 * vein[..., None]
    rgb *= (0.82 + 0.18 * fine)[..., None] * (1 - 0.6 * crack)[..., None]
    save_tex('rock.png', rgb)
    save_tex('rock_n.png', normal_map(med * 0.9 + fine * 0.2 + strata * 0.12 - crack * 0.6, 16.0))
    # --- concreto: gris con manchas de humedad, poros y juntas de encofrado
    base = fnoise(N, 1.8, 11); f2 = fnoise(N, 0.8, 12)
    pores = sm(fnoise(N, 0.5, 13), 0.74, 0.8)
    joint = np.maximum(1 - sm(np.abs((v * 4) % 1 - 0.5), 0.485, 0.5), 0) * np.ones((1, N))
    damp = sm(fnoise(N, 2.5, 14, ay=0.5), 0.55, 0.85)
    val = (0.40 + 0.12 * base) * (0.93 + 0.07 * f2) * (1 - 0.35 * pores) * (1 - 0.3 * (1 - joint)) if False else (0.40 + 0.12 * base) * (0.93 + 0.07 * f2) * (1 - 0.35 * pores)
    seam = 1 - sm(np.abs((v * 4) % 1 - 0.5), 0.0, 0.012) * np.ones((1, N))
    val = val * (1 - 0.3 * seam)
    rgb = np.stack([val, val * 0.985, val * 0.96], -1) * (1 - 0.35 * damp[..., None])
    save_tex('concrete.png', rgb)
    save_tex('concrete_n.png', normal_map(base * 0.3 + f2 * 0.1 - pores * 0.4 - seam * 0.5, 8.0))
    # --- barro mojado: grumos, surcos y charcos que brillan
    lump = fnoise(N, 2.3, 21); g = fnoise(N, 1.2, 22); fine2 = fnoise(N, 0.7, 24)
    puddle = sm(fnoise(N, 2.2, 23), 0.66, 0.74)
    crackm = 1 - sm(np.abs(fnoise(N, 1.9, 25) - 0.5), 0, 0.01)
    t = (0.25 + 0.75 * lump)[..., None]
    rgb = (col((0.085, 0.06, 0.04)) * (1 - t) + col((0.25, 0.18, 0.11)) * t) * (0.85 + 0.15 * g)[..., None] * (0.92 + 0.08 * fine2)[..., None]
    rgb = rgb * (1 - 0.35 * crackm * (1 - puddle))[..., None]
    rgb = rgb * (1 - puddle[..., None]) + col((0.075, 0.06, 0.04)) * puddle[..., None]
    save_tex('mud.png', rgb)
    save_tex('mud_n.png', normal_map((lump * 1.2 + g * 0.3 + fine2 * 0.08 - crackm * 0.25) * (1 - puddle), 13.0))
    rough = np.clip(0.72 - 0.66 * puddle - 0.18 * g, 0.04, 1.0)
    save_tex('mud_r.png', np.stack([rough, rough, rough], -1))
    # --- huella de bota (alfa): planta, taco y dibujo de la suela
    hh, ww = 128, 64
    yy = (np.arange(hh)[:, None] + 0.5); xx = (np.arange(ww)[None, :] + 0.5)
    fore = ((xx - 32) / 21.0) ** 2 + ((yy - 44) / 36.0) ** 2 < 1
    heel = ((xx - 32) / 16.0) ** 2 + ((yy - 104) / 18.0) ** 2 < 1
    waist = (np.abs(xx - 32) < 11) & (yy > 60) & (yy < 100)
    tread = 0.55 + 0.45 * (np.sin(yy * 0.75 + np.abs(xx - 32) * 0.25) > 0.0)
    alpha = (fore | heel | waist) * tread * 0.9
    img = np.zeros((hh, ww, 4)); img[..., 0] = 0.045; img[..., 1] = 0.03; img[..., 2] = 0.018; img[..., 3] = np.clip(alpha * 1.15, 0, 1)
    Image.fromarray((img * 255).astype(np.uint8), 'RGBA').save(os.path.join(TEX, 'bootprint.png'))
    # relieve hundido y brillo de agua dentro de la huella
    hgt = -(fore | heel | waist).astype(float) * (0.6 + 0.4 * tread)
    dx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 3.0
    dy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 3.0
    ln = np.sqrt(dx * dx + dy * dy + 1)
    nrm = np.stack([-dx / ln * .5 + .5, -dy / ln * .5 + .5, 1 / ln * .5 + .5], -1)
    Image.fromarray((nrm * 255).astype(np.uint8), 'RGB').save(os.path.join(TEX, 'bootprint_n.png'))
    orm = np.zeros((hh, ww, 3)); orm[..., 0] = 0.6; orm[..., 1] = 0.08; orm[..., 2] = 0.0
    Image.fromarray((orm * 255).astype(np.uint8), 'RGB').save(os.path.join(TEX, 'bootprint_orm.png'))
    # --- metal pintado y oxidado
    rust = sm(fnoise(N, 2.0, 31), 0.42, 0.62); streak = fnoise(N, 1.4, 32, ay=14); g = fnoise(N, 0.9, 33)
    rust = np.clip(rust + 0.5 * sm(streak, 0.55, 0.8), 0, 1)[..., None]
    paint = col((0.30, 0.33, 0.36)) * (0.85 + 0.15 * g)[..., None]
    rcol = (col((0.42, 0.20, 0.08)) * (1 - g[..., None]) + col((0.22, 0.10, 0.05)) * g[..., None])
    save_tex('rust.png', paint * (1 - rust) + rcol * rust)
    save_tex('rust_n.png', normal_map(rust[..., 0] * 0.5 + g * 0.3, 7.0))
    # --- madera vieja de entibacion
    grain = fnoise(N, 1.3, 41, ay=22); g = fnoise(N, 2.0, 42)
    split = 1 - sm(np.abs(fnoise(N, 1.8, 43, ay=10) - 0.5), 0, 0.01)
    t = (0.2 + 0.8 * grain)[..., None]
    rgb = (col((0.13, 0.085, 0.05)) * (1 - t) + col((0.36, 0.26, 0.16)) * t) * (0.8 + 0.2 * g)[..., None] * (1 - 0.6 * split)[..., None]
    save_tex('wood.png', rgb)
    save_tex('wood_n.png', normal_map(grain * 0.8 - split * 0.7, 10.0))


def make_mud():
    """Pasos en el fango del usuario (RECURSOS/Pasos en el fango.mp3): se recortan pasos sueltos con su
    succion completa, se les quita el siseo agudo y se refuerza el golpe grave para que pesen."""
    a = load('Pasos en el fango.mp3')
    steps = slice_steps(a, 8, length=0.55)
    print('pasos de barro recortados:', len(steps))
    for i in range(8):
        st = steps[i % len(steps)]
        body = lowpass(st, 0.32)                 # sin siseo
        low = lowpass(st, 0.05) * 1.4            # peso del pie hundiendose
        save_wav(f'step_mud_{i}.wav', fade(body * 0.85 + low, n_in=120, n_out=9000), peak=0.8)


def onsets(a, count, min_gap=0.3, rel=0.25):
    """Inicios de golpes (los mas fuertes primero, luego ordenados en el tiempo)."""
    win = int(SR * 0.01)
    env = np.sqrt(np.convolve(a * a, np.ones(win) / win, mode='same'))
    thr = env.max() * rel
    found = []
    i = 0
    while i < len(env):
        if env[i] > thr:
            j = min(len(env), i + int(SR * 0.06))
            pk = i + int(np.argmax(env[i:j]))
            found.append((env[pk], max(0, i - int(SR * 0.015))))
            i += int(SR * min_gap)
        else:
            i += 1
    found = sorted(found, reverse=True)[:count]
    return sorted(p for _, p in found)


def make_zona2():
    """Sonidos de la zona 2 (picota, rocas, monstruo) desde RECURSOS/pixabay/zona2 (ver LICENCIA.txt)."""
    def L(n):
        return load('pixabay/zona2/' + n + '.mp3')

    def cut(a, t0, t1, n_out=0.08):
        return fade(a[int(SR * t0):int(SR * t1)], n_in=200, n_out=int(SR * n_out))
    # picota contra roca: golpes sueltos de la grabacion + variaciones de tono
    pk = L('picota')
    hits = [fade(pk[o:o + int(SR * 0.65)], n_in=60, n_out=int(SR * 0.3)) for o in onsets(pk, 4, 0.5, 0.2)]
    hits.append(fade(L('picota_golpe')[:int(SR * 0.65)], n_in=60, n_out=int(SR * 0.3)))
    print('golpes de picota:', len(hits))
    for i in range(6):
        h = hits[i % len(hits)]
        h = resample(h, [1.0, 0.94, 1.06, 0.9, 1.0, 1.1][i])
        save_wav(f'pico_{i}.wav', h, peak=0.85)
    # roca que se parte: SIN el estruendo cinematografico de las grabaciones "rock break" (sonaban a explosion).
    # Se arma con el chasquido seco de la picota (agudo, corto) + trozos reales que caen y ruedan.
    gr2 = L('piedras_sueltan')
    t = None
    for i in range(3):
        crack = hits[i % len(hits)][:int(SR * 0.22)]
        crack = crack - lowpass(crack, 0.12)                       # solo el chasquido, sin cuerpo grave
        rocks = gr2[int(SR * (1.0 + i * 0.9)):int(SR * (1.0 + i * 0.9 + 1.3))]
        rocks = rocks - lowpass(rocks, 0.02)                       # sin retumbo
        out = mix(crack * 1.3, np.concatenate([np.zeros(int(SR * 0.05)), rocks * 0.8]))
        save_wav('roca_rompe.wav' if i == 0 else f'roca_rompe_{i}.wav', fade(out, n_in=40, n_out=int(SR * 0.5)), peak=0.75)
    desarma = gr2[int(SR * 3.0):int(SR * 4.2)]
    save_wav('roca_desarma.wav', fade(desarma - lowpass(desarma, 0.02), n_out=int(SR * 0.4)), peak=0.6)
    save_wav('rocas_caen.wav', cut(L('rocas_caen'), 0.0, 2.7, 0.4), peak=0.8)
    # piedra lanzada que rebota: golpes de la piedra pateada + guijarros
    ps = L('patear_piedra')
    pst = [fade(ps[o:o + int(SR * 0.9)], n_in=60, n_out=int(SR * 0.4)) for o in onsets(ps, 4, 0.8, 0.2)]
    gr = L('piedras_sueltan')
    print('golpes de piedra:', len(pst))
    for i in range(4):
        tail = gr[int(SR * (1.0 + i * 0.7)):int(SR * (1.0 + i * 0.7 + 0.9))] * 0.35
        save_wav(f'piedra_{i}.wav', fade(mix(pst[i % len(pst)], np.concatenate([np.zeros(int(SR * 0.12)), tail])), n_out=int(SR * 0.3)), peak=0.85)
    g = L('golpe')
    t = np.arange(int(SR * 0.7)) / SR
    save_wav('golpe.wav', mix(cut(g, 0.0, 0.7, 0.3), np.sin(2 * np.pi * 55 * t) * np.exp(-t * 9) * 0.6), peak=0.9)
    save_wav('latido.wav', loop_xfade(L('latido'), int(SR * 0.2)), peak=0.8)
    # pasos del monstruo (Pixabay): garras sobre grava al caminar, pisadas pesadas al correr
    gv = L('pasos_monstruo_grava')
    for i, o in enumerate(onsets(gv, 8, 1.0, 0.25)):
        save_wav(f'bestia_paso_{i}.wav', fade(gv[o:o + int(SR * 0.8)], n_in=60, n_out=int(SR * 0.3)), peak=0.9)
    hv = L('pasos_monstruo_pesados')
    for i, o in enumerate(onsets(hv, 6, 0.8, 0.25)):
        save_wav(f'bestia_corre_{i}.wav', fade(hv[o:o + int(SR * 0.6)], n_in=60, n_out=int(SR * 0.25)), peak=0.95)
    pb = L('pasos_bestia')
    ms = [fade(pb[o:o + int(SR * 0.6)], n_in=60, n_out=int(SR * 0.25)) for o in onsets(pb, 4, 0.5, 0.3)]
    print('pasos de bestia:', len(ms))
    for i, m in enumerate(ms):
        save_wav(f'bestia_gigante_{i}.wav', m, peak=0.85)
    es = L('escalera')
    ls = [fade(es[o:o + int(SR * 0.45)], n_in=60, n_out=int(SR * 0.2)) for o in onsets(es, 4, 0.5, 0.25)]
    for i, m in enumerate(ls):
        save_wav(f'escalera_{i}.wav', m, peak=0.8)
    save_wav('rugido.wav', cut(L('rugido2'), 0.35, 3.9, 0.7), peak=0.95)
    save_wav('rugido_b.wav', cut(L('rugido'), 0.25, 4.0, 0.8), peak=0.95)
    save_wav('grunido.wav', cut(L('grunido'), 0.5, 2.9, 0.5), peak=0.9)
    save_wav('grunido_b.wav', cut(L('grunido2'), 0.25, 4.3, 0.6), peak=0.9)
    save_wav('respira.wav', loop_xfade(L('respiracion')[:int(SR * 20)], int(SR * 0.6)), peak=0.85)
    save_wav('respira_b.wav', loop_xfade(L('respiracion2'), int(SR * 0.5)), peak=0.85)
    # cajones de madera: tapa que cruje al abrir, golpe seco con pestillo al cerrar, crujido corto al mirar
    cr = L('crujido_madera')
    save_wav('caja_abre.wav', fade(mix(cr * 0.8, np.concatenate([np.zeros(int(SR * 0.55)), L('baul_2') * 0.7])), n_out=int(SR * 0.2)), peak=0.75)
    b3 = L('baul_3')
    t = np.arange(int(SR * 0.4)) / SR
    save_wav('caja_cierra.wav', fade(mix(b3, np.sin(2 * np.pi * 85 * t) * np.exp(-t * 18) * 0.35), n_out=int(SR * 0.2)), peak=0.8)
    save_wav('caja_mira.wav', fade(cr[int(SR * 0.05):int(SR * 0.45)] * 0.7, n_out=int(SR * 0.12)), peak=0.5)
    save_wav('caja_baja.wav', fade(L('baul_1'), n_out=int(SR * 0.1)), peak=0.55)
    # dinamita: mecha chisporroteando (bucle), mechero, explosion de tronadura con cola de rocas, zumbido de oidos
    save_wav('mecha.wav', loop_xfade(L('mecha')[int(SR * 0.5):int(SR * 14.0)], int(SR * 0.4)), peak=0.7)
    save_wav('mechero.wav', cut(L('mechero'), 0.15, 1.24, 0.3), peak=0.75)
    boom = L('dinamita')[int(SR * 2.15):int(SR * 7.5)]
    cave = L('explosion_cueva')
    tail = np.concatenate([np.zeros(int(SR * 1.2)), L('rocas_caen') * 0.5])
    save_wav('explosion.wav', fade(mix(boom, cave * 0.8, tail), n_in=30, n_out=int(SR * 1.5)), peak=0.98)
    save_wav('zumbido.wav', cut(L('zumbido'), 0.0, 11.5, 3.0), peak=0.5)


def make_pixabay():
    """Efectos libres de Pixabay (RECURSOS/pixabay, ver LICENCIA.txt) recortados y mezclados para el juego."""
    def cut(name, a0, a1):
        a = load('pixabay/' + name + '.mp3')
        return fade(a[int(SR * a0):int(SR * a1)], n_in=300, n_out=int(SR * 0.08))
    gap = lambda s: np.zeros(int(SR * s))
    save_wav('comer.wav', np.concatenate([cut('envoltorio', 3.45, 4.45), gap(0.15), cut('comer_cereal', 0.6, 3.15)]), peak=0.8)
    save_wav('beber.wav', np.concatenate([cut('tapa_botella', 0.3, 0.62), gap(0.25), cut('beber_botella', 0.35, 3.0), cut('tragar', 0.4, 0.85)]), peak=0.8)
    save_wav('casillero_abre.wav', cut('casillero', 0.35, 1.3), peak=0.8)
    save_wav('casillero_cierra.wav', cut('casillero', 7.0, 8.35), peak=0.85)
    save_wav('cajon.wav', cut('cajon_metal', 0.5, 1.2), peak=0.75)
    save_wav('cajon_cierra.wav', cut('cajon_metal', 2.45, 3.25), peak=0.8)
    save_wav('interruptor.wav', cut('interruptor', 0.1, 0.35), peak=0.7)
    save_wav('cierre.wav', cut('cierre', 1.1, 1.9), peak=0.7)
    save_wav('rebuscar.wav', cut('herramientas', 2.0, 3.6), peak=0.7)
    g = load('pixabay/goteo_cueva.mp3')[:int(SR * 20)]
    save_wav('amb_goteo.wav', loop_xfade(g, int(SR * 0.5)), peak=0.7)


def make_pasillo():
    """Pasillo de acceso (15-11-2026): sonidos de Pixabay en RECURSOS/pixabay/pasillo (ver LICENCIA.txt)."""
    def L(n):
        return load('pixabay/pasillo/' + n + '.mp3')
    # alarma: un ciclo de la sirena industrial con cola suave (se repite cada ~7 s en el juego)
    al = L('alarma_industrial')
    save_wav('alarma.wav', fade(al[:int(SR * 3.2)], n_in=400, n_out=int(SR * 0.6)), peak=0.7)
    # fuga de aire comprimido en bucle continuo
    fa = L('fuga_aire')
    save_wav('fuga_aire.wav', loop_xfade(fa[int(SR * 0.3):int(SR * 2.0)], int(SR * 0.3)), peak=0.5)
    # zumbido de la subestacion (transformador real) y fluorescente danado, en bucle
    tr = L('transformador')[int(SR * 20):int(SR * 50)]
    save_wav('transformador.wav', loop_xfade(tr, int(SR * 1.0)), peak=0.6)
    fl = L('fluorescente')
    save_wav('fluorescente.wav', loop_xfade(fl[:int(SR * 3.6)], int(SR * 0.4)), peak=0.6)
    # llegada en la jaula: frenado del montacargas y la reja
    jm = L('jaula_montacargas')
    save_wav('jaula_llega.wav', fade(jm[int(SR * 22):int(SR * 34)], n_in=int(SR * 1.5), n_out=int(SR * 1.2)), peak=0.7)
    # fondo industrial lejano del pasillo (bucle)
    am = L('ambiente_industrial')
    save_wav('amb_pasillo.wav', loop_xfade(am, int(SR * 1.5)), peak=0.5)


def make_acceso():
    """Acceso sellado (15-11-2026, 2a vuelta): puerta corredera, cerrojo, teclado y lector de palma (Pixabay,
    ver RECURSOS/pixabay/acceso/LICENCIA.txt). Los tonos de acceso concedido/denegado se sintetizan
    (los de Pixabay traian voz)."""
    def L(n):
        return load('pixabay/acceso/' + n + '.mp3')
    pc = L('puerta_corredera_b')
    save_wav('puerta_corredera.wav', fade(pc, n_in=200, n_out=int(SR * 0.5)), peak=0.6)
    save_wav('cerrojo.wav', fade(L('puerta_mecanica'), n_in=50, n_out=int(SR * 0.2)), peak=0.7)
    tk = L('tecla')
    # primer pitido del teclado (ventana de 0,18 s desde el primer golpe)
    i0 = int(np.argmax(np.abs(tk) > 0.05 * np.max(np.abs(tk))))
    save_wav('tecla.wav', fade(tk[i0:i0 + int(SR * 0.18)], n_in=20, n_out=int(SR * 0.05)), peak=0.5)
    save_wav('escaner.wav', fade(L('escaner_puerta'), n_in=100, n_out=int(SR * 0.2)), peak=0.55)
    t = np.arange(int(SR * 0.16)) / SR
    def tone(f):
        return np.sin(2 * np.pi * f * t) * np.minimum(1, t / 0.005) * np.minimum(1, (t[-1] - t) / 0.03)
    gap = np.zeros(int(SR * 0.05))
    save_wav('acceso_ok.wav', np.concatenate([tone(1320), gap, tone(1760)]), peak=0.4)
    save_wav('acceso_no.wav', np.concatenate([tone(330), gap, tone(330) * 0.9]), peak=0.4)


def make_jaula_sfx():
    """(18-11) Jaula del pique con sonidos metalicos reales (RECURSOS/pixabay/jaula/LICENCIA.txt). Se mantiene
    jaula_llega.wav (la bajada). Reja de la estacion, puerta de tijera, arranque, quejidos y tope de llegada."""
    def L(n):
        return load('pixabay/jaula/' + n + '.mp3')
    def cut(a, t0, t1, fi=0.02, fo=0.25):
        seg = a[int(SR * t0):int(SR * t1)]
        return fade(seg, n_in=int(SR * fi), n_out=int(SR * fo))
    r = L('reja_pesada')
    save_wav('jaula_reja_baja.wav', cut(r, 0.0, 4.6, fo=0.4), peak=0.8)
    save_wav('jaula_reja_sube.wav', cut(r, 4.6, 9.9, fo=0.5), peak=0.8)
    save_wav('jaula_reja_tope.wav', cut(L('reja_golpe'), 0.0, 0.8, fi=0.002, fo=0.2), peak=0.9)
    save_wav('jaula_puerta_cierra.wav', cut(L('puerta_cierra'), 0.0, 3.6, fo=0.4), peak=0.85)
    save_wav('jaula_puerta_abre.wav', cut(L('puerta_abre'), 0.0, 3.8, fo=0.3), peak=0.85)
    save_wav('jaula_arranque.wav', cut(L('montacargas'), 0.0, 5.5, fi=0.005, fo=1.5), peak=0.9)
    save_wav('jaula_quejido.wav', cut(L('gemido1'), 0.8, 6.3, fi=0.3, fo=0.8), peak=0.8)
    save_wav('jaula_tope.wav', cut(L('golpe_puerta'), 0.0, 3.0, fi=0.002, fo=0.8), peak=0.95)
    # puerta de tablero electrico: se suelta el cierre (clic) y la bisagra metalica chirria al abrir
    latch = cut(L('tablero_cierre'), 0.3, 1.0, fi=0.002, fo=0.2)
    hinge = cut(L('tablero_bisagra'), 0.25, 2.9, fi=0.05, fo=0.6)
    off = int(SR * 0.3)
    mix = np.zeros(max(len(latch), off + len(hinge)))
    mix[:len(latch)] += latch
    mix[off:off + len(hinge)] += hinge * 0.8
    save_wav('tablero_abre.wav', mix, peak=0.85)


def make_grito_lejano():
    """(18-11) Grito de mujer muy lejano para el polvorin (RECURSOS/pixabay/mina640/grito_mujer.mp3): se le
    sacan los agudos como si atravesara cientos de metros de galeria y se le suman ecos de roca que se apagan."""
    from scipy.signal import butter, lfilter
    a = load('pixabay/mina640/grito_mujer.mp3')
    b, aa = butter(2, 900 / (SR / 2), 'low')
    a = lfilter(b, aa, a)
    b, aa = butter(1, 180 / (SR / 2), 'high')
    a = lfilter(b, aa, a)
    out = np.zeros(len(a) + int(SR * 4.0))
    out[:len(a)] += a * 0.55
    rng2 = np.random.default_rng(640)
    for k in range(14):
        d = int(SR * (0.09 + k * 0.17 + rng2.uniform(0, 0.06)))
        g = 0.42 * (0.78 ** k)
        out[d:d + len(a)] += lowpass(a, 0.35) * g
    out = fade(out, n_in=int(SR * 0.05), n_out=int(SR * 1.5))
    save_wav('grito_lejano.wav', out, peak=0.5)


def make_zona2b():
    """(18-11) Zona 2: musica de persecucion (Horror Chase + violin tetrico encima), grito del demonio cuando
    sale volando (screech demoniaco + banshee) y piano para la bajada por la escalera. RECURSOS/pixabay/zona2b."""
    def L(n):
        return load('pixabay/zona2b/' + n + '.mp3')
    ch = L('persecucion')[:int(SR * 40.0)]
    vi = L('violin')
    mix = ch * 0.8
    for off in (0.0, 20.0):
        o = int(SR * off)
        n = min(len(vi), len(mix) - o)
        mix[o:o + n] += vi[:n] * 0.55
    save_wav('persecucion.wav', loop_xfade(mix, int(SR * 1.0)), peak=0.85)
    a = L('grito_demonio')
    b = L('banshee')[:len(a)]
    g = np.zeros(max(len(a), len(b)))
    g[:len(a)] += a
    g[:len(b)] += b * 0.6
    save_wav('demonio_grito.wav', fade(g, n_in=50, n_out=int(SR * 0.8)), peak=0.98)
    save_wav('piano_bajada.wav', fade(L('piano'), n_in=200, n_out=int(SR * 2.0)), peak=0.7)
    save_wav('escalera_quiebra.wav', fade(L('madera_quiebra'), n_in=20, n_out=int(SR * 0.6)), peak=0.95)
    body = L('caida_cuerpo')
    bone = L('hueso')
    imp = np.zeros(max(len(body), len(bone) + int(SR * 0.05)))
    imp[:len(body)] += body
    o = int(SR * 0.05)
    imp[o:o + len(bone)] += bone * 0.8
    save_wav('caida_impacto.wav', fade(imp, n_in=10, n_out=int(SR * 0.5)), peak=0.98)
    r = L('caida_riser')
    save_wav('caida_viento.wav', fade(r[:int(SR * 2.5)], n_in=200, n_out=int(SR * 0.3)), peak=0.8)
    save_wav('demonio_lame.wav', fade(L('lamida'), n_in=50, n_out=int(SR * 0.2)), peak=0.8)
    save_wav('demonio_risa.wav', fade(resample(L('risa_demonio'), 0.85), n_in=100, n_out=int(SR * 0.6)), peak=0.9)
    save_wav('golpe_sangre.wav', fade(L('sangre'), n_in=10, n_out=int(SR * 0.3)), peak=0.9)


def make_zona2c():
    """(18-11) Ambiente de la zona 2 (RECURSOS/pixabay/zona2c): zumbido de catacumba en bucle, el golpe lento de
    la roca (un latido llevado muy grave), voces y pasos lejanos, susurro, cadenas y el siseo de una lampara."""
    def L(n):
        return load('pixabay/zona2c/' + n + '.mp3')
    d = L('drone')
    save_wav('z2_drone.wav', loop_xfade(lowpass(d, 0.6), int(SR * 2.0)), peak=0.6)
    b = L('latido_lento')[int(SR * 1.75):int(SR * 2.75)]
    g = lowpass(resample(b, 0.6), 0.25)
    save_wav('z2_golpe.wav', fade(g, n_in=40, n_out=int(SR * 0.5)), peak=0.95)
    save_wav('z2_voces.wav', fade(lowpass(L('voces_eco'), 0.5), n_in=200, n_out=int(SR * 1.0)), peak=0.7)
    save_wav('z2_pasos.wav', fade(L('pasos_lejanos')[:int(SR * 8.0)], n_in=200, n_out=int(SR * 1.0)), peak=0.7)
    save_wav('z2_susurro.wav', fade(L('susurro'), n_in=100, n_out=int(SR * 0.4)), peak=0.6)
    save_wav('z2_cadenas.wav', fade(L('cadenas'), n_in=100, n_out=int(SR * 0.6)), peak=0.8)
    lg = L('lampara_gas')
    save_wav('z2_lampara.wav', loop_xfade(lg[int(SR * 2.0):int(SR * 20.0)], int(SR * 1.0)), peak=0.5)


def make_amb_reales():
    """(18-11) Ambientes reales de Pixabay en lugar de los sintetizados (sonaban a estatica de radio): ventilacion,
    refrigerador y zumbido del tablero. RECURSOS/pixabay/ambiente_real/LICENCIA.txt."""
    def L(n):
        return load('pixabay/ambiente_real/' + n + '.mp3')
    v = L('ventilacion')
    save_wav('amb_vent.wav', loop_xfade(lowpass(v[int(SR * 1.0):int(SR * 23.0)], 0.5), int(SR * 1.5)), peak=0.6)
    f = L('refrigerador')
    save_wav('amb_fridge.wav', loop_xfade(f[int(SR * 5.0):int(SR * 35.0)], int(SR * 1.0)), peak=0.5)
    h = L('zumbido_tablero')
    save_wav('amb_panel.wav', loop_xfade(h[int(SR * 10.0):int(SR * 30.0)], int(SR * 1.0)), peak=0.4)


if __name__ == '__main__':
    if '--jaula' in sys.argv:
        make_jaula_sfx()
        sys.exit()
    if '--zona2c' in sys.argv:
        make_zona2c()
        sys.exit()
    if '--zona2b' in sys.argv:
        make_zona2b()
        sys.exit()
    if '--grito' in sys.argv:
        make_grito_lejano()
        sys.exit()
    if '--ambreal' in sys.argv:
        make_amb_reales()
        sys.exit()
    if '--acceso' in sys.argv:
        make_acceso()
        sys.exit()
    if '--pasillo' in sys.argv:
        make_pasillo()
        sys.exit()
    make_audio()
    make_pixabay()
    make_mud()
    make_zona2()
    make_pasillo()
    make_acceso()
    make_amb_reales()
    make_jaula_sfx()
    make_grito_lejano()
    make_zona2b()
    make_zona2c()
    make_icons()
    make_textures()
    print('recursos listos')
