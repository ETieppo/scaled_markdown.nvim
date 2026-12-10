local config_store = require 'scaled_markdown.core.config.config_store'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local magick_limits = require 'scaled_markdown.core.image.magick_limits'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'
local sixel_header = require 'scaled_markdown.core.terminal.sixel_header'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local VECTOR_DENSITY = '288'
---@type table<string, boolean>
local VECTOR_READERS = { rsvg = true, svgz = true }
local FIRST_FRAME_SUFFIX = '[0]'
local WHOLE_IMAGE_FILE = 'whole.six'
local STRIP_FILES = numbered_files.define('strip', 'six')
local STILL_COLORS = '256'

---@class ImageArtProps
---@field positioned_image_id integer
---@field columns integer
---@field rows integer
---@field byte_count integer
---@field width integer
---@field height integer
---@field box? ImageBoxProps

---@class sixel_converter
local sixel_converter = {}

---@param source ImageSourceProps
---@param box ImageBoxProps
---@param cell_size CellSizeProps
---@param directory string
---@param colors? string
---@return string[]
function sixel_converter.build_command(
  source,
  box,
  cell_size,
  directory,
  colors
)
  local images = config_store.get().images --[[@as ImagesProps]]
  local geometry = ('%dx%d'):format(box.width, box.height)
  if not box.is_filled then geometry = geometry .. '>' end
  local command = magick_limits.limited_command(images.command)
  if box.is_filled and VECTOR_READERS[source.reader] then
    vim.list_extend(command, { '-density', VECTOR_DENSITY })
  end
  vim.list_extend(command, {
    '-background',
    terminal_image_background.resolve(),
    source.reader .. ':' .. source.path .. FIRST_FRAME_SUFFIX,
    '-auto-orient',
    '-flatten',
    '-resize',
    geometry,
    '-colors',
    colors or STILL_COLORS,
    '-write',
    'sixel:' .. vim.fs.joinpath(directory, WHOLE_IMAGE_FILE),
    '-crop',
    ('%dx%d'):format(box.width, cell_size.height),
    '+repage',
    '+adjoin',
    'sixel:' .. numbered_files.template_path(STRIP_FILES, directory),
  })
  return command
end

---@param directory string
---@param cell_size CellSizeProps
---@return ImageArtProps?
function sixel_converter.register(directory, cell_size)
  local payload = file_reader.read(vim.fs.joinpath(directory, WHOLE_IMAGE_FILE))
  local width, height = sixel_header.read(payload or '')
  if not width or not height then return nil end
  local columns = math.ceil(width / cell_size.width)
  local rows = math.ceil(height / cell_size.height)
  local byte_count = #payload --[[@as string]]
  ---@type string[]
  local strips = {}
  for _, path in ipairs(numbered_files.list(STRIP_FILES, directory)) do
    local strip = file_reader.read(path) or ''
    strips[#strips + 1] = strip
    byte_count = byte_count + #strip
  end
  return {
    positioned_image_id = graphics_image_registry.register_positioned(
      payload --[[@as string]],
      columns,
      rows,
      #strips == rows and strips or nil
    ),
    columns = columns,
    rows = rows,
    byte_count = byte_count,
    width = width,
    height = height,
  }
end

return sixel_converter
