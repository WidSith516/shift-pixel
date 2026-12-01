const fs = require("node:fs");
const http = require("node:http");
const { spawn } = require("node:child_process");
const WebSocket = require("ws");

const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const URL = "http://127.0.0.1:8778/";
const OUT = "D:\\\\shift-pixel\\\\deliverables\\\\demo_record_cn";
const PROFILE = "D:\\\\shift-pixel\\\\deliverables\\\\log_phase2\\\\cdp_demo_profile_cn";
const PORT = 9461;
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
  if (fs.existsSync(OUT)) throw new Error("Submission folder already exists; refusing to overwrite.");
  if (fs.existsSync(PROFILE)) throw new Error("Recording profile already exists; refusing to clear it.");
  fs.mkdirSync(OUT, { recursive: true });
  fs.mkdirSync(OUT + "\\evidence", { recursive: true });

  const proc = spawn(EDGE, [
    "--headless=new", "--no-sandbox", "--disable-gpu-sandbox", "--enable-unsafe-swiftshader",
    "--use-gl=angle", "--use-angle=swiftshader", "--user-data-dir=" + PROFILE,
    "--remote-debugging-port=" + PORT, "--window-size=1600,1000", "--hide-scrollbars", "about:blank",
  ], { stdio: "ignore" });

  let targets;
  for (let attempt = 0; attempt < 80; attempt++) {
    try { targets = await getJson("/json/list"); if (targets.length) break; } catch (_) {}
    await sleep(250);
  }
  if (!targets || !targets.length) { proc.kill(); throw new Error("Edge CDP did not start."); }
  const page = targets.find(target => target.type === "page") || targets[0];
  const ws = new WebSocket(page.webSocketDebuggerUrl, { perMessageDeflate: false, maxPayload: 64 * 1024 * 1024 });
  let commandId = 0;
  const pending = new Map();
  const logs = [];
  ws.on("message", raw => {
    const message = JSON.parse(raw.toString());
    if (message.id && pending.has(message.id)) { pending.get(message.id)(message); pending.delete(message.id); }
    if (message.method === "Runtime.consoleAPICalled") {
      logs.push("CONSOLE " + message.params.args.map(arg => arg.value ?? arg.description ?? "").join(" "));
    }
    if (message.method === "Runtime.exceptionThrown") logs.push("EXCEPTION " + message.params.exceptionDetails.text);
    if (message.method === "Log.entryAdded" && message.params.entry.level === "error") logs.push("ERROR " + message.params.entry.text);
  });
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    const id = ++commandId;
    const timer = setTimeout(() => { pending.delete(id); reject(new Error("CDP timeout: " + method)); }, 30000);
    pending.set(id, result => { clearTimeout(timer); resolve(result); });
    ws.send(JSON.stringify({ id, method, params }));
  });
  await new Promise((resolve, reject) => { ws.once("open", resolve); ws.once("error", reject); });
  await send("Runtime.enable");
  await send("Log.enable");
  await send("Page.enable");
  await send("Page.setDeviceMetricsOverride", { width: 1600, height: 1000, deviceScaleFactor: 1, mobile: false });
  await send("Page.navigate", { url: URL });

  async function evalValue(expression, awaitPromise = false) {
    const response = await send("Runtime.evaluate", { expression, awaitPromise, returnByValue: true, userGesture: true });
    if (response.result?.exceptionDetails) throw new Error(response.result.exceptionDetails.text);
    return response.result?.result?.value;
  }
  async function waitFor(expression, label, timeout = 60000) {
    const start = Date.now();
    while (Date.now() - start < timeout) {
      try {
        const value = await evalValue(expression);
        if (value) { console.log("READY " + label); return value; }
      } catch (_) {}
      await sleep(500);
    }
    throw new Error("Timed out waiting for " + label);
  }
  async function click(x, y, label) {
    await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
    await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
    await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 });
    console.log("CLICK " + label);
    await sleep(2500);
  }
  async function capture(name) {
    const result = await send("Page.captureScreenshot", { format: "png", captureBeyondViewport: false });
    fs.writeFileSync(OUT + "\\evidence\\" + name + ".png", Buffer.from(result.result.data, "base64"));
    console.log("SHOT " + name);
  }

  await waitFor('document.querySelector("canvas") && document.querySelector("canvas").width > 0', "Godot canvas");
  await sleep(8000);
  const recorderInit = await evalValue(`(() => {
    const canvas = document.querySelector("canvas");
    if (!canvas || !canvas.captureStream || !window.MediaRecorder) return {ok:false, reason:"MediaRecorder unavailable"};
    const stream = canvas.captureStream(24);
    const mimeType = ["video/webm;codecs=vp9", "video/webm;codecs=vp8", "video/webm"].find(type => MediaRecorder.isTypeSupported(type));
    if (!mimeType) return {ok:false, reason:"No supported WebM encoder"};
    const recorder = new MediaRecorder(stream, {mimeType, videoBitsPerSecond: 2500000});
    const chunks = [];
    recorder.ondataavailable = event => { if (event.data && event.data.size) chunks.push(event.data); };
    window.__submissionRecording = {recorder, chunks, mimeType, started: performance.now()};
    recorder.start(1000);
    return {ok:true, mimeType, canvas:[canvas.width,canvas.height]};
  })()`);
  console.log("RECORDER " + JSON.stringify(recorderInit));
  if (!recorderInit?.ok) throw new Error("Could not start real canvas recording.");
  await capture("01_main_menu");
  await sleep(3500);

  await click(370, 572, "Start a New Shift");
  await sleep(4500);
  await capture("02_shift_selection");
  await click(310, 235, "Emergency Intake scenario");
  await sleep(2500);
  await capture("03_scenario_briefing");
  await click(1050, 800, "Take the Shift");
  await sleep(5000);
  await capture("04_resident_roster");
  await click(1490, 80, "Enter facility");
  await sleep(5000);
  await click(1545, 22, "Close guide / return to scene");
  await sleep(2500);
  await capture("05_live_facility_no_guide");

  await sleep(3500);
  await click(170, 170, "Scene / action tab");
  await sleep(3500);
  await capture("06_live_scene");
  await click(300, 170, "Planning / access tab");
  await sleep(3500);
  await capture("07_live_planning");
  await click(600, 170, "Handover / reports tab");
  await sleep(3500);
  await capture("08_handover_report");
  await sleep(3500);
  const seconds = await evalValue("Math.round((performance.now()-window.__submissionRecording.started)/1000)");
  const webmBase64 = await evalValue(`(async () => {
    const state = window.__submissionRecording;
    if (!state) throw new Error("recorder missing");
    await new Promise(resolve => { state.recorder.onstop = resolve; state.recorder.stop(); });
    const blob = new Blob(state.chunks, {type:state.mimeType});
    const data = new Uint8Array(await blob.arrayBuffer());
    let binary = "";
    const chunk = 0x8000;
    for (let i=0; i<data.length; i+=chunk) binary += String.fromCharCode(...data.subarray(i, Math.min(i+chunk,data.length)));
    return btoa(binary);
  })()`, true);
  if (!webmBase64 || webmBase64.length < 10000) throw new Error("Captured WebM data is empty.");
  const videoPath = OUT + "\\ExhaustionLine_实机演示.webm";
  fs.writeFileSync(videoPath, Buffer.from(webmBase64, "base64"));
  fs.writeFileSync(OUT + "\\录制控制台.txt", logs.join("\n") + "\n");
  fs.writeFileSync(OUT + "\\录制元数据.json", JSON.stringify({
    source:"Live Godot Web canvas captured with MediaRecorder via Edge CDP",
    url:URL, duration_seconds:seconds, mime_type:recorderInit.mimeType,
    video_bytes:fs.statSync(videoPath).size, evidence_frames:8,
    notes:"No static-image slideshow or generated gameplay; captured in real time from the running Web build."
  }, null, 2) + "\n");
  console.log("VIDEO=" + videoPath + " SECONDS=" + seconds + " BYTES=" + fs.statSync(videoPath).size);
  console.log("LOGS=" + JSON.stringify(logs));
  ws.close();
  proc.kill();
  process.exit(0);
})().catch(error => { console.error("RECORDING_FAILED=" + error.stack); process.exit(1); });
