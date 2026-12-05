# JaneDoe_FaceSelector.rb
# Root registration file - this goes in the SketchUp Plugins/ folder.
# It only registers the extension metadata; all logic is in the support folder.

require 'sketchup'
require 'extensions'

module JaneDoe
  module FaceSelector
    unless file_loaded?(__FILE__)
      EXTENSION = SketchupExtension.new(
        "Face Selector by Area",
        File.join("JaneDoe_FaceSelector", "main")
      )
      EXTENSION.version     = "1.0.0"
      EXTENSION.creator     = "Jane Doe"
      EXTENSION.description = "Select faces by area range. Registers a capability " \
                              "that other plugins can use via the Open SketchUp registry."
      EXTENSION.copyright   = "2026, Jane Doe"

      Sketchup.register_extension(EXTENSION, true)
      file_loaded(__FILE__)
    end
  end
end
