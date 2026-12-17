local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local image_highlight = require 'scaled_markdown.mods.image.highlight'
local image_link = require 'scaled_markdown.core.parser.image_link'
local image_span = require 'scaled_markdown.core.image.image_span'
local inline_plain_text = require 'scaled_markdown.core.text.inline_plain_text'

---@class image_inline_spans
local image_inline_spans = {}

---@param image_node TSNode
---@param text string
---@return string
local function read_label(image_node, text)
  local description_node = image_link.find_description(image_node)
  if not description_node then return '' end
  return inline_plain_text.read(
    vim.treesitter.get_node_text(description_node, text)
  )
end

---@param text string
---@param mod_context_dto RenderContextDto<ModConfigProps>
---@return InlineSpanProps[]
function image_inline_spans.read(text, mod_context_dto)
  ---@type ImageContextDto
  local context_dto = mod_context_dto
  local mod_config = context_dto.mod_config
  return vim.tbl_map(
    ---@param image_node TSNode
    ---@return InlineSpanProps
    function(image_node)
      local _, start_col, _, end_col = image_node:range()
      local src = image_link.read_source(image_node, text)
      local label = read_label(image_node, text)
      return image_span.build(context_dto.buf, {
        start_col = start_col,
        end_col = end_col,
        label = label,
        src = src,
        chunks = {
          {
            mod_config.icon,
            highlight_override.group(image_highlight.GROUPS.ICON, mod_config),
          },
          {
            label ~= '' and label or vim.fs.basename(src or ''),
            highlight_override.group(
              image_highlight.GROUPS.DESCRIPTION,
              mod_config
            ),
          },
        },
      })
    end,
    image_link.find_all(text)
  )
end

return image_inline_spans
