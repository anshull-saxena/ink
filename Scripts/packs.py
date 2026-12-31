#!/usr/bin/env python3
"""Stage immutable installer assets; never invoked by the installed app."""
import gzip
import hashlib
from pathlib import Path
import shutil
import sys
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
REV = '0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239'
PACKS = {
    'en': ('en-ru-uk', '78ab8bfdf294829dcc804ec9403283bb9ce4e69483ea59812c49ea5934b7ee69'),
    'hi': ('hi-mr-ur', '8b936c34c4aa1857425c016e5e304db87419129d3509835fd539ade5ddd4a133'),
}


def stage(code):
    name, checksum = PACKS[code]
    archive = ROOT / 'packs' / (code + '.tzf.gz')
    output = ROOT / 'dist' / 'Setup' / (code + '.tzf')
    output.parent.mkdir(parents=True, exist_ok=True)
    if not archive.is_file():
        if '--fetch' not in sys.argv:
            sys.exit(f'Missing {archive.name}. Run python3 Scripts/packs.py --fetch first.')
        archive.parent.mkdir(exist_ok=True)
        temp = archive.with_suffix('.part')
        url = f'https://huggingface.co/TelegramMessenger/TinyASR/resolve/{REV}/models/{name}.tzf.gz'
        with urllib.request.urlopen(url, timeout=90) as stream, temp.open('wb') as f:
            shutil.copyfileobj(stream, f)
        temp.replace(archive)
    with gzip.open(archive) as f:
        data = f.read(48 * 1024 * 1024)
    if hashlib.sha256(data).hexdigest() != checksum:
        sys.exit(f'Wrong {code} pack; remove {archive} and fetch again.')
    output.write_bytes(data)


if __name__ == '__main__':
    for name in ("LICENSE", "NOTICE.md"):
        (ROOT / "dist").mkdir(exist_ok=True)
        shutil.copyfile(ROOT / name, ROOT / "dist" / name)
    for lang in PACKS:
        stage(lang)
    for name in ('LICENSE', 'README.md'):
        shutil.copyfile(ROOT / 'vendor/tinyasr' / name, ROOT / 'dist' / ('TinyASR-' + name))
