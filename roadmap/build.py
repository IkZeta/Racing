import json, os, subprocess, tempfile
from pathlib import Path

root = Path(__file__).resolve().parent
tasks = json.loads((root / 'tasks.json').read_text(encoding='utf8'))
assert len(set(t['id'] for t in tasks)) == len(tasks)
for t in tasks:
    assert t['status'] in ['Hecho','En curso','Comprometido','Provisional']
    if t['status']=='Hecho':
        assert t['commit']
        subprocess.run(['git','cat-file','-e',t['commit']+'^{commit}'],cwd=root,check=True)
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
assert '__DATA__' not in html and 'id="board"' in html
payload = html.encode('utf8')
(root/'index.html').write_bytes(payload)

# En el equipo de integración se muestra el tablero incluso antes de la siguiente consulta a GitHub.
if os.name == 'nt':
    folder = Path.home() / 'Desktop' / 'Carpeta Principal' / 'Godot' / 'RáfagaProject'
    target = folder / 'Rafaga-Roadmap.html'
    if root.parent.parent == folder and target.is_file() and target.read_bytes() != payload:
        with tempfile.NamedTemporaryFile(dir=folder, delete=False) as fresh:
            fresh.write(payload)
        os.replace(fresh.name, target)
        assert target.read_bytes() == payload
        print('Tablero local sincronizado')
