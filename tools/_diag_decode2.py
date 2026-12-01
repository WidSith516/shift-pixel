from pathlib import Path
log=Path(r"D:\shift-pixel\.tmp_asset.log")
raw=log.read_bytes()
print("first bytes:",raw[:8])
txt=raw.decode("utf-16",errors="replace") if raw[:2] in (b"\xff\xfe",b"\xfe\xff") else raw.decode("utf-8",errors="replace")
print("txt len:",len(txt))
i=txt.find("PAYLOAD ")
print("first PAYLOAD at",i)
print("context:",repr(txt[max(0,i-60):i+120]))
