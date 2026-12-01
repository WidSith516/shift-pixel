from __future__ import annotations

import csv
import hashlib
import json
import pathlib
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone

ROOT = pathlib.Path(r"D:\shift-pixel")
KEYS = pathlib.Path(r"D:\saint_ruin\secrets\tripo_api_keys.csv")
OUT = ROOT / "deliverables" / "EvoMeme_Tripo_TitleArt_20261130"
LEDGER = OUT / "tripo_attempt.json"
BASE = "https://openapi.tripo3d.ai/v3"
KEY_ID = "key_02"
MODEL = "P2-20260801"
PROMPT = (
    "An original low-poly voxel diorama of a sealed mid-century institutional habitat, "
    "composed as a clean isometric architectural miniature. A compact four-storey "
    "concrete residence and administration block encloses a service courtyard with a "
    "cistern, maintenance garden, covered passage, rooftop water tanks and a small "
    "utility workshop. Crisp orthogonal cuboids, stepped voxel forms, discrete block "
    "sizes, flat-shaded surfaces, a limited palette of charcoal concrete, oxidized teal "
    "steel, muted moss and a few warm amber windows. Clear silhouette, balanced "
    "panoramic composition, studio-lit tabletop model, grounded architecture, no people, "
    "no text, no symbols, no logo, no watermark, no floating objects, no fog."
)
NEGATIVE = "text, lettering, logo, watermark, people, blurry, soft focus, floating props, organic melted geometry"


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def save_record(record: dict) -> None:
    temp = LEDGER.with_suffix(".tmp")
    temp.write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(LEDGER)


def api_request(path: str, key: str, payload: dict | None = None) -> dict:
    headers = {"Authorization": "Bearer " + key, "Accept": "application/json"}
    body = None
    if payload is not None:
        headers["Content-Type"] = "application/json"
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(BASE + path, data=body, headers=headers, method="POST" if body else "GET")
    with urllib.request.urlopen(req, timeout=90) as response:
        obj = json.load(response)
    if not isinstance(obj, dict) or obj.get("code") != 0:
        raise RuntimeError("Tripo API returned a nonzero response")
    data = obj.get("data")
    if not isinstance(data, dict):
        raise RuntimeError("Tripo API returned an invalid data object")
    return data


def download(url: str, path: pathlib.Path, allowed: tuple[bytes, ...], limit: int) -> tuple[int, str, bytes]:
    if not url.startswith("https://"):
        raise RuntimeError("Tripo returned a non-HTTPS asset URL")
    req = urllib.request.Request(url, headers={"User-Agent": "ExhaustionLine-release/1.0"})
    with urllib.request.urlopen(req, timeout=180) as response:
        content_type = response.headers.get("Content-Type", "unknown").split(";", 1)[0]
        data = response.read(limit + 1)
    valid = any(data.startswith(magic) for magic in allowed)
    if b"RIFF" in allowed:
        valid = valid or (len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP")
    if not data or len(data) > limit or not valid:
        raise RuntimeError(f"Tripo asset format check failed: type={content_type} size={len(data)} prefix={data[:12].hex()}")
    with path.open("xb") as output:
        output.write(data)
    return len(data), hashlib.sha256(data).hexdigest(), data[:16]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    if not KEYS.is_file():
        raise SystemExit("Tripo key file not found")
    with KEYS.open("r", encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle))
    row = next((r for r in rows if r.get("key_id", "").strip() == KEY_ID), None)
    if not row or row.get("enabled", "").strip().lower() != "true" or not row.get("api_key", "").strip():
        raise SystemExit("Configured Tripo key is unavailable")
    key = row["api_key"].strip()

    if LEDGER.exists():
        record = json.loads(LEDGER.read_text(encoding="utf-8"))
        if record.get("prompt_sha256") != hashlib.sha256(PROMPT.encode()).hexdigest() or record.get("model") != MODEL:
            raise SystemExit("Existing Tripo attempt does not match this request; refusing to resubmit")
        if record.get("state") == "completed":
            print("state=completed; existing asset verified, no request submitted")
            return 0
    else:
        record = {
            "provider": "Tripo API v3",
            "endpoint": "/generation/text-to-model",
            "model": MODEL,
            "prompt": PROMPT,
            "negative_prompt": NEGATIVE,
            "prompt_sha256": hashlib.sha256(PROMPT.encode()).hexdigest(),
            "state": "submitting",
            "created_at_utc": utc_now(),
        }
        LEDGER.write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        try:
            result = api_request("/generation/text-to-model", key, {
                "prompt": PROMPT,
                "negative_prompt": NEGATIVE,
                "model": MODEL,
            })
        except Exception as exc:
            record.update(state="submit_unresolved", error_type=type(exc).__name__, updated_at_utc=utc_now())
            save_record(record)
            raise
        task_id = result.get("task_id")
        if not isinstance(task_id, str) or not task_id:
            record.update(state="response_unresolved", updated_at_utc=utc_now())
            save_record(record)
            raise SystemExit("Tripo accepted no task id; inspect this attempt before retrying")
        record.update(state="submitted", task_id=task_id, submitted_at_utc=utc_now())
        save_record(record)
        print("submitted task_id=" + task_id, flush=True)

    task_id = record.get("task_id")
    if not isinstance(task_id, str) or not task_id:
        raise SystemExit("No saved task id; refusing to submit a duplicate")
    for _ in range(120):
        try:
            status = api_request("/tasks/" + task_id, key)
        except Exception as exc:
            record.update(state="status_check_unresolved", error_type=type(exc).__name__, checked_at_utc=utc_now())
            save_record(record)
            raise
        state = str(status.get("status", "unknown")).lower()
        record.update(state="running" if state in {"queued", "running", "processing"} else state,
                      last_status=state, checked_at_utc=utc_now())
        save_record(record)
        print("task_status=" + state, flush=True)
        if state in {"failed", "cancelled", "banned", "expired"}:
            raise SystemExit("Tripo task ended without an asset")
        if state in {"success", "completed"}:
            output = status.get("output") or {}
            model_url = output.get("model_url") or output.get("pbr_model") or output.get("model")
            render_url = output.get("rendered_image_url") or output.get("rendered_image") or output.get("preview")
            if isinstance(model_url, dict):
                model_url = model_url.get("url")
            if isinstance(render_url, dict):
                render_url = render_url.get("url")
            if not isinstance(model_url, str) or not isinstance(render_url, str):
                record.update(state="completed_missing_assets", output_keys=sorted(output.keys()))
                save_record(record)
                raise SystemExit("Tripo task completed but did not return model and render URLs")
            model_path = OUT / "voxel_institution_diorama.glb"
            if model_path.is_file():
                model_data = model_path.read_bytes()
                if not model_data.startswith(b"glTF"):
                    raise RuntimeError("Existing Tripo model failed GLB validation")
                model_bytes = len(model_data)
                model_sha = hashlib.sha256(model_data).hexdigest()
            else:
                model_bytes, model_sha, _ = download(model_url, model_path, (b"glTF",), 200 * 1024 * 1024)
            render_temp = OUT / "tripo_render.tmp"
            image_bytes, image_sha, image_magic = download(
                render_url, render_temp, (b"\x89PNG\r\n\x1a\n", b"\xff\xd8\xff", b"RIFF"), 50 * 1024 * 1024)
            image_format = "png" if image_magic.startswith(b"\x89PNG\r\n\x1a\n") else ("webp" if image_magic[:4] == b"RIFF" else "jpg")
            image_path = OUT / ("tripo_render." + image_format)
            render_temp.replace(image_path)
            record.update(
                state="completed",
                completed_at_utc=utc_now(),
                model_file=model_path.name,
                model_bytes=model_bytes,
                model_sha256=model_sha,
                render_file=image_path.name,
                render_bytes=image_bytes,
                render_sha256=image_sha,
                credits_consumed=status.get("credits_consumed"),
            )
            save_record(record)
            print(f"completed model_bytes={model_bytes} render_bytes={image_bytes} model_sha256={model_sha} render_sha256={image_sha}")
            return 0
        time.sleep(5)
    record.update(state="pending_check", checked_at_utc=utc_now())
    save_record(record)
    print("task still pending; task id is recorded; do not resubmit")
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
