# Open SketchUp Framework - Helpers Module
# Version: 0.1.0
# Namespaced inside BobSmith::FaceColorizer to avoid conflicts with other plugins.
#
# This is a copy of src/open_sketchup_helpers.rb, wrapped in the author's namespace.
# Each plugin gets its own copy — no shared library conflicts.

module BobSmith
  module FaceColorizer
    module Helpers
      VERSION = "0.1.0".freeze

      # === UNDO OPERATIONS ===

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

      # === ENTITY HELPERS ===

      def self.get_faces(entities, recursive: false)
        if recursive
          collect_recursive(entities, Sketchup::Face)
        else
          entities.grep(Sketchup::Face)
        end
      end

      def self.get_edges(entities, recursive: false)
        if recursive
          collect_recursive(entities, Sketchup::Edge)
        else
          entities.grep(Sketchup::Edge)
        end
      end

      def self.get_groups(entities, recursive: false)
        if recursive
          collect_recursive(entities, Sketchup::Group)
        else
          entities.grep(Sketchup::Group)
        end
      end

      def self.get_components(entities, recursive: false)
        if recursive
          collect_recursive(entities, Sketchup::ComponentInstance)
        else
          entities.grep(Sketchup::ComponentInstance)
        end
      end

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

      # === SELECTION HELPERS ===

      def self.selection_filter(model, type)
        model.selection.grep(type)
      end

      def self.selection_set(model, entities)
        model.selection.clear
        model.selection.add(entities)
        entities
      end

      # === INPUT DIALOG HELPERS ===

      def self.input_dialog(title:, prompts:, defaults: nil, lists: nil)
        defaults ||= Array.new(prompts.length, "")
        lists ||= Array.new(prompts.length, "")
        result = UI.inputbox(prompts, defaults, lists, title)
        result == false ? nil : result
      end

      # === MATERIAL HELPERS ===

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

      # === CAPABILITY REGISTRY ===

      def self.registry_register(capability_id, version:, callable:, description: "")
        $open_sketchup_registry ||= {}
        $open_sketchup_registry[capability_id] = {
          version: version,
          description: description,
          callable: callable,
          registered_at: Time.now
        }
      end

      def self.registry_find(capability_id)
        return nil unless defined?($open_sketchup_registry)
        $open_sketchup_registry[capability_id]
      end

      def self.registry_list
        return {} unless defined?($open_sketchup_registry)
        $open_sketchup_registry.dup
      end

      def self.registry_available?(capability_id)
        !registry_find(capability_id).nil?
      end

      # === MENU HELPERS ===

      def self.add_menu_item(submenu_name, item_name, &block)
        extensions_menu = UI.menu("Extensions")
        submenu = extensions_menu.add_submenu(submenu_name)
        submenu.add_item(item_name, &block)
      end

      # === VALIDATION HELPERS ===

      def self.require_model
        model = Sketchup.active_model
        unless model
          UI.messagebox("No active model found. Please open or create a model first.")
          return nil
        end
        model
      end

      def self.require_selection(model)
        if model.selection.empty?
          UI.messagebox("Please select at least one entity first.")
          return nil
        end
        model.selection
      end

      # === ATTRIBUTE HELPERS ===

      def self.set_attribute(entity, key, value, dict_name: "open_sketchup")
        entity.set_attribute(dict_name, key, value)
      end

      def self.get_attribute(entity, key, default: nil, dict_name: "open_sketchup")
        entity.get_attribute(dict_name, key, default)
      end
    end
  end
end
