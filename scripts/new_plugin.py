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
import shutil
import zipfile

ROOT = Path(__file__).resolve().parent.parent
TEMPLATE_DIR = ROOT / "templates" / "plugin_template"
HELPERS_SRC = ROOT / "src" / "open_sketchup_helpers.rb"
UI_SRC_DIR = ROOT / "ui" / "src"
UI_ASSET_FILES = ("tokens.css", "base.css", "components.css", "index.css", "cad-controls.js")
IDENT_RE = re.compile(r"^[A-Z][A-Za-z0-9]*$")


def humanize_camel(name: str) -> str:
    return re.sub(r"(?<!^)(?=[A-Z])", " ", name)


def build_namespaced_helpers(author: str, plugin: str) -> str:
    lines = HELPERS_SRC.read_text(encoding="utf-8").splitlines()
    start = lines.index("module OpenSketchUpHelpers") + 1
    body = lines[start:-1]
    version_match = re.search(r'VERSION\s*=\s*"([^"]+)"', "\n".join(lines))
    version = version_match.group(1) if version_match else "0.4.0"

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


def build_ui_dialog_html(display_name: str, has_theme: bool = False) -> str:
    theme_link = '\n  <link rel="stylesheet" href="cad-ui/theme.css" />' if has_theme else ""
    return f"""<!DOCTYPE html>
<html lang="en" data-theme="light">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>{display_name}</title>
  <link rel="stylesheet" href="cad-ui/tokens.css" />
  <link rel="stylesheet" href="cad-ui/base.css" />
  <link rel="stylesheet" href="cad-ui/components.css" />{theme_link}
  <script defer src="cad-ui/cad-controls.js"></script>
</head>
<body>
  <div class="cad-panel" style="height: 100vh; border: 0; border-radius: 0;">
    <div class="cad-panel__header">
      <span>{display_name}</span>
      <button type="button" id="theme-btn" class="cad-btn cad-btn--sm">Dark</button>
    </div>

    <div class="cad-panel__body">
      <details class="cad-section" open>
        <summary>Parameters</summary>
        <div class="cad-section__content">
          <div class="cad-inspector-row">
            <label class="cad-inspector-label" for="param-distance">Distance</label>
            <cad-number-input id="param-distance" value="250" unit="mm" min="1" max="10000" step="10" decimals="0"></cad-number-input>
          </div>
          <div class="cad-inspector-row">
            <label class="cad-inspector-label" for="param-segments">Segments</label>
            <cad-number-input id="param-segments" value="1" min="1" max="64" step="1" decimals="0"></cad-number-input>
          </div>
        </div>
      </details>
    </div>

    <div class="cad-panel__footer">
      <button type="button" class="cad-btn" id="cancel-btn">Cancel</button>
      <button type="button" class="cad-btn cad-btn--primary" id="apply-btn">Apply</button>
    </div>
  </div>

  <script>
    (function () {{
      var root = document.documentElement;
      var themeBtn = document.getElementById('theme-btn');
      themeBtn.addEventListener('click', function () {{
        var next = root.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
        root.setAttribute('data-theme', next);
        themeBtn.textContent = next === 'dark' ? 'Light' : 'Dark';
      }});

      document.getElementById('cancel-btn').addEventListener('click', function () {{
        if (window.sketchup && window.sketchup.cancel) {{
          window.sketchup.cancel();
        }}
      }});

      document.getElementById('apply-btn').addEventListener('click', function () {{
        var payload = {{
          distance_mm: document.getElementById('param-distance').valueAsNumber,
          segments: document.getElementById('param-segments').valueAsNumber
        }};
        if (window.sketchup && window.sketchup.apply) {{
          window.sketchup.apply(JSON.stringify(payload));
        }}
      }});
    }})();
  </script>
</body>
</html>
"""


def build_ui_main_rb(author: str, plugin: str, display_name: str) -> str:
    return f"""# {author}_{plugin}/main.rb
# ============================================================================
# Main entry point with Precision CAD HtmlDialog UI.
# ============================================================================

require "json"

module {author}
  module {plugin}

    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    def self.show_dialog
      if @dialog && @dialog.visible?
        @dialog.bring_to_front
        return @dialog
      end

      @dialog = Helpers.html_dialog(
        title: "{display_name}",
        file: File.join(__dir__, "ui", "dialog.html"),
        width: 300,
        height: 480,
        min_width: 260,
        max_width: 440,
        callbacks: {{
          "apply" => lambda {{ |json_str|
            params = JSON.parse(json_str.to_s)
            apply_params(
              distance_mm: params["distance_mm"].to_f,
              segments: params["segments"].to_i
            )
          }},
          "cancel" => -> {{ @dialog&.close }}
        }}
      )
    end

    def self.apply_params(distance_mm:, segments:)
      model = Helpers.require_model
      return unless model

      Helpers.undo_wrap(model, "{display_name}") do
        # TODO: Apply distance_mm (#{{distance_mm}}) and segments (#{{segments}})
        puts "{plugin}: Applied distance_mm=#{{distance_mm}}, segments=#{{segments}}"
      end
    end

    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("{display_name}...") do
        show_dialog
      end
      file_loaded(__FILE__)
    end

  end
end
"""


def main() -> None:
    parser = argparse.ArgumentParser(description="Scaffold a SketchUp plugin.")
    parser.add_argument("author", help="Author namespace in PascalCase (e.g. StudioArch)")
    parser.add_argument("plugin", help="Plugin namespace in PascalCase (e.g. WallTagger)")
    parser.add_argument("--display-name", help="Human-readable plugin name")
    parser.add_argument("--creator", help="Creator name for extension metadata")
    parser.add_argument("--description", default="SketchUp extension built with Open SketchUp Framework.")
    parser.add_argument("--out", default=".", help="Output directory (default: current directory)")
    parser.add_argument("--ui", action="store_true", help="Bundle Precision CAD UI assets and starter HtmlDialog")
    parser.add_argument("--theme", help="Optional custom theme.css exported from ui/demo/index.html (used with --ui)")
    parser.add_argument("--rbz", action="store_true", help="Also package an .rbz archive")
    args = parser.parse_args()

    for label, val in [("author", args.author), ("plugin", args.plugin)]:
        if not IDENT_RE.match(val):
            raise SystemExit(f"Error: {label} '{val}' must be PascalCase alphanumeric (e.g. StudioArch).")

    theme_src: Path | None = None
    if args.theme:
        if not args.ui:
            raise SystemExit("Error: --theme requires --ui.")
        theme_src = Path(args.theme).resolve()
        if not theme_src.is_file():
            raise SystemExit(f"Error: theme file not found: {theme_src}")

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

    # main.rb (plus optional Precision CAD UI bundle)
    main_file = support_dir / "main.rb"
    if args.ui:
        cad_ui_dir = support_dir / "ui" / "cad-ui"
        cad_ui_dir.mkdir(parents=True, exist_ok=True)
        for asset in UI_ASSET_FILES:
            shutil.copy2(UI_SRC_DIR / asset, cad_ui_dir / asset)
        if theme_src is not None:
            shutil.copy2(theme_src, cad_ui_dir / "theme.css")
        dialog_file = support_dir / "ui" / "dialog.html"
        dialog_file.write_text(build_ui_dialog_html(display_name, has_theme=theme_src is not None), encoding="utf-8")
        main_file.write_text(build_ui_main_rb(args.author, args.plugin, display_name), encoding="utf-8")
    else:
        main_tpl = (TEMPLATE_DIR / "AuthorName_PluginName" / "main.rb").read_text(encoding="utf-8")
        main_code = (
            main_tpl.replace("AuthorName_PluginName", base_name)
            .replace("AuthorName", args.author)
            .replace("PluginName", args.plugin)
            .replace("Plugin Display Name", display_name)
        )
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
