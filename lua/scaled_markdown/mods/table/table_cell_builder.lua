local image_cells = require 'scaled_markdown.core.image.image_cells'
local image_service = require 'scaled_markdown.core.image.image_service'
local inline_picture = require 'scaled_markdown.core.image.inline_picture'
local table_cell_picture =
  require 'scaled_markdown.mods.table.table_cell_picture'
local table_cell_parser = require 'scaled_markdown.mods.table.table_cell_parser'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local ESCAPED_PIPE_PATTERN = '\\|'
local PIPE = '|'

---@alias TableCellBuilderProps fun(text: string): TableCellDto

---@class TableCellLimitsProps
---@field max_columns integer
---@field max_rows integer

---@class table_cell_builder
local table_cell_builder = {}

---@param cell_dto TableCellDto
---@param text string
---@param highlight? string
local function append(cell_dto, text, highlight)
  cell_dto.segments[#cell_dto.segments + 1] =
    { text = text, is_code = false, highlight = highlight }
  cell_dto.text = cell_dto.text .. text
end

---@param cell_dto TableCellDto
---@param source_text string
local function append_source(cell_dto, source_text)
  local parsed_dto = table_cell_parser.parse(source_text)
  vim.list_extend(cell_dto.segments, parsed_dto.segments)
  cell_dto.text = cell_dto.text .. parsed_dto.text
end

---@param text string
---@param spans InlineSpanProps[]
---@param append_span fun(cell_dto: TableCellDto, span: InlineSpanProps)
---@return TableCellDto
local function compose(text, spans, append_span)
  ---@type TableCellDto
  local cell_dto = { text = '', segments = {} }
  local next_index = 1
  for _, span in ipairs(spans) do
    append_source(cell_dto, text:sub(next_index, span.start_index - 1))
    append_span(cell_dto, span)
    next_index = span.end_index + 1
  end
  append_source(cell_dto, text:sub(next_index))
  return cell_dto
end

---@param cell_dto TableCellDto
---@param span InlineSpanProps
local function append_as_text(cell_dto, span)
  for _, chunk in ipairs(span.chunks) do
    append(cell_dto, chunk[1], chunk[2])
  end
end

---@param text string
---@param spans InlineSpanProps[]
---@param limits TableCellLimitsProps
---@param buf integer
---@return TableCellDto
local function compose_with_pictures(text, spans, limits, buf)
  ---@type TableInlinePictureProps[]
  local inline_pictures = {}
  local is_alone = spans[1].start_index == 1 and spans[1].end_index == #text
  ---@type ImageArtProps?
  local tall_art = nil
  local cell_dto = compose(text, spans, function(cell_dto, span)
    if not span.request_picture then return append_as_text(cell_dto, span) end
    local art = inline_picture.load(
      buf,
      span.request_picture(),
      limits.max_columns,
      is_alone and limits.max_rows or nil
    )
    if not art then return append_as_text(cell_dto, span) end
    if art.rows > 1 then tall_art = art end
    inline_pictures[#inline_pictures + 1] = {
      image_id = art.positioned_image_id,
      col_offset = utf8_text.display_width(cell_dto.text),
    }
    append(cell_dto, image_cells.read(art, 1))
  end)
  if tall_art then
    cell_dto.picture = table_cell_picture.from_art(tall_art)
  elseif #inline_pictures > 0 then
    cell_dto.inline_pictures = inline_pictures
    cell_dto.text_only = compose(text, spans, append_as_text)
  end
  return cell_dto
end

---@param context_dto TableContextDto
---@param resolve_limits fun(): TableCellLimitsProps
---@return TableCellBuilderProps
function table_cell_builder.new(context_dto, resolve_limits)
  return function(source_text)
    local text = source_text:gsub(ESCAPED_PIPE_PATTERN, PIPE)
    local spans = context_dto.inline_spans(text)
    if #spans == 0 then return table_cell_parser.parse(source_text) end
    if not image_service.is_available() then
      return compose(text, spans, append_as_text)
    end
    return compose_with_pictures(text, spans, resolve_limits(), context_dto.buf)
  end
end

---@param cell_dto TableCellDto
---@param column_width integer
---@return TableCellDto
function table_cell_builder.fit(cell_dto, column_width)
  if
    cell_dto.text_only
    and utf8_text.display_width(cell_dto.text) > column_width
  then
    return cell_dto.text_only
  end
  return cell_dto
end

return table_cell_builder
