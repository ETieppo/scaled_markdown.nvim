local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local fake_inline_math = require 'helpers.fake_inline_math'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local inline_picture_wrap =
  require 'scaled_markdown.core.image.inline_picture_wrap'
local plugin_session = require 'helpers.plugin_session'
local reveal_range = require 'scaled_markdown.core.render.reveal_range'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local MOD_NAME = 'latex'
local SENTENCE = 'text **bold** $x^2$ after'
local FORMULA_COL = 14

---@param lines string[]
---@param mod_config? table<string, any>
---@return integer
local function render(lines, mod_config)
  plugin_session.start_with_only(
    MOD_NAME,
    vim.tbl_extend(
      'force',
      { command = fake_inline_math.COMMAND },
      mod_config or {}
    )
  )
  local buf = buffer_factory.from_lines(lines)
  vim.wo.conceallevel = 2
  plugin_session.render(buf)
  return buf
end

---@param buf integer
---@param row integer
---@return string?
local function inline_text(buf, row)
  local entry = extmark_reader.find(buf, extmark_predicates.inline_on_row(row))
  return entry and extmark_reader.virt_text_string(entry.details)
end

spec.describe('latex inline picture', function()
  ---@type GeneratedPictureRequestProps[]
  local requests = {}

  spec.before_each(function() requests = fake_inline_math.install() end)

  spec.it('draws math inside a sentence', function()
    local buf = render { SENTENCE }
    local placements = image_placement_registry.list(buf)
    expect.equal(#placements, 1, 'placements')
    expect.equal(placements[1].col, FORMULA_COL, 'column')
    expect.truthy(placements[1].is_inline, 'inline')
    expect.is_nil(placements[1].picture, 'maps no picture keys')
    expect.equal(
      inline_text(buf, 0),
      (' '):rep(fake_inline_math.COLUMNS),
      'reserved columns'
    )
  end)

  spec.it('reserves its columns after other text on the same column', function()
    local buf = render { SENTENCE }
    local entry = extmark_reader.find(buf, extmark_predicates.inline_on_row(0))
    expect.equal(entry and entry.details.priority, 65535, 'priority')
  end)

  spec.it('keeps the baseline with a strut', function()
    render({ SENTENCE }, { baseline = 0.28 })
    expect.equal(requests[1].text, [[\rule[-0.35em]{0em}{1.25em}x^2]], 'text')
    expect.truthy(requests[1].options.is_inline, 'inline style')
  end)

  spec.it('leaves prices alone', function()
    local buf = render { 'costs $5 and $10.' }
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
  end)

  spec.it('lays math out as text with the text renderer', function()
    local buf = render({ SENTENCE }, { renderer = 'text' })
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    expect.equal(inline_text(buf, 0), 'x²', 'text')
  end)

  spec.it('lays a formula out as text that a wrapped line splits', function()
    local buf = render { SENTENCE }
    inline_picture_wrap.report_split(
      vim.api.nvim_get_current_win(),
      0,
      FORMULA_COL
    )
    plugin_session.render(buf)
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    expect.equal(inline_text(buf, 0), 'x²', 'text')
  end)

  spec.it('leaves headings and tables to their own mods', function()
    local buf = render {
      '# Title $x^2$ end',
      '',
      '| a | b |',
      '| - | - |',
      '| text $x^2$ | c |',
    }
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
  end)

  spec.it('shows the source of the line being edited', function()
    stub.replace(
      reveal_range,
      'collect_edited_rows',
      function() return { [0] = true } end
    )
    local buf = render { SENTENCE, '', SENTENCE }
    local placements = image_placement_registry.list(buf)
    expect.equal(#placements, 1, 'placements')
    expect.equal(placements[1].row, 2, 'row')
    expect.is_nil(inline_text(buf, 0), 'text on the edited line')
  end)
end)
