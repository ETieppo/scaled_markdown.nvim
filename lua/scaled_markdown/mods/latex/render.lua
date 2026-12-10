local GENERATED_BLOCK_OUTCOME_ENUM =
  require 'scaled_markdown.core.enums.generated_block_outcome_enum'
local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local latex_block_dto_builder =
  require 'scaled_markdown.mods.latex.latex_block_dto_builder'
local latex_converter = require 'scaled_markdown.mods.latex.latex_converter'
local latex_failed_source =
  require 'scaled_markdown.mods.latex.latex_failed_source'
local latex_inline_picture =
  require 'scaled_markdown.mods.latex.latex_inline_picture'
local latex_picture = require 'scaled_markdown.mods.latex.latex_picture'
local latex_text_chunks = require 'scaled_markdown.mods.latex.latex_text_chunks'
local node_width = require 'scaled_markdown.core.render.node_width'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

local TRAILING_WHITESPACE_PATTERN = '%s+$'

---@alias LatexContextProps RenderContextProps<LatexConfigProps>

---@class latex_render
local latex_render = {}

---@param latex_block_dto LatexBlockProps
---@param writer ExtmarkWriterProps
---@return boolean
local function is_any_row_revealed(latex_block_dto, writer)
  for _, row_slice in ipairs(latex_block_dto.row_slices) do
    if writer.is_revealed(row_slice.row) then return true end
  end
  return false
end

---@param latex_block_dto LatexBlockProps
---@param writer ExtmarkWriterProps
local function conceal_source_rows(latex_block_dto, writer)
  for _, row_slice in ipairs(latex_block_dto.row_slices) do
    if row_slice.end_col > row_slice.start_col then
      concealed_range.hide(
        writer,
        row_slice.row,
        row_slice.start_col,
        row_slice.row,
        row_slice.end_col
      )
    end
  end
end

---@param row integer
---@param col integer
---@param chunks [string, string][]
---@param writer ExtmarkWriterProps
local function write_inline_chunks(row, col, chunks, writer)
  writer.set_extmark(row, col, {
    virt_text = chunks,
    virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.INLINE,
  })
end

---@param latex_block_dto LatexBlockProps
---@param context_dto LatexContextProps
local function render_linear(latex_block_dto, context_dto)
  local writer = context_dto.writer
  if
    is_any_row_revealed(latex_block_dto, writer)
    or is_any_row_revealed(latex_block_dto, writer.until_edited or writer)
  then
    return
  end
  if latex_inline_picture.render(latex_block_dto, context_dto) then return end
  conceal_source_rows(latex_block_dto, context_dto.writer)
  write_inline_chunks(
    latex_block_dto.anchor_row,
    latex_block_dto.anchor_col,
    latex_text_chunks.build(
      0,
      latex_converter.convert(
        latex_block_dto.source,
        context_dto.mod_config.command_symbols
      ),
      context_dto.mod_config
    ),
    context_dto.writer
  )
end

---@param latex_block_dto LatexBlockProps
---@return integer
local function find_anchor_slice_index(latex_block_dto)
  for slice_index, row_slice in ipairs(latex_block_dto.row_slices) do
    if row_slice.row == latex_block_dto.anchor_row then return slice_index end
  end
  return 1
end

---@param latex_block_dto LatexBlockProps
---@param box_width integer
---@param context_dto LatexContextProps
---@return integer
local function resolve_left_width(latex_block_dto, box_width, context_dto)
  local left_width = node_width.measure_prefix_width(
    context_dto.line_at(latex_block_dto.anchor_row),
    latex_block_dto.anchor_col
  )
  if
    not latex_block_dto.is_display
    or not context_dto.mod_config.center_display_math
  then
    return left_width
  end
  return math.max(
    left_width,
    node_width.center(
      node_width.resolve(context_dto.text_area_width, context_dto.mod_config),
      box_width
    )
  )
end

---@param row_slice LatexRowSliceProps
---@param left_width integer
---@param text string
---@param context_dto LatexContextProps
---@return [string, string][]
local function build_slice_chunks(row_slice, left_width, text, context_dto)
  local prefix_width = node_width.measure_prefix_width(
    context_dto.line_at(row_slice.row),
    row_slice.start_col
  )
  return latex_text_chunks.build(
    math.max(0, left_width - prefix_width),
    text,
    context_dto.mod_config
  )
end

---@param reference_slice LatexRowSliceProps
---@param left_width integer
---@param text string
---@param context_dto LatexContextProps
---@return [string, string][]
local function build_overflow_chunks(
  reference_slice,
  left_width,
  text,
  context_dto
)
  return vim.list_extend(
    context_dto.decorate_line_prefix(
      reference_slice.row,
      reference_slice.start_col
    ),
    build_slice_chunks(reference_slice, left_width, text, context_dto)
  )
end

---@param row integer
---@param virtual_lines [string, string][][]
---@param is_above boolean
---@param writer ExtmarkWriterProps
local function write_virtual_lines(row, virtual_lines, is_above, writer)
  if #virtual_lines == 0 then return end
  writer.set_extmark(row, 0, {
    virt_lines = virtual_lines,
    virt_lines_above = is_above,
  })
end

---@param latex_block_dto LatexBlockProps
---@param context_dto LatexContextProps
local function render_display_box(latex_block_dto, context_dto)
  local writer = context_dto.writer
  local row_slices = latex_block_dto.row_slices
  local box = latex_converter.layout(
    latex_block_dto.source,
    context_dto.mod_config.command_symbols
  )
  local first_line_slice_index = find_anchor_slice_index(latex_block_dto)
    - (box.baseline - 1)
  local lines_above_count = math.max(0, 1 - first_line_slice_index)
  local lines_below_count =
    math.max(0, first_line_slice_index + #box.lines - 1 - #row_slices)
  local first_row = row_slices[1].row
  local last_row = row_slices[#row_slices].row
  if is_any_row_revealed(latex_block_dto, writer) then
    write_virtual_lines(
      first_row,
      virtual_text_chunks.repeat_line(
        virtual_text_chunks.BLANK_LINE,
        lines_above_count
      ),
      true,
      writer
    )
    write_virtual_lines(
      last_row,
      virtual_text_chunks.repeat_line(
        virtual_text_chunks.BLANK_LINE,
        lines_below_count
      ),
      false,
      writer
    )
    return
  end
  conceal_source_rows(latex_block_dto, writer)
  local left_width = resolve_left_width(latex_block_dto, box.width, context_dto)
  ---@type [string, string][][]
  local lines_above = {}
  ---@type [string, string][][]
  local lines_below = {}
  for line_index, line in ipairs(box.lines) do
    local trimmed_line = line:gsub(TRAILING_WHITESPACE_PATTERN, '')
    local slice_index = first_line_slice_index + line_index - 1
    local row_slice = row_slices[slice_index]
    if row_slice then
      write_inline_chunks(
        row_slice.row,
        row_slice.start_col,
        build_slice_chunks(row_slice, left_width, trimmed_line, context_dto),
        writer
      )
    else
      local is_above = slice_index < 1
      local reference_slice = is_above and row_slices[1]
        or row_slices[#row_slices]
      local overflow_lines = is_above and lines_above or lines_below
      overflow_lines[#overflow_lines + 1] = build_overflow_chunks(
        reference_slice,
        left_width,
        trimmed_line,
        context_dto
      )
    end
  end
  write_virtual_lines(first_row, lines_above, true, writer)
  write_virtual_lines(last_row, lines_below, false, writer)
end

---@param latex_block_dto LatexBlockProps
---@param context_dto LatexContextProps
---@param outcome GeneratedBlockOutcomeEnum?
function latex_render.render_without_picture(
  latex_block_dto,
  context_dto,
  outcome
)
  if outcome == GENERATED_BLOCK_OUTCOME_ENUM.FAILED then
    latex_failed_source.render(latex_block_dto, context_dto.writer)
  else
    render_display_box(latex_block_dto, context_dto)
  end
end

---@param latex_block_dto LatexBlockProps
---@param context_dto LatexContextProps
local function render_block(latex_block_dto, context_dto)
  local outcome = latex_picture.render(latex_block_dto, context_dto)
  if outcome ~= GENERATED_BLOCK_OUTCOME_ENUM.DRAWN then
    latex_render.render_without_picture(latex_block_dto, context_dto, outcome)
  end
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function latex_render.render(capture_dto, mod_context_dto)
  ---@type LatexContextProps
  local context_dto = mod_context_dto
  local latex_block_dto =
    latex_block_dto_builder.build(capture_dto, context_dto.line_at)
  if not latex_block_dto then return end
  if latex_block_dto.is_standalone then
    render_block(latex_block_dto, context_dto)
  else
    render_linear(latex_block_dto, context_dto)
  end
end

return latex_render
