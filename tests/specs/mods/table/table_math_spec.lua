local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local fake_inline_math = require 'helpers.fake_inline_math'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local BODY_ROW = 2
---@type string[]
local HEADER = { '| Name | Math |', '| ---- | ---- |' }

---@param body string
---@param max_width? integer
---@return integer
local function render(body, max_width)
  plugin_session.start_with_mods(
    { 'table', 'latex' },
    { latex = { command = fake_inline_math.COMMAND } },
    { max_width = max_width }
  )
  local lines = vim.list_extend({}, HEADER)
  vim.list_extend(lines, { body, '' })
  local buf = buffer_factory.from_lines(lines)
  plugin_session.render(buf)
  return buf
end

---@param buf integer
---@return string
local function row_text(buf)
  return extmark_reader.virt_text_string(
    extmark_reader.find(buf, extmark_predicates.overlay_on_row(BODY_ROW)).details
  )
end

---@param buf integer
---@return string
local function virtual_lines_text(buf)
  ---@type string[]
  local lines = {}
  for _, entry in ipairs(extmark_reader.list(buf)) do
    for _, virt_line in ipairs(entry.details.virt_lines or {}) do
      lines[#lines + 1] = extmark_reader.virt_line_string(virt_line)
    end
  end
  return table.concat(lines, '\n')
end

spec.describe('table math', function()
  spec.it('draws the formulas of a cell in their place', function()
    fake_inline_math.install()
    local buf = render '| $x^2$ | a $y$ b |'
    local placements = image_placement_registry.list(buf)
    local text = row_text(buf)
    expect.equal(#placements, 2, 'placements')
    expect.equal(placements[1].col_offset, 2, 'first cell')
    local before = text:sub(1, (text:find('a ', 1, true)) + 1)
    expect.equal(
      placements[2].col_offset,
      vim.fn.strdisplaywidth(before),
      'after the text'
    )
    expect.is_nil(placements[1].picture, 'maps no picture keys')
    expect.falsy(text:find('$', 1, true), 'no dollar signs')
  end)

  spec.it('lays formulas out as text without pictures', function()
    stub.replace(image_service, 'is_available', function() return false end)
    local buf = render [[| $x^2$ | a $\alpha$ b |]]
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    expect.matches(row_text(buf), 'x².*a α b', 'text')
  end)

  spec.it('lays formulas out as text in a cell that wraps', function()
    fake_inline_math.install()
    local buf =
      render('| a | $x^2$ with many more words after the formula |', 24)
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    expect.matches(virtual_lines_text(buf), 'x² with', 'text')
  end)

  spec.it('reads an escaped pipe as a pipe', function()
    stub.replace(image_service, 'is_available', function() return false end)
    expect.matches(row_text(render [[| a | $\|x\|$ |]]), '|x|', 'text')
  end)

  spec.it('leaves code and prices alone', function()
    fake_inline_math.install()
    local buf = render '| `$x$` | $5 to $10 |'
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    expect.matches(row_text(buf), '%$x%$.*%$5 to %$10', 'text')
  end)
end)
