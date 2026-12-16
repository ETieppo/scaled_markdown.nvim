local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local inline_text = require 'scaled_markdown.mods.heading.inline_text'
local plugin_session = require 'helpers.plugin_session'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local toilet_renderer = require 'scaled_markdown.core.text_art.toilet_renderer'

local MOD_NAME = 'heading'

---@param text string
---@return string
local function plain(text) return (inline_text.to_plain(text, {})) end

---@param line string
---@return string
local function shown_heading(line)
  local buf = plugin_session.render_lines { line }
  for _, entry in ipairs(extmark_reader.on_row(buf, 0)) do
    if entry.details.virt_text_pos == 'overlay' then
      return vim.trim(extmark_reader.virt_text_string(entry.details))
    end
  end
  return ''
end

spec.describe('heading markup', function()
  spec.it('renders images, tags and entities as text', function()
    plugin_session.start_with_only(MOD_NAME, { icon = '', style = 'accent' })
    for source, expected in pairs {
      ['# Project ![Logo](logo.svg)'] = 'Project Logo',
      ['# Project <img src="logo.svg" alt="Logo">'] = 'Project Logo',
      ['# Press <kbd>K</kbd>'] = 'Press K',
      ['# Q&amp;A&nbsp;notes'] = 'Q&A\u{A0}notes',
    } do
      expect.equal(shown_heading(source), expected, source)
    end
  end)

  spec.it('draws nothing over a heading without text', function()
    plugin_session.start_with_only(MOD_NAME)
    local buf = plugin_session.render_lines { '# <a id="top"></a>' }
    expect.equal(#extmark_reader.list(buf), 0, 'no extmarks')
  end)

  spec.it('reads the label of an image', function()
    expect.equal(plain 'a ![**B** `c`][ref]', 'a B c', 'markup in the alt text')
    expect.equal(plain '[![Logo](x.png)](u) b', 'Logo b', 'image in a link')
    expect.equal(plain '<img src="i/x.png"> b', 'x.png b', 'file name')
    expect.equal(plain '<img alt="Q&amp;A"> b', 'Q&A b', 'entity')
  end)

  spec.it('leaves no gap where a tag was', function()
    expect.equal(plain 'A <!-- c --> B', 'A B', 'middle')
    expect.equal(plain 'Title <!-- c -->', 'Title', 'end')
    expect.equal(plain '<a id="x"></a> Title', 'Title', 'start')
    expect.equal(plain 'One<br>Two', 'One Two', 'line break')
  end)

  spec.it(
    'drops a tag the parser misses',
    function()
      expect.equal(plain 'a <b hidden title="x">b</b> c', 'a b c', 'bare')
    end
  )

  spec.it(
    'keeps escaped and code text',
    function()
      expect.equal(
        plain [[\<b> \&amp; `<b>&amp;</b>`]],
        '<b> &amp; <b>&amp;</b>',
        'text'
      )
    end
  )

  spec.it('flags link text around removed markup', function()
    local text, mask = inline_text.to_plain('a <b>x</b> [l<i>k</i>](u) ', {})
    expect.equal(text, 'a x lk', 'text')
    expect.equal(mask, '000011', 'mask')
  end)

  spec.it('gives figure fonts a plain space', function()
    ---@type string[]
    local sent_command = {}
    stub.replace(
      process_runner,
      'run_async',
      ---@param command string[]
      function(command) sent_command = command end
    )
    toilet_renderer.render_async(
      'Q&A\u{A0}notes',
      { font = 'f' },
      9,
      function() end
    )
    expect.equal(sent_command[#sent_command], 'Q&A notes', 'text')
  end)
end)
