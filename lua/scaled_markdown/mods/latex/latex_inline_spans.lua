local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local LATEX_QUERY = require 'scaled_markdown.mods.latex.query'
local latex_block_dto_builder =
  require 'scaled_markdown.mods.latex.latex_block_dto_builder'
local latex_converter = require 'scaled_markdown.mods.latex.latex_converter'
local latex_inline_picture =
  require 'scaled_markdown.mods.latex.latex_inline_picture'
local latex_text_chunks = require 'scaled_markdown.mods.latex.latex_text_chunks'

local DELIMITER = '$'

---@class latex_inline_spans
local latex_inline_spans = {}

---@param latex_block_dto LatexBlockProps
---@param context_dto RenderContextProps<LatexConfigProps>
---@return InlineSpanProps
local function build_span(latex_block_dto, context_dto)
  local mod_config = context_dto.mod_config
  local slice = latex_block_dto.row_slices[1]
  local text =
    latex_converter.convert(latex_block_dto.source, mod_config.command_symbols)
  return {
    start_index = slice.start_col + 1,
    end_index = slice.end_col,
    text = text,
    chunks = latex_text_chunks.build(0, text, mod_config),
    request_picture = function(options)
      return latex_inline_picture.request(
        context_dto.buf,
        latex_block_dto.source,
        mod_config,
        options
      )
    end,
  }
end

---@param text string
---@param mod_context_dto RenderContextProps<ModConfigProps>
---@return InlineSpanProps[]
function latex_inline_spans.read(text, mod_context_dto)
  if not text:find(DELIMITER, 1, true) then return {} end
  ---@type RenderContextProps<LatexConfigProps>
  local context_dto = mod_context_dto
  local language = LANGUAGE_ENUM.MARKDOWN_INLINE
  local tree = vim.treesitter.get_string_parser(text, language):parse()[1]
  local query = vim.treesitter.query.parse(language, LATEX_QUERY)
  ---@type InlineSpanProps[]
  local spans = {}
  for _, node in query:iter_captures(tree:root(), text) do
    local start_row, start_col, end_row, end_col = node:range()
    local latex_block_dto = latex_block_dto_builder.build({
      name = LATEX_QUERY,
      text = vim.treesitter.get_node_text(node, text),
      node = node,
      start_row = start_row,
      start_col = start_col,
      end_row = end_row,
      end_col = end_col,
    }, function() return text end)
    if latex_block_dto and #latex_block_dto.row_slices == 1 then
      spans[#spans + 1] = build_span(latex_block_dto, context_dto)
    end
  end
  return spans
end

return latex_inline_spans
