local image_size = require 'scaled_markdown.core.image.image_size'
local picture_request = require 'scaled_markdown.core.image.picture_request'
local picture_slices = require 'scaled_markdown.core.image.picture_slices'

---@class PicturePlaceProps
---@field context_dto RenderContextProps<MaxWidthProps>
---@field block PictureBlockProps
---@field start_col integer
---@field anchor_row integer
---@field anchor_rows integer[]
---@field unwrapped_rows integer[]
---@field own_columns? integer
---@field room_columns integer
---@field max_rows integer

---@class PictureLayoutProps
---@field block PictureBlockProps
---@field pan? ImagePanProps
---@field parts? PictureBlockPartProps[]

---@class picture_layout
local picture_layout = {}

---@param place PicturePlaceProps
---@param columns integer?
---@return PictureBlockProps
local function size_block(place, columns)
  if not columns or columns == place.own_columns then return place.block end
  local sized_block = vim.tbl_extend('force', {}, place.block)
  sized_block.width = image_size.format_width(columns)
  return sized_block
end

---@param place PicturePlaceProps
---@param block PictureBlockProps
---@param pan ImagePanProps?
---@return PictureBlockPartProps[]?
local function slice(place, block, pan)
  local context_dto, start_col = place.context_dto, place.start_col
  local parts = picture_slices.resolve(
    context_dto,
    block,
    start_col,
    place.unwrapped_rows,
    pan
  )
  if parts or #place.unwrapped_rows == #place.anchor_rows then return parts end
  return picture_slices.resolve(
    context_dto,
    block,
    start_col,
    place.anchor_rows,
    pan
  )
end

---@param place PicturePlaceProps
---@param columns? integer
---@param left_column? integer
---@return PictureLayoutProps
function picture_layout.build(place, columns, left_column)
  local block = size_block(place, columns)
  ---@type ImagePanProps?
  local pan = nil
  if columns and columns > place.room_columns then
    pan = { left_column = left_column or 0, full_columns = columns }
  end
  return { block = block, pan = pan, parts = slice(place, block, pan) }
end

---@param place PicturePlaceProps
---@param layout PictureLayoutProps
---@return integer[]
function picture_layout.list_rows(place, layout)
  if not layout.parts then return { place.anchor_row } end
  ---@type integer[]
  local rows = {}
  for index, part in ipairs(layout.parts) do
    rows[index] = part.last_row
  end
  return rows
end

---@param place PicturePlaceProps
---@param layout PictureLayoutProps
---@return boolean is_ready
function picture_layout.prepare(place, layout)
  local is_ready = true
  ---@type PictureBlockPartProps[]
  local parts = layout.parts
    or { { first_row = place.anchor_row, last_row = place.anchor_row } }
  for _, part in ipairs(parts) do
    local is_part_ready = picture_request.prepare(place.context_dto.buf, {
      source = layout.block.source,
      width = layout.block.width,
      slice = part.slice,
      pan = layout.pan,
      is_drawing = layout.block.is_drawing,
    }, place.room_columns, place.max_rows)
    is_ready = is_ready and is_part_ready
  end
  return is_ready
end

return picture_layout
