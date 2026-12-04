local table_highlight = require 'scaled_markdown.mods.table.highlight'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

local OUTER_BORDER_WIDTH = 1

---@class table_row_decoration
local table_row_decoration = {}

---@param chunk TableVirtualChunkProps
---@param highlight_group string
---@return TableVirtualChunkProps
local function stack_highlight(chunk, highlight_group)
  local chunk_highlight = chunk[2]
  ---@type string[]
  local highlight_groups = type(chunk_highlight) == 'table'
      and vim.list_extend({}, chunk_highlight)
    or { chunk_highlight }
  highlight_groups[#highlight_groups + 1] = highlight_group
  return { chunk[1], highlight_groups }
end

---@param line TableVirtualLineProps
---@param chunk TableVirtualChunkProps
local function append_merged(line, chunk)
  local last_chunk = line[#line]
  if last_chunk and vim.deep_equal(last_chunk[2], chunk[2]) then
    last_chunk[1] = last_chunk[1] .. chunk[1]
    return
  end
  line[#line + 1] = chunk
end

---@param line TableVirtualLineProps
---@param base_group string
---@param decoration_props TableRowDecorationProps
---@return TableVirtualLineProps
local function stack_line_highlight(line, base_group, decoration_props)
  local line_width = virtual_text_chunks.measure_width(line)
  local last_column = line_width - 1
  ---@type TableVirtualLineProps
  local stacked_line = {}
  local column = 0
  for _, chunk in ipairs(line) do
    for _, character in ipairs(utf8_text.split_characters(chunk[1])) do
      local character_width = utf8_text.display_width(character)
      local is_outer_border = column < OUTER_BORDER_WIDTH
        or column + character_width - 1 > last_column - OUTER_BORDER_WIDTH
      append_merged(
        stacked_line,
        is_outer_border and { character, chunk[2] }
          or stack_highlight(
            { character, chunk[2] },
            table_highlight.group_at(
              base_group,
              decoration_props,
              column - OUTER_BORDER_WIDTH,
              line_width - OUTER_BORDER_WIDTH * 2
            )
          )
      )
      column = column + character_width
    end
  end
  return stacked_line
end

---@param lines TableVirtualLineProps[]
---@param body_index integer
---@param is_last_body boolean
---@param mod_config TableConfigProps
---@return TableVirtualLineProps[]
function table_row_decoration.decorate(
  lines,
  body_index,
  is_last_body,
  mod_config
)
  ---@type TableVirtualLineProps[]
  local decorated_lines = { unpack(lines) }
  if mod_config.row_stripes.enabled and body_index % 2 == 0 then
    for line_index, line in ipairs(decorated_lines) do
      decorated_lines[line_index] = stack_line_highlight(
        line,
        table_highlight.GROUPS.ROW_STRIPE,
        mod_config.row_stripes
      )
    end
  end
  if
    mod_config.row_underline.enabled
    and not is_last_body
    and #decorated_lines > 0
  then
    decorated_lines[#decorated_lines] = stack_line_highlight(
      decorated_lines[#decorated_lines],
      table_highlight.GROUPS.ROW_UNDERLINE,
      mod_config.row_underline
    )
  end
  return decorated_lines
end

return table_row_decoration
