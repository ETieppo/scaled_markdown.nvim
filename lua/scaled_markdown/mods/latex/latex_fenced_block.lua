local GENERATED_BLOCK_OUTCOME_ENUM =
  require 'scaled_markdown.core.enums.generated_block_outcome_enum'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local latex_picture = require 'scaled_markdown.mods.latex.latex_picture'
local latex_render = require 'scaled_markdown.mods.latex.render'

local LANGUAGE = 'math'

---@class latex_fenced_block
local latex_fenced_block = {}

---@param fenced_block_dto FencedBlockProps
---@param context_dto LatexContextProps
---@return LatexBlockProps
local function build_block(fenced_block_dto, context_dto)
  ---@type LatexRowSliceProps[]
  local row_slices = {}
  for row = fenced_block_dto.first_content_row, fenced_block_dto.last_content_row do
    row_slices[#row_slices + 1] = {
      row = row,
      start_col = fenced_block_dto.content_col(row),
      end_col = #context_dto.line_at(row),
    }
  end
  return {
    is_display = true,
    is_standalone = true,
    source = fenced_block_dto.read_text(),
    row_slices = row_slices,
    anchor_row = row_slices[1].row,
    anchor_col = row_slices[1].start_col,
    marker_prefix = fenced_block_dto.prefix,
    block_first_row = fenced_block_dto.first_row,
    block_last_row = fenced_block_dto.last_row,
  }
end

---@param fenced_block_dto FencedBlockProps
---@param writer ExtmarkWriterProps
---@return boolean
local function is_revealed(fenced_block_dto, writer)
  for row = fenced_block_dto.first_row, fenced_block_dto.last_row do
    if writer.is_revealed(row) then return true end
  end
  return false
end

---@param fenced_block_dto FencedBlockProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
---@return boolean
function latex_fenced_block.render(fenced_block_dto, mod_context_dto)
  if (fenced_block_dto.language or ''):lower() ~= LANGUAGE then return false end
  ---@type LatexContextProps
  local context_dto = mod_context_dto
  local writer = context_dto.writer
  local latex_block_dto = build_block(fenced_block_dto, context_dto)
  local outcome = latex_picture.render(latex_block_dto, context_dto)
  if outcome == GENERATED_BLOCK_OUTCOME_ENUM.DRAWN then return true end
  if
    outcome == GENERATED_BLOCK_OUTCOME_ENUM.EDITED
    or is_revealed(fenced_block_dto, writer)
  then
    return false
  end
  latex_render.render_without_picture(latex_block_dto, context_dto, outcome)
  if outcome == GENERATED_BLOCK_OUTCOME_ENUM.FAILED then return true end
  for _, row in ipairs { fenced_block_dto.first_row, fenced_block_dto.last_row } do
    concealed_range.hide_line(writer, row)
  end
  return true
end

return latex_fenced_block
