"""Render the PCG seed manifests into a standalone HTML inspector.

This is a real review tool, not a mockup: it embeds actual generator output
(rooms / doors / corridors / stairs / obstacles / hotspots / route checks) for a
set of seeds, drawn with canvas so you can compare layouts side by side in a
browser without Godot.

Usage:
    python tools/build_seed_inspector.py 20261108 424242 1 2
"""
from __future__ import annotations

import base64
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
PROJECT = ROOT / "prototype"
GODOT = Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
OUT = ROOT / "deliverables" / "SHIFT_第二阶段Seed检视器.html"

PROBE = """extends SceneTree
const GENERATOR=preload("res://room_graph_generator.gd")
func _initialize() -> void:
	var seeds=[%SEEDS%]
	var out=[]
	for s in seeds:
		var m=GENERATOR.new().generate_versioned(int(s))
		out.append(m)
	print("MANIFESTS_B64 "+Marshalls.raw_to_base64(JSON.stringify(out).to_utf8_buffer()))
	quit(0)
"""


def fetch(seeds: list[int]) -> list[dict]:
    path = PROJECT / "tests" / "seed_dump_probe.gd"
    path.write_text(PROBE.replace("%SEEDS%", ",".join(str(s) for s in seeds)), encoding="utf-8")
    result = subprocess.run(
        [str(GODOT), "--headless", "--path", str(PROJECT), "--script", "res://tests/seed_dump_probe.gd"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300,
    )
    m = re.search(r"MANIFESTS_B64 ([A-Za-z0-9+/=]+)", result.stdout)
    if not m:
        raise SystemExit("seed dump failed:\n" + result.stdout[-2000:] + result.stderr[-2000:])
    return json.loads(base64.b64decode(m.group(1)).decode("utf-8"))


HTML = """<!DOCTYPE html>
<html lang="zh"><head><meta charset="utf-8">
<title>SHIFT · 第二阶段 Seed 检视器</title>
<style>
:root{--bg:#0b141a;--panel:#15222b;--line:#3b565d;--text:#e1e3d6;--muted:#9bafad;--accent:#a4c6a8;--amber:#d9b983}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--text);font:14px/1.55 "Microsoft YaHei UI","Microsoft YaHei",sans-serif}
header{padding:14px 20px;border-bottom:1px solid var(--line);display:flex;gap:18px;align-items:baseline;flex-wrap:wrap}
h1{font-size:18px;margin:0;font-weight:600}
.sub{color:var(--muted);font-size:13px}
main{padding:16px 20px 40px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(430px,1fr));gap:16px}
.card{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:10px 12px 14px}
.card h2{font-size:14px;margin:0 0 8px;color:var(--accent);font-weight:600}
canvas{width:100%;height:auto;display:block;background:#0e181d;border-radius:6px;border:1px solid #24343a}
.meta{margin-top:8px;font-size:12px;color:var(--muted);display:grid;grid-template-columns:1fr 1fr;gap:2px 14px}
.ok{color:#9fd0b8}.bad{color:#e1a28f}.warn{color:var(--amber)}
.legend{display:flex;gap:14px;flex-wrap:wrap;margin:6px 0 0;font-size:12px;color:var(--muted)}
.sw{display:inline-block;width:10px;height:10px;border-radius:2px;margin-right:5px;vertical-align:-1px}
table{border-collapse:collapse;width:100%;font-size:12px;margin-top:12px}
th,td{border-bottom:1px solid #24343a;padding:4px 6px;text-align:left}
th{color:var(--muted);font-weight:500}
</style></head><body>
<header>
  <h1>SHIFT · 第二阶段 Seed 检视器</h1>
  <span class="sub">数据直接来自 <code>room_graph_generator.gd</code> 的实跑输出，非示意图</span>
</header>
<main>
  <div class="legend">
    <span><i class="sw" style="background:#829887"></i>public</span>
    <span><i class="sw" style="background:#ba9c6f"></i>permission</span>
    <span><i class="sw" style="background:#7896a0"></i>private</span>
    <span><i class="sw" style="background:#b2aa8b"></i>threshold</span>
    <span><i class="sw" style="background:#7d8e89"></i>corridor</span>
    <span><i class="sw" style="background:#596c68"></i>obstacle</span>
    <span><i class="sw" style="background:#d5bc87"></i>door</span>
    <span><i class="sw" style="background:#e3c887"></i>hotspot / observer</span>
  </div>
  <div class="grid" id="grid"></div>
  <table id="tbl"><thead><tr>
    <th>seed</th><th>主要房</th><th>私室</th><th>前厅</th><th>门</th><th>走廊</th><th>楼梯</th>
    <th>家具</th><th>热区</th><th>公区可达</th><th>封A</th><th>封B</th><th>诊断</th>
  </tr></thead><tbody></tbody></table>
</main>
<script>
const DATA = __DATA__;
const COLORS = {public:"#829887",permission:"#ba9c6f",private:"#7896a0",threshold:"#b2aa8b",restricted:"#a98175"};
const SHELL = [-24,-20,48,40];

function drawFloor(canvas, m, floor){
  const ctx = canvas.getContext("2d");
  const W = canvas.width, H = canvas.height;
  const pad = 10;
  const [sx,sz,sw,sd] = SHELL;
  const scale = Math.min((W-pad*2)/sw, (H-pad*2)/sd);
  const ox = pad + (W-pad*2 - sw*scale)/2 - sx*scale;
  const oz = pad + (H-pad*2 - sd*scale)/2 - sz*scale;
  const X = x => ox + x*scale, Z = z => oz + z*scale;
  const rect = r => [X(r[0]), Z(r[1]), r[2]*scale, r[3]*scale];

  ctx.fillStyle = "#0e181d"; ctx.fillRect(0,0,W,H);
  ctx.strokeStyle = "#24343a"; ctx.lineWidth = 1; ctx.strokeRect(X(sx), Z(sz), sw*scale, sd*scale);

  for(const c of (m.corridors||[])){
    if((c.floor||1) !== floor) continue;
    const [x,y,w,h] = rect(c.rect);
    ctx.fillStyle = c.kind === "spur" ? "#6b7c78" : "#7d8e89";
    ctx.fillRect(x,y,w,h);
  }
  for(const r of (m.rooms||[])){
    if((r.floor||1) !== floor) continue;
    const [x,y,w,h] = rect(r.rect);
    ctx.fillStyle = COLORS[r.privacy] || "#829887";
    ctx.globalAlpha = 0.82; ctx.fillRect(x,y,w,h); ctx.globalAlpha = 1;
    ctx.strokeStyle = "#101a20"; ctx.lineWidth = 1; ctx.strokeRect(x,y,w,h);
    ctx.fillStyle = "#0a1117"; ctx.font = "10px sans-serif";
    ctx.fillText(String(r.id).slice(0,16), x+4, y+12);
  }
  for(const o of (m.obstacles||[])){
    if((o.floor||1) !== floor) continue;
    const [x,y,w,h] = rect(o.rect);
    ctx.fillStyle = "#596c68"; ctx.fillRect(x,y,Math.max(w,1),Math.max(h,1));
  }
  for(const s of (m.stairs||[])){
    const fp = s.footprint || s.rect; const [x,y,w,h] = rect(fp);
    ctx.fillStyle = "#91b4b2"; ctx.globalAlpha = 0.35; ctx.fillRect(x,y,w,h); ctx.globalAlpha = 1;
  }
  for(const d of (m.doors||[])){
    if((d.floor||1) !== floor) continue;
    const c = d.center || [0,0];
    const cw = (d.width||1)*scale;
    ctx.fillStyle = "#d5bc87";
    if(d.wall === "n" || d.wall === "s") ctx.fillRect(X(c[0])-cw/2, Z(c[1])-2, cw, 4);
    else ctx.fillRect(X(c[0])-2, Z(c[1])-cw/2, 4, cw);
  }
  for(const h of (m.hotspots||[])){
    if((h.floor||1) !== floor) continue;
    const p = h.position || null; if(!p) continue;
    ctx.fillStyle = h.room_id ? "#e3c887" : "#ffd9a0";
    ctx.beginPath(); ctx.arc(X(p[0]), Z(p[1]), h.room_id ? 3.5 : 5, 0, Math.PI*2); ctx.fill();
  }
  const obs = m.observer;
  if(obs && (obs.floor||1) === floor && obs.position){
    ctx.strokeStyle = "#ffe9b0"; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.arc(X(obs.position[0]), Z(obs.position[1]), 7, 0, Math.PI*2); ctx.stroke();
  }
  ctx.fillStyle = "#9bafad"; ctx.font = "11px sans-serif";
  ctx.fillText(floor === 1 ? "F1 · 公共/活动层" : "F2 · 私室/门槛层", 12, H-8);
}

const grid = document.getElementById("grid");
const tbody = document.querySelector("#tbl tbody");
for(const m of DATA){
  const sum = m.route_summary || {};
  const card = document.createElement("div"); card.className = "card";
  const title = document.createElement("h2");
  title.textContent = "Seed " + m.seed_text + " · " + m.generator_version;
  card.appendChild(title);
  for(const floor of [1,2]){
    const cv = document.createElement("canvas");
    cv.width = 780; cv.height = 660;
    drawFloor(cv, m, floor);
    card.appendChild(cv);
    const br = document.createElement("div"); br.style.height = "8px"; card.appendChild(br);
  }
  const meta = document.createElement("div"); meta.className = "meta";
  const issues = m.validation || [];
  meta.innerHTML =
    "<div>主要房 <b>" + m.major_room_count + "</b> / 私室 <b>" + (sum.private_room_count ?? "-") + "</b></div>" +
    "<div>前厅 <b>" + (sum.threshold_count ?? "-") + "</b> · 门 <b>" + (m.doors||[]).length + "</b></div>" +
    "<div>走廊 <b>" + (m.corridors||[]).length + "</b> · 楼梯 <b>" + (m.stairs||[]).length + "</b></div>" +
    "<div>家具 <b>" + (m.obstacles||[]).length + "</b> · 热区 <b>" + (m.hotspots||[]).length + "</b></div>" +
    "<div>公区可达 <b class='" + ((sum.entrance_reachable_public_rooms ?? 0) === (sum.public_room_total ?? -1) ? "ok" : "bad") + "'>" +
      (sum.entrance_reachable_public_rooms ?? "-") + "/" + (sum.public_room_total ?? "-") + "</b></div>" +
    "<div>封A <b class='" + (sum.all_public_rooms_reachable_with_stair_a_closed ? "ok" : "bad") + "'>" +
      (sum.all_public_rooms_reachable_with_stair_a_closed ? "PASS" : "FAIL") + "</b> · 封B <b class='" +
      (sum.all_public_rooms_reachable_with_stair_b_closed ? "ok" : "bad") + "'>" +
      (sum.all_public_rooms_reachable_with_stair_b_closed ? "PASS" : "FAIL") + "</b></div>";
  card.appendChild(meta);
  grid.appendChild(card);

  const tr = document.createElement("tr");
  tr.innerHTML = "<td>" + m.seed_text + "</td><td>" + m.major_room_count + "</td><td>" + (sum.private_room_count ?? "-") +
    "</td><td>" + (sum.threshold_count ?? "-") + "</td><td>" + (m.doors||[]).length + "</td><td>" + (m.corridors||[]).length +
    "</td><td>" + (m.stairs||[]).length + "</td><td>" + (m.obstacles||[]).length + "</td><td>" + (m.hotspots||[]).length +
    "</td><td>" + (sum.entrance_reachable_public_rooms ?? "-") + "/" + (sum.public_room_total ?? "-") +
    "</td><td class='" + (sum.all_public_rooms_reachable_with_stair_a_closed ? "ok" : "bad") + "'>" +
      (sum.all_public_rooms_reachable_with_stair_a_closed ? "PASS" : "FAIL") +
    "</td><td class='" + (sum.all_public_rooms_reachable_with_stair_b_closed ? "ok" : "bad") + "'>" +
      (sum.all_public_rooms_reachable_with_stair_b_closed ? "PASS" : "FAIL") +
    "</td><td class='" + (issues.length ? "bad" : "ok") + "'>" + (issues.length ? issues.join(", ") : "none") + "</td>";
  tbody.appendChild(tr);
}
</script></body></html>
"""


def main() -> int:
    seeds = [int(s) for s in sys.argv[1:]] or [20261108, 424242, 1, 2]
    data = fetch(seeds)
    html = HTML.replace("__DATA__", json.dumps(data, ensure_ascii=False))
    OUT.write_text(html, encoding="utf-8")
    print(json.dumps({"html": str(OUT), "seeds": seeds, "bytes": OUT.stat().st_size}, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())