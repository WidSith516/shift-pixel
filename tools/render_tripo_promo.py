from __future__ import annotations

import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parent.parent
ART_DIR = ROOT / "deliverables" / "EvoMeme_Tripo_TitleArt_20261130"
RENDER = ART_DIR / "tripo_render.webp"
MENU_TARGET = ROOT / "prototype" / "art" / "branding" / "title_diorama.jpg"
BLACK_FONT = ROOT / "prototype" / "fonts" / "NotoSansSC-Black.ttf"
REGULAR_FONT = ROOT / "prototype" / "fonts" / "NotoSansSC-Regular.ttf"
BG = (18, 27, 30)
GRID = (35, 50, 51)
PAPER = (232, 232, 220)
MUTED = (160, 178, 174)
AMBER = (220, 185, 125)


def font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(path), size=size)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def new_canvas(width: int, height: int) -> Image.Image:
    image = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(image)
    # Restrained architectural drawing lines establish a measured, institutional space.
    grid_left = int(width * 0.42)
    step = max(36, width // 24)
    for x in range(grid_left, width, step):
        draw.line((x, 0, x, height), fill=GRID, width=1)
    for y in range(step // 2, height, step):
        draw.line((grid_left, y, width, y), fill=GRID, width=1)
    draw.line((grid_left, int(height * 0.82), width, int(height * 0.82)), fill=(68, 91, 87), width=2)
    draw.polygon(
        [(grid_left, int(height * 0.82)), (width, int(height * 0.78)), (width, height), (grid_left, height)],
        fill=(14, 22, 25),
    )
    return image


def load_pixelated_render() -> Image.Image:
    source = Image.open(RENDER).convert("RGBA")
    bounds = source.getbbox()
    if bounds is None:
        raise RuntimeError("Tripo render is transparent")
    source = source.crop(bounds)
    target = 384
    scale = min(target / source.width, target / source.height)
    size = (max(1, round(source.width * scale)), max(1, round(source.height * scale)))
    source = source.resize(size, Image.Resampling.LANCZOS)
    rgb = ImageOps.posterize(source.convert("RGB"), 5)
    source = Image.merge("RGBA", (*rgb.split(), source.getchannel("A")))
    return source.resize((source.width * 2, source.height * 2), Image.Resampling.NEAREST)


def place_model(canvas: Image.Image, model: Image.Image, box: tuple[int, int, int, int]) -> None:
    x, y, width, height = box
    scale = min(width / model.width, height / model.height)
    size = (round(model.width * scale), round(model.height * scale))
    resized = model.resize(size, Image.Resampling.NEAREST)
    at = (x + (width - size[0]) // 2, y + (height - size[1]) // 2)
    canvas.paste(resized, at, resized)


def text(draw: ImageDraw.ImageDraw, xy: tuple[int, int], value: str, size: int, color: tuple[int, int, int], heavy: bool = False) -> None:
    draw.text(xy, value, font=font(BLACK_FONT if heavy else REGULAR_FONT, size), fill=color, stroke_width=0)


def save_jpeg(image: Image.Image, path: Path, quality: int = 90) -> None:
    if path.exists():
        raise FileExistsError(f"Refusing to overwrite existing art: {path}")
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="JPEG", quality=quality, optimize=True, progressive=True, subsampling=0)


def main() -> None:
    for path in (RENDER, BLACK_FONT, REGULAR_FONT):
        if not path.is_file():
            raise SystemExit(f"Required art input is missing: {path}")
    if MENU_TARGET.exists():
        raise SystemExit(f"Refusing to overwrite existing menu art: {MENU_TARGET}")

    model = load_pixelated_render()
    menu = new_canvas(1600, 900)
    place_model(menu, model, (675, 0, 925, 850))
    save_jpeg(menu, MENU_TARGET, 89)

    cover = menu.copy()
    draw = ImageDraw.Draw(cover)
    draw.rectangle((72, 156, 78, 326), fill=AMBER)
    text(draw, (104, 154), "SHIFT  /  01", 22, MUTED, True)
    text(draw, (98, 222), "耗竭线", 100, PAPER, True)
    text(draw, (104, 354), "EXHAUSTION LINE", 34, AMBER, True)
    draw.line((104, 426, 570, 426), fill=(81, 113, 107), width=2)
    text(draw, (104, 465), "班次会结束，后果仍在继续。", 32, PAPER)
    text(draw, (104, 522), "封闭设施管理与交班推演", 24, MUTED)
    text(draw, (104, 778), "岗位  /  配给  /  证据", 22, AMBER)
    text(draw, (104, 823), "可玩原型  ·  Windows 本地双模型版 / Web 规则演示版", 17, MUTED)
    save_jpeg(cover, ART_DIR / "cover_16x9.jpg", 91)

    square = new_canvas(1080, 1080)
    place_model(square, model, (72, 0, 936, 720))
    draw = ImageDraw.Draw(square)
    draw.rectangle((72, 756, 78, 1002), fill=AMBER)
    text(draw, (104, 748), "耗竭线", 82, PAPER, True)
    text(draw, (110, 850), "EXHAUSTION LINE", 28, AMBER, True)
    text(draw, (110, 916), "班次会结束，后果仍在继续。", 25, PAPER)
    text(draw, (110, 968), "岗位  /  配给  /  证据", 20, MUTED)
    save_jpeg(square, ART_DIR / "social_square.jpg", 90)

    portrait = new_canvas(1080, 1350)
    place_model(portrait, model, (40, 0, 1000, 860))
    draw = ImageDraw.Draw(portrait)
    draw.line((80, 900, 172, 900), fill=AMBER, width=5)
    text(draw, (80, 934), "耗竭线", 88, PAPER, True)
    text(draw, (86, 1040), "EXHAUSTION LINE", 29, AMBER, True)
    text(draw, (86, 1110), "班次会结束，后果仍在继续。", 27, PAPER)
    text(draw, (86, 1172), "一座封闭设施的资源、岗位与交班记录。", 21, MUTED)
    text(draw, (86, 1260), "可玩管理模拟原型", 20, AMBER)
    save_jpeg(portrait, ART_DIR / "social_portrait.jpg", 90)

    manifest = {
        "provider": "Tripo API v3",
        "source_model": "P2-20260801",
        "source_model_file": "voxel_institution_diorama.glb",
        "source_render_file": RENDER.name,
        "menu_background": MENU_TARGET.relative_to(ROOT).as_posix(),
        "visual_treatment": "transparent Tripo render, limited palette, nearest-neighbor voxel-like raster finish, flat editorial typography",
        "generated_at_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "assets": [],
    }
    for path in (MENU_TARGET, ART_DIR / "cover_16x9.jpg", ART_DIR / "social_square.jpg", ART_DIR / "social_portrait.jpg"):
        manifest["assets"].append({
            "path": path.relative_to(ROOT).as_posix(),
            "bytes": path.stat().st_size,
            "sha256": sha256(path),
            "dimensions": Image.open(path).size,
        })
    manifest_path = ART_DIR / "promotional_assets.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(manifest, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
