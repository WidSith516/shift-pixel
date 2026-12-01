import os, urllib.request
BASE = "https://hf-mirror.com/KSKOOO/HakuChat-0.5B-CoT/resolve/main/"
OUT = r"deliverables/models_chat"
name = "HakuChat-0.5B-CoT-Q8_0.gguf"
dst = os.path.join(OUT, name)
if os.path.exists(dst) and os.path.getsize(dst) > 10_000_000:
    print("already", os.path.getsize(dst)); raise SystemExit
req = urllib.request.Request(BASE + name, headers={"User-Agent": "Mozilla/5.0"})
with urllib.request.urlopen(req, timeout=300) as r, open(dst, "wb") as f:
    total = int(r.headers.get("Content-Length") or 0)
    got = 0
    while True:
        c = r.read(1 << 20)
        if not c: break
        f.write(c); got += len(c)
        if got % (64 << 20) < (1 << 20):
            print("  %.0f/%.0f MB" % (got/1048576, total/1048576), flush=True)
print("done", os.path.getsize(dst))
