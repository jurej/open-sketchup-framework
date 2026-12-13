# Guide for AI Vibe Coders

**You use AI (ChatGPT, Claude, Cursor, Copilot, etc.) to generate SketchUp plugins. This guide is for you.**

---

## What This Framework Does For You

When your AI knows about this framework (v0.4.0), it generates plugins that:

- Actually have **undo support** (so users can Ctrl+Z safely)
- Won't **break other plugins** (proper namespacing, no globals)
- Can be **published to the Extension Warehouse** (correct file structure and a single author namespace)
- Can optionally **talk to other plugins** through the separately installed Open SketchUp Registry extension
- Follow the same patterns as **professional developers**

All without you needing to learn Ruby.

---

## How to Use It

### Option 1: Drop AGENTS.md Into Your Project (Recommended)

1. Copy the `AGENTS.md` file from this repository into your project folder
2. If you use Cursor, Copilot, Windsurf, or similar IDE-based AI tools, the AI will automatically read it
3. Ask your AI: "Make me a SketchUp plugin that [does something]"
4. The AI generates a properly structured plugin following all conventions

That's it. No installation, no commands, no setup.

### Option 2: Paste Context Into ChatGPT/Claude

If you use a web-based AI (not an IDE), paste this before your request:

```text
You are an expert SketchUp Ruby Extension developer following the Open SketchUp Framework v0.4.0 standards:
1. Always namespace everything in AuthorName::PluginName (never top-level globals or monkey-patching).
2. Follow Extension Warehouse structure: root Plugins/AuthorName_PluginName.rb (metadata only) and Plugins/AuthorName_PluginName/main.rb.
3. Use Sketchup.require without file extensions.
4. Wrap every model modification in Helpers.undo_wrap(model, "Operation Name") — but never selection changes.
5. Optionally use Helpers.registry_register / Helpers.registry_call when the separate Open SketchUp Registry extension is available; never define or reopen OpenSketchUp in another extension.
6. Guard all UI menus with `unless file_loaded?(__FILE__)` / `file_loaded(__FILE__)` under UI.menu("Extensions").
7. Validate active model and selection before performing actions.
8. Use model.active_entities (NOT model.entities) so tools work inside groups/components.
9. Capability contracts use keyword arguments only; register pure queries as query.*.
10. Use Precision CAD UI (`ui/`) via `Helpers.html_dialog(file: ...)` or `Helpers.cad_dialog(body: ...)` — never `UI::WebDialog` and never `<script type="module">` over `file://`.
```

For even better results, paste the full `AGENTS.md` content.

### Option 3: Include the Helpers File

If you want the utility functions:
1. Copy `src/open_sketchup_helpers.rb` into your plugin's support folder
2. Rename the outer module to match your namespace
3. Tell your AI: "Use the Helpers module for undo wrapping, selection, geometry, and dialogs"

### Option 4: Include the Precision CAD UI System (`ui/`)

If your plugin needs a rich sidebar or parameter panel:
1. Run `python scripts/new_plugin.py YourName YourPlugin --ui` (or copy `ui/src/` into `YourPlugin/ui/cad-ui/`)
2. Open it with `Helpers.html_dialog(title: "...", file: File.join(__dir__, "ui", "dialog.html"), width: 300, height: 480)` — or use `Helpers.cad_dialog(title: "...", body: "...")` for quick inline HTML
3. See [`examples/cad_inspector`](../examples/cad_inspector) and [`ui/docs/INTEGRATION.md`](../ui/docs/INTEGRATION.md) for complete templates

---

## Common Requests and How to Phrase Them

Here are prompts that work well with the framework context:

### "Select entities by property"
> "Make a SketchUp plugin that selects all faces with area greater than 1 square meter.
> Use the Open SketchUp Framework conventions from AGENTS.md."

### "Color/paint entities"
> "Make a SketchUp plugin that colors faces based on their orientation (normal direction).
> North-facing = blue, south = red, east/west = green."

### "Export data"
> "Make a SketchUp plugin that exports all component names and their volumes to a CSV file."

### "Create geometry"
> "Make a SketchUp plugin that creates a grid of boxes based on user input (rows, columns, spacing)."

---

## What Your Generated Plugin Should Look Like

A properly generated plugin has this structure:

```
YourName_PluginName.rb              ← Registration file (5-20 lines)
YourName_PluginName/
├── main.rb                         ← Your plugin logic
└── open_sketchup_helpers.rb        ← Helpers (optional but recommended)
```

### The Registration File (YourName_PluginName.rb)

```ruby
require 'sketchup'
require 'extensions'

module YourName
  module PluginName
    EXTENSION = SketchupExtension.new(
      "Plugin Display Name",
      File.join("YourName_PluginName", "main")
    )
    EXTENSION.version     = "1.0.0"
    EXTENSION.creator     = "Your Name"
    EXTENSION.description = "What it does."

    Sketchup.register_extension(EXTENSION, true)
  end
end
```

### The Main File (YourName_PluginName/main.rb)

```ruby
module YourName
  module PluginName
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    def self.do_the_thing
      model = Helpers.require_model
      return unless model

      Helpers.undo_wrap(model, "Do The Thing") do
        # ... your logic ...
      end
    end

    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("Do The Thing") { do_the_thing }
      file_loaded(__FILE__)
    end
  end
end
```

---

## Troubleshooting

### "My plugin doesn't show up in SketchUp"
- Make sure the root .rb file is in the `Plugins/` folder
- Make sure the support folder has the **exact same name** (minus .rb)
- Check the Ruby Console (Window > Ruby Console) for error messages

### "Undo doesn't work"
- Make sure ALL model modifications are inside `Helpers.undo_wrap`
- Don't put UI interactions (dialogs) inside the undo block

### "It conflicts with another plugin"
- Make sure your module name is unique (use your full name, not initials)
- Make sure you're not defining anything at the top level

### "The Extension Warehouse rejected my plugin"
- Check that you only have one root author module
- Check that the root .rb file only registers the extension
- Run `rubocop-sketchup` if you have Ruby installed (optional)

---

## FAQ

**Q: Do I need to know Ruby?**
No. Your AI handles the Ruby. You just describe what you want.

**Q: Do I need to install anything?**
No for standalone plugins. Install the optional Open SketchUp Registry extension only if you want cross-plugin capability discovery.

**Q: What if my AI ignores the conventions?**
Paste the relevant section of AGENTS.md directly into your prompt, or say "Follow the Open SketchUp Framework conventions."

**Q: Can I sell plugins made with this?**
Yes. The framework is MIT licensed — use it however you want.
