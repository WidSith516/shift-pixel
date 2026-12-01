"""TapTap Maker 登录 / 绑定排障与半自动登录。

为什么要有这个脚本：
  之前的结论是「PAT 页面返回 405，所以登录坏了」。这个结论是错的。
  实测（2026-11-10）：
    GET  /pat-tokens?code=…          -> 200   页面正常
    POST /pat-tokens                 -> 405   页面路由只接受 GET（这是 405 的唯一来源）
    POST /login                      -> 405   同上
    GET  /api/v1/user/pat-tokens     -> 401   AUTH_TOKEN_MISSING（真正的阻塞）
    POST /api/v1/user/pat-tokens     -> 401   同上
    GET  /api/v1/cli-auth/result     -> 200 {"}"}  等待浏览器完成登录

  也就是说：405 = 用错方法打了页面地址；真正的阻塞是「没有浏览器登录态」。
  这需要一次人工登录，无法用脚本绕过（也不应该绕过）。

用法：
  python tools/maker_login.py --diagnose     # 只做诊断，输出证据表
  python tools/maker_login.py --watch        # 起 CLI 登录，打开浏览器，等授权完成
  python tools/maker_login.py --bind         # 已登录时直接 init 绑定项目
"""
from __future__ import annotations

import argparse
import json
import os
import pathlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone

MAKER_HOME = pathlib.Path(os.environ.get("USERPROFILE", "C:/Users/admin")) / ".taptap-maker"
RUNTIME = MAKER_HOME / "mcp-runtime" / "0.0.40" / "dist" / "maker.js"
PAT_FILE = MAKER_HOME / "pat.json"
PROJECT = pathlib.Path(r"D:\shift-pixel\maker_project")
BASE = "https://maker.taptap.cn"
OUT_DIR = pathlib.Path(r"D:\shift-pixel\deliverables")


def _req(method: str, path: str, body: dict | None = None,
         token: str | None = None, timeout: int = 20) -> tuple[int, str]:
    url = path if path.startswith("http") else BASE + path
    data = None
    headers = {}
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace")
    except Exception as e:  # noqa: BLE001 - 网络问题一律按 0 记录
        return 0, str(e)


def diagnose(code: str = "SHIFTDIAGCODE000000000000000000000") -> dict:
    rows = []
    probes = [
        ("GET", f"/pat-tokens?code={code}", None),
        ("POST", "/pat-tokens", {}),
        ("PUT", f"/pat-tokens?code={code}", {}),
        ("GET", "/login", None),
        ("POST", "/login", {}),
        ("GET", "/api/v1/user/pat-tokens", None),
        ("POST", "/api/v1/user/pat-tokens", {"name": "shift-probe", "code": code}),
        ("OPTIONS", "/api/v1/user/pat-tokens", None),
        ("GET", f"/api/v1/cli-auth/result?code={code}", None),
    ]
    for method, path, body in probes:
        status, text = _req(method, path, body)
        rows.append({"method": method, "path": path.split("?")[0],
                     "status": status, "body_head": text[:120]})

    pat_exists = PAT_FILE.exists()
    pat_len = 0
    pat_status = None
    if pat_exists:
        try:
            pat_len = len(str(json.loads(PAT_FILE.read_text(encoding="utf-8")).get("token", "")))
            token = str(json.loads(PAT_FILE.read_text(encoding="utf-8")).get("token", ""))
            pat_status, _ = _req("GET", "/api/v1/user/pat-tokens", token=token)
        except Exception:
            pat_exists = False

    findings = {
        "page_route_accepts_only_GET": any(r["method"] == "POST" and r["path"] == "/pat-tokens"
                                           and r["status"] == 405 for r in rows),
        "api_route_405": any(r["path"].startswith("/api/") and r["status"] == 405 for r in rows),
        "api_requires_auth": any(r["path"].startswith("/api/") and r["status"] == 401 for r in rows),
        "cli_auth_polling_ok": any(r["path"] == "/api/v1/cli-auth/result" and r["status"] == 200
                                   for r in rows),
    }
    report = {
        "generated_at": datetime.now(timezone(timedelta(hours=8))).isoformat(timespec="seconds"),
        "base": BASE,
        "probes": rows,
        "stored_pat": {"exists": pat_exists, "length": pat_len,
                       "api_status_with_stored_pat": pat_status},
        "findings": findings,
        "conclusion": (
            "405 只出现在对页面路由 /pat-tokens 或 /login 使用非 GET 方法时；"
            "API 路由在未登录时返回 401 AUTH_TOKEN_MISSING。"
            "因此 405 不是登录失败的原因，真正缺的是浏览器登录态。"
        ),
    }
    return report


def run_cli(args: list[str], capture: bool = True, timeout: int = 60) -> subprocess.CompletedProcess:
    cmd = ["node", str(RUNTIME)] + args
    return subprocess.run(cmd, capture_output=capture, text=True, encoding="utf-8",
                          errors="replace", timeout=timeout)


def watch(timeout_seconds: int = 600) -> int:
    """起 CLI 登录 → 打开浏览器 → 轮询直到 PAT 落盘。"""
    before = PAT_FILE.stat().st_mtime if PAT_FILE.exists() else 0
    proc = subprocess.Popen(["node", str(RUNTIME), "login", "--json"],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, encoding="utf-8", errors="replace")
    url = ""
    deadline = time.time() + 30
    while time.time() < deadline:
        line = proc.stdout.readline()
        if not line:
            break
        m = re.search(r"(https://maker\.taptap\.cn/pat-tokens\?code=[A-Za-z0-9_\-]+)", line)
        if m:
            url = m.group(1)
            break
    if not url:
        print("未能从 CLI 拿到登录链接。请直接运行：node %s login" % RUNTIME)
        proc.terminate()
        return 2

    print("=" * 72)
    print("请在这一个页面完成登录并点「创建 token」：")
    print(url)
    print("=" * 72)
    try:
        os.startfile(url)  # noqa: S606 - Windows 打开默认浏览器
    except Exception:
        print("（自动打开浏览器失败，请手动复制上面的链接）")

    code = url.split("code=", 1)[1]
    started = time.time()
    while time.time() - started < timeout_seconds:
        time.sleep(3)
        status, text = _req("GET", f"/api/v1/cli-auth/result?code={code}")
        if status == 200 and text.strip() not in ("{}", "", "null"):
            print("授权结果已返回：", text[:200])
            break
        if PAT_FILE.exists() and PAT_FILE.stat().st_mtime > before:
            print("PAT 已写入：", PAT_FILE)
            break
        if proc.poll() is not None:
            print("CLI 进程已退出（可能已完成或失败）。")
            break
    try:
        proc.terminate()
    except Exception:
        pass

    # 复核 PAT 是否真的可用
    rep = diagnose()
    st = rep["stored_pat"]["api_status_with_stored_pat"]
    print("复核：GET /api/v1/user/pat-tokens ->", st)
    if st == 200:
        print("PAT 可用。下一步：python tools/maker_login.py --bind")
        return 0
    print("PAT 仍不可用（status=%s）。请确认页面里确实点到了「创建 token」。" % st)
    return 1


def bind() -> int:
    rep = diagnose()
    if rep["stored_pat"]["api_status_with_stored_pat"] != 200:
        print("本地 PAT 无效，先跑 --watch 完成一次登录。")
        return 2
    print("开始绑定项目：", PROJECT)
    r = run_cli(["init", "--target-dir", str(PROJECT), "--skip-confirm", "--json"], timeout=600)
    text = ((r.stdout or "") + (r.stderr or "")).replace("\r\n", "\n")
    print(text[-1500:])
    cfg = PROJECT / ".maker-mcp" / "config.json"
    print("绑定结果：", "已写入 " + str(cfg) if cfg.exists() else "未生成 .maker-mcp/config.json")
    return 0 if cfg.exists() else 1


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--diagnose", action="store_true")
    ap.add_argument("--watch", action="store_true")
    ap.add_argument("--bind", action="store_true")
    ap.add_argument("--timeout", type=int, default=600)
    a = ap.parse_args()

    if a.watch:
        return watch(a.timeout)
    if a.bind:
        return bind()

    rep = diagnose()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out = OUT_DIR / "maker_auth_diagnose.json"
    out.write_text(json.dumps(rep, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"{'METHOD':8s} {'PATH':40s} STATUS")
    for r in rep["probes"]:
        print(f"{r['method']:8s} {r['path']:40s} {r['status']}")
    print()
    print("本地 PAT：", rep["stored_pat"])
    print("结论：", rep["conclusion"])
    print("证据：", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())