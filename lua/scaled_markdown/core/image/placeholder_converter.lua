local captured_integers = require 'scaled_markdown.core.text.captured_integers'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local graphics_placeholder_builder =
  require 'scaled_markdown.core.text_art.graphics_placeholder_builder'
local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local png_size = require 'scaled_markdown.core.image.png_size'
local rgba_pixel = require 'scaled_markdown.core.raster.rgba_pixel'
local shown_picture = require 'scaled_markdown.core.image.shown_picture'

local PICTURE_FILE = 'picture.png'
local SIZE_FILE = 'size.txt'
local SIZE_FORMAT = '%w %h'
local SIZE_PATTERN = '^(%d+) (%d+)'
local WHOLE_CELLS_FORMAT = '%%[fx:ceil(w/%.6f)*%.6f]x%%[fx:ceil(h/%.6f)*%.6f]'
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
  local command = shown_picture.build_command(
    source,
    own_transparency_box,
    magick_source.TRANSPARENT
  )
  local width, height = cell_size.width, cell_size.height
  return vim.list_extend(command, {
    '-format',
    SIZE_FORMAT,
    '-write',
    'info:' .. vim.fs.joinpath(directory, SIZE_FILE),
    '-background',
    magick_source.TRANSPARENT,
    '-gravity',
    'northwest',
    '-extent',
    WHOLE_CELLS_FORMAT:format(width, width, height, height),
    'png32:' .. vim.fs.joinpath(directory, PICTURE_FILE),
  })
end

---@param directory string
---@return integer? width
---@return integer? height
local function read_size(directory)
  local size = file_reader.read(vim.fs.joinpath(directory, SIZE_FILE)) or ''
  return captured_integers.read(size, SIZE_PATTERN)
end

---@param directory string
---@param cell_size CellSizeProps
---@param is_moving? boolean
---@return ImageArtProps?
function placeholder_converter.register(directory, cell_size, is_moving)
  local path = vim.fs.joinpath(directory, PICTURE_FILE)
  local padded_width, padded_height = png_size.read(path)
  local width, height = read_size(directory)
  local png = file_reader.read(path)
  if not padded_width or not padded_height or not png then return nil end
  width, height = width or padded_width, height or padded_height
  local columns =
    number_rounding.round_at_least(padded_width / cell_size.width, 1)
  local rows =
    number_rounding.round_at_least(padded_height / cell_size.height, 1)
  local image_id, highlight = graphics_image_registry.allocate()
  kitty_graphics_protocol.transmit_png {
    image_id = image_id,
    png = png,
    columns = columns,
    rows = rows,
  }
  local payload = is_moving and kitty_frame.build(image_id, png, width, height)
    or NO_PAYLOAD
  return {
    positioned_image_id = graphics_image_registry.register_placeholder(
      payload,
      columns,
      rows
    ),
    transmitted_image_id = image_id,
    lines = graphics_placeholder_builder.build_lines(columns, rows),
    highlight = highlight,
    columns = columns,
    rows = rows,
    byte_count = padded_width * padded_height * rgba_pixel.BYTES + #payload,
    width = width,
    height = height,
  }
end

return placeholder_converter
