#!/usr/bin/env python3
"""Build distributable .rbz packages with cross-platform forward-slash ZIP paths.

Usage: python3 scripts/build_rbz.py
"""

from pathlib import Path
import re
import zipfile

ROOT = Path(__file__).resolve().parent.parent
REG_DIR = ROOT / "registry_extension"
REG_ROOT = REG_DIR / "OpenSketchUp_Registry.rb"
REG_SUBDIR = REG_DIR / "OpenSketchUp_Registry"
DIST = ROOT / "dist"


def main() -> None:
    match = re.search(r"extension\.version\s*=\s*['\"]([^'\"]+)['\"]", REG_ROOT.read_text(encoding="utf-8"))
    if not match:
        raise RuntimeError(f"Could not find extension.version in {REG_ROOT}")
    version = match.group(1)

    DIST.mkdir(parents=True, exist_ok=True)
    rbz_path = DIST / f"OpenSketchUp_Registry_v{version}.rbz"

    files = [REG_ROOT] + sorted(p for p in REG_SUBDIR.rglob("*") if p.is_file())
    with zipfile.ZipFile(rbz_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for file_path in files:
            arcname = file_path.relative_to(REG_DIR).as_posix()
            zf.write(file_path, arcname)

    print(f"Built {rbz_path}")


if __name__ == "__main__":
    main()
