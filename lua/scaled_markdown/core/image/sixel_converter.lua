local file_reader = require 'scaled_markdown.core.file.file_reader'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'
local shown_picture = require 'scaled_markdown.core.image.shown_picture'
local sixel_header = require 'scaled_markdown.core.terminal.sixel_header'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local WHOLE_IMAGE_FILE = 'whole.six'
local STRIP_FILES = numbered_files.define('strip', 'six')
local STILL_COLORS = '256'

---@class sixel_converter
local sixel_converter = {}

---@param box ImageBoxProps
---@return boolean
local function has_few_colors(box)
  return box.is_drawing == true
    and box.is_sized == true
    and not box.fade_left
    and not box.fade_right
end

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
  local command = shown_picture.build_command(
    source,
    box,
    terminal_image_background.resolve()
  )
  if not has_few_colors(box) then
    vim.list_extend(command, { '-colors', colors or STILL_COLORS })
  end
  local whole = 'sixel:' .. vim.fs.joinpath(directory, WHOLE_IMAGE_FILE)
  if box.roam_height then
    command[#command + 1] = whole
    return command
  end
  vim.list_extend(command, {
    '-write',
    whole,
    '-crop',
    ('%dx%d'):format(box.stretch_width or box.width, cell_size.height),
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
