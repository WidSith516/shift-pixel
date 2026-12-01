// Maker MCP 探针：直接以 stdio 方式连本地 Maker MCP runtime，列出工具并调用只读工具。
// 用法：node tools\maker_mcp_probe.mjs [toolName] [jsonArgs]
// 目的：在 DSH 里没有挂 Maker MCP 客户端的情况下，仍然能拿到「哪些能力真的可调用」的实证。
import { spawn } from 'node:child_process';
import process from 'node:process';

const RUNTIME = process.env.MAKER_MCP_RUNTIME
  || 'C:/Users/admin/.taptap-maker/mcp-runtime/0.0.40/dist/maker.js';
const toolName = process.argv[2] || 'maker_status_lite';
const toolArgs = process.argv[3] ? JSON.parse(process.argv[3]) : { target_dir: 'D:\\shift-pixel\\maker_project' };

const child = spawn(process.execPath, [RUNTIME], { stdio: ['pipe', 'pipe', 'pipe'] });
let buf = '';
let id = 0;
const pending = new Map();
const stderrChunks = [];

function send(method, params) {
  const msg = { jsonrpc: '2.0', id: ++id, method, params };
  child.stdin.write(JSON.stringify(msg) + '\n');
  return new Promise((resolve) => pending.set(msg.id, resolve));
}
function notify(method, params) {
  child.stdin.write(JSON.stringify({ jsonrpc: '2.0', method, params }) + '\n');
}

child.stdout.on('data', (d) => {
  buf += d.toString('utf8');
  let idx;
  while ((idx = buf.indexOf('\n')) >= 0) {
    const line = buf.slice(0, idx).trim();
    buf = buf.slice(idx + 1);
    if (!line) continue;
    let msg;
    try { msg = JSON.parse(line); } catch { continue; }
    if (msg.id && pending.has(msg.id)) {
      const r = pending.get(msg.id);
      pending.delete(msg.id);
      r(msg);
    }
  }
});
child.stderr.on('data', (d) => stderrChunks.push(d.toString('utf8')));

const timer = setTimeout(() => {
  console.log(JSON.stringify({ ok: false, stage: 'timeout', stderr: stderrChunks.join('').slice(-1500) }));
  child.kill();
  process.exit(2);
}, 60000);

const trim = (v, n = 1800) => {
  const s = typeof v === 'string' ? v : JSON.stringify(v);
  return s.length > n ? s.slice(0, n) + `…(+${s.length - n})` : s;
};

(async () => {
  const init = await send('initialize', {
    protocolVersion: '2024-11-05',
    capabilities: {},
    clientInfo: { name: 'dsh-maker-probe', version: '1.0.0' },
  });
  if (init.error) {
    console.log(JSON.stringify({ ok: false, stage: 'initialize', error: init.error, stderr: trim(stderrChunks.join(''), 1200) }));
    child.kill(); process.exit(1);
  }
  notify('notifications/initialized', {});
  const tools = await send('tools/list', {});
  const names = (tools.result?.tools || []).map((t) => t.name);
  const call = await send('tools/call', { name: toolName, arguments: toolArgs });
  console.log(JSON.stringify({
    ok: !call.error,
    server: init.result?.serverInfo,
    tool_count: names.length,
    tools: names,
    called: toolName,
    arguments: toolArgs,
    result_error: call.error || null,
    result: call.result ? trim(call.result) : null,
    stderr: trim(stderrChunks.join(''), 800),
  }, null, 2));
  clearTimeout(timer);
  child.kill();
  process.exit(0);
})().catch((e) => {
  console.log(JSON.stringify({ ok: false, stage: 'exception', error: String(e), stderr: trim(stderrChunks.join(''), 1200) }));
  child.kill();
  process.exit(3);
});
