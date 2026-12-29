"""Run a Godot capture test on an inactive Windows desktop. Never switch desktops."""
import ctypes as ct
from ctypes import wintypes as w
from pathlib import Path
import os
import subprocess
import sys
import uuid


class Startup(ct.Structure):
    _fields_ = [("cb", w.DWORD), ("reserved", w.LPWSTR), ("desktop", w.LPWSTR),
                ("title", w.LPWSTR), ("geometry", w.DWORD * 8), ("show", w.WORD),
                ("reserved_size", w.WORD), ("reserved_data", w.LPVOID),
                ("std", w.HANDLE * 3)]


class Process(ct.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE),
                ("pid", w.DWORD), ("tid", w.DWORD)]


def main():
    if os.name != "nt":
        raise SystemExit("Windows only")
    user = ct.WinDLL("user32", use_last_error=True)
    kernel = ct.WinDLL("kernel32", use_last_error=True)
    user.CreateDesktopW.restype = w.HANDLE
    name = "Rafaga_" + uuid.uuid4().hex
    info = Startup(cb=ct.sizeof(Startup), desktop=name)
    child = Process()
    root = Path(__file__).resolve().parents[2]
    script = Path(sys.argv[1]).name
    if not script.endswith("_test.gd") or not (root / "tests" / script).is_file():
        raise SystemExit("Specify a capture test in tests/")
    log = root / "build" / (script + ".log")
    exe = str(Path(os.environ["GODOT"]).resolve(strict=True))
    args = [exe, "--audio-driver", "Dummy", "--resolution", "1280x720",
            "--log-file", str(log), "--script", "tests/" + script, "--", "--captures"]
    handle = user.CreateDesktopW(name, None, None, 0, 0x01ff, None)
    if not handle:
        raise ct.WinError(ct.get_last_error())
    try:
        # STARTUPINFO.lpDesktop binds the first window before it is created.
        if not kernel.CreateProcessW(exe, ct.create_unicode_buffer(subprocess.list2cmdline(args)),
                                     None, None, False, subprocess.CREATE_NO_WINDOW,
                                     None, str(root), ct.byref(info), ct.byref(child)):
            raise ct.WinError(ct.get_last_error())
        proc = w.HANDLE(child.process)
        if kernel.WaitForSingleObject(proc, 120000) != 0:
            kernel.TerminateProcess(proc, 1)
            raise TimeoutError(script)
        code = w.DWORD()
        if not kernel.GetExitCodeProcess(proc, ct.byref(code)):
            raise ct.WinError(ct.get_last_error())
        print(log.read_text(encoding="utf-8", errors="replace")[-2000:])
        return code.value
    finally:
        if child.thread:
            kernel.CloseHandle(w.HANDLE(child.thread))
            kernel.CloseHandle(w.HANDLE(child.process))
        user.CloseDesktop(w.HANDLE(handle))


if __name__ == "__main__":
    sys.exit(main())
