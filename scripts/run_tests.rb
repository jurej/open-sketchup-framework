#!/usr/bin/env ruby
# Headless Minitest runner for CI and local verification without SketchUp.
# Runs registry_extension/tests/TC_Registry.rb plus Helpers and packaging checks.
#
# Usage: ruby scripts/run_tests.rb

require 'minitest/autorun'
require 'json'

# Minimal SketchUp / TestUp stubs for headless execution
module TestUp
  class TestCase < Minitest::Test; end
end
$LOADED_FEATURES << 'testup/testcase.rb'

$osf_loaded_files = {}
def file_loaded?(file)
  $osf_loaded_files[file]
end

def file_loaded(file)
  $osf_loaded_files[file] = true
end

# Minimal String#to_l and Numeric#to_l stub matching SketchUp's Length parsing
class String
  def to_l
    s = strip
    case s
    when /\A([+-]?\d+(?:\.\d+)?)\s*mm\z/i then Regexp.last_match(1).to_f / 25.4
    when /\A([+-]?\d+(?:\.\d+)?)\s*cm\z/i then Regexp.last_match(1).to_f / 2.54
    when /\A([+-]?\d+(?:\.\d+)?)\s*m\z/i  then Regexp.last_match(1).to_f / 0.0254
    when /\A([+-]?\d+(?:\.\d+)?)\s*(?:"|in)?\z/i then Regexp.last_match(1).to_f
    else
      raise ArgumentError, "Cannot convert #{inspect} to Length"
    end
  end
end

class Numeric
  def to_l
    to_f
  end
end

module Sketchup
  class Face
    attr_accessor :material, :layer
  end

  class Edge
    attr_accessor :layer
  end

  class Layer
    attr_reader :name
    def initialize(name)
      @name = name
    end
  end

  class Layers
    def initialize
      @by_name = {}
    end

    def [](name)
      @by_name[name]
    end

    def add(name)
      @by_name[name] ||= Layer.new(name)
    end
  end

  class Group
    attr_reader :entities
    attr_accessor :layer
    def initialize(entities = [])
      @entities = entities
    end
  end

  class ComponentDefinition
    attr_reader :entities
    def initialize(entities = [])
      @entities = entities
    end
  end

  class ComponentInstance
    attr_reader :definition
    attr_accessor :layer
    def initialize(defn)
      @definition = defn
    end
  end

  class AppObserver; end

  class MockModel
    attr_reader :layers
    def initialize
      @layers = Layers.new
    end
  end

  @model = MockModel.new
  @observers = []
  @defaults = Hash.new { |h, k| h[k] = {} }

  def self.active_model
    @model
  end

  def self.add_observer(obs)
    @observers << obs
  end

  def self.observers
    @observers
  end

  def self.write_default(section, key, value)
    @defaults[section][key] = value
  end

  def self.read_default(section, key, default = nil)
    @defaults[section].fetch(key, default)
  end

  def self.format_length(length_inches)
    format('%.2f"', length_inches.to_f)
  end
end

module UI
  class Menu
    attr_reader :items, :submenus
    def initialize
      @items = []
      @submenus = []
    end

    def add_item(name, &blk)
      @items << [name, blk]
    end

    def add_submenu(name)
      sub = Menu.new
      @submenus << [name, sub]
      sub
    end
  end

  class HtmlDialog
    STYLE_DIALOG = 0
    attr_reader :opts, :scripts, :html, :file, :callbacks, :shown, :brought_to_front
    def initialize(opts)
      @opts = opts
      @scripts = []
      @callbacks = {}
      @visible = false
    end

    def add_action_callback(name, &blk)
      @callbacks[name.to_s] = blk
    end

    def set_on_closed(&blk)
      @on_closed = blk
    end

    def set_html(h)
      @html = h
    end

    def set_file(path)
      @file = path
    end

    def show
      @visible = true
      @shown = true
    end

    def visible?
      @visible
    end

    def bring_to_front
      @brought_to_front = true
    end

    def execute_script(script)
      @scripts << script
    end

    def close
      @visible = false
      @on_closed&.call
    end
  end

  @menus = Hash.new { |h, k| h[k] = Menu.new }
  @timers = []

  def self.menu(name)
    @menus[name]
  end

  def self.start_timer(delay, repeat, &blk)
    @timers << [delay, repeat, blk]
  end

  def self.timers
    @timers
  end
end

ROOT = File.expand_path('..', __dir__)
$LOAD_PATH.unshift(File.join(ROOT, 'registry_extension'))

require File.join(ROOT, 'registry_extension', 'tests', 'TC_Registry')
require File.join(ROOT, 'src', 'open_sketchup_helpers')

class TC_FrameworkHeadless < Minitest::Test
  def test_registry_registers_hub_menu_item
    items = UI.menu('Extensions').items.map(&:first)
    assert_includes(items, 'Open SketchUp Hub')
  end

  def test_show_hub_reuses_visible_dialog_and_renders_bus_explorer
    d1 = OpenSketchUp::Registry.show_hub
    assert_includes(d1.html, 'Bus Explorer')
    assert_includes(d1.html, 'Copy Catalog JSON')

    d2 = OpenSketchUp::Registry.show_hub
    assert_same(d1, d2)
    assert(d1.brought_to_front)
    assert(d1.scripts.any? { |s| s.start_with?('OSFHub.setPanels(') })

    d1.close
    d3 = OpenSketchUp::Registry.show_hub
    refute_same(d1, d3)
    d3.close
  end

  def test_helpers_add_menu_item_caches_submenu
    before = UI.menu('Extensions').submenus.length
    OpenSketchUpHelpers.add_menu_item('CachedSuite', 'A') {}
    OpenSketchUpHelpers.add_menu_item('CachedSuite', 'B') {}
    assert_equal(before + 1, UI.menu('Extensions').submenus.length)
  end

  def test_helpers_collect_recursive_deduplicates_component_definitions
    f1 = Sketchup::Face.new
    f2 = Sketchup::Face.new
    defn = Sketchup::ComponentDefinition.new([f1, f2])
    c1 = Sketchup::ComponentInstance.new(defn)
    c2 = Sketchup::ComponentInstance.new(defn)
    assert_equal([f1, f2], OpenSketchUpHelpers.get_faces([c1, c2], recursive: true))
  end

  def test_helpers_html_dialog_namespaces_key_and_tracks_open_dialogs
    d = OpenSketchUpHelpers.html_dialog(title: 'Settings', html: '<p>hi</p>')
    assert_equal('OpenSketchUpHelpers_Settings', d.opts[:preferences_key])
    assert_includes(OpenSketchUpHelpers.instance_variable_get(:@open_dialogs), d)
    d.close
    refute_includes(OpenSketchUpHelpers.instance_variable_get(:@open_dialogs), d)
  end

  def test_helpers_html_dialog_supports_file_bounds_and_callbacks
    assert_raises(ArgumentError) { OpenSketchUpHelpers.html_dialog(title: 'Empty') }

    applied = nil
    d = OpenSketchUpHelpers.html_dialog(
      title: 'Inspector',
      file: '/tmp/dialog.html',
      width: 300,
      height: 480,
      min_width: 260,
      max_width: 420,
      callbacks: { 'apply' => ->(payload) { applied = payload } }
    )
    assert_equal('/tmp/dialog.html', d.file)
    assert_nil(d.html)
    assert_equal(260, d.opts[:min_width])
    assert_equal(420, d.opts[:max_width])
    d.callbacks['apply'].call(nil, '{"ok":true}')
    assert_equal('{"ok":true}', applied)
    d.close
  end

  def test_helpers_cad_dialog_inlines_ui_assets_and_theme
    custom_css = ':root[data-theme="dark"] { --accent: #ff5500; }'
    d = OpenSketchUpHelpers.cad_dialog(
      title: 'Quick Extrude',
      body: '<div class="cad-panel"><p>Body</p></div>',
      theme: 'dark',
      theme_css: custom_css
    )
    assert_includes(d.html, 'data-theme="dark"')
    assert_includes(d.html, '--accent:')
    assert_includes(d.html, '.cad-panel')
    assert_includes(d.html, 'cad-number-input')
    assert_includes(d.html, custom_css)
    assert(d.html.index('.cad-panel') < d.html.index(custom_css), 'theme_css must follow components.css')
    assert_includes(d.html, '<div class="cad-panel"><p>Body</p></div>')
    d.close
  end

  def test_show_hub_uses_precision_cad_ui
    d = OpenSketchUp::Registry.show_hub
    assert_includes(d.html, '--accent:')
    assert_includes(d.html, 'cad-number-input')
    assert_includes(d.html, 'OSFHub.toggleTheme')
    assert_includes(d.html, 'cad-empty')
    d.close
  end

  def test_helpers_escape_html
    assert_equal('&lt;b&gt;&quot;A &amp; B&quot;&#39;&lt;/b&gt;',
                 OpenSketchUpHelpers.escape_html(%(<b>"A & B"'</b>)))
  end

  def test_helpers_ensure_and_assign_tag
    model = Sketchup.active_model
    f1 = Sketchup::Face.new
    f2 = Sketchup::Face.new
    tag = OpenSketchUpHelpers.assign_tag(model, [f1, f2], 'Walls')
    assert_same(tag, OpenSketchUpHelpers.ensure_tag(model, 'Walls'))
    assert_same(tag, f1.layer)
    assert_same(tag, f2.layer)
  end

  def test_helpers_parse_and_format_length
    assert_in_delta(10.0, OpenSketchUpHelpers.parse_length('254mm'), 1e-6)
    assert_in_delta(5.0, OpenSketchUpHelpers.parse_length(5), 1e-6)
    assert_equal(42.0, OpenSketchUpHelpers.parse_length('not a length', default: 42.0))
    assert_equal('10.00"', OpenSketchUpHelpers.format_length(10.0))
  end

  def test_helpers_persistent_settings_round_trip
    payload = { 'enabled' => true, 'values' => [1, 2, 3], 'label' => 'A "quoted" string' }
    OpenSketchUpHelpers.write_setting('prefs', payload)
    assert_equal(payload, OpenSketchUpHelpers.read_setting('prefs'))
    assert_equal(:fallback, OpenSketchUpHelpers.read_setting('missing_key', default: :fallback))
  end

  def test_helpers_registry_when_ready_skips_watcher_when_already_ready
    timers_before = UI.timers.length
    ran = false
    OpenSketchUpHelpers.registry_when_ready { ran = true }
    assert(ran)
    assert_equal(timers_before, UI.timers.length)
  end

  def test_inlined_helpers_are_in_sync_with_src
    src_defs = File.readlines(File.join(ROOT, 'src', 'open_sketchup_helpers.rb'))
                   .map(&:strip).select { |l| l.start_with?('def ') }
    [
      'templates/plugin_template/AuthorName_PluginName/open_sketchup_helpers.rb',
      'examples/face_selector/JaneDoe_FaceSelector/open_sketchup_helpers.rb',
      'examples/face_colorizer/BobSmith_FaceColorizer/open_sketchup_helpers.rb',
      'examples/cad_inspector/StudioArch_CadInspector/open_sketchup_helpers.rb'
    ].each do |rel|
      copy_defs = File.readlines(File.join(ROOT, rel))
                      .map(&:strip).select { |l| l.start_with?('def ') }
      assert_equal(src_defs, copy_defs, "#{rel} is out of sync with src/open_sketchup_helpers.rb")
    end
  end

  def test_ui_assets_are_in_sync_with_ui_src
    src_dir = File.join(ROOT, 'ui', 'src')
    %w[tokens.css base.css components.css cad-controls.js].each do |asset|
      expected = File.read(File.join(src_dir, asset), encoding: 'UTF-8')
      [
        File.join(ROOT, 'registry_extension', 'OpenSketchUp_Registry', 'ui', asset),
        File.join(ROOT, 'examples', 'cad_inspector', 'StudioArch_CadInspector', 'ui', 'cad-ui', asset)
      ].each do |copy_path|
        actual = File.read(copy_path, encoding: 'UTF-8')
        assert_equal(expected, actual, "#{copy_path} is out of sync with ui/src/#{asset}")
      end
    end
  end
end
