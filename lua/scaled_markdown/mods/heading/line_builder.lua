local GRADIENT_VARIANT_ENUM =
  require 'scaled_markdown.core.enums.gradient_variant_enum'
local HEADING_LINE_STYLE_ENUM =
  require 'scaled_markdown.mods.heading.line_style_enum'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local heading_highlight = require 'scaled_markdown.mods.heading.highlight'
local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local renderer_style = require 'scaled_markdown.mods.heading.renderer_style'

---@type table<HeadingLineStyleEnum, string>
local BUILDER_NAME_BY_LINE_STYLE = {
  [HEADING_LINE_STYLE_ENUM.PILL] = 'build_pill',
  [HEADING_LINE_STYLE_ENUM.ACCENT] = 'build_accent',
  [HEADING_LINE_STYLE_ENUM.MUTED] = 'build_muted',
}

---@alias LineStyleBuilderProps fun(label: string, plain_props: HeadProps): [string, string][]

---@class heading_line_builder
local line_builder = {}

---@param label string
---@param plain_props HeadProps
---@return [string, string][]
local function build_pill(label, plain_props)
  local pill_caps = plain_props.pill_caps or { left = '', right = '' }
  local padding = plain_props.pill_padding or ''
  local leading_padding = renderer_style.icon(plain_props) and padding or ''
  return gradient_chunks.from_segments({
    { text = pill_caps.left },
    {
      text = leading_padding .. label .. padding,
      variant = GRADIENT_VARIANT_ENUM.FILL,
    },
    { text = pill_caps.right },
  }, nil, plain_props)
end

---@param label string
---@param plain_props HeadProps
---@return [string, string][]
local function build_accent(label, plain_props)
  return gradient_chunks.from_text(label, nil, plain_props)
end

---@param label string
---@param plain_props HeadProps
---@return [string, string][]
local function build_muted(label, plain_props)
  return {
    {
      label,
      highlight_override.group(heading_highlight.GROUPS.MUTED, plain_props),
    },
  }
end

---@type table<string, LineStyleBuilderProps>
local line_style_builders = {
  build_pill = build_pill,
  build_accent = build_accent,
  build_muted = build_muted,
}

---@param heading_dto HeadingProps
---@param plain_props HeadProps
---@return string
local function build_label(heading_dto, plain_props)
  local icon = renderer_style.icon(plain_props)
  if not icon then return heading_dto.text end
  return icon .. (plain_props.icon_gap or '') .. heading_dto.text
end

---@param heading_dto HeadingProps
---@param plain_props HeadProps
---@return [string, string][]
function line_builder.build(heading_dto, plain_props)
  local builder_name = BUILDER_NAME_BY_LINE_STYLE[plain_props.style]
    or BUILDER_NAME_BY_LINE_STYLE[HEADING_LINE_STYLE_ENUM.MUTED]
  return line_style_builders[builder_name](
    build_label(heading_dto, plain_props),
    plain_props
  )
end

return line_builder
