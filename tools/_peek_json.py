import json
d=json.load(open(r"D:\shift-pixel\prototype\data\residents.json",encoding="utf-8"))
print("type:",type(d).__name__,"n:",len(d))
print(json.dumps(d[0],ensure_ascii=False,indent=1)[:900])
