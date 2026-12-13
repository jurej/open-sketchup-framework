/**
 * Precision CAD Design System — Custom Web Components (v0.6.0)
 * Zero-dependency, framework-agnostic (SketchUp HtmlDialog file://, Vue 3, React).
 * Registers: <cad-number-input> and <cad-tooltip>
 */
(function () {
  'use strict';

  function clamp(num, min, max) {
    if (Number.isFinite(min) && num < min) return min;
    if (Number.isFinite(max) && num > max) return max;
    return num;
  }

  function inferDecimals(stepStr, decimalsAttr) {
    if (decimalsAttr !== null && decimalsAttr !== undefined && decimalsAttr !== '') {
      var parsed = parseInt(decimalsAttr, 10);
      if (!Number.isNaN(parsed) && parsed >= 0) return parsed;
    }
    if (!stepStr || stepStr.indexOf('.') === -1) return 0;
    return stepStr.split('.')[1].length;
  }

  function roundTo(num, decimals) {
    var factor = Math.pow(10, decimals);
    return Math.round((num + Number.EPSILON) * factor) / factor;
  }

  /* ========================================================================
     <cad-number-input>
     Compact CAD numeric input with inline unit suffix, horizontal drag-scrub,
     Shift (0.1x) / Alt|Ctrl (10x) modifiers, arrow stepping, & input/change events.
     ======================================================================== */
  var NUMBER_INPUT_TEMPLATE = document.createElement('template');
  NUMBER_INPUT_TEMPLATE.innerHTML = [
    '<style>',
    '  :host {',
    '    display: inline-block;',
    '    width: 100%;',
    '    min-width: 0;',
    '    vertical-align: middle;',
    '    font-family: var(--font-sans, sans-serif);',
    '  }',
    '  .wrap {',
    '    position: relative;',
    '    display: flex;',
    '    align-items: center;',
    '    width: 100%;',
    '    height: var(--control-height, 26px);',
    '    background-color: var(--bg-input, #ffffff);',
    '    border: var(--border-width, 1px) solid var(--border-strong, #c4c4c4);',
    '    border-left-width: var(--cad-input-border-left-width, var(--border-width, 1px));',
    '    border-radius: var(--cad-input-radius, var(--radius-sm, 10px));',
    '    box-sizing: border-box;',
    '    transition: border-color 80ms ease, background-color 80ms ease;',
    '  }',
    '  :host([size="sm"]) .wrap {',
    '    height: var(--control-height-sm, 22px);',
    '  }',
    '  .wrap:hover:not(.is-disabled) {',
    '    border-color: var(--text-muted, #71717a);',
    '  }',
    '  .wrap.is-focused:not(.is-disabled),',
    '  .wrap.is-scrubbing:not(.is-disabled) {',
    '    border-color: var(--accent, #0076d1);',
    '  }',
    '  .wrap.is-scrubbing {',
    '    background-color: var(--accent-subtle, rgba(0, 118, 209, 0.14));',
    '  }',
    '  .wrap.is-disabled {',
    '    opacity: 0.5;',
    '    cursor: not-allowed;',
    '  }',
    '  input {',
    '    width: 100%;',
    '    min-width: 0;',
    '    height: 100%;',
    '    border: 0;',
    '    outline: none;',
    '    background: transparent;',
    '    padding: 0 6px;',
    '    margin: 0;',
    '    color: var(--text-primary, #18181b);',
    '    font-family: var(--font-mono, monospace);',
    '    font-variant-numeric: tabular-nums;',
    '    font-size: var(--text-base, 12px);',
    '    text-align: right;',
    '    cursor: ew-resize;',
    '    box-sizing: border-box;',
    '  }',
    '  :host([size="sm"]) input {',
    '    font-size: var(--text-sm, 11px);',
    '    padding: 0 5px;',
    '  }',
    '  .wrap.is-focused input {',
    '    cursor: text;',
    '  }',
    '  .wrap.is-disabled input {',
    '    cursor: not-allowed;',
    '  }',
    '  .unit {',
    '    flex-shrink: 0;',
    '    padding-right: 6px;',
    '    padding-left: 2px;',
    '    color: var(--text-muted, #71717a);',
    '    font-family: var(--font-sans, sans-serif);',
    '    font-size: var(--text-sm, 11px);',
    '    user-select: none;',
    '    cursor: ew-resize;',
    '    line-height: 1;',
    '  }',
    '  .unit[hidden] {',
    '    display: none;',
    '  }',
    '  .wrap.is-disabled .unit {',
    '    cursor: not-allowed;',
    '  }',
    '</style>',
    '<div class="wrap" part="container">',
    '  <input type="text" inputmode="decimal" autocomplete="off" spellcheck="false" part="input" />',
    '  <span class="unit" part="unit" hidden></span>',
    '</div>'
  ].join('\n');

  class CadNumberInput extends HTMLElement {
    static get observedAttributes() {
      return [
        'value',
        'unit',
        'min',
        'max',
        'step',
        'decimals',
        'disabled',
        'readonly',
        'placeholder',
        'aria-label'
      ];
    }

    constructor() {
      super();
      this.attachShadow({ mode: 'open' });
      this.shadowRoot.appendChild(NUMBER_INPUT_TEMPLATE.content.cloneNode(true));

      this._wrap = this.shadowRoot.querySelector('.wrap');
      this._input = this.shadowRoot.querySelector('input');
      this._unitEl = this.shadowRoot.querySelector('.unit');

      this._numericValue = 0;
      this._valueBeforeEdit = 0;
      this._isFocused = false;
      this._pointerState = null;

      this._onPointerDown = this._onPointerDown.bind(this);
      this._onPointerMove = this._onPointerMove.bind(this);
      this._onPointerUp = this._onPointerUp.bind(this);
      this._onFocus = this._onFocus.bind(this);
      this._onBlur = this._onBlur.bind(this);
      this._onKeyDown = this._onKeyDown.bind(this);
      this._onInput = this._onInput.bind(this);
    }

    connectedCallback() {
      if (!this.hasAttribute('value')) {
        this._numericValue = this._clampValue(0);
      } else {
        var parsed = parseFloat(this.getAttribute('value'));
        this._numericValue = Number.isFinite(parsed) ? this._clampValue(parsed) : 0;
      }

      this._syncUnit();
      this._syncFlags();
      this._renderValue();

      this._wrap.addEventListener('pointerdown', this._onPointerDown);
      this._input.addEventListener('focus', this._onFocus);
      this._input.addEventListener('blur', this._onBlur);
      this._input.addEventListener('keydown', this._onKeyDown);
      this._input.addEventListener('input', this._onInput);
    }

    disconnectedCallback() {
      this._wrap.removeEventListener('pointerdown', this._onPointerDown);
      this._input.removeEventListener('focus', this._onFocus);
      this._input.removeEventListener('blur', this._onBlur);
      this._input.removeEventListener('keydown', this._onKeyDown);
      this._input.removeEventListener('input', this._onInput);
      window.removeEventListener('pointermove', this._onPointerMove);
      window.removeEventListener('pointerup', this._onPointerUp);
      window.removeEventListener('pointercancel', this._onPointerUp);
    }

    attributeChangedCallback(name, oldVal, newVal) {
      if (oldVal === newVal) return;
      if (name === 'value') {
        var parsed = parseFloat(newVal);
        if (Number.isFinite(parsed)) {
          this._numericValue = this._clampValue(parsed);
          if (!this._isFocused) {
            this._renderValue();
          }
        }
      } else if (name === 'unit') {
        this._syncUnit();
      } else if (name === 'disabled' || name === 'readonly' || name === 'placeholder' || name === 'aria-label') {
        this._syncFlags();
      } else if (name === 'min' || name === 'max' || name === 'decimals' || name === 'step') {
        this._numericValue = this._clampValue(this._numericValue);
        if (!this._isFocused) {
          this._renderValue();
        }
      }
    }

    get value() {
      return this._formatValue(this._numericValue);
    }

    set value(val) {
      var parsed = parseFloat(val);
      if (!Number.isFinite(parsed)) return;
      this._numericValue = this._clampValue(parsed);
      this._renderValue();
    }

    get valueAsNumber() {
      return this._numericValue;
    }

    set valueAsNumber(num) {
      if (!Number.isFinite(num)) return;
      this._numericValue = this._clampValue(num);
      this._renderValue();
    }

    _getStep() {
      var s = parseFloat(this.getAttribute('step'));
      return Number.isFinite(s) && s > 0 ? s : 1;
    }

    _getDecimals() {
      return inferDecimals(this.getAttribute('step') || '1', this.getAttribute('decimals'));
    }

    _getMin() {
      var attr = this.getAttribute('min');
      if (attr === null || attr === '') return -Infinity;
      var n = parseFloat(attr);
      return Number.isFinite(n) ? n : -Infinity;
    }

    _getMax() {
      var attr = this.getAttribute('max');
      if (attr === null || attr === '') return Infinity;
      var n = parseFloat(attr);
      return Number.isFinite(n) ? n : Infinity;
    }

    _clampValue(num) {
      var decimals = this._getDecimals();
      var clamped = clamp(num, this._getMin(), this._getMax());
      return roundTo(clamped, Math.max(decimals, 4));
    }

    _formatValue(num) {
      var decimals = this._getDecimals();
      return roundTo(num, decimals).toFixed(decimals);
    }

    _renderValue() {
      this._input.value = this._formatValue(this._numericValue);
    }

    _syncUnit() {
      var unit = this.getAttribute('unit');
      if (unit) {
        this._unitEl.textContent = unit;
        this._unitEl.hidden = false;
      } else {
        this._unitEl.textContent = '';
        this._unitEl.hidden = true;
      }
    }

    _syncFlags() {
      var disabled = this.hasAttribute('disabled');
      var readonly = this.hasAttribute('readonly');
      this._input.disabled = disabled;
      this._input.readOnly = readonly;
      this._wrap.classList.toggle('is-disabled', disabled);

      var placeholder = this.getAttribute('placeholder');
      if (placeholder !== null) {
        this._input.placeholder = placeholder;
      }
      var ariaLabel = this.getAttribute('aria-label');
      if (ariaLabel !== null) {
        this._input.setAttribute('aria-label', ariaLabel);
      }
    }

    _emit(type) {
      this.dispatchEvent(new Event(type, { bubbles: true, composed: true }));
    }

    _modifierFactor(ev) {
      if (ev.shiftKey) return 0.1;
      if (ev.altKey || ev.ctrlKey || ev.metaKey) return 10;
      return 1;
    }

    _onPointerDown(ev) {
      if (ev.button !== 0) return;
      if (this.hasAttribute('disabled') || this.hasAttribute('readonly')) return;

      // If already focused inside the text box (not clicking the unit suffix), allow normal text cursor selection
      if (this._isFocused && ev.target === this._input) {
        return;
      }

      this._pointerState = {
        pointerId: ev.pointerId,
        startX: ev.clientX,
        startValue: this._numericValue,
        scrubbing: false,
        clickedUnit: ev.target === this._unitEl
      };

      try {
        this._wrap.setPointerCapture(ev.pointerId);
      } catch (_) {
        // Fallback to window listeners if synthetic pointer event lacks capture support
      }
      window.addEventListener('pointermove', this._onPointerMove);
      window.addEventListener('pointerup', this._onPointerUp);
      window.addEventListener('pointercancel', this._onPointerUp);
    }

    _onPointerMove(ev) {
      if (!this._pointerState) return;
      var dx = ev.clientX - this._pointerState.startX;

      if (!this._pointerState.scrubbing) {
        if (Math.abs(dx) < 3) return;
        this._pointerState.scrubbing = true;
        this._wrap.classList.add('is-scrubbing');
        if (this._isFocused) {
          this._input.blur();
        }
        ev.preventDefault();
      }

      var step = this._getStep();
      var factor = this._modifierFactor(ev);
      var decimals = this._getDecimals();
      // 4px horizontal travel per base step
      var stepsMoved = Math.round(dx / 4);
      var next = this._clampValue(
        this._pointerState.startValue + stepsMoved * step * factor
      );
      next = roundTo(next, Math.max(decimals, ev.shiftKey ? decimals + 1 : decimals));

      if (next !== this._numericValue) {
        this._numericValue = next;
        this._input.value = roundTo(next, Math.max(decimals, ev.shiftKey ? decimals + 1 : decimals)).toFixed(
          ev.shiftKey && decimals === 0 ? 1 : decimals
        );
        this._emit('input');
      }
    }

    _onPointerUp(ev) {
      if (!this._pointerState) return;
      var state = this._pointerState;
      this._pointerState = null;

      window.removeEventListener('pointermove', this._onPointerMove);
      window.removeEventListener('pointerup', this._onPointerUp);
      window.removeEventListener('pointercancel', this._onPointerUp);

      try {
        if (this._wrap.hasPointerCapture(state.pointerId)) {
          this._wrap.releasePointerCapture(state.pointerId);
        }
      } catch (_) {}

      this._wrap.classList.remove('is-scrubbing');

      if (state.scrubbing) {
        this._renderValue();
        if (this._numericValue !== state.startValue) {
          this._emit('change');
        }
      } else {
        // Click without dragging -> focus and select all for instant typing
        this._input.focus();
        this._input.select();
      }
    }

    _onFocus() {
      this._isFocused = true;
      this._valueBeforeEdit = this._numericValue;
      this._wrap.classList.add('is-focused');
    }

    _onBlur() {
      this._isFocused = false;
      this._wrap.classList.remove('is-focused');
      this._commitTextValue(true);
    }

    _onInput() {
      var raw = this._input.value.trim().replace(',', '.');
      if (raw === '' || raw === '-' || raw === '.') return;
      var parsed = parseFloat(raw);
      if (Number.isFinite(parsed)) {
        var clamped = this._clampValue(parsed);
        if (clamped !== this._numericValue) {
          this._numericValue = clamped;
          this._emit('input');
        }
      }
    }

    _commitTextValue(emitChange) {
      var raw = this._input.value.trim().replace(',', '.');
      var parsed = parseFloat(raw);
      var next = Number.isFinite(parsed) ? this._clampValue(parsed) : this._valueBeforeEdit;
      var changed = next !== this._valueBeforeEdit;
      this._numericValue = next;
      this._renderValue();
      if (emitChange && changed) {
        this._emit('input');
        this._emit('change');
      }
    }

    _onKeyDown(ev) {
      if (this.hasAttribute('disabled') || this.hasAttribute('readonly')) return;

      if (ev.key === 'ArrowUp' || ev.key === 'ArrowDown') {
        ev.preventDefault();
        var dir = ev.key === 'ArrowUp' ? 1 : -1;
        var step = this._getStep() * this._modifierFactor(ev);
        var prev = this._numericValue;
        var next = this._clampValue(prev + dir * step);
        if (next !== prev) {
          this._numericValue = next;
          this._valueBeforeEdit = next;
          this._renderValue();
          this._input.select();
          this._emit('input');
          this._emit('change');
        }
      } else if (ev.key === 'Enter') {
        ev.preventDefault();
        this._commitTextValue(true);
        this._input.blur();
      } else if (ev.key === 'Escape') {
        ev.preventDefault();
        this._numericValue = this._valueBeforeEdit;
        this._renderValue();
        this._input.blur();
      }
    }
  }

  /* ========================================================================
     <cad-tooltip>
     Fast, crisp, non-rounded tooltip for icon-only toolbars and narrow panels.
     Uses position: fixed with viewport clamping so overflow containers never clip.
     ======================================================================== */
  var TOOLTIP_TEMPLATE = document.createElement('template');
  TOOLTIP_TEMPLATE.innerHTML = [
    '<style>',
    '  :host {',
    '    display: inline-flex;',
    '    align-items: center;',
    '    position: relative;',
    '  }',
    '  .tip {',
    '    position: fixed;',
    '    z-index: 9999;',
    '    pointer-events: none;',
    '    opacity: 0;',
    '    visibility: hidden;',
    '    display: inline-flex;',
    '    align-items: center;',
    '    gap: 6px;',
    '    width: max-content;',
    '    max-width: 220px;',
    '    padding: 4px 8px;',
    '    background-color: var(--bg-tooltip, #18181b);',
    '    color: var(--text-tooltip, #fafafa);',
    '    border: 1px solid var(--border-tooltip, #27272a);',
    '    border-radius: 0;',
    '    font-family: var(--font-sans, sans-serif);',
    '    font-size: var(--text-sm, 11px);',
    '    font-weight: 500;',
    '    line-height: 1.35;',
    '    white-space: normal;',
    '    transition: opacity 60ms ease;',
    '  }',
    '  .tip.is-visible {',
    '    opacity: 1;',
    '    visibility: visible;',
    '  }',
    '  .tip__key {',
    '    flex-shrink: 0;',
    '    padding: 0 4px;',
    '    border: 1px solid rgba(255, 255, 255, 0.22);',
    '    background-color: rgba(255, 255, 255, 0.08);',
    '    font-family: var(--font-mono, monospace);',
    '    font-size: var(--text-xs, 10px);',
    '    line-height: 1.4;',
    '    color: var(--text-tooltip, #fafafa);',
    '  }',
    '  .tip__key[hidden] {',
    '    display: none;',
    '  }',
    '</style>',
    '<slot></slot>',
    '<div class="tip" role="tooltip"><span class="tip__text"></span><kbd class="tip__key" hidden></kbd></div>'
  ].join('\n');

  class CadTooltip extends HTMLElement {
    static get observedAttributes() {
      return ['text', 'shortcut', 'placement'];
    }

    constructor() {
      super();
      this.attachShadow({ mode: 'open' });
      this.shadowRoot.appendChild(TOOLTIP_TEMPLATE.content.cloneNode(true));

      this._tip = this.shadowRoot.querySelector('.tip');
      this._textEl = this.shadowRoot.querySelector('.tip__text');
      this._keyEl = this.shadowRoot.querySelector('.tip__key');
      this._show = this._show.bind(this);
      this._hide = this._hide.bind(this);
    }

    connectedCallback() {
      this._syncText();
      this.addEventListener('mouseenter', this._show);
      this.addEventListener('mouseleave', this._hide);
      this.addEventListener('focusin', this._show);
      this.addEventListener('focusout', this._hide);
      window.addEventListener('scroll', this._hide, true);
    }

    disconnectedCallback() {
      this.removeEventListener('mouseenter', this._show);
      this.removeEventListener('mouseleave', this._hide);
      this.removeEventListener('focusin', this._show);
      this.removeEventListener('focusout', this._hide);
      window.removeEventListener('scroll', this._hide, true);
    }

    attributeChangedCallback(name) {
      if (name === 'text' || name === 'shortcut') this._syncText();
    }

    _syncText() {
      this._textEl.textContent = this.getAttribute('text') || '';
      var shortcut = this.getAttribute('shortcut');
      if (shortcut) {
        this._keyEl.textContent = shortcut;
        this._keyEl.hidden = false;
      } else {
        this._keyEl.textContent = '';
        this._keyEl.hidden = true;
      }
    }

    _show() {
      var text = this.getAttribute('text');
      if (!text) return;
      this._syncText();
      this._tip.classList.add('is-visible');
      this._position();
    }

    _hide() {
      this._tip.classList.remove('is-visible');
    }

    _position() {
      var rect = this.getBoundingClientRect();
      var tipRect = this._tip.getBoundingClientRect();
      var placement = this.getAttribute('placement') || 'top';
      var gap = 5;
      var top = 0;
      var left = 0;

      if (placement === 'bottom') {
        top = rect.bottom + gap;
        left = rect.left + (rect.width - tipRect.width) / 2;
      } else if (placement === 'left') {
        top = rect.top + (rect.height - tipRect.height) / 2;
        left = rect.left - tipRect.width - gap;
      } else if (placement === 'right') {
        top = rect.top + (rect.height - tipRect.height) / 2;
        left = rect.right + gap;
      } else {
        top = rect.top - tipRect.height - gap;
        left = rect.left + (rect.width - tipRect.width) / 2;
      }

      // Flip top <-> bottom if clipped vertically
      if (placement === 'top' && top < 4) {
        top = rect.bottom + gap;
      } else if (placement === 'bottom' && top + tipRect.height > window.innerHeight - 4) {
        top = rect.top - tipRect.height - gap;
      }

      // Clamp horizontally and vertically inside viewport
      left = Math.max(4, Math.min(left, window.innerWidth - tipRect.width - 4));
      top = Math.max(4, Math.min(top, window.innerHeight - tipRect.height - 4));

      this._tip.style.left = Math.round(left) + 'px';
      this._tip.style.top = Math.round(top) + 'px';
    }
  }

  if (!customElements.get('cad-number-input')) {
    customElements.define('cad-number-input', CadNumberInput);
  }
  if (!customElements.get('cad-tooltip')) {
    customElements.define('cad-tooltip', CadTooltip);
  }
})();
