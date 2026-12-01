import json,io,sys
sys.stdout=io.TextIOWrapper(sys.stdout.buffer,encoding="utf-8",errors="replace")
d=json.load(open(r"D:\shift-pixel\prototype\data\residents.json",encoding="utf-8"))
print("n:",len(d))
print(json.dumps(d[0],ensure_ascii=False,indent=1))
