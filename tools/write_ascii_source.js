// Generates SHIFT habitat Lua sources in pure ASCII source form.
// Every non-ASCII string is built with "\\u{XXXX}" escapes, which Lua 5.4 parses,
// so the assistant output pipeline never carries non-ASCII text and the UrhoX
// parser never sees a byte it mis-decodes.
const fs = require("node:fs");
const path = require("node:path");

const root = "D:/shift-pixel/maker_project/shift_habitat";

function writeAscii(rel, text) {
  const file = path.join(root, rel);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const bad = [...text].filter((ch) => ch.charCodeAt(0) > 0x7e);
  if (bad.length) throw new Error(rel + " contains non-ASCII characters: " + bad.slice(0, 5).join(" "));
  fs.writeFileSync(file, text, { encoding: "ascii" });
  console.log(`${rel}: bytes=${fs.statSync(file).size} ascii=true`);
}

module.exports = { writeAscii, root };