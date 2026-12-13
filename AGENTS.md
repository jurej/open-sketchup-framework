# Open SketchUp Framework - AI Coding Guidelines
# Framework Version: 0.4.0

When generating SketchUp Ruby plugins, follow these conventions to produce
high-quality, compatible, and reusable extensions designed for Extension Warehouse review.

## File Structure (Extension Warehouse Compatible)

Every plugin must follow this structure:

```
Plugins/
├── AuthorName_PluginName.rb          # Root registration file (metadata only)
└── AuthorName_PluginName/            # Support folder (all logic goes here)
    ├── main.rb                       # Plugin entry point
    ├── open_sketchup_helpers.rb      # Framework helpers (copy from src/)
    └── ... (other files)
```

## Namespace Rules (CRITICAL)

All code MUST be wrapped in the author's unique namespace module. Never define
anything at the global/top level.

```ruby
module AuthorName
  module PluginName
    # ALL plugin code goes inside here
  end
end
```

- Use the developer's company name, full name, or unique identifier as AuthorName
- Never use short initials (too likely to clash)
- Never define global methods, constants, or variables (no `$global_vars`)
- Never monkey-patch Ruby core classes or SketchUp API classes

## Root Registration File Pattern

The root .rb file (in the Plugins/ folder) should ONLY register the extension:

```ruby
# AuthorName_PluginName.rb
require 'sketchup'
require 'extensions'

module AuthorName
  module PluginName
    EXTENSION = SketchupExtension.new(
      "Plugin Display Name",
      File.join("AuthorName_PluginName", "main")
    )
    EXTENSION.version     = "1.0.0"
    EXTENSION.creator     = "Author Name"
    EXTENSION.description = "Brief description of what this plugin does."
    EXTENSION.copyright   = "2026, Author Name"

    Sketchup.register_extension(EXTENSION, true)
  end
end
```

## Main Entry Point Pattern

The main.rb file in the support folder contains the actual logic:

```ruby
# AuthorName_PluginName/main.rb
module AuthorName
  module PluginName
    # Load helpers (namespaced inside this module)
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    # Plugin implementation goes here...

    # Menu registration (only once)
    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("Plugin Display Name") do
        # ... action ...
      end
      file_loaded(__FILE__)
    end
  end
end
```

## Using Framework Helpers

Include the helpers module inside your namespace (`AuthorName::PluginName::Helpers`). Key utilities:

### Undo Operations (ALWAYS use this for model modifications)
```ruby
Helpers.undo_wrap(model, "Operation Name", disable_ui: true, transparent: false) do
  # All model modifications go here
  # Automatically commits on success, aborts on error, logs backtrace, and alerts user
end
```

- Re-entrant & cross-plugin coordinated: if another framework plugin already has an
  operation open on this model, `undo_wrap` joins it instead of nesting
  `model.start_operation` (nesting corrupts the outer transaction).
- Do NOT wrap selection changes (`model.selection.*`) — they are view state, not
  model data, and wrapping them adds a junk entry to Edit > Undo.
- Prefer `next` over `return` inside the block; a `return` unwinds the method
  (undo_wrap detects this and still commits, but `next` is clearer).

### Entity Retrieval
```ruby
faces = Helpers.get_faces(model.active_entities)
edges = Helpers.get_edges(model.active_entities, recursive: true)
groups = Helpers.get_groups(model.active_entities)
components = Helpers.get_components(model.active_entities)
```

### Selection
```ruby
Helpers.selection_set(model, matching_entities)
faces_in_selection = Helpers.selection_filter(model, Sketchup::Face)
```

### Geometry & Bounds
```ruby
center_point = Helpers.bounds_center(entity)
width, height, depth = Helpers.bounds_dimensions(entity)
```

### Units & Conversions
```ruby
inches = Helpers.to_inches(2500) # 2500mm to inches
mm = Helpers.to_mm(inches)
len = Helpers.parse_length("250mm", default: 0.0)   # Respects model units
text = Helpers.format_length(len)                    # Formats in model units
area_text = Helpers.format_area(face.area, unit: :sq_m) # e.g. "12.5 m²"
```

### Input Dialogs
```ruby
results = Helpers.input_dialog(
  title: "My Dialog",
  prompts: ["Width (mm)", "Height (mm)", "Material"],
  defaults: [1000.0, 500.0, "Wood"],
  lists: [nil, nil, "Wood|Steel|Concrete"]
)
return unless results  # User cancelled
# NOTE: results are STRINGS — convert them:
width, height, material = results[0].to_f, results[1].to_f, results[2]
```

### HTML Dialogs & Precision CAD UI System (`ui/`) (SketchUp 2017+)
For anything beyond a few text fields, use `Helpers.html_dialog` or `Helpers.cad_dialog` — NEVER the
deprecated `UI::WebDialog`. Always escape model/entity names with `Helpers.escape_html`.

The framework ships the **Precision CAD Design System (`ui/src/`)** so plugins share crisp, compact (`26px` control height), light/dark-themed inspector UIs without writing custom CSS:

1. **File-based dialog (`Helpers.html_dialog(file: ...)` — recommended for full UIs):**
   Scaffold with `python scripts/new_plugin.py AuthorName PluginName --ui` to bundle `ui/cad-ui/` into your plugin folder (`tokens.css`, `base.css`, `components.css`, `cad-controls.js`). Load `dialog.html` with standard `<link>` and `<script defer>` (NEVER `<script type="module">` over `file://`, which Chromium blocks with CORS errors):
   ```ruby
   Helpers.html_dialog(
     title: "Wall Inspector",
     file: File.join(__dir__, "ui", "dialog.html"),
     width: 300,
     height: 500,
     min_width: 260,
     callbacks: {
       "apply" => ->(json_str) { apply_params(JSON.parse(json_str)) },
       "cancel" => -> { @dialog&.close }
     }
   )
   ```
2. **Inline HTML dialog (`Helpers.cad_dialog` — zero separate `.html` file):**
   `Helpers.cad_dialog` reads and inlines `tokens.css`, `base.css`, `components.css`, and `cad-controls.js` directly into `<style>` / `<script>` so `set_html` (`about:blank`) works without broken `@import` or relative `<link>` paths:
   ```ruby
   safe_name = Helpers.escape_html(entity.name)
   body = <<~HTML
     <div class="cad-panel" style="height:100vh; border:0; border-radius:0;">
       <div class="cad-panel__header"><span>#{safe_name}</span></div>
       <div class="cad-panel__body">
         <div class="cad-inspector-row">
           <span class="cad-inspector-label">Offset</span>
           <cad-number-input id="offset" value="150" unit="mm" step="10"></cad-number-input>
         </div>
       </div>
       <div class="cad-panel__footer">
         <button class="cad-btn cad-btn--primary"
           onclick="sketchup.osf_callback(document.getElementById('offset').valueAsNumber)">Apply</button>
       </div>
     </div>
   HTML
   Helpers.cad_dialog(title: "Offset", body: body) { |val| do_offset(val.to_f) }
   ```
3. **Shared Hub panels (`Helpers.register_panel`)**:
   The Open SketchUp Hub (`OpenSketchUp_Registry` v0.4.0+) automatically loads the Precision CAD UI CSS and Web Components, so panels registered via `Helpers.register_panel` can directly use `.cad-*` classes and `<cad-number-input>` / `<cad-tooltip>` (just remember `<script>` tags inside Hub panel HTML do not execute; use `onclick="OSFHub.send('panel.id', {...})"`).

**Precision CAD UI Component Cheat Sheet:**
- **Layout:** `.cad-panel` (`__header`, `__body`, `__footer`), `.cad-inspector-row` + `.cad-inspector-label`, `<details class="cad-section" open>`, `.cad-divider`
- **Actions & Tabs:** `.cad-btn` (`--primary`, `--ghost`, `--danger`, `--sm`, `--icon`), `.cad-btn-group` (`.is-active`), `.cad-tabs` + `.cad-tab` + `.cad-tab-panel`
- **Inputs:** `<cad-number-input value="240" unit="mm" min="0" max="5000" step="10" decimals="0">` (supports typing + horizontal drag-scrubbing; fires `input` & `change`; read `.valueAsNumber`), `.cad-input`, `.cad-select`, `.cad-checkbox`, `.cad-toggle`, `.cad-slider`, `.cad-vec3` (`.cad-vec3__axis--x/y/z`)
- **Feedback & Data:** `<cad-tooltip text="..." shortcut="...">`, `.cad-notice` (`--info`, `--warning`, `--danger`, `--success`), `.cad-badge`, `.cad-table-wrap` + `.cad-table` (`.is-num`), `.cad-kv-list`, `.cad-empty`, `.cad-progress`
- **Custom Themes (`theme.css`):** Developers can customize tokens in `ui/demo/index.html` and export `theme.css` (pass `--theme theme.css` to `new_plugin.py --ui`, place at `ui/cad-ui/theme.css` for `Helpers.cad_dialog` auto-loading, or pass `theme_css:` to `Helpers.cad_dialog`).
- **UI Gotchas:** Never put `Helpers.html_dialog` / `Helpers.cad_dialog` inside `Helpers.undo_wrap` (open dialogs only inside the action callback). Keep `<html data-theme="light">` as default for SketchUp blending.

### Material/Color & Tags (Layers)
```ruby
Helpers.apply_color(model, faces, [255, 0, 0])  # RGB array
Helpers.apply_color(model, faces, "Red")         # Color name

# SketchUp UI calls them "Tags", but the Ruby API uses model.layers / entity.layer=
Helpers.assign_tag(model, faces, "Walls")        # Creates tag if missing
```

### Persistent Plugin Settings
```ruby
# Automatically namespaced to your plugin & JSON-encoded (safe on Windows & macOS)
Helpers.write_setting("last_width_mm", 250.0)
width = Helpers.read_setting("last_width_mm", default: 100.0)
```

### Capability Registry (Inter-Plugin Communication)
The optional Open SketchUp Registry extension provides `OpenSketchUp::Registry` — a shared middleware bus offering capabilities (RPC), events (pub/sub), shared state, coordinated undo transactions, and a shared panel host. Generated plugins must never define or reopen `OpenSketchUp`; use the helper adapters only when the separate registry extension is available, and always preserve a local fallback:

```ruby
# Capability methods MUST use keyword arguments — positional args break when
# two implementations disagree on order.
def self.register_capabilities
  return true if @capabilities_registered
  return false unless defined?(OpenSketchUp::Registry)

  Helpers.registry_register("query.faces.by_area",
    version: "1.0.0",
    description: "Returns faces by area range in sq inches, without side effects.",
    parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)" },  # documents the kwargs contract
    priority: 0,           # higher wins when several plugins provide the same capability
    callable: method(:my_method)          # provider name is inferred from the method's module
  )
  @capabilities_registered = true
end

register_capabilities
# Retries until the registry appears — covers late loading AND mid-session enabling:
Helpers.registry_when_ready { register_capabilities } unless @capabilities_registered

# Discover and use another plugin's capability (kwargs call):
if Helpers.registry_available?("query.faces.by_area")
  result = Helpers.registry_call("query.faces.by_area", min_area: min_area, max_area: max_area)
else
  # Graceful fallback if other plugin is not installed
  result = fallback_method(min_area: min_area, max_area: max_area)
end

# Multiple providers for one capability? Inspect or pick one explicitly:
Helpers.registry_providers("query.faces.by_area")              # => { "Author::Plugin" => {...}, ... }
Helpers.registry_call("query.faces.by_area", min_area: 0, max_area: 9, provider: "Author::Plugin")

# Discover contracts before calling — prefer this over hardcoding capability IDs:
Helpers.registry_describe("query.faces.by_area")   # => {provider:, version:, parameters:, ...}
Helpers.registry_catalog                            # => {capabilities:, topics:, state_namespaces:, panels:}
```

### Event Bus (Pub/Sub)
Broadcast semantic events so other plugins can react without tight coupling.
Payload is a keyword Hash; a crashing subscriber never breaks the emitter.
Events emitted inside a coordinated transaction are delivered only after the
outermost operation commits (dropped on abort):

```ruby
Helpers.registry_on("geom.walls_created") { |payload| update_takeoff(payload[:count]) }
Helpers.registry_emit("geom.walls_created", count: 4, entity_ids: ids)
```

### Shared State (Cross-Plugin Data Exchange)
Namespaced in-memory store (session scope) that avoids AttributeDictionary
collisions. Defaults to your own plugin namespace; works locally when the
registry is absent:

```ruby
Helpers.state_set("last_report", { total: 12 })
Helpers.state_get("spatial_index", namespace: "OtherAuthor::OtherPlugin")
```

### Shared Panel Host
Mount a lightweight HTML panel into the shared "Open SketchUp Hub" dialog —
one CEF process instead of a separate browser window per plugin.
`<script>` tags inside panel HTML do NOT execute, but inline handlers do:
call `OSFHub.send('your.panel.id', {...})` from JS; the payload reaches your
`handler` block. Return a String from the handler to re-render the panel.

```ruby
Helpers.register_panel("takeoff",
  title: "Takeoff",
  html: "<button onclick=\"OSFHub.send('takeoff', {cmd:'refresh'})\">Refresh</button>",
  handler: ->(payload) { "<p>Total: #{compute_total}</p>" if payload['cmd'] == 'refresh' }
)
Helpers.show_hub
```

### Validation
```ruby
model = Helpers.require_model  # Shows error if no model
return unless model
sel = Helpers.require_selection(model)  # Shows error if nothing selected
return unless sel
```

---

## Standard Capability Taxonomy

When registering capabilities, use hierarchical dot-notation naming:

| Category | Prefix | Examples |
|----------|--------|----------|
| **Query (pure, preferred)** | `query.*` | `query.faces.by_area`, `query.edges.by_length`, `query.volume.total` |
| **Selection** | `select.*` | `select.faces.by_area`, `select.edges.by_length`, `select.by_material` |
| **Geometry** | `geom.*` | `geom.align.bottom`, `geom.extrude.faces`, `geom.offset.edges` |
| **Tags / Layers** | `tag.*` | `tag.assign.by_type`, `tag.isolate.selected` |
| **Materials** | `material.*` | `material.apply.by_height`, `material.replace` |
| **Export / Data** | `export.*` | `export.entities.csv`, `export.cutlist` |

**Contract rules for registered capabilities:**
- `query.*` capabilities MUST be pure — no selection changes, no `undo_wrap`,
  no dialogs. They are safe to call inside other plugins' transactions.
- `select.*`, `geom.*`, `material.*`, `tag.*` commands may have side effects;
  document them in `description`. Model mutations MUST be undo-wrapped.
- Capability signatures MUST use keyword arguments (`min_area:, max_area:`),
  and consumers MUST call them with kwargs. Positional argument contracts
  break when two implementations disagree on order.

---

## Few-Shot Code Examples for AI Prompts

### Example 1: Geometry Manipulation Tool
```ruby
module StudioArch
  module PushPullSelected
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    def self.extrude_selected_faces(distance_mm:)
      model = Helpers.require_model
      return unless model
      selection = Helpers.require_selection(model)
      return unless selection

      faces = Helpers.selection_filter(model, Sketchup::Face)
      if faces.empty?
        UI.messagebox("No faces found in current selection.")
        return
      end

      dist_inches = Helpers.to_inches(distance_mm)

      Helpers.undo_wrap(model, "Extrude Selected Faces") do
        faces.each do |face|
          face.pushpull(dist_inches) if face.valid?
        end
      end
    end

    def self.register_capabilities
      return true if @capabilities_registered
      return false unless defined?(OpenSketchUp::Registry)

      Helpers.registry_register("geom.extrude.faces",
        version: "1.0.0",
        description: "Extrudes the selected faces by distance in mm.",
        parameters: { distance_mm: "Float" },
        callable: method(:extrude_selected_faces)
      )
      @capabilities_registered = true
    end

    register_capabilities
    Helpers.registry_when_ready { register_capabilities } unless @capabilities_registered

    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("Extrude Selected Faces...") do
        res = Helpers.input_dialog(
          title: "Extrude Faces",
          prompts: ["Distance (mm):"],
          defaults: [100.0]
        )
        extrude_selected_faces(distance_mm: res[0].to_f) if res
      end
      file_loaded(__FILE__)
    end
  end
end
```

### Example 2: Parameter Dialog Tool with Fallback
```ruby
module StudioArch
  module FaceColorTagger
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    def self.tag_and_color_faces(min_area_sqm:, max_area_sqm:, color_name:)
      model = Helpers.require_model
      return unless model

      min_sq_in = min_area_sqm / 0.00064516
      max_sq_in = max_area_sqm / 0.00064516

      # Inter-plugin communication: prefer a pure query.* capability —
      # it will not mutate the user's selection as a side effect.
      faces = if Helpers.registry_available?("query.faces.by_area")
        Helpers.registry_call("query.faces.by_area", min_area: min_sq_in, max_area: max_sq_in)
      else
        all_faces = Helpers.get_faces(model.active_entities)
        all_faces.select { |f| f.area.between?(min_sq_in, max_sq_in) }
      end

      return if faces.nil? || faces.empty?

      Helpers.undo_wrap(model, "Tag and Color Faces") do
        Helpers.apply_color(model, faces, color_name)
      end
    end

    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("Color Faces by Area Range...") do
        res = Helpers.input_dialog(
          title: "Color Faces by Area",
          prompts: ["Min Area (m²):", "Max Area (m²):", "Color:"],
          defaults: [1.0, 50.0, "Red"],
          lists: [nil, nil, "Red|Green|Blue|Orange|Yellow"]
        )
        if res
          tag_and_color_faces(min_area_sqm: res[0].to_f, max_area_sqm: res[1].to_f, color_name: res[2])
        end
      end
      file_loaded(__FILE__)
    end
  end
end
```

---

## Web AI System Prompt (Copy & Paste for ChatGPT / Claude)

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

## Menu Placement Rules

- ALWAYS place plugin menus under `UI.menu("Extensions")`, never under "Plugins"
- Use a submenu for plugins with multiple actions:
  `UI.menu("Extensions").add_submenu("My Tool Suite")`
- ALWAYS guard menu creation with `unless file_loaded?(__FILE__)` / `file_loaded(__FILE__)`

## Undo Rules

- EVERY operation that modifies the model MUST be wrapped in `undo_wrap`
- Use descriptive operation names that make sense in the Edit > Undo menu
- Set `disable_ui: true` (default) for better performance during batch operations

## Error Handling

- Never let exceptions crash SketchUp silently
- Use `undo_wrap` which automatically aborts the operation on error, prints backtrace to console, and shows dialog
- Show user-friendly error messages with `UI.messagebox` for expected errors
- Log unexpected errors to the Ruby console with `puts`

## SketchUp API Gotchas for AI

LLMs repeatedly generate these specific bugs — check for them:

- **`model.entities` vs `model.active_entities`**: `model.entities` is the
  top-level context; it silently ignores whatever group/component the user is
  editing. Default to `model.active_entities` for anything user-facing.
- **`face.area` is ALWAYS square inches** (`Float`), regardless of model units.
  `Helpers.to_inches` returns a plain `Float` in inches — do NOT call `.mm`,
  `.m`, or another conversion on the result; SketchUp accepts Floats as Length.
- **`UI.inputbox` returns strings** — `Helpers.input_dialog` results need
  `.to_f` / `.to_i` before numeric use.
- **Selection is not undoable model state** — never wrap `model.selection`
  changes in `undo_wrap`; it pollutes Edit > Undo.
- **`UI::WebDialog` is deprecated** — use `Helpers.html_dialog` / `UI::HtmlDialog`.
- **`return` inside `undo_wrap` blocks** — use `next` to exit early with a
  value; `return` unwinds the whole method.
- **Reload safety during development**: `file_loaded?(__FILE__)` only guards
  menu duplication. `Sketchup.load` of main.rb redefines methods/constants —
  reload via `load` (not `Sketchup.require`) in the Ruby Console when
  developing, and expect redefinition warnings.
- **Material names**: `model.materials[name]` returns nil for missing
  materials — always `add` before assigning (or use `Helpers.apply_color`).
- **`ObjectSpace.each_object` can crash the whole VM** (SketchUp 2026):
  allocating anything inside the block while incremental GC is mid-marking
  aborts with `[BUG] object allocation during garbage collection phase`.
  Prefer `ObjectSpace._id2ref`; if you must scan, gate on
  `GC.latest_gc_info(:state) == :none` and allocate nothing inside the block.
  Never call `GC.start`/`GC.disable` to work around it — that makes it worse.

## Code Style

- Use `Sketchup.require` instead of Ruby's `require` (supports encrypted .rbe files)
- Omit file extensions in require paths
- Use 2-space indentation
- Prefer `snake_case` for methods and variables
- Prefer `PascalCase` for modules and classes
- Use `SCREAMING_SNAKE_CASE` for constants

## What NOT to Do

- Do NOT use `$global_variables` for plugin state or cross-plugin registry
- Do NOT use `gem install` or `Gem.install` — bundle dependencies in your plugin folder
- Do NOT define methods or constants outside your namespace module
- Do NOT modify SketchUp API classes or Ruby core classes
- Do NOT use `require_relative` — use `Sketchup.require` instead
- Do NOT hardcode `.rb` file extensions in require paths
- Do NOT put logic in the root registration file
- Do NOT create toolbar buttons without also providing a menu item
- Do NOT assume the selection is non-empty — always validate first
- Do NOT use `model.entities` when you mean `model.active_entities`
- Do NOT use `UI::WebDialog` (deprecated) — use `UI::HtmlDialog` / `Helpers.html_dialog`
- Do NOT define positional-argument capability contracts — use keyword arguments
- Do NOT register capabilities that mutate selection under `query.*` — queries must be pure
- Do NOT wrap `model.selection` changes in `undo_wrap` — selection is not undoable
- Do NOT allocate inside `ObjectSpace.each_object` blocks or call `GC.start`/`GC.disable` to manage GC — both can abort the SketchUp VM mid-marking
