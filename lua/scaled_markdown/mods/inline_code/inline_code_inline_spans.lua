local INLINE_CODE_CAPTURE_ENUM =
  require 'scaled_markdown.mods.inline_code.inline_code_capture_enum'
local INLINE_CODE_QUERY = require 'scaled_markdown.mods.inline_code.query'
local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local inline_code_chunks =
  require 'scaled_markdown.mods.inline_code.inline_code_chunks'
local inline_code_content =
  require 'scaled_markdown.mods.inline_code.inline_code_content'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local node_range = require 'scaled_markdown.core.parser.node_range'

local DELIMITER = '`'

---@class inline_code_inline_spans
local inline_code_inline_spans = {}

---@param text string
---@param code_span_range TextRangeProps
---@param mod_config InlineCodeConfigProps
---@return InlineSpanProps
local function build_span(text, code_span_range, mod_config)
  local content_range = inline_code_content.range(
    code_span_range,
    function() return text end
  )
  local content = text:sub(content_range.start_col + 1, content_range.end_col)
  return {
    start_index = code_span_range.start_col + 1,
    end_index = code_span_range.end_col,
    text = content,
    chunks = inline_code_chunks.build(content, mod_config),
  }
end

---@param text string
---@param mod_context_dto RenderContextProps<ModConfigProps>
---@return InlineSpanProps[]
function inline_code_inline_spans.read(text, mod_context_dto)
  if not text:find(DELIMITER, 1, true) then return {} end
  ---@type RenderContextProps<InlineCodeConfigProps>
  local context_dto = mod_context_dto
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN_INLINE, INLINE_CODE_QUERY)
  ---@type InlineSpanProps[]
  local spans = {}
  for id, node in query:iter_captures(markdown_tree.inline_root(text), text) do
    if query.captures[id] == INLINE_CODE_CAPTURE_ENUM.CODE_SPAN then
      spans[#spans + 1] =
        build_span(text, node_range.of(node), context_dto.mod_config)
    end
  end
  return spans
end

return inline_code_inline_spans
