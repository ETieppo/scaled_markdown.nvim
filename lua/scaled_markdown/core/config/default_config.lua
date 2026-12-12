local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'

---@type ConfigProps
local DEFAULT_CONFIG = {
  enabled = true,
  file_types = { 'markdown' },
  renderer = RENDERER_ENUM.GRAPHICS,
  reveal = {
    cursor_line = true,
    visual_selection = true,
  },
  window_options = {
    conceallevel = 2,
    concealcursor = '',
  },
  gradient = {
    steps = 16,
  },
  terminal = {
    fallback_cell_width_pixels = 10,
    fallback_cell_height_pixels = 22,
    allow_tmux_passthrough = true,
    graphics_protocol = GRAPHICS_PROTOCOL_ENUM.AUTO,
  },
  images = {
    enabled = true,
    command = 'magick',
    animate = true,
    ffmpeg = 'ffmpeg',
    video_frame_rate = 12,
    smooth_scroll = true,
    keys = {
      play = '<CR>',
      open = '<CR>',
      fullscreen = 'f',
      pan_left = 'h',
      pan_right = 'l',
      zoom_in = '+',
      zoom_out = '-',
    },
  },
  diagrams = {
    mermaid = {
      enabled = true,
      command = 'mmdc',
    },
  },
  links = {
    keys = {
      follow = '<CR>',
    },
  },
  mods = {},
}

return DEFAULT_CONFIG
