import base64, json, os, subprocess
pay = {
  "model_path": os.path.abspath("deliverables/SHIFT_Windows_v0.4/models/laya.dyn.int8.onnx"),
  "tokenizer_dir": os.path.abspath("deliverables/SHIFT_Windows_v0.4/models/tokenizer"),
  "instructions": "choose the reply he would give",
  "options": ["否认后改口", "岔开话题", "推给夜班", "沉默"],
  "state": {"name": "李长治", "goal": "把班表换掉"},
  "qtype": 0,
}
b = base64.b64encode(json.dumps(pay, ensure_ascii=False).encode()).decode()
py = os.path.abspath("deliverables/SHIFT_Windows_v0.4/runtime/python.exe")
r = subprocess.run([py, "deliverables/SHIFT_Windows_v0.4/tools/onnx_sidecar.py", b],
                   capture_output=True, text=True, timeout=900)
print("exit", r.returncode)
print(r.stdout.strip()[:240])
if r.stderr.strip(): print("err", r.stderr.strip()[:200])
