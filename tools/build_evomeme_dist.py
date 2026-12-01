from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "prototype"
DEFAULT_GODOT = Path(tempfile.gettempdir()) / "godot-4.7.2-standard" / "unpacked" / "Godot_v4.7.2-stable_win64.exe"
OUTPUT = ROOT / "dist"
MAX_FILE_BYTES = 32 * 1024 * 1024

FETCH_ADAPTER = r'''<script>
(() => {
  const nativeFetch = window.fetch.bind(window);
  const compressed = new Set(["index.wasm", "index.pck"]);
  window.fetch = async (input, init) => {
    const inputUrl = input instanceof Request ? input.url : String(input);
    let parsed;
    try { parsed = new URL(inputUrl, document.baseURI); } catch (_) { return nativeFetch(input, init); }
    const name = parsed.pathname.split("/").pop();
    if (!compressed.has(name)) return nativeFetch(input, init);
    const compressedUrl = new URL(name + ".payload", parsed);
    compressedUrl.search = parsed.search;
    const request = input instanceof Request ? new Request(compressedUrl, input) : compressedUrl;
    const response = await nativeFetch(request, init);
    if (!response.ok) return response;
    const headers = new Headers(response.headers);
    headers.delete("content-encoding");
    headers.delete("content-length");
    headers.set("content-type", name.endsWith(".wasm") ? "application/wasm" : "application/octet-stream");
    const body = response.body.pipeThrough(new DecompressionStream("gzip"));
    return new Response(body, { status: response.status, statusText: response.statusText, headers });
  };
})();
</script>'''


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def build(godot: Path, output: Path) -> dict:
    if not godot.is_file():
        raise SystemExit(f"Godot standard editor not found: {godot}")
    if output.exists() and any(output.iterdir()):
        raise SystemExit(f"Output directory is not empty; preserving existing files: {output}")
    output.mkdir(parents=True, exist_ok=True)
    log_dir = ROOT / "deliverables" / "log_phase2"
    log_dir.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="shift-evomeme-web-") as temp_name:
        temp = Path(temp_name)
        exported_html = temp / "index.html"
        env = os.environ.copy()
        env["TEMP"] = str(temp)
        env["TMP"] = str(temp)
        args = [
            str(godot), "--headless", "--path", str(PROJECT),
            "--export-release", "Web", str(exported_html),
        ]
        result = subprocess.run(
            args, cwd=PROJECT, env=env, capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=900,
        )
        log_path = log_dir / "evomeme_web_export.log"
        log_path.write_text(result.stdout + "\n--- STDERR ---\n" + result.stderr, encoding="utf-8")
        if result.returncode != 0:
            raise SystemExit(f"Godot Web export failed with {result.returncode}; see {log_path}")
        if not exported_html.is_file():
            raise SystemExit(f"Godot reported success but did not create {exported_html}")

        html = exported_html.read_text(encoding="utf-8")
        config_match = re.search(r"const GODOT_CONFIG = (\{.*?\});", html)
        if not config_match:
            raise SystemExit("Exported HTML has no GODOT_CONFIG object")
        godot_config = json.loads(config_match.group(1))
        godot_config["args"] = ["--locale-zh"]
        html = html[:config_match.start(1)] + json.dumps(godot_config, ensure_ascii=False) + html[config_match.end(1):]
        script_match = re.search(r'<script\s+src=["\']([^"\']+\.js)["\']\s*></script>', html)
        if not script_match:
            raise SystemExit("Exported HTML has no JavaScript loader tag")
        loader_path = script_match.group(1)
        if "://" in loader_path or loader_path.startswith("/"):
            raise SystemExit("Exported HTML loader must use a relative path")
        if "new DecompressionStream" in html:
            raise SystemExit("The Web decompression adapter is already present")
        html = html[:script_match.start()] + FETCH_ADAPTER + "\n" + html[script_match.start():]

        required = ["index.wasm", "index.pck", loader_path]
        for name in required:
            if not (temp / name).is_file():
                raise SystemExit(f"Godot export is missing required runtime file: {name}")

        for path in sorted(temp.iterdir()):
            if not path.is_file() or path.name in {"index.wasm", "index.pck"}:
                continue
            if path.suffix.lower() not in {".html", ".js", ".png", ".json", ".ico"}:
                continue
            shutil.copy2(path, output / path.name)
        (output / "index.html").write_text(html, encoding="utf-8")

        compressed_info = {}
        for name in ("index.wasm", "index.pck"):
            source = temp / name
            raw = source.read_bytes()
            packed = gzip.compress(raw, compresslevel=9, mtime=0)
            target = output / (name + ".payload")
            target.write_bytes(packed)
            compressed_info[name] = {
                "uncompressed_bytes": len(raw),
                "gzip_bytes": len(packed),
                "sha256_uncompressed": sha256(raw),
                "sha256_gzip": sha256(packed),
                "upload_limit_bytes": MAX_FILE_BYTES,
            }

    oversized = [
        {"name": p.relative_to(output).as_posix(), "bytes": p.stat().st_size}
        for p in output.rglob("*") if p.is_file() and p.stat().st_size > MAX_FILE_BYTES
    ]
    if oversized:
        raise SystemExit("EvoMeme per-file limit exceeded: " + json.dumps(oversized))
    if not (output / "index.html").is_file():
        raise SystemExit("dist/index.html is required for EvoMeme preview")

    manifest = {
        "name": "Exhaustion Line Web build",
        "engine": "Godot 4.7.2 stable standard (non-Mono)",
        "entry": "index.html",
        "web_ui_locale": "zh_CN (language switch enabled)",
        "ai_runtime": "rules and templates only; no local models or sidecars",
        "compression": "gzip payloads decoded in the relative-path browser loader",
        "built_at_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "single_file_upload_limit_bytes": MAX_FILE_BYTES,
        "runtime_files": compressed_info,
        "files": [],
    }
    for path in sorted(output.rglob("*")):
        if path.is_file():
            data = path.read_bytes()
            manifest["files"].append({
                "name": path.relative_to(output).as_posix(),
                "bytes": len(data),
                "sha256": sha256(data),
            })
    (output / "web_build_manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description="Export and gzip a Godot build for EvoMeme.")
    parser.add_argument("--godot", type=Path, default=Path(os.environ.get("GODOT_WEB_EXPORTER", DEFAULT_GODOT)))
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    print(json.dumps(build(args.godot.resolve(), args.output.resolve()), ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
