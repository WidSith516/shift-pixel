"""Build one self-contained HTML page for hand-over to a new designer.

Everything is inlined - images as base64, styles in a <style> block - because the
page is pushed to git on its own and must open from a bare file:// with nothing
beside it.

Assembly uses plain token replacement (@@NAME@@), not %-formatting: the template
contains CSS percentages and Chinese punctuation that make %-formatting brittle.

Every number is read from the real data files, so the page cannot drift from the
repo.
"""
import base64
import csv
import io
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "deliverables", "SHIFT_design_guide.html")
SHOTS = os.path.join(ROOT, "deliverables", "screenshots_v0.4")
DELIV = os.path.join(ROOT, "deliverables")


def img(path, max_w=1100):
    if not os.path.exists(path):
        print("  ! missing image:", path)
        return ""
    im = Image.open(path).convert("RGB")
    if im.width > max_w:
        im = im.resize((max_w, int(im.height * max_w / im.width)), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, format="PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


def read_csv(path):
    with io.open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def esc(s):
    return (str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"))


def main():
    econ_dir = os.path.join(ROOT, "prototype", "data", "economy")
    coll = read_csv(os.path.join(econ_dir, "collectibles.csv"))
    rec = read_csv(os.path.join(econ_dir, "recipes.csv"))
    lines = read_csv(os.path.join(ROOT, "prototype", "data", "dialogue", "lines.csv"))
    with io.open(os.path.join(econ_dir, "economy.json"), encoding="utf-8") as f:
        econ = json.load(f)
    with io.open(os.path.join(ROOT, "prototype", "data", "dialogue", "lines.json"),
                 encoding="utf-8") as f:
        dpool = json.load(f)

    producible = ", ".join(econ.get("no_industry", []))
    combos = int(dpool["stats"]["combinations"])
    per_def = dpool["stats"]["lines_per_defence"]

    coll_rows = "\n".join(
        "<tr><td>%s</td><td><code>%s</code></td><td>%s</td><td>%s</td>"
        "<td class='num'>%s</td><td>%s</td><td>%s</td></tr>" % (
            esc(r["name"]), esc(r["id"]), esc(r["use"]), esc(r["tag"]),
            esc(r["stack"]), esc(r["rarity"]), esc(r["rooms"]))
        for r in coll)

    rec_rows = "\n".join(
        "<tr><td>%s</td><td>%s ×%s</td><td>%s ×%s</td><td>%s</td>"
        "<td>%s ×%s</td><td class='num'>%s</td><td class='num'>%s</td></tr>" % (
            esc(r["name"]), esc(r["primary"]), esc(r["primary_qty"]),
            esc(r["aux_tag"]), esc(r["aux_qty"]), esc(r["needs_tool"] or "—"),
            esc(r["output"]), esc(r["output_qty"]), esc(r["pollution"]),
            esc(r["reliability"]))
        for r in rec)

    def_rows = "\n".join(
        "<tr><td>%s</td><td class='num'>%d</td></tr>" % (esc(k), int(v))
        for k, v in sorted(per_def.items(), key=lambda kv: -kv[1]))

    tokens = {
        "@@DEMO@@": img(os.path.join(SHOTS, "demo", "page_1_人物.png")),
        "@@DRAWER@@": img(os.path.join(SHOTS, "collect", "collect_drawer.png")),
        "@@STICKERS@@": img(os.path.join(SHOTS, "stickers", "stickers_sheet.png")),
        "@@TALK@@": img(os.path.join(SHOTS, "talk_model", "talk_model.png")),
        "@@MOVES@@": img(os.path.join(DELIV, "move_icons_sheet.png")),
        "@@COLLECT@@": img(os.path.join(DELIV, "collectibles_sheet.png")),
        "@@PRODUCIBLE@@": esc(producible),
        "@@COMBOS@@": str(combos),
        "@@NLINES@@": str(len(lines)),
        "@@NCOLL@@": str(len(coll)),
        "@@NREC@@": str(len(rec)),
        "@@DEFROWS@@": def_rows,
        "@@RECROWS@@": rec_rows,
        "@@COLLROWS@@": coll_rows,
    }

    tpl = os.path.join(ROOT, "tools", "design_guide_template.html")
    if not os.path.exists(tpl):
        print("missing template:", tpl)
        return 1
    with io.open(tpl, encoding="utf-8") as f:
        html = f.read()
    for k, v in tokens.items():
        html = html.replace(k, v)

    left = [k for k in tokens if k in html]
    if left:
        print("WARNING: unreplaced tokens:", left)

    with io.open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(html)
    print("wrote %s (%.2f MB)  coll=%d rec=%d lines=%d combos=%d"
          % (os.path.relpath(OUT, ROOT), os.path.getsize(OUT) / 1024 / 1024,
             len(coll), len(rec), len(lines), combos))
    return 0


if __name__ == "__main__":
    sys.exit(main())
