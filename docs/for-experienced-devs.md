# Guide for Experienced SketchUp Developers

**You already know Ruby and SketchUp's API. You've published extensions. Here's why this framework matters to you — and how you can shape it.**

---

## The Problem From Your Perspective

You've probably seen this:

- Users installing AI-generated plugins that pollute the global namespace
- Plugins that break yours because they redefine `Sketchup::Face` methods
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
- **Not competing with the Extension Warehouse** — we complement it

---

## What We ARE Doing

### 1. Establishing Conventions That AI Tools Respect

The `AGENTS.md` file encodes best practices that you already follow:
- Proper namespacing
- Extension registration pattern
- Undo wrapping
- Menu placement under Extensions
- `file_loaded?` guards

When vibe coders drop this file into their project, their AI generates code that doesn't break your plugins.

### 2. Providing Utilities That Reduce Bad Code

The helpers file gives AI tools correct implementations of:
- `start_operation` / `commit_operation` / `abort_operation` (the undo pattern most get wrong)
- Entity collection with type safety
- Input dialog wrappers that handle cancellation
- Selection management

This means fewer broken plugins in the wild, fewer conflicts with yours.

### 3. A Lightweight Registry for Interoperability

If you want your plugin's capabilities to be discoverable by others:

```ruby
# Add this to your existing plugin (3 lines)
$open_sketchup_registry ||= {}
$open_sketchup_registry["your_capability_name"] = {
  version: "2.3.0",
  description: "What it does and what args it takes",
  callable: method(:your_existing_method)
}
```

Now other plugins (including AI-generated ones) can discover and use your work instead of reimplementing it poorly.

**You don't need to adopt the helpers file or change your code structure.** Just register your capabilities.

---

## How to Contribute

### Areas Where We Need Your Expertise

1. **Core helpers review** — Are the utility implementations correct? Edge cases we missed?
2. **Convention validation** — Do the AGENTS.md rules match real-world best practices?
3. **Capability taxonomy** — What should the standard capability names be?
4. **Registry design** — Is the global hash approach sufficient? What about priority, versioning?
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

Add to your existing plugin's initialization:

```ruby
# Somewhere after your plugin is loaded
$open_sketchup_registry ||= {}
$open_sketchup_registry["select_faces_by_material"] = {
  version: YOUR_VERSION,
  description: "Selects all faces with a given material name. Args: material_name (String)",
  callable: method(:your_select_method)
}
```

### Level 2: Consume Capabilities (Avoid Duplication)

Before implementing something common, check if it's available:

```ruby
if defined?($open_sketchup_registry) && $open_sketchup_registry["needed_capability"]
  # Use the existing implementation
  $open_sketchup_registry["needed_capability"][:callable].call(args)
else
  # Your own implementation (fallback)
  do_it_yourself(args)
end
```

### Level 3: Help Shape the Standard

- Review and comment on the helpers source code
- Propose capability naming conventions for your domain
- Share patterns from your plugins that could benefit the community

---

## Technical Considerations

### The Global Variable Question

Yes, `$open_sketchup_registry` is a global. Here's why it's acceptable:

1. It must be accessible across different author namespaces
2. It's initialized with `||=` (safe for multiple plugins to touch)
3. It's a simple Hash — O(1) lookup, minimal memory
4. It's the only global we introduce (everything else is namespaced)
5. Alternatives (a module at a known path) have worse versioning problems

### Thread Safety

SketchUp's Ruby runs single-threaded for API operations. The registry doesn't need locking.

### Load Order

Plugins load in filesystem order. The registry uses first-come-first-served for capability slots. This is intentional:
- It's predictable
- It avoids complex priority systems
- Plugins MUST work without their registry entry being the "winner"

### Future: Versioned Capabilities

We may add semver matching later:
```ruby
cap = Helpers.registry_find("select_faces_by_area", version: ">= 1.0.0")
```

But for v0.1, simple existence checks are sufficient.

---

## Questions for the Community

We need your input on:

1. **What belongs in the helpers?** What utilities do you copy between your own extensions?
2. **Capability naming**: Should it be `select_faces_by_area` or `selection.faces.by_area` or something else?
3. **Registry scope**: Should capabilities be per-model or global? (Currently global)
4. **Error contract**: What should happen when a capability's `callable` raises an exception?
5. **Deprecation**: How should we handle removing/replacing a capability?

Open an issue or comment on the forum thread to discuss.
