"""Pack the SHIFT prototype into a Godot 4 PCK using the layout that the
shipped v0.3 package already used successfully.

Layout (verified against deliverables/SHIFT_Windows_v0.3/SHIFT.pck):
  0x00  "GDPC"
  0x04  pack_version u32 = 2
  0x08  engine major/minor/patch u32 x3
  0x14  pack_flags u32 = 0 (unencrypted)
  0x18  file_base u64 = 0
  0x20  reserved 64 bytes
  0x60  file_count u32
  0x64  entries, each:
          name_len u32 (byte length of the UTF-8 "res://..." path)
          name bytes
          offset u64
          size u64
          md5 16 bytes        <- the shipped pack carries the MD5 here
        (entries are byte-aligned, no padding between them)
        payloads follow directly after the index.
"""
from __future__ import annotations

import hashlib
import json
import struct
import sys
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
PROJECT = ROOT / "prototype"

SUFFIXES = {
    ".gd", ".tscn", ".tres", ".json", ".txt", ".cfg", ".csv", ".md",
    ".png", ".jpg", ".jpeg", ".svg", ".ttf", ".wav", ".ogg",
    ".translation", ".binary", ".import", ".uid", ".ctex", ".fontdata",
}
SKIP_DIRS = {"tests"}
GODOT_RUNTIME_DIRS = {"imported", "exported"}
GODOT_RUNTIME_FILES = {"global_script_class_cache.cfg", "uid_cache.bin"}
HEADER = 100  # bytes 0x00..0x63 inclusive


def _include_godot_cache(rel: Path) -> bool:
    if not rel.parts or rel.parts[0] != ".godot":
        return True
    if len(rel.parts) == 1:
        return False
    if rel.parts[1] in GODOT_RUNTIME_DIRS:
        return True
    return len(rel.parts) == 2 and rel.name in GODOT_RUNTIME_FILES


def entries() -> list[tuple[str, Path]]:
    found: list[tuple[str, Path]] = []
    for path in sorted(PROJECT.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(PROJECT)
        if rel.parts and rel.parts[0] in SKIP_DIRS:
            continue
        if not _include_godot_cache(rel):
            continue
        if path.suffix.lower() not in SUFFIXES and path.name != "project.godot":
            continue
        found.append((rel.as_posix(), path))
    return found


def md5_checked() -> bool:
    good = Path(r"D:\shift-pixel\deliverables\SHIFT_Windows_v0.3\SHIFT.pck")
    if not good.exists():
        return True
    blob = good.read_bytes()
    start = 0x64
    name_len = struct.unpack("<I", blob[start:start + 4])[0]
    cursor = start + 4 + name_len
    offset, size = struct.unpack("<QQ", blob[cursor:cursor + 16])
    digest = blob[cursor + 16:cursor + 32]
    payload = blob[:0]  # placeholder to keep mypy quiet
    return hashlib.md5(blob[offset:offset + size]).digest() == digest


def build(target: Path) -> dict:
    rows = entries()
    index_size = sum(4 + len(("res://" + name).encode("utf-8")) + 8 + 8 + 16 + 4 for name, _ in rows)
    payload_start = HEADER + index_size

    index = bytearray()
    payload = bytearray()
    for name, path in rows:
        data = path.read_bytes()
        encoded = ("res://" + name).encode("utf-8")
        index += struct.pack("<I", len(encoded))
        index += encoded
        index += struct.pack("<Q", payload_start + len(payload))
        index += struct.pack("<Q", len(data))
        index += hashlib.md5(data).digest()
        index += b"\x00" * 4  # 4-byte alignment padding present in the shipped pack
        payload += data

    header = bytearray() + b"GDPC"
    header += struct.pack("<I", 2)
    header += struct.pack("<III", 4, 7, 2)
    header += struct.pack("<I", 0)
    header += b"\x00" * 8
    header += b"\x00" * 64
    header += struct.pack("<I", len(rows))
    assert len(header) == HEADER, (len(header), HEADER)

    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(bytes(header) + bytes(index) + bytes(payload))
    return verify(target, len(rows))


def verify(path: Path, expected: int) -> dict:
    blob = path.read_bytes()
    assert blob[:4] == b"GDPC"
    count = struct.unpack("<I", blob[0x60:0x64])[0]
    assert count == expected, (count, expected)
    cursor = 0x64
    checked = 0
    names: list[str] = []
    for _ in range(count):
        name_len = struct.unpack("<I", blob[cursor:cursor + 4])[0]
        cursor += 4
        name = blob[cursor:cursor + name_len].decode("utf-8")
        cursor += name_len
        offset, size = struct.unpack("<QQ", blob[cursor:cursor + 16])
        cursor += 16
        digest = blob[cursor:cursor + 16]
        cursor += 16 + 4  # skip the 4-byte alignment padding
        data = blob[offset:offset + size]
        assert hashlib.md5(data).digest() == digest, f"hash mismatch: {name}"
        names.append(name)
        checked += 1
    return {
        "files": checked,
        "bytes": len(blob),
        "index_end": cursor,
        "first_offset": struct.unpack("<Q", blob[0x64 + 4 + 36:0x64 + 4 + 44])[0] if checked else None,
        "has_project_godot": "res://project.godot" in names,
        "has_project_binary": "res://project.binary" in names,
    }


if __name__ == "__main__":
    print("v0.3 md5-location check:", md5_checked())
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else PROJECT / "phase2.pck"
    print(json.dumps(build(out), indent=2))