local file_reader = require 'scaled_markdown.core.file.file_reader'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'
local sixel_header = require 'scaled_markdown.core.terminal.sixel_header'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local WHOLE_IMAGE_FILE = 'whole.six'
local STRIP_FILES = numbered_files.define('strip', 'six')
local STILL_COLORS = '256'
local HEX_COLOR_PATTERN = '^#%x%x%x%x%x%x$'
local CLEAR_ALPHA = '00'
local SOLID_ALPHA = 'ff'
local QUARTER_TURN_LEFT = '-90'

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

---@param command string[]
---@param box ImageBoxProps
---@param background string
---@param width integer
---@param is_left boolean
local function add_fade(command, box, background, width, is_left)
  local near_alpha = is_left and SOLID_ALPHA or CLEAR_ALPHA
  local far_alpha = is_left and CLEAR_ALPHA or SOLID_ALPHA
  vim.list_extend(command, {
    '(',
    '-size',
    ('%dx%d'):format(box.height, width),
    ('gradient:%s%s-%s%s'):format(
      background,
      near_alpha,
      background,
      far_alpha
    ),
    '-rotate',
    QUARTER_TURN_LEFT,
    ')',
    '-geometry',
    ('+%d+0'):format(is_left and 0 or box.width - width),
    '-composite',
  })
end

---@param command string[]
---@param box ImageBoxProps
---@param background string
local function add_fades(command, box, background)
  if not background:match(HEX_COLOR_PATTERN) then return end
  if box.fade_left then
    add_fade(command, box, background, box.fade_left, true)
  end
  if box.fade_right then
    add_fade(command, box, background, box.fade_right, false)
  end
end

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
  local background = terminal_image_background.resolve()
  local command = magick_source.read_at_shown_size(source, box, background)
  if box.slice_top or box.pan_left then
    vim.list_extend(command, {
      '-crop',
      ('%dx%d+%d+%d'):format(
        box.width,
        box.height,
        box.pan_left or 0,
        box.slice_top or 0
      ),
      '+repage',
    })
    add_fades(command, box, background)
  end
  if box.stretch_width then
    vim.list_extend(command, {
      '-sample',
      ('%dx%d!'):format(box.stretch_width, box.stretch_height),
    })
  end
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
