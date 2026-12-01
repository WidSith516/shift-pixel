import base64, json, os, sys, time
import requests

D = r"D:\shift-pixel\deliverables\screenshots_v0.4\godot"
KEY = os.environ.get("HEBOX_IMAGE_API_KEY", "")
URL = "https://ai.hebox.net/v1/chat/completions"
OUT = r"D:\shift-pixel\tools\qa_vision_out"
os.makedirs(OUT, exist_ok=True)


def ask(model, image_path, prompt, max_tokens=1200):
    b = base64.b64encode(open(image_path, "rb").read()).decode()
    body = {
        "model": model,
        "messages": [{
            "role": "user",
            "content": [
                {"type": "text", "text": prompt},
                {"type": "image_url", "image_url": {"url": "data:image/png;base64," + b}},
            ],
        }],
        "max_tokens": max_tokens,
    }
    if not KEY:
        raise RuntimeError("Set HEBOX_IMAGE_API_KEY in the process environment before running visual QA.")
    t0 = time.time()
    r = requests.post(URL, json=body, headers={"Authorization": "Bearer " + KEY}, timeout=300)
    r.encoding = "utf-8"
    if not r.ok:
        return {"status": r.status_code, "error": r.text[:500], "seconds": round(time.time() - t0, 1)}
    data = r.json()
    return {
        "status": 200,
        "seconds": round(time.time() - t0, 1),
        "content": data["choices"][0]["message"]["content"],
    }


def save(name, obj):
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=2)
    print("wrote", name)


RUBRIC = """You are performing strict visual QA on ONE screenshot from a Godot graybox preview of a two-floor building (SHIFT room-graph v2). Report only what is visually present. Do not be generous.

Return valid JSON only (no markdown fences) with this exact shape:
{
 "building_volume": {"verdict":"PASS|PARTIAL|FAIL","evidence":"..."},
 "rooms_distinct": {"verdict":"...","evidence":"..."},
 "doors_visible": {"verdict":"...","evidence":"..."},
 "furniture_visible": {"verdict":"...","evidence":"..."},
 "route_overlay": {"verdict":"...","evidence":"..."},
 "privacy_marks": {"verdict":"...","evidence":"..."},
 "labels_legible": {"verdict":"...","evidence":"..."},
 "ui_legible": {"verdict":"...","evidence":"..."},
 "framing": {"verdict":"...","evidence":"..."},
 "summary": "2-4 sentence factual summary of what is actually visible",
 "defects": ["concrete visible defect 1", "..."]
}

Definitions:
- building_volume: PASS if a coherent 3D building volume of the intended two floors is visible; PARTIAL if some 3D volume but floors stacked/occluded/partial; FAIL if flat/blank/no building.
- rooms_distinct: PASS if individual rooms are clearly separable by walls; PARTIAL if some but ambiguous; FAIL if not.
- doors_visible: PASS if door openings are clearly distinguishable (gaps + door markers); PARTIAL if only subtle gaps; FAIL if none.
- furniture_visible: PASS if furniture/obstacle blocks are clearly visible in rooms; PARTIAL if sparse/ambiguous; FAIL if none.
- route_overlay: PASS if thin route/navigation lines are clearly visible on floors; PARTIAL if faint/partly visible; FAIL if no route lines visible.
- privacy_marks: PASS if privacy/permission markers (badges, distinct marks) are clearly visible and distinguishable; PARTIAL if only room color coding / unclear; FAIL if none visible.
- labels_legible: PASS if room/floor labels are readable at this resolution; PARTIAL if text present but barely readable; FAIL if unreadable.
- ui_legible: PASS if the control bar (seed, floor selector, route/privacy toggles) is visible and readable; PARTIAL if visible but some clipped/tiny; FAIL if absent/illegible.
- framing: PASS if building fully in frame and well composed; PARTIAL if cropped/loose but usable; FAIL if badly cropped/off-center/blank.

Also state explicitly in evidence whether the scene appears to be floor 1, floor 2, or a two-floor cutaway, and whether this image differs from the others (if you can tell)."""

for f in ["graybox_floor1.png", "graybox_floor2.png", "graybox_cutaway.png", "graybox_privacy.png"]:
    p = os.path.join(D, f)
    res = ask("gpt-6", p, RUBRIC, 1400)
    res["image"] = f
    save("rubric_gpt6_" + f + ".json", res)
    print("=" * 30, f, res.get("status"), res.get("seconds"))
    if "content" in res:
        print(res["content"])
    else:
        print(res.get("error"))
