import json
import pathlib

d = json.loads(pathlib.Path(r"D:\shift-pixel\deliverables\nucleus_fractal\manifest.json").read_text(encoding="utf-8"))
for k, v in d.items():
    print(f"{k:22s} colors={v['colors']:>4d} mean={v['mean']:.3f} bright={v['bright']*100:5.2f}%")