# BobSmith_FaceColorizer/main.rb
# Main entry point for the Face Colorizer plugin.
#
# Demonstrates:
#   - Consuming a pure query.* capability via the registry (no side effects)
#   - Graceful fallback when a capability is not available
#   - Emitting a semantic event so other plugins can react
#   - Providing its own capability for others to use

module BobSmith
  module FaceColorizer

    # Load the framework helpers (namespaced inside this module)
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    # -----------------------------------------------------------------------
    # Core functionality
    # -----------------------------------------------------------------------

    # Color faces by area: small faces get blue, large faces get red,
    # medium faces get green. If `faces` is provided (e.g. from a query
    # capability), colors those; otherwise queries all faces in active
    # entities. Returns the colored faces.
    def self.color_faces_by_area(min_area:, max_area:, faces: nil)
      model = Helpers.require_model
      return [] unless model

      target_faces = (faces || Helpers.get_faces(model.active_entities)).select do |f|
        f.is_a?(Sketchup::Face) && f.valid? && f.area.between?(min_area, max_area)
      end

      if target_faces.empty?
        UI.messagebox("No faces found in the area range #{min_area} - #{max_area} sq inches.")
        return []
      end

      # Divide into 3 buckets (cheap CPU work — no need to be inside the
      # transaction; only the model mutation is wrapped)
      third = (max_area - min_area) / 3.0
      small, medium, large = [], [], []
      target_faces.each do |face|
        relative = face.area - min_area
        if relative < third
          small << face
        elsif relative < third * 2
          medium << face
        else
          large << face
        end
      end

      Helpers.undo_wrap(model, "Color Faces by Area") do
        Helpers.apply_color(model, small,  [0, 100, 255]) unless small.empty?   # Blue
        Helpers.apply_color(model, medium, [0, 200, 80])  unless medium.empty?  # Green
        Helpers.apply_color(model, large,  [255, 60, 0])  unless large.empty?   # Red

        total = target_faces.length
        puts "Face Colorizer: Colored #{total} faces " \
             "(#{small.length} small, #{medium.length} medium, #{large.length} large)"

        # Semantic event for other plugins (takeoff tools, dashboards...).
        # Delivered only after this operation commits — never on abort.
        Helpers.registry_emit("material.faces_colored",
          count: total, provider: "BobSmith::FaceColorizer")

        target_faces
      end
    end

    # -----------------------------------------------------------------------
    # INTER-PLUGIN COMMUNICATION DEMO
    # Prefer query.* capabilities (pure, no side effects). select.* commands
    # mutate the user's selection as a visible side effect — only use them
    # when that side effect is actually desired.
    # -----------------------------------------------------------------------

    def self.select_and_color(min_area:, max_area:)
      model = Helpers.require_model
      return unless model

      found_faces =
        if Helpers.registry_available?("query.faces.by_area")
          puts "Face Colorizer: Found 'query.faces.by_area' in the registry."
          Helpers.registry_call("query.faces.by_area",
            min_area: min_area, max_area: max_area)
        elsif Helpers.registry_available?("select.faces.by_area")
          puts "Face Colorizer: Only 'select.faces.by_area' available " \
               "(this will change the user's selection)."
          Helpers.registry_call("select.faces.by_area",
            min_area: min_area, max_area: max_area)
        else
          puts "Face Colorizer: No selector capability found. Using built-in fallback."
          Helpers.get_faces(model.active_entities).select do |f|
            f.area.between?(min_area, max_area)
          end
        end

      found_faces = [] unless found_faces.is_a?(Array)
      color_faces_by_area(min_area: min_area, max_area: max_area, faces: found_faces)
    end

    # -----------------------------------------------------------------------
    # Register our own capability
    # -----------------------------------------------------------------------

    def self.register_capabilities
      return true if @capabilities_registered
      return false unless defined?(OpenSketchUp::Registry)

      Helpers.registry_register("material.color_faces.by_area",
        version: "1.0.0",
        description: "Colors faces by area using a blue/green/red gradient. " \
                     "Wraps changes in a single undo operation.",
        parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)",
                      faces: "Array<Sketchup::Face>, optional" },
        callable: method(:color_faces_by_area)
      )
      @capabilities_registered = true
    end

    register_capabilities
    Helpers.registry_when_ready { register_capabilities } unless @capabilities_registered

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
          color_faces_by_area(min_area: results[0].to_f, max_area: results[1].to_f)
        end
      end

      submenu.add_item("Select & Color Faces...") do
        results = Helpers.input_dialog(
          title: "Select and Color Faces",
          prompts: ["Min Area (sq inches)", "Max Area (sq inches)"],
          defaults: [100.0, 10000.0]
        )
        if results
          select_and_color(min_area: results[0].to_f, max_area: results[1].to_f)
        end
      end

      file_loaded(__FILE__)
    end

  end
end
