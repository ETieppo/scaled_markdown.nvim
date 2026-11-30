local figure_font_renderer =
  require 'scaled_markdown.core.text_art.figure_font_renderer'

---@class figlet_renderer: TextArtRendererProps
local figlet_renderer = figure_font_renderer.new {
  executable = 'figlet',
  font_flag = '-f',
  width_flag = '-w',
}

return figlet_renderer
