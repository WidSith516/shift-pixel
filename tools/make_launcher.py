"""生成启动器 .bat（cp936 + CRLF），并做结构与编码自检。

为什么要有这个生成器：
  启动器曾经被编辑工具改写过编码（UTF-8 无 BOM），而控制台默认码页是 936，
  于是 `chcp 65001` 之后的中文与 `call :label` 一起变成乱码，
  症状是"字符乱码 + 方法名乱码"（call 找不到标签）。
  根因不是文字，是**文件的字节编码**与**码页切换时机**不一致。

三条硬规则（生成器强制）：
  1. 文件是 cp936（GBK），不是 UTF-8；第一行 ASCII，之后 `chcp 936` 锁死码页
  2. 逻辑只用 ASCII：标签、命令、变量名全英文；中文只出现在 echo 文字与
     `call :need` 的描述参数里
  3. 不用带中文的括号块 `( ... )`：cmd 解析多字节字符附近的括号会出错，
     一律改成 `goto` 分段

用法：python tools/make_launcher.py [--verify-only]
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "deliverables", "launcher")

GAME = r"""@echo off
rem ============================================================
rem SHIFT launcher
rem 本文件是 cp936(GBK) 编码：控制台默认码页下中文直接正确。
rem 不要用编辑器"另存为 UTF-8"，那会让中文和标签一起变乱码。
rem 逻辑只用 ASCII：标签、命令、变量名全英文。
rem ============================================================
chcp 936 >nul
setlocal
cd /d "%~dp0"

set "HERE=%~dp0"
set "EXE=%HERE%SHIFT.exe"
set "PCK=%HERE%SHIFT.pck"
set "PY=%HERE%runtime\python.exe"
set "SIDE=%HERE%tools\onnx_sidecar.py"
set "CHAT=%HERE%tools\chat_sidecar.py"
set "MODEL=%HERE%models\laya.dyn.int8.onnx"
set "TOK=%HERE%models\tokenizer\tokenizer.json"
set "LLAMA=%HERE%runtime\llama\llama-cli.exe"
set "MISSING=0"
set "CHECKONLY="
if /i "%~1"=="check" set "CHECKONLY=1"

echo ============================================
echo   SHIFT / 交接之后
echo ============================================
echo.

call :need "SHIFT.exe" "游戏本体"
call :need "SHIFT.pck" "游戏数据（必须与 exe 同级）"
call :soft "runtime\python.exe" "随包 Python"
call :soft "tools\onnx_sidecar.py" "推理侧车"
call :soft "models\laya.dyn.int8.onnx" "决策模型权重"
call :soft "models\tokenizer\tokenizer.json" "分词器"
call :soft "runtime\llama\llama-cli.exe" "对话运行时"
call :soft "tools\chat_sidecar.py" "对话侧车"

echo.
if defined CHECKONLY goto check_done
if not "%MISSING%"=="0" goto blocked

set "RT_WORD=缺失，NPC 用本地模板"
if exist "%PY%" if exist "%SIDE%" if exist "%MODEL%" if exist "%TOK%" set "RT_WORD=就绪"
set "CHAT_WORD=未随包，回话用组装骨架"
if exist "%LLAMA%" if exist "%CHAT%" set "CHAT_WORD=就绪，回话由本地模型生成"
echo [检查] 决策模型：%RT_WORD%
echo [检查] 对话模型：%CHAT_WORD%
echo.

rem 子进程要一个可写的临时目录，否则 onnxruntime 导入会失败
if not exist "%HERE%_tmp" mkdir "%HERE%_tmp" >nul 2>&1
set "TMP=%HERE%_tmp"
set "TEMP=%HERE%_tmp"
set "TMPDIR=%HERE%_tmp"

echo 正在启动……（首次加载模型约需数秒）
echo.
"%EXE%" --main-pack "%PCK%" %*
set "RC=%ERRORLEVEL%"
if "%RC%"=="0" goto finish

echo.
echo [X] 游戏退出，返回码 %RC%
echo     提示找不到 pck：确认 SHIFT.exe 与 SHIFT.pck 在同一目录。
echo     路径含特殊字符时，移到 D:\SHIFT 这类纯英文短路径再试。
echo.
pause
goto finish

:blocked
echo 上面标 [X] 的项缺失，游戏无法启动。
echo 请把压缩包**完整解压**到一个文件夹后再运行本文件。
echo 当前目录：%HERE%
echo.
goto finish

:check_done
echo 检查完成：缺 %MISSING% 个必需项。目录：%HERE%
echo.

:finish
endlocal
exit /b 0

rem ---- 必需项：缺了就无法启动 ----
:need
if exist "%~dp0%~1" goto need_ok
echo [X] 缺少 %~1  - %~2
set /a MISSING+=1
goto :eof
:need_ok
for %%A in ("%~dp0%~1") do set /a "MB=%%~zA/1048576"
echo [OK] %~1  (%MB% MB)  - %~2
goto :eof

rem ---- 可选项：缺了退化运行，不阻塞启动 ----
:soft
if exist "%~dp0%~1" goto soft_ok
echo [!] 缺少 %~1  - %~2（可运行，但会退化）
goto :eof
:soft_ok
for %%A in ("%~dp0%~1") do set /a "MB=%%~zA/1048576"
echo [OK] %~1  (%MB% MB)  - %~2
goto :eof
"""

DIAG = r"""@echo off
rem ============================================================
rem SHIFT dependency check - cp936(GBK) 编码，逻辑纯 ASCII
rem 生成：python tools/make_launcher.py
rem ============================================================
chcp 936 >nul
setlocal
cd /d "%~dp0"

set "HERE=%~dp0"
set "LOG=%HERE%诊断结果.txt"
set "MISS=0"
echo 生成时间: %DATE% %TIME% > "%LOG%"
echo 目录: %HERE% >> "%LOG%"
echo.>> "%LOG%"

echo ============================================
echo   SHIFT 依赖诊断
echo ============================================
echo 目录: %HERE%
echo.

call :check "SHIFT.exe" "游戏本体"
call :check "SHIFT.pck" "游戏数据"
call :check "runtime\python.exe" "随包 Python"
call :check "runtime\python312.dll" "Python 运行时"
call :check "runtime\python3.dll" "稳定 ABI 转发层"
call :check "runtime\msvcp140.dll" "MSVC 运行时"
call :check "runtime\vcruntime140_1.dll" "MSVC 运行时"
call :check "tools\onnx_sidecar.py" "推理侧车"
call :check "tools\chat_sidecar.py" "对话侧车"
call :check "tools\sequence_min.py" "序列封装"
call :check "models\laya.dyn.int8.onnx" "决策模型权重"
call :check "models\tokenizer\tokenizer.json" "分词器"
call :check "runtime\llama\llama-cli.exe" "对话运行时"
call :check_any "models_chat" ".gguf" "对话权重"

echo.>> "%LOG%"
echo ---- 路径长度 ---- >> "%LOG%"
powershell -NoProfile -Command "$p='%~dp0'; Write-Output ('解压目录长度: ' + $p.Length); $q='%~dp0runtime\Lib\site-packages\onnxruntime\capi'; Write-Output ('capi 目录长度: ' + $q.Length)" >> "%LOG%" 2>&1

echo.>> "%LOG%"
echo ---- 模型真实推理自检 ---- >> "%LOG%"
if not exist "runtime\python.exe" goto skip_probe
if not exist "tools\onnx_sidecar.py" goto skip_probe
if not exist "models\laya.dyn.int8.onnx" goto skip_probe
if not exist "%~dp0_tmp" mkdir "%~dp0_tmp" >nul 2>&1
set "TMP=%~dp0_tmp"
set "TEMP=%~dp0_tmp"
set "TMPDIR=%~dp0_tmp"
runtime\python.exe tools\selftest_onnx.py > "%~dp0_tmp\selftest.txt" 2>&1
set "RC=%ERRORLEVEL%"
type "%~dp0_tmp\selftest.txt" >> "%LOG%"
type "%~dp0_tmp\selftest.txt"
echo [退出码] %RC% >> "%LOG%"
echo [退出码] %RC%
goto done

:skip_probe
echo [跳过] 缺文件，无法自检 >> "%LOG%"
echo [跳过] 缺文件，无法自检

:done
echo.
echo 诊断结果已写入: %LOG%
echo 把这个文件发回来即可。
echo.
pause
endlocal
exit /b 0

:check
if exist "%~dp0%~1" goto check_ok
echo [缺失] %~1  - %~2
echo [缺失] %~1  - %~2 >> "%LOG%"
set /a MISS+=1
goto :eof
:check_ok
for %%A in ("%~dp0%~1") do set /a "MB=%%~zA/1048576"
echo [OK]   %~1  (%MB% MB)  - %~2
echo [OK]   %~1  (%MB% MB)  - %~2 >> "%LOG%"
goto :eof

rem 通配检查：目录里至少有一个指定扩展名的文件
:check_any
set "HIT="
for %%F in ("%~dp0%~1\*%~2") do set "HIT=%%~nxF"
if not defined HIT goto check_any_bad
echo [OK]   %~1\%~2  (%HIT%)  - %~3
echo [OK]   %~1\%~2  (%HIT%)  - %~3 >> "%LOG%"
goto :eof
:check_any_bad
echo [缺失] %~1\*%~2  - %~3
echo [缺失] %~1\*%~2  - %~3 >> "%LOG%"
set /a MISS+=1
goto :eof
"""

TARGETS = {"启动游戏.bat": GAME, "诊断.bat": DIAG}


def write_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, text in TARGETS.items():
        path = os.path.join(OUT_DIR, name)
        with open(path, "w", encoding="cp936", newline="\r\n") as f:
            f.write(text)
        print("wrote %s  %d bytes" % (name, os.path.getsize(path)))


def verify():
    ok = True
    for name in TARGETS:
        path = os.path.join(OUT_DIR, name)
        raw = open(path, "rb").read()
        try:
            text = raw.decode("cp936")
        except UnicodeDecodeError as exc:
            print("FAIL %s: 不是合法 cp936 (%s)" % (name, exc))
            ok = False
            continue
        if b"chcp 65001" in raw:
            print("FAIL %s: 还在切 65001" % name)
            ok = False
        if b"\r\n" not in raw:
            print("FAIL %s: 换行不是 CRLF" % name)
            ok = False
        # 标签必须是纯 ASCII
        labels = set(re.findall(r"(?m)^:([^\s]+)\s*$", text))
        bad = [l for l in labels if not re.fullmatch(r"[A-Za-z0-9_]+", l)]
        if bad:
            print("FAIL %s: 非 ASCII 标签 %s" % (name, bad))
            ok = False
        # goto / call 目标必须存在（:eof 是内建的）
        refs = set(re.findall(r"(?m)^\s*(?:goto|call)\s+:([A-Za-z0-9_]+)", text))
        extra = {
            "goto :eof",
        }
        missing = [r for r in refs if r not in labels and r != "eof"]
        if missing:
            print("FAIL %s: 引用了不存在的标签 %s" % (name, missing))
            ok = False
        # 括号块里不能有中文（cmd 解析多字节 + 括号的老坑）
        for i, line in enumerate(text.splitlines(), 1):
            if re.search(r"[\u4e00-\u9fff]", line) and re.match(r"^\s*(if|for)\b.*\(", line):
                print("FAIL %s:%d 带中文的条件/循环括号块" % (name, i))
                ok = False
        if name == "启动游戏.bat" and "--main-pack" not in text:
            print("FAIL %s: 没有显式传 --main-pack" % name)
            ok = False
        print("check %s: labels=%d refs=%d bytes=%d" % (name, len(labels), len(refs), len(raw)))
    print("verify:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    if "--verify-only" not in sys.argv:
        write_all()
    raise SystemExit(verify())
