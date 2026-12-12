local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local link_at_cursor = require 'scaled_markdown.core.link.link_at_cursor'
local spec = require 'harness.spec'

---@param buf integer
---@param line string
---@param pattern string
---@return LinkAtCursorProps?
local function find(buf, line, pattern)
  local col = (line:find(pattern, 1, true) or 0) - 1
  return link_at_cursor.find(buf, 0, col)
end

spec.describe('link_at_cursor', function()
  spec.it('reads the destination of the link under the cursor', function()
    local line =
      'See [the docs](<guide.md>) and ![pic](cat.png) at <https://a.b> or <me@a.b>'
    local buf = buffer_factory.from_lines { line }
    ---@param pattern string
    ---@return string?
    local function at(pattern)
      local link = find(buf, line, pattern)
      return link and link.destination
    end
    expect.equal(at 'docs', 'guide.md', 'link text')
    expect.equal(at '(<guide', 'guide.md', 'destination')
    expect.equal(at 'pic', 'cat.png', 'image')
    expect.equal(at 'https', 'https://a.b', 'autolink')
    expect.equal(at 'me@', 'mailto:me@a.b', 'email')
    expect.is_nil(at 'See', 'plain text')
  end)

  spec.it('takes the link around a picture, as GitHub does', function()
    local line = '[![build](badge.svg)](https://ci.example) ![cat](cat.png)'
    local buf = buffer_factory.from_lines { line }
    expect.deep_equal(
      find(buf, line, 'build'),
      { destination = 'https://ci.example', is_image = false },
      'linked picture'
    )
    expect.deep_equal(
      find(buf, line, 'cat'),
      { destination = 'cat.png', is_image = true },
      'bare picture'
    )
  end)

  spec.it('resolves reference links', function()
    local line = 'Read [the guide][Guide Ref], [Notes][] and [notes] but [WIP]'
    local buf = buffer_factory.from_lines {
      line,
      '',
      '[guide  ref]: https://guide.example',
      '[notes]: notes.md',
    }
    ---@param pattern string
    ---@return string?
    local function at(pattern)
      local link = find(buf, line, pattern)
      return link and link.destination
    end
    expect.equal(at 'the guide', 'https://guide.example', 'full reference')
    expect.equal(at 'Notes]', 'notes.md', 'collapsed reference')
    expect.equal(at 'notes]', 'notes.md', 'shortcut reference')
    expect.is_nil(at 'WIP', 'brackets without a definition')
  end)
end)
