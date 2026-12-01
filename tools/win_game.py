"""DPI-aware helper for the Windows Godot build: activate, click, screenshot, record.

Usage:
  python win_game.py info
  python win_game.py click <x> <y> <out.png> [wait_ms]
  python win_game.py key <name> [wait_ms]
  python win_game.py record <out_dir> <seconds> <fps> [script_json]
  python win_game.py shot <out.png>

Coordinates are client-area pixels. Requires the game window to exist.
"""
from __future__ import annotations

import ctypes
import json
import sys
import time
from pathlib import Path

from PIL import ImageGrab

user32 = ctypes.windll.user32
try:
    ctypes.windll.shcore.SetProcessDpiAwareness(2)
except Exception:
    try:
        user32.SetProcessDPIAware()
    except Exception:
        pass

user32.GetClientRect.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_long * 4)]
user32.ClientToScreen.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_long * 2)]
user32.EnumWindows.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
user32.GetWindowThreadProcessId.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_ulong)]
user32.GetWindowTextW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p, ctypes.c_int]
user32.IsWindowVisible.argtypes = [ctypes.c_void_p]
user32.GetWindowRect.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_long * 4)]
user32.SetWindowPos.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_uint]

PROC_NAME = "ExhaustionLine.exe"
WM_LBUTTONDOWN, WM_LBUTTONUP, WM_MOUSEMOVE = 0x0201, 0x0202, 0x0200
KEYMAP = {"enter": 0x0D, "space": 0x20, "esc": 0x1B, "tab": 0x09,
          "down": 0x28, "up": 0x26, "left": 0x25, "right": 0x27}
WM_KEYDOWN, WM_KEYUP = 0x0100, 0x0101


def find_window() -> int:
    found = []

    @ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
    def cb(hwnd, _):
        if not user32.IsWindowVisible(hwnd):
            return True
        pid = ctypes.c_ulong()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
        try:
            import ctypes.wintypes as wt
            handle = ctypes.windll.kernel32.OpenProcess(0x1000, False, pid.value)
            if not handle:
                return True
            buf = ctypes.create_unicode_buffer(1024)
            size = ctypes.c_ulong(1024)
            ok = ctypes.windll.kernel32.QueryFullProcessImageNameW(handle, 0, buf, ctypes.byref(size))
            ctypes.windll.kernel32.CloseHandle(handle)
            if ok and Path(buf.value).name.lower() == PROC_NAME.lower():
                found.append(hwnd)
        except Exception:
            return True
        return True

    user32.EnumWindows(cb, None)
    if not found:
        raise SystemExit("game window not found")
    return found[0]


def client_rect(hwnd: int) -> tuple[int, int, int, int]:
    r = (ctypes.c_long * 4)()
    user32.GetClientRect(hwnd, r)
    p = (ctypes.c_long * 2)(0, 0)
    user32.ClientToScreen(hwnd, p)
    return p[0], p[1], r[2], r[3]


def activate(hwnd: int) -> None:
    user32.ShowWindow(hwnd, 9)
    user32.BringWindowToTop(hwnd)
    user32.SetForegroundWindow(hwnd)
    time.sleep(0.35)


def post_click(hwnd: int, x: int, y: int) -> None:
    lp = (int(y) << 16) | (int(x) & 0xFFFF)
    user32.PostMessageW(hwnd, WM_MOUSEMOVE, 0, lp)
    time.sleep(0.04)
    user32.PostMessageW(hwnd, WM_LBUTTONDOWN, 1, lp)
    time.sleep(0.07)
    user32.PostMessageW(hwnd, WM_LBUTTONUP, 0, lp)



def resize(hwnd: int, width: int, height: int) -> tuple[int, int]:
    rect = (ctypes.c_long * 4)()
    user32.GetWindowRect(hwnd, rect)
    cx, cy, cw, ch = client_rect(hwnd)
    frame_w = (rect[2] - rect[0]) - cw
    frame_h = (rect[3] - rect[1]) - ch
    user32.SetWindowPos(hwnd, 0, rect[0], rect[1], width + frame_w, height + frame_h, 0x0004)
    time.sleep(0.6)
    return client_rect(hwnd)[2], client_rect(hwnd)[3]

def grab(hwnd: int):
    x, y, w, h = client_rect(hwnd)
    return ImageGrab.grab(bbox=(x, y, x + w, y + h))


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "info"
    hwnd = find_window()
    if cmd == "resize":
        w, h = int(sys.argv[2]), int(sys.argv[3])
        activate(hwnd)
        print("RESIZED_CLIENT", resize(hwnd, w, h))
        return 0
    if cmd == "info":
        print("HWND", hwnd, "CLIENT", client_rect(hwnd))
        img = grab(hwnd)
        print("GRAB", img.size)
        return 0
    if cmd == "shot":
        activate(hwnd)
        grab(hwnd).save(sys.argv[2])
        print("SHOT", sys.argv[2])
        return 0
    if cmd == "click":
        x, y, out = int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
        wait = int(sys.argv[5]) if len(sys.argv) > 5 else 2000
        activate(hwnd)
        post_click(hwnd, x, y)
        time.sleep(wait / 1000.0)
        grab(hwnd).save(out)
        print(f"CLICK ({x},{y}) -> {out} size={grab(hwnd).size}")
        return 0
    if cmd == "key":
        name = sys.argv[2].lower()
        wait = int(sys.argv[3]) if len(sys.argv) > 3 else 1200
        vk = KEYMAP[name]
        activate(hwnd)
        user32.PostMessageW(hwnd, WM_KEYDOWN, vk, 0)
        time.sleep(0.05)
        user32.PostMessageW(hwnd, WM_KEYUP, vk, 0)
        time.sleep(wait / 1000.0)
        print("KEY", name)
        return 0
    if cmd == "record":
        out_dir = Path(sys.argv[2])
        seconds = float(sys.argv[3])
        fps = float(sys.argv[4])
        script = json.loads(Path(sys.argv[5]).read_text(encoding="utf-8-sig")) if len(sys.argv) > 5 else []
        out_dir.mkdir(parents=True, exist_ok=True)
        activate(hwnd)
        events = sorted(script, key=lambda e: e.get("t", 0.0))
        start = time.time()
        frames = 0
        next_frame = 0.0
        ei = 0
        while True:
            now = time.time() - start
            if now >= seconds:
                break
            while ei < len(events) and events[ei].get("t", 0.0) <= now:
                ev = events[ei]
                if ev.get("type") == "click":
                    post_click(hwnd, int(ev["x"]), int(ev["y"]))
                elif ev.get("type") == "key":
                    vk = KEYMAP[str(ev["name"]).lower()]
                    user32.PostMessageW(hwnd, WM_KEYDOWN, vk, 0)
                    time.sleep(0.05)
                    user32.PostMessageW(hwnd, WM_KEYUP, vk, 0)
                ei += 1
            if now >= next_frame:
                img = grab(hwnd)
                img.save(out_dir / f"f{frames:05d}.jpg", quality=88)
                frames += 1
                next_frame += 1.0 / fps
            time.sleep(0.004)
        print(f"RECORDED frames={frames} seconds={seconds} fps={fps} dir={out_dir}")
        return 0
    raise SystemExit(f"unknown command {cmd}")


if __name__ == "__main__":
    raise SystemExit(main())
