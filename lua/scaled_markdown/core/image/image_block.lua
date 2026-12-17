local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local concealed_columns =
  require 'scaled_markdown.core.render.concealed_columns'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local html_alignment = require 'scaled_markdown.core.html.html_alignment'
local image_cells = require 'scaled_markdown.core.image.image_cells'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_prefix = require 'scaled_markdown.core.image.image_prefix'
local image_source = require 'scaled_markdown.core.image.image_source'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local node_width = require 'scaled_markdown.core.render.node_width'
local picture_band = require 'scaled_markdown.core.image.picture_band'
local picture_request = require 'scaled_markdown.core.image.picture_request'
local shared_text_area = require 'scaled_markdown.core.render.shared_text_area'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

---@class ImageBlockProps: ImageWrapperProps, PictureRequestProps
---@field row integer
---@field wrapper? ImageWrapperProps
---@field is_centered? boolean
---@field hidden_from_row? integer
---@field hidden_until_row? integer

---@class image_block
local image_block = {}

---@param context_dto RenderContextDto<MaxWidthProps>
---@param area SharedTextAreaProps
---@param line string
---@return boolean
local function does_wrap(context_dto, area, line)
  return vim.wo[context_dto.win].wrap
    and utf8_text.display_width(line) > area.width
end

---@class ImageBlockLimitsProps
---@field area SharedTextAreaProps
---@field picture_width integer
---@field indent integer
---@field max_columns integer
---@field max_rows integer

---@param context_dto RenderContextDto<MaxWidthProps>
---@param row integer
---@param start_col integer
---@return ImageBlockLimitsProps
function image_block.limits(context_dto, row, start_col)
  local area = shared_text_area.resolve(context_dto)
  local prefix = context_dto.line_at(row):sub(1, start_col)
  local indent = utf8_text.display_width(prefix)
  local picture_width = node_width.resolve(area.width, context_dto.mod_config)
  return {
    area = area,
    picture_width = picture_width,
    indent = indent,
    max_columns = math.max(1, picture_width - indent),
    max_rows = picture_request.max_rows(area),
  }
end

---@param context_dto RenderContextDto<MaxWidthProps>
---@param block ImageBlockProps
---@return boolean
function image_block.render(context_dto, block)
  local line = context_dto.line_at(block.row)
  ---@type ImageWrapperProps
  local wrapper = block.wrapper or block
  if not image_prefix.stands_alone(line, wrapper) then return false end
  if image_source.is_for_other_theme(block.src) then
    concealed_range.hide_line(context_dto.writer, block.row)
    return true
  end
  local limits = image_block.limits(context_dto, block.row, wrapper.start_col)
  local wraps = does_wrap(context_dto, limits.area, line)
  if wraps and not concealed_columns.is_concealing(context_dto.win) then
    return false
  end
  local prefix = line:sub(1, wrapper.start_col)
  local indent = limits.indent
  local picture_width = limits.picture_width
  local art, picture, is_pending = picture_request.load(
    context_dto.buf,
    block,
    limits.max_columns,
    limits.max_rows
  )
  if art or is_pending then
    inlaid_picture_registry.add(context_dto.buf, block.row, block.start_col)
  end
  if not art then return false end
  local has_marker = not utf8_text.is_blank(prefix)
  local cover_col = has_marker and wrapper.start_col or 0
  local extra_line = has_marker
      and context_dto.decorate_line_prefix(block.row, wrapper.start_col)
    or virtual_text_chunks.BLANK_LINE
  local is_centered = block.is_centered
    or html_alignment.is_centered(
      context_dto.buf,
      block.row,
      block.start_col,
      block.end_col
    )
  local col_offset = is_centered
      and node_width.center(picture_width, art.columns)
    or nil
  local left = has_marker and 0 or col_offset or indent
  local cover_width = math.max(
    utf8_text.display_width(line:sub(cover_col + 1)),
    left + art.columns
  )
  local extra_lines = image_cells.build_lines(art, 2, extra_line, left)
  if picture_band.is_on(context_dto.win, block.row) then
    extra_lines = picture_band.add_to_lines(
      context_dto.win,
      extra_lines,
      art.lines and cover_width - left - art.columns or cover_width
    )
  end
  local writer = context_dto.writer.until_edited --[[@as ExtmarkWriterProps]]
  writer.drop_inline_text(block.row, wrapper.start_col, wrapper.end_col)
  image_placement_registry.drop_inline(
    context_dto.buf,
    block.row,
    wrapper.start_col,
    wrapper.end_col
  )
  if wraps then
    concealed_range.hide(writer, block.row, cover_col, block.row, #line)
  end
  writer.set_extmark(block.row, cover_col, {
    virt_text = image_cells.cover(art, 1, left, cover_width),
    virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.OVERLAY,
    virt_lines = extra_lines,
  })
  if not writer.is_revealed(block.row) then
    image_placement_registry.add(context_dto.buf, {
      row = block.row,
      col = wrapper.start_col,
      col_offset = col_offset,
      image_id = art.positioned_image_id,
      hides_source = wraps or nil,
      hidden_from_row = block.hidden_from_row,
      hidden_until_row = block.hidden_until_row,
      picture = picture,
    })
  end
  return true
end

return image_block
