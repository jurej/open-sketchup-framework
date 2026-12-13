# StudioArch_CadInspector/main.rb
# Reference example showing how to build a 300px Precision CAD HtmlDialog
# using Helpers.html_dialog(file: ...), Helpers.undo_wrap, and Helpers.apply_color.

require "json"

module StudioArch
  module CadInspector

    Sketchup.require(File.join(__dir__, "open_sketchup_helpers"))

    def self.show_inspector
      if @dialog && @dialog.visible?
        @dialog.bring_to_front
        return @dialog
      end

      @dialog = Helpers.html_dialog(
        title: "CAD Inspector",
        file: File.join(__dir__, "ui", "dialog.html"),
        width: 300,
        height: 520,
        min_width: 260,
        max_width: 440,
        callbacks: {
          "apply" => lambda { |json_str|
            params = JSON.parse(json_str.to_s)
            apply_extrusion(
              height_mm: params["height_mm"].to_f,
              tag_name: params["tag_name"].to_s,
              color_name: params["color_name"].to_s,
              flip_direction: params["flip_direction"] == true
            )
          },
          "cancel" => -> { @dialog&.close }
        }
      )
    end

    def self.apply_extrusion(height_mm:, tag_name:, color_name:, flip_direction: false)
      model = Helpers.require_model
      return unless model
      return unless Helpers.require_selection(model)

      faces = Helpers.selection_filter(model, Sketchup::Face)
      if faces.empty?
        UI.messagebox("Please select at least one face first.")
        return
      end

      dist_in = Helpers.to_inches(flip_direction ? -height_mm : height_mm)

      Helpers.undo_wrap(model, "CAD Inspector Extrude") do
        Helpers.apply_color(model, faces, color_name) unless color_name.empty?
        Helpers.assign_tag(model, faces, tag_name) unless tag_name.empty?
        faces.each do |face|
          face.pushpull(dist_in) if face.valid?
        end
      end
    end

    unless file_loaded?(__FILE__)
      UI.menu("Extensions").add_item("CAD Inspector...") do
        show_inspector
      end
      file_loaded(__FILE__)
    end

  end
end
