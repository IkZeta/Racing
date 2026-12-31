"""Prueba local sin cuentas ni consumo de cuota. Usa un repositorio efímero."""
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
from http.client import HTTPConnection
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
from unittest.mock import patch

here = Path(__file__).parent.resolve()
sys.path.insert(0,str(here))
spec = spec_from_loader("office",SourceFileLoader("office",str(here/"oficina.pyw")))
office = module_from_spec(spec)
spec.loader.exec_module(office)


def check_shares():
    def quota(**left):
        return {a:[{"remaining":v} for v in values] for a,values in left.items()}
    def auto(quotas, busy=()):
        return list(office.shares("auto",quotas,set(busy)))
    def refused(*args):
        try:
            auto(*args)
        except ValueError:
            return True
        return False
    assert auto(quota(codex=[90,30],claude=[60,55]))==["claude"]  # Manda la ventana más justa.
    assert auto(quota(codex=[70],claude=[60]))==["codex"]
    assert auto(quota(codex=[70],claude=[60]),["codex"])==["claude"]
    assert auto(quota(codex=[10],claude=[]))==["claude"] and auto(quota(codex=[50]))==["codex"]
    assert refused(quota(codex=[5],claude=[0])) and refused({},["codex","claude"])
    both=office.shares("both",quota(codex=[15],claude=[80]),set())
    assert "principal" in both["claude"] and "apoyo" in both["codex"]
    assert "Claude 80 %" in both["codex"]
    assert list(office.shares("codex",quota(codex=[0]),set()))==["codex"]


def check_codex_permissions():
    def fake(command, prompt, cwd, name, env=None):
        assert command[:4]==["codex","exec","-s","workspace-write"] and cwd==here
        assert command[4:command.index("--color")]==expected
        assert '--headless --audio-driver Dummy --log-file build/godot.log' in prompt
        assert prompt.endswith("encargo") and command[-1]=="-"
        Path(command[command.index("-o")+1]).write_text("ok",encoding="utf8")
        return 0,b"",b"",False

    with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ,CODEX_HOME=tmp), \
            patch.object(office.agents,"_execute",fake), \
            patch.object(office.agents,"_codex_command",return_value=["codex"]), \
            patch.object(office.agents,"_godot",return_value=Path("con espacios/Godot.exe")):
        config=Path(tmp)/"config.toml"
        expected=["-c","windows.sandbox=unelevated"] if os.name=="nt" else []
        assert office.agents._run_codex("encargo",here)=="ok" and not config.exists()
        original='[windows]\nsandbox = "elevated"\n'
        config.write_text(original,encoding="utf8")
        expected=[]
        assert office.agents._run_codex("encargo",here)=="ok"
        assert config.read_text(encoding="utf8")==original


def check_permissions():
    calls=[]
    def fake(command, prompt, cwd, name, env=None):
        calls.append((command,env))
        return 0,b'{"type":"result","subtype":"success","result":"ok"}',b"",False
    exe=Path("C:/con espacios/Godot_v9_console.exe")
    with patch.object(office.agents,"_execute",fake), patch.object(office.agents,"_claude_command",return_value="claude"):
        for godot in (exe,None):
            with patch.object(office.agents,"_godot",return_value=godot):
                assert office.agents._run_claude("x",here)=="ok"
    (command,env),(plain,_)=calls
    allowed=command[command.index("--allowedTools")+1:command.index("--disallowedTools")]
    assert allowed[-1]=="Bash(Godot_v9_console.exe --headless --audio-driver Dummy *)" and "Bash(git commit *)" in allowed
    assert env["PATH"].startswith(str(exe.parent)) and not any("Godot" in a for a in plain)
    assert "Bash(git push *)" in command[command.index("--disallowedTools"):]
    assert not any("bypass" in a or a in ("Bash","Bash(*)","Bash(git *)") for a in command)


def check():
    check_shares()
    check_codex_permissions()
    check_permissions()
    gate=threading.Event()
    def fake(name, prompt, cwd):
        assert (cwd/".git").exists() and prompt.endswith("¡Hola! & ' \" <x>")
        gate.wait(5)
        return "Listo "+name

    with tempfile.TemporaryDirectory() as tmp, patch.object(office.agents,"run_agent",fake), patch.object(office.agents,"quotas",return_value={}):
        office.HOME=Path(tmp)/"prueba"
        office.ROOT=Path(tmp)
        subprocess.run(["git","init","-b","main","-q"],cwd=tmp,check=True)
        subprocess.run(["git","-c","user.name=Local","-c","user.email=test@example.invalid","commit","-qm","test","--allow-empty"],cwd=tmp,check=True)
        with office.ThreadingHTTPServer(("127.0.0.1",0), office.Office) as server:
            server.host="127.0.0.1:"+str(server.server_port)
            threading.Thread(target=server.serve_forever,daemon=True).start()
            headers={"X-Office":office.KEY,"Origin":"http://"+server.host,"Content-Type":"application/json"}
            def request(code, fields=headers, method="POST", target="both", **body):
                conn=HTTPConnection(server.host, timeout=5)
                # El servidor responde a GET y a los 403 sin leer el cuerpo. En Windows, cerrar con datos
                # sin leer puede abortar la conexión, así que en esos casos no se envía.
                text=json.dumps(body or dict(target=target,prompt="¡Hola! & ' \" <x>"))
                conn.request(method,"/api",text if method=="POST" and code!=403 else None,fields)
                res=conn.getresponse()
                data=json.load(res)
                conn.close()
                assert res.status==code, (res.status,code,data)
                return data
            request(403,{}, "GET")
            request(403,headers|{"Origin":"https://example.org"})
            request(403,headers|{"Host":"example.org"})
            request(403,headers|{"X-Office":"invalid"})
            request(400,target="otro")
            first=request(200,method="GET")
            assert first["seen"] is None and [u["title"] for u in first["updates"]]==["test"],first
            assert first["updates"][0]["branch"]=="main" and first["updates"][0]["agent"]=="codex"
            request(202)
            request(400)
            request(400,target="auto")
            gate.set()
            for _ in range(100):
                jobs=request(200,method="GET")["jobs"]
                if all(j["status"] not in office.ACTIVE for j in jobs):
                    break
                time.sleep(.1)
            assert sorted(j["answer"] for j in jobs)==["Listo claude","Listo codex"],jobs
            assert len({j['branch'] for j in jobs})==2
            assert all(j["end"]>=j["at"] for j in jobs)
            # Una entrega en rama aparece firmada, sin la dirección del coautor.
            tree=office.HOME/"trabajos"/next(j["id"] for j in jobs if j["agent"]=="codex")
            subprocess.run(["git","-c","user.name=Local","-c","user.email=test@example.invalid","commit","-q","--allow-empty",
                            "-m","T000 Entrega <b>","-m","Pruebas OK\n\nCo-Authored-By: Claude <privado@example.invalid>"],cwd=tree,check=True)
            office.FEED["at"]=None
            data=request(200,method="GET")
            entry=next(u for u in data["updates"] if u["title"]=="T000 Entrega <b>")
            assert entry["agent"]=="claude" and entry["body"]=="Pruebas OK" and entry["branch"].startswith("codex-local/nota-"),entry
            assert "privado@" not in json.dumps(data) and len(data["updates"])==2
            for bad in ("abc",["../x"],[1],["a"*12]*101):
                request(400,seen=bad)
            request(403,headers|{"Origin":"https://example.org"},seen=[entry["id"]])
            request(202,seen=[entry["id"]])
            request(202,seen=[entry["id"],jobs[0]["id"]])
            office.SEEN=None
            office.JOBS.clear()
            office.restore()
            assert jobs==office.JOBS
            assert request(200,method="GET")["seen"]==[entry["id"],jobs[0]["id"]]
            with patch.object(office,"ROOT",Path(tmp)/"no-existe"):
                office.FEED["at"]=None
                assert len(request(200,method="GET")["updates"])==2
            server.shutdown()
    print("Pizarra OK")


if __name__=="__main__":
    check()
