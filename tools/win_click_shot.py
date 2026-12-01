"""Click a screen point in the running Godot Windows build and capture the client area.

Usage: python win_click_shot.py <x> <y> <out.png> [wait_ms] [client_x client_y width height]
    x,y are coordinates relative to the game client area when client rect args are given,
    otherwise treated as absolute screen coordinates.
"""
from __future__ import annotations

import ctypes
import sys
import time

from PIL import ImageGrab

user32 = ctypes.windll.user32


def click(screen_x: int, screen_y: int) -> None:
    user32.SetCursorPos(int(screen_x), int(screen_y))
    time.sleep(0.08)
    user32.mouse_event(0x0002, 0, 0, 0, 0)  # left down
    time.sleep(0.06)
    user32.mouse_event(0x0004, 0, 0, 0, 0)  # left up


def main() -> int:
    x, y = int(sys.argv[1]), int(sys.argv[2])
    out = sys.argv[3]
    wait_ms = int(sys.argv[4]) if len(sys.argv) > 4 else 1500
    bbox = None
    if len(sys.argv) >= 9:
        cx, cy, cw, ch = (int(sys.argv[i]) for i in range(5, 9))
        bbox = (cx, cy, cx + cw, cy + ch)
        sx, sy = cx + x, cy + y
    else:
        sx, sy = x, y
    user32.SetForegroundWindow(ctypes.windll.user32.GetForegroundWindow())
    click(sx, sy)
    time.sleep(wait_ms / 1000.0)
    img = ImageGrab.grab(bbox=bbox)
    img.save(out)
    print(f"CLICK=({sx},{sy}) SHOT={out} SIZE={img.size}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
