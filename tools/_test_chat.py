import base64, json, subprocess, sys
pay = {"system": "你是李长治，地下设施的居民。社交回避，习惯否认。目标：别被点到名字。只回一句话，第一人称，不超过30字。",
       "user": "我听说你昨晚不在岗。", "max_tokens": 48, "temp": 0.8}
b = base64.b64encode(json.dumps(pay, ensure_ascii=False).encode()).decode()
r = subprocess.run([sys.executable, r"tools/chat_sidecar.py", b], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
print("exit", r.returncode)
print("out:", (r.stdout or "").strip()[:400])
if (r.stderr or "").strip(): print("err:", r.stderr.strip()[:200])
