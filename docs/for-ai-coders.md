# Guide for AI Vibe Coders

**You use AI (ChatGPT, Claude, Cursor, Copilot, etc.) to generate SketchUp plugins. This guide is for you.**

---

## What This Framework Does For You

When your AI knows about this framework, it generates plugins that:

- Actually have **undo support** (so users can Ctrl+Z)
- Won't **break other plugins** (proper namespacing)
- Can be **published to the Extension Warehouse** (correct file structure)
- Can **talk to other plugins** (capability registry)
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

```
I want you to generate a SketchUp Ruby plugin. Follow these rules:
- Wrap all code in a unique namespace module (Author::PluginName)
- Use a root .rb file for extension registration only
- Put all logic in a support folder with the same name
- Wrap model modifications in start_operation/commit_operation
- Place menus under Extensions, not Plugins
- Guard menu creation with file_loaded?/file_loaded
- Never define global methods, constants, or modify Ruby core classes
- Use Sketchup.require without file extensions
```

For even better results, paste the full AGENTS.md content.

### Option 3: Include the Helpers File

If you want the utility functions:
1. Copy `src/open_sketchup_helpers.rb` into your plugin's support folder
2. Rename the outer module to match your namespace
3. Tell your AI: "Use the Helpers module for undo wrapping, selection, and dialogs"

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
- Check that you only have one root module
- Check that the root .rb file only registers the extension
- Run `rubocop-sketchup` if you have Ruby installed (optional)

---

## FAQ

**Q: Do I need to know Ruby?**
No. Your AI handles the Ruby. You just describe what you want.

**Q: Do I need to install anything?**
No. Just drop AGENTS.md into your project folder and your AI reads it.

**Q: What if my AI ignores the conventions?**
Paste the relevant section of AGENTS.md directly into your prompt, or say "Follow the Open SketchUp Framework conventions."

**Q: Can I sell plugins made with this?**
Yes. The framework is MIT licensed — use it however you want.
