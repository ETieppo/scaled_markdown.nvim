local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'inline_code'
local LINE = 'run `make test` now'
local CODE_SPAN_GROUP = 'ScaledMarkdownInlineCode'
local SPAN_START_COLUMN = 4
local SPAN_END_COLUMN = 15
---@type integer[]
local DELIMITER_COLUMNS = { 4, 14 }
local DEFAULT_REPLACEMENT = ' '

spec.describe('inline_code render', function()
  spec.it('highlights the whole code span', function()
    local span = extmark_reader.find(
      plugin_session.render_only(MOD_NAME, { LINE }),
      extmark_predicates.with_highlight(CODE_SPAN_GROUP)
    )
    expect.truthy(span, 'span extmark')
    expect.equal(span.col, SPAN_START_COLUMN, 'span start')
    expect.equal(span.details.end_col, SPAN_END_COLUMN, 'span end')
  end)

  spec.it('replaces both backtick delimiters', function()
    local delimiters = extmark_reader.find_all(
      plugin_session.render_only(MOD_NAME, { LINE }),
      extmark_predicates.has_conceal
    )
    expect.equal(#delimiters, 2, 'two delimiters')
    for _, delimiter in ipairs(delimiters) do
      expect.equal(
        delimiter.details.conceal,
        DEFAULT_REPLACEMENT,
        'replacement'
      )
    end
    expect.deep_equal(
      vim.tbl_map(
        ---@param entry ExtmarkEntryProps
        ---@return integer
        function(entry) return entry.col end,
        delimiters
      ),
      DELIMITER_COLUMNS,
      'delimiter columns'
    )
  end)

  spec.it('uses the configured delimiter replacement', function()
    local delimiter = extmark_reader.find(
      plugin_session.render_only(
        MOD_NAME,
        { LINE },
        { delimiter_replacement = '' }
      ),
      extmark_predicates.has_conceal
    )
    expect.equal(delimiter.details.conceal, '', 'hidden delimiter')
  end)
end)
