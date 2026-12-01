// Adds a self-test driver to the SHIFT habitat scene for automated evidence.
// Enabled with:  -screenshot=... -screenshot-frame=N -SHIFT_SELFTEST=1
const fs = require("node:fs");

const target = "D:/shift-pixel/maker_project/shift_habitat/scripts/habitat.lua";
let text = fs.readFileSync(target, "utf8");

if (text.includes("SHIFT_SELFTEST")) {
  console.log("selftest already present");
  process.exit(0);
}

// 1. Expose the room material/box builder for self-test props.
text = text.replace(
  "function M:Rooms()",
  `function M:SelfTestProbe(parent)
    local c = M.COLORS
    local probe = self:Box(parent, "SelfTestProbe", -30.0, 1.2, 0.0, 3.0, 2.4, 3.0,
        Color(0.92, 0.18, 0.16), 0.0, 0.55)
    tag(probe, "selftest", 1)
    local marker = self:Box(parent, "SelfTestMarker", -30.0, 2.6, 1.8, 1.6, 0.4, 0.4,
        Color(1.0, 0.95, 0.2), 0.0, 0.4)
    tag(marker, "selftest", 1)
    print("SHIFT_SELFTEST_PROBE_OK")
end

function M:Rooms()`);

fs.writeFileSync(target, text, "ascii");
console.log("habitat patched, bytes=" + fs.statSync(target).size);