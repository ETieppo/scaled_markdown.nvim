local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local html_alignment = require 'scaled_markdown.core.html.html_alignment'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

---@param lines string[]
---@param row integer
---@return boolean
local function is_line_centered(lines, row)
  local buf = buffer_factory.from_lines(lines)
  local line = lines[row + 1]
  local start_col = #line:match '^%s*'
  return html_alignment.is_centered(buf, row, start_col, #line)
end

spec.describe('html_alignment', function()
  spec.before_each(
    function() plugin_session.start { renderer = 'plain', enabled = false } end
  )

  spec.it(
    'centers markdown between blocks of a centered element',
    function()
      expect.truthy(
        is_line_centered(
          { '<p align="center">', '', '![logo](logo.png)', '', '</p>' },
          2
        ),
        'markdown image'
      )
    end
  )

  spec.it(
    'centers a tag inside the same block',
    function()
      expect.truthy(
        is_line_centered(
          { '<div align="CENTER">', '  <img src="logo.png">', '</div>' },
          1
        ),
        'html image'
      )
    end
  )

  spec.it('centers a tag on the line of its element', function()
    local line = '<p align="center"><img src="logo.png"></p>'
    local buf = buffer_factory.from_lines { line }
    local start_col = line:find('<img', 1, true) - 1
    local end_col = line:find('</p>', 1, true) - 1
    expect.truthy(
      html_alignment.is_centered(buf, 0, start_col, end_col),
      'same line'
    )
  end)

  spec.it('centers a tag inside a heading on one line', function()
    local line = '<h1 align="center"><img src="logo.png"></h1>'
    local buf = buffer_factory.from_lines { line }
    local start_col = line:find('<img', 1, true) - 1
    local end_col = line:find('</h1>', 1, true) - 1
    expect.truthy(
      html_alignment.is_centered(buf, 0, start_col, end_col),
      'heading'
    )
  end)

  spec.it('leaves lines outside or after the element', function()
    local lines = {
      '![before](a.png)',
      '<p align="center">',
      '',
      '</p>',
      '',
      '![after](b.png)',
    }
    expect.falsy(is_line_centered(lines, 0), 'before')
    expect.falsy(is_line_centered(lines, 5), 'after')
  end)

  spec.it('ignores other alignments and unclosed elements', function()
    expect.falsy(
      is_line_centered({ '<p align="left">', '', '![l](l.png)', '', '</p>' }, 2),
      'left'
    )
    expect.falsy(
      is_line_centered({ '<p align="center">', '', '![l](l.png)' }, 2),
      'unclosed'
    )
  end)

  spec.it(
    'ignores tags inside a code block',
    function()
      expect.falsy(
        is_line_centered({
          '```html',
          '<p align="center">',
          '```',
          '',
          '![l](l.png)',
          '',
          '```html',
          '</p>',
          '```',
        }, 4),
        'code block'
      )
    end
  )

  spec.it('reads the document again after an edit', function()
    local lines = { '<p align="center">', '', '![l](l.png)', '', '</p>' }
    local buf = buffer_factory.from_lines(lines)
    expect.truthy(html_alignment.is_centered(buf, 2, 0, 11), 'centered')
    vim.api.nvim_buf_set_lines(buf, 0, 1, false, { '<p align="right">' })
    expect.falsy(html_alignment.is_centered(buf, 2, 0, 11), 'realigned')
  end)
end)
