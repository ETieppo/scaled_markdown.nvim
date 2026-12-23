local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local BODY_GROUP = 'ScaledMarkdownTableBodyCell'
local HEADER_GROUP = 'ScaledMarkdownTableHeaderCell'
local STRONG_GROUP = 'ScaledMarkdownTextStrongEmphasis'
local EMPHASIS_GROUP = 'ScaledMarkdownTextEmphasis'
local STRIKETHROUGH_GROUP = 'ScaledMarkdownTextStrikethrough'
local LINK_GROUP = 'ScaledMarkdownLinkText'
---@type string[]
local MOD_NAMES = { 'table', 'text', 'link', 'inline_code' }
---@type string[]
local LINES = {
  '| **Inside** | Stack | Notes |',
  '| --- | --- | --- |',
  '| **bold** | *italic* and ~~struck~~ | [a link](https://example.com) |',
  '| **[bold link](https://example.com)** | `code` | plain |',
  '',
  'end',
}

---@param buf integer
---@param row integer
---@return [string, string|string[]][]
local function row_chunks(buf, row)
  return extmark_reader.find(buf, extmark_predicates.overlay_on_row(row)).details.virt_text
end

---@param buf integer
---@param row integer
---@param text string
---@return string|string[]|nil
local function highlight_of(buf, row, text)
  for _, chunk in ipairs(row_chunks(buf, row)) do
    if chunk[1] == text then return chunk[2] end
  end
  return nil
end

---@param buf integer
---@param row integer
---@return string
local function row_text(buf, row)
  return vim.trim(
    extmark_reader.virt_text_string { virt_text = row_chunks(buf, row) }
  )
end

---@param config_by_mod_name? table<string, table<string, any>>
---@return integer
local function render(config_by_mod_name)
  plugin_session.start_with_mods(MOD_NAMES, config_by_mod_name)
  return plugin_session.render_lines(LINES)
end

spec.describe('inline styles in a table', function()
  spec.it('sizes the columns to the text without markup', function()
    local buf = render()
    expect.equal(
      row_text(buf, 2),
      '│ bold      │ italic and struck │ a link │',
      'first row'
    )
    expect.matches(row_text(buf, 3), '^│ bold link │', 'second row')
    expect.matches(row_text(buf, 3), 'code.*│ plain  │$', 'code')
  end)

  spec.it('styles the text over the group of its cell', function()
    local buf = render()
    expect.deep_equal(
      highlight_of(buf, 0, 'Inside'),
      { HEADER_GROUP, STRONG_GROUP },
      'header'
    )
    expect.deep_equal(
      highlight_of(buf, 2, 'bold'),
      { BODY_GROUP, STRONG_GROUP },
      'bold'
    )
    expect.deep_equal(
      highlight_of(buf, 2, 'italic'),
      { BODY_GROUP, EMPHASIS_GROUP },
      'italic'
    )
    expect.deep_equal(
      highlight_of(buf, 2, 'struck'),
      { BODY_GROUP, STRIKETHROUGH_GROUP },
      'struck'
    )
    expect.deep_equal(
      highlight_of(buf, 2, 'a link'),
      { BODY_GROUP, LINK_GROUP },
      'link'
    )
    expect.deep_equal(
      highlight_of(buf, 3, 'bold link'),
      { BODY_GROUP, STRONG_GROUP, LINK_GROUP },
      'bold link'
    )
  end)

  spec.it('gives a link in a cell the color of the link mod', function()
    local buf = render { link = { fg = '#112233' } }
    local highlight = highlight_of(buf, 2, 'a link')
    ---@cast highlight string[]
    expect.equal(
      vim.api.nvim_get_hl(0, { name = highlight[2] }).fg,
      0x112233,
      'color'
    )
  end)

  spec.it('adds no style of a mod that is turned off', function()
    local buf = render { text = { enabled = false } }
    expect.deep_equal(
      highlight_of(buf, 3, 'bold link'),
      { BODY_GROUP, LINK_GROUP },
      'link only'
    )
  end)

  spec.it('keeps the styles under a row stripe', function()
    local buf = render { table = { row_stripes = { enabled = true } } }
    local highlight = highlight_of(buf, 3, 'bold link')
    ---@cast highlight string[]
    expect.deep_equal(
      vim.list_slice(highlight, 1, 3),
      { BODY_GROUP, STRONG_GROUP, LINK_GROUP },
      'styles'
    )
    expect.equal(#highlight, 4, 'stripe on top')
  end)
end)
