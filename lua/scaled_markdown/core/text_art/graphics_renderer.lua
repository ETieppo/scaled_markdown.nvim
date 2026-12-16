local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local coverage_rasterizer =
  require 'scaled_markdown.core.raster.coverage_rasterizer'
local font_face_loader = require 'scaled_markdown.core.font.font_face_loader'
local font_resolver = require 'scaled_markdown.core.text_art.font_resolver'
local glyph_run_rasterizer =
  require 'scaled_markdown.core.raster.glyph_run_rasterizer'
local graphics_inlay = require 'scaled_markdown.core.text_art.graphics_inlay'
local graphics_link_ink =
  require 'scaled_markdown.core.text_art.graphics_link_ink'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local graphics_pixel_encoder =
  require 'scaled_markdown.core.text_art.graphics_pixel_encoder'
local graphics_sixel_builder =
  require 'scaled_markdown.core.text_art.graphics_sixel_builder'
local graphics_placeholder_builder =
  require 'scaled_markdown.core.text_art.graphics_placeholder_builder'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local rgba_pixel = require 'scaled_markdown.core.raster.rgba_pixel'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'
local text_art_job_queue =
  require 'scaled_markdown.core.text_art.text_art_job_queue'
local text_line_layout = require 'scaled_markdown.core.layout.text_line_layout'
local text_word_wrapper =
  require 'scaled_markdown.core.layout.text_word_wrapper'

local LINE_HEIGHT_TO_POINT_SIZE = 0.82
local LINE_SPACING_PIXELS = 1
local CANVAS_PADDING_PIXELS = 2
local NO_INK_WIDTH = 0

---@class GraphicsImageProps
---@field bitmap CoverageBitmapProps
---@field link_coverage? CoverageBitmapProps
---@field picture_colors? table<integer, string>
---@field ink_width integer
---@field width integer
---@field height integer

---@class graphics_renderer: TextArtRendererProps
local graphics_renderer = {}

---@param bitmap CoverageBitmapProps
---@return integer
local function measure_ink_width(bitmap)
  for column = bitmap.width, 1, -1 do
    for row = 0, bitmap.height - 1 do
      if
        bitmap.values[row * bitmap.width + column]
        >= rgba_pixel.MIN_VISIBLE_OPACITY
      then
        return column
      end
    end
  end
  return NO_INK_WIDTH
end

---@param value number
---@param step integer
---@return integer
local function round_up_to_multiple(value, step)
  return math.ceil(value / step) * step
end

---@param face FontFaceProps
---@param lines string[]
---@param scale number
---@param inlays GraphicsInlayProps[]
---@param line_masks? string[]
---@return CoverageBitmapProps bitmap
---@return CoverageBitmapProps? link_coverage
---@return table<integer, string>? picture_colors
local function rasterize_lines(face, lines, scale, inlays, line_masks)
  local inlay_ascent, inlay_descent = graphics_inlay.measure(inlays)
  local ascent = math.max(inlay_ascent, math.ceil(face.ascender * scale))
  local descent = math.max(inlay_descent, -math.floor(face.descender * scale))
  local line_height = ascent + descent + LINE_SPACING_PIXELS
  local layouts = vim.tbl_map(
    ---@param line string
    ---@return TextLineLayoutProps
    function(line) return text_line_layout.layout(face, line) end,
    lines
  )
  ---@type number
  local widest_advance = 0
  for _, layout in ipairs(layouts) do
    widest_advance = math.max(widest_advance, layout.advance_width)
  end
  local canvas_width = math.ceil(widest_advance * scale) + CANVAS_PADDING_PIXELS
  local canvas =
    coverage_rasterizer.create_canvas(canvas_width, #lines * line_height)
  for line_index, layout in ipairs(layouts) do
    glyph_run_rasterizer.draw(canvas, face, layout.placements, {
      scale_x = scale,
      scale_y = scale,
      origin_x = 0,
      origin_y = ascent + (line_index - 1) * line_height,
    })
  end
  local bitmap = coverage_rasterizer.to_bitmap(canvas)
  ---@type table<integer, string>
  local picture_colors = {}
  for line_index, layout in ipairs(layouts) do
    graphics_inlay.draw_line(
      bitmap,
      inlays,
      layout.placements,
      scale,
      ascent + (line_index - 1) * line_height,
      picture_colors
    )
  end
  local link_coverage = line_masks
    and graphics_link_ink.draw({
      face = face,
      layouts = layouts,
      scale = scale,
      ascent = ascent,
      line_height = line_height,
      width = canvas_width,
      height = #lines * line_height,
    }, line_masks)
  return bitmap, link_coverage, next(picture_colors) and picture_colors or nil
end

---@param style_props TextArtStyleProps
---@return number
local function measure_point_size(style_props)
  return style_props.line_height_cells
    * terminal_cell_size.resolve().height
    * LINE_HEIGHT_TO_POINT_SIZE
end

---@param style_props TextArtStyleProps
---@return integer
function graphics_renderer.font_size(style_props)
  return number_rounding.round(measure_point_size(style_props))
end

---@param face FontFaceProps
---@param text string
---@param style_props TextArtStyleProps
---@param scale number
---@param max_width number
---@return FontFaceProps face
---@return string text
---@return GraphicsInlayProps[] inlays
local function resolve_inlays(face, text, style_props, scale, max_width)
  local inlays = style_props.inlay_paths
    and graphics_inlay.load_all(
      style_props.inlay_paths,
      graphics_renderer.font_size(style_props),
      max_width,
      style_props.inlay_keeps_colors,
      terminal_capability.protocol() == GRAPHICS_PROTOCOL_ENUM.SIXEL
          and graphics_sixel_builder.MAX_PICTURE_COLORS
        or nil
    )
  if not inlays then return face, text, {} end
  return graphics_inlay.extend_face(face, inlays, scale),
    style_props.inlay_text, --[[@as string]]
    inlays
end

---@param text string
---@param style_props TextArtStyleProps
---@param width integer
---@param cell_size CellSizeProps
---@return GraphicsImageProps?
local function render_image(text, style_props, width, cell_size)
  local font_file = font_resolver.resolve(style_props.font)
  local font_face = font_file and font_face_loader.load(font_file)
  if not font_face then return nil end
  local scale = measure_point_size(style_props) / font_face.units_per_em
  local max_width = width * cell_size.width
  local face, shown_text, inlays =
    resolve_inlays(font_face, text, style_props, scale, max_width)
  local lines = text_word_wrapper.wrap(face, shown_text, max_width / scale)
  if #lines == 0 then return nil end
  local bitmap, link_coverage, picture_colors = rasterize_lines(
    face,
    lines,
    scale,
    inlays,
    graphics_link_ink.line_masks(style_props, shown_text, lines)
  )
  local ink_width = measure_ink_width(bitmap)
  if ink_width == NO_INK_WIDTH then return nil end
  return {
    bitmap = bitmap,
    link_coverage = link_coverage,
    picture_colors = picture_colors,
    ink_width = ink_width,
    width = round_up_to_multiple(ink_width, cell_size.width),
    height = round_up_to_multiple(bitmap.height, cell_size.height),
  }
end

---@param columns integer
---@param rows integer
---@return string[]
local function build_blank_lines(columns, rows)
  ---@type string[]
  local lines = {}
  for row_index = 1, rows do
    lines[row_index] = string.rep(' ', columns)
  end
  return lines
end

---@param image GraphicsImageProps
---@param style_props TextArtStyleProps
---@return GraphicsLinkInkProps?
local function build_link_ink(image, style_props)
  if not image.link_coverage or not style_props.link_color then return nil end
  return { coverage = image.link_coverage, color = style_props.link_color }
end

---@param image GraphicsImageProps
---@param style_props TextArtStyleProps
---@param columns integer
---@param rows integer
---@return TextArtProps
local function place_sixel_image(image, style_props, columns, rows)
  local payload = graphics_sixel_builder.build(
    image.bitmap,
    image.ink_width,
    image.width,
    image.height,
    style_props.gradient_colors,
    terminal_image_background.resolve(),
    build_link_ink(image, style_props),
    image.picture_colors
  )
  return {
    lines = build_blank_lines(columns, rows),
    highlight = CORE_CONSTANTS.PADDING_HIGHLIGHT,
    positioned_image_id = graphics_image_registry.register_positioned(
      payload,
      columns,
      rows
    ),
  }
end

---@param image GraphicsImageProps
---@param style_props TextArtStyleProps
---@param cell_size CellSizeProps
---@param protocol GraphicsProtocolEnum
---@return TextArtProps?
local function place_image(image, style_props, cell_size, protocol)
  local columns = math.ceil(image.width / cell_size.width)
  local rows = math.ceil(image.height / cell_size.height)
  if rows > graphics_placeholder_builder.max_rows() then return nil end
  if protocol == GRAPHICS_PROTOCOL_ENUM.SIXEL then
    return place_sixel_image(image, style_props, columns, rows)
  end
  local image_id, highlight_group = graphics_image_registry.allocate()
  kitty_graphics_protocol.transmit_pixels {
    image_id = image_id,
    rgba_pixels = graphics_pixel_encoder.encode_rgba(
      image.bitmap,
      image.ink_width,
      image.width,
      image.height,
      style_props.gradient_colors,
      build_link_ink(image, style_props),
      image.picture_colors
    ),
    pixel_width = image.width,
    pixel_height = image.height,
    columns = columns,
    rows = rows,
  }
  return {
    lines = graphics_placeholder_builder.build_lines(columns, rows),
    highlight = highlight_group,
    transmitted_image_id = image_id,
  }
end

---@param text string
---@param style_props TextArtStyleProps
---@param width integer
---@return TextArtProps?
local function render(text, style_props, width)
  local protocol = terminal_capability.protocol()
  if protocol == GRAPHICS_PROTOCOL_ENUM.NONE then return nil end
  local cell_size = terminal_cell_size.resolve()
  local image = render_image(text, style_props, width, cell_size)
  return image and place_image(image, style_props, cell_size, protocol)
end

---@return boolean
function graphics_renderer.is_available()
  return font_resolver.is_available()
    and terminal_capability.protocol() ~= GRAPHICS_PROTOCOL_ENUM.NONE
end

---@return boolean
function graphics_renderer.is_pending()
  return font_resolver.is_available() and terminal_capability.is_detecting()
end

graphics_renderer.render_async = text_art_job_queue.async_renderer(render)

return graphics_renderer
