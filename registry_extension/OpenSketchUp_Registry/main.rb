# Open SketchUp Registry - Middleware Bus
# ============================================================================
# This extension owns the OpenSketchUp namespace and acts as a lightweight
# middleware bus between plugins. It provides five coordinated services:
#
#   1. Service registry  — discoverable capabilities (request/response RPC)
#   2. Event bus         — semantic publish/subscribe topics
#   3. Shared state      — namespaced in-memory store (session scope)
#   4. Transactions      — coordinated undo-operation depth tracking, shared
#                          by every framework-conforming plugin
#   5. Panel host        — one shared HtmlDialog that plugins mount panels into
#
# Other extensions must NEVER define or reopen this namespace. They interact
# with it conditionally via their own inlined helper adapters.
# ============================================================================

module OpenSketchUp
  module Registry
    VERSION = '0.3.0'.freeze

    # capability_id => { provider_id => entry }
    # (||= so a dev-time `load` of this file doesn't wipe all registrations —
    # providers' @capabilities_registered guards would never re-register.)
    @providers   ||= Hash.new { |hash, key| hash[key] = {} }
    # topic => [callable, ...]
    @subscribers ||= Hash.new { |hash, key| hash[key] = [] }
    # topic => { id_str => callable } (for reload-safe deduplication)
    @subscriber_ids ||= Hash.new { |hash, key| hash[key] = {} }
    # namespace => { key => value }
    @state       ||= Hash.new { |hash, key| hash[key] = {} }
    # panel_id => entry
    @panels      ||= {}
    # model => Integer (open undo-operation depth, shared across plugins)
    @op_depth    ||= Hash.new(0)
    # Events published inside an open transaction are queued here and
    # dispatched only when the outermost operation commits. They are
    # discarded if the operation aborts, so subscribers never react to
    # rolled-back model state.
    @event_queue ||= []

    # =====================================================================
    # 1. SERVICE REGISTRY (CAPABILITIES)
    # =====================================================================

    # Register a capability provider.
    #
    #   provider:   identifier string; inferred from the callable's owner
    #               (e.g. "JaneDoe::FaceSelector") when omitted
    #   priority:   Integer; higher wins when several plugins provide the
    #               same capability_id (ties: most recently registered wins)
    #   parameters: optional Hash describing the keyword-argument contract,
    #               e.g. { min_area: "Float (sq in)", max_area: "Float (sq in)" }
    #
    # Returns the stored entry.
    def self.register(capability_id, version:, callable:, description: '',
                      provider: nil, priority: 0, parameters: nil)
      provider = (provider || infer_provider(callable)).to_s
      entry = {
        capability: capability_id.to_s,
        provider: provider,
        version: version,
        description: description,
        parameters: parameters,
        priority: priority,
        callable: callable,
        registered_at: Time.now
      }
      @providers[capability_id.to_s][provider] = entry
      entry
    end

    # Look up a capability. Without `provider`, returns the effective
    # provider entry (highest priority, then most recent). With `provider`,
    # returns that specific provider's entry or nil.
    def self.find(capability_id, provider: nil)
      entries = @providers.fetch(capability_id.to_s, nil)
      return nil if entries.nil? || entries.empty?

      if provider
        entries[provider.to_s]
      else
        entries.values.max_by { |e| [e[:priority], e[:registered_at]] }
      end
    end

    # All provider entries for a capability, keyed by provider id.
    def self.providers(capability_id)
      @providers.fetch(capability_id.to_s, {}).dup
    end

    # capability_id => effective provider entry, for every registered id.
    def self.list
      @providers.keys.each_with_object({}) do |capability_id, result|
        entry = find(capability_id)
        result[capability_id] = entry if entry
      end
    end

    def self.available?(capability_id)
      !find(capability_id).nil?
    end

    # Invoke a capability. `provider:` selects a specific provider; all other
    # arguments are forwarded to the callable. Prefer keyword arguments in
    # capability contracts — they survive AI-generated signature drift.
    def self.call(capability_id, *args, provider: nil, **kwargs, &block)
      entry = find(capability_id, provider: provider)
      unless entry
        raise ArgumentError,
              "OpenSketchUp::Registry: Capability '#{capability_id}' not found."
      end

      entry[:callable].call(*args, **kwargs, &block)
    end

    def self.unregister(capability_id, provider: nil)
      key = capability_id.to_s
      if provider
        entries = @providers.fetch(key, nil)
        return nil unless entries

        removed = entries.delete(provider.to_s)
        @providers.delete(key) if entries.empty?
        removed
      else
        @providers.delete(key)
      end
    end

    # =====================================================================
    # 2. EVENT BUS (PUBLISH / SUBSCRIBE)
    # =====================================================================

    # Subscribe a callable (or block) to a topic. The callable receives the
    # payload Hash as a single argument. Pass `id:` (e.g. your plugin name)
    # so reloading your plugin replaces the existing listener instead of
    # registering a duplicate.
    def self.subscribe(topic, callable: nil, id: nil, &block)
      subscriber = callable || block
      raise ArgumentError, 'OpenSketchUp::Registry: subscribe requires a callable or block.' unless subscriber

      key = topic.to_s
      if id
        id_key = id.to_s
        ids = @subscriber_ids[key]
        if (previous = ids[id_key])
          @subscribers.fetch(key, []).delete(previous)
        end
        ids[id_key] = subscriber
      end

      @subscribers[key] << subscriber
      subscriber
    end

    def self.unsubscribe(topic, callable = nil, id: nil)
      key = topic.to_s
      subs = @subscribers.fetch(key, nil)
      return nil unless subs

      ids = @subscriber_ids.fetch(key, nil)
      if id && ids
        callable ||= ids.delete(id.to_s)
        @subscriber_ids.delete(key) if ids.empty?
      end
      return nil unless callable

      removed = subs.delete(callable)
      if ids
        ids.delete_if { |_, sub| sub.equal?(callable) }
        @subscriber_ids.delete(key) if ids.empty?
      end
      @subscribers.delete(key) if subs.empty?
      removed
    end

    # Publish a payload to a topic (`publish('walls.done', count: 4)`).
    # If any coordinated undo operation is currently open, delivery is
    # deferred until the outermost operation commits (and dropped if it
    # aborts). Returns the number of subscribers notified (0 when queued).
    def self.publish(topic, **payload)
      if @op_depth.values.sum > 0
        @event_queue << [topic.to_s, payload]
        return 0
      end

      dispatch_event(topic.to_s, payload)
    end

    # =====================================================================
    # 3. SHARED STATE (NAMESPACED IN-MEMORY STORE)
    # =====================================================================
    # Session-scoped key/value store partitioned by namespace so plugins can
    # share data without colliding inside AttributeDictionaries. Not persisted
    # to the .skp file — use entity attribute dictionaries for model data.

    def self.state_set(namespace, key, value)
      @state[namespace.to_s][key.to_s] = value
    end

    def self.state_get(namespace, key, default: nil)
      # fetch (not @state[ns]) so reads don't leave empty-namespace residue
      @state.fetch(namespace.to_s, {}).fetch(key.to_s, default)
    end

    # All keys under one namespace (a copy).
    def self.state_slice(namespace)
      @state.fetch(namespace.to_s, {}).dup
    end

    def self.state_delete(namespace, key)
      ns = @state.fetch(namespace.to_s, nil)
      return nil unless ns

      removed = ns.delete(key.to_s)
      @state.delete(namespace.to_s) if ns.empty?
      removed
    end

    def self.state_clear(namespace)
      @state.delete(namespace.to_s)
    end

    def self.state_namespaces
      @state.keys
    end

    # =====================================================================
    # 4. TRANSACTION COORDINATION (SHARED OPERATION DEPTH)
    # =====================================================================
    # Helpers.undo_wrap in every framework plugin consults this shared depth
    # counter. When Plugin A performs work inside Plugin B's open operation,
    # the inner wrapper yields to the existing transaction instead of nesting
    # model.start_operation — which would commit/corrupt the outer one.

    def self.operation_depth(model)
      @op_depth[model]
    end

    def self.operation_open?(model)
      @op_depth[model] > 0
    end

    # +1 without side effects (nested wraps, or the outermost entry point).
    def self.operation_enter(model)
      @op_depth[model] += 1
    end

    # -1 for nested wraps that neither commit nor abort.
    def self.operation_leave(model)
      decrement_operation(model)
    end

    # -1 and flush queued events once no operations remain open.
    def self.operation_commit(model)
      decrement_operation(model)
      flush_event_queue if @op_depth.empty?
    end

    # -1 and discard queued events once no operations remain open.
    def self.operation_abort(model)
      decrement_operation(model)
      @event_queue.clear if @op_depth.empty?
    end

    # =====================================================================
    # 5. PANEL HOST (SHARED HtmlDialog)
    # =====================================================================
    # Plugins register lightweight panels (HTML strings or callables
    # returning HTML) that all render inside ONE HtmlDialog — one CEF
    # process instead of one browser instance per plugin.
    #
    # Interactivity: <script> blocks inside panel HTML do NOT execute
    # (content is injected via innerHTML), but inline handlers like onclick
    # DO work. Panels call OSFHub.send('your.panel.id', {action: ...}) from
    # JS; the payload reaches `handler` (a callable receiving a payload
    # Hash). If the handler returns a String, it re-renders the panel.
    #
    #   <button onclick="OSFHub.send('my.panel', {cmd: 'refresh'})">Go</button>

    def self.register_panel(panel_id, title:, html:, provider: nil, handler: nil)
      @panels[panel_id.to_s] = {
        id: panel_id.to_s,
        title: title,
        html: html,
        provider: provider,
        handler: handler
      }
    end

    def self.unregister_panel(panel_id)
      @panels.delete(panel_id.to_s)
    end

    def self.panels
      @panels.dup
    end

    BUS_EXPLORER_ID = '__bus_explorer__'.freeze

    # Open the shared hub dialog (or bring it to front and refresh its panel
    # list if already open). Retains @hub_dialog so Ruby GC does not close the
    # window while it is open.
    def self.show_hub
      require 'json'

      index = hub_panel_index
      if @hub_dialog && @hub_dialog.visible?
        @hub_dialog.execute_script("OSFHub.setPanels(#{JSON.generate(index)})")
        @hub_dialog.bring_to_front
        return @hub_dialog
      end

      dialog = UI::HtmlDialog.new(
        dialog_title: 'Open SketchUp Hub',
        preferences_key: 'OpenSketchUp_Hub',
        scrollable: true,
        resizable: true,
        width: 660,
        height: 500,
        style: UI::HtmlDialog::STYLE_DIALOG
      )

      dialog.add_action_callback('osf_open_panel') do |_, panel_id|
        html = if panel_id.to_s == BUS_EXPLORER_ID
                 bus_explorer_html
               elsif (panel = @panels[panel_id.to_s])
                 panel[:html].respond_to?(:call) ? panel[:html].call : panel[:html]
               else
                 '<p>Panel not found.</p>'
               end
        dialog.execute_script("OSFHub.render(#{JSON.generate(html.to_s)})")
      end

      dialog.add_action_callback('osf_panel_msg') do |_, panel_id, payload_json|
        payload = begin
          JSON.parse(payload_json.to_s)
        rescue StandardError
          {}
        end
        result = panel_dispatch(panel_id, payload)
        if result.is_a?(String)
          dialog.execute_script("OSFHub.render(#{JSON.generate(result)})")
        end
      end

      dialog.set_on_closed { @hub_dialog = nil if @hub_dialog.equal?(dialog) }
      dialog.set_html(hub_html(index))
      @hub_dialog = dialog
      dialog.show
      dialog
    end

    # Route a hub-panel message to its provider's handler. Returns the
    # handler's result (String => hub re-renders the panel, nil => no-op).
    def self.panel_dispatch(panel_id, payload)
      panel = @panels[panel_id.to_s]
      return nil unless panel && panel[:handler]

      begin
        panel[:handler].call(payload)
      rescue StandardError => e
        puts "OpenSketchUp::Registry: panel '#{panel_id}' handler raised: #{e.message}"
        puts e.backtrace.join("\n") if e.backtrace
        nil
      end
    end

    # =====================================================================
    # INTROSPECTION (for AI agents and tooling)
    # =====================================================================
    # Structured, callable-free views of the bus. AI coding agents should use
    # these to discover capability contracts instead of hardcoding IDs.

    # Full metadata for one capability's effective provider (or a specific
    # provider). Same as find() minus the :callable reference.
    def self.describe(capability_id, provider: nil)
      entry = find(capability_id, provider: provider)
      entry && entry.reject { |key, _| key == :callable }
    end

    # Every capability's effective provider, described.
    def self.describe_all
      list.transform_values { |entry| entry.reject { |key, _| key == :callable } }
    end

    # One-call snapshot of the whole bus: capabilities (all providers),
    # event topics, state namespaces, and panels. Designed for AI agents
    # exploring what the installed ecosystem can already do.
    def self.catalog
      {
        version: VERSION,
        capabilities: @providers.each_with_object({}) do |(id, providers), out|
          out[id] = providers.values.map { |e| e.reject { |k, _| k == :callable } }
        end,
        topics: @subscribers.keys,
        state_namespaces: @state.keys,
        panels: @panels.values.map { |p| p.reject { |k, _| k == :handler } }
      }
    end

    # =====================================================================
    # INTERNALS
    # =====================================================================

    def self.infer_provider(callable)
      receiver = callable.respond_to?(:receiver) ? callable.receiver : nil
      if receiver.respond_to?(:name) && receiver.name
        receiver.name
      else
        callable.to_s
      end
    end
    private_class_method :infer_provider

    def self.dispatch_event(topic, payload)
      subscribers = @subscribers.fetch(topic, nil)
      return 0 if subscribers.nil? || subscribers.empty?

      notified = 0
      subscribers.dup.each do |subscriber|
        begin
          subscriber.call(payload)
          notified += 1
        rescue StandardError => e
          # Isolate subscribers: one crashing listener never breaks the
          # emitter or the other listeners.
          puts "OpenSketchUp::Registry: subscriber for '#{topic}' raised: #{e.message}"
          puts e.backtrace.join("\n") if e.backtrace
        end
      end
      notified
    end
    private_class_method :dispatch_event

    def self.flush_event_queue
      queue = @event_queue
      @event_queue = []
      queue.each { |topic, payload| dispatch_event(topic, payload) }
    end
    private_class_method :flush_event_queue

    def self.decrement_operation(model)
      remaining = @op_depth[model] - 1
      if remaining <= 0
        @op_depth.delete(model)
      else
        @op_depth[model] = remaining
      end
    end
    private_class_method :decrement_operation

    def self.hub_panel_index
      [{ id: BUS_EXPLORER_ID, title: 'Bus Explorer' }] +
        @panels.values.map { |p| { id: p[:id], title: p[:title] } }
    end
    private_class_method :hub_panel_index

    def self.escape_html(text)
      text.to_s.gsub(/[&<>"']/, {
        '&' => '&amp;',
        '<' => '&lt;',
        '>' => '&gt;',
        '"' => '&quot;',
        "'" => '&#39;'
      })
    end
    private_class_method :escape_html

    def self.bus_explorer_html
      require 'json'
      cat = catalog
      caps_html = if cat[:capabilities].empty?
                    '<p class="muted">No capabilities registered yet.</p>'
                  else
                    rows = cat[:capabilities].flat_map do |cap_id, entries|
                      entries.map do |e|
                        params = e[:parameters] ? escape_html(JSON.generate(e[:parameters])) : '—'
                        "<tr><td><code>#{escape_html(cap_id)}</code></td>" \
                        "<td>#{escape_html(e[:provider])}</td>" \
                        "<td>#{escape_html(e[:version])}</td>" \
                        "<td><code>#{params}</code></td></tr>"
                      end
                    end.join
                    '<table><thead><tr><th>Capability</th><th>Provider</th>' \
                    "<th>Version</th><th>Parameters</th></tr></thead><tbody>#{rows}</tbody></table>"
                  end

      topics_html = if cat[:topics].empty?
                      '<span class="muted">None</span>'
                    else
                      cat[:topics].map { |t| "<code>#{escape_html(t)}</code>" }.join(', ')
                    end

      state_html = if cat[:state_namespaces].empty?
                     '<span class="muted">None</span>'
                   else
                     cat[:state_namespaces].map { |ns| "<code>#{escape_html(ns)}</code>" }.join(', ')
                   end

      catalog_json = escape_html(JSON.pretty_generate(cat))
      <<~HTML
        <div class="explorer">
          <div class="explorer-header">
            <h2>Open SketchUp Bus <small>v#{escape_html(VERSION)}</small></h2>
            <div class="actions">
              <button onclick="OSFHub.open('#{BUS_EXPLORER_ID}')">Refresh</button>
              <button onclick="OSFHub.copyById('osf-catalog-json', this)">Copy Catalog JSON</button>
            </div>
          </div>
          <h3>Capabilities (#{cat[:capabilities].length})</h3>
          #{caps_html}
          <h3>Event Topics (#{cat[:topics].length})</h3>
          <p>#{topics_html}</p>
          <h3>Shared State Namespaces (#{cat[:state_namespaces].length})</h3>
          <p>#{state_html}</p>
          <details>
            <summary>Raw Catalog JSON (for AI prompts)</summary>
            <pre id="osf-catalog-json">#{catalog_json}</pre>
          </details>
        </div>
      HTML
    end
    private_class_method :bus_explorer_html

    def self.hub_html(panels)
      index = JSON.generate(panels).gsub('</', '<\/')
      initial_html = JSON.generate(bus_explorer_html).gsub('</', '<\/')
      <<~HTML
        <!DOCTYPE html>
        <html>
        <head>
          <meta charset="utf-8">
          <style>
            body { font-family: system-ui, sans-serif; margin: 0; display: flex; height: 100vh; font-size: 13px; }
            nav { width: 180px; background: #2b2b2b; color: #ddd; padding: 8px; overflow-y: auto; }
            nav button { display: block; width: 100%; margin: 4px 0; padding: 8px;
                         text-align: left; border: 0; border-radius: 4px; cursor: pointer; }
            nav p.empty { font-size: 12px; color: #aaa; padding: 8px 4px; margin: 0; }
            main { flex: 1; padding: 16px; overflow-y: auto; }
            .explorer-header { display: flex; justify-content: space-between; align-items: center; gap: 8px; }
            .explorer-header h2 { margin: 0; font-size: 16px; }
            .explorer-header .actions button { margin-left: 6px; padding: 5px 10px; cursor: pointer; }
            table { width: 100%; border-collapse: collapse; margin: 8px 0 16px; font-size: 12px; }
            th, td { border: 1px solid #ddd; padding: 6px; text-align: left; vertical-align: top; }
            th { background: #f5f5f5; }
            .muted { color: #666; }
            pre { background: #f6f8fa; padding: 10px; border-radius: 4px; overflow-x: auto; font-size: 11px; }
          </style>
        </head>
        <body>
          <nav id="nav"></nav>
          <main id="content"></main>
          <script>
            window.OSFHub = {
              render: function (html) { document.getElementById('content').innerHTML = html; },
              open: function (panelId) { sketchup.osf_open_panel(panelId); },
              send: function (panelId, payload) {
                sketchup.osf_panel_msg(panelId, JSON.stringify(payload || {}));
              },
              copyById: function (elId, btn) {
                var el = document.getElementById(elId);
                if (!el) return;
                var text = el.textContent;
                var done = function () {
                  if (!btn) return;
                  var prev = btn.textContent;
                  btn.textContent = 'Copied!';
                  setTimeout(function () { btn.textContent = prev; }, 1200);
                };
                if (navigator.clipboard && navigator.clipboard.writeText) {
                  navigator.clipboard.writeText(text).then(done).catch(function () {
                    OSFHub._fallbackCopy(text);
                    done();
                  });
                } else {
                  OSFHub._fallbackCopy(text);
                  done();
                }
              },
              _fallbackCopy: function (text) {
                var ta = document.createElement('textarea');
                ta.value = text;
                ta.style.position = 'fixed';
                ta.style.opacity = '0';
                document.body.appendChild(ta);
                ta.select();
                try { document.execCommand('copy'); } catch (e) {}
                document.body.removeChild(ta);
              },
              setPanels: function (panels) {
                var nav = document.getElementById('nav');
                nav.innerHTML = '';
                if (!panels || panels.length === 0) {
                  var empty = document.createElement('p');
                  empty.className = 'empty';
                  empty.textContent = 'No plugin panels registered yet.';
                  nav.appendChild(empty);
                  return;
                }
                panels.forEach(function (panel) {
                  var button = document.createElement('button');
                  button.textContent = panel.title;
                  button.onclick = function () { sketchup.osf_open_panel(panel.id); };
                  nav.appendChild(button);
                });
              }
            };
            OSFHub.setPanels(#{index});
            OSFHub.render(#{initial_html});
          </script>
        </body>
        </html>
      HTML
    end
    private_class_method :hub_html

    unless file_loaded?(__FILE__)
      UI.menu('Extensions').add_item('Open SketchUp Hub') { show_hub }
      file_loaded(__FILE__)
    end
  end
end
