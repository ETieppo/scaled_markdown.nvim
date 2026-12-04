local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local inline_virtual_text =
  require 'scaled_markdown.core.render.inline_virtual_text'
local link_reference_highlight =
  require 'scaled_markdown.mods.link_reference.highlight'

---@type table<string, string>
local HIGHLIGHT_GROUP_BY_NODE_TYPE = {
  link_label = link_reference_highlight.GROUPS.LABEL,
  link_destination = link_reference_highlight.GROUPS.DESTINATION,
  link_title = link_reference_highlight.GROUPS.TITLE,
}

---@alias LinkReferenceContextProps RenderContextProps<LinkReferenceConfigProps>

---@class link_reference_render
local link_reference_render = {}

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function link_reference_render.render(capture_dto, mod_context_dto)
  ---@type LinkReferenceContextProps
  local context_dto = mod_context_dto
  local writer = context_dto.writer
  inline_virtual_text.add(
    writer,
    capture_dto.start_row,
    capture_dto.start_col,
    context_dto.mod_config.icon,
    highlight_override.group(
      link_reference_highlight.GROUPS.ICON,
      context_dto.mod_config
    )
  )
  for child in capture_dto.node:iter_children() do
    local highlight_group = HIGHLIGHT_GROUP_BY_NODE_TYPE[child:type()]
    if highlight_group then
      local start_row, start_col, end_row, end_col = child:range()
      highlighted_range.apply(
        writer,
        start_row,
        start_col,
        end_row,
        end_col,
        highlight_override.group(highlight_group, context_dto.mod_config)
      )
    end
  end
end

return link_reference_render
