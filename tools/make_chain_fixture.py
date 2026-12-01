"""Create read-only fixtures for startup_chain_probe.

Godot cannot write files in this sandbox (FileAccess.open -> ERR 12), so the
probe cannot build its own fixtures. Python creates three directories up front
and the probe only reads them:

  ok/       SHIFT.pck + models/MODELS.json + a 4-byte model that matches
  missing/  declares a model that is absent
  size/     model present but the declared byte count is wrong
"""
import io
import json
import os
import shutil

OUT = os.path.join("prototype", "testdata", "chain")


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    mode = "wb" if isinstance(data, (bytes, bytearray)) else "w"
    if mode == "wb":
        with open(path, "wb") as f:
            f.write(data)
    else:
        with io.open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(data)


def model_json(name, size):
    return json.dumps({"schema": 1, "models": {name: {"bytes": size,
                                                     "sha256": "fixture"}}},
                      ensure_ascii=False, indent=2)


def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)

    # ok/
    write(os.path.join(OUT, "ok", "SHIFT.pck"), b"pck")
    write(os.path.join(OUT, "ok", "models", "a.onnx"), b"abcd")
    write(os.path.join(OUT, "ok", "models", "MODELS.json"), model_json("a.onnx", 4))

    # missing/  (declares a.onnx but ships nothing)
    write(os.path.join(OUT, "missing", "SHIFT.pck"), b"pck")
    write(os.path.join(OUT, "missing", "models", "MODELS.json"),
          model_json("a.onnx", 4))

    # size/     (file is 2 bytes, manifest says 4)
    write(os.path.join(OUT, "size", "SHIFT.pck"), b"pck")
    write(os.path.join(OUT, "size", "models", "a.onnx"), b"ab")
    write(os.path.join(OUT, "size", "models", "MODELS.json"), model_json("a.onnx", 4))

    print("fixtures written under", OUT)


if __name__ == "__main__":
    main()
