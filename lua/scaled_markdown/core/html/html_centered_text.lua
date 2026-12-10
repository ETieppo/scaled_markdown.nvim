local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local html_alignment = require 'scaled_markdown.core.html.html_alignment'
local node_width = require 'scaled_markdown.core.render.node_width'
local shared_text_area = require 'scaled_markdown.core.render.shared_text_area'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'
local visible_line = require 'scaled_markdown.core.render.visible_line'

local BEFORE_ICONS_PRIORITY = 1

---@class html_centered_text
local html_centered_text = {}

---@param context_dto RenderContextProps<ModConfigProps>
---@param entries ExtmarkBatchEntryProps[]
---@param start_row integer
---@param end_row integer
function html_centered_text.render(context_dto, entries, start_row, end_row)
  local buf = context_dto.buf
  local rows = html_alignment.list_text_rows(buf, start_row, end_row)
  if #rows == 0 then return end
  local width =
    node_width.resolve(shared_text_area.resolve(context_dto).width, {})
  for _, row in ipairs(rows) do
    local visible = visible_line.read(context_dto.line_at(row), row, entries)
    if
      visible
      and html_alignment.is_centered(
        buf,
        row,
        visible.start_col,
        visible.end_col
      )
    then
      local total_width = utf8_text.display_width(visible.text)
      local content_width =
        utf8_text.display_width((visible.text:gsub('^%s+', '')))
      local padding = node_width.center(width, content_width)
        - (total_width - content_width)
      if padding > 0 then
        context_dto.writer.set_extmark(row, 0, {
          virt_text = { virtual_text_chunks.padding(padding) },
          virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.INLINE,
          priority = BEFORE_ICONS_PRIORITY,
        })
      end
    end
  end
end

return html_centered_text
