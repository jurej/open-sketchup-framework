# Guide for Experienced SketchUp Developers

**You already know Ruby and SketchUp's API. You've published extensions. Here's why this framework matters to you — and how you can shape it.**

---

## The Problem From Your Perspective

You've probably seen this:

- Users installing AI-generated plugins that pollute the global namespace
- Plugins that break yours because they redefine `Sketchup::Face` methods or use top-level `$globals`
- 15 versions of "select faces by X" cluttering the Extensions menu
- No undo support, no error handling, no `file_loaded?` guards
- Users blaming YOUR plugin when a badly-written one crashes SketchUp

The AI vibe coding wave isn't going away. We can either:
1. Complain about code quality (ineffective)
2. Give AI tools better context so they generate better code (this project)

---

## What We're NOT Doing

- **Not creating a shared runtime library** — we know that's dangerous in SketchUp
- **Not requiring any changes to your existing plugins** — this is fully opt-in
- **Not building a package manager** — SketchUp's environment doesn't support it
- **Not competing with the Extension Warehouse** — we complement it and enforce compliance

---

## What We ARE Doing

### 1. Establishing Conventions That AI Tools Respect

The `AGENTS.md` file encodes best practices that you already follow:
- Proper namespacing
- Extension registration pattern
- Undo wrapping with error handling
- Menu placement under Extensions
- `file_loaded?` guards

When vibe coders drop this file into their project, their AI generates code that doesn't break your plugins.

### 2. Providing Utilities That Reduce Bad Code

The helpers file gives AI tools correct implementations of:
- `start_operation` / `commit_operation` / `abort_operation` (the undo pattern most get wrong)
- Entity collection with type safety
- Input dialog wrappers that handle cancellation
- Selection management
- Geometry bounds and unit conversions

This means fewer broken plugins in the wild, fewer conflicts with yours.

### 3. A Lightweight Registry for Interoperability

If you want your plugin's capabilities to be discoverable by others, use the separately installed Open SketchUp Registry extension without defining or reopening its namespace:

```ruby
def self.register_capabilities
  return true if @capabilities_registered
  return false unless defined?(OpenSketchUp::Registry)

  Helpers.registry_register("query.faces.by_material",
    version: "2.3.0",
    description: "Returns all faces with a given material name, without side effects.",
    parameters: { material_name: "String" },
    callable: method(:your_query_method)
  )
  @capabilities_registered = true
end

register_capabilities
Helpers.registry_when_ready { register_capabilities } unless @capabilities_registered
```

Now other plugins (including AI-generated ones) can discover and use your work instead of reimplementing it poorly. Your plugin must retain a local fallback and remain fully functional when the registry extension is absent or disabled.

**Do not copy the registry module definition into your extension.** Only the dedicated registry extension owns `OpenSketchUp`; other extensions may reference it conditionally.

---

## How to Contribute

### Areas Where We Need Your Expertise

1. **Core helpers review** — Are the utility implementations correct? Edge cases we missed?
2. **Convention validation** — Do the AGENTS.md rules match real-world best practices?
3. **Capability taxonomy** — Standardizing `select.*`, `geom.*`, `tag.*`, `material.*`, `export.*` namespaces.
4. **Registry design** — Clean cross-plugin communication compliant with `rubocop-sketchup`.
5. **Extension Warehouse compatibility** — Have we missed any requirements?

### Contributing Code

The helpers file should remain:
- Small (under 300 lines)
- Dependency-free (only uses SketchUp's built-in Ruby + API)
- Unopinionated (wraps the API, doesn't replace it)
- Well-commented (AI tools read comments for context)

If you have a utility that you've copy-pasted between 3+ of your own plugins, it probably belongs in the helpers file.

### Contributing Conventions

Open an issue describing:
- What pattern you follow
- Why it matters (what breaks if you don't)
- How to encode it in AGENTS.md so AI tools follow it

---

## Making Your Existing Plugin Framework-Compatible

You don't need to restructure anything. Just optionally:

### Level 1: Register Capabilities (Minimal Change)

Add the load-order-safe `register_capabilities` pattern above to your existing plugin. It checks for the optional registry, registers at most once, and retries after extension loading without defining a second top-level namespace.

### Level 2: Consume Capabilities (Avoid Duplication)

Before implementing something common, check if it's available:

```ruby
if defined?(OpenSketchUp::Registry) && OpenSketchUp::Registry.available?("select.faces.by_material")
  # Use the existing implementation
  OpenSketchUp::Registry.call("select.faces.by_material", material_name)
else
  # Your own implementation (fallback)
  do_it_yourself(material_name)
end
```

### Level 3: Help Shape the Standard

- Review and comment on the helpers source code
- Propose capability naming conventions for your domain
- Share patterns from your plugins that could benefit the community

---

## Technical Considerations

### The Registry Namespace Architecture

Instead of global variables (`$vars`) or a shared namespace copied into every plugin, one separately packaged extension owns `OpenSketchUp::Registry`. Generated and third-party plugins only reference that API conditionally and continue to define exactly one author-owned top-level namespace. No `ExtensionNamespace` exception is required.

### Thread Safety

SketchUp's Ruby runs single-threaded for API operations. The registry doesn't need locking.

### Load Order

A provider can load before the registry extension, or the registry can be enabled mid-session via Extension Manager. Providers therefore attempt idempotent registration immediately and keep retrying through `Helpers.registry_when_ready` (bounded UI timers, opportunistic flushes on registry API use, and AppObserver lifecycle events). Multiple providers may register the same capability ID — the highest `priority` wins by default and callers can choose a specific `provider:`; plugins must preserve local fallback behavior regardless.

Beyond capabilities, the registry is a middleware bus: pub/sub events (transaction-aware — queued until commit, dropped on abort), a namespaced session state store, shared undo-operation depth tracking (so nested `undo_wrap` calls join the active transaction instead of nesting `start_operation`), and a shared HtmlDialog panel host.

---

## Questions for the Community

We need your input on:

1. **What belongs in the helpers?** What utilities do you copy between your own extensions?
2. **Capability taxonomy**: Standardizing hierarchical dot-notation (`select.faces.by_area`, etc.).
3. **Registry scope**: Should capabilities be per-model or global? (Currently global)
4. **Error contract**: What should happen when a capability's `callable` raises an exception?
5. **Deprecation**: How should we handle removing/replacing a capability?

Open an issue or comment on the forum thread to discuss.
