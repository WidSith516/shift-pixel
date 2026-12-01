import os, urllib.request, sys
BASE = "https://hf-mirror.com/KSKOOO/HakuChat-0.5B-CoT/resolve/main/"
OUT = r"deliverables/models_chat"
files = [
    ("HakuChat-0.5B-CoT-Q4_K_M.gguf", 320*1024*1024),
    ("tokenizer.json", 1),
    ("chat_template.jinja", 1),
    ("config.json", 1),
]
for name, expect in files:
    dst = os.path.join(OUT, name)
    if os.path.exists(dst) and os.path.getsize(dst) > 1024:
        print("skip", name, os.path.getsize(dst)); continue
    req = urllib.request.Request(BASE + name, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=120) as r, open(dst, "wb") as f:
        total = int(r.headers.get("Content-Length") or 0)
        got = 0
        while True:
            chunk = r.read(1 << 20)
            if not chunk: break
            f.write(chunk); got += len(chunk)
            if got % (32 << 20) < (1 << 20):
                print("  %s %.0f/%.0f MB" % (name, got/1048576, total/1048576), flush=True)
    print("done", name, os.path.getsize(dst))
