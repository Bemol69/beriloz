"""Hoja de capturas del trabajo de la noche del 16-11-2026 (renders/BERILOZ_resumen_noche.png)."""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')
F = ImageFont.truetype(os.path.join(ROOT, 'RECURSOS', 'fuentes', 'BarlowCondensed-Bold.ttf'), 30)
SHOTS = [('menu_tablero', 'Menú nuevo'), ('m_llegada', 'Llegada sin energía'), ('m_galeria_n_luz', 'Galería con energía'),
         ('m_taller_luz', 'Taller y scoop'), ('m_gruta', 'Comedor y gruta'), ('m_refugio', 'Cámara refugio'),
         ('m_subest', 'Subestación'), ('m_geologia', 'Container de geología'), ('m_caverna_agua', 'Caverna con agua'),
         ('m_laguna', 'Laguna y estalactitas'), ('m_perfo', 'Frente G7 y PERFO-2'), ('m_grieta', 'La grieta'),
         ('ui_mochila_2', 'Mochila nueva'), ('ui_nota_2', 'Nota de papel'), ('ui_nota_0', 'Registro impreso')]
TW, TH = 640, 360
cols = 3
rows = (len(SHOTS) + cols - 1) // cols
img = Image.new('RGB', (cols * TW, rows * TH), (20, 20, 20))
d = ImageDraw.Draw(img)
for i, (n, lab) in enumerate(SHOTS):
    p = os.path.join(R, 'juego_%s.png' % n)
    if not os.path.exists(p):
        continue
    im = Image.open(p).convert('RGB').resize((TW, TH))
    x, y = (i % cols) * TW, (i // cols) * TH
    img.paste(im, (x, y))
    d.rectangle((x, y + TH - 44, x + TW, y + TH), fill=(0, 0, 0))
    d.text((x + 14, y + TH - 40), lab, font=F, fill=(236, 228, 214))
out = os.path.join(R, 'BERILOZ_resumen_noche.png')
img.save(out)
print(out)
