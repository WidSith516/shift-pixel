import json
d=json.load(open(r"D:\shift-pixel\.tmp_sources.json",encoding="utf-8"))
for e in d[:3]:
    print("[%s] %s" % (e["speaker"], e["source"]))
    print("   " + e["text"])
    print()
print("--- all pair=supply ---")
for e in d:
    if e["pair"]=="supply":
        print("[%s] %s :: %s" % (e["speaker"], e["source"], e["text"][:30]))
