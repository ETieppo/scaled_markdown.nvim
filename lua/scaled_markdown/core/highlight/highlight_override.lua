local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local highlight_group_name =
  require 'scaled_markdown.core.highlight.highlight_group_name'

local FOREGROUND_NAME_MARKER = 'fg'
local BACKGROUND_NAME_MARKER = 'bg'
local UNSET_NAME_MARKER = 'none'

---@class HighlightOverrideProps
---@field base_group string
---@field fg? string
---@field bg? string

---@class highlight_override
local highlight_override = {}

---@type table<string, HighlightOverrideProps>
local overrides_by_group = {}

---@param colors? string|string[]
---@return string?
local function first_color(colors)
  return colors and gradient_palette.colors(colors)[1] or nil
end

---@param group_name string
---@param override HighlightOverrideProps
local function define_override(group_name, override)
  local highlight =
    vim.api.nvim_get_hl(0, { name = override.base_group, link = false }) --[[@as vim.api.keyset.highlight]]
  highlight.fg = override.fg or highlight.fg
  highlight.bg = override.bg or highlight.bg
  vim.api.nvim_set_hl(0, group_name, highlight)
end

---@param base_group string
---@param color_props? ColorProps
---@return string
function highlight_override.group(base_group, color_props)
  local fg = first_color((color_props or {}).fg)
  local bg = first_color((color_props or {}).bg)
  if not fg and not bg then return base_group end
  local group_name = highlight_group_name.for_colors(base_group, {
    FOREGROUND_NAME_MARKER,
    fg or UNSET_NAME_MARKER,
    BACKGROUND_NAME_MARKER,
    bg or UNSET_NAME_MARKER,
  })
  if not overrides_by_group[group_name] then
    overrides_by_group[group_name] =
      { base_group = base_group, fg = fg, bg = bg }
    define_override(group_name, overrides_by_group[group_name])
  end
  return group_name
end

function highlight_override.redefine_all()
  for group_name, override in pairs(overrides_by_group) do
    define_override(group_name, override)
  end
end

return highlight_override
