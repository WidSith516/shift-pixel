import json
d=json.load(open(r"D:\shift-pixel\.tmp_sources.json",encoding="utf-8"))
supply=[e for e in d if e["pair"]=="supply"]
checks={
  "three_sources": len(supply)>=3,
  "has_institution": any(e["speaker"]=="institution" for e in supply),
  "has_resident": any(e["speaker"]=="resident" for e in supply),
  "has_observer": any(e["speaker"]=="observer" for e in supply),
  "inst_says_quota": any("配额" in e["text"] or "登记" in e["text"] for e in supply if e["speaker"]=="institution"),
  "resident_first_person": any("我" in e["text"] for e in supply if e["speaker"]=="resident"),
  "texts_differ": len({e["text"] for e in supply})==len(supply),
}
for k,v in checks.items():
    print(f'{k:26s} {"PASS" if v else "FAIL"}')
print()
for e in supply:
    print(e["speaker"].ljust(12), e["source"])
    print("   ", e["text"][:50])
