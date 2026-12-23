local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local TEXT_QUERY = require 'scaled_markdown.mods.text.query'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local text_highlight = require 'scaled_markdown.mods.text.highlight'

local DELIMITER_PATTERN = '[*_~]'

---@class text_inline_styles
local text_inline_styles = {}

---@param text string
---@param mod_context_dto RenderContextDto<ModConfigProps>
---@return InlineStyleProps[]
function text_inline_styles.read(text, mod_context_dto)
  ---@type InlineStyleProps[]
  local styles = {}
  if not text:find(DELIMITER_PATTERN) then return styles end
  ---@type TextContextDto
  local context_dto = mod_context_dto
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN_INLINE, TEXT_QUERY)
  for id, node in query:iter_captures(markdown_tree.inline_root(text), text) do
    local highlight =
      text_highlight.capture_group(query.captures[id], context_dto.mod_config)
    if highlight then
      local _, start_col, _, end_col = node:range()
      styles[#styles + 1] = {
        start_index = start_col + 1,
        end_index = end_col,
        highlight = highlight,
      }
    end
  end
  return styles
end

return text_inline_styles
