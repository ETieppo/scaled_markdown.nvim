local figure_font_renderer =
  require 'scaled_markdown.core.text_art.figure_font_renderer'

---@class toilet_renderer: TextArtRendererProps
local toilet_renderer = figure_font_renderer.new {
  executable = 'toilet',
  font_flag = '--font',
  width_flag = '--width',
}

return toilet_renderer
