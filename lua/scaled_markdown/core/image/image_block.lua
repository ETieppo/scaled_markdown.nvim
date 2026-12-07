local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local html_alignment = require 'scaled_markdown.core.html.html_alignment'
local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_source = require 'scaled_markdown.core.image.image_source'
local node_width = require 'scaled_markdown.core.render.node_width'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local window_geometry = require 'scaled_markdown.core.render.window_geometry'

local WHITESPACE_ONLY_PATTERN = '^%s*$'
local HIDDEN_LINE = ''
local HIDDEN_TEXT = ''
local WINDOW_ROW_MARGIN = 2

---@class ImageWrapperProps
---@field start_col integer
---@field end_col integer

---@class ImageBlockProps: ImageWrapperProps
---@field row integer
---@field src? string
---@field width? string
---@field height? string
---@field wrapper? ImageWrapperProps

---@class ImageTextAreaProps
---@field width integer
---@field height integer

---@type [string, string][]
local BLANK_VIRTUAL_LINE = {}

---@class image_block
local image_block = {}

---@param line string
---@param wrapper ImageWrapperProps
---@return boolean
local function stands_alone(line, wrapper)
  return line:sub(1, wrapper.start_col):match(WHITESPACE_ONLY_PATTERN) ~= nil
    and line:sub(wrapper.end_col + 1):match(WHITESPACE_ONLY_PATTERN) ~= nil
end

---@param line string
---@param wrapper ImageWrapperProps
---@return integer
local function indent_width(line, wrapper)
  return vim.fn.strdisplaywidth(line:sub(1, wrapper.start_col))
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@return ImageTextAreaProps
local function shared_text_area(context_dto)
  local area = {
    width = context_dto.text_area_width,
    height = vim.api.nvim_win_get_height(context_dto.win),
  }
  local tabpage = vim.api.nvim_win_get_tabpage(context_dto.win)
  for _, win in ipairs(vim.fn.win_findbuf(context_dto.buf)) do
    if vim.api.nvim_win_get_tabpage(win) == tabpage then
      area.width = math.min(area.width, window_geometry.text_area_width(win))
      area.height = math.min(area.height, vim.api.nvim_win_get_height(win))
    end
  end
  return area
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param area ImageTextAreaProps
---@param line string
---@return boolean? wraps
---@return boolean? can_unwrap
local function check_wrap(context_dto, area, line)
  local wo = vim.wo[context_dto.win]
  if not wo.wrap then return false, true end
  if utf8_text.display_width(line) <= area.width then return false, true end
  return true, wo.conceallevel > 0
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param area ImageTextAreaProps
---@param picture_width integer
---@param block ImageBlockProps
---@param indent integer
---@return ImageArtProps?
local function request_art(context_dto, area, picture_width, block, indent)
  image_file_watcher.add(
    context_dto.buf,
    image_source.locate(context_dto.buf, block.src)
  )
  local source = image_source.resolve(context_dto.buf, block.src)
  if not source then return nil end
  local max_columns = math.max(1, picture_width - indent)
  local width_columns = image_service.parse_width(block.width, max_columns)
  local art = image_service.request {
    buf = context_dto.buf,
    source = source,
    max_columns = max_columns,
    max_rows = math.max(1, area.height - WINDOW_ROW_MARGIN),
    width_columns = width_columns,
    height_pixels = not width_columns and image_service.parse_height(
      block.height
    ) or nil,
  }
  if art == nil then return image_service.last_drawn(source.path) end
  return art or nil
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param block ImageBlockProps
---@return boolean
function image_block.render(context_dto, block)
  local line = context_dto.line_at(block.row)
  ---@type ImageWrapperProps
  local wrapper = block.wrapper or block
  if not stands_alone(line, wrapper) then return false end
  if image_source.is_for_other_theme(block.src) then
    context_dto.writer.set_extmark(
      block.row,
      0,
      { conceal_lines = HIDDEN_LINE }
    )
    return true
  end
  if not image_service.is_available() then return false end
  local area = shared_text_area(context_dto)
  local wraps, can_unwrap = check_wrap(context_dto, area, line)
  if not can_unwrap then return false end
  local indent = indent_width(line, wrapper)
  local picture_width = node_width.resolve(area.width, context_dto.mod_config)
  local art = request_art(context_dto, area, picture_width, block, indent)
  if not art then return false end
  ---@type [string, string][][]
  local extra_lines = {}
  for line_index = 1, art.rows - 1 do
    extra_lines[line_index] = BLANK_VIRTUAL_LINE
  end
  local is_centered = html_alignment.is_centered(
    context_dto.buf,
    block.row,
    block.start_col,
    block.end_col
  )
  local col_offset = is_centered
      and math.max(0, math.floor((picture_width - art.columns) / 2))
    or nil
  local cover_width = math.max(
    utf8_text.display_width(line),
    (col_offset or indent) + art.columns
  )
  local writer = context_dto.writer
  if wraps then
    writer.set_picture_extmark(
      block.row,
      0,
      { end_row = block.row, end_col = #line, conceal = HIDDEN_TEXT }
    )
  end
  writer.set_picture_extmark(block.row, 0, {
    virt_text = {
      { string.rep(' ', cover_width), CORE_CONSTANTS.PADDING_HIGHLIGHT },
    },
    virt_text_pos = 'overlay',
    virt_lines = extra_lines,
  })
  if not writer.is_edited(block.row) then
    image_placement_registry.add(context_dto.buf, {
      row = block.row,
      col = wrapper.start_col,
      col_offset = col_offset,
      image_id = art.positioned_image_id,
      hides_source = wraps or nil,
    })
  end
  return true
end

return image_block
