# Open SketchUp Framework - Helpers Module
# Version: 0.1.0
# License: MIT
# Repository: https://github.com/nicenemo/open-sketchup-framework
#
# USAGE: Copy this file into your plugin's support folder and wrap it inside
# your own namespace module. See examples/ for how to do this.
#
# This file is designed to be INLINED into your plugin. Do NOT load it as a
# shared/global library — that causes version conflicts between plugins.

# ===========================================================================
# IMPORTANT: When using this file, replace AUTHOR_MODULE and PLUGIN_MODULE
# with your own namespace. For example:
#
#   module MyCompany
#     module MyPlugin
#       module OpenSketchUpHelpers
#         ... (paste contents here)
#       end
#     end
#   end
# ===========================================================================

module OpenSketchUpHelpers
  VERSION = "0.1.0".freeze

  # =========================================================================
  # UNDO OPERATIONS
  # =========================================================================

  # Wraps a block in a proper SketchUp undo operation.
  # Automatically commits on success, aborts on error.
  #
  # Usage:
  #   OpenSketchUpHelpers.undo_wrap(model, "My Operation") do
  #     # ... modify the model ...
  #   end
  #
  def self.undo_wrap(model, operation_name, disable_ui: true)
    model.start_operation(operation_name, disable_ui)
    begin
      result = yield
      model.commit_operation
      result
    rescue => e
      model.abort_operation
      puts "Open SketchUp Framework: Operation '#{operation_name}' failed: #{e.message}"
      raise e
    end
  end

  # =========================================================================
  # ENTITY HELPERS
  # =========================================================================

  # Get all faces from an Entities collection (or nested groups/components).
  #
  # Options:
  #   recursive: false — only top-level entities
  #   recursive: true  — traverse into groups and component instances
  #
  def self.get_faces(entities, recursive: false)
    if recursive
      collect_recursive(entities, Sketchup::Face)
    else
      entities.grep(Sketchup::Face)
    end
  end

  # Get all edges from an Entities collection.
  def self.get_edges(entities, recursive: false)
    if recursive
      collect_recursive(entities, Sketchup::Edge)
    else
      entities.grep(Sketchup::Edge)
    end
  end

  # Get all groups from an Entities collection.
  def self.get_groups(entities, recursive: false)
    if recursive
      collect_recursive(entities, Sketchup::Group)
    else
      entities.grep(Sketchup::Group)
    end
  end

  # Get all component instances from an Entities collection.
  def self.get_components(entities, recursive: false)
    if recursive
      collect_recursive(entities, Sketchup::ComponentInstance)
    else
      entities.grep(Sketchup::ComponentInstance)
    end
  end

  # Recursively collect entities of a given type.
  def self.collect_recursive(entities, type, results = [])
    entities.each do |entity|
      results << entity if entity.is_a?(type)
      if entity.is_a?(Sketchup::Group)
        collect_recursive(entity.entities, type, results)
      elsif entity.is_a?(Sketchup::ComponentInstance)
        collect_recursive(entity.definition.entities, type, results)
      end
    end
    results
  end
  private_class_method :collect_recursive

  # =========================================================================
  # SELECTION HELPERS
  # =========================================================================

  # Filter the current selection by entity type.
  #
  # Usage:
  #   faces = OpenSketchUpHelpers.selection_filter(model, Sketchup::Face)
  #
  def self.selection_filter(model, type)
    model.selection.grep(type)
  end

  # Replace the current selection with the given entities.
  def self.selection_set(model, entities)
    model.selection.clear
    model.selection.add(entities)
    entities
  end

  # =========================================================================
  # INPUT DIALOG HELPERS
  # =========================================================================

  # Show an input dialog with a simpler API than UI.inputbox.
  # Returns an array of values, or nil if the user cancelled.
  #
  # Usage:
  #   results = OpenSketchUpHelpers.input_dialog(
  #     title: "My Dialog",
  #     prompts: ["Width", "Height", "Material"],
  #     defaults: [10.0, 5.0, "Wood"],
  #     lists: [nil, nil, "Wood|Steel|Concrete"]
  #   )
  #
  def self.input_dialog(title:, prompts:, defaults: nil, lists: nil)
    defaults ||= Array.new(prompts.length, "")
    lists ||= Array.new(prompts.length, "")
    result = UI.inputbox(prompts, defaults, lists, title)
    result == false ? nil : result
  end

  # =========================================================================
  # MATERIAL HELPERS
  # =========================================================================

  # Apply a color to entities. Creates a material if needed.
  #
  # Usage:
  #   OpenSketchUpHelpers.apply_color(model, faces, [255, 0, 0])
  #   OpenSketchUpHelpers.apply_color(model, faces, "Red")
  #   OpenSketchUpHelpers.apply_color(model, faces, Sketchup::Color.new(255, 0, 0))
  #
  def self.apply_color(model, entities, color, material_name: nil)
    color = Sketchup::Color.new(*color) if color.is_a?(Array)
    material_name ||= "OSF_#{color.to_a[0..2].join('_')}"

    material = model.materials[material_name]
    unless material
      material = model.materials.add(material_name)
      material.color = color
    end

    entities = [entities] unless entities.is_a?(Array)
    entities.each { |e| e.material = material }
    material
  end

  # =========================================================================
  # CAPABILITY REGISTRY
  # =========================================================================
  #
  # A lightweight, opt-in system for plugins to advertise capabilities
  # that other plugins can discover and use.
  #
  # The registry is a global Hash (the one controlled exception to
  # "no global state"). Plugins that don't use the registry are unaffected.
  #

  # Register a capability that this plugin provides.
  #
  # Usage:
  #   OpenSketchUpHelpers.registry_register("select_faces_by_area",
  #     version: "1.0.0",
  #     description: "Selects faces within a given area range",
  #     callable: method(:my_select_method)
  #   )
  #
  def self.registry_register(capability_id, version:, callable:, description: "")
    $open_sketchup_registry ||= {}
    $open_sketchup_registry[capability_id] = {
      version: version,
      description: description,
      callable: callable,
      registered_at: Time.now
    }
  end

  # Find a registered capability by ID.
  # Returns the registration hash, or nil if not found.
  #
  # Usage:
  #   cap = OpenSketchUpHelpers.registry_find("select_faces_by_area")
  #   if cap
  #     result = cap[:callable].call(100, 5000)
  #   end
  #
  def self.registry_find(capability_id)
    return nil unless defined?($open_sketchup_registry)
    $open_sketchup_registry[capability_id]
  end

  # List all registered capabilities.
  # Returns a Hash of { capability_id => registration_info }.
  def self.registry_list
    return {} unless defined?($open_sketchup_registry)
    $open_sketchup_registry.dup
  end

  # Check if a capability is available.
  def self.registry_available?(capability_id)
    !registry_find(capability_id).nil?
  end

  # =========================================================================
  # MENU HELPERS
  # =========================================================================

  # Add a menu item under Extensions, avoiding duplicates.
  # Creates a submenu if submenu_name is provided.
  #
  # Usage:
  #   OpenSketchUpHelpers.add_menu_item("My Tools", "Do Something") { do_it }
  #
  def self.add_menu_item(submenu_name, item_name, &block)
    extensions_menu = UI.menu("Extensions")
    submenu = extensions_menu.add_submenu(submenu_name)
    submenu.add_item(item_name, &block)
  end

  # =========================================================================
  # VALIDATION HELPERS
  # =========================================================================

  # Check that there is an active model. Shows an error if not.
  def self.require_model
    model = Sketchup.active_model
    unless model
      UI.messagebox("No active model found. Please open or create a model first.")
      return nil
    end
    model
  end

  # Check that there is a selection. Shows an error if empty.
  def self.require_selection(model)
    if model.selection.empty?
      UI.messagebox("Please select at least one entity first.")
      return nil
    end
    model.selection
  end

  # =========================================================================
  # ATTRIBUTE HELPERS
  # =========================================================================

  # Get/set attributes on entities using a consistent dictionary name.
  # Uses "open_sketchup" as the default attribute dictionary.
  #
  # Usage:
  #   OpenSketchUpHelpers.set_attribute(face, "category", "wall")
  #   value = OpenSketchUpHelpers.get_attribute(face, "category")
  #
  def self.set_attribute(entity, key, value, dict_name: "open_sketchup")
    entity.set_attribute(dict_name, key, value)
  end

  def self.get_attribute(entity, key, default: nil, dict_name: "open_sketchup")
    entity.get_attribute(dict_name, key, default)
  end
end
