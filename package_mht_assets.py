from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
root = Path(r'D:\shift-pixel')
assets = root / 'mht_assets'
zip_path = root / 'MHT原始图片素材包.zip'
with ZipFile(zip_path, 'w', ZIP_DEFLATED) as z:
    z.write(assets / 'manifest.tsv', 'manifest.tsv')
    z.write(root / '图片素材溯源.md', '图片素材溯源.md')
    for file in sorted(assets.iterdir()):
        if file.is_file() and file.name not in {'manifest.tsv', 'contact_sheet.jpg'}:
            z.write(file, f'images/{file.name}')
print(f'zip={zip_path} bytes={zip_path.stat().st_size} files={len(ZipFile(zip_path).namelist())}')
