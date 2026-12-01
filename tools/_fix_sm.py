from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\social_memory.gd")
src = p.read_text(encoding="utf-8")
src = src.replace('		var h := abs((pid + str(act.get("tick", 0)) + str(act.get("id", ""))).hash()) % 100','		var h: int = abs((pid + str(act.get("tick", 0)) + str(act.get("id", ""))).hash()) % 100')
src = src.replace('		var avg_acc := 0.0','		var avg_acc: float = 0.0')
src = src.replace('		var positive := pick in ["give_object", "over_help", "apologize", "work_fast"]','		var positive: bool = pick in ["give_object", "over_help", "apologize", "work_fast"]')
p.write_text(src, encoding="utf-8")
print("fixed")
