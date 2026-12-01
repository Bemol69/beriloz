"""Descarga modelos CC0 de Poly Haven (gltf 1k) a godot/models/polyhaven/<id>/ y anota la licencia.
Uso: python tools/get_polyhaven.py id1 id2 ..."""
import json, os, sys, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'godot', 'models', 'polyhaven')
LIC = os.path.join(ROOT, 'RECURSOS', 'polyhaven_modelos', 'LICENCIA.txt')
UA = {'User-Agent': 'Mozilla/5.0 (game asset fetch)'}


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()


lines = []
for mid in sys.argv[1:]:
    info = json.loads(get('https://api.polyhaven.com/info/' + mid))
    files = json.loads(get('https://api.polyhaven.com/files/' + mid))
    g = files['gltf']['1k']['gltf']
    d = os.path.join(OUT, mid)
    os.makedirs(os.path.join(d, 'textures'), exist_ok=True)
    open(os.path.join(d, os.path.basename(g['url'])), 'wb').write(get(g['url']))
    for rel, f in g.get('include', {}).items():
        p = os.path.join(d, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, 'wb').write(get(f['url']))
    lines.append('%-24s %-32s autores: %s  https://polyhaven.com/a/%s' % (mid, info.get('name', ''), ', '.join(info.get('authors', {}).keys()), mid))
    print('ok', mid)
old = open(LIC, encoding='utf-8').read() if os.path.exists(LIC) else 'Modelos 3D de Poly Haven (https://polyhaven.com), licencia CC0 (dominio publico): uso comercial libre, sin atribucion.\nDescargados en gltf 1k a godot/models/polyhaven/<id>/.\n'
open(LIC, 'w', encoding='utf-8').write(old + '\n'.join(lines) + '\n')
