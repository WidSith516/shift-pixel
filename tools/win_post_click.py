"""Post a synthetic left click directly to the Godot window client area (focus-independent)
and capture the client bitmap afterwards.

Usage: python win_post_click.py <hwnd> <client_x> <client_y> <out.png> [wait_ms] [bbox_x bbox_y w h]
"""
from __future__ import annotations

import ctypes
import sys
import time

from PIL import ImageGrab

user32 = ctypes.windll.user32

WM_MOUSEMOVE = 0x0200
WM_LBUTTONDOWN = 0x0201
WM_LBUTTONUP = 0x0202


def lparam(x: int, y: int) -> int:
    return (int(y) << 16) | (int(x) & 0xFFFF)


def main() -> int:
    hwnd = int(sys.argv[1])
    cx, cy = int(sys.argv[2]), int(sys.argv[3])
    out = sys.argv[4]
    wait_ms = int(sys.argv[5]) if len(sys.argv) > 5 else 1500
    bbox = None
    if len(sys.argv) >= 10:
        bx, by, bw, bh = (int(sys.argv[i]) for i in range(6, 10))
        bbox = (bx, by, bx + bw, by + bh)

    user32.ShowWindow(hwnd, 9)  # SW_RESTORE
    user32.BringWindowToTop(hwnd)
    user32.SetForegroundWindow(hwnd)
    time.sleep(0.2)
    user32.PostMessageW(hwnd, WM_MOUSEMOVE, 0, lparam(cx, cy))
    time.sleep(0.05)
    user32.PostMessageW(hwnd, WM_LBUTTONDOWN, 1, lparam(cx, cy))
    time.sleep(0.06)
    user32.PostMessageW(hwnd, WM_LBUTTONUP, 0, lparam(cx, cy))
    time.sleep(wait_ms / 1000.0)
    img = ImageGrab.grab(bbox=bbox)
    img.save(out)
    fg = user32.GetForegroundWindow()
    print(f"POST_CLICK hwnd={hwnd} client=({cx},{cy}) fg={fg} shot={out} size={img.size}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
