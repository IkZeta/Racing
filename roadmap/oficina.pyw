"""Pizarra privada. Ejecutar mediante pythonw, sin servicio permanente ni puertos públicos."""
import json
import os
import re
import secrets
import subprocess
import threading
import time
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import agents

ROOT = Path(__file__).resolve().parents[1]
HOME = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "RafagaOffice"
LOCK = threading.RLock()
KEY = secrets.token_hex(32)
JOBS = []
ACTIVE = {"Preparando", "Ejecutando"}
LAST = time.monotonic()
SEEN = None  # Identificadores de novedades leídas. None hasta la primera consulta.
FEED = dict(at=None, items=[])
FEED_LOCK = threading.Lock()
RULES = """Estás en una copia de trabajo aislada de Ráfaga. Lee AGENTS.md y el roadmap.
Respeta las asignaciones. Si haces cambios, déjalos en tu rama local para revisión.
No publiques, no cambies de rama ni modifiques otros árboles de trabajo o el HTML del escritorio.
Para Godot solo --headless --audio-driver Dummy. No abras ventanas. Conserva el PCK original.
"""
REQUEST = "El usuario envió este encargo desde la pizarra:\n"
NAMES = {"codex": "Codex", "claude": "Claude"}
UNKNOWN = 20  # Sin lectura vigente se trata como cuota justa, no como agotada.
RESERVE = 5  # Con este porcentaje o menos no se asignan encargos automáticos.


def shares(target, quotas, busy):
    """Elige agentes y explica el reparto. Manda la ventana con menos cuota restante."""
    left = {a: min((q["remaining"] for q in quotas.get(a, [])), default=None) for a in NAMES}
    score = {a: UNKNOWN if v is None else v for a, v in left.items()}
    text = "Cuota restante al enviar: " + ", ".join(
        f"{NAMES[a]} {'sin lectura' if v is None else str(v) + ' %'}" for a, v in left.items()) + "."
    if target == "both":
        # En caso de empate implementa Codex, que integra.
        lead = max(NAMES, key=score.get)
        return {a: text + (" Reparto: principal, implementa el encargo." if a == lead else
                           " Reparto: apoyo, revisa riesgos y propone pruebas sin duplicar la implementación.")
                for a in NAMES}
    if target != "auto":
        return {target: text}
    free = [a for a in NAMES if a not in busy]
    if not free:
        raise ValueError("Los dos agentes tienen un encargo en marcha. Espera una respuesta.")
    able = [a for a in free if score[a] > RESERVE]
    if not able:
        raise ValueError("No hay un agente libre con cuota suficiente. Espera o elige uno a mano.")
    return {max(able, key=score.get): text + " Reparto: asignado automáticamente."}


def persist():
    HOME.mkdir(parents=True, exist_ok=True)
    tmp = HOME / "jobs.tmp"
    tmp.write_text(json.dumps(JOBS, ensure_ascii=False), encoding="utf8")
    tmp.replace(HOME / "jobs.json")


def clean_ids(ids, limit=100):
    if (not isinstance(ids, list) or len(ids) > limit or
            not all(isinstance(i, str) and re.fullmatch("[0-9a-f]{12}", i) for i in ids)):
        raise ValueError("Lista de novedades incorrecta.")
    return ids


def mark_seen(ids):
    global SEEN
    ids = clean_ids(ids)
    with LOCK:
        SEEN = list(dict.fromkeys((SEEN or []) + ids))[-500:]
        HOME.mkdir(parents=True, exist_ok=True)
        tmp = HOME / "seen.tmp"
        tmp.write_text(json.dumps(SEEN), encoding="utf8")
        tmp.replace(HOME / "seen.json")


def git_log(*revs):
    fields = ("%H", "%ct", "%S", "%(trailers:key=Co-Authored-By,valueonly,separator=%x2C)", "%s", "%b")
    result = subprocess.run(["git", "log", "--no-merges", "--source", "-20",
                             "--format=" + "%x1f".join(fields) + "%x1e", *revs, "--"],
                            cwd=ROOT, capture_output=True, timeout=20,
                            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    if result.returncode:
        raise OSError("git log")
    items = []
    for record in result.stdout.decode("utf8", "replace").split("\x1e"):
        if not record.strip():
            continue
        commit, at, ref, authors, title, body = record.strip("\r\n").split("\x1f", 5)
        branch = re.sub("^refs/(heads|remotes/[^/]+)/", "", ref)
        # Todos los commits comparten autor de Git. Codex integra main y Claude firma como coautor.
        claude = "claude" in authors.lower() or branch.startswith("claude/")
        body = "\n".join(x for x in body.splitlines() if not x.lower().startswith("co-authored-by:"))
        items.append(dict(id=commit[:12], at=int(at), branch=branch, title=title,
                          agent="claude" if claude else "codex", body=body.strip()[:3000]))
    return items


def updates():
    """Commits locales recientes de main y de las ramas sin integrar. No consulta la red."""
    with FEED_LOCK:
        if FEED["at"] is None or time.monotonic() - FEED["at"] > 15:
            try:
                items = git_log("main") + git_log("--branches", "--remotes", "--not", "main")
                FEED["items"] = sorted(items, key=lambda i: i["at"], reverse=True)
            except (OSError, ValueError, subprocess.TimeoutExpired):
                pass  # Se conserva la última lectura válida.
            FEED["at"] = time.monotonic()
        return FEED["items"]


def restore():
    global SEEN
    try:
        SEEN = clean_ids(json.loads((HOME / "seen.json").read_text(encoding="utf8")), 500)
    except (OSError, ValueError):
        SEEN = None
    path = HOME / "jobs.json"
    if path.exists():
        JOBS[:] = json.loads(path.read_text(encoding="utf8"))
        for j in JOBS:
            if j["status"] in ACTIVE:
                j.update(status="Interrumpido", answer="Se cerró la pizarra antes de recibir respuesta.")
        persist()


def worker(job):
    try:
        # git crea una rama nueva por encargo. Nunca se ejecuta texto de la web como comando.
        dest = HOME / "trabajos" / job["id"]
        result = subprocess.run(["git", "worktree", "add", "-b", job["branch"], str(dest), "main"],
                                cwd=ROOT, capture_output=True, timeout=100,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        if result.returncode:
            raise RuntimeError(result.stderr.decode("utf8", "replace")[-500:])
        with LOCK:
            job.update(status="Ejecutando")
            persist()
        answer = agents.run_agent(job["agent"], RULES + job["share"] + "\n" + REQUEST + job["prompt"], dest)
        status = "Respuesta"
    except Exception as exc:
        status, answer = "Error", str(exc)
    with LOCK:
        job.update(status=status, answer=answer[:48000], end=int(time.time()))
        persist()


def submit(data):
    target, msg = data.get("target"), data.get("prompt")
    if target not in ("codex", "claude", "both", "auto") or not isinstance(msg, str) or not 1 <= len(msg.strip()) <= 8000:
        raise ValueError("Revisa el texto y el destinatario.")
    quotas = agents.quotas()
    with LOCK:
        busy = {j["agent"] for j in JOBS if j["status"] in ACTIVE}
        targets = shares(target, quotas, busy)
        if busy & targets.keys():
            raise ValueError("Ese destinatario ya tiene un encargo en marcha. Espera su respuesta.")
        batch = []
        for agent, share in targets.items():
            uid = secrets.token_hex(6)
            branch = ("codex-local" if agent == "codex" else "claude") + "/nota-" + uid
            batch.append(dict(id=uid, agent=agent, prompt=msg.strip(), status="Preparando",
                              at=int(time.time()), branch=branch, share=share, answer=""))
        JOBS[:0] = batch
        persist()
        for job in batch:
            threading.Thread(target=worker, args=(job,)).start()


class Office(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, body, code=200, mime="application/json"):
        if isinstance(body, dict):
            body = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", mime + "; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Content-Security-Policy", "default-src 'none'; script-src 'unsafe-inline'; "
                         "style-src 'unsafe-inline'; img-src data:; connect-src 'self'; "
                         "frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def valid(self):
        return self.headers.get("Host") == self.server.host and secrets.compare_digest(
            self.headers.get("X-Office", "").encode(), KEY.encode())

    def do_GET(self):
        global LAST
        if self.path == "/" and self.headers.get("Host") == self.server.host:
            return self.reply((ROOT / "roadmap/index.html").read_bytes(), mime="text/html")
        if self.path != "/api" or not self.valid():
            return self.reply({}, 403)
        LAST = time.monotonic()
        quotas, feed = agents.quotas(), updates()
        with LOCK:
            recent = JOBS[:40]
            self.reply(dict(quotas=quotas, jobs=recent, updates=feed, seen=SEEN))

    def do_POST(self):
        if (self.path != "/api" or not self.valid() or
                self.headers.get("Origin") != "http://" + self.server.host or
                self.headers.get("Content-Type") != "application/json"):
            return self.reply({}, 403)
        try:
            n = int(self.headers.get("Content-Length", 0))
            if not 1 <= n <= 40000:
                raise ValueError("Tamaño incorrecto.")
            data = json.loads(self.rfile.read(n))
            if not isinstance(data, dict):
                raise ValueError("Petición incorrecta.")
            if "seen" in data:
                mark_seen(data["seen"])
            else:
                submit(data)
        except ValueError as exc:
            return self.reply(dict(error=str(exc)), 400)
        self.reply(dict(ok=True), 202)


def launch():
    # Una sola instancia para todas las pestañas. El secreto viaja en el fragmento local.
    HOME.mkdir(parents=True, exist_ok=True)
    import msvcrt
    with (HOME / "oficina.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError:
            url = (HOME / "url.txt").read_text()
            if url.startswith("http://127.0.0.1:"):
                webbrowser.open(url)
            return
        restore()
        with ThreadingHTTPServer(("127.0.0.1", 0), Office) as server:
            server.host = "127.0.0.1:" + str(server.server_port)
            url = "http://" + server.host + "/#local=" + KEY
            (HOME / "url.txt").write_text(url)
            webbrowser.open(url)
            server.timeout = 3
            while time.monotonic() - LAST < 600 or any(j["status"] in ACTIVE for j in JOBS):
                server.handle_request()


if __name__ == "__main__":
    launch()
