local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local highlight_group_name =
  require 'scaled_markdown.core.highlight.highlight_group_name'

local MUTED_SOURCE_HIGHLIGHT = 'Comment'

---@class HeadingHighlightGroupsProps
---@field MUTED string

---@class HeadingHighlightProps
---@field GROUPS HeadingHighlightGroupsProps
---@field build_definitions fun(): HighlightDefinitionsProps
---@field muted_group fun(colors?: string|string[]): string

---@type HeadingHighlightGroupsProps
local HEADING_HIGHLIGHT_GROUPS = {
  MUTED = 'ScaledMarkdownHeadingMuted',
}

---@type table<string, boolean>
local defined_colored_muted_groups = {}

---@return HighlightDefinitionsProps
local function build_definitions()
  defined_colored_muted_groups = {}
  local muted_source =
    vim.api.nvim_get_hl(0, { name = MUTED_SOURCE_HIGHLIGHT, link = false })
  return {
    [HEADING_HIGHLIGHT_GROUPS.MUTED] = { fg = muted_source.fg, italic = true },
  }
end

---@param colors? string|string[]
---@return string
local function muted_group(colors)
  if not colors then return HEADING_HIGHLIGHT_GROUPS.MUTED end
  local color = gradient_palette.colors(colors)[1]
  local group_name =
    highlight_group_name.for_colors(HEADING_HIGHLIGHT_GROUPS.MUTED, { color })
  if not defined_colored_muted_groups[group_name] then
    vim.api.nvim_set_hl(0, group_name, { fg = color, italic = true })
    defined_colored_muted_groups[group_name] = true
  end
  return group_name
end

---@type HeadingHighlightProps
local HEADING_HIGHLIGHT = {
  GROUPS = HEADING_HIGHLIGHT_GROUPS,
  build_definitions = build_definitions,
  muted_group = muted_group,
}

return HEADING_HIGHLIGHT
