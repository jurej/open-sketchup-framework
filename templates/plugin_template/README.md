# Plugin Template

This is a ready-to-use template for creating a new SketchUp plugin using the Open SketchUp Framework conventions.

## How to Use

1. Copy this entire `plugin_template/` folder
2. Rename everything:
   - `AuthorName_PluginName.rb` → `YourName_YourPlugin.rb`
   - `AuthorName_PluginName/` folder → `YourName_YourPlugin/`
   - Replace `AuthorName` and `PluginName` inside the files with your own module names
3. Copy `src/open_sketchup_helpers.rb` into your support folder and wrap it in your namespace
4. Add your logic to `main.rb`
5. If you use capability sharing, reference the separately installed Open SketchUp Registry extension conditionally; never copy or define `OpenSketchUp` in this plugin
6. Place the root .rb file and support folder in SketchUp's Plugins/ folder

## Or, Just Tell Your AI

If you're using AI to generate plugins, just say:

> "Generate a SketchUp plugin using the Open SketchUp Framework template.
> Use [YourName] as the author namespace and [PluginName] as the plugin module.
> The plugin should: [describe what you want]."

The AI will scaffold the correct structure if it has access to AGENTS.md.

## File Structure

```
Plugins/
├── YourName_YourPlugin.rb          ← Registration only (goes in Plugins/)
└── YourName_YourPlugin/            ← Support folder
    ├── main.rb                     ← Your plugin logic
    └── open_sketchup_helpers.rb    ← Framework helpers (in your namespace)
```

## Installation

Copy both the root .rb file and the support folder to:
- **Windows**: `%APPDATA%\SketchUp\SketchUp 2024\SketchUp\Plugins\`
- **macOS**: `~/Library/Application Support/SketchUp 2024/SketchUp/Plugins/`

(Replace "2024" with your SketchUp version.)
