# StudioArch_CadInspector.rb
# Root registration file — place in SketchUp's Plugins/ folder.
# All logic and Precision CAD UI assets live in StudioArch_CadInspector/.

require "sketchup"
require "extensions"

module StudioArch
  module CadInspector
    unless file_loaded?(__FILE__)
      EXTENSION = SketchupExtension.new(
        "CAD Inspector",
        File.join("StudioArch_CadInspector", "main")
      )
      EXTENSION.version     = "1.0.0"
      EXTENSION.creator     = "StudioArch"
      EXTENSION.description = "Reference 300px Precision CAD HtmlDialog inspector for Open SketchUp Framework."
      EXTENSION.copyright   = "2026, StudioArch"

      Sketchup.register_extension(EXTENSION, true)
      file_loaded(__FILE__)
    end
  end
end
