"""Generate product-shot style UI icons through the DSH-configured image channel.

Channel (from ~/.dsh/profiles/desktop/cordis.patch.yml):
  provider : hebox-image
  baseURL  : https://ai.hebox.net/v1
  apiKey   : env HEBOX_IMAGE_API_KEY  (stored in ~/.dsh/.credentials.yaml)
  model    : gpt-image-2.5-sunburst

The key is read at runtime and never printed.

Usage:
  python tools/gen_icons.py --probe
  python tools/gen_icons.py --prompt "..." --out deliverables/icons/x.png
"""
import argparse
import base64
import io
import json
import os
import sys
import urllib.error
import urllib.request

BASE = "https://ai.hebox.net/v1"
MODEL = "gpt-image-2.5-sunburst"
CRED = os.path.join(os.path.expanduser("~"), ".dsh", ".credentials.yaml")


def load_key() -> str:
    key = os.environ.get("HEBOX_IMAGE_API_KEY", "").strip()
    if key:
        return key
    if not os.path.exists(CRED):
        raise SystemExit("no HEBOX_IMAGE_API_KEY and no ~/.dsh/.credentials.yaml")
    for line in io.open(CRED, encoding="utf-8"):
        if line.strip().startswith("HEBOX_IMAGE_API_KEY:"):
            return line.split(":", 1)[1].strip().strip('"').strip("'")
    raise SystemExit("HEBOX_IMAGE_API_KEY not found in credentials")


def post(path: str, payload: dict, key: str, timeout: int = 300):
    url = BASE + path
    body = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(url, data=body, method="POST")
    req.add_header("Authorization", "Bearer " + key)
    req.add_header("Content-Type", "application/json")
    req.add_header("Accept", "application/json")
    # 中转站常见要求：显式声明来源，避免被 WAF 拦
    req.add_header("User-Agent", "shift-icon-gen/1.0")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()
    except Exception as e:  # noqa: BLE001
        return -1, str(e).encode()


def probe(key: str) -> int:
    print("== probe /images/generations ==")
    st, raw = post("/images/generations", {
        "model": MODEL, "prompt": "a single white ceramic cup on gray", "n": 1,
        "size": "1024x1024", "response_format": "b64_json",
    }, key)
    print("status:", st, "bytes:", len(raw))
    print("head:", raw[:400].decode("utf-8", "replace"))
    return 0 if st == 200 else 1



def generate_one(key: str, subject: str, style: str, out_dir: str, size: str,
                 key_str: str) -> bool:
    os.makedirs(out_dir, exist_ok=True)
    prompt = style + ". Subject: " + subject + "."
    st, raw = post("/images/generations", {
        "model": MODEL, "prompt": prompt, "n": 1, "size": size,
        "response_format": "b64_json",
    }, key_str)
    print("[%s] status=%s bytes=%d" % (key, st, len(raw)))
    if st != 200:
        print("   ", raw[:300].decode("utf-8", "replace"))
        return False
    doc = json.loads(raw.decode("utf-8"))
    data = doc.get("data") or []
    if not data or not data[0].get("b64_json"):
        print("    no b64_json; keys:", list(doc.keys()))
        return False
    img = base64.b64decode(data[0]["b64_json"])
    path = os.path.join(out_dir, key + ".png")
    with open(path, "wb") as f:
        f.write(img)
    print("    wrote", path, len(img), "bytes")
    return True


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--probe", action="store_true")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--only", default="")
    ap.add_argument("--raw-dir", default="deliverables/icons_raw")
    ap.add_argument("--prompt", default="")
    ap.add_argument("--out", default="")
    ap.add_argument("--size", default="1024x1024")
    a = ap.parse_args()
    key = load_key()
    if a.all:
        man = json.load(io.open(os.path.join("tools", "icon_manifest.json"),
                                encoding="utf-8"))
        style = man.get("_style", "")
        only = {k.strip() for k in a.only.split(",") if k.strip()}
        ok = 0
        fail = 0
        api = key  # 保存 API key：循环变量不能叫 key，否则会把密钥覆盖成图标名
        for icon_key, subject in man.items():
            if icon_key.startswith("_"):
                continue
            if only and icon_key not in only:
                continue
            if generate_one(icon_key, subject, style, a.raw_dir, a.size, api):
                ok += 1
            else:
                fail += 1
        print("batch done: ok=%d fail=%d" % (ok, fail))
        return 0 if fail == 0 else 1
    if a.probe:
        return probe(key)
    if not a.prompt or not a.out:
        print("need --prompt and --out")
        return 2
    st, raw = post("/images/generations", {
        "model": MODEL, "prompt": a.prompt, "n": 1, "size": a.size,
        "response_format": "b64_json",
    }, key)
    print("status:", st, "bytes:", len(raw))
    if st != 200:
        print(raw[:800].decode("utf-8", "replace"))
        return 1
    doc = json.loads(raw.decode("utf-8"))
    data = doc.get("data") or []
    if not data:
        print("no data:", list(doc.keys()))
        return 1
    item = data[0]
    if item.get("b64_json"):
        img = base64.b64decode(item["b64_json"])
    elif item.get("url"):
        with urllib.request.urlopen(item["url"], timeout=120) as r:
            img = r.read()
    else:
        print("unexpected item keys:", list(item.keys()))
        return 1
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "wb") as f:
        f.write(img)
    print("wrote", a.out, len(img), "bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
