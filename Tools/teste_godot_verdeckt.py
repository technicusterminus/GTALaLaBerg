"""Godot unter Windows auf einem eigenen Desktop rendern, ohne den Eingabedesktop zu wechseln.

Aufruf: python Tools/teste_godot_verdeckt.py GODOT.exe --path Godot [Godot-Argumente]
Für reine Funktionstests genügt Godots Schalter --headless.
"""
import ctypes
from ctypes import wintypes as wt
import os
from pathlib import Path
import subprocess
import sys
import uuid


class StartInfo(ctypes.Structure):
    _fields_ = [
        ("cb", wt.DWORD), ("reserved", wt.LPWSTR), ("desktop", wt.LPWSTR), ("title", wt.LPWSTR),
        ("x", wt.DWORD), ("y", wt.DWORD), ("width", wt.DWORD), ("height", wt.DWORD),
        ("columns", wt.DWORD), ("rows", wt.DWORD), ("fill", wt.DWORD), ("flags", wt.DWORD),
        ("show", wt.WORD), ("reserved_size", wt.WORD), ("reserved_data", wt.LPVOID),
        ("stdin", wt.HANDLE), ("stdout", wt.HANDLE), ("stderr", wt.HANDLE),
    ]


class ProcessInfo(ctypes.Structure):
    _fields_ = [("process", wt.HANDLE), ("thread", wt.HANDLE), ("pid", wt.DWORD), ("tid", wt.DWORD)]


def api(lib, name, result, *arguments):
    fn = getattr(lib, name)
    fn.restype = result
    fn.argtypes = list(arguments)
    return fn


def main():
    if os.name != "nt" or len(sys.argv) < 2:
        raise SystemExit(__doc__)
    exe = Path(sys.argv[1]).resolve(strict=True)
    # Der Konsolenstarter erzeugt einen weiteren Prozess. Für einen eindeutigen
    # Fensternachweis starten wir dessen gleichnamige GUI-Ausgabe direkt.
    if exe.name.endswith("_console.exe"):
        exe = exe.with_name(exe.name.removesuffix("_console.exe") + ".exe").resolve(strict=True)
    args = sys.argv[2:]
    # Ein zweiter Windows-Desktop isoliert die Maus, aber nicht die Lautsprecher.
    if "--audio-driver" not in args[:args.index("--") if "--" in args else len(args)]:
        args = ["--audio-driver", "Dummy", *args]
    if "--" not in args:
        args.append("--")
    args.extend(["--kein-mausfang", "--testkonto"])
    # Nur auf ausdrücklichen Wunsch sichtbar. Testkonto, stumme Ausgabe
    # und freier Mauszeiger bleiben auch bei der Vorführung erhalten.
    if "--sichtbar" in args[:args.index("--")]:
        args.remove("--sichtbar")
        info = subprocess.STARTUPINFO()
        info.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        info.wShowWindow = 4  # SW_SHOWNOACTIVATE
        # Modern Standby verfälscht die Bildzeiten auch bei laufendem Renderer.
        # Nur auf ausdrücklichen Wunsch und nur für die Dauer des sichtbaren Tests.
        wach = "--leistungstest" in args[args.index("--") + 1:]
        if wach:
            zustand = api(ctypes.WinDLL("kernel32", use_last_error=True),
                          "SetThreadExecutionState", wt.DWORD, wt.DWORD)
            dauerhaft, system, anzeige = 0x80000000, 1, 2
            vorher = zustand(dauerhaft | system | anzeige)
            if not vorher:
                raise ctypes.WinError(ctypes.get_last_error())
        try:
            return subprocess.run([str(exe), *args], startupinfo=info).returncode
        finally:
            if wach:
                zustand(vorher)
    user = ctypes.WinDLL("user32", use_last_error=True)
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    create_desktop = api(user, "CreateDesktopW", wt.HANDLE, wt.LPCWSTR, wt.LPCWSTR, wt.LPVOID,
                         wt.DWORD, wt.DWORD, wt.LPVOID)
    close_desktop = api(user, "CloseDesktop", wt.BOOL, wt.HANDLE)
    callback_type = ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
    windows = api(user, "EnumDesktopWindows", wt.BOOL, wt.HANDLE, callback_type, wt.LPARAM)
    window_pid = api(user, "GetWindowThreadProcessId", wt.DWORD, wt.HWND, ctypes.POINTER(wt.DWORD))
    visible = api(user, "IsWindowVisible", wt.BOOL, wt.HWND)
    launch = api(kernel, "CreateProcessW", wt.BOOL, wt.LPCWSTR, wt.LPWSTR, wt.LPVOID, wt.LPVOID,
                 wt.BOOL, wt.DWORD, wt.LPVOID, wt.LPCWSTR, ctypes.POINTER(StartInfo), ctypes.POINTER(ProcessInfo))
    wait = api(kernel, "WaitForSingleObject", wt.DWORD, wt.HANDLE, wt.DWORD)
    exit_code = api(kernel, "GetExitCodeProcess", wt.BOOL, wt.HANDLE, ctypes.POINTER(wt.DWORD))
    close = api(kernel, "CloseHandle", wt.BOOL, wt.HANDLE)
    stop = api(kernel, "TerminateProcess", wt.BOOL, wt.HANDLE, wt.UINT)
    name = "LaLaBergTest_" + uuid.uuid4().hex
    desk = create_desktop(name, None, None, 0, 0x01FF, None)
    if not desk:
        raise ctypes.WinError(ctypes.get_last_error())
    proc = ProcessInfo()
    try:
        info = StartInfo()
        info.cb = ctypes.sizeof(info)
        info.desktop = name
        command = ctypes.create_unicode_buffer(subprocess.list2cmdline([str(exe), *args]))
        if not launch(str(exe), command, None, None, False, 0x08000000, None, None,
                      ctypes.byref(info), ctypes.byref(proc)):
            raise ctypes.WinError(ctypes.get_last_error())
        found = False

        @callback_type
        def check(hwnd, _):
            nonlocal found
            pid = wt.DWORD()
            window_pid(hwnd, ctypes.byref(pid))
            if pid.value == proc.pid and visible(hwnd):
                found = True
            return True

        while True:
            if not found:
                windows(desk, check, 0)
                if found:
                    print("Godot-Fenster auf separatem Testdesktop bestätigt.", flush=True)
            status = wait(proc.process, 250)
            if status == 0:
                break
            if status != 258:
                raise ctypes.WinError(ctypes.get_last_error())
        code = wt.DWORD()
        if not exit_code(proc.process, ctypes.byref(code)):
            raise ctypes.WinError(ctypes.get_last_error())
        return code.value
    finally:
        if proc.process:
            if wait(proc.process, 0) == 258:
                stop(proc.process, 1)
                wait(proc.process, 5000)
            close(proc.thread)
            close(proc.process)
        close_desktop(desk)


if __name__ == "__main__":
    raise SystemExit(main())
