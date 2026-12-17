local file_reader = require 'scaled_markdown.core.file.file_reader'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local graphics_placeholder_builder =
  require 'scaled_markdown.core.text_art.graphics_placeholder_builder'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local png_size = require 'scaled_markdown.core.image.png_size'
local shown_picture = require 'scaled_markdown.core.image.shown_picture'

local PICTURE_FILE = 'picture.png'
local TRANSPARENT = 'none'
local WHOLE_CELLS_FORMAT = '%%[fx:ceil(w/%.6f)*%.6f]x%%[fx:ceil(h/%.6f)*%.6f]'
local PIXEL_BYTES = 4
local NO_PAYLOAD = ''

---@class placeholder_converter
local placeholder_converter = {}

---@param source ImageSourceProps
---@param box ImageBoxProps
---@param cell_size CellSizeProps
---@param directory string
---@return string[]
function placeholder_converter.build_command(source, box, cell_size, directory)
  local own_transparency_box =
    vim.tbl_extend('force', box, { is_transparent = false })
  local command =
    shown_picture.build_command(source, own_transparency_box, TRANSPARENT)
  local width, height = cell_size.width, cell_size.height
  return vim.list_extend(command, {
    '-background',
    TRANSPARENT,
    '-gravity',
    'northwest',
    '-extent',
    WHOLE_CELLS_FORMAT:format(width, width, height, height),
    'png32:' .. vim.fs.joinpath(directory, PICTURE_FILE),
  })
end

---@param directory string
---@param cell_size CellSizeProps
---@return ImageArtProps?
function placeholder_converter.register(directory, cell_size)
  local path = vim.fs.joinpath(directory, PICTURE_FILE)
  local width, height = png_size.read(path)
  local png = file_reader.read(path)
  if not width or not height or not png then return nil end
  local columns = math.max(1, number_rounding.round(width / cell_size.width))
  local rows = math.max(1, number_rounding.round(height / cell_size.height))
  local image_id, highlight = graphics_image_registry.allocate()
  kitty_graphics_protocol.transmit_png {
    image_id = image_id,
    png = png,
    columns = columns,
    rows = rows,
  }
  return {
    positioned_image_id = graphics_image_registry.register_positioned(
      NO_PAYLOAD,
      columns,
      rows
    ),
    transmitted_image_id = image_id,
    lines = graphics_placeholder_builder.build_lines(columns, rows),
    highlight = highlight,
    columns = columns,
    rows = rows,
    byte_count = width * height * PIXEL_BYTES,
    width = width,
    height = height,
  }
end

return placeholder_converter
