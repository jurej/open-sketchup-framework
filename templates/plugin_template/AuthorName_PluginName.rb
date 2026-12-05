# AuthorName_PluginName.rb
# ============================================================================
# TEMPLATE: Replace "AuthorName" and "PluginName" throughout this file and
# the support folder with your own unique namespace.
# ============================================================================
#
# This is the root registration file. It goes in SketchUp's Plugins/ folder.
# It should ONLY register the extension — no logic belongs here.

require 'sketchup'
require 'extensions'

module AuthorName
  module PluginName
    unless file_loaded?(__FILE__)
      EXTENSION = SketchupExtension.new(
        "Plugin Display Name",                          # ← Change this
        File.join("AuthorName_PluginName", "main")      # ← Match your folder name
      )
      EXTENSION.version     = "1.0.0"
      EXTENSION.creator     = "Your Name"               # ← Change this
      EXTENSION.description = "Brief description."      # ← Change this
      EXTENSION.copyright   = "2026, Your Name"         # ← Change this

      Sketchup.register_extension(EXTENSION, true)
      file_loaded(__FILE__)
    end
  end
end
