local magick_source = require 'scaled_markdown.core.image.magick_source'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local HEX_COLOR_PATTERN = '^#%x%x%x%x%x%x$'
local CLEAR_ALPHA = '00'
local SOLID_ALPHA = 'ff'
local QUARTER_TURN_LEFT = '-90'

---@class shown_picture
local shown_picture = {}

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

---@param source ImageSourceProps
---@param box ImageBoxProps
---@param background string
---@return string[]
function shown_picture.build_command(source, box, background)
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
    add_fades(command, box, terminal_image_background.resolve())
  end
  if box.stretch_width then
    vim.list_extend(command, {
      '-sample',
      ('%dx%d!'):format(box.stretch_width, box.stretch_height),
    })
  end
  return command
end

return shown_picture
