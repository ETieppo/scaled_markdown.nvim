local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'table'
local UNDERLINE_GROUP = 'ScaledMarkdownTableRowUnderline'
local STRIPE_GROUP = 'ScaledMarkdownTableRowStripe'
local CUSTOM_COLOR = '#336699'
local CUSTOM_COLOR_VALUE = 0x336699
local THEME_BACKGROUND = 0x000000
local THEME_FOREGROUND = 0xffffff
local BLENDED_UNDERLINE_VALUE = 0x4d4d4d
local BLENDED_STRIPE_VALUE = 0x0f0f0f
---@type string[]
local TABLE_LINES = {
  '| Name | Value |',
  '| ---- | ----- |',
  '| a | 1 |',
  '| b | 2 |',
  '| c | 3 |',
  '| d | 4 |',
}
---@type integer[]
local BODY_ROWS = { 2, 3, 4, 5 }

---@type vim.api.keyset.get_hl_info
local saved_normal = {}

---@param buf integer
---@param row integer
---@param highlight_group string
---@return boolean
local function row_has_group(buf, row, highlight_group)
  local overlay =
    extmark_reader.find(buf, extmark_predicates.overlay_on_row(row))
  for _, chunk in ipairs(overlay.details.virt_text) do
    local chunk_highlight = chunk[2]
    if
      chunk_highlight == highlight_group
      or (
        type(chunk_highlight) == 'table'
        and vim.tbl_contains(chunk_highlight, highlight_group)
      )
    then
      return true
    end
  end
  return false
end

---@param mod_config table<string, any>
---@param highlight_group string
---@return boolean[]
local function decorated_body_rows(mod_config, highlight_group)
  local buf = plugin_session.render_only(MOD_NAME, TABLE_LINES, mod_config)
  return vim.tbl_map(
    ---@param row integer
    ---@return boolean
    function(row) return row_has_group(buf, row, highlight_group) end,
    BODY_ROWS
  )
end

---@param group_name string
---@return vim.api.keyset.get_hl_info
local function highlight_of(group_name)
  return vim.api.nvim_get_hl(0, { name = group_name, link = false })
end

spec.describe('table row decoration', function()
  spec.before_each(function()
    saved_normal = vim.api.nvim_get_hl(0, { name = 'Normal' })
    vim.api.nvim_set_hl(0, UNDERLINE_GROUP, {})
    vim.api.nvim_set_hl(0, STRIPE_GROUP, {})
  end)

  spec.after_each(function()
    vim.api.nvim_set_hl(
      0,
      'Normal',
      saved_normal --[[@as vim.api.keyset.highlight]]
    )
  end)

  spec.it('keeps rows undecorated by default', function()
    expect.deep_equal(
      decorated_body_rows({}, UNDERLINE_GROUP),
      { false, false, false, false },
      'no underline'
    )
    expect.deep_equal(
      decorated_body_rows({}, STRIPE_GROUP),
      { false, false, false, false },
      'no stripes'
    )
  end)

  spec.it(
    'underlines every body row but the last',
    function()
      expect.deep_equal(
        decorated_body_rows(
          { row_underline = { enabled = true } },
          UNDERLINE_GROUP
        ),
        { true, true, true, false },
        'underlined rows'
      )
    end
  )

  spec.it(
    'stripes every second body row',
    function()
      expect.deep_equal(
        decorated_body_rows({ row_stripes = { enabled = true } }, STRIPE_GROUP),
        { false, true, false, true },
        'striped rows'
      )
    end
  )

  spec.it('uses the configured colors', function()
    plugin_session.start_with_only(MOD_NAME, {
      row_underline = { enabled = true, colors = CUSTOM_COLOR },
      row_stripes = { enabled = true, colors = CUSTOM_COLOR },
    })
    local underline = highlight_of(UNDERLINE_GROUP)
    expect.truthy(underline.underline, 'underline attribute')
    expect.equal(underline.sp, CUSTOM_COLOR_VALUE, 'underline color')
    expect.equal(highlight_of(STRIPE_GROUP).bg, CUSTOM_COLOR_VALUE, 'stripe')
  end)

  spec.it('derives the default colors from the theme', function()
    vim.api.nvim_set_hl(
      0,
      'Normal',
      { fg = THEME_FOREGROUND, bg = THEME_BACKGROUND }
    )
    plugin_session.start_with_only(MOD_NAME)
    expect.equal(
      highlight_of(UNDERLINE_GROUP).sp,
      BLENDED_UNDERLINE_VALUE,
      'underline blended toward the text'
    )
    expect.equal(
      highlight_of(STRIPE_GROUP).bg,
      BLENDED_STRIPE_VALUE,
      'stripe close to the background'
    )
  end)
end)
