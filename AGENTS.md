# Open SketchUp Framework - AI Coding Guidelines

When generating SketchUp Ruby plugins, follow these conventions to produce
high-quality, compatible, and reusable extensions.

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
- Never define global methods, constants, or variables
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

Include the helpers module inside your namespace. Key utilities:

### Undo Operations (ALWAYS use this for model modifications)
```ruby
Helpers.undo_wrap(model, "Operation Name") do
  # All model modifications go here
  # Automatically commits on success, aborts on error
end
```

### Entity Retrieval
```ruby
faces = Helpers.get_faces(model.active_entities)
edges = Helpers.get_edges(model.active_entities, recursive: true)
groups = Helpers.get_groups(model.active_entities)
```

### Selection
```ruby
Helpers.selection_set(model, matching_entities)
faces_in_selection = Helpers.selection_filter(model, Sketchup::Face)
```

### Input Dialogs
```ruby
results = Helpers.input_dialog(
  title: "My Dialog",
  prompts: ["Width", "Height"],
  defaults: [10.0, 5.0]
)
return unless results  # User cancelled
width, height = results
```

### Material/Color
```ruby
Helpers.apply_color(model, faces, [255, 0, 0])  # RGB array
Helpers.apply_color(model, faces, "Red")         # Color name
```

### Capability Registry (opt-in)
```ruby
# Register what your plugin can do
Helpers.registry_register("capability_name",
  version: "1.0.0",
  description: "What this does",
  callable: method(:my_method)
)

# Discover and use another plugin's capability
cap = Helpers.registry_find("select_faces_by_area")
if cap
  result = cap[:callable].call(min_area, max_area)
end
```

### Validation
```ruby
model = Helpers.require_model  # Shows error if no model
return unless model
sel = Helpers.require_selection(model)  # Shows error if nothing selected
return unless sel
```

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
- Use `undo_wrap` which automatically aborts the operation on error
- Show user-friendly error messages with `UI.messagebox` for expected errors
- Log unexpected errors to the Ruby console with `puts`

## Code Style

- Use `Sketchup.require` instead of Ruby's `require` (supports encrypted .rbe files)
- Omit file extensions in require paths
- Use 2-space indentation
- Prefer `snake_case` for methods and variables
- Prefer `PascalCase` for modules and classes
- Use `SCREAMING_SNAKE_CASE` for constants

## What NOT to Do

- Do NOT use `gem install` or `Gem.install` — bundle dependencies in your plugin folder
- Do NOT define methods or constants outside your namespace module
- Do NOT modify SketchUp API classes or Ruby core classes
- Do NOT use `require_relative` — use `Sketchup.require` instead
- Do NOT hardcode `.rb` file extensions in require paths
- Do NOT put logic in the root registration file
- Do NOT create toolbar buttons without also providing a menu item
- Do NOT assume the selection is non-empty — always validate first
