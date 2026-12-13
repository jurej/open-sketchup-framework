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

1. **A single self-contained helper file** (`src/open_sketchup_helpers.rb`) with the utilities every plugin needs — coordinated undo wrapping, selection filters, recursive geometry traversal, unit conversions, and Precision CAD HTML/input dialogs
2. **An official Precision CAD UI system** (`ui/`) — zero-dependency CSS tokens/components (`300px` high-density inspector layouts, Light & Dark themes) plus `<cad-number-input>` and `<cad-tooltip>` Web Components that work in SketchUp `HtmlDialog`, Vue 3, and React
3. **An optional registry extension** (`OpenSketchUp_Registry`) through which plugins can share capabilities, events, session state, transactions, and a Precision CAD themed UI Hub without defining a shared namespace themselves
4. **An AI context file** (`AGENTS.md`) that makes AI coding tools automatically generate clean, Extension Warehouse-compatible plugins with consistent CAD UIs

---

## Key Benefits

### For Plugin Creators & AI Vibe Coders
- **Higher-quality AI output on the first try** — Dropping `AGENTS.md` into your repo prevents the most common LLM SketchUp bugs (`model.entities` vs `model.active_entities`, missing undo operations, deprecated `UI::WebDialog`, global namespace pollution, GC-killed dialogs).
- **Zero setup friction** — No Bundler, no npm, no CLI build chain required. Copy one `.rb` file into your plugin folder (or start from `templates/plugin_template/`).
- **Extension Warehouse ready out of the box** — Enforces unique `AuthorName::PluginName` namespacing, root registration separation, `Sketchup.require`, `file_loaded?` guards, and proper `UI.menu("Extensions")` placement.

### For Experienced SketchUp Developers
- **Plugins can call each other's tools** — Expose pure `query.*` or command capabilities with keyword-argument contracts, broadcast transaction-safe events (flushed on commit, dropped on abort), and share session state without `AttributeDictionary` collisions.
- **No shared-library version conflicts** — Helpers are inlined into each plugin's own namespace, so Plugin A on v0.3 and Plugin B on v0.4 never break each other in SketchUp's shared Ruby runtime.
- **Cross-plugin undo coordination** — `Helpers.undo_wrap` tracks operation depth across plugins via the optional registry, so chained plugin actions collapse into **one clean `Ctrl+Z`** instead of corrupting nested `start_operation` calls.
- **Graceful standalone fallback** — Every registry helper degrades cleanly when `OpenSketchUp_Registry` is not installed or disabled, and `registry_when_ready` handles arbitrary load order or mid-session enabling.

### For SketchUp End Users
- **Cleaner UI and lower memory usage** — Plugins can mount lightweight panels into a single shared **Extensions → Open SketchUp Hub** window (one CEF browser process instead of one per plugin).
- **Predictable Undo & fewer conflicts** — Consistent menu placement, proper undo boundaries, and isolated namespaces mean fewer mysterious plugin clashes and BugSplats.

---

## How Plugins Call Each Other's Tools

When the optional `OpenSketchUp_Registry` extension is installed, any framework plugin can expose its tools as named capabilities and any other plugin can discover and call them — without hardcoding module names:

```ruby
# Plugin A exposes a tool:
Helpers.registry_register("query.faces.by_area",
  version: "1.0.0",
  parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)" },
  callable: method(:faces_by_area)
)

# Plugin B calls Plugin A's tool (with a local fallback if unavailable):
faces = if Helpers.registry_available?("query.faces.by_area")
  Helpers.registry_call("query.faces.by_area", min_area: 100, max_area: 5000)
else
  local_fallback(100, 5000)
end
```

- **See a working two-plugin demo:** [`examples/face_selector`](examples/face_selector) (provider) + [`examples/face_colorizer`](examples/face_colorizer) (consumer).
- **Opt-in by design:** Plugins only expose tools they explicitly register (arbitrary third-party plugins aren't automatically exposed unless they or a small bridge plugin register them). If the registry or target plugin isn't installed, the caller's local fallback runs seamlessly.

---

### The Key Constraint: Zero Friction

We know the SketchUp community. Many plugin creators are architects, designers, and hobbyists who use AI to generate code. They're not going to run `bundler`, clone Git repos, or configure package managers.

So this framework is designed to be:
- **A single .rb file** that gets copied into your plugin (fully self-contained)
- **Designed for Extension Warehouse** (proper namespacing, RBZ-ready, and no shared namespace exceptions in generated plugins)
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

**Problems**: Global method, hardcoded threshold, no input validation, menu in wrong place, can't be reused by other plugins.

### After (using Open SketchUp Framework v0.4.0)

```ruby
module JohnDoe
  module FaceSelector
    # Framework helpers are namespaced inside YOUR module (no conflicts)
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    # Pure query — no dialogs or selection side effects; safe inside transactions
    def self.faces_by_area(min_area:, max_area:)
      model = Sketchup.active_model
      return [] unless model

      Helpers.get_faces(model.active_entities).select do |f|
        f.area.between?(min_area, max_area)
      end
    end

    # UI command — selection is view state, not model data (no undo_wrap needed)
    def self.select_faces_by_area(min_area:, max_area:)
      model = Helpers.require_model
      return [] unless model

      matches = faces_by_area(min_area: min_area, max_area: max_area)
      Helpers.selection_set(model, matches)
      matches
    end

    # Register only when the optional registry extension is available
    def self.register_capabilities
      return true if @capabilities_registered
      return false unless defined?(OpenSketchUp::Registry)

      Helpers.registry_register("select.faces.by_area",
        version: "1.0.0",
        description: "Selects faces within an area range (sq inches).",
        parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)" },
        callable: method(:select_faces_by_area)
      )
      @capabilities_registered = true
    end

    register_capabilities
    Helpers.registry_when_ready { register_capabilities } unless @capabilities_registered

    # Proper menu placement
    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("Select Faces by Area...") do
        results = Helpers.input_dialog(
          title: "Select Faces by Area",
          prompts: ["Min Area (sq in)", "Max Area (sq in)"],
          defaults: [100.0, 10000.0]
        )
        if results
          select_faces_by_area(min_area: results[0].to_f, max_area: results[1].to_f)
        end
      end
      file_loaded(__FILE__)
    end
  end
end
```

**Better**: Properly namespaced, doesn't pollute Edit > Undo, reusable, discoverable by other plugins, correct menu placement, Extension Warehouse compatible.

---

## AI Prompt / System Instruction (For Web LLMs)

If using web-based AI tools (ChatGPT, Claude, Gemini), paste this snippet to enforce framework conventions:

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
├── .rubocop.yml                   # RuboCop-SketchUp configuration
├── src/
│   └── open_sketchup_helpers.rb   # The helper file (copy into your plugin)
├── ui/                            # Official Precision CAD Design System (v0.6.0)
│   ├── src/                       # Pure CSS tokens/components + cad-controls.js
│   ├── demo/index.html            # Interactive Kitchen Sink & Playground
│   └── docs/INTEGRATION.md        # SketchUp HtmlDialog, Vue 3, and React guides
├── registry_extension/            # Separately packaged optional registry extension
├── dist/
│   └── OpenSketchUp_Registry_v0.4.0.rbz  # Ready-to-install Registry package
├── scripts/
│   ├── build_rbz.py               # Cross-platform .rbz builder (Python)
│   ├── build_rbz.ps1              # Windows PowerShell .rbz builder
│   ├── new_plugin.py              # One-command plugin scaffolder (--ui, --rbz)
│   └── run_tests.rb               # Headless Minitest verification suite
├── examples/
│   ├── face_selector/             # Complete example: Select Faces by Area
│   ├── face_colorizer/            # Complete example: uses registry to find selector
│   └── cad_inspector/             # Complete example: 300px Precision CAD HtmlDialog
├── templates/
│   └── plugin_template/           # Skeleton to scaffold new plugins from
└── docs/
    ├── vision.md                  # Deeper architecture explanation
    ├── for-ai-coders.md           # Guide for AI-assisted development
    └── for-experienced-devs.md    # Guide for contributing to the framework
```

> **Installing the optional Registry extension:** In SketchUp, open **Extensions → Extension Manager → Install Extension** and select `dist/OpenSketchUp_Registry_v0.4.0.rbz`. Once installed, you can open the shared panel host from **Extensions → Open SketchUp Hub**.
>
> **Scaffolding a plugin with Precision CAD UI:** Run `python scripts/new_plugin.py YourName YourPlugin --ui --rbz` to generate a self-contained plugin with bundled `ui/cad-ui/` assets and a starter 300px `ui/dialog.html`, or preview [`ui/demo/index.html`](ui/demo/index.html) and [`examples/cad_inspector`](examples/cad_inspector).
>
> **Customize Your UI (Live Design Tweaker):** Open [`ui/demo/index.html`](ui/demo/index.html) directly in any browser (works over `file://`, no server required), tweak control height, corner radius, spacing, typography, and colors live against the 300px SketchUp preview, and click **Download `theme.css`** (or **Copy CSS**). Apply your custom look with `python scripts/new_plugin.py YourName YourPlugin --ui --theme theme.css`, drop `theme.css` into `YourPlugin/ui/cad-ui/theme.css`, or pass `theme_css:` to `Helpers.cad_dialog`.

---

## Design Principles

1. **Zero friction** — No CLI tools, no package managers, no complex setup
2. **Warehouse designed** — Respects Extension Warehouse requirements (proper namespacing, RBZ-ready, no namespace suppression required)
3. **Inline helpers** — Each plugin copies the helpers into its own namespace (no helper version conflicts)
4. **Opt-in registry** — A separately installed extension owns `OpenSketchUp::Registry`; generated plugins only reference it when available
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

### The Middleware Bus

For inter-plugin communication, the separately packaged Open SketchUp Registry extension owns the `OpenSketchUp::Registry` singleton — a lightweight middleware bus with five coordinated services. Generated plugins never define or reopen that namespace; they use optional helper adapters only when the registry is installed and enabled:

1. **Service registry** — plugins expose capabilities as discoverable, keyword-argument services. Multiple providers per capability are supported (`priority:` decides the default; `provider:` picks a specific one).
2. **Event bus** — semantic pub/sub topics (`Helpers.registry_emit` / `Helpers.registry_on`) replace fragile core observers. Events emitted inside a transaction are delivered only after it commits.
3. **Shared state** — a namespaced in-memory store (`Helpers.state_set` / `Helpers.state_get`) lets plugins exchange data without AttributeDictionary collisions.
4. **Transaction coordination** — a shared undo-operation depth counter means a plugin doing work inside another plugin's `undo_wrap` joins the same transaction instead of nesting `start_operation` calls. One user action = one clean Ctrl+Z.
5. **Panel host** — plugins mount lightweight HTML panels (`Helpers.register_panel`) into a single shared "Open SketchUp Hub" dialog — one CEF process instead of a browser window per plugin.

```ruby
# Register inside the load-order-safe register_capabilities method shown above
Helpers.registry_register("query.faces.by_area",
  version: "1.0.0",
  description: "Returns faces by area range (sq inches), without side effects",
  parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)" },
  callable: method(:faces_by_area)
)

# Discover and use — prefer pure query.* capabilities (no selection side effects)
if Helpers.registry_available?("query.faces.by_area")
  faces = Helpers.registry_call("query.faces.by_area", min_area: min_area, max_area: max_area)
end

# React to other plugins without tight coupling
Helpers.registry_on("material.faces_colored") { |payload| refresh_takeoff(payload[:count]) }
```

This is fully optional — plugins must preserve a local fallback and work when the separate registry extension is absent or disabled. `Helpers.registry_when_ready` retries the registration handshake until the registry appears, even if it is enabled mid-session via Extension Manager.

### Known Host Bug: The Incremental GC Crash (SketchUp 2026)

SketchUp 2026 embeds MRI Ruby 3.2.2 with incremental GC. While incremental
marking is mid-flight, almost any allocation can abort the entire VM:

```
[BUG] object allocation during garbage collection phase
```

The dying call is typically a write-barrier resurrection
(`rb_ary_resurrect` → `rb_wb_protected_newobj_of`) — object references pinned
on the machine stack by SketchUp's C++ embedding get resurrected mid-mark.
It is nondeterministic (it depends on where GC happens to be when your code
runs), fires during plugin loading in particular because allocation pressure
keeps marking almost constantly in progress, and it is **not a rescuable
Ruby exception** — it is a BugSplat.

Known trigger patterns to avoid in your plugin:

- **`ObjectSpace.each_object` with allocation inside the block** — even
  `array[i] = x` stores, `File.basename`, or SketchUp API getters that return
  strings. Entering `each_object` while marking is in progress also forces
  the pending marks to finish and can crash on its own.
- **`GC.start` / `GC.disable` "as a safety measure"** — both force
  in-progress marking to complete and hit the same assert. Counterproductive.
- **Heavy allocation inside startup-time `UI.start_timer` / observer
  callbacks** — rarer, but observed in the wild.

If you must scan `ObjectSpace`, the safe pattern is: gate on
`GC.latest_gc_info(:state) == :none`, allocate your result array *before* the
check, write into preallocated slots inside the block (zero allocation → GC
cannot start mid-iteration), and do all matching on the plain array
afterwards. For startup work, retry on a short `UI.start_timer` until the GC
reports idle. `ObjectSpace._id2ref(id)` is always safe — no iteration.

If you hit this in production, please report it to Trimble (SketchUp
Developer Forum / BugSplat): mention the `[BUG]` line, the embedded Ruby
version (`3.2.2 x64-mswin64_140`), the resurrect call path above, and your
trigger context. Several incremental-GC resurrection bugs were fixed upstream
after this patch level, so an embedded-Ruby update may resolve it.

---

## Current Status

**Framework Version: v0.4.0.** We're looking for:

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
All providers are kept. `registry_call` uses the highest-`priority` provider (ties: most recently registered wins), and callers can pick a specific one with `provider:`. `Helpers.registry_providers(id)` lists every implementation. Other plugins can still provide their own local fallback.

**Q: Can I use this with encrypted extensions?**
Yes. The helpers are part of your plugin code and get encrypted along with everything else if you publish to the Warehouse.

---

## License

MIT — use it however you want, in commercial or free plugins.
