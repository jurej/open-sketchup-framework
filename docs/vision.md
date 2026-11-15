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
  Plugin A contains → A::Helpers (copy of framework v0.3.0)
  Plugin B contains → B::Helpers (copy of framework v0.3.0)
  ✅ Each lives in its own namespace, no conflicts
```

### 3. Progressive Adoption

The framework has multiple "levels" — you can adopt as much or as little as you want:

| Level | What You Get | Effort |
|-------|-------------|--------|
| 0 | Just follow the naming/structure conventions | Read AGENTS.md |
| 1 | Use the helper utilities (undo, selection, geometry, dialogs) | Copy one file |
| 2 | Register capabilities in the registry | Add 3 lines of code |
| 3 | Discover and use other plugins' capabilities | Add a registry lookup |

---

## Architecture Layers

### Layer 1: Shared Utilities (the .rb helper file)

A single Ruby file containing commonly-needed utilities:

- **Undo wrapping** — the #1 thing plugins get wrong (`disable_ui`, `transparent`, backtrace logging, UI error messages)
- **Entity retrieval** — type-safe collection with optional recursion
- **Selection helpers** — filter, set, validate
- **Geometry & Bounds helpers** — bounding box center and dimensions
- **Unit helpers** — conversion between mm and inches, formatted area strings
- **Input dialogs** — simplified API over `UI.inputbox`
- **Material helpers** — create and apply colors/materials
- **Validation** — pre-checks that show user-friendly errors
- **Attribute helpers** — consistent get/set on entities

These are deliberately lightweight and unopinionated. They wrap SketchUp's API in a safer, more convenient interface without changing its behavior.

### Layer 2: The Middleware Bus (`OpenSketchUp::Registry`)

A lightweight, separately packaged extension owns the dedicated namespace singleton `OpenSketchUp::Registry` — a community-governed middleware bus that turns isolated scripts into a cohesive ecosystem. Generated plugins never define or reopen this namespace; they only reference it when the registry extension is installed and enabled.

The bus provides five coordinated services:

1. **Service registry** — discoverable capabilities (request/response RPC). Multiple providers per capability ID; `priority:` picks the default, `provider:` selects a specific one. Contracts use keyword arguments so AI-generated providers can't silently disagree on argument order.
2. **Event bus** — semantic pub/sub topics (`publish`/`subscribe`). Subscriber crashes are isolated and logged; they never break the emitter or other listeners.
3. **Shared state** — a namespaced, session-scoped key/value store that avoids AttributeDictionary collisions between plugins.
4. **Transaction coordination** — a shared undo-operation depth counter. When Plugin A performs work inside Plugin B's open `undo_wrap`, the inner wrapper joins the existing transaction instead of nesting `model.start_operation` (which would commit or corrupt the outer one). Events published mid-transaction are queued and dispatched only after the outermost commit — subscribers never react to rolled-back state.
5. **Panel host** — plugins register lightweight HTML panels that mount into one shared `UI::HtmlDialog` (the "Open SketchUp Hub"): one CEF process instead of a browser instance per plugin.

Key design decisions:

- **Single namespace owner**: Only the registry extension defines `OpenSketchUp`; generated plugins retain their own single author namespace without RuboCop exceptions.
- **Graceful degradation**: Plugins MUST work without the registry. It's an optimization, not a dependency — helpers keep local fallbacks (local state, local operation depth).
- **Load-order safe**: Providers attempt registration immediately, then `Helpers.registry_when_ready` keeps retrying via timers, opportunistic flushes on registry API use, and app lifecycle events — so the handshake works even if the registry is enabled mid-session.
- **Query/Command split**: `query.*` capabilities are pure (no selection, no undo); commands (`select.*`, `geom.*`, `material.*`) document their side effects.

### Layer 3: Conventions & Standards

Not code — just documented agreements:

- Menu placement (always under Extensions)
- File structure (root .rb + support folder)
- Namespace pattern (Author::Plugin)
- Capability taxonomy (`select.*`, `geom.*`, `tag.*`, `material.*`, `export.*`)
- Error handling patterns

### Layer 4: AI Integration (AGENTS.md)

A machine-readable context file that AI coding tools consume. When an AI tool reads this file, it automatically generates plugins that follow all conventions. This is the "magic" for vibe coders — they don't need to learn anything; their AI just produces better code.

---

## The Registry in Detail

### Capability Naming Convention

Capabilities follow a dot-notation taxonomy or legacy verb-noun pattern:

```
select.faces.by_area
select.edges.by_length
material.color_faces.by_area
geom.extrude.faces
export.entities.csv
```

### Registration

```ruby
def self.register_capabilities
  return true if @capabilities_registered
  return false unless defined?(OpenSketchUp::Registry)

  Helpers.registry_register("query.faces.by_area",
    version: "1.0.0",
    description: "Returns faces within an area range (sq inches). Returns: [Face]",
    parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)" },
    callable: method(:faces_by_area)
  )
  @capabilities_registered = true
end

register_capabilities
Helpers.registry_when_ready { register_capabilities } unless @capabilities_registered
```

### Discovery

```ruby
if Helpers.registry_available?("query.faces.by_area")
  faces = Helpers.registry_call("query.faces.by_area", min_area: 100.0, max_area: 5000.0)
else
  # Fallback: do it ourselves
  faces = do_our_own_selection(min_area: 100.0, max_area: 5000.0)
end
```

---

## Future Roadmap

### v0.2: Geometry & Units + Warehouse Registry
- Optional Open SketchUp Registry extension replacing `$globals` without adding a second namespace to generated plugins
- Bounds, center, dimensions, unit conversions, and area formatting
- Few-shot AI prompts and standard taxonomy

### v0.3: The Middleware Bus (Current)
- Pub/sub event bus with transaction-aware delivery (queued until commit, dropped on abort)
- Multi-provider capability registry with priority and keyword-argument contracts
- Namespaced shared state store
- Cross-plugin undo transaction coordination (shared operation depth)
- Shared HtmlDialog panel host + canonical `Helpers.html_dialog`
- Load-order handshake that survives mid-session extension enabling

### v0.4: Richer UI Contracts
- Standardized panel component conventions for the hub
- Command palette / orchestration patterns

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
