local HEADING_LINE_STYLE_ENUM =
  require 'scaled_markdown.mods.heading.enums.line_style_enum'
local ICON_POSITION_ENUM =
  require 'scaled_markdown.mods.heading.enums.icon_position_enum'
local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'

---@type HeadingConfigProps
local DEFAULT_HEADING_CONFIG = {
  style = HEADING_LINE_STYLE_ENUM.PILL,
  link_color = false,
  pill_caps = { left = '', right = '' },
  pill_padding = ' ',
  icon_gap = ' ',
  icon_position = ICON_POSITION_ENUM.MIDDLE,
  [RENDERER_ENUM.GRAPHICS] = { font = 'FreeSans:bold' },
  [RENDERER_ENUM.TYPEFACE] = { font = 'FreeSans:bold' },
  h1 = {
    [RENDERER_ENUM.PLAIN] = { icon = '󰉫' },
    [RENDERER_ENUM.GRAPHICS] = { line_height = 3 },
    [RENDERER_ENUM.TYPEFACE] = { rows = 7 },
    [RENDERER_ENUM.TOILET] = { font = 'mono12' },
    [RENDERER_ENUM.FIGLET] = { font = 'big' },
  },
  h2 = {
    [RENDERER_ENUM.PLAIN] = { icon = '󰉬' },
    [RENDERER_ENUM.GRAPHICS] = { line_height = 2 },
    [RENDERER_ENUM.TYPEFACE] = { rows = 5 },
    [RENDERER_ENUM.TOILET] = { font = 'mono9' },
    [RENDERER_ENUM.FIGLET] = { font = 'standard' },
  },
  h3 = {
    [RENDERER_ENUM.PLAIN] = { icon = '󰉭' },
    [RENDERER_ENUM.GRAPHICS] = { line_height = 1.5 },
    [RENDERER_ENUM.TYPEFACE] = { rows = 4 },
    [RENDERER_ENUM.TOILET] = { font = 'smblock' },
    [RENDERER_ENUM.FIGLET] = { font = 'small' },
  },
  h4 = { [RENDERER_ENUM.PLAIN] = { icon = '󰉮' } },
  h5 = {
    [RENDERER_ENUM.PLAIN] = { icon = '󰉯' },
    style = HEADING_LINE_STYLE_ENUM.ACCENT,
  },
  h6 = {
    [RENDERER_ENUM.PLAIN] = { icon = '󰉰' },
    style = HEADING_LINE_STYLE_ENUM.MUTED,
  },
}

return DEFAULT_HEADING_CONFIG
