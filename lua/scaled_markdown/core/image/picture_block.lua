local concealed_columns =
  require 'scaled_markdown.core.render.concealed_columns'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local image_block = require 'scaled_markdown.core.image.image_block'
local image_prefix = require 'scaled_markdown.core.image.image_prefix'
local image_size = require 'scaled_markdown.core.image.image_size'
local picture_request = require 'scaled_markdown.core.image.picture_request'
local picture_view = require 'scaled_markdown.core.image.picture_view'
local png_size = require 'scaled_markdown.core.image.png_size'
local shared_text_area = require 'scaled_markdown.core.render.shared_text_area'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class PictureBlockProps
---@field first_row integer
---@field last_row integer
---@field anchor_first_row? integer
---@field anchor_last_row? integer
---@field prefix? string
---@field source ImageSourceProps
---@field width? string
---@field is_centered? boolean
---@field starts_fitted? boolean
---@field enlarge? PictureEnlargeFn
---@field is_drawing? boolean

---@class PictureBlockPartProps
---@field first_row integer
---@field last_row integer
---@field slice? ImageSliceProps

---@class picture_block
local picture_block = {}

---@param context_dto RenderContextProps<MaxWidthProps>
---@param first_row integer
---@param last_row integer
---@return boolean
function picture_block.is_edited(context_dto, first_row, last_row)
  local writer = context_dto.writer.until_edited --[[@as ExtmarkWriterProps]]
  for row = first_row, last_row do
    if writer.is_revealed(row) then return true end
  end
  return false
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param block PictureBlockProps
---@return string
local function resolve_prefix(context_dto, block)
  if block.prefix then return block.prefix end
  local line = context_dto.line_at(block.last_row)
  return line:sub(1, image_prefix.measure(line))
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param block PictureBlockProps
---@param prefix string
---@return integer[] rows
---@return integer[] unwrapped_rows
local function collect_anchor_rows(context_dto, block, prefix)
  local text_width = shared_text_area.resolve(context_dto).width
  local wraps = vim.wo[context_dto.win].wrap
  ---@type integer[]
  local rows = {}
  ---@type integer[]
  local unwrapped_rows = {}
  local first_row = block.anchor_first_row or block.first_row
  for row = first_row, block.anchor_last_row or block.last_row do
    local line = context_dto.line_at(row)
    if line:sub(1, #prefix) == prefix then
      rows[#rows + 1] = row
      if not wraps or utf8_text.display_width(line) <= text_width then
        unwrapped_rows[#unwrapped_rows + 1] = row
      end
    end
  end
  return rows, unwrapped_rows
end

---@param block PictureBlockProps
---@return integer?
local function count_full_columns(block)
  if block.width then
    local columns = image_size.parse_width(block.width, math.huge)
    return columns ~= math.huge and columns or nil
  end
  local picture_width = png_size.read(block.source.path)
  if not picture_width then return nil end
  return math.ceil(picture_width / terminal_cell_size.resolve().width)
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param block PictureBlockProps
---@param parts PictureBlockPartProps[]
---@param start_col integer
---@param pan ImagePanProps?
---@return boolean
local function are_ready(context_dto, block, parts, start_col, pan)
  local limits =
    image_block.limits(context_dto, parts[#parts].last_row, start_col)
  local is_ready = true
  for _, part in ipairs(parts) do
    local art = picture_request.load(context_dto.buf, {
      source = block.source,
      width = block.width,
      slice = part.slice,
      pan = pan,
      is_drawing = block.is_drawing,
    }, limits.max_columns, limits.max_rows)
    is_ready = is_ready and art ~= nil
  end
  return is_ready
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param block PictureBlockProps
---@param part PictureBlockPartProps
---@param start_col integer
---@param hidden_until_row integer?
---@param pan ImagePanProps?
---@return boolean
local function render_part(
  context_dto,
  block,
  part,
  start_col,
  hidden_until_row,
  pan
)
  local has_hidden_rows = part.last_row > part.first_row
  local is_drawn = image_block.render(context_dto, {
    row = part.last_row,
    start_col = start_col,
    end_col = #context_dto.line_at(part.last_row),
    source = block.source,
    width = block.width,
    slice = part.slice,
    pan = pan,
    is_centered = block.is_centered,
    enlarge = block.enlarge,
    is_drawing = block.is_drawing,
    hidden_from_row = has_hidden_rows and part.first_row or nil,
    hidden_until_row = hidden_until_row,
  })
  if not is_drawn then return false end
  local writer = context_dto.writer.until_edited --[[@as ExtmarkWriterProps]]
  for row = part.first_row, part.last_row - 1 do
    concealed_range.hide_line(writer, row)
  end
  for row = part.last_row + 1, hidden_until_row or part.last_row do
    concealed_range.hide_line(writer, row)
  end
  return true
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param block PictureBlockProps
---@return boolean
function picture_block.render(context_dto, block)
  local has_hidden_rows = block.last_row > block.first_row
  if
    has_hidden_rows and not concealed_columns.is_concealing(context_dto.win)
  then
    return false
  end
  if picture_block.is_edited(context_dto, block.first_row, block.last_row) then
    return false
  end
  local prefix = resolve_prefix(context_dto, block)
  local start_col = #prefix
  local anchor_rows, unwrapped_rows =
    collect_anchor_rows(context_dto, block, prefix)
  local anchor_row = unwrapped_rows[#unwrapped_rows]
    or anchor_rows[#anchor_rows]
  if not anchor_row then return false end
  local limits = image_block.limits(context_dto, anchor_row, start_col)
  ---@type PicturePlaceProps
  local place = {
    context_dto = context_dto,
    block = block,
    start_col = start_col,
    anchor_row = anchor_row,
    anchor_rows = anchor_rows,
    unwrapped_rows = unwrapped_rows,
    own_columns = count_full_columns(block),
    room_columns = limits.max_columns,
    max_rows = limits.max_rows,
  }
  local layout = picture_view.resolve(place)
  local pan, parts = layout.pan, layout.parts
  block = layout.block
  if parts and not are_ready(context_dto, block, parts, start_col, pan) then
    return false
  end
  parts = parts or { { first_row = block.first_row, last_row = anchor_row } }
  for index, part in ipairs(parts) do
    local hidden_until_row = index == #parts
        and block.last_row > anchor_row
        and block.last_row
      or nil
    local is_drawn =
      render_part(context_dto, block, part, start_col, hidden_until_row, pan)
    if not is_drawn then return false end
  end
  picture_view.prepare_nearby(place, layout)
  return true
end

return picture_block
