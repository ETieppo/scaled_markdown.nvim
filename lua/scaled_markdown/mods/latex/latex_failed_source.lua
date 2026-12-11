local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local latex_highlight = require 'scaled_markdown.mods.latex.highlight'

---@class latex_failed_source
local latex_failed_source = {}

---@param latex_block_dto LatexBlockProps
---@param writer ExtmarkWriterProps
function latex_failed_source.render(latex_block_dto, writer)
  for _, row_slice in ipairs(latex_block_dto.row_slices) do
    if row_slice.end_col > row_slice.start_col then
      highlighted_range.apply(
        writer,
        row_slice.row,
        row_slice.start_col,
        row_slice.row,
        row_slice.end_col,
        latex_highlight.GROUPS.ERROR
      )
    end
  end
end

return latex_failed_source
