# Forum Post Draft

**Title**: "Open SketchUp Framework — A shared foundation for the AI plugin era"

**Category**: Ruby API / Developers

---

**Post body:**

---

Hey everyone,

I've been talking with a lot of developers in the SketchUp community lately, and I keep seeing the same pattern: with AI coding tools becoming mainstream, we're getting a flood of new plugins — which is great! But many of them:

- Duplicate the same functionality (how many "select faces by area" plugins do we need?)
- Skip basic things like undo support and proper namespacing
- Can't reuse each other's work — everyone reinvents the wheel
- Sometimes break other plugins because of namespace conflicts

I don't think this is a people problem — it's a tooling problem. The AI tools generating this code don't know our community's best practices.

## What if we fixed this at the source?

I've started a project called **Open SketchUp Framework** — a community-driven set of:

1. **A small helper file** (~200 lines) with the utilities everyone needs: proper undo wrapping, selection helpers, geometry/bounds helpers, unit conversions, input dialogs, entity retrieval
2. **An AGENTS.md file** that AI coding tools automatically read — so they generate code that follows best practices
3. **A lightweight optional registry extension (`OpenSketchUp::Registry`)** so plugins can discover and reuse each other's features without defining a shared namespace inside every plugin
4. **Conventions and templates** for proper extension structure

### Key design decisions:

- **Zero friction** — no CLI tools, no package managers, no complex setup
- **Designed with Extension Warehouse requirements in mind** — proper namespacing, RBZ-ready, clean undo handling, and RuboCop configuration
- **"Copy, don't link"** — each plugin copies the helpers into its own namespace (no version conflicts in the shared Ruby runtime)
- **Opt-in everything** — your existing plugins continue working unchanged

### The cool part: Inter-plugin communication

Plugins can optionally register capabilities when the separate Open SketchUp Registry extension is installed. Each plugin keeps only its own author namespace and remains fully functional without the registry:

```ruby
Helpers.registry_register("query.faces.by_area",
  version: "1.0.0",
  parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)" },
  callable: method(:my_query_method)
)
```

Other plugins can discover and use them:
```ruby
if Helpers.registry_available?("query.faces.by_area")
  faces = Helpers.registry_call("query.faces.by_area", min_area: 100, max_area: 5000)
end
```

And the registry is more than a lookup table — it's a middleware bus: pub/sub events
(delivered only after transactions commit), namespaced shared state, coordinated
undo depth so one user action = one clean Ctrl+Z across plugins, and a shared
HtmlDialog panel host.

This means Plugin B doesn't need to reimplement what Plugin A already does well.

## What I need from you

- **Feedback**: Does this approach make sense? What problems does it miss?
- **Ideas**: What helpers would YOU want in the shared utility file? What do you copy-paste between plugins?
- **Testing**: Try dropping the AGENTS.md file into your AI workflow — does it improve code quality?
- **Contributions**: Experienced devs — help shape the conventions. The community will follow whatever standard we set.

## Links

- **GitHub**: [link to repo](https://github.com/jurej/open-sketchup-framework)
- **README**: Full explanation with before/after code examples
- **For AI coders**: `docs/for-ai-coders.md` — zero Ruby knowledge needed
- **For experienced devs**: `docs/for-experienced-devs.md` — how to contribute and integrate

This is v0.3.0 — a proposal and proof of concept. Nothing is set in stone. I'd love to hear what you think.

---

**Tags**: ruby-api, extensions, framework, community, ai-coding
