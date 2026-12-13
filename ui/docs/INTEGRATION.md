# Precision CAD Design System — Integration Guide (v0.6.0)

This design system ships as pure CSS (`ui/src/index.css`) plus zero-dependency Vanilla Web Components (`ui/src/cad-controls.js`). Because `cad-controls.js` is written as a classic self-registering script (with no top-level `export`), it works equally well over `file://` in SketchUp `UI::HtmlDialog` and via ES side-effect imports in Vite (Vue 3 / React).

---

## 1. SketchUp Ruby `UI::HtmlDialog` (Open SketchUp Framework v0.4.0)

SketchUp loads local files with `dialog.set_file(...)` (`file:///` protocol). Avoid `<script type="module">` to prevent Chromium CORS blocks; use standard `<link>` and `<script defer>`.

### Option A: File-Based Dialog with `Helpers.html_dialog(file: ...)` (Recommended for Multi-Section UIs)

Scaffolded automatically via `python scripts/new_plugin.py YourName YourPlugin --ui`.

#### HTML (`ui/dialog.html`)

```html
<!DOCTYPE html>
<html lang="en" data-theme="light">
<head>
  <meta charset="UTF-8" />
  <link rel="stylesheet" href="cad-ui/tokens.css" />
  <link rel="stylesheet" href="cad-ui/base.css" />
  <link rel="stylesheet" href="cad-ui/components.css" />
  <script defer src="cad-ui/cad-controls.js"></script>
</head>
<body>
  <div class="cad-panel" style="height: 100vh; border: 0; border-radius: 0;">
    <div class="cad-panel__header">
      <span>Wall Parameters</span>
      <span class="cad-badge cad-badge--accent">v0.4</span>
    </div>

    <div class="cad-panel__body">
      <details class="cad-section" open>
        <summary>Geometry</summary>
        <div class="cad-section__content">
          <div class="cad-inspector-row">
            <label class="cad-inspector-label" for="thk">Thickness</label>
            <cad-number-input id="thk" value="240" unit="mm" min="50" max="1000" step="10" decimals="0"></cad-number-input>
          </div>
          <div class="cad-inspector-row">
            <label class="cad-inspector-label" for="pitch">Roof Pitch</label>
            <cad-number-input id="pitch" value="32.5" unit="°" min="0" max="75" step="0.5" decimals="1"></cad-number-input>
          </div>
        </div>
      </details>
    </div>

    <div class="cad-panel__footer">
      <button type="button" class="cad-btn" onclick="window.sketchup && sketchup.cancel()">Cancel</button>
      <button type="button" class="cad-btn cad-btn--primary" id="apply-btn">Apply</button>
    </div>
  </div>

  <script>
    document.getElementById('apply-btn').addEventListener('click', function () {
      const payload = {
        thickness_mm: document.getElementById('thk').valueAsNumber,
        pitch_deg: document.getElementById('pitch').valueAsNumber
      };
      if (window.sketchup && window.sketchup.apply) {
        window.sketchup.apply(JSON.stringify(payload));
      }
    });
  </script>
</body>
</html>
```

#### Ruby (`main.rb`)

```ruby
Helpers.html_dialog(
  title: 'Wall & Roof Inspector',
  file: File.join(__dir__, 'ui', 'dialog.html'),
  width: 300,
  height: 540,
  min_width: 260,
  max_width: 420,
  callbacks: {
    'apply' => lambda { |json_str|
      params = JSON.parse(json_str)
      # Apply params['thickness_mm'] and params['pitch_deg'] inside Helpers.undo_wrap
    },
    'cancel' => -> { @dialog&.close }
  }
)
```

### Option B: Inline HTML with `Helpers.cad_dialog`

When you want to pass an inline HTML string without creating a separate `.html` file, `Helpers.cad_dialog` automatically inlines `tokens.css`, `base.css`, `components.css`, and `cad-controls.js` (because `set_html` runs on `about:blank` and cannot resolve `@import` or relative `<link>` tags):

```ruby
body = <<~HTML
  <div class="cad-panel" style="height: 100vh; border: 0; border-radius: 0;">
    <div class="cad-panel__header"><span>Quick Extrude</span></div>
    <div class="cad-panel__body">
      <div class="cad-inspector-row">
        <span class="cad-inspector-label">Distance</span>
        <cad-number-input id="dist" value="250" unit="mm" step="10"></cad-number-input>
      </div>
    </div>
    <div class="cad-panel__footer">
      <button class="cad-btn cad-btn--primary"
        onclick="sketchup.osf_callback(document.getElementById('dist').valueAsNumber)">
        Extrude
      </button>
    </div>
  </div>
HTML

Helpers.cad_dialog(title: 'Quick Extrude', body: body) do |dist_mm|
  extrude_faces(dist_mm.to_f)
end
```

### Option C: Raw `UI::HtmlDialog` (Without Framework Helpers)

```ruby
dialog = UI::HtmlDialog.new(
  dialog_title: 'Wall & Roof Inspector',
  preferences_key: 'com.yourstudio.wall_inspector',
  width: 300,
  height: 540,
  min_width: 260,
  max_width: 420,
  style: UI::HtmlDialog::STYLE_DIALOG
)

dialog.set_file(File.join(__dir__, 'ui', 'dialog.html'))
dialog.add_action_callback('apply') do |_context, json_str|
  params = JSON.parse(json_str)
end
dialog.show
```

---

## 2. Vue 3 (Vite)

### Step A: Configure Custom Elements in `vite.config.ts`

Tell Vue's template compiler not to warn on `cad-*` tags:

```ts
import { defineConfig } from 'vite';
import vue from '@vitejs/plugin-vue';

export default defineConfig({
  plugins: [
    vue({
      template: {
        compilerOptions: {
          isCustomElement: (tag) => tag.startsWith('cad-')
        }
      }
    })
  ]
});
```

### Step B: Import Styles & Controls in `src/main.ts`

```ts
import 'cad-design-system/styles';
import 'cad-design-system/controls';
```

*(If referencing locally by relative path before publishing, import `../../cad-design-system/src/index.css` and `../../cad-design-system/src/cad-controls.js`.)*

### Step C: Use in Any `.vue` Component

```vue
<script setup lang="ts">
import { ref } from 'vue';

const thickness = ref(240);

function onThicknessInput(ev: Event) {
  const target = ev.target as HTMLElement & { valueAsNumber: number };
  thickness.value = target.valueAsNumber;
}
</script>

<template>
  <div class="cad-panel">
    <div class="cad-panel__body">
      <div class="cad-inspector-row">
        <span class="cad-inspector-label">Wall Thickness</span>
        <cad-number-input
          :value="thickness"
          unit="mm"
          min="50"
          max="1000"
          step="10"
          decimals="0"
          @input="onThicknessInput"
        />
      </div>
    </div>
  </div>
</template>
```

---

## 3. React (Vite — React 18 & React 19)

### Step A: Import Styles & Controls in `src/main.tsx`

```tsx
import 'cad-design-system/styles';
import 'cad-design-system/controls';
```

### Step B: TypeScript JSX Declaration (`src/cad-elements.d.ts`)

```ts
import type { DetailedHTMLProps, HTMLAttributes } from 'react';

interface CadNumberInputProps extends HTMLAttributes<HTMLElement> {
  value?: number | string;
  unit?: string;
  min?: number | string;
  max?: number | string;
  step?: number | string;
  decimals?: number | string;
  size?: 'sm';
  disabled?: boolean;
  readonly?: boolean;
}

interface CadTooltipProps extends HTMLAttributes<HTMLElement> {
  text: string;
  shortcut?: string;
  placement?: 'top' | 'bottom' | 'left' | 'right';
}

declare global {
  namespace JSX {
    interface IntrinsicElements {
      'cad-number-input': DetailedHTMLProps<CadNumberInputProps, HTMLElement>;
      'cad-tooltip': DetailedHTMLProps<CadTooltipProps, HTMLElement>;
    }
  }
}
```

### Step C: Event Handling

#### React 19 (Direct Event Props)

React 19 natively supports custom elements and forwards `onInput` / `onChange`:

```tsx
export function WallInspector() {
  return (
    <div className="cad-inspector-row">
      <span className="cad-inspector-label">Wall Thickness</span>
      <cad-number-input
        value={240}
        unit="mm"
        min={50}
        max={1000}
        step={10}
        decimals={0}
        onInput={(e) => {
          const el = e.currentTarget as HTMLElement & { valueAsNumber: number };
          console.log('Live value:', el.valueAsNumber);
        }}
      />
    </div>
  );
}
```

#### React 18 (`useRef` + `addEventListener`)

In React 18, attach `input` and `change` listeners directly to the custom element ref:

```tsx
import { useEffect, useRef, useState } from 'react';

export function CadNumberField({
  value,
  unit,
  step = 1,
  decimals = 0,
  onValueChange,
}: {
  value: number;
  unit?: string;
  step?: number;
  decimals?: number;
  onValueChange: (val: number) => void;
}) {
  const ref = useRef<HTMLElement & { valueAsNumber: number }>(null);

  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const handler = () => onValueChange(el.valueAsNumber);
    el.addEventListener('input', handler);
    return () => el.removeEventListener('input', handler);
  }, [onValueChange]);

  return (
    <cad-number-input
      ref={ref}
      value={value}
      unit={unit}
      step={step}
      decimals={decimals}
    />
  );
}
```

---

## 4. Theme & Accent Customization (Live Design Tweaker)

Open `ui/demo/index.html` directly in your browser (works over `file://`) to use the **Live Design Token Tweaker**:

1. Adjust density presets (`Ultra`, `Default`, `Roomy`), control height, corner radius, spacing grid, typography, and surface/accent/status colors while previewing a `300px` SketchUp sidebar in real time.
2. Save named presets locally or click **Download `theme.css`** (or **Copy CSS**) to export specificity-safe overrides (`:root, :root[data-theme="light"], :root[data-theme="dark"]` for layout/typography and `:root[data-theme="light"|"dark"]` for colors).
3. Apply your exported `theme.css` in three ways:
   - **Scaffolded plugin:** `python scripts/new_plugin.py YourName YourPlugin --ui --theme path/to/theme.css`
   - **File-based `dialog.html`:** Drop `theme.css` into `ui/cad-ui/theme.css` and link it right after `cad-ui/components.css`.
   - **Inline `Helpers.cad_dialog`:** `Helpers.cad_dialog` auto-loads `theme.css` from `ui/cad-ui/` when present, or pass `theme_css: File.read(...)`.

Toggle theme dynamically in any environment:

```js
document.documentElement.setAttribute('data-theme', 'dark'); // or 'light'
```

Or override tokens manually in CSS:

```css
:root[data-theme="light"] {
  --accent: #d97706;
  --accent-hover: #b45309;
  --accent-subtle: rgba(217, 119, 6, 0.16);
}
```

---

## 5. Component Reference (v0.6.0)

| Component / Class | Purpose | Notes / Modifiers |
| :--- | :--- | :--- |
| `.cad-panel`, `__header`, `__body`, `__footer` | Structured panel frame | Supports sticky header & footer |
| `.cad-inspector-row`, `.cad-inspector-label` | 2-column property row | Controlled by `--inspector-label-width` |
| `.cad-subtitle`, `.cad-hint`, `.cad-hint--error` | Helper & validation text | Compact `11px` / `10px` muted copy |
| `.cad-label-wrap` + `.cad-help-icon` | Inline `?` help badge | Wrap `.cad-help-icon` in `<cad-tooltip>` |
| `<cad-tooltip text="..." shortcut="...">` | Crisp viewport-clamped tip | Supports multiline wrap (`220px` max) & keycap |
| `.cad-kbd` | Inline shortcut pill | Monospace keycap (`Shift`, `Alt`, `Space`) |
| `.cad-btn`, `.cad-btn-group` | Buttons & segmented control | `--primary`, `--ghost`, `--danger`, `--icon`, `--sm` |
| `.cad-input`, `.cad-select`, `.cad-checkbox`, `.cad-toggle`, `.cad-slider` | Core form controls | `--sm` variants for `22px` density |
| `<cad-number-input unit="mm">` | Drag-scrubbable numeric box | `Shift` `0.1×`, `Alt`/`Ctrl` `10×`, `input`/`change` |
| `.cad-vec3` + `.cad-vec3__axis--x/y/z` | SketchUp R/G/B 3-axis input | Red `X`, Green `Y`, Blue `Z` axis badges |
| `.cad-notice` | Flat callout banner | `--info`, `--warning`, `--danger`, `--success` |
| `.cad-progress`, `.cad-progress__bar` | Determinate / indeterminate bar | Add `--indeterminate` for unknown duration |
| `.cad-empty` | Empty / no-selection box | Dashed border + `.cad-empty__title` + `.cad-subtitle` |
| `.cad-kv-list`, `.cad-kv-item` | SketchUp Entity Info list | Label left / `tabular-nums` value right |
| `.cad-swatch-grid`, `.cad-swatch-card` | Material swatch selector | `.is-active` or `[aria-pressed="true"]` |
| `.cad-tabs`, `.cad-tab`, `.cad-tab-panel` | Compact tab strip | `.is-active` or `[aria-selected="true"]` |
| `<details class="cad-section">` | Native collapsible section | Zero JS required |
| `.cad-table-wrap`, `.cad-table` | Sticky-header BOM table | Use `.is-num` on numeric columns |
