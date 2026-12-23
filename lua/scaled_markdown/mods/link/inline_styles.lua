local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local LINK_QUERY = require 'scaled_markdown.mods.link.query'
local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local link_highlight = require 'scaled_markdown.mods.link.highlight'
local link_label = require 'scaled_markdown.mods.link.link_label'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'

local LINK_PATTERN = '[%[<]'

---@class link_inline_styles
local link_inline_styles = {}

---@param text string
---@param mod_context_dto RenderContextDto<ModConfigProps>
---@return InlineStyleProps[]
function link_inline_styles.read(text, mod_context_dto)
  ---@type InlineStyleProps[]
  local styles = {}
  if not text:find(LINK_PATTERN) then return styles end
  ---@type LinkContextDto
  local context_dto = mod_context_dto
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN_INLINE, LINK_QUERY)
  for id, node in query:iter_captures(markdown_tree.inline_root(text), text) do
    local label =
      link_label.find(query.captures[id], node, context_dto.mod_config)
    if label then
      styles[#styles + 1] = {
        start_index = label.range.start_col + 1,
        end_index = label.range.end_col,
        highlight = highlight_override.group(
          link_highlight.GROUPS.TEXT,
          label.kind_props
        ),
      }
    end
  end
  return styles
end

return link_inline_styles
