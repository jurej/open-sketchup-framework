#!/usr/bin/env python3
"""Scaffold a new Open SketchUp Framework plugin from templates/plugin_template.

Usage:
  python3 scripts/new_plugin.py AuthorName PluginName [options]

Example:
  python3 scripts/new_plugin.py StudioArch WallTagger --display-name "Wall Tagger" --rbz
"""

import argparse
from pathlib import Path
import re
import zipfile

ROOT = Path(__file__).resolve().parent.parent
TEMPLATE_DIR = ROOT / "templates" / "plugin_template"
HELPERS_SRC = ROOT / "src" / "open_sketchup_helpers.rb"
IDENT_RE = re.compile(r"^[A-Z][A-Za-z0-9]*$")


def humanize_camel(name: str) -> str:
    return re.sub(r"(?<!^)(?=[A-Z])", " ", name)


def build_namespaced_helpers(author: str, plugin: str) -> str:
    lines = HELPERS_SRC.read_text(encoding="utf-8").splitlines()
    start = lines.index("module OpenSketchUpHelpers") + 1
    body = lines[start:-1]
    version_match = re.search(r'VERSION\s*=\s*"([^"]+)"', "\n".join(lines))
    version = version_match.group(1) if version_match else "0.3.0"

    header = [
        "# Open SketchUp Framework - Helpers Module",
        f"# Version: {version}",
        f"# Namespaced inside {author}::{plugin} to avoid conflicts with other plugins.",
        "#",
        "# This is a copy of src/open_sketchup_helpers.rb, wrapped in your namespace.",
        "# Each plugin gets its own copy — no shared library conflicts.",
        "",
        f"module {author}",
        f"  module {plugin}",
        "    module Helpers",
    ]
    indented = [("    " + line if line else "") for line in body]
    footer = ["    end", "  end", "end", ""]
    return "\n".join(header + indented + footer)


def main() -> None:
    parser = argparse.ArgumentParser(description="Scaffold a SketchUp plugin.")
    parser.add_argument("author", help="Author namespace in PascalCase (e.g. StudioArch)")
    parser.add_argument("plugin", help="Plugin namespace in PascalCase (e.g. WallTagger)")
    parser.add_argument("--display-name", help="Human-readable plugin name")
    parser.add_argument("--creator", help="Creator name for extension metadata")
    parser.add_argument("--description", default="SketchUp extension built with Open SketchUp Framework.")
    parser.add_argument("--out", default=".", help="Output directory (default: current directory)")
    parser.add_argument("--rbz", action="store_true", help="Also package an .rbz archive")
    args = parser.parse_args()

    for label, val in [("author", args.author), ("plugin", args.plugin)]:
        if not IDENT_RE.match(val):
            raise SystemExit(f"Error: {label} '{val}' must be PascalCase alphanumeric (e.g. StudioArch).")

    display_name = args.display_name or humanize_camel(args.plugin)
    creator = args.creator or humanize_camel(args.author)
    base_name = f"{args.author}_{args.plugin}"

    out_dir = Path(args.out).resolve() / base_name
    support_dir = out_dir / base_name
    support_dir.mkdir(parents=True, exist_ok=True)

    # Root registration file
    root_tpl = (TEMPLATE_DIR / "AuthorName_PluginName.rb").read_text(encoding="utf-8")
    root_code = (
        root_tpl.replace("AuthorName_PluginName", base_name)
        .replace("AuthorName", args.author)
        .replace("PluginName", args.plugin)
        .replace("Plugin Display Name", display_name)
        .replace("Your Name", creator)
        .replace("Brief description.", args.description)
    )
    root_file = out_dir / f"{base_name}.rb"
    root_file.write_text(root_code, encoding="utf-8")

    # main.rb
    main_tpl = (TEMPLATE_DIR / "AuthorName_PluginName" / "main.rb").read_text(encoding="utf-8")
    main_code = (
        main_tpl.replace("AuthorName_PluginName", base_name)
        .replace("AuthorName", args.author)
        .replace("PluginName", args.plugin)
        .replace("Plugin Display Name", display_name)
    )
    main_file = support_dir / "main.rb"
    main_file.write_text(main_code, encoding="utf-8")

    # Namespaced open_sketchup_helpers.rb
    helpers_file = support_dir / "open_sketchup_helpers.rb"
    helpers_file.write_text(build_namespaced_helpers(args.author, args.plugin), encoding="utf-8")

    print(f"Scaffolded plugin in {out_dir}")

    if args.rbz:
        rbz_path = out_dir / f"{base_name}_v1.0.0.rbz"
        files = [root_file] + sorted(p for p in support_dir.rglob("*") if p.is_file())
        with zipfile.ZipFile(rbz_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            for file_path in files:
                zf.write(file_path, file_path.relative_to(out_dir).as_posix())
        print(f"Built {rbz_path}")


if __name__ == "__main__":
    main()
