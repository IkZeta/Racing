"""Ejecución de Codex y Claude Code y lectura de sus cuotas (T079)."""
from __future__ import annotations

import json
import math
import os
import shutil
import subprocess
import tempfile
import threading
import time
import tomllib
from datetime import datetime
from pathlib import Path

TIMEOUT = 45 * 60
TAIL_BYTES = 512 * 1024
MAX_SESSIONS = 20
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
CLAUDE_LABELS = {
    "five_hour": "5 h",
    "seven_day": "7 d",
    "seven_day_opus": "7 d Opus",
    "seven_day_sonnet": "7 d Sonnet",
}

# Permisos de los encargos de Claude, aprobados por el usuario (T082). Python y Node pueden
# ejecutar cualquier cosa: estas reglas evitan esperas, no aíslan la sesión.
GODOT_ARGS = "--headless --audio-driver Dummy"
CLAUDE_ALLOWED = ["Bash(python *)", "Bash(node *)", "Bash(git add *)", "Bash(git commit *)"]
CLAUDE_DENIED = ["Bash(git push *)", "PowerShell(git push *)"]
CLAUDE_NOTE = ("Puedes ejecutar con Bash python, node, git add y git commit. Prueba tus cambios y "
               "confírmalos en tu rama local. No uses git push ni otra vía para publicar.")

_lock = threading.Lock()
_claude: dict[str, dict] | None = None


class AgentError(RuntimeError):
    """Fallo de un agente con un mensaje apto para mostrar en la pizarra."""


# --- Ejecución ---------------------------------------------------------------

def run_agent(agent: str, prompt: str, cwd: Path) -> str:
    """Ejecuta el agente en el worktree indicado y devuelve su respuesta final."""
    if agent not in ("codex", "claude"):
        raise ValueError("Agente desconocido: usa 'codex' o 'claude'.")
    if not isinstance(prompt, str) or not prompt.strip():
        raise ValueError("El encargo está vacío.")
    cwd = Path(cwd).resolve()
    if not (cwd / ".git").exists():
        raise ValueError("La carpeta de trabajo no es un worktree de git.")
    return (_run_codex if agent == "codex" else _run_claude)(prompt, cwd)


def _codex_sandbox() -> list[str]:
    args = ["-s", "workspace-write"]
    if os.name == "nt":
        # Sin backend de Windows, la CLI reduce workspace-write a solo lectura.
        # Respetar el backend configurado y limitar el valor por defecto a este proceso.
        config = Path(os.environ.get("CODEX_HOME") or Path.home() / ".codex") / "config.toml"
        settings = tomllib.loads(config.read_text(encoding="utf-8-sig")) if config.is_file() else {}
        if not settings.get("windows", {}).get("sandbox"):
            args.extend(["-c", "windows.sandbox=unelevated"])
    return args


def _run_codex(prompt: str, cwd: Path) -> str:
    godot = _godot()
    if godot:
        prompt = (f'Para las pruebas usa "{godot}" {GODOT_ARGS} --log-file build/godot.log '
                  'desde la raíz de tu copia y añade los argumentos de la prueba.\n' + prompt)
    with tempfile.TemporaryDirectory(prefix="rafaga-", ignore_cleanup_errors=True) as tmp:
        output = Path(tmp) / "respuesta.txt"
        command = [*_codex_command(), "exec", *_codex_sandbox(),
                   "--color", "never", "-o", str(output), "-"]
        code, _, stderr, expired = _execute(command, prompt, cwd, "Codex")
        if expired:
            raise _timeout_error("Codex")
        if code:
            raise _failure("Codex", code, stderr)
        try:
            answer = output.read_text(encoding="utf-8", errors="replace").strip()
        except OSError:
            answer = ""
    if not answer:
        raise AgentError("Codex terminó sin respuesta final.")
    return answer


def _run_claude(prompt: str, cwd: Path) -> str:
    allowed, note, env = list(CLAUDE_ALLOWED), CLAUDE_NOTE, None
    godot = _godot()
    if godot:
        # En el PATH se llama sin ruta ni comillas y la regla exige el modo sin ventana ni sonido.
        allowed.append(f"Bash({godot.name} {GODOT_ARGS} *)")
        note += f" Para Godot escribe exactamente: {godot.name} {GODOT_ARGS} y el resto de argumentos."
        env = os.environ | {"PATH": str(godot.parent) + os.pathsep + os.environ.get("PATH", "")}
    command = [_claude_command(), "-p", "--permission-mode", "acceptEdits",
               "--output-format", "stream-json", "--verbose",
               "--append-system-prompt", note,
               "--allowedTools", *allowed, "--disallowedTools", *CLAUDE_DENIED]
    code, stdout, stderr, expired = _execute(command, prompt, cwd, "Claude Code", env)
    result = None
    for line in stdout.splitlines():
        event = _json_object(line)
        if event.get("type") == "rate_limit_event":
            record_claude(event)
        elif event.get("type") == "result":
            result = event
    if expired:
        raise _timeout_error("Claude Code")
    text = result.get("result") if result else None
    text = text.strip() if isinstance(text, str) else ""
    if code or (result and (result.get("is_error") or result.get("subtype") != "success")):
        raise _failure("Claude Code", code, stderr + b"\n" + text.encode("utf-8", "replace"))
    if not text:
        raise AgentError("Claude Code terminó sin respuesta final.")
    return text


def _godot() -> Path | None:
    """Ejecutable de consola más reciente junto al proyecto."""
    for folder in Path(__file__).resolve().parents[2:4]:
        found = sorted(folder.glob("Godot_v*_console.exe"))
        if found:
            return found[-1]
    return None


def _execute(command: list[str], prompt: str, cwd: Path,
             name: str, env: dict[str, str] | None = None) -> tuple[int, bytes, bytes, bool]:
    """Devuelve código, stdout, stderr y si se agotó el tiempo."""
    try:
        process = subprocess.Popen(
            command, cwd=cwd, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, creationflags=NO_WINDOW)
    except OSError as error:
        raise AgentError(f"No se pudo iniciar {name} (error {error.errno}).") from None
    try:
        stdout, stderr = process.communicate(prompt.encode("utf-8"), timeout=TIMEOUT)
        return process.returncode, stdout, stderr, False
    except subprocess.TimeoutExpired:
        _kill_tree(process)
        try:
            stdout, stderr = process.communicate(timeout=10)
        except subprocess.TimeoutExpired:
            stdout, stderr = b"", b""
        return -1, stdout, stderr, True
    except BaseException:
        _kill_tree(process)
        raise


def _kill_tree(process: subprocess.Popen) -> None:
    """Cierra también los procesos hijos: codex.js lanza el binario nativo."""
    if os.name == "nt" and process.poll() is None:
        taskkill = Path(os.environ.get("SystemRoot", r"C:\Windows")) / "System32/taskkill.exe"
        try:
            subprocess.run([str(taskkill), "/PID", str(process.pid), "/T", "/F"],
                           stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                           stderr=subprocess.DEVNULL, creationflags=NO_WINDOW, timeout=15)
        except (OSError, subprocess.TimeoutExpired):
            pass
    if process.poll() is None:
        process.kill()


def _codex_command() -> list[str]:
    wrapper = shutil.which("codex.cmd")
    if not wrapper and os.environ.get('APPDATA'):
        wrapper = str(Path(os.environ['APPDATA']) / 'npm/codex.cmd')
    if wrapper:
        folder = Path(wrapper).resolve().parent
        script = folder / "node_modules/@openai/codex/bin/codex.js"
        local_node = folder / "node.exe"
        node = str(local_node) if local_node.is_file() else shutil.which("node.exe")
        if not node and os.environ.get('ProgramFiles'):
            installed = Path(os.environ['ProgramFiles']) / 'nodejs/node.exe'
            if installed.is_file():
                node = str(installed)
        if script.is_file() and node:
            return [node, str(script)]
    binary = shutil.which("codex.exe")
    if binary:
        return [binary]
    raise AgentError("No se encontró Codex. Comprueba la instalación y el PATH.")


def _claude_command() -> str:
    binary = shutil.which("claude.exe")
    if binary:
        return binary
    local = Path.home() / ".local/bin/claude.exe"
    if local.is_file():
        return str(local)
    raise AgentError("No se encontró claude.exe. Comprueba la instalación y el PATH.")


def _timeout_error(name: str) -> AgentError:
    return AgentError(f"{name} superó el límite de {TIMEOUT // 60} minutos y se detuvo.")


def _failure(name: str, code: int, detail: bytes) -> AgentError:
    """Resume la causa sin copiar la salida, que puede contener datos privados."""
    tail = detail[-4000:].decode("utf-8", "replace").lower()
    causes = (
        (("usage limit", "rate limit", "hit your limit", "too many requests"),
         "Posible límite de uso alcanzado."),
        (("not logged in", "/login", "codex login", "unauthorized", "authentication_error"),
         "Posible sesión caducada: inicia sesión en su terminal."),
        (("stream disconnected", "connection error", "econnrefused", "enotfound", "etimedout"),
         "Posible fallo de conexión."),
    )
    hint = next((text for words, text in causes if any(word in tail for word in words)),
                "Revisa el agente en su terminal.")
    return AgentError(f"{name} no completó el encargo (código {code}). {hint}")


# --- Cuotas ------------------------------------------------------------------

def quotas() -> dict[str, list[dict]]:
    """Cuotas vigentes conocidas; una lista vacía significa que no hay datos."""
    now = time.time()
    with _lock:
        claude = [dict(_load_claude()[key]) for key in CLAUDE_LABELS if key in _load_claude()]
    return {name: [item for item in items if item["reset"] > now]
            for name, items in (("codex", _codex_quotas()), ("claude", claude))}


def record_claude(event: dict) -> bool:
    """Guarda la cuota de un rate_limit_event. Devuelve si contenía datos útiles."""
    if not isinstance(event, dict) or event.get("type") != "rate_limit_event":
        return False
    info = event.get("rate_limit_info")
    if not isinstance(info, dict):
        return False
    windows = info.get("unifiedWindows")
    if isinstance(windows, dict) and windows:
        saved = False
        for kind, window in windows.items():
            if isinstance(window, dict):
                saved |= record_claude({"type": "rate_limit_event", "rate_limit_info": {
                    "rateLimitType": kind, "utilization": window.get("utilization"),
                    "resetsAt": window.get("resetsAt")}})
        if saved:
            return True
    kind = info.get("rateLimitType")
    used, reset = _number(info.get("utilization")), _number(info.get("resetsAt"))
    # utilization es una fracción; puede superar 1 ligeramente al agotar la cuota.
    if not isinstance(kind, str) or kind not in CLAUDE_LABELS:
        return False
    if used is None or not 0 <= used <= 1.5 or reset is None or reset <= time.time():
        return False
    item = _quota(CLAUDE_LABELS[kind], used * 100, reset, time.time())
    with _lock:
        cache = _load_claude()
        cache[kind] = item
        _save_claude(cache)
    return True


def _codex_quotas() -> list[dict]:
    root = Path(os.environ.get("CODEX_HOME") or Path.home() / ".codex") / "sessions"
    files = []
    try:
        for path in root.rglob("*.jsonl"):
            try:
                files.append((path.stat().st_mtime, path))
            except OSError:
                continue
    except OSError:
        pass
    files.sort(key=lambda entry: entry[0], reverse=True)
    latest_at, latest = 0.0, []
    for modified, path in files[:MAX_SESSIONS]:
        if modified < latest_at:
            break  # Los archivos restantes no pueden tener un evento más reciente.
        at, items = _codex_session(path)
        if items and at > latest_at:
            latest_at, latest = at, items
    return latest


def _codex_session(path: Path) -> tuple[float, list[dict]]:
    """Último token_count con cuota dentro de la cola del archivo."""
    try:
        with path.open("rb") as stream:
            size = stream.seek(0, os.SEEK_END)
            stream.seek(max(0, size - TAIL_BYTES))
            lines = stream.read(TAIL_BYTES).splitlines()
    except OSError:
        return 0.0, []
    for line in reversed(lines):
        if b'"token_count"' not in line:
            continue
        event = _json_object(line)
        payload = event.get("payload")
        if event.get("type") != "event_msg" or not isinstance(payload, dict):
            continue
        limits = payload.get("rate_limits")
        if payload.get("type") != "token_count" or not isinstance(limits, dict):
            continue
        if limits.get("limit_id") not in (None, "codex"):
            continue  # Cuota aparte de un modelo concreto.
        try:
            at = datetime.fromisoformat(event["timestamp"]).timestamp()
        except (KeyError, TypeError, ValueError, OSError, OverflowError):
            continue
        items = []
        for key in ("primary", "secondary"):
            window = limits.get(key)
            if not isinstance(window, dict):
                continue
            used, minutes, reset = (_number(window.get(field)) for field in
                                    ("used_percent", "window_minutes", "resets_at"))
            if used is None or used < 0 or not minutes or minutes < 1 or reset is None:
                continue
            items.append(_quota(_window_label(int(minutes)), used, reset, at))
        if items:
            return at, items
    return 0.0, []


def _window_label(minutes: int) -> str:
    if minutes % 1440 == 0:
        return f"{minutes // 1440} d"
    return f"{minutes // 60} h" if minutes % 60 == 0 else f"{minutes} min"


def _quota(label: str, used: float, reset: float, at: float) -> dict:
    return {"label": label, "remaining": round(max(0.0, min(100.0, 100 - used))),
            "reset": int(reset), "at": int(at)}


def _cache_path() -> Path | None:
    base = os.environ.get("LOCALAPPDATA")
    return Path(base) / "RafagaOffice" / "claude_quota.json" if base else None


def _load_claude() -> dict[str, dict]:
    """Caché en memoria, cargada del disco la primera vez. Requiere _lock."""
    global _claude
    if _claude is None:
        _claude = {}
        path = _cache_path()
        try:
            stored = _json_object(path.read_bytes()) if path else {}
        except OSError:
            stored = {}
        for kind, label in CLAUDE_LABELS.items():
            item = stored.get(kind)
            if not isinstance(item, dict):
                continue
            remaining, reset, at = (_number(item.get(key)) for key in ("remaining", "reset", "at"))
            if None not in (remaining, reset, at) and 0 <= remaining <= 100:
                _claude[kind] = _quota(label, 100 - remaining, reset, at)
    return _claude


def _save_claude(cache: dict[str, dict]) -> None:
    """Escritura atómica; si falla, la caché en memoria sigue siendo válida."""
    path = _cache_path()
    if not path:
        return
    temporary = path.with_name(f"{path.name}.{os.getpid()}.tmp")
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        temporary.write_text(json.dumps(cache, ensure_ascii=False), encoding="utf-8")
        os.replace(temporary, path)
    except OSError:
        try:
            temporary.unlink(missing_ok=True)
        except OSError:
            pass


def _json_object(data: bytes | str) -> dict:
    try:
        value = json.loads(data)
    except (ValueError, RecursionError):
        return {}
    return value if isinstance(value, dict) else {}


def _number(value: object) -> float | None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    try:
        number = float(value)
    except OverflowError:
        return None
    return number if math.isfinite(number) else None
