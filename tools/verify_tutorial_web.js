const fs = require("node:fs");
const http = require("node:http");
const { spawn } = require("node:child_process");
const WebSocket = require("ws");

const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const PORT = 9509;
const PROFILE = "D:\\shift-pixel\\deliverables\\log_phase2\\tutorial_profile_edge_41";
const URL = "http://127.0.0.1:8798/";
const OUT = "D:\\shift-pixel\\deliverables\\log_phase2\\tutorial_web_complete_20261202";
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));

function getJson(path) {
  return new Promise((resolve, reject) => {
    http.get({ host: "127.0.0.1", port: PORT, path }, response => {
      let body = "";
      response.on("data", chunk => body += chunk);
      response.on("end", () => { try { resolve(JSON.parse(body)); } catch (error) { reject(error); } });
    }).on("error", reject);
  });
}

(async () => {
  if (fs.existsSync(PROFILE)) throw new Error("CDP profile already exists; refusing to overwrite.");
  fs.mkdirSync(OUT, { recursive: true });
  const proc = spawn(EDGE, [
    "--headless=new", "--no-sandbox", "--disable-gpu-sandbox", "--enable-unsafe-swiftshader",
    "--use-gl=angle", "--use-angle=swiftshader", "--user-data-dir=" + PROFILE,
    "--remote-debugging-port=" + PORT, "--window-size=1600,1000", "--hide-scrollbars", "about:blank",
  ], { stdio: "ignore" });

  try {
    let targets;
    for (let i = 0; i < 80; i++) {
      try { targets = await getJson("/json/list"); if (targets.length) break; } catch (_) {}
      await sleep(250);
    }
    if (!targets || !targets.length) throw new Error("Edge CDP did not start");
    const page = targets.find(target => target.type === "page") || targets[0];
    const ws = new WebSocket(page.webSocketDebuggerUrl, { perMessageDeflate: false });
    let seq = 0;
    const pending = new Map();
    const logs = [];
    ws.on("message", raw => {
      const msg = JSON.parse(raw);
      if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); }
      if (msg.method === "Runtime.consoleAPICalled") logs.push(msg.params.args.map(arg => arg.value ?? arg.description ?? "").join(" "));
      if (msg.method === "Runtime.exceptionThrown") logs.push("EXCEPTION " + msg.params.exceptionDetails.text);
    });
    const send = (method, params = {}) => new Promise((resolve, reject) => {
      const id = ++seq;
      const timer = setTimeout(() => { pending.delete(id); reject(new Error("timeout " + method)); }, 45000);
      pending.set(id, result => { clearTimeout(timer); resolve(result); });
      ws.send(JSON.stringify({ id, method, params }));
    });
    await new Promise((resolve, reject) => { ws.once("open", resolve); ws.once("error", reject); });
    await send("Runtime.enable");
    await send("Page.enable");
    await send("Page.navigate", { url: URL });
    await sleep(12000);

    async function capture(name) {
      const result = await send("Page.captureScreenshot", { format: "png" });
      const file = OUT + "\\" + name + ".png";
      fs.writeFileSync(file, Buffer.from(result.result.data, "base64"));
      console.log("SHOT", name, file);
    }
    async function click(x, y, name, wait = 2500) {
      await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
      await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
      await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 });
      console.log("CLICK", name, x, y);
      await sleep(wait);
    }

    console.log("METRICS", JSON.stringify(await (async () => {
      const r = await send("Runtime.evaluate", { expression: "JSON.stringify({w:innerWidth,h:innerHeight})", returnByValue: true });
      return r.result.result.value;
    })()));
    await capture("01_menu");
    await click(365, 520, "start tutorial");
    await capture("02_tutorial_brief");
    await click(1060, 715, "continue to resident roster", 8000);
    await capture("03_tutorial_roster");
    await click(225, 176, "select first resident");
    await capture("04_roster_selected");
    await click(1385, 48, "confirm tutorial roster", 12000);
    await capture("05_tutorial_first_step");
    await click(108, 508, "select highlighted resident", 2500);
    await capture("06_resident_selected");
    await click(110, 204, "open resident inspector", 3500);
    await capture("07_resident_inspector");
    await click(1320, 381, "open main task dropdown", 1200);
    await capture("08_task_options");
    await click(1290, 500, "assign water watch", 3500);
    await capture("09_assignment_done");
    await click(410, 680, "open supply pressure", 2500);
    await capture("10_supply_preview");
    await click(480, 505, "open full inventory ledger", 2500);
    await capture("11_inventory_ledger");
    await click(1445, 150, "close inventory ledger", 1500);
    await capture("12_inventory_closed");
    await click(108, 260, "open toolbox", 3000);
    await capture("13_toolbox");
    await click(510, 300, "open facility management", 3000);
    await capture("14_facility_management");
    await click(1270, 282, "open facility access", 1800);
    await capture("15_room_access_review");
    await click(800, 355, "confirm reviewed access", 2000);
    await capture("16_facility_confirmed");
    await click(108, 315, "open dispatch for collection window", 3000);
    await capture("17_dispatch_route");
    await click(300, 212, "open collection window dropdown", 1200);
    await capture("18_route_options");
    await click(220, 293, "choose staggered window", 1800);
    await capture("19_route_selected");
    await click(430, 780, "open simulation speed selector", 1000);
    await capture("20_speed_options");
    await click(440, 837, "choose 4x speed", 1000);
    await capture("21_fast_speed_selected");
    await click(125, 780, "start first segment", 45000);
    await capture("22_first_segment_result");
    await click(385, 355, "review first report row", 2500);
    await capture("23_conflict_list");
    await click(385, 328, "select fixed dispute event", 1200);
    await capture("24_conflict_selected");
    await click(380, 700, "confirm selected event", 1800);
    await capture("25_conflict_reviewed");
    await click(800, 574, "respond to fixed dispute", 2500);
    await capture("26_dispute_responded");
    await click(1445, 780, "advance after dispute review", 2500);
    await capture("27_next_segment_plan");
    await click(108, 315, "open dispatch for open plan", 2000);
    await capture("28_open_plan");
    await click(108, 420, "select first resident task", 1200);
    await capture("29_open_plan_task_options");
    await click(1280, 500, "change first resident task", 1500);
    await click(108, 470, "select second resident task", 1200);
    await click(1280, 550, "change second resident task", 1500);
    await capture("30_two_residents_changed");
    await click(820, 780, "confirm open plan", 1800);
    await capture("31_open_plan_confirmed");
    await click(125, 780, "start second segment", 45000);
    await capture("32_second_segment_result");
    await click(385, 355, "review second report", 1800);
    await capture("33_second_report");
    await click(1445, 780, "advance to final segment", 2200);
    await capture("34_final_segment_plan");
    await click(108, 315, "open dispatch for final plan", 1800);
    await click(108, 420, "select final first resident task", 1000);
    await click(1280, 500, "change final first task", 1400);
    await click(108, 470, "select final second resident task", 1000);
    await click(1280, 550, "change final second task", 1400);
    await click(820, 780, "confirm final open plan", 1800);
    await click(125, 780, "start final segment", 45000);
    await capture("35_final_segment_result");
    await click(385, 355, "review final report", 1800);
    await capture("36_final_report");
    await click(800, 574, "verify report source", 1600);
    await capture("37_source_verified");
    await click(1365, 780, "finish tutorial", 4000);
    await capture("38_normal_scenario_picker");
    await click(300, 180, "select first normal scenario", 1800);
    await capture("39_normal_scenario_selected");
    await click(1100, 780, "continue to normal resident setup", 5000);
    await capture("40_normal_resident_setup");
    await click(1385, 48, "confirm normal roster", 12000);
    await capture("41_normal_gameplay_entered");
    console.log("BROWSER_LOGS", JSON.stringify(logs));
    const formatErrors = logs.filter(line => line.includes("String formatting error") || line.startsWith("EXCEPTION"));
    if (formatErrors.length) throw new Error("browser runtime errors: " + JSON.stringify(formatErrors));
    ws.close();
  } finally {
    proc.kill();
  }
})().catch(error => { console.error(error.stack); process.exit(1); });
