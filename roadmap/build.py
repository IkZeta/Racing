import base64, hashlib, json, os, subprocess, tempfile
from pathlib import Path

root = Path(__file__).resolve().parent
tasks = json.loads((root / 'tasks.json').read_text(encoding='utf8'))
assert len(set(t['id'] for t in tasks)) == len(tasks)
for t in tasks:
    assert t['status'] in ['Hecho','En curso','Comprometido','Provisional']
    if t['status']=='Hecho':
        assert t['commit']
commits = [t['commit']+'^{commit}' for t in tasks if t['status']=='Hecho']
types = subprocess.check_output(['git', 'cat-file', '--batch-check=%(objecttype)'],
    input=''.join(c+'\n' for c in commits), cwd=root, encoding='utf8').splitlines()
assert types == ['commit'] * len(commits), 'Commit de cierre no válido'
log = subprocess.check_output(['git','log','-6','--format=%h%x09%as%x09%s','--numstat','--','*.gd','*.tscn','project.godot','export_presets.cfg'],cwd=root.parent,encoding='utf8')
changes = []
for line in log.splitlines():
    if not line: continue
    a,b,c=line.split('\t',2)
    if b.isdigit() or b=='-':
        if a!='-':
            changes[-1][3]+=int(a)
            changes[-1][4]+=int(b)
    else:
        changes.append([a,b,c,0,0])
data=json.dumps([tasks,changes],ensure_ascii=False).replace('<','\\u003c')
html = (root/'template.html').read_text(encoding='utf8').replace('__DATA__',data)
previews = {p.stem: 'data:image/webp;base64,'+base64.b64encode(p.read_bytes()).decode()
            for p in sorted((root/'previews').glob('*.webp'))}
html = html.replace('__IMAGES__', json.dumps(previews))
for marker, filename in [('__STYLE__','style.css'), ('__THREE__','vendor/three.min.js'),
                         ('__ART__','office_art.js'), ('__SCENE__','office.js'), ('__APP__','app.js')]:
    if marker in html:
        source = (root/filename).read_text(encoding='utf8')
        if marker=='__THREE__' and source.startswith('console.warn('):
            source = 'void ' + source.split('\n',1)[1]  # Omit the UMD deprecation notice, keep the license.
        assert '</script' not in source.lower()
        html = html.replace(marker,source)
assert '__DATA__' not in html and 'id="board"' in html
payload = html.encode('utf8')
(root/'index.html').write_bytes(payload)

# En el equipo de integración se muestra el tablero incluso antes de la siguiente consulta a GitHub.
if os.name == 'nt':
    folder = Path.home() / 'Desktop' / 'Carpeta Principal' / 'Godot' / 'RáfagaProject'
    target = folder / 'Rafaga-Roadmap.html'
    if root.parent.parent == folder and target.is_file():
        # El vigilante consulta la última versión remota con If-None-Match.
        # Mantener su ETag durante la ventana de caché evita que restaure el HTML anterior.
        tag = target.with_suffix('.html.etag')
        if tag.is_file():
            lines = tag.read_text(encoding='utf-8-sig').splitlines()
            if len(lines) == 2 and lines[0].startswith('"'):
                digest = hashlib.sha256(payload).hexdigest().upper()
                with tempfile.NamedTemporaryFile(dir=folder, delete=False) as fresh:
                    fresh.write((lines[0] + chr(10) + digest + chr(10)).encode('utf8'))
                os.replace(fresh.name, tag)
    if root.parent.parent == folder and target.is_file() and target.read_bytes() != payload:
        with tempfile.NamedTemporaryFile(dir=folder, delete=False) as fresh:
            fresh.write(payload)
        os.replace(fresh.name, target)
        assert target.read_bytes() == payload
        print('Tablero local sincronizado')
