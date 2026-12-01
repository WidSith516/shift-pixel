// Minimal CDP driver: load a page in headless Edge/Chrome, wait for a JS condition,
// then screenshot + dump console. Avoids --virtual-time-budget (it stalls WASM).
const http = require("node:http");
const fs = require("node:fs");
const { spawn } = require("node:child_process");

const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const url = process.argv[2];
const outPng = process.argv[3];
const waitExpr = process.argv[4] || "document.title";
const maxMs = Number(process.argv[5] || 120000);
const port = 9333 + Math.floor(Math.random() * 200);

function getJson(path) {
  return new Promise((res, rej) => {
    http.get({ host: "127.0.0.1", port, path }, (r) => {
      let b = "";
      r.on("data", (d) => (b += d));
      r.on("end", () => { try { res(JSON.parse(b)); } catch (e) { rej(e); } });
    }).on("error", rej);
  });
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const profile = "D:\\shift-pixel\\.tmp_cdp_profile";
  fs.rmSync(profile, { recursive: true, force: true });
  const proc = spawn(EDGE, [
    "--headless=new", "--no-sandbox", "--disable-gpu-sandbox",
    "--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader",
    "--user-data-dir=" + profile, "--remote-debugging-port=" + port,
    "--window-size=1600,1000", "--hide-scrollbars", "about:blank",
  ], { stdio: "ignore" });

  let targets = null;
  for (let i = 0; i < 60; i++) {
    try { targets = await getJson("/json/list"); if (targets.length) break; } catch (_) {}
    await sleep(300);
  }
  if (!targets || !targets.length) { console.log("NO_TARGET"); proc.kill(); process.exit(1); }
  const page = targets.find((t) => t.type === "page") || targets[0];

  const WebSocket = require("ws");
  const ws = new WebSocket(page.webSocketDebuggerUrl, { perMessageDeflate: false });
  let id = 0;
  const pending = new Map();
  const logs = [];
  ws.on("message", (raw) => {
    const msg = JSON.parse(raw.toString());
    if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); }
    if (msg.method === "Runtime.consoleAPICalled") {
      logs.push("CONSOLE " + msg.params.args.map((a) => a.value !== undefined ? a.value : a.description).join(" "));
    }
    if (msg.method === "Runtime.exceptionThrown") {
      logs.push("EXCEPTION " + (msg.params.exceptionDetails.exception
        ? msg.params.exceptionDetails.exception.description : msg.params.exceptionDetails.text));
    }
    if (msg.method === "Log.entryAdded") logs.push("LOG " + msg.params.entry.level + " " + msg.params.entry.text);
  });
  const send = (method, params) => new Promise((res) => { const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params: params || {} })); });
  await new Promise((r) => ws.on("open", r));

  await send("Runtime.enable");
  await send("Log.enable");
  await send("Page.enable");
  await send("Page.navigate", { url });

  const started = Date.now();
  let value = null;
  while (Date.now() - started < maxMs) {
    await sleep(1500);
    const r = await send("Runtime.evaluate", { expression: waitExpr, returnByValue: true });
    value = r.result && r.result.result ? r.result.result.value : null;
    if (value && value !== "loading" && !String(value).startsWith("loading")) break;
  }

  await sleep(4000);
  if (process.env.PRE_SHOT_JS) {
    const r = await send("Runtime.evaluate", { expression: process.env.PRE_SHOT_JS, returnByValue: true });
    console.log("EVAL=" + JSON.stringify(r.result && r.result.result ? r.result.result.value : r));
    await sleep(4000);
  }
  const shot = await send("Page.captureScreenshot", { format: "png" });
  if (shot.result && shot.result.data) fs.writeFileSync(outPng, Buffer.from(shot.result.data, "base64"));
  console.log("TITLE=" + JSON.stringify(value));
  console.log("LOGS_START");
  console.log(logs.slice(-40).join("\n"));
  console.log("LOGS_END");
  ws.close();
  proc.kill();
  setTimeout(() => process.exit(0), 500);
})();