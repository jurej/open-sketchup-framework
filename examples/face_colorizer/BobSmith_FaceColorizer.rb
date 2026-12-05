# BobSmith_FaceColorizer.rb
# Root registration file - this goes in the SketchUp Plugins/ folder.

require 'sketchup'
require 'extensions'

module BobSmith
  module FaceColorizer
    unless file_loaded?(__FILE__)
      EXTENSION = SketchupExtension.new(
        "Face Colorizer by Area",
        File.join("BobSmith_FaceColorizer", "main")
      )
      EXTENSION.version     = "1.0.0"
      EXTENSION.creator     = "Bob Smith"
      EXTENSION.description = "Colors faces based on their area using a gradient. " \
                              "Demonstrates using the Open SketchUp registry to " \
                              "discover capabilities from other plugins."
      EXTENSION.copyright   = "2026, Bob Smith"

      Sketchup.register_extension(EXTENSION, true)
      file_loaded(__FILE__)
    end
  end
end
