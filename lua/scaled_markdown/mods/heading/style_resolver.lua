local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local renderer_style = require 'scaled_markdown.mods.heading.renderer_style'
local terminal_symbol_support =
  require 'scaled_markdown.core.terminal.terminal_symbol_support'

---@alias StyleResolverProps fun(renderer_props: HeadProps): TextArtStyleProps?

---@class heading_style_resolver
local style_resolver = {}

---@param typeface_props HeadProps
---@return TextArtStyleProps?
local function resolve_typeface_style(typeface_props)
  if not typeface_props.font or not typeface_props.rows then return nil end

  return {
    font = typeface_props.font,
    symbols = typeface_props.symbols
      or terminal_symbol_support.default_symbols(),
    rows = typeface_props.rows,
  }
end

---@param graphics_props HeadProps
---@return TextArtStyleProps?
local function resolve_graphics_style(graphics_props)
  if not graphics_props.font or not graphics_props.line_height then
    return nil
  end

  return {
    font = graphics_props.font,
    line_height_cells = graphics_props.line_height,
    gradient_colors = gradient_palette.colors(graphics_props.colors),
  }
end

---@param figure_font_props HeadProps
---@return TextArtStyleProps?
local function resolve_figure_font_style(figure_font_props)
  if not figure_font_props.font then return nil end

  return { font = figure_font_props.font }
end

---@type table<RendererEnum, StyleResolverProps>
local style_resolver_by_renderer = {
  [RENDERER_ENUM.GRAPHICS] = resolve_graphics_style,
  [RENDERER_ENUM.TYPEFACE] = resolve_typeface_style,
  [RENDERER_ENUM.TOILET] = resolve_figure_font_style,
  [RENDERER_ENUM.FIGLET] = resolve_figure_font_style,
}

---@param head_props HeadProps
---@return table<RendererEnum, TextArtStyleProps>
function style_resolver.resolve(head_props)
  ---@type table<RendererEnum, TextArtStyleProps>
  local style_by_renderer = {}
  ---@type table<RendererEnum, HeadProps>
  local renderer_props_by_renderer = head_props

  for renderer, resolve_style in pairs(style_resolver_by_renderer) do
    local renderer_props = renderer_props_by_renderer[renderer]
    if renderer_props and renderer_style.is_enabled(renderer_props) then
      style_by_renderer[renderer] = resolve_style(renderer_props)
    end
  end

  return style_by_renderer
end

return style_resolver
