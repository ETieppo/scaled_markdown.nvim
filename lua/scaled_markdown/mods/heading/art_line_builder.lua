local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local icon_column = require 'scaled_markdown.mods.heading.icon_column'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

---@class heading_art_line_builder
local art_line_builder = {}

---@param art_line string
---@param art_width integer
---@param text_art_dto TextArtProps
---@param art_props HeadProps
---@return [string, string][]
local function color_art_line(art_line, art_width, text_art_dto, art_props)
  if text_art_dto.highlight then
    return { { art_line, text_art_dto.highlight } }
  end
  return gradient_chunks.from_text(art_line, art_width, art_props)
end

---@param text_art_dto TextArtProps
---@param art_props HeadProps
---@param offset integer
---@param start_col integer
---@param source_width integer
---@return [string, string][] first_line
---@return [string, string][][] extra_lines
function art_line_builder.build(
  text_art_dto,
  art_props,
  offset,
  start_col,
  source_width
)
  local art_lines = text_art_dto.lines
  local art_width = utf8_text.max_display_width(art_lines)
  local icon_row = icon_column.row(art_props, #art_lines)
  ---@type [string, string][][]
  local lines = {}
  for line_index, art_line in ipairs(art_lines) do
    local left = line_index == 1 and offset or start_col + offset
    local chunks = virtual_text_chunks.append_padding({}, left)
    vim.list_extend(
      chunks,
      icon_column.build(art_props, icon_row == line_index)
    )
    lines[line_index] = vim.list_extend(
      chunks,
      color_art_line(art_line, art_width, text_art_dto, art_props)
    )
  end
  local first_line = table.remove(lines, 1)
  local covered_width = offset
    + icon_column.measure(art_props)
    + utf8_text.display_width(art_lines[1])
  virtual_text_chunks.append_padding(first_line, source_width - covered_width)
  return first_line, lines
end

return art_line_builder
