"""Prueba local sin cuentas ni consumo de cuota. Usa un repositorio efímero."""
import json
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


def check():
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
            def request(code, fields=headers, method="POST", target="both"):
                conn=HTTPConnection(server.host, timeout=5)
                conn.request(method,"/api",json.dumps(dict(target=target,prompt="¡Hola! & ' \" <x>")),fields)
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
            request(202)
            request(400)
            gate.set()
            for _ in range(100):
                jobs=request(200,method="GET")["jobs"]
                if all(j["status"] not in office.ACTIVE for j in jobs):
                    break
                time.sleep(.1)
            assert sorted(j["answer"] for j in jobs)==["Listo claude","Listo codex"],jobs
            assert len({j['branch'] for j in jobs})==2
            office.JOBS.clear()
            office.restore()
            assert jobs==office.JOBS
            server.shutdown()
    print("Pizarra OK")


if __name__=="__main__":
    check()
