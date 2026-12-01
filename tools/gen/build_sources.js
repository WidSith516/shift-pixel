// Generates SHIFT habitat Lua sources in pure ASCII source form.
// Every non-ASCII string is built with "\u{XXXX}" escapes, which Lua 5.4 parses,
// so the assistant output pipeline never carries non-ASCII text and the UrhoX
// parser never sees a byte it mis-decodes.
//
// 2026-11-10: 现在同时写到两个地方
//   maker_project/shift_habitat  —— 本地 UrhoXRuntime 调试（根目录 main.lua）
//   maker_project/shift_bound    —— 已绑定的 Maker 项目（远端构建）
//
// 远端构建要求入口在 scripts/ 下：build 报错原文
//   "入口文件不存在: .../workspace/scripts/main.lua"
// 所以额外生成 scripts/main.lua，并把 require("scripts.habitat") 改成 require("habitat")。
const fs = require("node:fs");
const path = require("node:path");

const base = "D:/shift-pixel/tools/gen";
const roots = [
  "D:/shift-pixel/maker_project/shift_habitat",
  "D:/shift-pixel/maker_project/shift_bound",
];

function read(name) {
  const text = fs.readFileSync(path.join(base, name), "utf8");
  const bad = [...text].filter((ch) => ch.charCodeAt(0) > 0x7e);
  if (bad.length) throw new Error(`${name} is not ASCII: ${bad.slice(0, 5).join(" ")}`);
  return text;
}

const l10n = read("main_l10n.lua.txt").trim();
const mainRoot = read("main.lua.txt").split("--@l10n@--").join(l10n);
// scripts/ 作为入口时，require 用同目录相对名
const mainInScripts = mainRoot.replace('require("scripts.habitat")', 'require("habitat")');
const habitat = read("habitat.lua.txt");
const selftest = read("selftest.lua.txt");

function detectEol(text) {
  return text.includes("\r\n") ? "\r\n" : "\n";
}
function normalizeEol(text, eol) {
  return text.split(/\r?\n/).join(eol);
}

let written = 0;
for (const root of roots) {
  if (!fs.existsSync(root)) {
    console.log(`skip (missing): ${root}`);
    continue;
  }
  function write(rel, text) {
    const file = path.join(root, rel);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    const eol = fs.existsSync(file) ? detectEol(fs.readFileSync(file, "utf8")) : "\n";
    const out = normalizeEol(text, eol);
    const bad = [...out].filter((ch) => ch.charCodeAt(0) > 0x7e);
    if (bad.length) throw new Error(rel + " contains non-ASCII: " + bad.slice(0, 5).join(" "));
    fs.writeFileSync(file, out, { encoding: "ascii" });
    written += 1;
    console.log(`${root.split("/").pop()}/${rel}: bytes=${fs.statSync(file).size}`);
  }
  write("main.lua", mainRoot);
  write("scripts/main.lua", mainInScripts);
  write("scripts/habitat.lua", habitat);
  write("scripts/selftest.lua", selftest);
}
console.log(`generated ${written} file(s) across ${roots.length} root(s)`);