local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local latex_picture = require 'scaled_markdown.mods.latex.latex_picture'
local latex_render = require 'scaled_markdown.mods.latex.render'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type string[]
local MATH_LINES = { '```math', 'x^2 +', 'y^2', '```' }

---@type RevealProps
local CURSOR_LINE_REVEAL = { cursor_line = true, visual_selection = false }

---@param latex? table<string, any>
---@param reveal? RevealProps
local function start(latex, reveal)
  plugin_session.start_with_mods(
    { 'code_block', 'latex' },
    { latex = latex or {} },
    reveal and { reveal = reveal } or nil
  )
end

---@param outcome GeneratedBlockOutcomeEnum?
---@return LatexBlockProps[] blocks
---@return GeneratedBlockOutcomeEnum[] outcomes_without_picture
local function answer(outcome)
  ---@type LatexBlockProps[]
  local blocks = {}
  ---@type GeneratedBlockOutcomeEnum[]
  local outcomes_without_picture = {}
  stub.replace(
    latex_picture,
    'render',
    ---@param block LatexBlockProps
    function(block)
      blocks[#blocks + 1] = block
      return outcome
    end
  )
  stub.replace(
    latex_render,
    'render_without_picture',
    ---@param drawn_outcome GeneratedBlockOutcomeEnum
    function(_, _, drawn_outcome)
      outcomes_without_picture[#outcomes_without_picture + 1] = drawn_outcome
    end
  )
  return blocks, outcomes_without_picture
end

---@param lines string[]
---@param cursor_line integer
---@return integer
local function render_with_cursor(lines, cursor_line)
  local buf = plugin_session.render_lines(lines)
  vim.api.nvim_win_set_cursor(0, { cursor_line, 0 })
  plugin_session.render(buf)
  return buf
end

---@param buf integer
---@return boolean
local function has_box(buf)
  return extmark_reader.find(buf, extmark_predicates.virt_lines_above) ~= nil
end

---@param buf integer
---@return integer[]
local function hidden_rows(buf)
  ---@type integer[]
  local rows = {}
  for _, extmark in ipairs(extmark_reader.list(buf)) do
    if extmark.details.conceal_lines then rows[#rows + 1] = extmark.row end
  end
  table.sort(rows)
  return rows
end

spec.describe('latex_fenced_block', function()
  spec.it('hands a closed math fence to the math renderer', function()
    start()
    local blocks = answer 'drawn'
    local buf = plugin_session.render_lines(MATH_LINES)
    expect.at_least(#blocks, 1, 'requests')
    local block = blocks[1]
    expect.equal(block.source, 'x^2 +\ny^2', 'source')
    expect.truthy(block.is_display, 'display style')
    expect.truthy(block.is_standalone, 'stands alone')
    expect.equal(block.block_first_row, 0, 'opening fence')
    expect.equal(block.block_last_row, 3, 'closing fence')
    expect.equal(#block.row_slices, 2, 'rows of the formula')
    expect.equal(block.row_slices[2].row, 2, 'last row of the formula')
    expect.falsy(has_box(buf), 'no box')
    expect.deep_equal(hidden_rows(buf), {}, 'the picture hides its own rows')
  end)

  spec.it('hides the fences around a formula drawn as text', function()
    for _, outcome in ipairs { 'pending', 'unavailable' } do
      start()
      local _, outcomes_without_picture = answer(outcome)
      local buf = plugin_session.render_lines(MATH_LINES)
      expect.deep_equal(hidden_rows(buf), { 0, 3 }, outcome)
      expect.falsy(has_box(buf), outcome)
      expect.equal(outcomes_without_picture[1], outcome, outcome)
    end
  end)

  spec.it(
    'keeps the fence of a formula that failed, for its message',
    function()
      start()
      local _, outcomes_without_picture = answer 'failed'
      local buf = plugin_session.render_lines(MATH_LINES)
      expect.deep_equal(hidden_rows(buf), {}, 'fences stay')
      expect.falsy(has_box(buf), 'no box')
      expect.equal(outcomes_without_picture[1], 'failed', 'source shown')
    end
  )

  spec.it('keeps the picture while the cursor line is on the block', function()
    start({}, CURSOR_LINE_REVEAL)
    local blocks = answer 'drawn'
    local buf = render_with_cursor(vim.deepcopy(MATH_LINES), 3)
    expect.at_least(#blocks, 1, 'requests')
    expect.falsy(has_box(buf), 'no box')
  end)

  spec.it('shows the code block under the cursor without a picture', function()
    for _, outcome in ipairs { 'pending', 'unavailable', 'failed' } do
      start({}, CURSOR_LINE_REVEAL)
      local _, outcomes_without_picture = answer(outcome)
      local buf = render_with_cursor(vim.deepcopy(MATH_LINES), 3)
      expect.truthy(has_box(buf), outcome)
      expect.deep_equal(outcomes_without_picture, {}, outcome)
    end
  end)

  spec.it('shows the code block while the formula is edited', function()
    start()
    local _, outcomes_without_picture = answer 'edited'
    expect.truthy(has_box(plugin_session.render_lines(MATH_LINES)), 'box')
    expect.deep_equal(outcomes_without_picture, {}, 'nothing drawn as text')
  end)

  spec.it('reads a quoted formula without the quote markers', function()
    start()
    local blocks = answer 'drawn'
    plugin_session.render_lines { '> ```math', '> x^2', '> ```' }
    expect.equal(blocks[1].source, 'x^2', 'source')
    expect.equal(blocks[1].row_slices[1].start_col, 2, 'after the marker')
    expect.equal(blocks[1].marker_prefix, '> ', 'what comes before the fence')
  end)

  spec.it('keeps a code block where it draws no formula', function()
    ---@type table<string, string[]>
    local lines_by_case = {
      ['not closed'] = { '```math', 'x^2' },
      ['another language'] = { '```lua', 'local x = 2', '```' },
    }
    for case, lines in pairs(lines_by_case) do
      start()
      local blocks = answer 'drawn'
      expect.truthy(has_box(plugin_session.render_lines(lines)), case)
      expect.equal(#blocks, 0, case)
    end
  end)

  spec.it('draws no formula from a fence with nothing inside', function()
    start()
    local blocks = answer 'drawn'
    plugin_session.render_lines { '```math', '```' }
    expect.equal(#blocks, 0, 'requests')
  end)

  spec.it('keeps the code block when math is turned off', function()
    start { enabled = false }
    local blocks = answer 'drawn'
    expect.truthy(has_box(plugin_session.render_lines(MATH_LINES)), 'box')
    expect.equal(#blocks, 0, 'requests')
  end)
end)
