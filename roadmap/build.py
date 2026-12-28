import json, subprocess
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
(root/'index.html').write_text((root/'template.html').read_text(encoding='utf8').replace('__DATA__',data),encoding='utf8')
