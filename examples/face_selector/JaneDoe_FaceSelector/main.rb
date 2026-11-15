# JaneDoe_FaceSelector/main.rb
# Main entry point for the Face Selector plugin.
# Demonstrates: helpers usage, query/select capability split, keyword-arg
# contracts, and the load-order-safe registry handshake.

module JaneDoe
  module FaceSelector

    # Load the framework helpers (namespaced inside this module)
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    # -----------------------------------------------------------------------
    # Core functionality
    # -----------------------------------------------------------------------

    # PURE QUERY: returns matching faces without touching the selection,
    # starting an undo operation, or showing UI beyond error handling.
    # Other plugins can call this safely inside their own transactions.
    def self.faces_by_area(min_area:, max_area:)
      model = Helpers.require_model
      return [] unless model

      Helpers.get_faces(model.active_entities).select do |face|
        face.area.between?(min_area, max_area)
      end
    end

    # UI COMMAND: updates the user's selection. Selection is view state, not
    # model data — it does NOT need undo_wrap (wrapping it would add a junk
    # entry to Edit > Undo).
    def self.select_faces_by_area(min_area:, max_area:)
      model = Helpers.require_model
      return [] unless model

      matches = faces_by_area(min_area: min_area, max_area: max_area)
      Helpers.selection_set(model, matches)
      puts "Face Selector: Selected #{matches.length} faces " \
           "(area between #{min_area} and #{max_area} sq inches)"
      matches
    end

    # -----------------------------------------------------------------------
    # Register capabilities so other plugins can discover and use them.
    # Keyword-argument contracts are mandatory: positional args break when
    # two AI tools disagree on argument order.
    # -----------------------------------------------------------------------

    def self.register_capabilities
      return true if @capabilities_registered
      return false unless defined?(OpenSketchUp::Registry)

      Helpers.registry_register("query.faces.by_area",
        version: "1.0.0",
        description: "Pure query: returns faces whose area is within a range " \
                     "(sq inches). Does not change the selection.",
        parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)" },
        callable: method(:faces_by_area)
      )

      Helpers.registry_register("select.faces.by_area",
        version: "1.0.0",
        description: "Selects faces whose area is within a range (sq inches). " \
                     "Mutates the user's selection — do not call inside a transaction.",
        parameters: { min_area: "Float (sq in)", max_area: "Float (sq in)" },
        callable: method(:select_faces_by_area)
      )
      @capabilities_registered = true
    end

    register_capabilities
    # The registry may load after us (alphabetical order) or be enabled later
    # in the session — retry until the handshake succeeds.
    Helpers.registry_when_ready { register_capabilities } unless @capabilities_registered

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
          select_faces_by_area(min_area: results[0].to_f, max_area: results[1].to_f)
        end
      end

      file_loaded(__FILE__)
    end

  end
end
