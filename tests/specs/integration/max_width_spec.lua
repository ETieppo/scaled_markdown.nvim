local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local MAX_WIDTH = 30
---@type string[]
local BREAK_LINES = { 'above', '', '---', '', 'below' }
local BREAK_ROW = 2
---@type string[]
local LONG_TABLE_LINES = {
  '| Key | Description |',
  '| --- | ----------- |',
  '| a | ' .. string.rep('word ', 30) .. '|',
  '| b | short |',
}

---@param mod_name string
---@param lines string[]
---@return integer
local function render_capped(mod_name, lines)
  plugin_session.start_with_only(mod_name, {}, { max_width = MAX_WIDTH })
  return plugin_session.render_lines(lines)
end

---@param buf integer
---@return integer
local function widest_drawn_line(buf)
  local widest = 0
  for _, entry in ipairs(extmark_reader.list(buf)) do
    local text = extmark_reader.virt_text_string(entry.details)
    widest = math.max(widest, entry.col + utf8_text.display_width(text))
    for _, virt_line in ipairs(entry.details.virt_lines or {}) do
      local line = extmark_reader.virt_line_string(virt_line)
      widest = math.max(widest, utf8_text.display_width(line))
    end
  end
  return widest
end

spec.describe('max_width', function()
  spec.it('stops a thematic break at max_width', function()
    local buf = render_capped('thematic_break', BREAK_LINES)
    local entry = extmark_reader.on_row(buf, BREAK_ROW)[1]
    expect.equal(
      utf8_text.display_width(extmark_reader.virt_text_string(entry.details)),
      MAX_WIDTH,
      'break width'
    )
  end)

  spec.it('wraps table cells to fit inside max_width', function()
    local buf = render_capped('table', LONG_TABLE_LINES)
    expect.at_least(MAX_WIDTH, widest_drawn_line(buf), 'table fits')
  end)
end)
