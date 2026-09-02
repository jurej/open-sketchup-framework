# BobSmith_FaceColorizer/main.rb
# Main entry point for the Face Colorizer plugin.
#
# Demonstrates:
#   - Using the registry to discover another plugin's capability
#   - Graceful fallback when a capability is not available
#   - Passing result entities from capability directly into another tool
#   - Providing its own capability for others to use

module BobSmith
  module FaceColorizer

    # Load the framework helpers (namespaced inside this module)
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    # -----------------------------------------------------------------------
    # Core functionality
    # -----------------------------------------------------------------------

    # Color faces by area: small faces get blue, large faces get red,
    # medium faces get green. Uses a simple 3-bucket gradient.
    # If `faces` is provided (e.g. from a selector capability), colors those;
    # otherwise queries all faces in active entities.
    def self.color_faces_by_area(min_area, max_area, faces: nil)
      model = Helpers.require_model
      return unless model

      Helpers.undo_wrap(model, "Color Faces by Area") do
        target_faces = if faces
                         faces.select { |f| f.valid? && f.is_a?(Sketchup::Face) && f.area.between?(min_area, max_area) }
                       else
                         all_faces = Helpers.get_faces(model.active_entities)
                         all_faces.select { |f| f.area.between?(min_area, max_area) }
                       end

        if target_faces.empty?
          UI.messagebox("No faces found in the area range #{min_area} - #{max_area} sq inches.")
          return
        end

        # Divide into 3 buckets
        range = max_area - min_area
        third = range / 3.0

        small  = []
        medium = []
        large  = []

        target_faces.each do |face|
          relative = face.area - min_area
          if relative < third
            small << face
          elsif relative < (third * 2)
            medium << face
          else
            large << face
          end
        end

        # Apply colors
        Helpers.apply_color(model, small,  [0, 100, 255]) unless small.empty?   # Blue
        Helpers.apply_color(model, medium, [0, 200, 80])  unless medium.empty?  # Green
        Helpers.apply_color(model, large,  [255, 60, 0])  unless large.empty?   # Red

        total = target_faces.length
        puts "Face Colorizer: Colored #{total} faces " \
             "(#{small.length} small, #{medium.length} medium, #{large.length} large)"
        target_faces
      end
    end

    # -----------------------------------------------------------------------
    # INTER-PLUGIN COMMUNICATION DEMO
    # Uses the registry to find Face Selector's capability, receives the
    # matching faces, then passes those faces directly to the colorizer.
    # Falls back gracefully if Face Selector isn't installed.
    # -----------------------------------------------------------------------

    def self.select_and_color(min_area, max_area)
      model = Helpers.require_model
      return unless model

      # Try to use Face Selector plugin via registry (checking taxonomy or legacy key)
      cap_name = if Helpers.registry_available?("select.faces.by_area")
                   "select.faces.by_area"
                 elsif Helpers.registry_available?("select_faces_by_area")
                   "select_faces_by_area"
                 else
                   nil
                 end

      selected_faces = if cap_name
                         puts "Face Colorizer: Found '#{cap_name}' in OpenSketchUp::Registry. Using it!"
                         result = Helpers.registry_call(cap_name, min_area, max_area)
                         # Result is the Array of Face entities returned by select_faces_by_area
                         result.is_a?(Array) ? result : nil
                       else
                         puts "Face Colorizer: Capability not found in registry. Using built-in selection fallback."
                         # Fallback: do our own selection
                         faces = Helpers.get_faces(model.active_entities)
                         matches = faces.select { |f| f.area.between?(min_area, max_area) }
                         Helpers.selection_set(model, matches)
                         matches
                       end

      # Now color the selected faces directly passing the result
      color_faces_by_area(min_area, max_area, faces: selected_faces)
    end

    # -----------------------------------------------------------------------
    # Register our own capability
    # -----------------------------------------------------------------------

    def self.register_capabilities
      return true if @capabilities_registered
      return false unless defined?(OpenSketchUp::Registry)

      Helpers.registry_register("color_faces_by_area",
        version: "1.0.0",
        description: "Colors faces by area using a blue/green/red gradient. " \
                     "Args: min_area (Float), max_area (Float).",
        callable: method(:color_faces_by_area)
      )

      Helpers.registry_register("material.color_faces.by_area",
        version: "1.0.0",
        description: "Colors faces by area using a blue/green/red gradient. " \
                     "Args: min_area (Float), max_area (Float).",
        callable: method(:color_faces_by_area)
      )
      @capabilities_registered = true
    end

    register_capabilities
    UI.start_timer(0, false) { register_capabilities } unless @capabilities_registered

    # -----------------------------------------------------------------------
    # Menu
    # -----------------------------------------------------------------------

    unless file_loaded?(__FILE__)
      submenu = UI.menu("Extensions").add_submenu("Face Colorizer")

      submenu.add_item("Color Faces by Area...") do
        results = Helpers.input_dialog(
          title: "Color Faces by Area",
          prompts: ["Min Area (sq inches)", "Max Area (sq inches)"],
          defaults: [100.0, 10000.0]
        )
        if results
          color_faces_by_area(results[0].to_f, results[1].to_f)
        end
      end

      submenu.add_item("Select & Color Faces...") do
        results = Helpers.input_dialog(
          title: "Select and Color Faces",
          prompts: ["Min Area (sq inches)", "Max Area (sq inches)"],
          defaults: [100.0, 10000.0]
        )
        if results
          select_and_color(results[0].to_f, results[1].to_f)
        end
      end

      file_loaded(__FILE__)
    end

  end
end
