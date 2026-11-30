local conceal_reader = require 'helpers.conceal_reader'
local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'text'
local LINE = 'a *em* b **strong** c ~~gone~~'
local EMPHASIS_GROUP = 'ScaledMarkdownTextEmphasis'
local STRONG_GROUP = 'ScaledMarkdownTextStrongEmphasis'
local STRIKETHROUGH_GROUP = 'ScaledMarkdownTextStrikethrough'
---@type string[]
local ALL_DELIMITERS = {
  '*',
  '*',
  '*',
  '*',
  '*',
  '*',
  '~',
  '~',
  '~',
  '~',
}

---@alias RangeProps [integer, integer]

---@param buf integer
---@return table<string, RangeProps[]>
local function highlight_ranges(buf)
  ---@type table<string, RangeProps[]>
  local ranges = {}
  for _, entry in ipairs(extmark_reader.list(buf)) do
    local group = entry.details.hl_group
    if group then
      ranges[group] = ranges[group] or {}
      table.insert(ranges[group], { entry.col, entry.details.end_col })
    end
  end
  return ranges
end

spec.describe('text render', function()
  spec.it(
    'highlights emphasis, strong emphasis and strikethrough spans',
    function()
      local ranges =
        highlight_ranges(plugin_session.render_only(MOD_NAME, { LINE }))
      expect.deep_equal(ranges[EMPHASIS_GROUP], { { 2, 6 } }, 'emphasis span')
      expect.deep_equal(ranges[STRONG_GROUP], { { 9, 19 } }, 'strong span')
      expect.contains(ranges[STRIKETHROUGH_GROUP], { 22, 30 }, 'strike span')
    end
  )

  spec.it(
    'conceals every delimiter by default',
    function()
      expect.deep_equal(
        conceal_reader.concealed_texts(
          plugin_session.render_only(MOD_NAME, { LINE }),
          0
        ),
        ALL_DELIMITERS,
        'delimiters'
      )
    end
  )

  spec.it('keeps delimiters visible when conceal is disabled', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { LINE },
      { conceal_delimiters = false }
    )
    expect.deep_equal(
      conceal_reader.concealed_texts(buf, 0),
      {},
      'nothing hidden'
    )
    expect.truthy(highlight_ranges(buf)[EMPHASIS_GROUP], 'still highlighted')
  end)

  spec.it('defines its highlight groups', function()
    plugin_session.start_with_only(MOD_NAME)
    expect.truthy(
      vim.api.nvim_get_hl(0, { name = EMPHASIS_GROUP }).italic,
      'italic'
    )
    expect.truthy(vim.api.nvim_get_hl(0, { name = STRONG_GROUP }).bold, 'bold')
    expect.truthy(
      vim.api.nvim_get_hl(0, { name = STRIKETHROUGH_GROUP }).strikethrough,
      'strikethrough'
    )
  end)
end)
