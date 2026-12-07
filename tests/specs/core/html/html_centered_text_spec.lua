local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MAX_WIDTH = 60
---@type string[]
local MODS = { 'html_block', 'html_tag', 'text', 'link', 'list', 'heading' }

---@param lines string[]
---@param base_config? ConfigProps
---@return integer
local function render(lines, base_config)
  plugin_session.start_with_mods(
    MODS,
    { html_tag = { icon = '' }, link = { icon = '> ' } },
    vim.tbl_extend('force', { max_width = MAX_WIDTH }, base_config or {})
  )
  local buf = buffer_factory.from_lines(lines)
  plugin_session.render(buf)
  return buf
end

---@param buf integer
---@param row integer
---@return integer
local function padding_on(buf, row)
  local entry = extmark_reader.find(
    buf,
    function(details, entry)
      return entry.row == row
        and entry.col == 0
        and details.virt_text_pos == 'inline'
        and vim.trim(extmark_reader.virt_text_string(details)) == ''
    end
  )
  return entry and #extmark_reader.virt_text_string(entry.details) or 0
end

---@param width integer
---@return integer
local function centered(width) return math.floor((MAX_WIDTH - width) / 2) end

spec.describe('html centered text', function()
  spec.it('centers what a line shows, not its source', function()
    local buf = render { '<p align="center">', '<em>tagline</em>', '</p>' }
    expect.equal(padding_on(buf, 1), centered(#'tagline'), 'padding')
  end)

  spec.it('counts the indent of the line', function()
    local buf = render { '<p align="center">', '  <em>tagline</em>', '</p>' }
    expect.equal(padding_on(buf, 1), centered(#'tagline') - 2, 'padding')
  end)

  for _, line in ipairs {
    '<p align="center">Title</p>',
    '<h1 align="center">Title</h1>',
    '<div align="center"><b>Title</b></div>',
  } do
    spec.it(
      'centers ' .. line,
      function()
        expect.equal(padding_on(render { line, '' }, 0), centered(5), 'padding')
      end
    )
  end

  spec.it('centers markdown inside an element, with its icons', function()
    local buf = render {
      '<div align="center">',
      '',
      'a **b** [c](https://x.y)',
      '',
      '</div>',
    }
    expect.equal(padding_on(buf, 2), centered(#'a b > c'), 'padding')
  end)

  spec.it('leaves lists, code and text outside the element', function()
    local buf = render {
      '<div align="center">',
      '',
      '- item',
      '',
      '```',
      'code',
      '```',
      '',
      '</div>',
      '',
      'outside',
    }
    for _, row in ipairs { 2, 5, 10 } do
      expect.equal(padding_on(buf, row), 0, 'padding on row ' .. row)
    end
  end)

  spec.it('leaves a line wider than the text', function()
    local buf = render { '<p align="center">', ('word '):rep(20), '</p>' }
    expect.equal(padding_on(buf, 1), 0, 'padding')
  end)

  spec.it('leaves the line under the cursor when it is revealed', function()
    local buf = render(
      { '<p align="center">tagline</p>', '' },
      { reveal = { cursor_line = true, visual_selection = false } }
    )
    expect.equal(padding_on(buf, 0), 0, 'padding')
  end)

  spec.it('centers a heading', function()
    local buf = render { '<div align="center">', '', '# Title', '', '</div>' }
    local overlay = extmark_reader.find(
      buf,
      function(details, entry)
        return entry.row == 2 and details.virt_text_pos == 'overlay'
      end
    )
    local text = extmark_reader.virt_text_string(overlay.details)
    local content = vim.trim(text)
    expect.equal(
      #text:match '^ *',
      centered(vim.fn.strdisplaywidth(content)),
      'padding'
    )
  end)
end)
