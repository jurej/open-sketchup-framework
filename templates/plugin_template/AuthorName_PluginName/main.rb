# AuthorName_PluginName/main.rb
# ============================================================================
# TEMPLATE: This is where your plugin logic goes.
# Replace "AuthorName" and "PluginName" with your own namespace.
# ============================================================================

module AuthorName
  module PluginName

    # Load framework helpers (namespaced inside your module)
    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    # -----------------------------------------------------------------------
    # Your plugin logic goes here
    # -----------------------------------------------------------------------

    def self.my_action
      model = Helpers.require_model
      return unless model

      Helpers.undo_wrap(model, "My Action Description") do
        # TODO: Your model-modifying code here
        # Example:
        #   faces = Helpers.get_faces(model.active_entities)
        #   Helpers.apply_color(model, faces, [255, 120, 0])
        puts "PluginName: Action completed!"
      end
    end

    # -----------------------------------------------------------------------
    # Optional: Register a capability so other plugins can use your work.
    # Use a keyword-argument signature and prefer pure query.* capabilities
    # over commands with side effects.
    # -----------------------------------------------------------------------

    # def self.register_capabilities
    #   return true if @capabilities_registered
    #   return false unless defined?(OpenSketchUp::Registry)
    #
    #   Helpers.registry_register("query.category.modifier",
    #     version: "1.0.0",
    #     description: "What this does. Returns: ...",
    #     parameters: { some_arg: "Type (units)" },
    #     callable: method(:my_query)
    #   )
    #   @capabilities_registered = true
    # end
    #
    # register_capabilities
    # Helpers.registry_when_ready { register_capabilities } unless @capabilities_registered

    # -----------------------------------------------------------------------
    # Menu registration (only once)
    # -----------------------------------------------------------------------

    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("Plugin Display Name") do
        my_action
      end
      file_loaded(__FILE__)
    end

  end
end
