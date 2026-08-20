# Open SketchUp Framework - Architecture Vision

## Why This Exists

The SketchUp developer ecosystem is experiencing a transformation. AI coding tools have made it possible for architects, designers, and hobbyists to create custom plugins without deep Ruby expertise. This is wonderful — but it's creating a fragmented landscape of duplicate, incompatible, and low-quality extensions.

This document describes the architecture of the Open SketchUp Framework: a community-driven standard for building better, more interoperable SketchUp plugins.

---

## Core Philosophy

### 1. The SketchUp Ruby Environment is Hostile to Shared Libraries

Unlike most development environments, SketchUp runs ALL extensions in a single Ruby runtime with no isolation. This means:

- Two plugins defining the same global method will clash
- Two plugins loading different versions of a library will break each other
- There is no package manager, no dependency resolution, no sandboxing

**Trimble's official guidance**: "Prefer duplicating shared logic over publishing a library extension."

We respect this constraint. Our framework is designed to be **inlined**, not **shared**.

### 2. The "Copy, Don't Link" Model

Instead of a traditional shared library, the Open SketchUp Framework works like this:

```
Traditional approach (DANGEROUS in SketchUp):
  Plugin A → depends on → SharedLib v1.0 (global)
  Plugin B → depends on → SharedLib v2.0 (global)
  ❌ CONFLICT: Only one version can exist!

Our approach (SAFE):
  Plugin A contains → A::Helpers (copy of framework v0.1.0)
  Plugin B contains → B::Helpers (copy of framework v0.1.0)
  ✅ Each lives in its own namespace, no conflicts
```

### 3. Progressive Adoption

The framework has multiple "levels" — you can adopt as much or as little as you want:

| Level | What You Get | Effort |
|-------|-------------|--------|
| 0 | Just follow the naming/structure conventions | Read AGENTS.md |
| 1 | Use the helper utilities (undo, selection, dialogs) | Copy one file |
| 2 | Register capabilities in the registry | Add 3 lines of code |
| 3 | Discover and use other plugins' capabilities | Add a registry lookup |

---

## Architecture Layers

### Layer 1: Shared Utilities (the .rb helper file)

A single Ruby file containing commonly-needed utilities:

- **Undo wrapping** — the #1 thing plugins get wrong
- **Entity retrieval** — type-safe collection with optional recursion
- **Selection helpers** — filter, set, validate
- **Input dialogs** — simplified API over `UI.inputbox`
- **Material helpers** — create and apply colors/materials
- **Validation** — pre-checks that show user-friendly errors
- **Attribute helpers** — consistent get/set on entities

These are deliberately basic and unopinionated. They wrap SketchUp's API in a safer, more convenient interface without changing its behavior.

### Layer 2: Capability Registry

A lightweight system for plugins to advertise what they can do:

```ruby
# The entire "infrastructure" is one global Hash:
$open_sketchup_registry ||= {}
```

Plugins register capabilities (a named function with typed arguments) and other plugins can discover and call them. Key design decisions:

- **First-load-wins**: If two plugins register the same capability, the first one loaded gets the slot. This is simple and predictable.
- **Graceful degradation**: Plugins MUST work without the registry. It's an optimization, not a dependency.
- **No version negotiation (v0.1)**: For now, any version satisfies a lookup. We'll add semver matching later if needed.

### Layer 3: Conventions & Standards

Not code — just documented agreements:

- Menu placement (always under Extensions)
- File structure (root .rb + support folder)
- Namespace pattern (Author::Plugin)
- Capability naming taxonomy (verb_noun_by_qualifier)
- Error handling patterns

### Layer 4: AI Integration (AGENTS.md)

A machine-readable context file that AI coding tools consume. When an AI tool reads this file, it automatically generates plugins that follow all conventions. This is the "magic" for vibe coders — they don't need to learn anything; their AI just produces better code.

---

## The Registry in Detail

### Capability Naming Convention

Capabilities should follow a `verb_noun_by_qualifier` pattern:

```
select_faces_by_area
select_edges_by_length
color_faces_by_area
color_faces_by_normal
export_model_to_csv
create_grid_from_dimensions
```

### Registration

```ruby
Helpers.registry_register("select_faces_by_area",
  version: "1.0.0",
  description: "Selects faces within an area range. Args: min (Float), max (Float). Returns: [Face]",
  callable: method(:select_faces_by_area)
)
```

### Discovery

```ruby
cap = Helpers.registry_find("select_faces_by_area")
if cap
  faces = cap[:callable].call(100.0, 5000.0)
else
  # Fallback: do it ourselves
  faces = do_our_own_selection(100.0, 5000.0)
end
```

### Why a Global Variable?

We use `$open_sketchup_registry` (a global) because:
1. It must be accessible across different author namespaces
2. It's the only thing in SketchUp's Ruby environment that persists across extensions
3. It's a single Hash — minimal footprint
4. It's initialized with `||=` so the first extension to touch it creates it

The alternative — a module method on a known namespace — would itself be a "shared library" and have the same versioning problems we're trying to avoid.

---

## Future Roadmap

### v0.2: Capability Categories
- Group capabilities by category (selection, coloring, export, creation)
- Allow listing capabilities by category

### v0.3: Event System
- Plugins can emit events ("I just selected 50 faces")
- Other plugins can subscribe ("When faces are selected, offer to color them")

### v0.4: UI Components
- Shared HTML dialog patterns
- Consistent look and feel across plugins

### v0.5: Plugin Catalog
- A GitHub-based registry of framework-compatible plugins
- AI tools can query "does a plugin for X already exist?"

---

## Comparison to Other Ecosystems

| Ecosystem | How they solve it | What we borrow |
|-----------|------------------|----------------|
| VS Code Extensions | Extension API with activation events | Capability registry concept |
| WordPress | Hooks and filters system | Opt-in, decoupled communication |
| npm/Node | Package manager + semver | "Small modules that do one thing" philosophy |
| Grasshopper (Rhino) | Typed component inputs/outputs | Capability description with typed args |
| Unix | Pipes and small tools | Composability, stdin/stdout contract |

We can't use most of their mechanisms (no package manager, no isolation), but we borrow their philosophies and adapt them to SketchUp's constraints.
