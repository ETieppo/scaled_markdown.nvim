local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local level_config = require 'scaled_markdown.mods.heading.level_config'
local line_builder = require 'scaled_markdown.mods.heading.line_builder'
local plugin_session = require 'helpers.plugin_session'
local renderer_style = require 'scaled_markdown.mods.heading.renderer_style'
local spec = require 'harness.spec'

local MUTED_GROUP = 'ScaledMarkdownHeadingMuted'
local LINK_GROUP = 'ScaledMarkdownHeadingLink'
local FILL_GROUP_PATTERN = '^ScaledMarkdownGradientFill%d+$'
local FOREGROUND_GROUP_PATTERN = '^ScaledMarkdownGradient%d+$'
local CUSTOM_GROUP_PATTERN = '^ScaledMarkdownGradient_ff0000_0000ff_'
local HEADING_TEXT = 'Title'
local PILL_LEVEL = 1
local ACCENT_LEVEL = 5
local MUTED_LEVEL = 6
---@type any
local UNKNOWN_LINE_STYLE = 'unknown'

---@param level integer
---@return HeadingProps
local function build_heading(level)
  return { level = level, text = HEADING_TEXT, row = 0, start_col = 0 }
end

---@param level integer
---@return HeadProps
local function plain_props(level)
  local mod_config = plugin_session.mod_config 'heading' --[[@as HeadingConfigProps]]
  return vim.deepcopy(
    renderer_style.plain(level_config.resolve(mod_config, level))
  )
end

---@param props HeadProps
---@return string
local function build_label(props)
  return props.icon .. props.icon_gap .. HEADING_TEXT
end

spec.describe('line_builder', function()
  spec.before_each(function() plugin_session.start() end)

  spec.it('renders pill levels with caps and a filled body', function()
    local props = plain_props(PILL_LEVEL)
    props.pill_caps = { left = '<', right = '>' }
    local chunks = line_builder.build(build_heading(PILL_LEVEL), props)
    local text = extmark_reader.virt_line_string(chunks)
    expect.equal(
      text,
      '<'
        .. props.pill_padding
        .. build_label(props)
        .. props.pill_padding
        .. '>',
      'caps, padding, icon and text'
    )
    local has_fill = false
    for _, chunk in ipairs(chunks) do
      has_fill = has_fill or chunk[2]:match(FILL_GROUP_PATTERN) ~= nil
    end
    expect.truthy(has_fill, 'filled body')
  end)

  spec.it('drops the leading pill padding without an icon', function()
    local props = plain_props(PILL_LEVEL)
    props.icon = ''
    local text = extmark_reader.virt_line_string(
      line_builder.build(build_heading(PILL_LEVEL), props)
    )
    expect.equal(text, HEADING_TEXT .. props.pill_padding, 'flush start')
  end)

  spec.it('renders accent levels with a foreground gradient', function()
    local props = plain_props(ACCENT_LEVEL)
    local chunks = line_builder.build(build_heading(ACCENT_LEVEL), props)
    for _, chunk in ipairs(chunks) do
      expect.matches(chunk[2], FOREGROUND_GROUP_PATTERN, 'foreground gradient')
    end
    expect.equal(
      extmark_reader.virt_line_string(chunks),
      build_label(props),
      'icon and text'
    )
  end)

  spec.it('renders muted levels with the muted group', function()
    local props = plain_props(MUTED_LEVEL)
    expect.deep_equal(
      line_builder.build(build_heading(MUTED_LEVEL), props),
      { { build_label(props), MUTED_GROUP } },
      'muted'
    )
  end)

  spec.it('falls back to muted for unknown line styles', function()
    local props = plain_props(PILL_LEVEL)
    props.style = UNKNOWN_LINE_STYLE
    local chunks = line_builder.build(build_heading(PILL_LEVEL), props)
    expect.equal(chunks[1][2], MUTED_GROUP, 'muted fallback')
  end)

  spec.it('omits the icon when the level has none', function()
    local props = plain_props(MUTED_LEVEL)
    props.icon = nil
    local chunks = line_builder.build(build_heading(MUTED_LEVEL), props)
    expect.equal(chunks[1][1], HEADING_TEXT, 'text only')
  end)

  spec.it('uses the configured icon gap', function()
    local props = plain_props(ACCENT_LEVEL)
    props.icon_gap = ' | '
    expect.equal(
      extmark_reader.virt_line_string(
        line_builder.build(build_heading(ACCENT_LEVEL), props)
      ),
      props.icon .. ' | ' .. HEADING_TEXT,
      'gap'
    )
  end)

  spec.it('colors the line with the level colors', function()
    local props = plain_props(ACCENT_LEVEL)
    props.fg = { '#ff0000', '#0000ff' }
    for _, chunk in
      ipairs(line_builder.build(build_heading(ACCENT_LEVEL), props))
    do
      expect.matches(chunk[2], CUSTOM_GROUP_PATTERN, 'custom palette')
    end
  end)

  spec.it('writes pill text in the configured fill foreground', function()
    local props = plain_props(PILL_LEVEL)
    props.fill_foreground = '#123456'
    local chunks = line_builder.build(build_heading(PILL_LEVEL), props)
    local fill_chunk = chunks[#chunks]
    expect.equal(
      vim.api.nvim_get_hl(0, { name = fill_chunk[2] }).fg,
      tonumber('123456', 16),
      'fill foreground'
    )
  end)

  spec.it('draws link text in the link color', function()
    local heading = build_heading(ACCENT_LEVEL)
    heading.text = 'See docs'
    heading.link_mask = '00001111'
    local props = plain_props(ACCENT_LEVEL)
    props.icon = ''
    local chunks = line_builder.build(heading, props)
    expect.deep_equal(chunks[#chunks], { 'docs', LINK_GROUP }, 'accent link')
    expect.matches(chunks[1][2], FOREGROUND_GROUP_PATTERN, 'gradient text')
    local muted_props = plain_props(MUTED_LEVEL)
    muted_props.icon = ''
    expect.deep_equal(
      line_builder.build(heading, muted_props),
      { { 'See ', MUTED_GROUP }, { 'docs', LINK_GROUP } },
      'muted link'
    )
  end)

  spec.it('keeps the pill colors over link text', function()
    local heading = build_heading(PILL_LEVEL)
    heading.link_mask = '11111'
    for _, chunk in ipairs(line_builder.build(heading, plain_props(PILL_LEVEL))) do
      expect.not_equal(chunk[2], LINK_GROUP, 'no link group')
    end
  end)

  spec.it('colors muted levels with the first level color', function()
    local props = plain_props(MUTED_LEVEL)
    props.fg = { '#00ff00', '#0000ff' }
    local group = line_builder.build(build_heading(MUTED_LEVEL), props)[1][2]
    expect.equal(
      vim.api.nvim_get_hl(0, { name = group }).fg,
      tonumber('00ff00', 16),
      'first color'
    )
  end)
end)
