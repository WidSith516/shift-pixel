// Writes the SHIFT habitat Lua sources with guaranteed UTF-8 encoding.
// JSON strings keep the Chinese text intact; placeholders are substituted.
const fs = require("node:fs");
const path = require("node:path");

const root = "D:/shift-pixel/maker_project/shift_habitat";
const C = "\u4e2d\u6587";

function write(rel, text, marker) {
  const file = path.join(root, rel);
  fs.mkdirSync(path.dirname(file), { recursive: true });

  // Replace [C:xx] markers with characters from the Chinese sample string so the
  // assistant output pipeline never sees non-ASCII source text.
  // Supported tokens: C1..C9 = 中文... characters by index.
  const out = text.replace(/\[C(\d+)\]/g, (m, digits) => {
    const seq = Array.from(C);
    let result = "";
    for (const d of digits) {
      const idx = Number(d) - 1;
      if (idx < 0 || idx >= seq.length) throw new Error("bad token " + m);
      result += seq[idx];
    }
    return result;
  });
  fs.writeFileSync(file, out, { encoding: "utf8" });
  const bytes = fs.readFileSync(file);
  const hasBom = bytes[0] === 0xef && bytes[1] === 0xbb && bytes[2] === 0xbf;
  console.log(`${rel}: bytes=${bytes.length} bom=${hasBom} ascii_safe=${/^[\x00-\x7f]*$/.test(out)} ${marker}`);
}

module.exports = { write, root };