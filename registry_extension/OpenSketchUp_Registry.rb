require 'sketchup'
require 'extensions'

module OpenSketchUp
  unless file_loaded?(__FILE__)
    extension = SketchupExtension.new(
      'Open SketchUp Registry',
      File.join('OpenSketchUp_Registry', 'main')
    )
    extension.version = '0.3.0'
    extension.creator = 'Open SketchUp Framework'
    extension.description = 'Optional capability registry for interoperable SketchUp extensions.'
    extension.copyright = '2026, Open SketchUp Framework contributors'

    Sketchup.register_extension(extension, true)
    file_loaded(__FILE__)
  end
end
