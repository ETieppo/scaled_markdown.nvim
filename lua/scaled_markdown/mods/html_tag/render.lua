local html_element_renderer =
  require 'scaled_markdown.core.html.html_element_renderer'
local html_tag_parser = require 'scaled_markdown.core.html.html_tag_parser'

local HTML_TAG_NODE_TYPE = 'html_tag'

---@alias HtmlTagContextProps RenderContextProps<HtmlTagConfigProps>

---@class html_tag_render
local html_tag_render = {}

---@param node TSNode
---@param buf integer
---@param tags HtmlTagProps[]
local function collect_tags(node, buf, tags)
  for child in node:iter_children() do
    if child:type() == HTML_TAG_NODE_TYPE then
      local start_row, start_col, end_row, end_col = child:range()
      tags[#tags + 1] = html_tag_parser.parse(
        vim.treesitter.get_node_text(child, buf),
        start_row,
        start_col,
        end_row,
        end_col
      )
    elseif child:named_child_count() > 0 then
      collect_tags(child, buf, tags)
    end
  end
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function html_tag_render.render(capture_dto, mod_context_dto)
  ---@type HtmlTagContextProps
  local context_dto = mod_context_dto
  ---@type HtmlTagProps[]
  local tags = {}
  collect_tags(capture_dto.node, context_dto.buf, tags)
  if #tags == 0 then return end
  html_element_renderer.render(tags, context_dto)
end

return html_tag_render
