# JaneDoe_FaceSelector/main.rb
# Main entry point for the Face Selector plugin.
# Demonstrates: helpers usage, undo wrapping, input dialog, capability registry.

module JaneDoe
  module FaceSelector

    # Load the framework helpers (namespaced inside this module)
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    # -----------------------------------------------------------------------
    # Core functionality
    # -----------------------------------------------------------------------

    # Select all faces in the active entities whose area falls within a range.
    # Returns the array of matching faces (also sets them as the selection).
    def self.select_faces_by_area(min_area, max_area)
      model = Helpers.require_model
      return [] unless model

      Helpers.undo_wrap(model, "Select Faces by Area") do
        faces = Helpers.get_faces(model.active_entities)
        matches = faces.select { |f| f.area.between?(min_area, max_area) }
        Helpers.selection_set(model, matches)
        puts "Face Selector: Selected #{matches.length} faces " \
             "(area between #{min_area} and #{max_area} sq inches)"
        matches
      end
    end

    # -----------------------------------------------------------------------
    # Register capability so other plugins can discover and use this
    # -----------------------------------------------------------------------

    def self.register_capabilities
      return true if @capabilities_registered
      return false unless defined?(OpenSketchUp::Registry)

      Helpers.registry_register("select_faces_by_area",
        version: "1.0.0",
        description: "Selects faces whose area is within a given range (sq inches). " \
                     "Args: min_area (Float), max_area (Float). Returns: Array of Face.",
        callable: method(:select_faces_by_area)
      )

      Helpers.registry_register("select.faces.by_area",
        version: "1.0.0",
        description: "Selects faces whose area is within a given range (sq inches). " \
                     "Args: min_area (Float), max_area (Float). Returns: Array of Face.",
        callable: method(:select_faces_by_area)
      )
      @capabilities_registered = true
    end

    register_capabilities
    UI.start_timer(0, false) { register_capabilities } unless @capabilities_registered

    # -----------------------------------------------------------------------
    # Menu (only registered once)
    # -----------------------------------------------------------------------

    unless file_loaded?(__FILE__)
      submenu = UI.menu("Extensions").add_submenu("Face Selector")

      submenu.add_item("Select Faces by Area...") do
        results = Helpers.input_dialog(
          title: "Select Faces by Area",
          prompts: ["Min Area (sq inches)", "Max Area (sq inches)"],
          defaults: [100.0, 10000.0]
        )
        if results
          select_faces_by_area(results[0].to_f, results[1].to_f)
        end
      end

      file_loaded(__FILE__)
    end

  end
end
