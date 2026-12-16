local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

---@type string[]
local MOD_NAMES = { 'table', 'image', 'html_tag' }

---@param cell string
---@return string
local function shown_row(cell)
  plugin_session.start_with_mods(MOD_NAMES, { image = { icon = '@' } })
  local buf = plugin_session.render_lines {
    '| a |',
    '| - |',
    ('| %s |'):format(cell),
    '',
    'end',
  }
  ---@type string[]
  local texts = {}
  for _, entry in ipairs(extmark_reader.on_row(buf, 2)) do
    if entry.details.virt_text then
      texts[#texts + 1] = extmark_reader.virt_text_string(entry.details)
    end
  end
  return table.concat(texts)
end

spec.describe('images in the text of a table cell', function()
  spec.it('shows the label of an image', function()
    expect.matches(shown_row 'x ![**Logo**](a.png) y', 'x @Logo y', 'markdown')
    expect.matches(shown_row 'x ![](i/a.png) y', 'x @a%.png y', 'file name')
    local row = shown_row 'x <img src="a.png" alt="Logo"> y'
    expect.matches(row, 'Logo y', 'tag')
    expect.falsy(row:find('<img', 1, true), 'no markup')
  end)
end)
