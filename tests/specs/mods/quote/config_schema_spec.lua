local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'quote'
---@type string[]
local NOTE_LINES = { '> [!NOTE]', '> body' }
---@type string[]
local STAR_LINES = { '> [!STAR]', '> body' }

---@param buf integer
---@return [string, string][]?
local function callout_title(buf)
  local title = extmark_reader.find(buf, extmark_predicates.is_inline)
  return title and title.details.virt_text
end

---@param buf integer
---@return string?
local function bar_on_row(buf, row)
  local bar = extmark_reader.find(buf, extmark_predicates.overlay_on_row(row))
  return bar and bar.details.virt_text[1][1]
end

spec.describe('quote config', function()
  spec.it('applies a global bar to plain quotes and callouts', function()
    local mod_config = { bar = '|' }
    expect.equal(
      bar_on_row(plugin_session.render_only(MOD_NAME, { '> a' }, mod_config), 0),
      '|',
      'plain quote'
    )
    expect.equal(
      bar_on_row(
        plugin_session.render_only(MOD_NAME, NOTE_LINES, mod_config),
        1
      ),
      '|',
      'callout'
    )
  end)

  spec.it('lets a callout override the global keys', function()
    local buf = plugin_session.render_only(MOD_NAME, NOTE_LINES, {
      color = 'Comment',
      NOTE = { bar = '!', title = 'Heads up' },
    })
    expect.equal(bar_on_row(buf, 1), '!', 'callout bar')
    expect.deep_equal(
      callout_title(buf),
      { { '󰋽 Heads up', 'Comment' } },
      'user global color over the default callout color'
    )
  end)

  spec.it('adds callout types given at the top level', function()
    local buf = plugin_session.render_only(MOD_NAME, STAR_LINES, {
      STAR = { icon = '* ', title = 'Star', color = 'Special' },
    })
    expect.deep_equal(callout_title(buf), { { '* Star', 'Special' } }, 'star')
  end)

  spec.it('leaves disabled callouts untouched', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      NOTE_LINES,
      { NOTE = { enabled = false } }
    )
    expect.equal(#extmark_reader.list(buf), 0, 'no extmarks')
  end)

  spec.it('maps the legacy callouts table', function()
    local buf = plugin_session.render_only(MOD_NAME, STAR_LINES, {
      callouts = { star = { icon = '* ', title = 'Star', color = 'Special' } },
    })
    expect.deep_equal(callout_title(buf), { { '* Star', 'Special' } }, 'legacy')
    local mod_config = plugin_session.mod_config(MOD_NAME) --[[@as QuoteConfigProps]]
    expect.is_nil(mod_config.callouts, 'legacy key removed')
  end)
end)
