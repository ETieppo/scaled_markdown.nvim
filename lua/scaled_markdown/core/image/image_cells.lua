local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

---@class image_cells
local image_cells = {}

---@param art ImageArtProps
---@param row_index integer
---@return string text
---@return string? highlight
function image_cells.read(art, row_index)
  if art.lines and art.highlight then
    return art.lines[row_index] or '', art.highlight
  end
  return (' '):rep(art.columns), nil
end

---@param art ImageArtProps
---@param row_index integer
---@param left integer
---@param cover_width integer
---@return [string, string][]
function image_cells.cover(art, row_index, left, cover_width)
  if not art.lines then return { virtual_text_chunks.padding(cover_width) } end
  ---@type [string, string][]
  local chunks = {}
  if left > 0 then chunks[1] = virtual_text_chunks.padding(left) end
  chunks[#chunks + 1] = { image_cells.read(art, row_index) }
  local remaining_width = cover_width - left - art.columns
  if remaining_width > 0 then
    chunks[#chunks + 1] = virtual_text_chunks.padding(remaining_width)
  end
  return chunks
end

---@param art ImageArtProps
---@param first_row_index integer
---@param prefix_line [string, string][]
---@param left integer
---@return [string, string][][]
function image_cells.build_lines(art, first_row_index, prefix_line, left)
  if not art.lines then
    return virtual_text_chunks.repeat_line(
      prefix_line,
      art.rows - first_row_index + 1
    )
  end
  ---@type [string, string][][]
  local lines = {}
  for row_index = first_row_index, art.rows do
    lines[#lines + 1] = vim.list_extend(
      vim.list_extend({}, prefix_line),
      image_cells.cover(art, row_index, left, left + art.columns)
    )
  end
  return lines
end

return image_cells
