local GRADIENT_VARIANT_ENUM =
  require 'scaled_markdown.core.enums.gradient_variant_enum'
local HEADING_LINE_STYLE_ENUM =
  require 'scaled_markdown.mods.heading.line_style_enum'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local heading_highlight = require 'scaled_markdown.mods.heading.highlight'
local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local link_mask = require 'scaled_markdown.core.text.link_mask'
local renderer_style = require 'scaled_markdown.mods.heading.renderer_style'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

---@type table<HeadingLineStyleEnum, string>
local BUILDER_NAME_BY_LINE_STYLE = {
  [HEADING_LINE_STYLE_ENUM.PILL] = 'build_pill',
  [HEADING_LINE_STYLE_ENUM.ACCENT] = 'build_accent',
  [HEADING_LINE_STYLE_ENUM.MUTED] = 'build_muted',
}

---@alias LineStyleBuilderProps fun(label_runs: LinkRunProps[], plain_props: HeadProps): [string, string][]

---@class heading_line_builder
local line_builder = {}

---@param label_runs LinkRunProps[]
---@return string
local function join_runs(label_runs)
  ---@type string[]
  local texts = {}
  for index, run in ipairs(label_runs) do
    texts[index] = run.text
  end
  return table.concat(texts)
end

---@param label_runs LinkRunProps[]
---@param plain_props HeadProps
---@return [string, string][]
local function build_pill(label_runs, plain_props)
  local pill_caps = plain_props.pill_caps or { left = '', right = '' }
  local padding = plain_props.pill_padding or ''
  local leading_padding = renderer_style.icon(plain_props) and padding or ''
  return gradient_chunks.from_segments({
    { text = pill_caps.left },
    {
      text = leading_padding .. join_runs(label_runs) .. padding,
      variant = GRADIENT_VARIANT_ENUM.FILL,
    },
    { text = pill_caps.right },
  }, nil, plain_props)
end

---@param label_runs LinkRunProps[]
---@param plain_props HeadProps
---@return [string, string][]
local function build_accent(label_runs, plain_props)
  ---@type GradientSegmentProps[]
  local segments = {}
  for index, run in ipairs(label_runs) do
    segments[index] = {
      text = run.text,
      highlight = run.is_link and heading_highlight.GROUPS.LINK or nil,
    }
  end
  return gradient_chunks.from_segments(segments, nil, plain_props)
end

---@param label_runs LinkRunProps[]
---@param plain_props HeadProps
---@return [string, string][]
local function build_muted(label_runs, plain_props)
  local muted_group =
    highlight_override.group(heading_highlight.GROUPS.MUTED, plain_props)
  ---@type [string, string][]
  local chunks = {}
  for _, run in ipairs(label_runs) do
    virtual_text_chunks.append(
      chunks,
      run.text,
      run.is_link and heading_highlight.GROUPS.LINK or muted_group
    )
  end
  return chunks
end

---@type table<string, LineStyleBuilderProps>
local line_style_builders = {
  build_pill = build_pill,
  build_accent = build_accent,
  build_muted = build_muted,
}

---@param heading_dto HeadingProps
---@param plain_props HeadProps
---@return LinkRunProps[]
local function build_label_runs(heading_dto, plain_props)
  ---@type LinkRunProps[]
  local label_runs = {}
  local icon = renderer_style.icon(plain_props)
  if icon then
    label_runs[1] = {
      text = icon .. (plain_props.icon_gap or ''),
      is_link = false,
    }
  end
  if heading_dto.link_mask then
    return vim.list_extend(
      label_runs,
      link_mask.runs(heading_dto.text, heading_dto.link_mask)
    )
  end
  label_runs[#label_runs + 1] = { text = heading_dto.text, is_link = false }
  return label_runs
end

---@param heading_dto HeadingProps
---@param plain_props HeadProps
---@return [string, string][]
function line_builder.build(heading_dto, plain_props)
  local builder_name = BUILDER_NAME_BY_LINE_STYLE[plain_props.style]
    or BUILDER_NAME_BY_LINE_STYLE[HEADING_LINE_STYLE_ENUM.MUTED]
  return line_style_builders[builder_name](
    build_label_runs(heading_dto, plain_props),
    plain_props
  )
end

return line_builder
