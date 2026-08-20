# Open SketchUp Framework

**A shared foundation for SketchUp plugin development — designed for the AI coding era.**

---

## The Problem

If you've been in the SketchUp developer community lately, you've noticed something: dozens of new plugins appearing every week, many built with AI assistance. That's great! But there's a pattern emerging:

- **10 plugins that select faces by area** — each slightly different, none reusable
- **Every plugin reinvents** undo handling, input dialogs, and selection helpers
- **Plugins can't talk to each other** — if Plugin A already solved "get faces by orientation," Plugin B can't use that; it rebuilds from scratch
- **Quality varies wildly** — missing undo support, namespace pollution, menu conflicts

We're all building the same house, but everyone is making their own bricks from mud every single time.

## The Vision

**What if there was a shared set of building blocks that every SketchUp plugin could use?**

Not a heavy framework. Not something you need to install with command-line tools. Just:

1. **A small helper file** (~200 lines) with the utilities everyone needs — proper undo wrapping, selection filters, safe dialogs
2. **A simple convention** for how plugins declare what they can do, so others can discover and reuse capabilities
3. **An AI context file** that makes AI coding tools automatically generate better, compatible plugins

### The Key Constraint: Zero Friction

We know the SketchUp community. Many plugin creators are architects, designers, and hobbyists who use AI to generate code. They're not going to run `bundler`, clone Git repos, or configure package managers.

So this framework is designed to be:
- **A single .rb file** that gets copied into your plugin (fully self-contained)
- **Fully Extension Warehouse compatible** (proper namespacing, RBZ-ready)
- **AI-native** — your AI tool reads our conventions and generates conforming code automatically

---

## Quick Example: Before & After

### Before (typical AI-generated plugin)

```ruby
# No namespace, no undo safety, reinvents everything
def select_large_faces
  model = Sketchup.active_model
  faces = model.active_entities.grep(Sketchup::Face)
  big_faces = faces.select { |f| f.area > 10000 }
  model.selection.clear
  model.selection.add(big_faces)
end

UI.menu("Plugins").add_item("Select Large Faces") { select_large_faces }
```

**Problems**: Global method, no undo support, hardcoded threshold, no input validation, menu in wrong place, can't be reused by other plugins.

### After (using Open SketchUp Framework)

```ruby
module JohnDoe
  module FaceSelector
    # Framework helpers are namespaced inside YOUR module (no conflicts)
    module Helpers
      # ... (auto-included from Open SketchUp Framework)
    end

    def self.select_faces_by_area(min_area, max_area)
      model = Sketchup.active_model
      Helpers.undo_wrap(model, "Select Faces by Area") do
        faces = Helpers.get_faces(model.active_entities)
        matches = faces.select { |f| f.area.between?(min_area, max_area) }
        model.selection.clear
        model.selection.add(matches)
        matches
      end
    end

    # Register capability so other plugins can discover and use it
    Helpers.registry_register("select_faces_by_area",
      version: "1.0.0",
      callable: method(:select_faces_by_area)
    )

    # Proper menu placement
    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("Select Faces by Area...") do
        results = Helpers.input_dialog(
          title: "Select Faces by Area",
          prompts: ["Min Area (sq inches)", "Max Area (sq inches)"],
          defaults: [100, 10000]
        )
        select_faces_by_area(results[0].to_f, results[1].to_f) if results
      end
      file_loaded(__FILE__)
    end
  end
end
```

**Better**: Properly namespaced, undo-safe, reusable, discoverable by other plugins, correct menu placement, Extension Warehouse compatible.

---

## How It Works

### For AI Vibe Coders

1. Drop the `AGENTS.md` file into your project folder
2. Tell your AI: "Make me a SketchUp plugin that [does whatever]"
3. The AI reads `AGENTS.md` and automatically generates code that follows the framework conventions
4. You get a properly structured, Warehouse-compatible plugin with no extra effort

### For Experienced Developers

1. Use the helper utilities to stop reinventing common patterns
2. Register your plugin's capabilities so the ecosystem can build on your work
3. Contribute new helpers and conventions to the framework
4. Help shape the standard that the whole community uses

### For Plugin Users

1. Fewer conflicts between plugins
2. Consistent UI patterns (menus in the right place, proper undo support)
3. Plugins that work together instead of duplicating each other

---

## Repository Structure

```
open-sketchup-framework/
├── README.md                      # You are here
├── CONTRIBUTING.md                # How to get involved
├── AGENTS.md                      # AI context file (drop into your project)
├── src/
│   └── open_sketchup_helpers.rb   # The helper file (copy into your plugin)
├── examples/
│   ├── face_selector/             # Complete example: Select Faces by Area
│   └── face_colorizer/            # Complete example: uses registry to find selector
├── templates/
│   └── plugin_template/           # Skeleton to scaffold new plugins from
└── docs/
    ├── vision.md                  # Deeper architecture explanation
    ├── for-ai-coders.md           # Guide for AI-assisted development
    └── for-experienced-devs.md    # Guide for contributing to the framework
```

---

## Design Principles

1. **Zero friction** — No CLI tools, no package managers, no complex setup
2. **Warehouse compatible** — Passes rubocop-sketchup, proper namespacing, RBZ-ready
3. **Inline, not shared** — Each plugin copies the helpers into its own namespace (no version conflicts)
4. **Opt-in registry** — Plugins can optionally register capabilities for others to discover
5. **AI-native** — Conventions designed to be consumed by AI coding tools
6. **Community-governed** — Everyone can propose helpers, conventions, and capabilities

---

## Technical Approach

### Why "Copy Into Your Plugin" Instead of a Shared Library?

SketchUp runs all extensions in a **single Ruby runtime**. If two plugins depend on different versions of a shared library, one will break the other. The official SketchUp documentation explicitly warns against shared library extensions.

Our solution: the helper code is designed to be **copied into each plugin's namespace**. This means:
- No version conflicts between plugins
- Each plugin is fully self-contained (Warehouse requirement)
- Updates happen when you regenerate or update your plugin

### The Capability Registry

The one exception to "no shared state" is a lightweight global registry — a simple Ruby Hash:

```ruby
$open_sketchup_registry ||= {}
```

Plugins can optionally register what they provide, and other plugins can discover and use those capabilities. If the registry doesn't exist (because no framework-compatible plugins are loaded), plugins gracefully fall back to their own implementation.

This is fully optional — your plugin works fine without it.

---

## Current Status

**This project is in the proposal stage.** We're looking for:

- **Feedback** on the approach — does this solve problems you actually have?
- **Ideas** for what helpers should be in the core file
- **Experienced developers** who want to help shape the conventions
- **AI vibe coders** who want to test this with their workflow

---

## Get Involved

- **Star this repo** if you think this is worth pursuing
- **Open an issue** with ideas, concerns, or suggestions
- **Read [CONTRIBUTING.md](CONTRIBUTING.md)** for ways to help
- **Join the discussion** on the [SketchUp Developer Forum thread](#) *(link coming soon)*

---

## FAQ

**Q: Do I need to install anything?**
No. You copy one .rb file into your plugin folder, or let your AI tool do it automatically.

**Q: Will this break my existing plugins?**
No. The framework is entirely opt-in. Existing plugins continue working unchanged.

**Q: Is this endorsed by Trimble/SketchUp?**
No, this is a community initiative. But it follows all official Extension Warehouse requirements and best practices.

**Q: What if two plugins register the same capability?**
The first one to load "wins" the registry entry. Other plugins can still provide their own implementation as a fallback. We're exploring priority/preference systems for the future.

**Q: Can I use this with encrypted extensions?**
Yes. The helpers are part of your plugin code and get encrypted along with everything else if you publish to the Warehouse.

---

## License

MIT — use it however you want, in commercial or free plugins.
