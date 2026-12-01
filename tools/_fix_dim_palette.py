import json
import pathlib

# reference_palette.json 里 memory 与 impulse 落到同一色相（300°），
# 因为参考图整体接近黑白，可选彩色太少。四个维度如果同色相，
# "区分色相"这条就白做了。这里改成按 90° 对称铺开，并保留参考图提取到的
# 饱和度/明度气质（低饱和、偏暗）。
p = pathlib.Path(r"D:\shift-pixel\prototype\data\reference_palette.json")
d = json.loads(p.read_text(encoding="utf-8"))

# 从参考图主色里取一个"气质基准"：低饱和、中低明度
images = d.get("images", [])
shares = []
for im in images:
    for c in im.get("colors", []):
        shares.append(c)
avg_s = sum(c["s"] for c in shares) / max(1, len(shares))
avg_l = sum(c["l"] for c in shares) / max(1, len(shares))
d["temperament"] = {"avg_saturation": round(avg_s, 3), "avg_lightness": round(avg_l, 3),
                    "note": "参考图整体偏暗且低饱和；维度色沿用这个气质，只把色相拉开保证可分辨。"}

# 四维度色相：记忆(暖褐) 防御(青) 冲动(玫红) 关系(苔绿)，两两 ≥ 60°
import colorsys

def mk(h_deg: float, s: float, l: float) -> dict:
    r, g, b = colorsys.hls_to_rgb(h_deg / 360.0, l, s)
    return {"hex": f"#{int(r*255):02x}{int(g*255):02x}{int(b*255):02x}", "hue": h_deg,
            "s": round(s, 3), "l": round(l, 3)}

s_base = max(0.34, min(0.62, avg_s + 0.10))
dims = {
    "memory":   {"hue_family": mk(32.0, s_base, 0.40), "label": "记忆"},
    "defense":  {"hue_family": mk(196.0, s_base, 0.40), "label": "防御"},
    "impulse":  {"hue_family": mk(330.0, s_base, 0.42), "label": "冲动"},
    "relation": {"hue_family": mk(116.0, s_base, 0.38), "label": "关系"},
}
# 最小色相间距校验
hues = sorted(v["hue_family"]["hue"] for v in dims.values())
gaps = [hues[i + 1] - hues[i] for i in range(len(hues) - 1)] + [360 - hues[-1] + hues[0]]
d["dimensions"] = dims
d["min_hue_gap"] = round(min(gaps), 1)
p.write_text(json.dumps(d, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print("dimension hues:", {k: v["hue_family"]["hex"] for k, v in dims.items()})
print("min hue gap:", d["min_hue_gap"], "temperament:", d["temperament"])